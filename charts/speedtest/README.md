# speedtest

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: v2](https://img.shields.io/badge/AppVersion-v2-informational?style=flat-square)

Scheduled Ookla speedtests with OIDC sign-in, a Go rewrite of Speedtest Tracker

**Homepage:** <https://github.com/henrywhitaker3/Speedtest-Tracker>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/henrywhitaker3/Speedtest-Tracker>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| acceptEula | bool | `false` | Ookla's EULA acknowledgement. The app refuses to start without it, and it is deliberately NOT defaulted to `true` here: accepting a third party's licence terms is the operator's decision to make, not a chart default that gets accepted by not reading it. |
| affinity | object | `{}` |  |
| appUiUrl | string | `""` | Browser URL for the UI, when it is served from a different origin than the API. Empty means it matches `appUrl`, which is the normal single-pod deployment. |
| appUrl | string | `""` | Public URL of this instance, scheme included. Used to build the OIDC callback and the OpenAPI docs, so it must be the externally reachable address rather than a Service DNS name. |
| auth | object | `{"adminGroup":"admin","clientId":"","enabled":false,"existingSecret":"","existingSecretKey":"AUTH_CLIENT_SECRET","groupsClaim":"groups","issuerUrl":"","scopes":"openid profile email groups offline_access"}` | Native OpenID Connect sign-in.  When enabled the UI shows a Sign in button and `POST /v1/speedtest/run` requires an authenticated user or an API token. Scheduled tests and the read-only result endpoints stay public - this gates WRITES, not the charts.  ⚠️ `issuerUrl` is the BARE issuer, with no `/.well-known/...` suffix. The app uses openid-client v6, whose `discovery()` appends the discovery path itself; passing a full discovery URL makes it request `.../.well-known/openid-configuration/.well-known/openid-configuration` and fail at startup.  The callback the provider must have registered is `{{ .Values.appUrl }}/v1/auth/callback`. |
| auth.adminGroup | string | `"admin"` | Members of this group get administrator actions. Everyone else who signs in gets an ordinary session. |
| auth.clientId | string | `""` | OIDC client ID. |
| auth.enabled | bool | `false` | Turn OIDC on. Every other value in this block is required when true. |
| auth.existingSecret | string | `""` | Name of an existing Secret holding the client secret. The chart never takes the secret as a literal value - see `existingSecretKey`. |
| auth.existingSecretKey | string | `"AUTH_CLIENT_SECRET"` | Key within `existingSecret` holding the client secret. |
| auth.groupsClaim | string | `"groups"` | ID-token claim carrying the user's groups. |
| auth.issuerUrl | string | `""` | Bare issuer URL, no discovery suffix. |
| auth.scopes | string | `"openid profile email groups offline_access"` | Requested scopes. `offline_access` is what permits silent session refresh, and a provider that does not issue refresh tokens simply ends the session after seven days instead. |
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `1` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| extraEnv | list | `[]` | Extra environment variables, appended to the ones this chart derives from the values above. Use this for the notification settings (`NOTIFICATIONS_<n>_KIND` and friends) and the weather providers, which are index-based and too open-ended to model as values. |
| extraImages.dependencyWait.repository | string | `"mirror.gcr.io/library/busybox"` |  |
| extraImages.dependencyWait.tag | string | `"1.37"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/henrywhitaker3/speedtest-tracker","tag":""}` | The Speedtest Tracker image. See https://github.com/henrywhitaker3/Speedtest-Tracker/pkgs/container/speedtest-tracker.  ⚠️ There is NO `latest` tag on this package - only `v2` and digests. Pulling `latest` fails with `not found`, which reads like a registry outage and is not one. |
| ingress.enabled | bool | `false` |  |
| ingress.hosts | list | `[]` |  |
| livenessProbe.httpGet.path | string | `"/v1/health"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `15` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| logLevel | string | `""` | Logging verbosity. |
| nodeSelector | object | `{}` |  |
| persistence | object | `{}` | Persistence. Only needed when running on SQLite (`postgres.enabled: false`), where the database is a file. A Postgres deployment needs no volume at all - this app stores nothing else on disk. |
| podAnnotations | object | `{}` |  |
| podLabels | object | `{}` |  |
| podSecurityContext | object | `{}` |  |
| postgres | object | `{"enabled":false,"envUrlName":"DB_URL"}` | PostgreSQL. CloudNativePG generates the credentials and publishes them as `<fullname>-db-app`; they are never written down here or in a SealedSecret.  `envUrlName: DB_URL` maps CNPG's ready-made `uri` key straight onto the variable this app reads, so no per-key mapping is needed. CNPG emits a `postgresql://` URI and the app's pgx driver accepts that scheme as-is.  ⚠️ `DB_DRIVER` must be set to `postgres` alongside this. The app defaults to `sqlite` and will quietly ignore `DB_URL`'s scheme, creating a SQLite file literally named after the connection string.  Disabled by default - a consuming GitOps repo should enable this (and point storageClass/backup at real infrastructure) through its own values override. See `postgres` in the `common` library chart's values for the full shape. |
| readinessProbe.httpGet.path | string | `"/v1/health"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `5` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| resources.limits.memory | string | `"256Mi"` |  |
| resources.requests.cpu | string | `"10m"` |  |
| resources.requests.memory | string | `"64Mi"` |  |
| retentionDays | string | `"0"` | How long results are kept, as a Go duration (`90d`). `0` disables cleanup entirely and keeps everything forever. |
| runtimePskExistingSecret | string | `""` | Private key for the local runtime. Set a strong, STABLE value: changing it invalidates runtime state. Supplied from a Secret rather than inline - see `runtimePskExistingSecret`. |
| runtimePskExistingSecretKey | string | `"RUNTIME_PSK"` | Key within `runtimePskExistingSecret` holding the PSK. |
| securityContext | object | `{}` |  |
| securityPolicies.main.enabled | bool | `false` | Gateway ExtAuthz. Left OFF deliberately: this app has its own OIDC (`auth.enabled`), and stacking a proxy challenge in front of an app that already authenticates means signing in twice. That double prompt is the entire reason this chart exists - see the header. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8080` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe.failureThreshold | int | `30` |  |
| startupProbe.httpGet.path | string | `"/v1/health"` |  |
| startupProbe.httpGet.port | string | `"http"` |  |
| startupProbe.periodSeconds | int | `10` |  |
| strategyType | string | `"Recreate"` |  |
| testSchedule | string | `"5 */2 * * *"` | Scheduled test cadence, a standard five-field cron expression.  ⚠️ IF ANOTHER SPEEDTEST APP RUNS ON THE SAME LINK, OFFSET THIS. Two trackers testing at once each measure the other's saturation and both record a depressed result - the data is not merely duplicated, it is wrong. Upstream's default is `5 */2 * * *`; a second instance should pick a different hour offset AND a different minute. |
| testServer | string | `""` | Comma-separated Ookla server IDs. One is chosen at random per run. Left empty, a nearby server is picked at random from Ookla's list, which makes results noisier - pinning one server is what makes a time series comparable with itself. |
| tolerations | list | `[]` |  |
