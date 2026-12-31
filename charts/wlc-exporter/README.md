# wlc-exporter

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

wlc-exporter - Prometheus metrics for a Cisco Catalyst 9800 Embedded
Wireless Controller (EWC), read over RESTCONF.

The EWC's SNMP agent only answers the system and interface MIBs, and it
rejects gRPC dial-out telemetry, so neither snmp_exporter nor a
Telegraf MDT listener can see access points, radios or clients. What it
does serve is the IOS XE wireless YANG operational models. This program
polls them over RESTCONF (HTTPS + JSON) on a fixed interval and serves
the result as Prometheus metrics: AP join state, radio channel, power
and utilisation, retry and error counters, and client counts.

The program is first-party code in files/wlc_exporter.py, delivered by
ConfigMap and run on a stock python image. It is STDLIB-ONLY, so no
image build and no runtime pip install.

**Homepage:** <https://github.com/t-v/charts>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| appConfig | object | see values.yaml | Rendered to /app/config.json. @schema additionalProperties: true @schema |
| args[0] | string | `"--config=/app/config.json"` |  |
| autoscaling.enabled | bool | `false` |  |
| command[0] | string | `"python3"` |  |
| command[1] | string | `"-u"` |  |
| command[2] | string | `"/app/wlc_exporter.py"` |  |
| env | list | `[{"name":"TZ","value":"UTC"},{"name":"PYTHONDONTWRITEBYTECODE","value":"1"},{"name":"LOG_LEVEL","value":"info"}]` | WLC_USERNAME and WLC_PASSWORD come from a Secret the consuming repo provides. Set envFrom to reference it. @schema items:   type: object   additionalProperties: true @schema |
| envFrom | list | `[]` | Secret holding WLC_USERNAME and WLC_PASSWORD. On IOS XE, RESTCONF only accepts privilege-15 users, so use a dedicated account for this. @schema items:   type: object   additionalProperties: true @schema |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"mirror.gcr.io/library/python"` |  |
| image.tag | string | `"3.13-alpine"` |  |
| ingress.enabled | bool | `false` |  |
| ingress.hosts | list | `[]` |  |
| livenessProbe | object | `{"failureThreshold":5,"httpGet":{"path":"/healthz","port":"http"},"initialDelaySeconds":10,"periodSeconds":30,"timeoutSeconds":5}` | /healthz answers as long as the HTTP server runs. Controller reachability is reported as the wlc_up metric instead, so an unreachable controller does not restart the pod in a loop. |
| podAnnotations | object | see values.yaml | Rolls the pod when the config or the program changes. |
| podSecurityContext.runAsGroup | int | `1000` |  |
| podSecurityContext.runAsNonRoot | bool | `true` |  |
| podSecurityContext.runAsUser | int | `1000` |  |
| readinessProbe.httpGet.path | string | `"/healthz"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `5` |  |
| readinessProbe.periodSeconds | int | `15` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources.limits.memory | string | `"128Mi"` |  |
| resources.requests.cpu | string | `"10m"` |  |
| resources.requests.memory | string | `"32Mi"` |  |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| securityContext.readOnlyRootFilesystem | bool | `true` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| serviceMonitors | object | `{"main":{"enabled":true,"interval":"60s","path":"/metrics"}}` | Scrape /metrics. The exporter serves from a cache filled by its own poll loop, so the scrape interval does not drive load on the controller; appConfig.pollIntervalSeconds does. |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `9877` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` | One poller per controller. Two replicas would double the load on the AP that hosts the controller for no gain. |
| volumeMounts[0].mountPath | string | `"/app"` |  |
| volumeMounts[0].name | string | `"app"` |  |
| volumeMounts[0].readOnly | bool | `true` |  |
| volumes[0].configMap.name | string | `"wlc-exporter-app"` |  |
| volumes[0].name | string | `"app"` |  |
