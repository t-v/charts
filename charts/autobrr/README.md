# autobrr

![Version: 0.1.4](https://img.shields.io/badge/Version-0.1.4-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-autobrr)](https://artifacthub.io/packages/search?repo=t-v-charts-autobrr)

Download automation for torrents and Usenet, built around indexer IRC/RSS feeds

**Homepage:** <https://github.com/autobrr/autobrr>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/autobrr/autobrr>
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
| dependencies | list | `[]` | Block startup until the database answers, so a cold-boot race with a database that is still starting does not burn several restarts under Kubernetes' exponential backoff before the app comes up on its own. Empty by default - a consumer running autobrr against an external database (a CNPG Cluster in its own manifests, for example) sets this to that database's read-WRITE host/port. See `common`'s own `dependencyWaits` documentation for the full shape, including the `postgres.enabled`/`redis.enabled` shorthand this chart does not use by default. |
| env[0].name | string | `"AUTOBRR__HOST"` |  |
| env[0].valueFrom.fieldRef.fieldPath | string | `"status.podIP"` |  |
| env[1].name | string | `"AUTOBRR__PORT"` |  |
| env[1].value | string | `"7474"` |  |
| env[2].name | string | `"AUTOBRR__CHECK_FOR_UPDATES"` |  |
| env[2].value | string | `"false"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/autobrr/autobrr","tag":""}` | The autobrr image. See https://github.com/autobrr/autobrr/pkgs/container/autobrr. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| livenessProbe.httpGet.path | string | `"/api/healthz/liveness"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| readinessProbe.httpGet.path | string | `"/api/healthz/readiness"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| resources | object | `{"limits":{"memory":"512Mi"},"requests":{"cpu":"10m","memory":"96Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":7474,"protocol":"TCP"}],"type":"ClusterIP"}}` | Service configuration. |
| strategyType | string | `"Recreate"` |  |
