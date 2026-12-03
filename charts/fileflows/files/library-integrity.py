#!/usr/bin/env python3
"""
Media library integrity scan.

WHY THIS EXISTS
---------------
On 2026-10 an audit of the 29 TB library found 34 unplayable files. Nothing in
the stack had noticed. Every one of them was fully imported, counted as present
by Radarr/Sonarr, and would only have failed at the moment someone sat down to
watch it - which is exactly how they were being found.

The dominant failure was not bit-rot in the usual sense. The files were
*zeroed*: fully allocated on disk, correct size, but reading as 0x00 from byte
zero. For several, the first non-zero byte was at 99% of the file. The data is
gone, and the space is still spent.

WHY NOT ffprobe EVERYTHING
--------------------------
Decoding 16 500 files over NFS is days of CPU, so it would never run often
enough to be useful. Every fault class found in the audit is visible in the
first 4 KiB plus stat(), so this reads ~4 KiB per file and completes in minutes.
It is a smoke detector, not a fire inspection: cheap enough to run weekly.

WHY NOT ASK RADARR/SONARR
-------------------------
That was tried. `hasFile=true AND mediaInfo.videoCodec==""` does find these, but
it found only 19 of the 34 - it misses anything the *arrs never imported or had
already cached metadata for (Gotham, Lovesick and Love Death & Robots were all
invisible to it). It also needs an API key per *arr copied into this namespace,
adding to the key sprawl that scripts/api-key-locations.sh exists to control.
Reading the filesystem needs no credentials and sees everything.

WHAT IT DOES NOT DO
-------------------
It never deletes, moves or rewrites anything, and it is mounted read-only so it
cannot. Deleting from a 29 TB library is the owner's call; this reports and
notifies. It also cannot see damage that begins mid-file - FileFlows' health
check covers that for files it processes.
"""

import json
import os
import sys
import time
import urllib.request

# This runs for ~10 minutes over NFS. Python block-buffers stdout when it is a
# pipe rather than a TTY, so without this the job logs stay completely EMPTY
# until the process exits - which is indistinguishable from a hung mount while
# you are watching it. Line buffering plus the progress heartbeat below is the
# difference between "is this working?" and a visible, traceable scan.
try:
    sys.stdout.reconfigure(line_buffering=True)
    sys.stderr.reconfigure(line_buffering=True)
except AttributeError:  # pragma: no cover - Python < 3.7
    pass

# How often the walk reports progress. Short enough to prove liveness on a
# `kubectl logs -f`, long enough not to spam the log for a 16 500 file scan.
PROGRESS_SECONDS = 15

# Containers worth checking. Anything else in the tree (.srt, .nfo, .jpg) is
# metadata that is cheap to regenerate and not worth the stat() calls.
VIDEO_EXT = {
    ".mkv", ".mp4", ".avi", ".m2ts", ".ts", ".iso",
    ".mov", ".wmv", ".m4v", ".mpg", ".mpeg", ".flv",
}

# ISO9660 / UDF volume descriptors live at offset 0x8001, after a 32 KiB system
# area that is legitimately all zeros. Checking the head of an .iso the way we
# check an .mkv flags every valid Blu-ray remux in the library - it reported 7
# healthy discs as corrupt before this case was split out.
ISO_MAGIC_OFFSET = 0x8001
ISO_MAGICS = (b"CD001", b"BEA01", b"NSR02", b"NSR03", b"TEA01")

# Release groups occasionally ship a RAR with a video extension. Three were
# found in the movie library named "...[WEBRip-1080p].iso", ~2 GB each, which
# Radarr imported and counted as satisfied. They will never play.
ARCHIVE_MAGICS = {
    b"Rar!": "rar",
    b"PK\x03\x04": "zip",
    b"7z\xbc\xaf": "7z",
}

HEAD_BYTES = 4096

# A real file on this array allocates at least its apparent size. Reading well
# under it means the writer never finished - an aborted copy or an incomplete
# torrent that got imported anyway. 0.90 leaves room for filesystem slack.
# NOTE: this assumption breaks on a compressing filesystem (btrfs/zfs with
# compression). The media array is plain XFS over NFS, so it holds here.
SPARSE_RATIO = 0.90


