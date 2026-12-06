# fetcharr

![Version: 0.1.4](https://img.shields.io/badge/Version-0.1.4-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-fetcharr)](https://artifacthub.io/packages/search?repo=t-v-charts-fetcharr)

Periodically forces Radarr/Sonarr/Lidarr/Readarr to search for missing or below-cutoff media

**Homepage:** <https://github.com/egg82/fetcharr>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/egg82/fetcharr>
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
| dependencies | list | `[]` | Empty by default - a consuming GitOps repo lists one entry per configured instance (host/port of the in-cluster Service) through its own values override, matching the instances it adds under `env` below. |
| envFrom | list | `[]` | API keys. The upstream app reads one `<APP>_<N>_API_KEY` env var per configured instance - pass them in through a Secret, never inline in values, and never committed to a public values file. Empty by default; a consuming GitOps repo supplies a real `envFrom` through its own values override.  NOTE: envFrom entries are passed through verbatim - always use the full Secret name, since this chart does not prefix it with the release name. |
| env[0].name | string | `"LOG_MODE"` |  |
| env[0].value | string | `"info"` |  |
| env[1].name | string | `"SEARCH_AMOUNT"` |  |
| env[1].value | string | `"5"` |  |
| env[2].name | string | `"SEARCH_INTERVAL"` |  |
| env[2].value | string | `"3hours"` |  |
| env[3].name | string | `"MONITORED_ONLY"` |  |
| env[3].value | string | `"true"` |  |
| env[4].name | string | `"USE_CUTOFF"` |  |
| env[4].value | string | `"true"` |  |
| extraImages.dependencyWait.repository | string | `"mirror.gcr.io/library/busybox"` |  |
| extraImages.dependencyWait.tag | string | `"1.37"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/egg82/fetcharr","tag":""}` | The fetcharr image. See https://github.com/egg82/fetcharr/pkgs/container/fetcharr. |
| ingress.enabled | bool | `false` |  |
| livenessProbe.exec.command[0] | string | `"/bin/sh"` |  |
| livenessProbe.exec.command[1] | string | `"-c"` |  |
| livenessProbe.exec.command[2] | string | `"test -n \"$(find /app/logs/fetcharr-latest.log -mmin -240 2>/dev/null)\""` |  |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.initialDelaySeconds | int | `120` |  |
| livenessProbe.periodSeconds | int | `300` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/app/config"}}` | Config storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| replicaCount | int | `1` |  |
| resources | object | `{"limits":{"memory":"1Gi"},"requests":{"cpu":"10m","memory":"448Mi"}}` | Fetcharr is a JVM app. It sizes its heap from the container memory limit when one is set (MAX_RAM only applies when there is no limit), so the limit needs real headroom above the heap - trimming it to observed RSS is how you get an OOMKill loop. Idle between runs, brief CPU spike during a search cycle. Deliberately NO cpu limit: CFS throttling would stretch those spikes out. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{}` |  |
| strategyType | string | `"Recreate"` |  |
| volumeMounts[0].mountPath | string | `"/app/cache"` |  |
| volumeMounts[0].name | string | `"cache"` |  |
| volumeMounts[1].mountPath | string | `"/app/logs"` |  |
| volumeMounts[1].name | string | `"logs"` |  |
| volumes[0].emptyDir | object | `{}` |  |
| volumes[0].name | string | `"cache"` |  |
| volumes[1].emptyDir | object | `{}` |  |
| volumes[1].name | string | `"logs"` |  |
