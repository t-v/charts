# t-v/charts

Standalone, publicly-published Helm charts, each released and versioned
independently and pushed as an OCI artifact to `oci://ghcr.io/t-v/charts/<name>`.

## Charts

| Chart | Description |
| --- | --- |
| [adguard](charts/adguard) | Network-wide ad and tracker blocking DNS server with a web UI |
| [adguardhome-sync](charts/adguardhome-sync) | Replicates AdGuard Home configuration from one authoritative instance to one or more replicas |
| [apprise](charts/apprise) | Apprise API - a notification gateway for 100+ services behind one HTTP API |
| [audiobookshelf](charts/audiobookshelf) | Self-hosted audiobook, podcast and ebook server with progress sync across web and mobile apps |
| [aurral](charts/aurral) | Self-hosted music discovery, request and download manager |
| [autobrr](charts/autobrr) | Download automation for torrents and Usenet, built around indexer IRC/RSS feeds |
| [bazarr](charts/bazarr) | Subtitle manager for Sonarr and Radarr libraries |
| [beets](charts/beets) | Scheduled lyrics fetcher for a music library - writes .lrc sidecars and embedded tags via beets/LRCLIB |
| [bindery](charts/bindery) | Self-hosted ebook and audiobook collection manager - a Readarr alternative with no single point of failure on metadata |
| [byparr](charts/byparr) | A proxy server that bypasses Cloudflare and DDoS-Guard protection, using a headless browser - a FlareSolverr-compatible API |
| [cleanuparr](charts/cleanuparr) | Advanced download cleanup manager for the Servarr ecosystem |
| [ddns-updater](charts/ddns-updater) | Dynamic DNS updater for many providers in one pod, with a status web UI |
| [deluge](charts/deluge) | Lightweight BitTorrent client with a web UI, daemon/client model |
| [element](charts/element) | Element Web - a Matrix chat client, served as a static bundle by nginx |
| [fetcharr](charts/fetcharr) | Periodically forces Radarr/Sonarr/Lidarr/Readarr to search for missing or below-cutoff media |
| [fileflows](charts/fileflows) | Rule-based media processing and transcoding, with a shipped health-check-and-remux flow |
| [flaresolverr](charts/flaresolverr) | A proxy server that bypasses Cloudflare and DDoS-Guard protection, using a headless browser |
| [floppy](charts/floppy) | Self-hosted media tracker and diary (Trakt / Letterboxd / TV Time alternative) |
| [garage](charts/garage) | S3-compatible distributed object storage, tailored for self-hosting |
| [gokapi](charts/gokapi) | Self-hosted file sharing with expiring download links |
| [homepage](charts/homepage) | A highly customizable homepage / application dashboard with service discovery |
| [immich](charts/immich) | Self-hosted photo and video management with CLIP/face-recognition search |
| [jellyfin](charts/jellyfin) | Jellyfin media server |
| [jellystat](charts/jellystat) | Statistics and watch history for Jellyfin |
| [kavita](charts/kavita) | Self-hosted comics, manga and ebook server with a built-in reader |
| [libretranslate](charts/libretranslate) | Self-hosted, offline-capable translation API |
| [lidarr](charts/lidarr) | Music collection manager for Usenet and BitTorrent users |
| [lingarr](charts/lingarr) | Automated subtitle translation for Sonarr and Radarr libraries |
| [livekit](charts/livekit) | Open source WebRTC SFU, the media server behind MatrixRTC (Element Call) and similar deployments |
| [lk-jwt-service](charts/lk-jwt-service) | MatrixRTC authorization service - mints LiveKit JWTs for Matrix room members |
| [lldap](charts/lldap) | Light LDAP implementation for user management, with a web UI and password self-service |
| [maintainerr](charts/maintainerr) | Rule-based media library cleanup for Sonarr, Radarr and Seerr |
| [mas](charts/mas) | Matrix Authentication Service - the OIDC-native authentication front end for Synapse |
| [matrix-alerts](charts/matrix-alerts) | Alertmanager webhook receiver that posts alerts into Matrix rooms |
| [matrix-arr](charts/matrix-arr) | Turns *arr webhook events into rich Matrix messages |
| [metube](charts/metube) | A web UI for youtube-dl / yt-dlp, letting you queue downloads from a browser |
| [navidrome](charts/navidrome) | Self-hosted music streaming server with a Subsonic-compatible API |
| [netbootxyz](charts/netbootxyz) | Network boot (PXE/iPXE/TFTP) server for OS installers, with a customizable boot menu |
| [ntfy](charts/ntfy) | Pub/sub push notification server - publish with HTTP, receive on phone, desktop or CLI |
| [omnibus](charts/omnibus) | Comic and manga acquisition, library management and metadata, with native OIDC |
| [playerr](charts/playerr) | Self-hosted game library manager and PVR inspired by Radarr and Sonarr |
| [profilarr](charts/profilarr) | Configuration management platform for Radarr/Sonarr - quality profiles and custom formats, synced from a PCD-format git repo |
| [prowlarr](charts/prowlarr) | Indexer manager/proxy for the *arr ecosystem |
| [qbittorrent](charts/qbittorrent) | BitTorrent client with a web UI |
| [questarr](charts/questarr) | Arr-inspired game manager - discover, track and automatically download the games you want |
| [radarr](charts/radarr) | Movie collection manager for Usenet and BitTorrent users |
| [rensaio](charts/rensaio) | Manga series manager and downloader using Mihon/Tachiyomi extensions, with native OIDC |
| [rflood](charts/rflood) | rTorrent with the Flood web UI |
| [sonarr](charts/sonarr) | TV collection manager for Usenet and BitTorrent users |
| [speedtest-tracker](charts/speedtest-tracker) | Self-hosted internet speed test monitoring, scheduled runs via the Ookla Speedtest CLI |
| [stickerpicker](charts/stickerpicker) | Static Matrix sticker picker widget, loaded by Element as an unauthenticated iframe |
| [suwayomi](charts/suwayomi) | Manga reader server running Mihon/Tachiyomi extensions |
| [synapse](charts/synapse) | Synapse - the Matrix homeserver |
| [themerr](charts/themerr) | Theme song and trailer manager for Plex and Jellyfin using ThemerrDB |
| [tracearr](charts/tracearr) | Real-time monitoring for Plex, Jellyfin and Emby - active streams, playback history and per-user watch stats |
| [wlc-exporter](charts/wlc-exporter) | Prometheus metrics for a Cisco Catalyst 9800 Embedded Wireless Controller, read over RESTCONF |
| [common](charts/common) | Shared library chart (not directly installable) used by every chart above |

