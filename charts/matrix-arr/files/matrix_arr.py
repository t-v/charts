#!/usr/bin/env python3
"""matrix-arr - turn *arr Webhook events into rich Matrix messages.

The *arr apps ship two notification agents that matter here:

  * a NATIVE Discord agent, which builds a full embed - accent bar, poster
    thumbnail, and a labelled field list (Quality, Group, Size, Indexer, ...).
  * a generic Apprise/webhook agent, which emits exactly two strings:
    title="Episode Grabbed" and body="Show - 1x07 - Title [WEBDL-1080p]".

Matrix was on the second one, which is why #sin-series looked like a log file
next to #series in Discord. The limit is NOT the Matrix transport - apprise is
already configured with ?format=markdown and therefore already emits
org.matrix.custom.html. The limit is that the *arr Apprise agent has no body
template and no way to add one, so there is nothing richer for it to send.

This service takes the *arr **Webhook** agent instead, which POSTs the entire
event as JSON - series, episodes, release, images, quality, indexer, the lot -
and renders it into Matrix HTML with the poster uploaded to the homeserver's
own media repo.

Design notes worth knowing before editing:

  * STDLIB ONLY. It runs on a stock python:*-alpine image because this repo has
    no CI that builds images and no registry to push one to. Adding a
    third-party import means either a Dockerfile or a runtime `pip install`,
    and a pod that reaches out to PyPI on every start is not something that
    should sit between a download client and a notification.
  * The CONFIG IS JSON, not YAML, for the same reason - PyYAML is not in the
    stdlib. values.yaml stays readable YAML; the chart renders it to JSON with
    `toJson`.
  * PRESENTATION LIVES IN values.yaml. This file knows how to reach Matrix and
    how to normalise the three payload shapes; it does not know that a grab
    should show "Quality" before "Size". That belongs in a diff.
  * <img> IN MATRIX ONLY ACCEPTS mxc:// URIs. A https://artworks.thetvdb.com
    poster URL renders as nothing at all in Element - no broken-image icon, no
    error, just a message that silently lost its artwork. Every image is
    fetched and re-uploaded here for that reason, not out of politeness to
    TheTVDB.
"""

from __future__ import annotations

import argparse
import base64
import binascii
import hmac
import html
import json
import logging
import os
import queue
import re
import ssl
import struct
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from collections import OrderedDict
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LOG = logging.getLogger("matrix-arr")

USER_AGENT = "matrix-arr/1.0"


# --------------------------------------------------------------------------- #
# Config
# --------------------------------------------------------------------------- #

_ENV_RE = re.compile(r"\$\{([A-Za-z_][A-Za-z0-9_]*)\}")


def expand_env(value):
    """Replace ${VAR} in every string in a nested structure.

    Secrets are injected as env vars rather than written into the ConfigMap:
    a ConfigMap is readable by anything in the namespace and shows up in plain
    text in `kubectl get cm -o yaml` and in Argo's diff view. Same idiom as
    values/matrix-alerts.yaml.
    """
    if isinstance(value, str):
        return _ENV_RE.sub(lambda m: os.environ.get(m.group(1), ""), value)
    if isinstance(value, dict):
        return {k: expand_env(v) for k, v in value.items()}
    if isinstance(value, list):
        return [expand_env(v) for v in value]
    return value


def load_config(path):
    with open(path, "r", encoding="utf-8") as fh:
        cfg = json.load(fh)
    cfg = expand_env(cfg)

    matrix = cfg.setdefault("matrix", {})
    for key in ("homeserverUrl", "accessToken"):
        if not matrix.get(key):
            raise SystemExit(f"config error: matrix.{key} is required")
    if not cfg.get("routes"):
        raise SystemExit("config error: at least one entry in routes is required")

    for name, route in cfg["routes"].items():
        if not route.get("room"):
            raise SystemExit(f"config error: routes.{name}.room is required")
    return cfg


# --------------------------------------------------------------------------- #
# Metrics
#
# A bridge that stops bridging is SILENT: the rooms simply go quiet, which
# looks exactly like a healthy cluster with nothing to report. Same reasoning
# as the matrix-alerts ServiceMonitor - without this, the failure mode is
# indistinguishable from "no downloads this week".
# --------------------------------------------------------------------------- #


class Metrics:
    def __init__(self):
        self._lock = threading.Lock()
        self.received = {}      # (route, event) -> count
        self.sent = {}          # route -> count
        self.errors = {}        # (route, kind) -> count
        self.dropped = {}       # (route, reason) -> count
        self.uploads = {"ok": 0, "failed": 0, "cached": 0}
        self.last_success = {}  # route -> unix ts
        self.queue_depth = 0

    def incr(self, bucket, key, n=1):
        with self._lock:
            bucket[key] = bucket.get(key, 0) + n

    def mark_success(self, route):
        with self._lock:
            self.last_success[route] = time.time()

    def render(self):
        out = []

        def block(name, help_text, mtype, samples):
            if not samples:
                return
            out.append(f"# HELP {name} {help_text}")
            out.append(f"# TYPE {name} {mtype}")
            out.extend(samples)

        with self._lock:
            block(
                "matrix_arr_webhooks_received_total",
                "Webhook requests accepted, by route and event type.",
                "counter",
                [
                    f'matrix_arr_webhooks_received_total{{route="{r}",event="{e}"}} {v}'
                    for (r, e), v in sorted(self.received.items())
                ],
            )
            block(
                "matrix_arr_messages_sent_total",
                "Messages successfully delivered to a Matrix room.",
                "counter",
                [
                    f'matrix_arr_messages_sent_total{{route="{r}"}} {v}'
                    for r, v in sorted(self.sent.items())
                ],
            )
            block(
                "matrix_arr_errors_total",
                "Failures, by route and kind.",
                "counter",
                [
                    f'matrix_arr_errors_total{{route="{r}",kind="{k}"}} {v}'
                    for (r, k), v in sorted(self.errors.items())
                ],
            )
            block(
                "matrix_arr_events_dropped_total",
                "Events deliberately not delivered, by reason.",
                "counter",
                [
                    f'matrix_arr_events_dropped_total{{route="{r}",reason="{k}"}} {v}'
                    for (r, k), v in sorted(self.dropped.items())
                ],
            )
            block(
                "matrix_arr_media_uploads_total",
                "Poster uploads to the Matrix media repo.",
                "counter",
                [
                    f'matrix_arr_media_uploads_total{{result="{k}"}} {v}'
                    for k, v in sorted(self.uploads.items())
                ],
            )
            block(
                "matrix_arr_last_success_timestamp_seconds",
                "Unix timestamp of the last successful delivery, by route.",
                "gauge",
                [
                    f'matrix_arr_last_success_timestamp_seconds{{route="{r}"}} {v:.0f}'
                    for r, v in sorted(self.last_success.items())
                ],
            )
            block(
                "matrix_arr_queue_depth",
                "Events waiting to be rendered and delivered.",
                "gauge",
                [f"matrix_arr_queue_depth {self.queue_depth}"],
            )
        return "\n".join(out) + "\n"


