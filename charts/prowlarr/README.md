# prowlarr

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

Indexer manager/proxy for the *arr ecosystem

**Homepage:** <https://prowlarr.com>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/Prowlarr/Prowlarr>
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
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/linuxserver/prowlarr","tag":""}` | The Prowlarr image. See https://github.com/linuxserver/docker-prowlarr/pkgs/container/prowlarr. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| livenessProbe.failureThreshold | int | `6` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.periodSeconds | int | `10` |  |
| livenessProbe.timeoutSeconds | int | `5` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| postgres | object | `{"database":"prowlarr","enabled":false,"owner":"prowlarr"}` | CloudNativePG Cluster configuration. Disabled by default - see `common`'s own `_postgres.tpl` for the full shape. Official upstream support: wiki.servarr.com/prowlarr/postgres-setup.  WARNING: Enabling this makes Prowlarr start against an EMPTY Postgres database - it does not migrate an existing SQLite config by itself.  Prowlarr wants TWO databases: a main one (config/history) and a `-log` one (log-level events). CNPG's bootstrap only ever creates one, so a consuming GitOps repo should also set `postInitSQL` to create the second, e.g.:    postgres:     postInitSQL:       - CREATE DATABASE "<name>-log" OWNER "<owner>"       # REQUIRED BY UPSTREAM, NOT A HARDENING CHOICE TO REVERT. Prowlarr's       # own docs: "In order for the Housekeeping task to run, this user       # has to be a superuser, as it performs the vacuum task." - the one       # upstream-mandated exception to every other app's CNPG role in       # this repo being deliberately NOT a superuser.       - ALTER ROLE "<owner>" WITH SUPERUSER  NOT wired through `common.postgresEnv`: that helper emits a generic HOST/PORT/NAME/USER/PASSWORD shape, but Prowlarr's own env vars are three-segment (PROWLARR__POSTGRES__*) and need both database names, which the helper has no concept of. A consuming GitOps repo must hand-map `env` entries pointing at the `<fullname>-db-app` Secret CloudNativePG generates:    env:     - name: PROWLARR__POSTGRES__HOST       valueFrom: {secretKeyRef: {name: <fullname>-db-app, key: host}}     - name: PROWLARR__POSTGRES__PORT       valueFrom: {secretKeyRef: {name: <fullname>-db-app, key: port}}     - name: PROWLARR__POSTGRES__USER       valueFrom: {secretKeyRef: {name: <fullname>-db-app, key: username}}     - name: PROWLARR__POSTGRES__PASSWORD       valueFrom: {secretKeyRef: {name: <fullname>-db-app, key: password}}     - name: PROWLARR__POSTGRES__MAINDB       value: "<name>"     - name: PROWLARR__POSTGRES__LOGDB       value: "<name>-log" |
| readinessProbe.failureThreshold | int | `6` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources | object | `{"limits":{"memory":"2Gi"},"requests":{"cpu":"350m","memory":"768Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. A search fans out to every configured indexer at once and the responses are held in memory, so the peak is nothing like the resting value. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `9696` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe | object | `{"failureThreshold":30,"httpGet":{"path":"/","port":"http"},"periodSeconds":10,"timeoutSeconds":5}` | Give startup/indexer recovery time before liveness can restart the process. Prowlarr can briefly exceed 1 GiB while rebuilding its indexer search work, and an aggressive liveness probe can then kill it during that overloaded window. |
| strategyType | string | `"Recreate"` |  |
| volumeMounts | list | `[]` | Mount points matching `volumes` above. |
| volumes | list | `[]` | Library/download volumes. Empty by default - a consuming GitOps repo mounts its own media shares here through its own values override. |