Each chart's own README (linked above) documents its values and defaults.

## Installing a chart

```sh
helm install <release-name> oci://ghcr.io/t-v/charts/<name> --version <x.y.z>
```

or as an Argo CD `Application` / `ApplicationSet` source:

```yaml
source:
  repoURL: oci://ghcr.io/t-v/charts/<name>
  targetRevision: <x.y.z>
```

or as a `dependencies:` entry in another chart's `Chart.yaml`:

```yaml
dependencies:
  - name: common
    version: "0.1.x"
    repository: "oci://ghcr.io/t-v/charts"
```

## Argo CD Image Updater

Charts built on `common` expose `integration.argocdImageUpdater`, defaulted
**off**. A consuming GitOps repo turns it on and supplies its own write-back
target via a Helm values override, for example `helm.valuesObject` on an
Argo CD `Application`:

```yaml
helm:
  valuesObject:
    integration:
      argocdImageUpdater:
        enabled: true
        applicationName: <app>
        writeBackConfig:
          method: git
          gitConfig:
            repository: "git@github.com:<you>/<your-gitops-repo>.git"
            branch: HEAD
            writeBackTarget: "helmvalues:/values/<app>.yaml"
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the repo layout, release process
and CI.

## License

[MIT](LICENSE) for the chart templates, scripts and CI in this repo. Each
chart deploys a separate upstream application under its own license - see
that chart's own `Chart.yaml` (`sources`, `artifacthub.io/license`) or
README.
