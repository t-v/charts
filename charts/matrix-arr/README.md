# matrix-arr

![Version: 0.1.7](https://img.shields.io/badge/Version-0.1.7-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

matrix-arr - turns *arr Webhook events into rich Matrix messages.

The *arr apps ship two notification agents that matter here: a NATIVE
Discord agent, which builds a full embed (accent bar, poster thumbnail,
a labelled field list), and a generic Apprise/webhook agent, which emits
exactly two strings - a title and a body. Matrix was stuck on the
second one, which is why a *arr room ends up reading like a log file
next to Discord's rich embeds, even with Apprise already configured for
Matrix HTML.

The *arr Webhook agent instead POSTs the entire event as JSON - series,
episodes, release, quality, indexer, images[].remoteUrl. This service
consumes that and renders Matrix HTML from a field list held in
values.yaml, with the poster mirrored into the homeserver's own media
repo (Matrix <img> only accepts mxc:// URIs - a remote artwork URL
renders as nothing at all, no broken-image icon, no error).

The program is first-party code in files/matrix_arr.py, delivered by
ConfigMap and run on a stock python image. It is deliberately
STDLIB-ONLY: no PyYAML (hence the JSON config), no requests, no
Pillow - a pod that reaches PyPI on every start would put a
third-party outage between a download client and a notification.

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
| appConfig | object | see values.yaml | Rendered to /app/config.json. Presentation and routing only - which event types to react to, which room each goes to, and how each field is styled - kept out of the Python program entirely. See the inline comments below for the shape of `events` and `routes`. @schema additionalProperties: true @schema |
| appConfig.events | object | see values.yaml | see the comment block above for the shape of each event entry |
| args[0] | string | `"--config=/app/config.json"` |  |
| autoscaling.enabled | bool | `false` |  |
| command[0] | string | `"python3"` |  |
| command[1] | string | `"-u"` |  |
| command[2] | string | `"/app/matrix_arr.py"` |  |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1].name | string | `"PYTHONDONTWRITEBYTECODE"` |  |
| env[1].value | string | `"1"` |  |
| env[2].name | string | `"LOG_LEVEL"` |  |
| env[2].value | string | `"info"` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"mirror.gcr.io/library/python"` |  |
| image.tag | string | `"3.13-alpine"` |  |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override, typically for LAN-only senders (e.g. a NAS notification agent) that cannot reach a cluster-DNS Service. |
| livenessProbe | object | `{"failureThreshold":5,"httpGet":{"path":"/healthz","port":"http"},"initialDelaySeconds":10,"periodSeconds":30,"timeoutSeconds":5}` | Both probes hit /healthz rather than the webhook paths: those only answer POST with credentials, so probing one would either fail or post an empty event into a room. |
| podAnnotations | object | see values.yaml | Rolls the pod when either the routing or the program changes. Without both of these an edit leaves a GitOps tool reporting Synced while the pod still runs the old code against the old room mapping. |
| podSecurityContext.runAsGroup | int | `1000` |  |
| podSecurityContext.runAsNonRoot | bool | `true` |  |
| podSecurityContext.runAsUser | int | `1000` |  |
| readinessProbe.httpGet.path | string | `"/healthz"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `5` |  |
| readinessProbe.periodSeconds | int | `15` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources.limits.memory | string | `"192Mi"` |  |
| resources.requests.cpu | string | `"10m"` |  |
| resources.requests.memory | string | `"48Mi"` |  |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| securityContext.readOnlyRootFilesystem | bool | `true` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| serviceMonitors | object | `{"main":{"enabled":false,"interval":"60s","path":"/metrics"}}` | Without this a broken bridge is SILENT: the rooms just go quiet, which is indistinguishable from a week with no downloads. |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `9099` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` | Not stateful and not browsed - a single replica is the honest shape. Recreate rather than RollingUpdate because two copies briefly alive would double-post every grab, which reads as an *arr bug rather than a deployment artefact. |
| volumeMounts[0].mountPath | string | `"/app"` |  |
| volumeMounts[0].name | string | `"app"` |  |
| volumeMounts[0].readOnly | bool | `true` |  |
| volumes[0].configMap.name | string | `"matrix-arr-app"` |  |
| volumes[0].name | string | `"app"` |  |