METRICS = Metrics()


# --------------------------------------------------------------------------- #
# Tiny HTTP helper
# --------------------------------------------------------------------------- #


def http_request(method, url, *, headers=None, body=None, timeout=20, context=None):
    """Return (status, bytes). Never raises on an HTTP error status."""
    req = urllib.request.Request(url, method=method, data=body)
    req.add_header("User-Agent", USER_AGENT)
    for key, value in (headers or {}).items():
        req.add_header(key, value)
    try:
        with urllib.request.urlopen(req, timeout=timeout, context=context) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as exc:
        return exc.code, exc.read()


# --------------------------------------------------------------------------- #
# Value formatting
# --------------------------------------------------------------------------- #


def human_bytes(value):
    try:
        num = float(value)
    except (TypeError, ValueError):
        return None
    # 1024-based with SI-looking labels, which is what the *arr apps and their
    # Discord embeds print. Matching them keeps the two rooms comparable.
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if abs(num) < 1024.0 or unit == "TB":
            return f"{num:.0f} {unit}" if unit == "B" else f"{num:.1f} {unit}"
        num /= 1024.0
    return None


def human_duration(seconds):
    try:
        total = int(float(seconds))
    except (TypeError, ValueError):
        return None
    if total <= 0:
        return None
    hours, rem = divmod(total, 3600)
    minutes, _ = divmod(rem, 60)
    if hours:
        return f"{hours}h {minutes:02d}m"
    return f"{minutes}m"


def human_mbps(value):
    """Bytes per second -> Mbps, the unit a speedtest is quoted in.

    Speedtest-Tracker's `download` and `upload` are the Ookla CLI's
    `bandwidth`, which is BYTES per second despite the name - hence the 8.
    Printed raw, a gigabit line reads '117000000', which is both unreadable
    and off by a factor of eight from the number on the ISP's invoice.

    Decimal mega, not 1024-based, unlike human_bytes above: line rates are
    sold and measured in decimal (a '100 Mbps' line is 100,000,000 bits),
    while file sizes are conventionally binary. Using the binary divisor
    here would under-report every result by 4.8% against speedtest.net's
    own figure for the same run.
    """
    try:
        num = float(value)
    except (TypeError, ValueError):
        return None
    if num < 0:
        return None
    # U+00A0, not a plain space: the number and its unit must not be split
    # across a line break. In a narrow client "58.3 Mbps" wraps to "58.3" /
    # "Mbps", orphaning the unit onto the next line away from its value, and
    # a row of five such fields breaks in five places. A literal non-breaking
    # character survives render_optional's HTML escaping (html.escape leaves
    # U+00A0 alone), and html_to_text already folds it back to a plain space
    # for the plaintext fallback.
    return f"{num * 8 / 1_000_000:.1f}\u00a0Mbps"


# WMO interpretation codes, as sent by the weather providers. Grouped rather
# than enumerated: the distinction between 'slight' and 'moderate' drizzle is
# not worth a line in a notification, and the full table is 28 entries.
_WMO = [
    ((0,), "Clear"),
    ((1, 2, 3), "Cloudy"),
    ((45, 48), "Fog"),
    ((51, 53, 55, 56, 57), "Drizzle"),
    ((61, 63, 65, 66, 67), "Rain"),
    ((71, 73, 75, 77), "Snow"),
    ((80, 81, 82), "Showers"),
    ((85, 86), "Snow showers"),
    ((95, 96, 99), "Thunderstorm"),
]


def weather_code(value):
    try:
        code = int(float(value))
    except (TypeError, ValueError):
        return None
    for codes, label in _WMO:
        if code in codes:
            return label
    return None


FILTERS = {
    "bytes": human_bytes,
    "mbps": human_mbps,
    "weather": weather_code,
    "duration": human_duration,
    "join": lambda v: ", ".join(str(x) for x in v) if isinstance(v, list) else v,
    "upper": lambda v: str(v).upper(),
    "lower": lambda v: str(v).lower(),
    "title": lambda v: str(v).title(),
    "round1": lambda v: f"{float(v):.1f}",
    "int": lambda v: str(int(float(v))),
    "first": lambda v: (v[0] if isinstance(v, list) and v else None),
    "count": lambda v: str(len(v)) if isinstance(v, (list, dict, str)) else None,
    # `raw` opts a value OUT of HTML escaping. Only derived values built by
    # this file (never anything off the wire) should ever use it.
    "raw": lambda v: v,
}


_PLACEHOLDER_RE = re.compile(r"\{([A-Za-z0-9_.\[\]-]+?)((?:\|[a-z0-9_]+)*)\}")


def lookup(ctx, path):
    cur = ctx
    for part in path.split("."):
        if cur is None:
            return None
        if isinstance(cur, dict):
            cur = cur.get(part)
        elif isinstance(cur, list):
            try:
                idx = int(part)
            except ValueError:
                return None
            cur = cur[idx] if -len(cur) <= idx < len(cur) else None
        else:
            return None
    return cur


class Missing(Exception):
    """A placeholder resolved to nothing, so its whole field is dropped."""


def is_empty(value):
    # 0 and False are NOT empty. Sonarr sends customFormatScore=0 constantly
    # and Discord prints it; dropping the field on falsiness would quietly
    # disagree with the other room.
    if value is None:
        return True
    if isinstance(value, (str, list, dict, tuple)) and len(value) == 0:
        return True
    return False


def render_template(template, ctx):
    """Substitute {a.b.c|filter} placeholders. Raise Missing if any is empty.

    Literal text is raw HTML by design (values.yaml writes <code>...</code>);
    substituted VALUES are HTML-escaped unless they pass through |raw. This is
    the same split Go's html/template makes, and it is what stops a release
    title containing '&' or '<' from corrupting the message body.
    """

    def substitute(match):
        path, filter_chain = match.group(1), match.group(2)
        value = lookup(ctx, path)
        escape = True
        for name in [f for f in filter_chain.split("|") if f]:
            func = FILTERS.get(name)
            if func is None:
                raise Missing(f"unknown filter '{name}'")
            if name == "raw":
                escape = False
                continue
            if value is None:
                break
            try:
                value = func(value)
            except (TypeError, ValueError):
                value = None
        if is_empty(value):
            raise Missing(path)
        text = str(value)
        return html.escape(text, quote=False) if escape else text

    return _PLACEHOLDER_RE.sub(substitute, template)


def render_optional(template, ctx):
    try:
        return render_template(template, ctx)
    except Missing:
        return None


