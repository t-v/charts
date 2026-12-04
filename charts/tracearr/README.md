# tracearr

![Version: 0.1.1](https://img.shields.io/badge/Version-0.1.1-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 3.3.0](https://img.shields.io/badge/AppVersion-3.3.0-informational?style=flat-square)

Real-time monitoring for Plex, Jellyfin and Emby - active streams, playback history and per-user watch stats

**Homepage:** <https://tracearr.com>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/connorgallopo/Tracearr>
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
| autoscaling.enabled | bool | `false` |  |
| enableServiceLinks | bool | `false` | REQUIRED. Kubernetes injects a legacy service-link variable for every Service in the namespace, named <SERVICE>_PORT - which collides with Tracearr's own PORT env var if the release is ever named such that the generated variable name matches. Nothing here depends on service links, so turning them off is free and avoids any future name collision. |
| env[0].name | string | `"NODE_ENV"` |  |
| env[0].value | string | `"production"` |  |
| env[1].name | string | `"HOST"` |  |
| env[1].value | string | `"0.0.0.0"` |  |
| env[2].name | string | `"PORT"` |  |
| env[2].value | string | `"3000"` |  |
| env[3].name | string | `"LOG_LEVEL"` |  |
| env[3].value | string | `"info"` |  |
| env[4] | object | `{"name":"TRUST_PROXY","value":"false"}` | Needed when a reverse proxy sits in front (TRUST_PROXY): rate limits, session recording and the client address Tracearr forwards to the media server to resolve correctly all depend on it. Without it, X-Forwarded-Host is ignored and SSO login breaks behind a gateway. |
| env[5] | object | `{"name":"CORS_ORIGIN","value":""}` | Origins other than Tracearr's own public hostname that may use a signed-in session. Does NOT need to include the public hostname itself - that is accepted automatically. |
| env[6].name | string | `"IMAGE_CACHE_DIR"` |  |
| env[6].value | string | `"/app/data/image-cache"` |  |
| extraImages.dependencyWait.repository | string | `"mirror.gcr.io/library/busybox"` |  |
| extraImages.dependencyWait.tag | string | `"1.37"` |  |
| extraImages.redis.repository | string | `"mirror.gcr.io/library/redis"` |  |
| extraImages.redis.tag | string | `"8-alpine"` |  |
| extraImages.timescaledb.repository | string | `"mirror.gcr.io/timescale/timescaledb-ha"` |  |
| extraImages.timescaledb.tag | string | `"pg18.1-ts2.25.0"` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"ghcr.io/connorgallopo/tracearr"` |  |
| image.tag | string | `""` |  |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: Tracearr uses WebSocket (Socket.io) for real-time dashboard/mobile updates and SSE for session streaming - upstream's own ingress docs call out that a proxy must support HTTP upgrades and long-lived connections. Envoy Gateway supports upgrades natively (no special annotation needed, unlike nginx), but check any gateway-wide request timeout a consumer may have configured; a short one will stall the dashboard's live-updating cards. |
| integration.argocdImageUpdater.enabled | bool | `false` |  |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.httpGet.path | string | `"/health"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `15` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"backups":{"accessModes":["ReadWriteOnce"],"enabled":false,"size":"10Gi"},"image-cache":{"accessModes":["ReadWriteOnce"],"enabled":false,"size":"5Gi"}}` | /app/data/image-cache (poster/artwork cache, safe to lose) and /data/backup (scheduled DB exports Tracearr writes itself). Disabled by default - a consuming GitOps repo should promote these to real persistent storage through its own values override.  Keyed persistence form, same idiom as this organization's floppy and qbittorrent charts - but these two are plain volumes referenced via the pod-level `volumes:`/`volumeMounts:` block below instead of common.persistenceVolumes, because their mountPath is already spelled out there. This block exists purely to render the PVCs themselves. |
| podSecurityContext | object | `{"fsGroup":1001}` | Dockerfile user: 1001:1001 (tracearr:nodejs) - see upstream's own values.yaml. |
| postgres | object | `{"catalog":{"enabled":true,"images":[{"image":"mirror.gcr.io/timescale/timescaledb-ha:pg18.1-ts2.25.0","major":18}],"name":"tracearr-timescaledb"},"database":"tracearr","enabled":false,"envUrlName":null,"imageCatalogRef":{"major":18,"name":"tracearr-timescaledb"},"owner":"tracearr","podSecurityContext":{"fsGroup":1000},"postInitApplicationSQL":["CREATE EXTENSION IF NOT EXISTS \"timescaledb\";","CREATE EXTENSION IF NOT EXISTS \"timescaledb_toolkit\";","CREATE EXTENSION IF NOT EXISTS \"pg_trgm\";"],"postgresql":{"parameters":{"checkpoint_completion_target":"0.9","effective_cache_size":"2GB","effective_io_concurrency":"200","maintenance_work_mem":"256MB","max_locks_per_transaction":"4096","max_wal_size":"2GB","random_page_cost":"1.1","shared_buffers":"512MB","wal_buffers":"64MB","work_mem":"16MB"},"shared_preload_libraries":["timescaledb"]},"resources":{"limits":{"memory":"4Gi"},"requests":{"cpu":"500m","memory":"2Gi"}},"securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":false,"runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}}` | -------------------------------------------------------------------------  Disabled by default. A consuming GitOps repo enables this and supplies its own storage class, backup target and resource sizing.  WARNING: TimescaleDB extension/hypertable restore has its own gotchas (UID mismatch, Argo deadlock, extension ownership, hidden rows mid-restore) - document them in the consuming repo before migrating a real database with this chart. |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/health"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `5` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| redis | object | `{"enabled":false,"persistence":false,"redisConfig":{"additionalRedisConfig":"tracearr-redis-config"},"size":"2Gi"}` | -------------------------------------------------------------------------  Mandatory, not optional caching: Tracearr uses BullMQ for background job processing, which requires maxmemory-policy noeviction - an evicting Redis silently corrupts job queues. AOF persistence (not RDB) matters because a lost job queue means missed stream-start notifications, not just a cold cache.  redisConfig.additionalRedisConfig takes a ConfigMap NAME, not inline config - the actual directives are rendered into that ConfigMap by templates/redis-config.yaml. |
| resources.limits.cpu | string | `"2"` |  |
| resources.limits.memory | string | `"1Gi"` |  |
| resources.requests.cpu | string | `"250m"` |  |
| resources.requests.memory | string | `"512Mi"` |  |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| securityContext.readOnlyRootFilesystem | bool | `false` |  |
| securityContext.runAsGroup | int | `1001` |  |
| securityContext.runAsNonRoot | bool | `true` |  |
| securityContext.runAsUser | int | `1001` |  |
| securityContext.seccompProfile.type | string | `"RuntimeDefault"` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `3000` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe.failureThreshold | int | `30` |  |
| startupProbe.httpGet.path | string | `"/health"` |  |
| startupProbe.httpGet.port | string | `"http"` |  |
| startupProbe.periodSeconds | int | `5` |  |
| strategyType | string | `"Recreate"` | Recreate, not RollingUpdate. Tracearr's own image-cache and backup volumes are typically ReadWriteOnce, so a second pod cannot attach them while the first still holds them. |
| tolerations | list | `[]` |  |
| volumeMounts[0].mountPath | string | `"/data/backup"` |  |
| volumeMounts[0].name | string | `"backups"` |  |
| volumeMounts[1].mountPath | string | `"/app/data/image-cache"` |  |
| volumeMounts[1].name | string | `"image-cache"` |  |
| volumes[0].name | string | `"backups"` |  |
| volumes[0].persistentVolumeClaim.claimName | string | `"tracearr-backups"` |  |
| volumes[1].name | string | `"image-cache"` |  |
| volumes[1].persistentVolumeClaim.claimName | string | `"tracearr-image-cache"` |  |
