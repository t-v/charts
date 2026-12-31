#!/usr/bin/env python3
"""wlc-exporter - Prometheus metrics for a Cisco Catalyst 9800 Embedded
Wireless Controller (EWC), read over RESTCONF.

Why this exists rather than snmp_exporter:

  * The EWC's SNMP agent only answers the system and interface MIBs. The
    AIRESPACE-WIRELESS-MIB that snmp_exporter's cisco_wlc module walks is
    absent, and most of CISCO-LWAPP-AP-MIB returns "No Such Object" (Cisco
    bug CSCws81068). Cisco documents that SNMP is not supported on the EWC.
  * gRPC dial-out telemetry is rejected on the EWC ("Value 'grpc-tcp' not
    supported for parameter 'protocol'"), so push is out too.
  * What the EWC does serve is the YANG operational models, over NETCONF and
    RESTCONF. RESTCONF is plain HTTPS + JSON, which keeps this program
    stdlib-only: no ncclient, no paramiko, no image to build.

Design notes:

  * STDLIB ONLY, same as the other first-party programs in this repo. It runs
    on a stock python:*-alpine image from a ConfigMap.
  * POLL IN THE BACKGROUND, SERVE FROM CACHE. Prometheus scrapes /metrics as
    often as it likes; the controller (which is also an access point serving
    clients) is polled on a fixed interval regardless. A slow or failed poll
    never makes a scrape slow.
  * EVERY PATH IS FILTERED WITH ?fields=. The unfiltered capwap-data and
    radio-oper-data trees are 35-65KB each; filtered, every request is
    under 3KB.
  * AP UP/DOWN COMES FROM THE CONTROLLER, NOT FROM PING. An AP can answer ICMP
    while not joined, and a deregistered AP disappears from capwap-data
    entirely. So the set of expected APs is remembered: an AP seen once and
    then missing is exported as wlc_ap_up 0 until the pod restarts, and the
    configured `expectedAps` list (optional) seeds it on startup so a missing
    AP is visible even right after a restart.
"""

from __future__ import annotations

import argparse
import base64
import json
import logging
import os
import ssl
import sys
import threading
import time
import urllib.error
import urllib.request
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LOG = logging.getLogger("wlc-exporter")

AP_OPER = "Cisco-IOS-XE-wireless-access-point-oper:access-point-oper-data"
RRM_OPER = "Cisco-IOS-XE-wireless-rrm-oper:rrm-oper-data"
CLIENT_OPER = "Cisco-IOS-XE-wireless-client-oper:client-oper-data"

# path -> fields filter. Kept small on purpose; see the module docstring.
QUERIES = {
    "capwap": (
        AP_OPER + "/capwap-data",
        "wtp-mac;name;ip-addr;ap-state;ap-time-info;ap-location/location;"
        "device-detail/static-info/ap-models",
    ),
    "radio": (
        AP_OPER + "/radio-oper-data",
        "wtp-mac;radio-slot-id;radio-type;admin-state;oper-state;"
        "current-active-band;phy-ht-cfg/cfg-data(curr-freq;chan-width);"
        "radio-band-info(phy-tx-pwr-lvl-cfg/cfg-data/curr-tx-power-in-dbm)",
    ),
    "radio_stats": (
        AP_OPER + "/radio-oper-stats",
        "ap-mac;slot-id;noise-floor;retry-count;failed-count;fcs-error-count;"
        "tx-data-frame-count;rx-data-frame-count",
    ),
    "rrm": (
        RRM_OPER + "/rrm-measurement",
        "wtp-mac;radio-slot-id;load",
    ),
    "wlan_stats": (
        AP_OPER + "/wtp-slot-wlan-stats",
        "wtp-mac;slot-id;ssid;bytes-rx;bytes-tx",
    ),
    "clients": (
        CLIENT_OPER + "/common-oper-data",
        "client-mac;ap-name;ms-ap-slot-id;wlan-id;co-state",
    ),
}

BANDS = {
    "dot11-2-dot-4-ghz-band": "2.4GHz",
    "dot11-5-ghz-band": "5GHz",
    "dot11-6-ghz-band": "6GHz",
}


def esc(value) -> str:
    return str(value).replace("\\", "\\\\").replace("\n", "\\n").replace('"', '\\"')


def labels(**kv) -> str:
    if not kv:
        return ""
    return "{" + ",".join(f'{k}="{esc(v)}"' for k, v in kv.items()) + "}"


