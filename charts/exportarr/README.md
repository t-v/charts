# exportarr

![Version: 0.2.0](https://img.shields.io/badge/Version-0.2.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

Prometheus exporter for one Sonarr, Radarr, Lidarr, Prowlarr, Bazarr or SABnzbd instance

**Homepage:** <https://github.com/onedr0p/exportarr>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/onedr0p/exportarr>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity | object | `{}` |  |
| apiKey.existingSecret | string | `""` | Name of an existing Secret holding the app's API key. Empty derives `<app>-api-key`. Point it at the Secret the app itself reads its key from, so there is one copy of the key rather than one per consumer. |
| apiKey.key | string | `"API_KEY"` | Key inside `existingSecret`. For a *arr app whose key is declared through its own env var this is that variable's name, e.g. `SONARR__AUTH__APIKEY`. |
| app | string | `"sonarr"` | Which app this release exports - passed to exportarr as its subcommand. `readarr` only exists in exportarr v2; v3 removed it. |
| autoscaling.enabled | bool | `false` |  |
| enableServiceLinks | bool | `false` | Kubernetes injects `<SERVICE>_PORT`-style variables for every Service in the namespace. exportarr v2 loads its whole environment as config, so in an app's namespace those would all be parsed as settings. Harmless today, and off so it stays that way. |
| extraEnv | list | `[]` | Extra environment variables, appended to the ones this chart derives from the values above. This is where exportarr's own tuning goes:    v2: `ENABLE_ADDITIONAL_METRICS`, `ENABLE_UNKNOWN_QUEUE_ITEMS`,       `PROWLARR__BACKFILL`, `PROWLARR__BACKFILL_SINCE_DATE`   v3: `DISABLE_QUALITY_METRICS`, `DISABLE_EPISODE_METRICS`,       `DISABLE_ALBUM_METRICS`, `DISABLE_HISTORY_METRICS`,       `DISABLE_WANTED_METRICS`, `REQUEST_TIMEOUT`, `LOG_FORMAT`  Each major ignores the other's variables, so a values file can carry both across an upgrade. |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/onedr0p/exportarr","tag":""}` | The exportarr image. See https://github.com/onedr0p/exportarr/pkgs/container/exportarr.  WARNING: v3 is a BREAKING release: it drops the `APIKEY` alias, config.xml parsing and basic auth, and turns the per-item metrics that v2 gated behind `ENABLE_ADDITIONAL_METRICS` on by default. Nothing this chart sets itself depends on a v2-only behaviour - it only uses `URL`, `API_KEY` and `PORT`, which both majors read. |
| ingress | object | `{"enabled":false,"hosts":[]}` | No ingress. Nothing but Prometheus has a reason to reach this, and it does so over cluster DNS. |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.tcpSocket.port | string | `"metrics"` |  |
| livenessProbe.timeoutSeconds | int | `5` |  |
| nodeSelector | object | `{}` |  |
| podAnnotations | object | `{}` |  |
| podLabels | object | `{}` |  |
| podSecurityContext.runAsGroup | int | `65532` |  |
| podSecurityContext.runAsNonRoot | bool | `true` |  |
| podSecurityContext.runAsUser | int | `65532` |  |
| podSecurityContext.seccompProfile.type | string | `"RuntimeDefault"` |  |
| prometheusRule.enabled | bool | `true` | Ship two alerts for this release: ExportarrScrapeFailing and ExportarrTargetMissing. See templates/prometheusrule.yaml for why there are two and how the first spans both exportarr majors. |
| prometheusRule.for | string | `"15m"` | How long a failure must last before ExportarrScrapeFailing fires. Covers an app restart (Recreate, slow startup) without paging for it. |
| prometheusRule.missingFor | string | `"30m"` | How long the target must be absent before ExportarrTargetMissing fires. Longer than `for`: this is a wiring fault, not an outage. |
| prometheusRule.severity | string | `"warning"` | Alert severity label. |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.tcpSocket.port | string | `"metrics"` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| replicaCount | int | `1` |  |
| resources | object | `{"limits":{"memory":"256Mi"},"requests":{"cpu":"10m","memory":"32Mi"}}` | Memory follows the largest API payload exportarr decodes - Radarr's movie list, or Bazarr's episode walk. Deliberately NO cpu limit: a throttled exporter turns into slow scrapes and timeouts, not savings.  `GOMEMLIMIT` is set from the memory limit below, so the Go GC tightens before the kernel OOM-kills the container. |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| securityContext.readOnlyRootFilesystem | bool | `true` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| serviceMonitors | object | `{"main":{"enabled":true,"interval":"60s","path":"/metrics","scrapeTimeout":"30s"}}` | Prometheus Operator ServiceMonitor. ON by default - scraping is the only thing this chart is for.  exportarr queries the app on every scrape rather than on a timer of its own, so `interval` is also how often the app gets hit. Size it against the scrape duration: Sonarr with ~400 series answers in ~2s plain, and in ~26s with v2's `ENABLE_ADDITIONAL_METRICS` (two API calls per series, one after another). `scrapeTimeout` must cover the worst scrape, and `interval` must be at least that. |
| services.main.ports[0].name | string | `"metrics"` |  |
| services.main.ports[0].port | int | `9707` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| tolerations | list | `[]` |  |
| url | string | `""` | Full URL of the app, reachable from this pod. Empty derives `http://<app>:<the app's default port>`, i.e. a Service named after the app in this release's own namespace.  Use an in-cluster Service, not a public hostname: the scrape should not depend on the gateway, and an auth proxy in front of the public route would answer with a login page.  This also becomes the `url` label on every metric exportarr emits. |
