# jellyfin

![Version: 0.2.3](https://img.shields.io/badge/Version-0.2.3-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-jellyfin)](https://artifacthub.io/packages/search?repo=t-v-charts-jellyfin)

Jellyfin media server.

Independent chart rather than the upstream jellyfin/jellyfin one - that
values file is ~592 lines, of which roughly 440 never do anything: a
disabled 132-line NetworkPolicy, a disabled metrics/ServiceMonitor block, and
an `initContainers` key upstream itself marks "DEPRECATED ... will be
removed after 2030". This chart also covers the ImageUpdater CR and a
plugin-config ConfigMap that upstream's chart has nowhere to express.

**Homepage:** <https://jellyfin.org>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/jellyfin/jellyfin>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity.nodeAffinity.preferredDuringSchedulingIgnoredDuringExecution[0].preference.matchExpressions[0].key | string | `"node-role.kubernetes.io/control-plane"` |  |
| affinity.nodeAffinity.preferredDuringSchedulingIgnoredDuringExecution[0].preference.matchExpressions[0].operator | string | `"Exists"` |  |
| affinity.nodeAffinity.preferredDuringSchedulingIgnoredDuringExecution[0].weight | int | `100` |  |
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| branding.customCss | string | `""` |  |
| branding.loginDisclaimer | string | `""` |  |
| branding.splashscreenEnabled | bool | `false` |  |
| branding.splashscreenLocation | string | `""` |  |
| configMaps.plugin-configs.data."plugins.tsv" | string | `""` |  |
| extraImages.alpine.repository | string | `"mirror.gcr.io/library/alpine"` |  |
| extraImages.alpine.tag | string | `""` |  |
| extraImages.backup.repository | string | `"quay.io/curl/curl"` |  |
| extraImages.backup.tag | string | `""` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"ghcr.io/jellyfin/jellyfin"` |  |
| image.tag | string | `""` |  |
| imageUpdater.enabled | bool | `false` |  |
| ingress.enabled | bool | `false` |  |
| ingress.hosts | list | `[]` |  |
| initContainers | list | see values.yaml | Four init containers that seed Jellyfin's config volume on an empty install and keep it in step afterwards: install-plugins (fetches and pins plugin versions from plugins.tsv), seed-plugin-configs (writes each plugin's own config XML, with secrets merged in from a separate mount), seed-branding (copies branding.xml) and seed-webindex (patches Jellyfin's own index.html, for example to inject a custom script or stylesheet). See each one's own comments in values.yaml for why it exists and what "seed, never overwrite" means for that file. @schema items:   type: object   additionalProperties: true @schema |
| jobs | object | see values.yaml | Jellyfin backup automation, disabled by default. CronJobs rather than a Jellyfin setting: Jellyfin 12's backup API (POST /Backup/Create) is on-demand only, with no scheduler and no retention policy, so both have to live here. backup-db takes frequent, small, database-only backups; backup-full takes rarer, full backups including media metadata and config. A consuming GitOps repo enables these and supplies real NFS/storage mounts, a real API key Secret, and schedules that do not collide with the rest of its backup window. |
| livenessProbe.failureThreshold | int | `60` |  |
| livenessProbe.httpGet.path | string | `"/health"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `10` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.successThreshold | int | `1` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| moonfinIcons.data | object | `{}` |  |
| moonfinIcons.subPath | string | `""` |  |
| nodeSelector | object | `{}` |  |
| pluginConfigs.managed | list | `[]` |  |
| podAnnotations | object | see values.yaml | Rolls the pod when the branding or web assets change. Not optional, and the failure without it is quiet: branding.xml is written onto the PVC by the seed-branding initContainer, which only runs at pod start, and the web assets are materialised into an emptyDir by the same container. Editing either without this would leave a GitOps controller reporting Synced while the running pod still serves the previous logo and CSS. |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/health"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `10` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.successThreshold | int | `1` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| replicaCount | int | `1` |  |
| resources.requests.cpu | string | `"1050m"` |  |
| resources.requests.memory | string | `"4096Mi"` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8096` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe.failureThreshold | int | `30` |  |
| startupProbe.initialDelaySeconds | int | `0` |  |
| startupProbe.periodSeconds | int | `10` |  |
| startupProbe.tcpSocket.port | string | `"http"` |  |
| strategyType | string | `"Recreate"` |  |
| tolerations | list | `[]` |  |
| volumeMounts[0].mountPath | string | `"/config"` |  |
| volumeMounts[0].name | string | `"config"` |  |
| volumeMounts[1].mountPath | string | `"/media"` |  |
| volumeMounts[1].name | string | `"media"` |  |
| volumeMounts[2].mountPath | string | `"/cache"` |  |
| volumeMounts[2].name | string | `"cache"` |  |
| volumeMounts[3].mountPath | string | `"/jellyfin/jellyfin-web/sin"` |  |
| volumeMounts[3].name | string | `"web-assets"` |  |
| volumeMounts[3].readOnly | bool | `true` |  |
| volumeMounts[4].mountPath | string | `"/jellyfin/jellyfin-web/index.html"` |  |
| volumeMounts[4].name | string | `"web-index"` |  |
| volumeMounts[4].readOnly | bool | `true` |  |
| volumeMounts[4].subPath | string | `"index.html"` |  |
| volumes[0].emptyDir | object | `{}` |  |
| volumes[0].name | string | `"config"` |  |
| volumes[1].emptyDir | object | `{}` |  |
| volumes[1].name | string | `"media"` |  |
| volumes[2].emptyDir | object | `{}` |  |
| volumes[2].name | string | `"cache"` |  |
| volumes[3].configMap.name | string | `"jellyfin-web-assets"` |  |
| volumes[3].name | string | `"web-assets-src"` |  |
| volumes[4].emptyDir | object | `{}` |  |
| volumes[4].name | string | `"web-assets"` |  |
| volumes[5].configMap.name | string | `"jellyfin-branding"` |  |
| volumes[5].name | string | `"branding"` |  |
| volumes[6].emptyDir | object | `{}` |  |
| volumes[6].name | string | `"web-index"` |  |
| volumes[7].configMap.name | string | `"jellyfin-moonfin-icons"` |  |
| volumes[7].name | string | `"moonfin-icons"` |  |
| volumes[8].configMap.name | string | `"jellyfin-plugin-configs"` |  |
| volumes[8].name | string | `"plugin-seed"` |  |
| volumes[9].name | string | `"plugin-seed-secrets"` |  |
| volumes[9].secret.secretName | string | `"jellyfin-plugin-secrets"` |  |
| webAssets.data | object | `{}` |  |
| webAssets.subPath | string | `""` |  |
