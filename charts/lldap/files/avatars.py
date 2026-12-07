#!/usr/bin/env python3
"""Serve LLDAP avatars as plain images at a URL.

WHY THIS EXISTS
---------------
OIDC relying parties take a user's avatar from the `picture` claim, which is
a URL. LLDAP stores the avatar as JPEG bytes in the `jpegPhoto` LDAP
attribute and serves it nowhere, so an identity provider in front of LLDAP
has no URL to put in that claim and LLDAP avatars never reach OIDC apps.
This is the "small service next to LLDAP" that lldap/lldap#1557 describes:
it reads the avatar from LLDAP and serves it as `image/jpeg`.

It is deliberately a sidecar, not a separate Deployment: it talks to LLDAP
over the pod's own loopback, so the credential it holds never crosses the
pod network, and it cannot be running while LLDAP is not.

WARNING: EVERY RESPONSE THIS SERVES IS UNAUTHENTICATED. That is not an
oversight - it is the entire point. A browser rendering an app's user menu,
and an app server resolving the `picture` claim, both fetch the URL with no
LLDAP session and no bearer token, so an authenticated route would return
401 to exactly the clients that need it. The consequence to accept
knowingly: anyone who can reach this port and guess a username can see that
user's avatar. Usernames are enumerable in practice, so treat an avatar
here as public. Nothing else is exposed - there is no route that returns an
email, a display name, a group, or a list of users.

WHY GRAPHQL AND NOT LDAP
------------------------
Reading `jpegPhoto` over LDAP needs an LDAP client library. There is none in
the Python standard library and the stock `python:*-alpine` image has no
compiler toolchain, so an LDAP implementation would mean either building a
custom image for a ~200 line program or vendoring a wire-protocol encoder.
LLDAP's GraphQL API returns the same bytes, base64 encoded, over plain HTTP
that `urllib` already speaks. Verified against a live LLDAP 0.6.4: the
GraphQL `avatar` field and the LDAP `jpegPhoto` attribute return byte
identical JPEG data for the same user.

CREDENTIALS
-----------
LLDAP refuses anonymous binds and anonymous GraphQL alike, so a credential
is unavoidable. Use a DEDICATED account in `lldap_strict_readonly`, never
the admin: this process only ever reads one field of one user, and a
read-only account cannot alter the directory even if the secret leaks.
"""

from __future__ import annotations

import base64
import binascii
import hashlib
import json
import logging
import os
import re
import signal
import sys
import threading
import time
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LOG = logging.getLogger("lldap-avatars")

# A user id that LLDAP will accept. Checked BEFORE the id reaches a GraphQL
# query so a crafted id cannot change the shape of that query, and before it
# reaches a log line so it cannot inject newlines into the log.
USER_ID_RE = re.compile(r"^[A-Za-z0-9._@-]{1,128}$")

# JPEG start-of-image. LLDAP's schema calls the attribute type JPEG_PHOTO and
# validates uploads, but this process is the one declaring `image/jpeg` to the
# world, so it checks rather than trusts.
JPEG_MAGIC = b"\xff\xd8\xff"


def env(name: str, default: str) -> str:
    value = os.environ.get(name)
    return default if value is None or value == "" else value


class Unauthorized(Exception):
    """LLDAP rejected the token; it has to be obtained again."""