# --------------------------------------------------------------------------- #
# Payload normalisation
#
# Sonarr, Radarr, Lidarr and Prowlarr each nest their subject differently
# (series+episodes / movie / artist+albums / nothing). Everything downstream
# reads the `_` namespace instead, so one shared field list in values.yaml
# works for all of them.
# --------------------------------------------------------------------------- #


def pick_image(images, cover_types):
    if not isinstance(images, list):
        return None
    for wanted in cover_types:
        for image in images:
            if not isinstance(image, dict):
                continue
            if (image.get("coverType") or "").lower() == wanted:
                url = image.get("remoteUrl") or image.get("url")
                if url and str(url).startswith(("http://", "https://")):
                    return url
    return None


def extract_rating(ratings):
    """Pull a 0-10 rating out of the three shapes the *arr apps use.

    ⚠️ They genuinely differ, and the difference is invisible until a field
    goes missing from a message:

      Sonarr/Lidarr  {"votes": 171263, "value": 8.6}
      Radarr         {"imdb": {"value": 7.2}, "tmdb": {...}, "metacritic": {...}}
      some versions  [{"value": 8.6}]

    Radarr's is the trap: it has no top-level "value", so reading one returns
    None and every film silently loses its rating.

    A 0 is 'unrated' in all three, not a real score - Lidarr reports
    {"votes": 0, "value": 0} for anything MusicBrainz has no votes on.
    """
    if isinstance(ratings, list):
        ratings = ratings[0] if ratings else None
    if not isinstance(ratings, dict):
        return None
    if isinstance(ratings.get("value"), (int, float)):
        return ratings["value"] or None
    # Radarr, in preference order. metacritic and rottenTomatoes are 0-100
    # scales, so mixing them in beside an 8.6 would be meaningless.
    for source in ("imdb", "tmdb", "trakt"):
        nested = ratings.get(source)
        if isinstance(nested, dict) and isinstance(nested.get("value"), (int, float)):
            if nested["value"]:
                return nested["value"]
    return None


def link(label, url):
    return f'<a href="{html.escape(url, quote=True)}">{html.escape(label)}</a>'


def render_links(pairs):
    return " / ".join(link(label, url) for label, url in pairs)


def episode_range(episodes):
    """'1x07' for one episode, '1x07-09' for a multi-episode release."""
    if not episodes:
        return None
    seasons = {e.get("seasonNumber") for e in episodes if e.get("seasonNumber") is not None}
    numbers = sorted(e.get("episodeNumber") for e in episodes if e.get("episodeNumber") is not None)
    if not numbers or len(seasons) != 1:
        return None
    season = seasons.pop()
    if len(numbers) == 1:
        return f"{season}x{numbers[0]:02d}"
    return f"{season}x{numbers[0]:02d}-{numbers[-1]:02d}"


