# maintainerr

![Version: 0.1.4](https://img.shields.io/badge/Version-0.1.4-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-maintainerr)](https://artifacthub.io/packages/search?repo=t-v-charts-maintainerr)

Rule-based media library cleanup for Sonarr, Radarr and Seerr

**Homepage:** <https://github.com/jorenn92/Maintainerr>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/jorenn92/Maintainerr>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| autoscaling | object | `{"enabled":false,"maxReplicas":100,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Genuinely single-instance: one SQLite file on a ReadWriteOnce volume. |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1].name | string | `"TELEMETRY"` |  |
| env[1].value | string | `"off"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/maintainerr/maintainerr","tag":""}` | The Maintainerr image. See https://github.com/jorenn92/Maintainerr/pkgs/container/maintainerr.  The project moved from the `jorenn92` namespace to its own `maintainerr` org. The old path still resolves but is not where releases are published. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| livenessProbe | object | `{"httpGet":{"path":"/api/health/live","port":"http"},"initialDelaySeconds":30,"periodSeconds":30,"timeoutSeconds":10}` | `/live` checks the process only; `/ready` also checks the database and returns 503 while it is unreachable - which is exactly the split these two probes want, so a slow database never triggers a restart loop. |
| persistence | object | `{"enabled":false}` | Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  WARNING: the top-level `enabled: true` form is NOT auto-mounted by common.persistenceVolumes/VolumeMounts (that only applies to the keyed `persistence.<key>` form) - a consuming GitOps repo enabling this must also set `volumes`/`volumeMounts` below to reference the resulting PVC by name (defaults to `<release>-maintainerr` unless `claimName` is set). |
| podSecurityContext | object | `{"fsGroup":1000,"runAsGroup":1000,"runAsUser":1000}` | Maintainerr runs as a FIXED 1000:1000 and needs its data directory writable, so this cannot live on an NFS export that squashes every client to a different uid/gid and refuses chown - a storage class that honours fsGroup (like Longhorn) is required if persistence is enabled. |
| readinessProbe.httpGet.path | string | `"/api/health/ready"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `10` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| resources | object | `{"limits":{"memory":"2Gi"},"requests":{"cpu":"50m","memory":"256Mi"}}` | Rule evaluation is bursty - it walks the whole library on a schedule - so the memory limit is well above idle. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `6246` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe.failureThreshold | int | `30` |  |
| startupProbe.httpGet.path | string | `"/api/health/live"` |  |
| startupProbe.httpGet.port | string | `"http"` |  |
| startupProbe.periodSeconds | int | `10` |  |
| strategyType | string | `"Recreate"` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` |  |
