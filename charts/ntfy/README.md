# ntfy

![Version: 0.1.7](https://img.shields.io/badge/Version-0.1.7-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-ntfy)](https://artifacthub.io/packages/search?repo=t-v-charts-ntfy)

Pub/sub push notification server - publish with HTTP, receive on phone, desktop or CLI

**Homepage:** <https://ntfy.sh/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/binwiederhier/ntfy>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| args | list | `["serve"]` | ntfy must be started with the `serve` subcommand; the bare entrypoint prints help and exits, which presents as an instant CrashLoopBackOff with no error. |
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| enableServiceLinks | bool | `false` | Kubernetes injects NTFY_PORT=tcp://... for a Service named `ntfy`, because service-link env vars are built from the UPPERCASED SERVICE NAME - and ntfy reads its own configuration from NTFY_* variables. No `port` option exists upstream (the listener is NTFY_LISTEN_HTTP), so this is very likely inert - disabled anyway, since this exact class of collision has bitten this repo on other apps whose Service name matches their own config prefix. |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[10].name | string | `"NTFY_LOG_LEVEL"` |  |
| env[10].value | string | `"info"` |  |
| env[1].name | string | `"NTFY_LISTEN_HTTP"` |  |
| env[1].value | string | `":80"` |  |
| env[2] | object | `{"name":"NTFY_WEB_ROOT","value":"/app"}` | THE KEY SETTING - see the header comment. Moves the web app off `/` so that `/app` can be protected independently of the topic namespace. Setting this to `disable` would turn ntfy into an API-only server. |
| env[3] | object | `{"name":"NTFY_BEHIND_PROXY","value":"true"}` | Rate limiting identifies visitors by IP. Behind a reverse proxy/ gateway every request arrives from the same proxy pod address, so without this the entire internet shares ONE bucket and the first busy client throttles everybody. Upstream flags this as a hard requirement when proxied. |
| env[4] | object | `{"name":"NTFY_ENABLE_LOGIN","value":"true"}` | Allow login from the web app and API. Signup stays OFF by default: ntfy's signup has no approval step. |
| env[5].name | string | `"NTFY_ENABLE_SIGNUP"` |  |
| env[5].value | string | `"false"` |  |
| env[6] | object | `{"name":"NTFY_ENABLE_RESERVATIONS","value":"false"}` | Topic reservation is a paid-tier/Stripe concept upstream; meaningless for a self-hosted instance. |
| env[7].name | string | `"NTFY_ATTACHMENT_CACHE_DIR"` |  |
| env[7].value | string | `"/var/cache/ntfy/attachments"` |  |
| env[8].name | string | `"NTFY_ATTACHMENT_TOTAL_SIZE_LIMIT"` |  |
| env[8].value | string | `"2G"` |  |
| env[9].name | string | `"NTFY_ATTACHMENT_FILE_SIZE_LIMIT"` |  |
| env[9].value | string | `"15M"` |  |
| extraImages.dependencyWait.repository | string | `"mirror.gcr.io/library/busybox"` |  |
| extraImages.dependencyWait.tag | string | `"1.37"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"mirror.gcr.io/binwiederhier/ntfy","tag":""}` | The ntfy image. See https://hub.docker.com/r/binwiederhier/ntfy/tags. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: subscribing is a LONG-LIVED stream (/<topic>/ws, /<topic>/sse, /<topic>/json). A gateway's default request timeout would cut every subscriber off mid-stream, which clients see as a reconnect loop rather than an error - disable it per path (`timeouts.request: 0s`) if routing through one. |
| livenessProbe | object | `{"failureThreshold":5,"httpGet":{"path":"/v1/health","port":"http"},"initialDelaySeconds":10,"periodSeconds":30,"timeoutSeconds":10}` | Health endpoint returns {"healthy":true}. |
| postgres | object | `{"database":"ntfy","enabled":false,"owner":"ntfy"}` | CloudNativePG Cluster configuration. Disabled by default - see `common`'s own `_postgres.tpl` for the full shape.  Setting NTFY_DATABASE_URL (in `env`, pointed at the CNPG-generated Secret `<fullname>-db-app`) moves the message cache, the auth/ACL store and the web push subscriptions into Postgres, and IMPLICITLY enables authentication. cache-file/auth-file/web-push-file must then NOT be set - upstream rejects the combination.  NOT wired through `common.postgresEnv`: that helper emits separate HOST/PORT/NAME/USER/PASSWORD variables, but ntfy wants one connection string. A consuming GitOps repo enabling postgres should add:    env:     - name: NTFY_DATABASE_URL       valueFrom:         secretKeyRef:           name: <release>-db-app           key: uri     - name: NTFY_AUTH_DEFAULT_ACCESS       value: "deny-all"  WARNING: NTFY_AUTH_DEFAULT_ACCESS=deny-all is LOAD-BEARING once database-url is set. database-url enables auth but leaves the default access at read-write, which means an unauthenticated stranger could publish to - and subscribe to - every topic on a publicly routed server. This is the single setting that makes an instance private. |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/v1/health"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `5` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources.limits.memory | string | `"256Mi"` |  |
| resources.requests.cpu | string | `"50m"` |  |
| resources.requests.memory | string | `"64Mi"` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `80` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe.failureThreshold | int | `60` |  |
| startupProbe.httpGet.path | string | `"/v1/health"` |  |
| startupProbe.httpGet.port | string | `"http"` |  |
| startupProbe.periodSeconds | int | `5` |  |
| strategyType | string | `"Recreate"` | Recreate, never RollingUpdate. Two ntfy processes briefly sharing the attachment cache directory can delete each other's in-flight files: ntfy takes full ownership of that directory and removes anything that looks like a message ID without a matching row. |
| volumeMounts[0].mountPath | string | `"/var/cache/ntfy/attachments"` |  |
| volumeMounts[0].name | string | `"attachments"` |  |
| volumes | list | `[{"emptyDir":{"sizeLimit":"2Gi"},"name":"attachments"}]` | Attachments only. Deliberately NOT persisted by default:  ntfy expires attachments after 3 hours by default, so this is transient data by definition, and upstream warns it takes FULL ownership of the directory - it deletes anything matching the message-ID format that has no database row. Pointing that at a shared network path is asking for it to delete something else.  emptyDir also keeps a constant write stream off any NFS-backed storage. A pod restart can lose an attachment that nobody fetched within its 3-hour window; the message itself lives in Postgres (if enabled) and is unaffected. |