def derive(payload):
    """Build the `_` namespace: one shape regardless of which *arr sent it."""
    d = {
        "event": event_type(payload),
        "instance": payload.get("instanceName") or payload.get("ServerName") or "",
        "app": "",
        "kind": "",
        # The word for the thing this event is about - Episode / Movie / Album.
        # It exists so ONE shared event template in values.yaml can render
        # "{_.noun} Grabbed" for all three apps instead of the field list being
        # copied per route and drifting.
        "noun": "",
        "title": "",
        "subtitle": "",
        # Two artworks, deliberately distinguished. Discord shows the portrait
        # poster as a small corner thumbnail and the landscape still as the
        # large image at the bottom. Matrix cannot float a thumbnail, so only
        # one can be shown - and a 680x1000 poster as the main image dominates
        # the timeline, which is what the first attempt got wrong.
        "poster": None,
        "fanart": None,
        "links": "",
        # The primary external link. Discord makes the embed title itself a
        # hyperlink to it, which is worth copying: it turns the one line
        # everybody reads into the shortcut everybody wants.
        "url": None,
        "genres": "",
        "rating": None,
        "size": None,
        "overview": "",
        "year": None,
        "upgrade": bool(payload.get("isUpgrade")),
    }

    series = payload.get("series") or {}
    movie = payload.get("movie") or payload.get("remoteMovie") or {}
    artist = payload.get("artist") or {}
    albums = payload.get("albums") or []
    author = payload.get("author") or {}
    books = payload.get("books") or []
    episodes = payload.get("episodes") or []
    release = payload.get("release") or {}

    links = []

    if series:
        d["app"], d["kind"], d["noun"] = "Sonarr", "series", "Episode"
        d["year"] = series.get("year")
        d["genres"] = ", ".join(series.get("genres") or [])
        d["poster"] = pick_image(series.get("images"), ("poster",))
        d["fanart"] = pick_image(series.get("images"), ("fanart", "banner", "screenshot"))
        parts = [series.get("title") or ""]
        span = episode_range(episodes)
        if span:
            parts.append(span)
        titles = [e.get("title") for e in episodes if e.get("title")]
        if titles:
            parts.append(" + ".join(titles) if len(titles) <= 2 else f"{len(titles)} episodes")
        d["title"] = " - ".join(p for p in parts if p)
        d["subtitle"] = series.get("title") or ""
        if episodes and episodes[0].get("overview"):
            d["overview"] = episodes[0]["overview"]
        if series.get("tvdbId"):
            links.append(("TVDB", f"https://thetvdb.com/?tab=series&id={series['tvdbId']}"))
            links.append(("Trakt", f"https://trakt.tv/search/tvdb/{series['tvdbId']}?id_type=show"))
        if series.get("imdbId"):
            links.append(("IMDb", f"https://www.imdb.com/title/{series['imdbId']}/"))

    elif movie:
        d["app"], d["kind"], d["noun"] = "Radarr", "movie", "Movie"
        d["year"] = movie.get("year")
        d["genres"] = ", ".join(movie.get("genres") or [])
        d["poster"] = pick_image(movie.get("images"), ("poster",))
        d["fanart"] = pick_image(movie.get("images"), ("fanart", "banner", "screenshot"))
        d["title"] = f"{movie.get('title', '')} ({movie['year']})" if movie.get("year") else movie.get("title", "")
        d["subtitle"] = movie.get("originalTitle") or ""
        d["overview"] = movie.get("overview") or ""
        if movie.get("tmdbId"):
            links.append(("TMDB", f"https://www.themoviedb.org/movie/{movie['tmdbId']}"))
            links.append(("Trakt", f"https://trakt.tv/search/tmdb/{movie['tmdbId']}?id_type=movie"))
        if movie.get("imdbId"):
            links.append(("IMDb", f"https://www.imdb.com/title/{movie['imdbId']}/"))

    elif artist:
        d["app"], d["kind"], d["noun"] = "Lidarr", "music", "Album"
        d["genres"] = ", ".join(artist.get("genres") or [])
        # Cover art is square, so it works as the large image in a way a
        # portrait poster does not.
        d["poster"] = pick_image(artist.get("images"), ("cover", "poster"))
        d["fanart"] = pick_image(artist.get("images"), ("fanart", "banner"))
        album_titles = [a.get("title") for a in albums if a.get("title")]
        name = artist.get("name") or artist.get("artistName") or ""
        d["title"] = f"{name} - {', '.join(album_titles)}" if album_titles else name
        d["subtitle"] = name
        if albums:
            d["poster"] = pick_image(albums[0].get("images"), ("cover", "poster", "disc")) or d["poster"]
            d["overview"] = albums[0].get("overview") or ""
        mbid = artist.get("mbId") or artist.get("foreignArtistId")
        if mbid:
            links.append(("MusicBrainz", f"https://musicbrainz.org/artist/{mbid}"))

    elif author:
        # Bookshelf, the maintained Readarr fork. Same envelope as the others,
        # with author/books where Lidarr has artist/albums.
        d["app"], d["kind"], d["noun"] = "Bookshelf", "book", "Book"
        d["genres"] = ", ".join(author.get("genres") or [])
        d["poster"] = pick_image(author.get("images"), ("cover", "poster"))
        d["fanart"] = pick_image(author.get("images"), ("fanart", "banner"))
        name = author.get("authorName") or author.get("name") or ""
        book_titles = [b.get("title") for b in books if b.get("title")]
        d["title"] = f"{name} - {', '.join(book_titles)}" if book_titles else name
        d["subtitle"] = name
        if books:
            first = books[0]
            d["poster"] = pick_image(first.get("images"), ("cover", "poster")) or d["poster"]
            d["overview"] = first.get("overview") or ""
            if first.get("goodreadsId"):
                links.append((
                    "Goodreads",
                    f"https://www.goodreads.com/book/show/{first['goodreadsId']}",
                ))
        # The tag selects the metadata provider, so the author id is a
        # Goodreads id on :hardcover and a Goodreads id on :softcover alike -
        # see the bookshelf entry in apps/local-applicationset.yaml.
        if author.get("foreignAuthorId"):
            links.append((
                "Author",
                f"https://www.goodreads.com/author/show/{author['foreignAuthorId']}",
            ))

    elif payload.get("ItemId"):
        # Jellyfin's webhook plugin, posting its OWN payload. Flat PascalCase
        # keys, no nested subject, and artwork served by the media server
        # itself rather than a metadata provider - so it is the local copy,
        # the one the viewer is about to watch.
        d["app"], d["kind"], d["noun"] = "Jellyfin", "jellyfin", "Item"
        d["year"] = payload.get("Year")
        d["overview"] = payload.get("Overview") or ""
        name = payload.get("Name") or ""
        series_name = payload.get("SeriesName")
        if series_name:
            season = payload.get("SeasonNumber00") or payload.get("SeasonNumber")
            episode = payload.get("EpisodeNumber00") or payload.get("EpisodeNumber")
            if season is not None and episode is not None:
                d["title"] = f"{series_name} - S{season}E{episode} - {name}"
            else:
                d["title"] = f"{series_name} - {name}"
            d["noun"] = "Episode"
        else:
            d["title"] = f"{name} ({payload['Year']})" if payload.get("Year") else name
            d["noun"] = payload.get("ItemType") or "Item"
        if payload.get("Provider_imdb"):
            links.append(("IMDb", f"https://www.imdb.com/title/{payload['Provider_imdb']}/"))
        if payload.get("Provider_tmdb"):
            links.append(("TMDB", f"https://www.themoviedb.org/movie/{payload['Provider_tmdb']}"))
        if payload.get("Provider_tvdb"):
            links.append(("TVDB", f"https://thetvdb.com/?tab=series&id={payload['Provider_tvdb']}"))

    elif release.get("releaseTitle") or release.get("title"):
        # Prowlarr grabs a release directly: no series, movie, artist or
        # author anywhere in the payload, just the release. Without this the
        # message would render with an empty title and be dropped as empty.
        d["app"] = payload.get("instanceName") or "Prowlarr"
        d["kind"], d["noun"] = "release", "Release"
        d["title"] = release.get("releaseTitle") or release.get("title") or ""

    else:
        # Health, ApplicationUpdate, Test, and anything else that carries no
        # subject at all.
        d["app"] = payload.get("instanceName") or "arr"
        d["kind"] = "system"
        d["title"] = payload.get("message") or payload.get("eventType") or ""

    for source in (series, movie, albums[0] if albums else {}, books[0] if books else {},
                   artist, author):
        rating = extract_rating((source or {}).get("ratings"))
        if rating is not None:
            d["rating"] = rating
            break

    if release.get("size"):
        d["size"] = human_bytes(release["size"])
    elif payload.get("fileSize"):
        d["size"] = human_bytes(payload["fileSize"])

    d["links"] = render_links(links)
    d["url"] = links[0][1] if links else None
    return d


def event_type(payload):
    """The sender's own name for this event.

    `eventType` is the *arr field. `NotificationType` is Jellyfin's, and
    accepting it is what lets Jellyfin post its OWN payload rather than a
    hand-written JSON template - which matters more than it looks: the plugin
    templates are Handlebars with no JSON-escaping helper, so an item titled
    'The "Best" Show' produces invalid JSON and the notification is lost.
    """
    return payload.get("eventType") or payload.get("NotificationType") or ""


def event_key(payload, derived):
    """Choose which `events` entry renders this payload.

    'Download' is the *arr word for an import, and the same event type carries
    both a first import and a quality upgrade. Those deserve different
    headings, so an isUpgrade=true Download is looked up as 'Upgrade' first.

    A payload carrying `error` is looked up as 'Failed' first, whatever its
    event type. Senders that report a failure in-band rather than as their own
    event type - Speedtest-Tracker posts the same result object either way,
    with the measurements null and `error` set - would otherwise render
    through the success template, where every measurement field drops as
    empty and the message arrives as a bare heading with no reason in it.
    That is the one notification most worth reading.
    """
    base = event_type(payload) or "Unknown"
    if payload.get("error"):
        return ["Failed", base]
    if base == "Download" and derived.get("upgrade"):
        return ["Upgrade", base]
    return [base]


# --------------------------------------------------------------------------- #
# Message rendering
# --------------------------------------------------------------------------- #

_TAG_RE = re.compile(r"<[^>]+>")
# ⚠️ OPENING block tags break too, not just closing ones. The markup is emitted
# without whitespace between elements, so matching only `</p>` and `</h4>`
# concatenates a block onto whatever preceded it - the fallback text came out
# as "Sonarr1883 - 1x07" and "IDMQuality FLAC", which is what a client with no
# HTML support would have shown.
_BREAK_RE = re.compile(
    r"<br\s*/?>|</?p>|</?li>|</?blockquote>|</?h[1-6]>|</?tr>|</?div>|</?pre>",
    re.I,
)


