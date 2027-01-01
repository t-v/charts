# beets

![Version: 0.2.10](https://img.shields.io/badge/Version-0.2.10-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-beets)](https://artifacthub.io/packages/search?repo=t-v-charts-beets)

Scheduled lyrics fetcher for a music library - writes .lrc sidecars and embedded tags via beets/LRCLIB

**Homepage:** <https://beets.io/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/beetbox/beets>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| configMaps | object | see values.yaml | beets' own configuration, copied into /config by the job rather than mounted directly at BEETSDIR - beets writes state.pickle next to its config file, and a ConfigMap mount is read-only. Copying it fresh every run also means this values file stays the single source of truth; an edit here takes effect on the next scheduled run with no manual step. Two files: `settings.config.yaml` (beets' own config - see the inline comments there for import/lyrics settings) and `scripts.sync-lyrics.py` (projects fetched lyrics onto disk as both .lrc sidecars and embedded tags). |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/linuxserver/beets","tag":""}` | The beets image. See https://github.com/linuxserver/docker-beets/pkgs/container/beets. |
| jobs | object | see values.yaml | The scheduled job. Disabled by default - a consuming GitOps repo wires its own music library volume (`volumes`/`volumeMounts` below are empty here on purpose) and schedule through its own values override. Runs daily at 04:20: copies the config, imports new tracks, fetches lyrics, then runs the sync script above.  See `jobs` in the `common` library chart's values for the full shape. |
| jobs.sync-lyrics.volumes | list | `[]` | The music library volume. Empty by default - a consuming GitOps repo mounts its own share here, matching the `directory:` path set in configMaps.settings above (`/music`). |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config","size":"2Gi"}}` | beets' own SQLite library. It holds the fetched lyrics, so losing it means asking LRCLIB for the whole library again - slow and rate-limited, but not data loss: the sidecars and tags on the music share are the actual product, and a rebuilt database re-reads the embedded lyrics straight back out of the files. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  ⚠️ Prefer a dynamically-provisioned storage class (Longhorn or equivalent) over a static NFS PV pointing at a path that must already exist on the server: kubelet does not create that directory, so a first run against a brand-new export fails outright (`MountVolume.SetUp failed ... No such file or directory`).  See `persistence` in the `common` library chart's values for the full shape. |
| serviceAccount.create | bool | `false` |  |