class LLDAPClient:
    """Minimal LLDAP API client: log in, read one user's avatar.

    Holds a token and renews it on rejection rather than on a timer. LLDAP's
    token lifetime is its business, not ours, and a clock-based renewal would
    still have to handle a rejection - so there is only the one code path.
    """

    def __init__(self, base_url: str, username: str, password: str, timeout: float):
        self._base_url = base_url.rstrip("/")
        self._username = username
        self._password = password
        self._timeout = timeout
        self._token: str | None = None
        self._lock = threading.Lock()

    def _post(self, path: str, payload: dict, token: str | None) -> dict:
        body = json.dumps(payload).encode("utf-8")
        headers = {"content-type": "application/json"}
        if token:
            headers["authorization"] = "Bearer " + token
        req = urllib.request.Request(
            self._base_url + path, data=body, headers=headers, method="POST"
        )
        try:
            with urllib.request.urlopen(req, timeout=self._timeout) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as exc:
            if exc.code in (401, 403):
                raise Unauthorized(path) from exc
            raise

    def _login(self) -> str:
        data = self._post(
            "/auth/simple/login",
            {"username": self._username, "password": self._password},
            None,
        )
        token = data.get("token")
        if not token:
            raise RuntimeError("LLDAP login returned no token")
        LOG.info("obtained an LLDAP token as %s", self._username)
        return token

    def _token_for_use(self) -> str:
        with self._lock:
            if self._token is None:
                self._token = self._login()
            return self._token

    def _invalidate(self, stale: str) -> None:
        with self._lock:
            # Only clear the token we actually used. Another thread may have
            # already replaced it, and clearing that one would send every
            # in-flight request back through a needless login.
            if self._token == stale:
                self._token = None

    def avatar(self, user_id: str) -> bytes | None:
        """Return the user's avatar as JPEG bytes, or None if there is none.

        None covers both "no such user" and "user has no avatar" on purpose:
        the caller turns both into 404, so that a request cannot be used to
        tell an existing account from a missing one.
        """
        query = {
            "query": "query($id: String!) { user(userId: $id) { avatar } }",
            "variables": {"id": user_id},
        }

        data: dict = {}
        for attempt in (1, 2):
            token = self._token_for_use()
            try:
                data = self._post("/api/graphql", query, token)
            except Unauthorized:
                self._invalidate(token)
                if attempt == 2:
                    raise
                continue
            break

        if data.get("errors"):
            # LLDAP reports an unknown user as a GraphQL error with HTTP 200,
            # e.g. "Entity not found: `nobody`". That is a 404, not a fault.
            LOG.debug("graphql errors for a user lookup: %s", data["errors"])
            return None

        user = (data.get("data") or {}).get("user") or {}
        encoded = user.get("avatar")
        if not encoded:
            return None

        try:
            raw = base64.b64decode(encoded, validate=True)
        except (binascii.Error, ValueError):
            LOG.warning("avatar for a user was not valid base64; treating as absent")
            return None

        if not raw.startswith(JPEG_MAGIC):
            LOG.warning("avatar for a user was not a JPEG; treating as absent")
            return None

        return raw


class Cache:
    """Tiny TTL cache so a page with many avatars is not many LLDAP queries.

    Avatars here run to several hundred kilobytes each, and an app's user
    list can ask for every one of them at once. `max_entries` is a hard cap
    rather than an LRU: this exists to bound memory, and an eviction policy
    worth tuning would be a bigger thing than the problem.
    """

    def __init__(self, ttl: float, max_entries: int):
        self._ttl = ttl
        self._max = max_entries
        self._data: dict[str, tuple[float, bytes | None]] = {}
        self._lock = threading.Lock()

    def get(self, key: str):
        if self._ttl <= 0:
            return False, None
        now = time.monotonic()
        with self._lock:
            entry = self._data.get(key)
            if entry is None:
                return False, None
            expires, value = entry
            if expires < now:
                del self._data[key]
                return False, None
            return True, value

    def put(self, key: str, value: bytes | None) -> None:
        if self._ttl <= 0:
            return
        with self._lock:
            if len(self._data) >= self._max and key not in self._data:
                self._data.clear()
            self._data[key] = (time.monotonic() + self._ttl, value)