def html_to_text(markup):
    text = _BREAK_RE.sub("\n", markup)
    text = _TAG_RE.sub("", text)
    text = html.unescape(text)
    # &nbsp; survives unescape as U+00A0 and would leave ragged trailing space
    # in the plain-text fallback.
    text = text.replace("\u00a0", " ")
    lines = [re.sub(r"[ \t]{2,}", " ", line).strip() for line in text.split("\n")]
    return "\n".join(line for line in lines if line).strip()


def scaled_dimensions(info, max_width):
    width, height = info.get("w"), info.get("h")
    if not width or not height:
        return ""
    if width > max_width:
        height = max(1, int(height * max_width / width))
        width = max_width
    return f' width="{width}" height="{height}"'


def build_message(spec, payload, derived, style=None, image=None):
    """Render one event into (html, plaintext).

    The shape is a deliberate imitation of a Discord embed, within what Matrix
    actually permits. Clients sanitise formatted_body against a fixed tag list
    and **strip style= entirely**, so there is no CSS here: no padding, no
    flex, no background panel, and no way to colour the blockquote rule. The
    levers that do survive are typographic, and this uses all of them:

      <h4>          real size AND weight for the title - the single biggest
                    difference from a flat message. This is why a first attempt
                    with <strong> everywhere reads as a log line: <strong> is
                    the only weight Matrix has, so using it for all of title,
                    labels and headings flattens the whole message to one level.
      <font color>  the accent on the title, and a muted grey for labels and
                    secondary text. Grey-on-default is what separates a label
                    from its value without making the label shout.
      <p>           paragraph margins. <br/> gives a single cramped line break;
                    <p> is the only vertical spacing available.
      <code>        a monospace chip with a background tint, the nearest thing
                    to Discord's fenced release block.
      <img w/h>     honoured by Element, so the artwork can be sized instead of
                    arriving full-bleed.

    Colours are chosen to survive BOTH themes. Anything near-white is
    unreadable on the light theme and anything near-black is unreadable on the
    dark one, so secondary text is a mid grey that clears 4:1 against both.
    """
    style = style or {}
    ctx = dict(payload)
    ctx["_"] = derived

    accent = spec.get("color") or style.get("accentColor") or "#7289da"
    muted_color = style.get("mutedColor") or "#7c8794"
    label_color = style.get("labelColor") or muted_color
    label_bold = style.get("labelBold", True)
    separator = style.get("separator") or "&nbsp;&nbsp;·&nbsp;&nbsp;"
    title_tag = style.get("titleTag") or "h4"

    def tint(text, color):
        return f'<font color="{html.escape(color, quote=True)}">{text}</font>'

    def muted(text):
        return tint(text, muted_color)

    def label_markup(text):
        text = html.escape(text)
        if label_bold:
            text = f"<strong>{text}</strong>"
        return tint(text, label_color)

    # (markup, is_block). Block elements bring their own margins, so inserting
    # a <br/> next to one would open a blank line.
    lead = []

    heading = render_optional(spec.get("heading") or "", ctx) if spec.get("heading") else None
    if heading:
        lead.append((muted(f"<strong>{heading}</strong>"), False))

    title = render_optional(spec.get("title") or "{_.title}", ctx)
    if title:
        # Discord makes the embed title a link to the metadata source. Copying
        # that is free here and removes the reason to go hunting in the Links
        # row for the one link anybody actually clicks.
        #
        # ⚠️ The <a> goes INSIDE the heading, not around it. Element renders an
        # anchor wrapping a block element as a bare link and loses the heading
        # size entirely - which defeats the point of using a heading at all.
        url = render_optional(spec.get("titleUrl") or "{_.url}", ctx)
        inner = tint(title, accent)
        if url:
            # ⚠️ unescape BEFORE escaping into the attribute. render_optional
            # already HTML-escaped the value, so escaping again turned
            # "?tab=series&id=453028" into "&amp;amp;id=453028" and produced a
            # link that 404s - visibly fine in the timeline, broken on click.
            inner = f'<a href="{html.escape(html.unescape(url), quote=True)}">{inner}</a>'
        lead.append((f"<{title_tag}>{inner}</{title_tag}>", True))

    subtitle = render_optional(spec.get("subtitle") or "", ctx) if spec.get("subtitle") else None
    if subtitle:
        lead.append((f"<strong>{subtitle}</strong>", False))

    # meta may be a list of segments. It has to be, because render_optional is
    # all-or-nothing: written as one string, "{_.genres} · ★ {_.rating}" loses
    # the genres too on anything with no rating - which is every Lidarr album.
    meta_spec = spec.get("meta")
    if meta_spec:
        segments = meta_spec if isinstance(meta_spec, list) else [meta_spec]
        rendered = [r for r in (render_optional(s, ctx) for s in segments) if r]
        if rendered:
            lead.append((muted(separator.join(rendered)), False))

    head_markup = ""
    for markup, is_block in lead:
        if head_markup and not is_block and not _ends_with_block(head_markup):
            head_markup += "<br/>"
        head_markup += markup

    # Fields. Consecutive `inline: true` entries are joined onto ONE line,
    # which is how Discord lays out its own short fields side by side - and
    # the reason Quality/Size/Group do not each need a row of their own.
    rows = []          # (markup, is_block)
    pending = []

    def flush():
        if pending:
            rows.append((separator.join(pending), False))
            pending.clear()

    for field in spec.get("fields") or []:
        if not isinstance(field, dict) or not field.get("value"):
            continue
        value = render_optional(field["value"], ctx)
        if value is None:
            continue
        field_style = field.get("style")
        label = field.get("label")

        if field_style == "codeblock":
            # A real fenced block, as Discord uses for the release name.
            # Release titles run to 200 characters on anime - inline <code>
            # wraps them mid-token into an unreadable ribbon.
            #
            # ⚠️ <pre> must NOT be wrapped in <p>: block-inside-paragraph is
            # invalid, and browsers close the <p> early, which reorders the
            # message.
            block = f"<pre><code>{value}</code></pre>"
            flush()
            if label:
                rows.append((label_markup(label), False))
            rows.append((block, True))
            continue

        # Outside <pre>, HTML collapses a real newline to a space. Unraid's
        # DESCRIPTION is the sender that carries them (its agent unescapes
        # Unraid's <br> convention - see scripts/unraid/Matrix.sh), and
        # without this a multi-line description arrives as one run-on line.
        # Safe after render_optional, which has already HTML-escaped the
        # value, so this cannot introduce a tag the sender controls.
        value = value.replace("\n", "<br/>")

        if field_style == "code":
            value = f"<code>{value}</code>"
        elif field_style == "muted":
            value = muted(value)
        if label:
            value = label_markup(label) + "&nbsp;" + value
        if field.get("inline"):
            pending.append(value)
        else:
            flush()
            rows.append((value, False))
    flush()

    if not head_markup and not rows:
        return None, None

    body = head_markup + "".join(
        markup if is_block else f"<p>{markup}</p>" for markup, is_block in rows
    )

    if image:
        dims = scaled_dimensions(image["info"], int(style.get("imageWidth") or 480))
        alt = html.escape(title or "artwork", quote=True)
        img = f'<img src="{html.escape(image["mxc"], quote=True)}"{dims} alt="{alt}"/>'
        if image.get("link"):
            img = f'<a href="{html.escape(image["link"], quote=True)}">{img}</a>'
        body += f"<p>{img}</p>"

    # blockquote indents and draws a left rule - the closest Matrix gets to the
    # embed's edge. The rule takes the theme's colour, not the accent: no
    # attribute on blockquote is allowed through the sanitiser.
    if style.get("frame", True):
        body = f"<blockquote>{body}</blockquote>"
    return body, html_to_text(body)


