# playerr

![Version: 0.1.6](https://img.shields.io/badge/Version-0.1.6-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

Self-hosted game library manager and PVR inspired by Radarr and Sonarr

**Homepage:** <https://github.com/Maikboarder/Playerr>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/Maikboarder/Playerr>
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
| image | object | `{"pullPolicy":"IfNotPresent","repository":"mirror.gcr.io/maikboarder/playerr","tag":""}` | The playerr image. See https://hub.docker.com/r/maikboarder/playerr/tags. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: Playerr has no authentication of its own - a consuming GitOps repo exposing this publicly should gate the route behind its own auth proxy. |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override. |
| podSecurityContext | object | `{}` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| replicaCount | int | `1` |  |
| resources | object | `{"limits":{"memory":"576Mi"},"requests":{"cpu":"10m","memory":"224Mi"}}` | Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts, not as slowness. |
| securityContext | object | `{}` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `2727` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` | Only one instance may own the /config volume. |
| tolerations | list | `[]` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | Library/download volumes. Empty by default - a consuming GitOps repo mounts its own game library and downloads shares here through its own values override. |
