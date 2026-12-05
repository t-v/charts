# suwayomi

![Version: 0.1.2](https://img.shields.io/badge/Version-0.1.2-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

Manga reader server running Mihon/Tachiyomi extensions

**Homepage:** <https://suwayomi.org/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/Suwayomi/Suwayomi-Server>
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
| autoscaling | object | `{"enabled":false,"maxReplicas":1,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Must stay disabled: single writer on its data directory and typically a shared library mount. |
| dependencies | list | `[]` | Block startup until Postgres answers, when postgres is in use - see the `env` comment above. Empty by default since postgres is optional here (SQLite is upstream's own default). |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1].name | string | `"BIND_IP"` |  |
| env[1].value | string | `"0.0.0.0"` |  |
| env[2].name | string | `"BIND_PORT"` |  |
| env[2].value | string | `"4567"` |  |
| env[3].name | string | `"AUTH_MODE"` |  |
| env[3].value | string | `"ui_login"` |  |
| env[4] | object | `{"name":"AUTH_USERNAME","value":"admin"}` | Disabled/placeholder by default - a consuming GitOps repo wires this at its own sealed credential. |
| env[5].name | string | `"AUTH_PASSWORD"` |  |
| env[5].value | string | `"CHANGEME"` |  |
| extraImages.dependencyWait | object | `{"repository":"mirror.gcr.io/library/busybox","tag":"1.37"}` | busybox for the wait-for-postgres initContainer common.deployment injects from the `dependencies:` entry below, when postgres is used. |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"ghcr.io/suwayomi/suwayomi-server"` |  |
| image.tag | string | `""` |  |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: a homepage-style widget authenticating with Basic auth will NOT work against AUTH_MODE: ui_login - /api/graphql answers HTTP 200 with a GraphQL "Unauthorized" error body for both authenticated and unauthenticated requests, because ui_login expects a JWT from its own login mutation instead. |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `90` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/home/suwayomi/.local/share/Tachidesk"}}` | Config storage (Tachidesk data directory: profiles, thumbnails, the SQLite database if Postgres is not used). Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override. |
| podSecurityContext.fsGroup | int | `100` |  |
| podSecurityContext.runAsGroup | int | `100` |  |
| podSecurityContext.runAsNonRoot | bool | `true` |  |
| podSecurityContext.runAsUser | int | `99` |  |
| readinessProbe.failureThreshold | int | `6` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `60` |  |
| readinessProbe.periodSeconds | int | `15` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| replicaCount | int | `1` |  |
| resources.limits.memory | string | `"2Gi"` |  |
| resources.requests.cpu | string | `"500m"` |  |
| resources.requests.memory | string | `"1Gi"` |  |
| secrets | object | `{}` | Secret configuration, keyed by secret name. Empty by default - a consuming GitOps repo sealing its own auth credential adds an entry here, or more commonly manages it entirely outside this chart (as a SealedSecret in its own manifests) and only references it by name from `env` above. |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.runAsGroup | int | `100` |  |
| securityContext.runAsNonRoot | bool | `true` |  |
| securityContext.runAsUser | int | `99` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `4567` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` |  |
| tolerations | list | `[]` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | Library/download volumes. Empty by default - a consuming GitOps repo mounts its own media shares here through its own values override. |