_BLOCK_END_RE = re.compile(r"</(?:h[1-6]|p|blockquote|div|ul|ol|table|pre)>$", re.I)


def _ends_with_block(markup):
    return bool(_BLOCK_END_RE.search(markup))


# --------------------------------------------------------------------------- #
# Image dimension sniffing
#
# Element sizes the thumbnail from info.w/info.h and reflows the timeline when
# they are absent. Pillow is not in the stdlib, so read the handful of header
# bytes that actually matter.
# --------------------------------------------------------------------------- #


def image_size(data):
    try:
        if data[:8] == b"\x89PNG\r\n\x1a\n":
            width, height = struct.unpack(">II", data[16:24])
            return int(width), int(height)
        if data[:2] == b"\xff\xd8":  # JPEG
            i, n = 2, len(data)
            while i < n - 9:
                if data[i] != 0xFF:
                    i += 1
                    continue
                marker = data[i + 1]
                if marker in (0xD8, 0xD9) or 0xD0 <= marker <= 0xD7:
                    i += 2
                    continue
                seglen = struct.unpack(">H", data[i + 2:i + 4])[0]
                if 0xC0 <= marker <= 0xCF and marker not in (0xC4, 0xC8, 0xCC):
                    height, width = struct.unpack(">HH", data[i + 5:i + 9])
                    return int(width), int(height)
                i += 2 + seglen
        if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
            chunk = data[12:16]
            if chunk == b"VP8X":
                width = int.from_bytes(data[24:27], "little") + 1
                height = int.from_bytes(data[27:30], "little") + 1
                return width, height
            if chunk == b"VP8 ":
                width = struct.unpack("<H", data[26:28])[0] & 0x3FFF
                height = struct.unpack("<H", data[28:30])[0] & 0x3FFF
                return width, height
    except (struct.error, IndexError, ValueError):
        pass
    return None, None


# --------------------------------------------------------------------------- #
# Matrix client
# --------------------------------------------------------------------------- #


class MatrixClient:
    def __init__(self, cfg):
        matrix = cfg["matrix"]
        self.base = matrix["homeserverUrl"].rstrip("/")
        self.token = matrix["accessToken"]
        self.timeout = int(matrix.get("timeoutSeconds", 20))
        self.retries = int(matrix.get("retries", 3))

        media = cfg.get("media") or {}
        self.media_enabled = media.get("enabled", True)
        self.media_max_bytes = int(media.get("maxBytes", 12 * 1024 * 1024))
        self.media_timeout = int(media.get("timeoutSeconds", 15))
        cache_size = int(media.get("cacheSize", 512))

        self._joined = set()
        self._join_lock = threading.Lock()
        self._mxc_cache = OrderedDict()
        self._mxc_cache_size = cache_size
        self._cache_lock = threading.Lock()
        self._ssl = ssl.create_default_context()

    # -- plumbing ---------------------------------------------------------- #

    def _auth(self):
        return {"Authorization": f"Bearer {self.token}"}

    def _client_json(self, method, path, payload=None):
        url = f"{self.base}{path}"
        body = json.dumps(payload).encode() if payload is not None else None
        headers = self._auth()
        if body is not None:
            headers["Content-Type"] = "application/json"
        status, raw = http_request(method, url, headers=headers, body=body, timeout=self.timeout)
        try:
            parsed = json.loads(raw or b"{}")
        except json.JSONDecodeError:
            parsed = {"raw": (raw or b"").decode("utf-8", "replace")[:400]}
        return status, parsed

    # -- rooms ------------------------------------------------------------- #

    def ensure_joined(self, room_id):
        with self._join_lock:
            if room_id in self._joined:
                return
        status, body = self._client_json("POST", f"/_matrix/client/v3/join/{urllib.parse.quote(room_id, safe='')}")
        if status == 200:
            LOG.info("joined room %s", room_id)
        elif body.get("errcode") == "M_FORBIDDEN":
            # Already a member, or genuinely not invited. Sending will say
            # which; failing here would block a room the bot is already in.
            LOG.debug("join %s returned M_FORBIDDEN (likely already joined)", room_id)
        else:
            LOG.warning("join %s failed: %s %s", room_id, status, body.get("error", ""))
        with self._join_lock:
            self._joined.add(room_id)

    # -- media ------------------------------------------------------------- #

    def _cache_get(self, url):
        with self._cache_lock:
            if url in self._mxc_cache:
                self._mxc_cache.move_to_end(url)
                return self._mxc_cache[url]
        return None

    def _cache_put(self, url, value):
        with self._cache_lock:
            self._mxc_cache[url] = value
            self._mxc_cache.move_to_end(url)
            while len(self._mxc_cache) > self._mxc_cache_size:
                self._mxc_cache.popitem(last=False)

    def upload_remote_image(self, url):
        """Fetch a poster and mirror it into the homeserver. Returns a dict or None.

        Cached by source URL: every episode of a series carries the same poster,
        so without this a weekly show re-uploads the same JPEG all season.
        """
        if not self.media_enabled or not url:
            return None

        cached = self._cache_get(url)
        if cached is not None:
            METRICS.incr(METRICS.uploads, "cached")
            return cached or None

        try:
            status, data = http_request("GET", url, timeout=self.media_timeout, context=self._ssl)
        except (urllib.error.URLError, ssl.SSLError, TimeoutError, OSError) as exc:
            LOG.warning("poster fetch failed for %s: %s", url, exc)
            METRICS.incr(METRICS.uploads, "failed")
            self._cache_put(url, False)
            return None

        if status != 200 or not data:
            LOG.warning("poster fetch returned %s for %s", status, url)
            METRICS.incr(METRICS.uploads, "failed")
            self._cache_put(url, False)
            return None
        if len(data) > self.media_max_bytes:
            LOG.info("poster %s is %d bytes, over the %d limit - skipping",
                     url, len(data), self.media_max_bytes)
            self._cache_put(url, False)
            return None

        mimetype = {
            b"\x89PNG": "image/png",
            b"\xff\xd8\xff": "image/jpeg",
        }.get(data[:4], None) or ("image/webp" if data[:4] == b"RIFF" else "image/jpeg")

        filename = os.path.basename(urllib.parse.urlparse(url).path) or "poster.jpg"
        upload_url = (
            f"{self.base}/_matrix/media/v3/upload?"
            + urllib.parse.urlencode({"filename": filename})
        )
        headers = self._auth()
        headers["Content-Type"] = mimetype
        status, raw = http_request(
            "POST", upload_url, headers=headers, body=data, timeout=self.timeout
        )
        if status != 200:
            LOG.warning("media upload failed: %s %s", status, (raw or b"")[:200])
            METRICS.incr(METRICS.uploads, "failed")
            self._cache_put(url, False)
            return None

        content_uri = json.loads(raw).get("content_uri")
        if not content_uri:
            METRICS.incr(METRICS.uploads, "failed")
            self._cache_put(url, False)
            return None

        width, height = image_size(data)
        info = {"mimetype": mimetype, "size": len(data)}
        if width and height:
            info["w"], info["h"] = width, height
        result = {"mxc": content_uri, "info": info, "filename": filename}
        METRICS.incr(METRICS.uploads, "ok")
        self._cache_put(url, result)
        return result

    # -- sending ----------------------------------------------------------- #

    def send(self, room_id, content):
        self.ensure_joined(room_id)
        room = urllib.parse.quote(room_id, safe="")
        for attempt in range(1, self.retries + 1):
            txn = uuid.uuid4().hex
            path = f"/_matrix/client/v3/rooms/{room}/send/m.room.message/{txn}"
            status, body = self._client_json("PUT", path, content)
            if status == 200:
                return True
            if status == 429:
                delay = body.get("retry_after_ms", 2000) / 1000.0
                LOG.info("rate limited, retrying in %.1fs", delay)
                time.sleep(min(delay, 30))
                continue
            if 500 <= status < 600:
                time.sleep(min(2 ** attempt, 15))
                continue
            LOG.error("send to %s failed: %s %s", room_id, status, body.get("error", body))
            return False
        LOG.error("send to %s gave up after %d attempts", room_id, self.retries)
        return False


