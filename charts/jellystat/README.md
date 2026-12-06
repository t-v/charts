# jellystat

![Version: 0.1.5](https://img.shields.io/badge/Version-0.1.5-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-jellystat)](https://artifacthub.io/packages/search?repo=t-v-charts-jellystat)

Statistics and watch history for Jellyfin

**Homepage:** <https://github.com/CyferShepard/Jellystat>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/CyferShepard/Jellystat>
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
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1].name | string | `"JWT_SECRET"` |  |
| env[1].value | string | `"changeme-generate-a-real-random-value"` |  |
| extraImages.dependencyWait.repository | string | `"mirror.gcr.io/library/busybox"` |  |
| extraImages.dependencyWait.tag | string | `"1.37"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"mirror.gcr.io/cyfershepard/jellystat","tag":""}` | The Jellystat image. See https://github.com/CyferShepard/Jellystat/pkgs/container/jellystat. |
| ingress.enabled | bool | `false` |  |
| ingress.hosts | list | `[]` |  |
| livenessProbe.httpGet.path | string | `"/auth/isConfigured"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `30` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| persistence | object | `{"backup":{"enabled":false,"mountPath":"/app/backend/backup-data"}}` | Holds backup exports written from the UI. Disabled by default - a consuming GitOps repo should enable this and point storageClass at real infrastructure through its own values override. Small, but worth keeping off NFS if the container writes as root: an NFS export that squashes every client refuses chown.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| postgres | object | `{"database":"jellystat","enabled":false,"owner":"jellystat"}` | PostgreSQL. CloudNativePG generates the credentials and publishes them as `<fullname>-db-app`; they are never written down here or in a SealedSecret.  Disabled by default - a consuming GitOps repo should enable this (and point storageClass/backup at real infrastructure) through its own values override. See `postgres` in the `common` library chart's values for the full shape.  ⚠️ Enabling `postgres.enabled` is NOT enough by itself. `env` is a plain array, which Helm REPLACES rather than merges - so a consuming values override must also replace the whole `env` list. Jellystat asks for its database in variable names that do not match CNPG's secret keys - POSTGRES_IP rather than a host, POSTGRES_DB rather than a name - so `common.postgresEnv` cannot be used here and each one must be mapped by hand to a `valueFrom: {secretKeyRef: {name: <fullname>-db-app, key: ...}}` entry: POSTGRES_IP -> host, POSTGRES_PORT -> port, POSTGRES_DB -> dbname, POSTGRES_USER -> username, POSTGRES_PASSWORD -> password. |
| readinessProbe.httpGet.path | string | `"/auth/isConfigured"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `10` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| resources | object | `{"limits":{"memory":"1Gi"},"requests":{"cpu":"50m","memory":"256Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `3000` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe.failureThreshold | int | `30` |  |
| startupProbe.httpGet.path | string | `"/auth/isConfigured"` |  |
| startupProbe.httpGet.port | string | `"http"` |  |
| startupProbe.periodSeconds | int | `10` |  |
| strategyType | string | `"Recreate"` |  |
