# matrix-alerts

![Version: 0.1.5](https://img.shields.io/badge/Version-0.1.5-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-matrix-alerts)](https://artifacthub.io/packages/search?repo=t-v-charts-matrix-alerts)

Alertmanager webhook receiver that posts alerts into Matrix rooms

**Homepage:** <https://github.com/metio/matrix-alertmanager-receiver>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/metio/matrix-alertmanager-receiver>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| args[0] | string | `"--config-path=/config/config.yaml"` |  |
| args[1] | string | `"--log-level=info"` |  |
| autoscaling.enabled | bool | `false` |  |
| configMaps | object | `{"config":{"data":{"config.yaml":"http:\n  address: 0.0.0.0\n  port: 12345\n  alerts-path-prefix: /alerts\n  metrics-path: /metrics\n  metrics-enabled: true\n  basic-username: alertmanager\n  basic-password: ${WEBHOOK_PASSWORD}\n\nmatrix:\n  homeserver-url: http://localhost:8008\n  user-id: \"@notifier:example.org\"\n  access-token: ${MATRIX_ACCESS_TOKEN}\n\n  room-mapping:\n    default: \"!replace-with-a-real-room-id:example.org\"\n"}}}` | config.yaml is a GENERIC starting point. A consuming GitOps repo overrides room-mapping, homeserver-url, user-id and the external-url-mapping/generator-url-mapping entries through its own values override - none of this has a safe environment-specific default.  @schema additionalProperties: true @schema |
| env | list | `[{"name":"TZ","value":"UTC"}]` | The config file below reads ${MATRIX_ACCESS_TOKEN} and ${WEBHOOK_PASSWORD}. A consuming GitOps repo should inject these from its own Secret rather than writing them into the ConfigMap - a ConfigMap is world-readable to anything in the namespace and shows up in plain text in `kubectl get cm -o yaml` and in a GitOps tool's diff view.  @schema items:   type: object   additionalProperties: true @schema |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"metio/matrix-alertmanager-receiver","tag":""}` | The image. Docker Hub only - upstream does not publish to ghcr.io or any other registry. See https://hub.docker.com/r/metio/matrix-alertmanager-receiver. |
| ingress | object | `{"enabled":false,"hosts":[]}` | NO ingress by default, and that is deliberate even once enabled.  This endpoint takes a webhook and posts whatever it is given into a room. Alertmanager normally reaches it over cluster DNS, so there is usually no reason to expose it through a gateway - doing so would put a "write into my Matrix rooms" URL on the public internet, guarded only by the basic-auth password. |
| livenessProbe | object | `{"failureThreshold":5,"httpGet":{"path":"/metrics","port":"http"},"initialDelaySeconds":10,"periodSeconds":30,"timeoutSeconds":5}` | Both probes hit /metrics rather than /alerts: /alerts only answers POST with credentials, so probing it would either fail or post an empty alert. |
| podAnnotations | object | see values.yaml | Rolls the pod whenever the rendered config changes. Without this a config-only edit leaves a GitOps tool reporting Synced while the pod still serves the old room mapping. |
| podSecurityContext.runAsGroup | int | `1000` |  |
| podSecurityContext.runAsNonRoot | bool | `true` |  |
| podSecurityContext.runAsUser | int | `1000` |  |
| readinessProbe.httpGet.path | string | `"/metrics"` |  |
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
| serviceMonitors | object | `{"main":{"enabled":false,"interval":"60s","path":"/metrics"}}` | Scrape the bridge's own metrics. Without this a broken bridge is SILENT: the rooms simply stay quiet, which looks exactly like a healthy cluster with nothing to report.  Keyed by service name, so this scrapes services.main above. |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `12345` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` | Not a stateful app and not one anybody browses - a single replica is the honest shape. Recreate rather than RollingUpdate for the same reason: two copies briefly alive would double-post every alert. |
| volumeMounts[0].mountPath | string | `"/config"` |  |
| volumeMounts[0].name | string | `"config"` |  |
| volumeMounts[0].readOnly | bool | `true` |  |
| volumes[0].configMap.name | string | `"matrix-alerts-config"` |  |
| volumes[0].name | string | `"config"` |  |
