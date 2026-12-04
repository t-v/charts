# sonarr

![Version: 0.1.1](https://img.shields.io/badge/Version-0.1.1-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

TV collection manager for Usenet and BitTorrent users

**Homepage:** <https://github.com/Sonarr/Sonarr>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/Sonarr/Sonarr>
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
| env[1].name | string | `"PUID"` |  |
| env[1].value | string | `"99"` |  |
| env[2].name | string | `"PGID"` |  |
| env[2].value | string | `"100"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/linuxserver/sonarr","tag":""}` | The Sonarr image. See https://github.com/linuxserver/docker-sonarr/pkgs/container/sonarr. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `30` |  |
| livenessProbe.periodSeconds | int | `10` |  |
| livenessProbe.successThreshold | int | `1` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| postgres | object | `{"database":"sonarr","enabled":false,"owner":"sonarr"}` | CloudNativePG Cluster configuration. Disabled by default - see `common`'s own `_postgres.tpl` for the full shape. Official upstream support: wiki.servarr.com/sonarr/postgres-setup.  WARNING: Enabling this makes Sonarr start against an EMPTY Postgres database - it does not migrate an existing SQLite config by itself.  Sonarr wants TWO databases: a main one (config/history) and a `-log` one (log-level events). CNPG's bootstrap only ever creates one, so a consuming GitOps repo should also set `postInitSQL` to create the second, e.g.:    postgres:     postInitSQL:       - CREATE DATABASE "<name>-log" OWNER "<owner>"  NOT wired through `common.postgresEnv`: that helper emits a generic HOST/PORT/NAME/USER/PASSWORD shape, but Sonarr's own env vars are three-segment (SONARR__POSTGRES__*) and need both database names, which the helper has no concept of. A consuming GitOps repo must hand-map `env` entries pointing at the `<fullname>-db-app` Secret CloudNativePG generates:    env:     - name: SONARR__POSTGRES__HOST       valueFrom: {secretKeyRef: {name: <fullname>-db-app, key: host}}     - name: SONARR__POSTGRES__PORT       valueFrom: {secretKeyRef: {name: <fullname>-db-app, key: port}}     - name: SONARR__POSTGRES__USER       valueFrom: {secretKeyRef: {name: <fullname>-db-app, key: username}}     - name: SONARR__POSTGRES__PASSWORD       valueFrom: {secretKeyRef: {name: <fullname>-db-app, key: password}}     - name: SONARR__POSTGRES__MAINDB       value: "<name>"     - name: SONARR__POSTGRES__LOGDB       value: "<name>-log" |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `30` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.successThreshold | int | `1` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| resources | object | `{"limits":{"memory":"1024Mi"},"requests":{"cpu":"350m","memory":"640Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8989` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` |  |
| volumeMounts | list | `[]` | Mount points matching `volumes` above. |
| volumes | list | `[]` | Library/download volumes. Empty by default - a consuming GitOps repo mounts its own media shares here through its own values override. |