# --------------------------------------------------------------------------- #
# Dispatch
# --------------------------------------------------------------------------- #


class Dispatcher:
    def __init__(self, cfg, client):
        self.cfg = cfg
        self.client = client
        self.events = cfg.get("events") or {}
        self.routes = cfg["routes"]
        self.style = cfg.get("style") or {}
        self.image_mode = (cfg.get("media") or {}).get("mode", "inline")

    def spec_for(self, route_name, payload, derived):
        """Resolve the event template, shallow-merging any per-route override.

        Shallow on purpose: a route that only wants a different colour writes
        `color:` and inherits the field list, while a route that writes
        `fields:` replaces it wholesale. Deep-merging a LIST would make
        "remove one field" unexpressible.
        """
        route = self.routes[route_name]
        overrides = route.get("events") or {}
        for key in event_key(payload, derived):
            base, override = self.events.get(key), overrides.get(key)
            if base is None and override is None:
                continue
            return key, {**(base or {}), **(override or {})}
        base = self.events.get("default")
        override = overrides.get("default")
        if base is None and override is None:
            return payload.get("eventType") or "Unknown", None
        return payload.get("eventType") or "Unknown", {**(base or {}), **(override or {})}

    def handle(self, route_name, payload):
        route = self.routes[route_name]
        derived = derive(payload)
        key, spec = self.spec_for(route_name, payload, derived)

        if spec is None:
            METRICS.incr(METRICS.dropped, (route_name, "no_template"))
            LOG.info("route=%s event=%s has no template - dropped", route_name, key)
            return False
        if spec.get("enabled") is False:
            METRICS.incr(METRICS.dropped, (route_name, "disabled"))
            LOG.debug("route=%s event=%s disabled", route_name, key)
            return False

        media = self._artwork(spec, payload, derived)
        # The image is rendered INSIDE formatted_body in inline mode, so it has
        # to be resolved before the message is built rather than bolted on
        # after.
        inline_image = media if self.image_mode == "inline" else None
        markup, text = build_message(spec, payload, derived, self.style, inline_image)
        if not markup:
            METRICS.incr(METRICS.dropped, (route_name, "empty"))
            LOG.info("route=%s event=%s rendered empty - dropped", route_name, key)
            return False

        content = self._content(markup, text, media)
        ok = self.client.send(route["room"], content)
        if ok:
            METRICS.incr(METRICS.sent, route_name)
            METRICS.mark_success(route_name)
            LOG.info("route=%s event=%s delivered%s", route_name, key,
                     " with artwork" if media else "")
        else:
            METRICS.incr(METRICS.errors, (route_name, "send"))
        return ok

    def _artwork(self, spec, payload, derived):
        """Resolve which artwork to show, if any.

        `image:` in values.yaml takes:
          'fanart' / 'poster'  a key of the derived namespace
          'none' / false       no artwork
          '{a.b.c}'            a PLACEHOLDER resolving to a URL in the payload

        The placeholder form is what lets non-*arr senders work. seerr and
        Jellyfin post their own JSON with the artwork as a plain field, and
        they have no `images[].coverType` list for pick_image() to walk.
        """
        if self.image_mode == "none":
            return None
        wanted = spec.get("image", "fanart")
        if wanted in (False, None, "none"):
            return None
        if wanted is True:
            wanted = "fanart"

        if isinstance(wanted, str) and "{" in wanted:
            ctx = dict(payload)
            ctx["_"] = derived
            url = render_optional(wanted, ctx)
            # render_optional HTML-escapes, which would corrupt a query string
            # - "&size=1" becomes "&amp;size=1" and the fetch 404s.
            url = html.unescape(url) if url else None
            if url and not str(url).startswith(("http://", "https://")):
                url = None
        else:
            # Landscape art is preferred but is not always present - TheTVDB
            # has fanart for most series and none for some. Falling back to the
            # poster beats a message that silently loses its artwork.
            url = derived.get(wanted) or derived.get("fanart") or derived.get("poster")
        return self.client.upload_remote_image(url) if url else None

    def _content(self, markup, text, media):
        if media and self.image_mode == "inline":
            # The <img> is already inside formatted_body, so this is a plain
            # m.text event. Clients that ignore formatted_body fall back to the
            # text, which is the right trade: the artwork is decoration, the
            # fields are the message.
            return {
                "msgtype": "m.text",
                "body": text,
                "format": "org.matrix.custom.html",
                "formatted_body": markup,
            }
        if media and self.image_mode == "caption":
            # One event carrying both poster and rich text (MSC2530). `body` is
            # the caption because `filename` is present and differs from it, so
            # a client that ignores formatted_body still shows the text rather
            # than just a bare image.
            return {
                "msgtype": "m.image",
                "url": media["mxc"],
                "filename": media["filename"],
                "body": text,
                "format": "org.matrix.custom.html",
                "formatted_body": markup,
                "info": media["info"],
            }
        return {
            "msgtype": "m.text",
            "body": text,
            "format": "org.matrix.custom.html",
            "formatted_body": markup,
        }


