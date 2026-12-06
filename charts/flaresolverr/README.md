# flaresolverr

![Version: 0.3.8](https://img.shields.io/badge/Version-0.3.8-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-flaresolverr)](https://artifacthub.io/packages/search?repo=t-v-charts-flaresolverr)

A proxy server that bypasses Cloudflare and DDoS-Guard protection, using a headless browser

**Homepage:** <https://github.com/flaresolverr/flaresolverr>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/flaresolverr/flaresolverr>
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
| autoscaling.targetMemoryUtilizationPercentage | int | `80` |  |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1].name | string | `"LOG_LEVEL"` |  |
| env[1].value | string | `"info"` |  |
| env[2].name | string | `"LOG_HTML"` |  |
| env[2].value | string | `"false"` |  |
| env[3].name | string | `"CAPTCHA_SOLVER"` |  |
| env[3].value | string | `"none"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/flaresolverr/flaresolverr","tag":""}` | The FlareSolverr image. See https://github.com/flaresolverr/flaresolverr/pkgs/container/flaresolverr. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default and should stay that way for most deployments.  ⚠️ FlareSolverr is a HEADLESS PROXY API with no authentication of its own. On a public hostname it is an open request proxy - putting SSO in front of it does not help, since the apps that consume it (Prowlarr, Jackett, etc.) are non-browser clients that cannot follow an OIDC redirect either. Reach it over cluster DNS instead:   http://<release-name>.<namespace>.svc.cluster.local:8191/ Enable ingress only for a deliberately-scoped debugging need, and prefer `kubectl port-forward` for that over a route at all. |
| livenessProbe | object | `{"failureThreshold":5,"httpGet":{"path":"/health","port":"http"},"initialDelaySeconds":15,"periodSeconds":15,"timeoutSeconds":30}` | Loosened from the Kubernetes probe defaults (1s timeout / 3 tries, i.e. the probe gives up after 3s). A real Cloudflare challenge solve can legitimately take 30-65s with `/health` blocked behind the same single-threaded solver - the Kubernetes defaults kill a healthy pod mid-solve (CrashLoopBackOff, not an actual crash). |
| readinessProbe.failureThreshold | int | `5` |  |
| readinessProbe.httpGet.path | string | `"/health"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `15` |  |
| readinessProbe.periodSeconds | int | `15` |  |
| readinessProbe.timeoutSeconds | int | `30` |  |
| resources | object | `{"limits":{"memory":"3072Mi"},"requests":{"cpu":"200m","memory":"1280Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness.  This workload (a headless Chromium driving a challenge solver) spikes well past its idle footprint on every request: a browser spawns per solve. Size both the memory AND cpu request from that peak, not from idle usage - an undersized cpu request lets the scheduler believe this pod needs almost nothing and pack a node accordingly, which a real solve then contends for. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8191` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` |  |
