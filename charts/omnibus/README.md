# omnibus

![Version: 0.1.10](https://img.shields.io/badge/Version-0.1.10-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-omnibus)](https://artifacthub.io/packages/search?repo=t-v-charts-omnibus)

Comic and manga acquisition, library management and metadata, with native OIDC

**Homepage:** <https://github.com/hankscafe/omnibus>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/hankscafe/omnibus>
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
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1] | object | `{"name":"DATABASE_URL","value":"file:/config/omnibus.db"}` | DATABASE_URL is MANDATORY and has no default - both containers refuse to boot without it:   [prepare-datasource] DATABASE_URL is not set. Refusing to start.  Points at a generic placeholder here; a consuming GitOps repo wires this at its own CNPG Cluster's generated Secret (`<release>-db-app`, key `uri`) once `postgres.enabled` is true. |
| env[2] | object | `{"name":"OMNIBUS_ENGINE_URL","value":"http://127.0.0.1:8000"}` | The Rust engine. In Kubernetes both containers share one network namespace, so loopback is correct here where upstream's compose uses the service name `omnibus-engine`. This is also why port 8000 is not in the Service above: nothing outside the pod needs to reach it. |
| env[3] | object | `{"name":"OMNIBUS_CACHE_DIR","value":"/config/cache"}` | Upstream pre-stages these inside /config. Set explicitly so both containers agree on the paths - the engine writes files the web app then reads. |
| env[4].name | string | `"OMNIBUS_LOGS_DIR"` |  |
| env[4].value | string | `"/config/logs"` |  |
| env[5].name | string | `"OMNIBUS_BACKUPS_DIR"` |  |
| env[5].value | string | `"/config/backups"` |  |
| env[6] | object | `{"name":"NEXTAUTH_URL","value":"http://localhost:3000"}` | NextAuth's canonical URL. Must match the public URL EXACTLY and carry no trailing slash - a mismatch breaks the auth callback rather than erroring at startup, so it fails at login time with nothing useful in the logs. A consuming GitOps repo overrides this to its real hostname. |
| env[7] | object | `{"name":"NEXTAUTH_SECRET","value":"changeme"}` | Master key for everything Omnibus encrypts at rest (stored API keys, download client passwords). A consuming GitOps repo supplies a real secret here - the engine container below MUST receive the identical value: it decrypts the same database rows, and a mismatch surfaces as unexplained decryption failures rather than an obvious auth error. |
| env[8] | object | `{"name":"UMASK","value":"002"}` | Group-writable files. *arr convention. |
| extraContainers | list | `[{"env":[{"name":"TZ","value":"UTC"},{"name":"DATABASE_URL","value":"file:/config/omnibus.db"},{"name":"OMNIBUS_ENGINE_BIND","value":"0.0.0.0:8000"},{"name":"MY_POD_IP","valueFrom":{"fieldRef":{"fieldPath":"status.podIP"}}},{"name":"OMNIBUS_NODE_URL","value":"http://$(MY_POD_IP):3000"},{"name":"OMNIBUS_CACHE_DIR","value":"/config/cache"},{"name":"OMNIBUS_BACKUPS_DIR","value":"/config/backups"},{"name":"NEXTAUTH_SECRET","value":"changeme"},{"name":"UMASK","value":"002"}],"image":"{{ include \"common.imageRef\" (dict \"ctx\" $ \"key\" \"engine\") }}","imagePullPolicy":"IfNotPresent","name":"engine","resources":{"limits":{"memory":"2Gi"},"requests":{"cpu":"50m","memory":"256Mi"}},"volumeMounts":[{"mountPath":"/config/cache","name":"cache"}]}]` | The Rust engine. MANDATORY since upstream v1.2.0 - without it "every scan/conversion/metadata/search job fails with `fetch failed`", which reads like a network problem rather than a missing container.  It must see the SAME volumes at the SAME paths as the web container, because the two exchange filesystem paths rather than file contents. A consuming GitOps repo adding real library/downloads volumes above must add matching mounts here too.  @schema items:   type: object   additionalProperties: true @schema |
| extraContainers[0].env[1] | object | `{"name":"DATABASE_URL","value":"file:/config/omnibus.db"}` | The engine talks to the database directly and refuses to boot without this, exactly like the web container:   ERROR omnibus_engine] DATABASE_URL is not set ... Refusing to start. |
| extraContainers[0].env[2] | object | `{"name":"OMNIBUS_ENGINE_BIND","value":"0.0.0.0:8000"}` | Bind address. Upstream's default, stated explicitly so it is obvious the engine listens on all interfaces inside the pod rather than only loopback. |
| extraContainers[0].env[3] | object | `{"name":"MY_POD_IP","valueFrom":{"fieldRef":{"fieldPath":"status.podIP"}}}` | The engine calls back into the web app to fire job-completion notifications.  WARNING: NOT loopback, unlike OMNIBUS_ENGINE_URL above. The engine binds 0.0.0.0:8000 so 127.0.0.1 reaches it, but Next.js binds the POD IP only - 127.0.0.1:3000 is refused from inside the very container serving it. The pod IP comes from the downward API rather than the Service name, so the callback stays inside the pod instead of going out through kube-proxy and back. |
| extraContainers[0].env[5] | object | `{"name":"OMNIBUS_CACHE_DIR","value":"/config/cache"}` | MUST match the web container exactly: the engine writes cache entries and backups that the web app then serves. |
| extraImages.dependencyWait | object | `{"repository":"mirror.gcr.io/library/busybox","tag":"1.37"}` | busybox for the wait-for-postgres / wait-for-redis initContainers that common.deployment injects because postgres and redis are enabled below. |
| extraImages.engine | object | `{"repository":"ghcr.io/hankscafe/omnibus-engine","tag":""}` | The Rust engine sidecar, see extraContainers below.  WARNING: MUST MATCH `image.tag` ABOVE. The two are released together and talk to the same database schema - this is not a tag that moves on its own. Upgrading omnibus means moving both in one commit. |
| extraImages.redis | object | `{"repository":"quay.io/opstree/redis","tag":"v7.0.15"}` | The Redis the operator starts for `redis:` below. |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/hankscafe/omnibus","tag":""}` | The omnibus image. See https://github.com/hankscafe/omnibus/pkgs/container/omnibus.  NOTE: tags carry a `v` prefix - `1.4.5` is a 404, `v1.4.5` resolves. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| livenessProbe.failureThreshold | int | `5` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `30` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage, including the SQLite database when postgres.enabled is false. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  NOTE: the per-key form (named entries like `config:`, each with its own `enabled`), NOT the single `enabled: false` top-level shape - a consuming GitOps repo overriding this with `persistence.config.enabled: true` would otherwise merge alongside the leftover top-level `enabled: false` key and common.pvc would take the single-PVC branch instead of the named-PVC one, silently rendering nothing. |
| podSecurityContext | object | `{"fsGroup":1000,"runAsGroup":1000,"runAsUser":1000}` | uid 1000 - the image's own `node` user.  The web container rewrites its Prisma datasource at startup:   Error: EACCES: permission denied, open '/app/prisma/schema.prisma' /app/prisma is owned by node:node (1000:1000) inside the image, so running as a different uid (e.g. the 99:100 some other self-hosted apps default to) makes that write fail and the container exits before it ever reaches the database. |
| postgres | object | `{"enabled":false,"envUrlName":"DATABASE_URL"}` | CloudNativePG Cluster configuration. Disabled by default - see `common`'s own `_postgres.tpl` for the full shape.  Upstream's default is `DATABASE_URL: file:/config/omnibus.db`, a Prisma/ SQLite database - fine on local disk, but SQLite in WAL mode needs POSIX locking that a network filesystem does not provide coherently. Upstream ships docker-compose.postgres.yml, so Postgres is a supported configuration, not a workaround. |
| postgres.envUrlName | string | `"DATABASE_URL"` | Prisma reads one connection URL. envUrlName points it at CNPG's own `uri` key via secretKeyRef, so the password never appears in the pod spec. See the `DATABASE_URL` entry in `env` below, which reads this same secret explicitly rather than through envUrlName/common.postgresEnv - the engine container needs the identical variable, and values.yaml is parsed as YAML before any templating, so a bare `{{ include }}` line inside a list is a parse error. |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `10` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| redis | object | `{"enabled":false,"persistence":true,"size":"1Gi"}` | Job queue. Omnibus requires Redis - scans, conversions and metadata lookups are queued, not run inline. Disabled by default; a consuming GitOps repo must also set OMNIBUS_REDIS_URL in `env` below when enabling this, since common.redisEnv would emit REDIS_URL and Omnibus reads OMNIBUS_REDIS_URL instead. |
| resources.limits.memory | string | `"2Gi"` |  |
| resources.requests.cpu | string | `"75m"` |  |
| resources.requests.memory | string | `"384Mi"` |  |
| securityContext | object | `{}` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `3000` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe | object | `{"failureThreshold":60,"httpGet":{"path":"/","port":"http"},"periodSeconds":5}` | Next.js build + database migrations on first start. |
| strategyType | string | `"Recreate"` | A rolling update would briefly run two pods against one database and one /config directory. |
| tolerations | list | `[]` |  |
| volumeMounts[0].mountPath | string | `"/config/cache"` |  |
| volumeMounts[0].name | string | `"cache"` |  |
| volumes | list | `[{"emptyDir":{"sizeLimit":"10Gi"},"name":"cache"}]` | Image conversion / thumbnail cache.  emptyDir, deliberately not on the config volume. It is regenerable by definition and written constantly while reading, so pushing that traffic over a network filesystem makes every page turn a network round trip. sizeLimit caps it so a runaway cache evicts this pod rather than filling the node's disk.  @schema items:   required: [] @schema |
