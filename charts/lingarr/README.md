# lingarr

![Version: 0.1.3](https://img.shields.io/badge/Version-0.1.3-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-lingarr)](https://artifacthub.io/packages/search?repo=t-v-charts-lingarr)

Automated subtitle translation for Sonarr and Radarr libraries

**Homepage:** <https://github.com/lingarr-translate/lingarr>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/lingarr-translate/lingarr>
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
| configMaps | object | `{"config":{"data":{"ASPNETCORE_URLS":"http://+:9876","DB_CONNECTION":"sqlite","MAX_CONCURRENT_JOBS":"1"}}}` | Application config. NOTE: common.configmaps names the rendered object "<fullname>-<key>", so the key `config` below becomes the ConfigMap `<release>-config`. DB_CONNECTION defaults to sqlite; a consuming GitOps repo wires up its own translation backend and Sonarr/Radarr URLs through its own values override.  @schema additionalProperties: true @schema |
| envFrom | list | `[{"configMapRef":{"name":"lingarr-config"}}]` | Environment variables from ConfigMaps/Secrets. NOTE: envFrom names are passed through verbatim - always use the full object name, including the chart-name prefix (e.g. `<release>-config`).  @schema items:   type: object   additionalProperties: true @schema |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/lingarr-translate/lingarr","tag":""}` | The Lingarr image. See https://github.com/lingarr-translate/lingarr/pkgs/container/lingarr. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: Lingarr has no authentication of its own and holds API keys for Sonarr, Radarr and the translation backend in its settings UI. A consuming GitOps repo exposing this publicly should gate the route behind its own auth proxy. |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override. Media shares stay in `volumes` above on purpose - promoting them would pull terabytes of replaceable media into the backup set.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| resources | object | `{"limits":{"memory":"512Mi"},"requests":{"cpu":"10m","memory":"192Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. |
| secrets | object | `{}` | Secrets configuration. Empty by default - Sonarr/Radarr API keys are sensitive and belong in a consuming GitOps repo's own SealedSecret (or equivalent), referenced through `envFrom` below rather than declared here.  @schema additionalProperties: true @schema |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `9876` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` |  |
| volumeMounts | list | `[]` | Mount points matching `volumes` above. |
| volumes | list | `[]` | Library/download volumes. Empty by default - a consuming GitOps repo mounts its own media shares here through its own values override, to match whatever paths Sonarr/Radarr themselves use (Lingarr needs the SAME paths they do to find the files their API calls reference). |
