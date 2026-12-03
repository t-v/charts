# bindery

![Version: 0.1.2](https://img.shields.io/badge/Version-0.1.2-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-bindery)](https://artifacthub.io/packages/search?repo=t-v-charts-bindery)

Self-hosted ebook and audiobook collection manager - a Readarr alternative with no single point of failure on metadata

**Homepage:** <https://github.com/vavallee/bindery>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/vavallee/bindery>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| autoscaling | object | `{"enabled":false,"maxReplicas":100,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Must stay disabled: a second replica would open the same SQLite database. |
| env | list | `[{"name":"BINDERY_PORT","value":"8787"},{"name":"BINDERY_DB_PATH","value":"/config/bindery.db"},{"name":"BINDERY_DATA_DIR","value":"/config"},{"name":"BINDERY_LOG_LEVEL","value":"info"},{"name":"BINDERY_TELEMETRY_DISABLED","value":"true"}]` | Environment variables.  ⚠️ BINDERY_LIBRARY_DIR / BINDERY_DOWNLOAD_DIR must resolve INSIDE a mounted volume. Upstream's own defaults (/books, /downloads) are placeholders that are NOT backed by a mount - a directory outside a volume writes to ephemeral container storage and is lost on restart.  A consumer running this behind a reverse proxy should also set, as extra entries here:    BINDERY_TRUSTED_PROXY - Bindery strips every X-Forwarded-* header     from a peer not in this list. Without it, Bindery cannot see     X-Forwarded-Proto/Host and believes it is reached over plain     http:// on its own Service name, which silently breaks the OIDC     redirect_uri, BINDERY_COOKIE_SECURE=auto (leaves the session     cookie non-Secure), fully-qualified OPDS feed URLs, and the     per-IP login rate limiter's view of the real client IP. Scope     this to the proxy's own pod network/CIDR, not 0.0.0.0/0 - trusting     everything lets any pod in the cluster forge X-Forwarded-For.    BINDERY_OIDC_REDIRECT_BASE_URL - OIDC provider registration itself     (issuer, client_id, allowed_groups) is configured through     Bindery's own UI (Settings -> General -> Security -> SSO/OIDC     Providers), not from values here. This variable is still worth     setting explicitly even with BINDERY_TRUSTED_PROXY configured     correctly: observed behavior is that Bindery can still build its     OIDC callback URL from its own plain-HTTP listener rather than     the forwarded headers, producing a redirect_uri mismatch at the     provider. Upstream's own docs say this variable "wins     unconditionally" when set, which bypasses that broken resolution     entirely. |
| env[4] | object | `{"name":"BINDERY_TELEMETRY_DISABLED","value":"true"}` | Anonymous daily ping to api.getbindery.dev (install id, version, os/arch, feature counts, error counts - documented in the project's PRIVACY.md). Disabled by default. |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/vavallee/bindery","tag":""}` | The Bindery image. See https://github.com/vavallee/bindery/pkgs/container/bindery. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| livenessProbe.failureThreshold | int | `5` |  |
| livenessProbe.httpGet.path | string | `"/api/v1/health"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `30` |  |
| livenessProbe.periodSeconds | int | `10` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage (the SQLite database). Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  ⚠️ Prefer a dynamically-provisioned, block-backed storage class (Longhorn or equivalent) over NFS. This is a SQLite database in WAL mode, and SQLite's locking depends on shared memory that NFS does not provide coherently - the same hazard that forces `strategyType: Recreate` above.  See `persistence` in the `common` library chart's values for the full shape. |
| podSecurityContext | object | `{"fsGroup":65532,"runAsGroup":65532,"runAsNonRoot":true,"runAsUser":65532,"seccompProfile":{"type":"RuntimeDefault"}}` | Pod security. The image is distroless/nonroot and the binary is static Go, so it needs no root and no capabilities. Upstream's own default is UID 65532; override both podSecurityContext and securityContext together if the storage backing `persistence`/`volumes` needs a different owning UID/GID. |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/api/v1/health"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| resources | object | `{"limits":{"memory":"1Gi"},"requests":{"cpu":"50m","memory":"384Mi"}}` | A single Go binary with SQLite - lighter than a typical .NET equivalent. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts, not as slowness. |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| securityContext.readOnlyRootFilesystem | bool | `true` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":8787,"protocol":"TCP"}],"type":"ClusterIP"}}` | Service configuration. |
| startupProbe | object | `{"failureThreshold":30,"periodSeconds":5,"tcpSocket":{"port":"http"}}` | Probes. Bindery answers GET /api/v1/health with 200 once it is serving. startupProbe is a tcpSocket on purpose: during a large library import the HTTP handler can be slow to answer before the DB is ready, and a failing httpGet startup probe would restart the pod mid-import. |
| strategyType | string | `"Recreate"` | Recreate, never RollingUpdate. Bindery stores everything in SQLite (WAL mode, pure-Go modernc.org/sqlite) - two pods holding the same database during a rolling update risks corruption. |
| terminationGracePeriodSeconds | int | `30` | Upstream's shutdown budget is BINDERY_SHUTDOWN_GRACE + BINDERY_JOBS_DRAIN_GRACE, 25s by default. This must stay above that sum or in-flight background jobs (library scans, imports) are SIGKILLed mid-write. |
| volumeMounts[0].mountPath | string | `"/tmp"` |  |
| volumeMounts[0].name | string | `"tmp"` |  |
| volumes | list | `[{"emptyDir":{},"name":"tmp"}]` | Library and download volumes. Empty by default - a consuming GitOps repo mounts its own shares here, matching whatever `BINDERY_LIBRARY_DIR` / `BINDERY_AUDIOBOOK_DIR` / `BINDERY_DOWNLOAD_DIR` point at in `env` above.  `tmp` is included by default: readOnlyRootFilesystem leaves nowhere to write temporary files, and Go's os.TempDir() (/tmp) is used when extracting archived releases. @schema items:   type: object   additionalProperties: true @schema |