def parse_ts(value) -> float | None:
    if not value or value.startswith("1970-01-01"):
        return None
    try:
        return datetime.fromisoformat(value).timestamp()
    except ValueError:
        return None


class Restconf:
    def __init__(self, base: str, user: str, password: str, verify: bool, timeout: float):
        self.base = base.rstrip("/") + "/restconf/data/"
        token = base64.b64encode(f"{user}:{password}".encode()).decode()
        self.headers = {
            "Accept": "application/yang-data+json",
            "Authorization": "Basic " + token,
            "User-Agent": "wlc-exporter/1.0",
        }
        self.timeout = timeout
        self.ctx = ssl.create_default_context()
        if not verify:
            # The EWC serves its self-signed SUDI/IDEVID certificate. The
            # traffic stays on the LAN and is limited to the node subnet by an
            # ACL on the controller.
            self.ctx.check_hostname = False
            self.ctx.verify_mode = ssl.CERT_NONE

    def get(self, path: str, fields: str) -> list:
        url = self.base + path + "?fields=" + fields
        req = urllib.request.Request(url, headers=self.headers)
        try:
            with urllib.request.urlopen(req, timeout=self.timeout, context=self.ctx) as resp:
                body = resp.read()
        except urllib.error.HTTPError as err:
            # 404 / 204 means the list is empty (no clients, for example).
            if err.code in (204, 404):
                return []
            raise
        if not body:
            return []
        doc = json.loads(body)
        return next(iter(doc.values()), []) if doc else []