class Handler(BaseHTTPRequestHandler):
    # HTTP/1.1 so keep-alive works; a user list fetches many avatars from the
    # same connection and a new TCP handshake per image is pure latency.
    protocol_version = "HTTP/1.1"

    server_version = "lldap-avatars"
    sys_version = ""

    client: LLDAPClient
    cache: Cache
    prefix: str
    max_age: int

    def log_message(self, format: str, *args) -> None:  # noqa: A002
        LOG.info("%s - %s", self.address_string(), format % args)

    def do_GET(self) -> None:
        self._handle(body=True)

    def do_HEAD(self) -> None:
        self._handle(body=False)

    def _handle(self, body: bool) -> None:
        path = self.path.split("?", 1)[0]

        if path in ("/healthz", "/livez", "/readyz"):
            self._respond(200, b"ok\n", "text/plain; charset=utf-8", body, cache=False)
            return

        if not path.startswith(self.prefix):
            self._not_found(body)
            return

        user_id = path[len(self.prefix) :].lstrip("/")

        # `.jpg` is optional and carries no meaning. It is accepted because
        # some clients and CDNs decide how to treat a response by extension
        # before they ever look at Content-Type.
        if user_id.lower().endswith(".jpg"):
            user_id = user_id[:-4]
        elif user_id.lower().endswith(".jpeg"):
            user_id = user_id[:-5]

        if not USER_ID_RE.match(user_id):
            self._not_found(body)
            return

        hit, raw = self.cache.get(user_id)
        if not hit:
            try:
                raw = self.client.avatar(user_id)
            except Exception:  # noqa: BLE001 - one bad lookup must not kill the server
                LOG.exception("failed to read an avatar from LLDAP")
                self._respond(
                    502, b"upstream error\n", "text/plain; charset=utf-8", body,
                    cache=False,
                )
                return
            self.cache.put(user_id, raw)

        if raw is None:
            self._not_found(body)
            return

        etag = '"%s"' % hashlib.sha256(raw).hexdigest()[:32]
        if self.headers.get("If-None-Match") == etag:
            self.send_response(304)
            self.send_header("ETag", etag)
            self.send_header("Cache-Control", "public, max-age=%d" % self.max_age)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return

        self._respond(200, raw, "image/jpeg", body, cache=True, etag=etag)

    def _not_found(self, body: bool) -> None:
        # No avatar and no such user are the same response on purpose - see
        # LLDAPClient.avatar.
        self._respond(404, b"not found\n", "text/plain; charset=utf-8", body, cache=False)

    def _respond(
        self,
        status: int,
        payload: bytes,
        content_type: str,
        body: bool,
        cache: bool,
        etag: str | None = None,
    ) -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(payload)))
        if etag:
            self.send_header("ETag", etag)
        if cache:
            self.send_header("Cache-Control", "public, max-age=%d" % self.max_age)
        else:
            self.send_header("Cache-Control", "no-store")
        # An avatar is fetched cross-origin by any app that renders it from
        # the picture claim. It is already unauthenticated and carries no
        # cookie, so a wildcard here grants nothing that the URL did not.
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        if body:
            self.wfile.write(payload)


def main() -> int:
    logging.basicConfig(
        level=env("LLDAP_AVATARS_LOG_LEVEL", "INFO").upper(),
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
        stream=sys.stdout,
    )

    username = os.environ.get("LLDAP_AVATARS_USERNAME")
    password = os.environ.get("LLDAP_AVATARS_PASSWORD")
    if not username or not password:
        LOG.error(
            "LLDAP_AVATARS_USERNAME and LLDAP_AVATARS_PASSWORD are required; "
            "point them at a read-only LLDAP service account"
        )
        return 2

    prefix = "/" + env("LLDAP_AVATARS_PATH_PREFIX", "/avatar").strip("/")

    Handler.client = LLDAPClient(
        base_url=env("LLDAP_AVATARS_LLDAP_URL", "http://127.0.0.1:17170"),
        username=username,
        password=password,
        timeout=float(env("LLDAP_AVATARS_TIMEOUT", "10")),
    )
    Handler.cache = Cache(
        ttl=float(env("LLDAP_AVATARS_CACHE_TTL", "300")),
        max_entries=int(env("LLDAP_AVATARS_CACHE_MAX_ENTRIES", "256")),
    )
    Handler.prefix = prefix
    Handler.max_age = int(env("LLDAP_AVATARS_CACHE_CONTROL_MAX_AGE", "300"))

    port = int(env("LLDAP_AVATARS_PORT", "17171"))
    httpd = ThreadingHTTPServer((env("LLDAP_AVATARS_HOST", "0.0.0.0"), port), Handler)
    httpd.daemon_threads = True

    def shutdown(signum, _frame):
        LOG.info("signal %s received, shutting down", signum)
        threading.Thread(target=httpd.shutdown, daemon=True).start()

    # Without these the container only ever stops by SIGKILL after the grace
    # period, which turns every rollout into a 30 second wait.
    signal.signal(signal.SIGTERM, shutdown)
    signal.signal(signal.SIGINT, shutdown)

    LOG.info("serving avatars on port %d under %s/", port, prefix)
    httpd.serve_forever()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