# --------------------------------------------------------------------------- #
# HTTP server
# --------------------------------------------------------------------------- #


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = USER_AGENT

    # Injected by serve()
    cfg = None
    dispatcher = None
    work_queue = None

    def log_message(self, fmt, *args):  # noqa: A003 - BaseHTTPRequestHandler API
        LOG.debug("%s - %s", self.address_string(), fmt % args)

    def _reply(self, status, body=b"", content_type="text/plain; charset=utf-8"):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if body:
            self.wfile.write(body)

    def _authorised(self):
        http_cfg = self.cfg.get("http") or {}
        user = http_cfg.get("basicUsername")
        password = http_cfg.get("basicPassword")
        if not user and not password:
            return True
        header = self.headers.get("Authorization", "")
        if not header.startswith("Basic "):
            return False
        try:
            decoded = base64.b64decode(header[6:]).decode("utf-8", "replace")
        except (binascii.Error, ValueError):
            return False
        got_user, _, got_password = decoded.partition(":")
        return hmac.compare_digest(got_user, user or "") and hmac.compare_digest(
            got_password, password or ""
        )

    def do_GET(self):  # noqa: N802 - BaseHTTPRequestHandler API
        path = urllib.parse.urlparse(self.path).path.rstrip("/") or "/"
        http_cfg = self.cfg.get("http") or {}
        if path == (http_cfg.get("metricsPath") or "/metrics").rstrip("/"):
            self._reply(200, METRICS.render().encode())
            return
        if path in ("/healthz", "/"):
            self._reply(200, b"ok\n")
            return
        self._reply(404, b"not found\n")

    def do_POST(self):  # noqa: N802 - BaseHTTPRequestHandler API
        http_cfg = self.cfg.get("http") or {}
        prefix = (http_cfg.get("pathPrefix") or "/arr").rstrip("/")
        path = urllib.parse.urlparse(self.path).path.rstrip("/")

        if not path.startswith(prefix + "/"):
            self._reply(404, b"not found\n")
            return
        route_name = path[len(prefix) + 1:]
        if route_name not in self.dispatcher.routes:
            self._reply(404, f"unknown route '{route_name}'\n".encode())
            return
        if not self._authorised():
            self.send_response(401)
            self.send_header("WWW-Authenticate", 'Basic realm="matrix-arr"')
            self.send_header("Content-Length", "0")
            self.end_headers()
            return

        length = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(length) if length else b"{}"
        try:
            payload = json.loads(raw or b"{}")
        except json.JSONDecodeError as exc:
            METRICS.incr(METRICS.errors, (route_name, "bad_json"))
            self._reply(400, f"invalid json: {exc}\n".encode())
            return
        if not isinstance(payload, dict):
            self._reply(400, b"expected a json object\n")
            return

        event = payload.get("eventType") or "Unknown"
        METRICS.incr(METRICS.received, (route_name, event))
        # The *arr webhook schemas are versioned only by the app's release
        # notes, and a field that quietly disappears shows up here as a row
        # missing from a message rather than as an error. LOG_LEVEL=debug for
        # one event is the fastest way to see what was actually sent.
        LOG.debug("route=%s event=%s payload=%s", route_name, event,
                  json.dumps(payload, separators=(",", ":"))[:4000])

        # Test events are handled INLINE so the *arr's "Test" button reports
        # the truth. Everything else is queued: a poster fetch can take
        # seconds, and the *arr webhook client times out long before a slow
        # CDN does, which would turn one slow grab into a retry storm.
        if event == "Test":
            ok = False
            try:
                ok = self.dispatcher.handle(route_name, payload)
            except Exception:  # noqa: BLE001 - a test must never kill the thread
                LOG.exception("test event failed")
                METRICS.incr(METRICS.errors, (route_name, "render"))
            if ok:
                self._reply(200, b"delivered\n")
            else:
                self._reply(502, b"could not deliver to matrix\n")
            return

        try:
            self.work_queue.put_nowait((route_name, payload))
            METRICS.queue_depth = self.work_queue.qsize()
        except queue.Full:
            METRICS.incr(METRICS.errors, (route_name, "queue_full"))
            self._reply(503, b"busy\n")
            return
        self._reply(202, b"accepted\n")


def worker(work_queue, dispatcher):
    while True:
        item = work_queue.get()
        if item is None:
            return
        route_name, payload = item
        try:
            dispatcher.handle(route_name, payload)
        except Exception:  # noqa: BLE001 - one bad payload must not stop the queue
            LOG.exception("failed to handle %s event on route %s",
                          payload.get("eventType"), route_name)
            METRICS.incr(METRICS.errors, (route_name, "render"))
        finally:
            work_queue.task_done()
            METRICS.queue_depth = work_queue.qsize()


def serve(cfg):
    client = MatrixClient(cfg)
    dispatcher = Dispatcher(cfg, client)
    http_cfg = cfg.get("http") or {}

    work_queue = queue.Queue(maxsize=int(http_cfg.get("queueSize", 256)))
    for _ in range(int(http_cfg.get("workers", 2))):
        threading.Thread(target=worker, args=(work_queue, dispatcher), daemon=True).start()

    Handler.cfg = cfg
    Handler.dispatcher = dispatcher
    Handler.work_queue = work_queue

    address = http_cfg.get("address", "0.0.0.0")
    port = int(http_cfg.get("port", 9099))
    server = ThreadingHTTPServer((address, port), Handler)
    server.daemon_threads = True
    LOG.info(
        "listening on %s:%d, prefix=%s, routes=%s",
        address, port, http_cfg.get("pathPrefix", "/arr"), ", ".join(sorted(cfg["routes"])),
    )
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        LOG.info("shutting down")
        server.shutdown()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", default="/app/config.json")
    parser.add_argument("--log-level", default=os.environ.get("LOG_LEVEL", "info"))
    args = parser.parse_args()

    logging.basicConfig(
        level=getattr(logging, args.log_level.upper(), logging.INFO),
        format="%(asctime)s %(levelname)-7s %(name)s %(message)s",
        stream=sys.stdout,
    )
    serve(load_config(args.config))


if __name__ == "__main__":
    main()