class Collector:
    def __init__(self, client: Restconf, interval: float, expected: list[str]):
        self.client = client
        self.interval = interval
        self.lock = threading.Lock()
        self.text = "# no successful poll yet\n"
        self.known_aps: dict[str, dict] = {name: {"name": name} for name in expected}
        self.polls = 0
        self.errors = 0
        self.last_success = 0.0
        self.last_duration = 0.0
        self.up = 0

    def run(self) -> None:
        while True:
            started = time.monotonic()
            try:
                data = {key: self.client.get(path, fields) for key, (path, fields) in QUERIES.items()}
                text = self.render(data)
                self.up = 1
                self.last_success = time.time()
            except Exception as err:  # noqa: BLE001 - any failure is a failed poll
                LOG.warning("poll failed: %s", err)
                self.errors += 1
                self.up = 0
                text = None
            self.polls += 1
            self.last_duration = time.monotonic() - started
            with self.lock:
                if text is not None:
                    self.text = text
            time.sleep(max(1.0, self.interval - self.last_duration))

    def render(self, data: dict) -> str:
        out: list[str] = []

        def metric(name: str, kind: str, help_: str, rows: list) -> None:
            out.append(f"# HELP {name} {help_}")
            out.append(f"# TYPE {name} {kind}")
            for lbl, value in rows:
                if value is None:
                    continue
                out.append(f"{name}{labels(**lbl)} {value}")

        aps: dict[str, dict] = {}
        for ap in data["capwap"]:
            mac = ap.get("wtp-mac")
            name = ap.get("name", mac)
            state = ap.get("ap-state", {})
            times = ap.get("ap-time-info", {})
            aps[mac] = {
                "name": name,
                "ip": ap.get("ip-addr", ""),
                "model": ap.get("device-detail", {}).get("static-info", {}).get("ap-models", {}).get("model", ""),
                "location": ap.get("ap-location", {}).get("location", ""),
                "registered": state.get("ap-operation-state") == "registered",
                "admin": state.get("ap-admin-state") == "adminstate-enabled",
                "boot": parse_ts(times.get("boot-time")),
                "join": parse_ts(times.get("join-time")),
            }
            self.known_aps[name] = {"name": name}
        by_name = {a["name"]: a for a in aps.values()}
        name_of = {mac: a["name"] for mac, a in aps.items()}

        metric("wlc_ap_info", "gauge", "Access point inventory, value is always 1.",
               [({"ap": a["name"], "ip": a["ip"], "model": a["model"], "location": a["location"]}, 1)
                for a in aps.values()])
        metric("wlc_ap_up", "gauge",
               "1 if the AP is joined to the controller and registered. An AP seen earlier "
               "(or listed in expectedAps) that has disappeared is exported as 0.",
               [({"ap": n}, 1 if by_name.get(n, {}).get("registered") else 0) for n in sorted(self.known_aps)])
        metric("wlc_ap_admin_enabled", "gauge", "1 if the AP is administratively enabled.",
               [({"ap": a["name"]}, int(a["admin"])) for a in aps.values()])
        metric("wlc_ap_boot_time_seconds", "gauge", "AP boot time, unix seconds.",
               [({"ap": a["name"]}, a["boot"]) for a in aps.values()])
        metric("wlc_ap_join_time_seconds", "gauge", "Time the AP last joined the controller, unix seconds.",
               [({"ap": a["name"]}, a["join"]) for a in aps.values()])

        radio_rows = []
        info_rows, chan_rows, width_rows, power_rows = [], [], [], []
        band_of: dict[tuple, str] = {}
        for r in data["radio"]:
            ap = name_of.get(r.get("wtp-mac"))
            if ap is None or "current-active-band" not in r:
                continue  # remote-LAN ports and other non-radio slots
            slot = str(r.get("radio-slot-id"))
            band = BANDS.get(r["current-active-band"], r["current-active-band"])
            band_of[(r.get("wtp-mac"), slot)] = band
            lbl = {"ap": ap, "slot": slot, "band": band}
            radio_rows.append((lbl, int(r.get("oper-state") == "radio-up")))
            info_rows.append(({**lbl, "type": r.get("radio-type", "")}, 1))
            cfg = r.get("phy-ht-cfg", {}).get("cfg-data", {})
            chan_rows.append((lbl, cfg.get("curr-freq")))
            width_rows.append((lbl, cfg.get("chan-width")))
            bands = r.get("radio-band-info") or [{}]
            power_rows.append((lbl, bands[0].get("phy-tx-pwr-lvl-cfg", {}).get("cfg-data", {}).get("curr-tx-power-in-dbm")))
        metric("wlc_radio_info", "gauge", "Radio inventory, value is always 1.", info_rows)
        metric("wlc_radio_up", "gauge", "1 if the radio is operationally up.", radio_rows)
        metric("wlc_radio_channel", "gauge", "Current primary channel.", chan_rows)
        metric("wlc_radio_channel_width_mhz", "gauge", "Current channel width in MHz.", width_rows)
        metric("wlc_radio_tx_power_dbm", "gauge", "Current transmit power in dBm.", power_rows)

        def radio_lbl(mac, slot):
            ap = name_of.get(mac)
            band = band_of.get((mac, str(slot)))
            if ap is None or band is None:
                return None
            return {"ap": ap, "slot": str(slot), "band": band}

        util = {"cca": [], "rx": [], "tx": [], "noise": [], "non_wifi": []}
        stations = []
        for m in data["rrm"]:
            lbl = radio_lbl(m.get("wtp-mac"), m.get("radio-slot-id"))
            if lbl is None:
                continue
            load = m.get("load", {})
            util["cca"].append((lbl, load.get("cca-util-percentage")))
            util["rx"].append((lbl, load.get("rx-util-percentage")))
            util["tx"].append((lbl, load.get("tx-util-percentage")))
            util["noise"].append((lbl, load.get("rx-noise-channel-utilization")))
            util["non_wifi"].append((lbl, load.get("non-wifi-inter")))
            stations.append((lbl, load.get("stations")))
        metric("wlc_radio_channel_utilization_percent", "gauge",
               "Channel busy time (CCA) seen by the radio, all sources.", util["cca"])
        metric("wlc_radio_rx_utilization_percent", "gauge", "Share of airtime receiving.", util["rx"])
        metric("wlc_radio_tx_utilization_percent", "gauge", "Share of airtime transmitting.", util["tx"])
        metric("wlc_radio_rx_noise_utilization_percent", "gauge", "Share of airtime busy with noise.", util["noise"])
        metric("wlc_radio_non_wifi_interference_percent", "gauge", "Non-802.11 interference.", util["non_wifi"])
        metric("wlc_radio_stations", "gauge", "Associated stations reported by RRM.", stations)

        counters = {
            "retry-count": ("wlc_radio_retries_total", "Frames that needed at least one retry."),
            "failed-count": ("wlc_radio_tx_failed_total", "Frames that failed after all retries."),
            "fcs-error-count": ("wlc_radio_fcs_errors_total", "Received frames with a bad FCS."),
            "tx-data-frame-count": ("wlc_radio_tx_data_frames_total", "Transmitted data frames."),
            "rx-data-frame-count": ("wlc_radio_rx_data_frames_total", "Received data frames."),
        }
        crow: dict[str, list] = {k: [] for k in counters}
        noise_rows = []
        for s in data["radio_stats"]:
            lbl = radio_lbl(s.get("ap-mac"), s.get("slot-id"))
            if lbl is None:
                continue
            for key in counters:
                crow[key].append((lbl, s.get(key)))
            nf = s.get("noise-floor")
            noise_rows.append((lbl, nf if nf not in (0, None) else None))
        for key, (name, help_) in counters.items():
            metric(name, "counter", help_, crow[key])
        metric("wlc_radio_noise_floor_dbm", "gauge", "Noise floor in dBm (omitted when the AP reports 0).", noise_rows)

        rx, tx = [], []
        for w in data["wlan_stats"]:
            lbl = radio_lbl(w.get("wtp-mac"), w.get("slot-id"))
            if lbl is None:
                continue
            lbl = {**lbl, "ssid": w.get("ssid", "")}
            rx.append((lbl, w.get("bytes-rx")))
            tx.append((lbl, w.get("bytes-tx")))
        metric("wlc_wlan_rx_bytes_total", "counter", "Bytes received per AP radio and SSID.", rx)
        metric("wlc_wlan_tx_bytes_total", "counter", "Bytes transmitted per AP radio and SSID.", tx)

        counts: dict[tuple, int] = {}
        for c in data["clients"]:
            if c.get("co-state") != "client-status-run":
                continue
            key = (c.get("ap-name", ""), str(c.get("ms-ap-slot-id", "")), str(c.get("wlan-id", "")))
            counts[key] = counts.get(key, 0) + 1
        metric("wlc_clients", "gauge", "Clients in RUN state, per AP, radio slot and WLAN id.",
               [({"ap": a, "slot": s, "wlan_id": w}, n) for (a, s, w), n in sorted(counts.items())])
        metric("wlc_clients_total", "gauge", "All clients in RUN state.",
               [({}, sum(counts.values()))])
        return "\n".join(out) + "\n"

    def exposition(self) -> str:
        with self.lock:
            body = self.text
        meta = [
            "# HELP wlc_up 1 if the last poll of the controller succeeded.",
            "# TYPE wlc_up gauge",
            f"wlc_up {self.up}",
            "# HELP wlc_last_success_timestamp_seconds Time of the last successful poll.",
            "# TYPE wlc_last_success_timestamp_seconds gauge",
            f"wlc_last_success_timestamp_seconds {self.last_success}",
            "# HELP wlc_poll_duration_seconds Duration of the last poll.",
            "# TYPE wlc_poll_duration_seconds gauge",
            f"wlc_poll_duration_seconds {self.last_duration:.3f}",
            "# HELP wlc_polls_total Polls attempted.",
            "# TYPE wlc_polls_total counter",
            f"wlc_polls_total {self.polls}",
            "# HELP wlc_poll_errors_total Polls that failed.",
            "# TYPE wlc_poll_errors_total counter",
            f"wlc_poll_errors_total {self.errors}",
        ]
        return "\n".join(meta) + "\n" + body


