# immich

![Version: 0.1.3](https://img.shields.io/badge/Version-0.1.3-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: v3.2.2](https://img.shields.io/badge/AppVersion-v3.2.2-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-immich)](https://artifacthub.io/packages/search?repo=t-v-charts-immich)

Self-hosted photo and video management with CLIP/face-recognition search

**Homepage:** <https://immich.app>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/immich-app/immich>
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
| components.machine-learning.env[0].name | string | `"MACHINE_LEARNING_CACHE_FOLDER"` |  |
| components.machine-learning.env[0].value | string | `"/cache"` |  |
| components.machine-learning.env[1].name | string | `"TZ"` |  |
| components.machine-learning.env[1].value | string | `"UTC"` |  |
| components.machine-learning.image.repository | string | `"ghcr.io/immich-app/immich-machine-learning"` |  |
| components.machine-learning.image.tag | string | `""` |  |
| components.machine-learning.ingress.enabled | bool | `false` |  |
| components.machine-learning.livenessProbe.failureThreshold | int | `5` |  |
| components.machine-learning.livenessProbe.httpGet.path | string | `"/ping"` |  |
| components.machine-learning.livenessProbe.httpGet.port | string | `"http"` |  |
| components.machine-learning.livenessProbe.periodSeconds | int | `30` |  |
| components.machine-learning.livenessProbe.timeoutSeconds | int | `10` |  |
| components.machine-learning.postgres.enabled | bool | `false` |  |
| components.machine-learning.readinessProbe.failureThreshold | int | `3` |  |
| components.machine-learning.readinessProbe.httpGet.path | string | `"/ping"` |  |
| components.machine-learning.readinessProbe.httpGet.port | string | `"http"` |  |
| components.machine-learning.readinessProbe.periodSeconds | int | `10` |  |
| components.machine-learning.readinessProbe.timeoutSeconds | int | `5` |  |
| components.machine-learning.redis.enabled | bool | `false` |  |
| components.machine-learning.resources.limits.memory | string | `"4Gi"` |  |
| components.machine-learning.resources.requests.cpu | string | `"200m"` |  |
| components.machine-learning.resources.requests.memory | string | `"1280Mi"` |  |
| components.machine-learning.services.main.ports[0].name | string | `"http"` |  |
| components.machine-learning.services.main.ports[0].port | int | `3003` |  |
| components.machine-learning.services.main.ports[0].protocol | string | `"TCP"` |  |
| components.machine-learning.services.main.ports[0].targetPort | int | `3003` |  |
| components.machine-learning.services.main.type | string | `"ClusterIP"` |  |
| components.machine-learning.startupProbe.failureThreshold | int | `60` |  |
| components.machine-learning.startupProbe.httpGet.path | string | `"/ping"` |  |
| components.machine-learning.startupProbe.httpGet.port | string | `"http"` |  |
| components.machine-learning.startupProbe.periodSeconds | int | `10` |  |
| components.machine-learning.volumeMounts[0].mountPath | string | `"/cache"` |  |
| components.machine-learning.volumeMounts[0].name | string | `"model-cache"` |  |
| components.machine-learning.volumes[0].name | string | `"model-cache"` |  |
| components.machine-learning.volumes[0].persistentVolumeClaim.claimName | string | `"immich-model-cache"` |  |
| components.server.env[0].name | string | `"IMMICH_MACHINE_LEARNING_URL"` |  |
| components.server.env[0].value | string | `"http://immich-machine-learning:3003"` |  |
| components.server.env[10].name | string | `"TZ"` |  |
| components.server.env[10].value | string | `"UTC"` |  |
| components.server.env[1].name | string | `"IMMICH_MEDIA_LOCATION"` |  |
| components.server.env[1].value | string | `"/data"` |  |
| components.server.env[2].name | string | `"IMMICH_CONFIG_FILE"` |  |
| components.server.env[2].value | string | `"/config/immich.json"` |  |
| components.server.env[3].name | string | `"DB_HOSTNAME"` |  |
| components.server.env[3].valueFrom.secretKeyRef.key | string | `"host"` |  |
| components.server.env[3].valueFrom.secretKeyRef.name | string | `"immich-db-app"` |  |
| components.server.env[4].name | string | `"DB_PORT"` |  |
| components.server.env[4].valueFrom.secretKeyRef.key | string | `"port"` |  |
| components.server.env[4].valueFrom.secretKeyRef.name | string | `"immich-db-app"` |  |
| components.server.env[5].name | string | `"DB_DATABASE_NAME"` |  |
| components.server.env[5].valueFrom.secretKeyRef.key | string | `"dbname"` |  |
| components.server.env[5].valueFrom.secretKeyRef.name | string | `"immich-db-app"` |  |
| components.server.env[6].name | string | `"DB_USERNAME"` |  |
| components.server.env[6].valueFrom.secretKeyRef.key | string | `"username"` |  |
| components.server.env[6].valueFrom.secretKeyRef.name | string | `"immich-db-app"` |  |
| components.server.env[7].name | string | `"DB_PASSWORD"` |  |
| components.server.env[7].valueFrom.secretKeyRef.key | string | `"password"` |  |
| components.server.env[7].valueFrom.secretKeyRef.name | string | `"immich-db-app"` |  |
| components.server.env[8].name | string | `"REDIS_HOSTNAME"` |  |
| components.server.env[8].value | string | `"immich-redis.immich.svc.cluster.local"` |  |
| components.server.env[9].name | string | `"REDIS_PORT"` |  |
| components.server.env[9].value | string | `"6379"` |  |
| components.server.initContainers[0].args[0] | string | `"const fs = require('fs');\nconst cfg = JSON.parse(fs.readFileSync('/config-src/immich.json', 'utf8'));\nif (cfg.oauth && process.env.OAUTH_CLIENT_SECRET) {\n  cfg.oauth.clientSecret = process.env.OAUTH_CLIENT_SECRET;\n}\nfs.writeFileSync('/config/immich.json', JSON.stringify(cfg, null, 2));\nconsole.log('rendered immich.json, oauth.enabled =', cfg.oauth && cfg.oauth.enabled);\n"` |  |
| components.server.initContainers[0].command[0] | string | `"node"` |  |
| components.server.initContainers[0].command[1] | string | `"-e"` |  |
| components.server.initContainers[0].env[0].name | string | `"OAUTH_CLIENT_SECRET"` |  |
| components.server.initContainers[0].env[0].value | string | `""` |  |
| components.server.initContainers[0].image | string | `"{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}"` |  |
| components.server.initContainers[0].name | string | `"render-config"` |  |
| components.server.initContainers[0].volumeMounts[0].mountPath | string | `"/config-src"` |  |
| components.server.initContainers[0].volumeMounts[0].name | string | `"config-src"` |  |
| components.server.initContainers[0].volumeMounts[0].readOnly | bool | `true` |  |
| components.server.initContainers[0].volumeMounts[1].mountPath | string | `"/config"` |  |
| components.server.initContainers[0].volumeMounts[1].name | string | `"config"` |  |
| components.server.livenessProbe.failureThreshold | int | `5` |  |
| components.server.livenessProbe.httpGet.path | string | `"/api/server/ping"` |  |
| components.server.livenessProbe.httpGet.port | string | `"http"` |  |
| components.server.livenessProbe.periodSeconds | int | `30` |  |
| components.server.livenessProbe.timeoutSeconds | int | `10` |  |
| components.server.readinessProbe.failureThreshold | int | `3` |  |
| components.server.readinessProbe.httpGet.path | string | `"/api/server/ping"` |  |
| components.server.readinessProbe.httpGet.port | string | `"http"` |  |
| components.server.readinessProbe.periodSeconds | int | `10` |  |
| components.server.readinessProbe.timeoutSeconds | int | `5` |  |
| components.server.resources.limits.memory | string | `"4Gi"` |  |
| components.server.resources.requests.cpu | string | `"100m"` |  |
| components.server.resources.requests.memory | string | `"2048Mi"` |  |
| components.server.services.main.ports[0].name | string | `"http"` |  |
| components.server.services.main.ports[0].port | int | `2283` |  |
| components.server.services.main.ports[0].protocol | string | `"TCP"` |  |
| components.server.services.main.ports[0].targetPort | int | `2283` |  |
| components.server.services.main.type | string | `"ClusterIP"` |  |
| components.server.startupProbe.failureThreshold | int | `60` |  |
| components.server.startupProbe.httpGet.path | string | `"/api/server/ping"` |  |
| components.server.startupProbe.httpGet.port | string | `"http"` |  |
| components.server.startupProbe.periodSeconds | int | `10` |  |
| components.server.volumeMounts[0].mountPath | string | `"/config"` |  |
| components.server.volumeMounts[0].name | string | `"config"` |  |
| components.server.volumeMounts[0].readOnly | bool | `true` |  |
| components.server.volumes[0].configMap.name | string | `"immich-config"` |  |
| components.server.volumes[0].name | string | `"config-src"` |  |
| components.server.volumes[1].emptyDir | object | `{}` |  |
| components.server.volumes[1].name | string | `"config"` |  |
| enableServiceLinks | bool | `false` |  |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| extraImages.dependencyWait.repository | string | `"mirror.gcr.io/library/busybox"` |  |
| extraImages.dependencyWait.tag | string | `"1.37"` |  |
| extraImages.postgres.repository | string | `"ghcr.io/tensorchord/cloudnative-vectorchord"` |  |
| extraImages.postgres.tag | string | `""` |  |
| extraImages.redis.repository | string | `"quay.io/opstree/redis"` |  |
| extraImages.redis.tag | string | `""` |  |
| image.autoUpdate | bool | `false` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"ghcr.io/immich-app/immich-server"` |  |
| image.tag | string | `""` |  |
| imageUpdater.enabled | bool | `false` |  |
| immichConfig | object | `{}` |  |
| ingress.enabled | bool | `false` |  |
| ingress.hosts | list | `[]` |  |
| ingress.requestTimeout | string | `"0s"` |  |
| machineLearning.cache.size | string | `"10Gi"` |  |
| machineLearning.cache.storageClass | string | `""` |  |
| machineLearning.env[0].name | string | `"TZ"` |  |
| machineLearning.env[0].value | string | `"UTC"` |  |
| machineLearning.image.repository | string | `"ghcr.io/immich-app/immich-machine-learning"` |  |
| machineLearning.image.tag | string | `""` |  |
| machineLearning.resources.limits.memory | string | `"4Gi"` |  |
| machineLearning.resources.requests.cpu | string | `"200m"` |  |
| machineLearning.resources.requests.memory | string | `"1Gi"` |  |
| mediaVolume | object | `{}` |  |
| oauth.existingSecret | string | `""` |  |
| oauth.secretKey | string | `"OAUTH_CLIENT_SECRET"` |  |
| podSecurityContext | object | `{}` |  |
| postgres.database | string | `"immich"` |  |
| postgres.enabled | bool | `true` |  |
| postgres.imageName | string | `"{{ include \"common.imageRef\" (dict \"ctx\" $ \"key\" \"postgres\") }}"` |  |
| postgres.owner | string | `"immich"` |  |
| postgres.postInitApplicationSQL[0] | string | `"CREATE EXTENSION IF NOT EXISTS \"vector\""` |  |
| postgres.postInitApplicationSQL[1] | string | `"CREATE EXTENSION IF NOT EXISTS \"vchord\" CASCADE"` |  |
| postgres.postInitApplicationSQL[2] | string | `"CREATE EXTENSION IF NOT EXISTS \"cube\""` |  |
| postgres.postInitApplicationSQL[3] | string | `"CREATE EXTENSION IF NOT EXISTS \"earthdistance\""` |  |
| postgres.postInitApplicationSQL[4] | string | `"CREATE EXTENSION IF NOT EXISTS \"pg_trgm\""` |  |
| postgres.postInitApplicationSQL[5] | string | `"CREATE EXTENSION IF NOT EXISTS \"unaccent\""` |  |
| postgres.postInitApplicationSQL[6] | string | `"CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\""` |  |
| postgres.postgresql.shared_preload_libraries[0] | string | `"vchord.so"` |  |
| postgres.resources.limits.memory | string | `"2Gi"` |  |
| postgres.resources.requests.cpu | string | `"100m"` |  |
| postgres.resources.requests.memory | string | `"512Mi"` |  |
| postgres.size | string | `"20Gi"` |  |
| postgres.storageClass | string | `""` |  |
| redis.enabled | bool | `true` |  |
| redis.persistence | bool | `false` |  |
| redis.redisConfig.additionalRedisConfig | string | `"immich-redis-config"` |  |
| resources.limits.memory | string | `"4Gi"` |  |
| resources.requests.cpu | string | `"100m"` |  |
| resources.requests.memory | string | `"1Gi"` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `2283` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.ports[0].targetPort | int | `2283` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` |  |
