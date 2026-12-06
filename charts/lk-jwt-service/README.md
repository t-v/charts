# lk-jwt-service

![Version: 0.1.4](https://img.shields.io/badge/Version-0.1.4-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-lk-jwt-service)](https://artifacthub.io/packages/search?repo=t-v-charts-lk-jwt-service)

MatrixRTC authorization service - mints LiveKit JWTs for Matrix room members

**Homepage:** <https://github.com/element-hq/lk-jwt-service>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/element-hq/lk-jwt-service>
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
| env | list | `[{"name":"LIVEKIT_LOG_LEVEL","value":"info"}]` | A consuming GitOps repo must supply its own LIVEKIT_URL (the public URL handed to clients, NOT an in-cluster address - the browser opens a WebSocket directly to it), LIVEKIT_KEY/LIVEKIT_SECRET (matching the LiveKit deployment's own LIVEKIT_KEYS, from its own Secret), LIVEKIT_FULL_ACCESS_HOMESERVERS (its own homeserver name, explicitly - NOT `*`, which would let any reachable server create rooms on this SFU), LIVEKIT_HS_SERVER_NAME (the Matrix server_name) and either LIVEKIT_AS_REGISTRATION_FILE (pointing at a mounted application-service registration file - see `volumes` below) or the LIVEKIT_AS_TOKEN/LIVEKIT_HS_TOKEN pair directly.  @schema items:   type: object   additionalProperties: true @schema |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/element-hq/lk-jwt-service","tag":""}` | The lk-jwt-service image. See https://github.com/element-hq/lk-jwt-service/pkgs/container/lk-jwt-service. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: this hostname is what the homeserver advertises as `livekit_service_url`, and Element Call appends its own path to it (`/sfu/get`). It must therefore keep serving at the ROOT of whatever host it is given - adding a path prefix breaks call setup with a 404 that surfaces in the browser as a call that never connects.  WARNING: no ExtAuthz SecurityPolicy belongs in front of this route, same reasoning as the LiveKit chart itself: the callers here are the WebRTC stack inside a Matrix client and the LiveKit SFU posting webhooks, neither of which follows a redirect to a login page. |
| livenessProbe | object | `{"httpGet":{"path":"/healthz","port":"http"},"initialDelaySeconds":15,"periodSeconds":30,"timeoutSeconds":5}` | /healthz is the service's own liveness endpoint and deliberately does not touch LiveKit or the homeserver - a probe that depended on either would restart this pod for someone else's outage. |
| podSecurityContext | object | `{}` |  |
| readinessProbe.httpGet.path | string | `"/healthz"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `5` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| replicaCount | int | `1` | Keep at 1 unless LIVEKIT_REDIS_URL is configured. Delegated delayed-leave jobs (MSC4140) are held in an in-memory store by default; a second replica would keep its own copy and neither would see the other's, so a participant leaving could be missed and the call left with a ghost member. |
| resources | object | `{"limits":{"memory":"256Mi"},"requests":{"cpu":"10m","memory":"64Mi"}}` | Deliberately NO cpu limit - this sits in the critical path of joining a call, and CFS throttling would show up as calls that take seconds to start. |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.runAsGroup | int | `1000` |  |
| securityContext.runAsNonRoot | bool | `true` |  |
| securityContext.runAsUser | int | `1000` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8080` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | Application service registration file. Empty by default - a consuming GitOps repo mounts its own Secret here (the SAME bytes the homeserver's own app_service_config_files reads, so the as_token/ hs_token pair can never drift between the two) and points LIVEKIT_AS_REGISTRATION_FILE at the mounted path through `env` above. |
