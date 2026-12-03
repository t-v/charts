# homepage

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-homepage)](https://artifacthub.io/packages/search?repo=t-v-charts-homepage)

A highly customizable homepage / application dashboard with service discovery

**Homepage:** <https://gethomepage.dev>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/gethomepage/homepage>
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
| configMaps.config.data."bookmarks.yaml" | string | `"[]\n"` |  |
| configMaps.config.data."custom.css" | string | `""` |  |
| configMaps.config.data."custom.js" | string | `""` |  |
| configMaps.config.data."docker.yaml" | string | `"{}\n"` |  |
| configMaps.config.data."services.yaml" | string | `"[]\n"` |  |
| configMaps.config.data."settings.yaml" | string | `"title: Homepage\ntheme: dark\n"` |  |
| configMaps.config.data."widgets.yaml" | string | `"- search:\n    provider: duckduckgo\n    target: _blank\n"` |  |
| envFrom | list | `[]` |  |
| env[0].name | string | `"MY_POD_IP"` |  |
| env[0].valueFrom.fieldRef.fieldPath | string | `"status.podIP"` |  |
| env[1].name | string | `"HOMEPAGE_ALLOWED_HOSTS"` |  |
| env[1].value | string | `"$(MY_POD_IP):3000"` |  |
| env[2].name | string | `"TZ"` |  |
| env[2].value | string | `"UTC"` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"ghcr.io/gethomepage/homepage"` |  |
| image.tag | string | `""` |  |
| imageUpdater.enabled | bool | `false` |  |
| images.data | object | `{}` |  |
| images.enabled | bool | `false` |  |
| ingress.enabled | bool | `false` |  |
| ingress.hosts | list | `[]` |  |
| initContainers[0].args[0] | string | `"set -eu\ncp /config-src/*.yaml /config-src/*.css /config-src/*.js /app/config/ 2>/dev/null || true\nmkdir -p /app/config/logs\necho \"seeded config:\"\nls -1 /app/config/\n"` |  |
| initContainers[0].command[0] | string | `"sh"` |  |
| initContainers[0].command[1] | string | `"-c"` |  |
| initContainers[0].image | string | `"{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}"` |  |
| initContainers[0].name | string | `"seed-config"` |  |
| initContainers[0].volumeMounts[0].mountPath | string | `"/app/config"` |  |
| initContainers[0].volumeMounts[0].name | string | `"config"` |  |
| initContainers[0].volumeMounts[1].mountPath | string | `"/config-src"` |  |
| initContainers[0].volumeMounts[1].name | string | `"config-src"` |  |
| initContainers[0].volumeMounts[1].readOnly | bool | `true` |  |
| livenessProbe.failureThreshold | int | `6` |  |
| livenessProbe.httpGet.path | string | `"/api/healthcheck"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `30` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `15` |  |
| podAnnotations.checksum/config | string | `"{{ toYaml .Values.configMaps | sha256sum }}"` |  |
| podAnnotations.checksum/images | string | `"{{ toYaml .Values.images | sha256sum }}"` |  |
| podSecurityContext.fsGroup | int | `1000` |  |
| podSecurityContext.runAsGroup | int | `1000` |  |
| podSecurityContext.runAsNonRoot | bool | `true` |  |
| podSecurityContext.runAsUser | int | `1000` |  |
| podSecurityContext.seccompProfile.type | string | `"RuntimeDefault"` |  |
| rbac.create | bool | `true` |  |
| readinessProbe.failureThreshold | int | `6` |  |
| readinessProbe.httpGet.path | string | `"/api/healthcheck"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.periodSeconds | int | `15` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| resources.limits.memory | string | `"512Mi"` |  |
| resources.requests.cpu | string | `"100m"` |  |
| resources.requests.memory | string | `"192Mi"` |  |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `3000` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.ports[0].targetPort | int | `3000` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe.failureThreshold | int | `30` |  |
| startupProbe.httpGet.path | string | `"/api/healthcheck"` |  |
| startupProbe.httpGet.port | string | `"http"` |  |
| startupProbe.periodSeconds | int | `5` |  |
| startupProbe.timeoutSeconds | int | `5` |  |
| volumeMounts[0].mountPath | string | `"/app/config"` |  |
| volumeMounts[0].name | string | `"config"` |  |
| volumeMounts[1].mountPath | string | `"/app/public/icons"` |  |
| volumeMounts[1].name | string | `"images"` |  |
| volumeMounts[1].readOnly | bool | `true` |  |
| volumes[0].emptyDir | object | `{}` |  |
| volumes[0].name | string | `"config"` |  |
| volumes[1].configMap.name | string | `"homepage-config"` |  |
| volumes[1].name | string | `"config-src"` |  |
| volumes[2].configMap.name | string | `"homepage-images"` |  |
| volumes[2].name | string | `"images"` |  |
