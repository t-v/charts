# metube

![Version: 0.3.0](https://img.shields.io/badge/Version-0.3.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-metube)](https://artifacthub.io/packages/search?repo=t-v-charts-metube)

A web UI for youtube-dl / yt-dlp, letting you queue downloads from a browser

**Homepage:** <https://github.com/alexta69/metube>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/alexta69/metube>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/alexta69/metube","tag":""}` | The MeTube image. See https://github.com/alexta69/metube/pkgs/container/metube. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default.  ⚠️ MeTube has NO authentication of its own. If you expose this on a public hostname, put an auth proxy (Authelia ExtAuthz or equivalent) in front of it first - see the consuming repo's own SecurityPolicy / extra-manifests equivalent for the reference shape. The upstream chart is written assuming that guard already exists, so there is nothing in this chart stopping an unauthenticated route on its own.  A route that fetches a completed download back out behaves like any other large-body response: a gateway with a short default request timeout can truncate it silently (headers already sent, body cut) or return a visible 504 (nothing sent yet). Raise `timeouts.request` per path if that applies to your gateway - see charts/common's httproute helper. |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| resources | object | `{"limits":{"memory":"2Gi"},"requests":{"cpu":"10m","memory":"96Mi"}}` | Sized from observed usage in a real deployment running recent images (which bundle a BgUtils POT provider Node.js process alongside the Python app). Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness.  2Gi of headroom is not itself a measurement - it covers Python + the POT provider + several concurrent yt-dlp/ffmpeg extractions (MAX_CONCURRENT_DOWNLOADS, default 3). Bound the peak via that env var before raising this ceiling again if it is ever hit. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8081` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | Download storage. Disabled by default - a consuming GitOps repo should promote this to a real NFS-backed or Longhorn-backed volume through its own values override, matching `mountPath: /downloads`.  ⚠️ MeTube persists its download queue to `STATE_DIR` (`/downloads/.metube` by default) and replays it on every restart. A memory limit sized from idle usage alone is a trap here: if a limit this small OOM-kills the pod mid-queue, the replayed queue on restart is the EXACT workload that triggered the kill, and the pod OOM-loops without ever draining a single item. Size `resources.limits.memory` from a real queue under load, not from idle footprint - see the note on `resources` below. |