def make_handler(collector: Collector):
    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):  # noqa: N802 - http.server API
            if self.path == "/metrics":
                body = collector.exposition().encode()
                ctype = "text/plain; version=0.0.4; charset=utf-8"
            elif self.path in ("/healthz", "/"):
                body = b"ok\n"
                ctype = "text/plain"
            else:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, fmt, *args):
            LOG.debug("%s - %s", self.address_string(), fmt % args)

    return Handler


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--config", required=True)
    args = ap.parse_args()
    with open(args.config, encoding="utf-8") as fh:
        cfg = json.load(fh)

    logging.basicConfig(
        level=os.environ.get("LOG_LEVEL", "info").upper(),
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
    )
    user = os.environ.get("WLC_USERNAME")
    password = os.environ.get("WLC_PASSWORD")
    if not user or not password:
        LOG.error("WLC_USERNAME and WLC_PASSWORD must be set")
        return 2

    ctl = cfg["controller"]
    client = Restconf(ctl["url"], user, password, bool(ctl.get("verifyTls", False)), float(ctl.get("timeoutSeconds", 20)))
    collector = Collector(client, float(cfg.get("pollIntervalSeconds", 60)), list(cfg.get("expectedAps", [])))
    threading.Thread(target=collector.run, name="poller", daemon=True).start()

    http = cfg.get("http", {})
    server = ThreadingHTTPServer((http.get("address", "0.0.0.0"), int(http.get("port", 9877))), make_handler(collector))
    LOG.info("polling %s every %ss, serving on :%s", ctl["url"], cfg.get("pollIntervalSeconds", 60), http.get("port", 9877))
    server.serve_forever()
    return 0


if __name__ == "__main__":
    sys.exit(main())