def classify(path, st):
    """Return (code, detail) for a damaged file, or None when it looks sound."""
    if st.st_size == 0:
        return ("EMPTY", "0 bytes")

    try:
        with open(path, "rb") as handle:
            head = handle.read(HEAD_BYTES)
            if path.lower().endswith(".iso"):
                handle.seek(ISO_MAGIC_OFFSET)
                magic = handle.read(5)
    except OSError as exc:
        return ("UNREADABLE", str(exc))

    if path.lower().endswith(".iso"):
        if magic not in ISO_MAGICS:
            # Report the archive type when it is one, because that means a fake
            # release rather than a damaged disc image.
            for sig, kind in ARCHIVE_MAGICS.items():
                if head.startswith(sig):
                    return ("ARCHIVE-AS-VIDEO", "%s archive renamed .iso" % kind)
            return ("INVALID-ISO", "no volume descriptor at 0x8001")
    else:
        for sig, kind in ARCHIVE_MAGICS.items():
            if head.startswith(sig):
                return ("ARCHIVE-AS-VIDEO", "%s archive, not video" % kind)
        if not any(head):
            return ("ZERO-HEAD", "first %d bytes are all zero" % HEAD_BYTES)

    on_disk = st.st_blocks * 512
    if on_disk < st.st_size * SPARSE_RATIO:
        return ("SPARSE", "%d MiB of %d MiB written"
                % (on_disk // 1048576, st.st_size // 1048576))

    return None


def scan(roots):
    """Walk every root, reporting progress as it goes.

    Returns (scanned, findings, missing_roots, per_root). `missing_roots` is
    returned rather than merely warned about: a root that is not mounted means
    the sweep silently covered less of the library than it claims, and a
    partial scan reporting success is the exact failure mode this whole script
    exists to catch.
    """
    findings, scanned, missing, per_root = [], 0, [], []
    started = time.monotonic()
    last_report = started

    for root in roots:
        if not os.path.isdir(root):
            print("ERROR: root not mounted, cannot scan: %s" % root,
                  file=sys.stderr)
            missing.append(root)
            continue

        root_started = time.monotonic()
        root_scanned, root_flagged = 0, 0
        print("scanning %s ..." % root)

        for dirpath, _dirnames, filenames in os.walk(root):
            for name in filenames:
                if os.path.splitext(name)[1].lower() not in VIDEO_EXT:
                    continue
                path = os.path.join(dirpath, name)
                scanned += 1
                root_scanned += 1

                now = time.monotonic()
                if now - last_report >= PROGRESS_SECONDS:
                    elapsed = now - started
                    print("  progress: %d files | %d flagged | %.0f files/s"
                          " | in %s"
                          % (scanned, len(findings),
                             scanned / elapsed if elapsed else 0,
                             os.path.basename(dirpath) or dirpath))
                    last_report = now

                try:
                    st = os.stat(path)
                except OSError as exc:
                    findings.append(("UNREADABLE", path, 0, str(exc)))
                    root_flagged += 1
                    continue
                verdict = classify(path, st)
                if verdict:
                    # Report bytes actually consumed, not the apparent size. A
                    # sparse file claims far more than it holds, and the point
                    # of this number is "how much disk is wasted".
                    findings.append(
                        (verdict[0], path, st.st_blocks * 512, verdict[1]))
                    root_flagged += 1

        took = time.monotonic() - root_started
        print("  done %s: %d files, %d flagged, %.0fs"
              % (root, root_scanned, root_flagged, took))
        per_root.append((root, root_scanned, root_flagged))

    return scanned, findings, missing, per_root


def confirm(findings, started_walk):
    """Drop findings that changed while the scan was running.

    ⚠️ A torrent client that preallocates writes the full target size up front,
    so a file being downloaded right now is correct-sized, fully allocated and
    entirely zeros - identical to ZERO-HEAD damage by inspection. One such file
    (The Forgotten, a 17.6 GB remux) was reported as damaged and deleted four
    times, each deletion making Radarr grab it again.

    mtime cannot be trusted to spot it either: the preallocated file carried
    1970-01-01. But a live download DOES change over the ~8 minutes the walk
    takes, so anything whose size, mtime or head differs now was in flight and
    is not damage. Only flagged files are re-read, so this costs nothing.
    """
    confirmed, inflight = [], []
    for code, path, size, detail in findings:
        try:
            st = os.stat(path)
            with open(path, "rb") as handle:
                head = handle.read(HEAD_BYTES)
        except OSError:
            # Vanished mid-scan - also not something to report as damage.
            inflight.append((code, path, size, "disappeared during the scan"))
            continue
        still = classify(path, st)
        changed = (st.st_blocks * 512 != size
                   or st.st_mtime > started_walk
                   or (code == "ZERO-HEAD" and any(head)))
        if changed or still is None or still[0] != code:
            inflight.append((code, path, size, "changed during the scan"))
        else:
            confirmed.append((code, path, size, detail))
    return confirmed, inflight


def notify(url, tag, title, body):
    """Post to the Apprise API. Never fatal - a failed page must not fail the
    scan, or a notification outage would hide the report in the job logs."""
    payload = json.dumps({"tag": tag, "title": title, "body": body}).encode()
    request = urllib.request.Request(
        url, data=payload, headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            if response.status not in (200, 201, 204):
                print("notify: HTTP %s" % response.status, file=sys.stderr)
            else:
                print("notify: sent (HTTP %s)" % response.status)
    except Exception as exc:  # noqa: BLE001 - reporting must never crash
        print("notify failed: %s" % exc, file=sys.stderr)


def main():
    roots = [r for r in os.environ.get("SCAN_ROOTS", "").split(":") if r]
    if not roots:
        print("SCAN_ROOTS is empty", file=sys.stderr)
        return 1

    started = time.monotonic()
    print("media integrity scan starting")
    print("  roots        : %d" % len(roots))
    for root in roots:
        print("                 %s" % root)
    print("  extensions   : %s" % " ".join(sorted(VIDEO_EXT)))
    print("  head bytes   : %d" % HEAD_BYTES)
    print("  sparse ratio : %.2f" % SPARSE_RATIO)
    print("")

    walk_start = time.time()
    scanned, findings, missing, per_root = scan(roots)

    # Anything still in flight is not damage - see confirm().
    if findings:
        print("")
        print("re-checking %d flagged file(s) to rule out live downloads ..."
              % len(findings))
        findings, inflight = confirm(findings, walk_start)
        for code, path, _s, why in inflight:
            print("  IN FLIGHT  %-13s %s (%s)" % (code, os.path.basename(path), why))
        if inflight:
            print("  dropped %d false flag(s)" % len(inflight))

    elapsed = time.monotonic() - started

    print("")
    for root, root_scanned, root_flagged in per_root:
        print("  covered %-26s %6d files  %3d flagged"
              % (os.path.basename(root), root_scanned, root_flagged))

    by_code = {}
    for code, path, size, detail in sorted(findings):
        by_code[code] = by_code.get(code, 0) + 1

    if findings:
        print("")
        for code, path, size, detail in sorted(findings):
            print("  %-17s %7d MiB  %s" % (code, size // 1048576, path))
            print("  %-17s             %s" % ("", detail))

    wasted = sum(size for _c, _p, size, _d in findings) // 1073741824
    healthy = scanned - len(findings)
    rate = (healthy * 100.0 / scanned) if scanned else 0.0

    print("")
    print("scanned %d video files across %d of %d roots in %.0fs (%.0f files/s)"
          % (scanned, len(per_root), len(roots), elapsed,
             scanned / elapsed if elapsed else 0))
    print("healthy %d / %d (%.2f%%)" % (healthy, scanned, rate))
    print("flagged %d%s" % (len(findings),
                            " - " + ", ".join("%s=%d" % kv
                                              for kv in sorted(by_code.items()))
                            if by_code else ""))
    if findings:
        print("space held by damaged files: ~%d GiB" % wasted)

    # An unreadable file is a scan problem, not a media problem - it means the
    # share answered but the file could not be stat'd or opened. Call it out
    # separately so it is not lost among the damaged-media counts.
    unreadable = by_code.get("UNREADABLE", 0)
    if unreadable:
        print("WARNING: %d file(s) could not be read at all" % unreadable)

    url = os.environ.get("APPRISE_URL")
    if findings and url:
        summary = ", ".join("%s=%d" % kv for kv in sorted(by_code.items()))
        # Cap the body: a notification is a pointer to the job logs, not a
        # transport for a 34-line report.
        lines = ["%s  %s" % (code, os.path.basename(path))
                 for code, path, _s, _d in sorted(findings)[:15]]
        if len(findings) > 15:
            lines.append("... and %d more" % (len(findings) - 15))
        notify(url,
               os.environ.get("APPRISE_TAG", "push-media"),
               "Media integrity: %d damaged file(s)" % len(findings),
               "%s\n~%d GiB held by damaged files\n\n%s"
               % (summary, wasted, "\n".join(lines)))

    # Exit 0 even with findings: damaged media is a fact to report, not a job
    # failure. A non-zero exit here means the scan itself broke, which is what
    # the CronJob's own failure signal should mean.
    #
    # A missing root IS such a break. Scanning 3 of 4 shares and printing a
    # healthy percentage would be a false negative of exactly the kind this
    # script exists to prevent, so it fails the job and lets KubeJobFailed say so.
    if missing:
        print("SCAN INCOMPLETE: %d root(s) were not mounted: %s"
              % (len(missing), ", ".join(missing)), file=sys.stderr)
        return 1

    print("SCAN COMPLETE: %d files, %d flagged, %.0fs"
          % (scanned, len(findings), elapsed))
    return 0


if __name__ == "__main__":
    sys.exit(main())
