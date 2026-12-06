# bazarr

![Version: 0.1.10](https://img.shields.io/badge/Version-0.1.10-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-bazarr)](https://artifacthub.io/packages/search?repo=t-v-charts-bazarr)

Subtitle manager for Sonarr and Radarr libraries

**Homepage:** <https://github.com/morpheus65535/bazarr>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/morpheus65535/bazarr>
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
| autoscaling.targetMemoryUtilizationPercentage | int | `80` |  |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1].name | string | `"PUID"` |  |
| env[1].value | string | `"99"` |  |
| env[2].name | string | `"PGID"` |  |
| env[2].value | string | `"100"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/linuxserver/bazarr","tag":""}` | The Bazarr image. See https://github.com/linuxserver/docker-bazarr/pkgs/container/bazarr. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| livenessProbe.failureThreshold | int | `5` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `15` |  |
| livenessProbe.periodSeconds | int | `10` |  |
| livenessProbe.timeoutSeconds | int | `5` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| postgres | object | `{"database":"bazarr","enabled":false,"owner":"bazarr"}` | CloudNativePG Cluster configuration. Disabled by default - see `common`'s own `_postgres.tpl` for the full shape. Unlike the various *arr apps, Bazarr wants exactly ONE database, so no `postInitSQL` for a second one is needed here.  ⚠️ Enabling this makes Bazarr start against an EMPTY database - it does not migrate an existing SQLite config by itself. See https://wiki.bazarr.media/Additional-Configuration/PostgreSQL-Database for Bazarr's own migration guidance.  NOT wired through `common.postgresEnv`: Bazarr's own env var names (POSTGRES_HOST/PORT/DATABASE/USERNAME/PASSWORD, see the wiki link above) don't match that helper's generic HOST/PORT/NAME/USER/PASSWORD shape, so a consumer enabling this must hand-map `env` entries pointing at the `<fullname>-db-app` Secret CloudNativePG generates, plus `POSTGRES_ENABLED: "true"`.  A known linuxserver.io gotcha when running as non-root: libpq always probes `~/.postgresql/postgresql.crt` for a client cert regardless of sslmode, and a non-root UID with no writable home gets "could not open certificate file ... Permission denied". Set `PGSSLCERT` to a writable path (e.g. `/tmp/postgresql.crt`) to avoid it. |
| readinessProbe.failureThreshold | int | `5` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `30` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources | object | `{"limits":{"memory":"2Gi"},"requests":{"cpu":"50m","memory":"384Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness.  A library scan walks every episode and holds the results in memory, so size the limit from a working peak under real use, not from an idle pod - headroom sized from idle alone cannot absorb a normal scan. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":6767,"protocol":"TCP"}],"type":"ClusterIP"}}` | Service configuration. |
| strategyType | string | `"Recreate"` |  |
