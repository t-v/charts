# kavita

![Version: 0.1.3](https://img.shields.io/badge/Version-0.1.3-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-kavita)](https://artifacthub.io/packages/search?repo=t-v-charts-kavita)

Self-hosted comics, manga and ebook server with a built-in reader

**Homepage:** <https://github.com/Kareadita/Kavita>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/Kareadita/Kavita>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| autoscaling | object | `{"enabled":false,"maxReplicas":1,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Must stay disabled: a second replica would open the same SQLite database. |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/kareadita/kavita","tag":""}` | The Kavita image. See https://github.com/Kareadita/Kavita/pkgs/container/kavita. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: a consumer should disable the gateway's response timeout for this route (`timeouts.request: 0s` per path). Kavita's `/api/download/volume` zips the whole volume server-side before sending anything, so a large volume can run well past a typical 15s gateway timeout with zero bytes sent - a clean, visible 504 rather than truncated output, but still a download that never completes. |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.httpGet.path | string | `"/api/health"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `30` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/kavita/config"}}` | Config and database storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| podSecurityContext | object | `{}` | Kavita has no PUID/PGID support - set this to whatever UID/GID owns the actual storage if it squashes ownership (an NFS export, for example). |
| readinessProbe.failureThreshold | int | `6` |  |
| readinessProbe.httpGet.path | string | `"/api/health"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `15` |  |
| readinessProbe.periodSeconds | int | `15` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| resources | object | `{"limits":{"memory":"1472Mi"},"requests":{"cpu":"25m","memory":"608Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `5000` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` | SQLite databases on config. Two pods holding it during a rolling update risks corruption, because SQLite's locking relies on shared memory a network filesystem does not provide coherently. |
| volumeMounts | list | `[]` | Mount points matching `volumes` above. |
| volumes | list | `[]` | Library volumes (manga, comics, ebooks, etc). Empty by default - a consuming GitOps repo mounts its own media shares here through its own values override. Mount anything also managed by another tool (an importer/renamer, for example) read-only - two managers on one library is how files get silently reorganised. |
