# matrix-arr

![Version: 0.1.1](https://img.shields.io/badge/Version-0.1.1-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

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
| appConfig | object | `{"events":{"ApplicationUpdate":{"color":"#3498db","fields":[{"inline":true,"label":"from","style":"code","value":"{previousVersion}"},{"inline":true,"label":"to","style":"code","value":"{newVersion}"}],"heading":"{instanceName}","image":false,"subtitle":"Updated","title":"{message}"},"Download":{"color":"#43b581","fields":[{"inline":true,"label":"Quality","value":"{release.quality}"},{"inline":true,"label":"Size","value":"{_.size}"},{"inline":true,"label":"via","value":"{downloadClient}"},{"label":"Release","style":"codeblock","value":"{release.releaseTitle}"},{"value":"{_.links|raw}"}],"heading":"{_.instance}","image":"fanart","meta":["{_.genres}","&#9733; {_.rating}"],"subtitle":"{_.noun} imported","title":"{_.title}"},"EpisodeFileDelete":{"color":"#ed4245","fields":[{"label":"reason","style":"muted","value":"{deleteReason}"}],"heading":"{_.instance}","image":false,"subtitle":"File deleted","title":"{_.title}"},"Grab":{"color":"#5865f2","fields":[{"inline":true,"label":"Quality","value":"{release.quality}"},{"inline":true,"label":"Size","value":"{_.size}"},{"inline":true,"label":"Group","value":"{release.releaseGroup}"},{"inline":true,"label":"Score","value":"{release.customFormatScore}"},{"label":"Release","style":"codeblock","value":"{release.releaseTitle}"},{"inline":true,"label":"via","style":"muted","value":"{release.indexer}"},{"value":"{_.links|raw}"}],"heading":"{_.instance}","image":"fanart","meta":["{_.genres}","&#9733; {_.rating}"],"subtitle":"{_.noun} grabbed","title":"{_.title}"},"Health":{"color":"#faa61a","fields":[{"inline":true,"label":"check","style":"muted","value":"{type}"},{"value":"{wikiUrl}"}],"heading":"{instanceName}","image":false,"subtitle":"Health {level|lower}","title":"{message}"},"HealthRestored":{"color":"#43b581","fields":[{"label":"check","style":"muted","value":"{type}"}],"heading":"{instanceName}","image":false,"subtitle":"Health restored","title":"{message}"},"ManualInteractionRequired":{"color":"#ed4245","fields":[{"inline":true,"label":"client","style":"muted","value":"{downloadClient}"},{"style":"code","value":"{downloadInfo.title}"}],"heading":"{_.instance}","image":false,"subtitle":"Needs attention","title":"{_.title}"},"MovieFileDelete":{"color":"#ed4245","fields":[{"label":"reason","style":"muted","value":"{deleteReason}"}],"heading":"{_.instance}","image":false,"subtitle":"File deleted","title":"{_.title}"},"Rename":{"enabled":false},"Test":{"color":"#99aab5","heading":"{instanceName}","image":false,"subtitle":"matrix-arr is wired up correctly","title":"Notification test"},"Upgrade":{"color":"#1abc9c","fields":[{"inline":true,"label":"Quality","value":"{release.quality}"},{"inline":true,"label":"Size","value":"{_.size}"},{"inline":true,"label":"Score","value":"{release.customFormatScore}"},{"label":"Release","style":"codeblock","value":"{release.releaseTitle}"}],"heading":"{_.instance}","image":"fanart","subtitle":"{_.noun} upgraded","title":"{_.title}"},"default":{"color":"#7289da","heading":"{_.instance}","image":false,"subtitle":"{_.event}","title":"{_.title}"}},"http":{"address":"0.0.0.0","basicPassword":"${WEBHOOK_PASSWORD}","basicUsername":"arr","metricsPath":"/metrics","pathPrefix":"/arr","port":9099,"queueSize":256,"workers":2},"matrix":{"accessToken":"${MATRIX_ACCESS_TOKEN}","homeserverUrl":"http://localhost:8008","retries":3,"timeoutSeconds":20,"userId":"@notifier:example.org"},"media":{"cacheSize":512,"enabled":true,"maxBytes":12582912,"mode":"inline","timeoutSeconds":15},"routes":{"movies":{"room":"!replace-with-a-real-room-id:example.org"},"series":{"room":"!replace-with-a-real-room-id:example.org"}},"style":{"accentColor":"#7289da","frame":false,"imageWidth":480,"labelBold":true,"labelColor":"#8b95a1","mutedColor":"#7c8794","separator":"&nbsp;&nbsp;&#183;&nbsp;&nbsp;","titleTag":"h4"}}` | ------------------------------------------------------------------------- #  @schema additionalProperties: true @schema |
| appConfig.events | object | `{"ApplicationUpdate":{"color":"#3498db","fields":[{"inline":true,"label":"from","style":"code","value":"{previousVersion}"},{"inline":true,"label":"to","style":"code","value":"{newVersion}"}],"heading":"{instanceName}","image":false,"subtitle":"Updated","title":"{message}"},"Download":{"color":"#43b581","fields":[{"inline":true,"label":"Quality","value":"{release.quality}"},{"inline":true,"label":"Size","value":"{_.size}"},{"inline":true,"label":"via","value":"{downloadClient}"},{"label":"Release","style":"codeblock","value":"{release.releaseTitle}"},{"value":"{_.links|raw}"}],"heading":"{_.instance}","image":"fanart","meta":["{_.genres}","&#9733; {_.rating}"],"subtitle":"{_.noun} imported","title":"{_.title}"},"EpisodeFileDelete":{"color":"#ed4245","fields":[{"label":"reason","style":"muted","value":"{deleteReason}"}],"heading":"{_.instance}","image":false,"subtitle":"File deleted","title":"{_.title}"},"Grab":{"color":"#5865f2","fields":[{"inline":true,"label":"Quality","value":"{release.quality}"},{"inline":true,"label":"Size","value":"{_.size}"},{"inline":true,"label":"Group","value":"{release.releaseGroup}"},{"inline":true,"label":"Score","value":"{release.customFormatScore}"},{"label":"Release","style":"codeblock","value":"{release.releaseTitle}"},{"inline":true,"label":"via","style":"muted","value":"{release.indexer}"},{"value":"{_.links|raw}"}],"heading":"{_.instance}","image":"fanart","meta":["{_.genres}","&#9733; {_.rating}"],"subtitle":"{_.noun} grabbed","title":"{_.title}"},"Health":{"color":"#faa61a","fields":[{"inline":true,"label":"check","style":"muted","value":"{type}"},{"value":"{wikiUrl}"}],"heading":"{instanceName}","image":false,"subtitle":"Health {level|lower}","title":"{message}"},"HealthRestored":{"color":"#43b581","fields":[{"label":"check","style":"muted","value":"{type}"}],"heading":"{instanceName}","image":false,"subtitle":"Health restored","title":"{message}"},"ManualInteractionRequired":{"color":"#ed4245","fields":[{"inline":true,"label":"client","style":"muted","value":"{downloadClient}"},{"style":"code","value":"{downloadInfo.title}"}],"heading":"{_.instance}","image":false,"subtitle":"Needs attention","title":"{_.title}"},"MovieFileDelete":{"color":"#ed4245","fields":[{"label":"reason","style":"muted","value":"{deleteReason}"}],"heading":"{_.instance}","image":false,"subtitle":"File deleted","title":"{_.title}"},"Rename":{"enabled":false},"Test":{"color":"#99aab5","heading":"{instanceName}","image":false,"subtitle":"matrix-arr is wired up correctly","title":"Notification test"},"Upgrade":{"color":"#1abc9c","fields":[{"inline":true,"label":"Quality","value":"{release.quality}"},{"inline":true,"label":"Size","value":"{_.size}"},{"inline":true,"label":"Score","value":"{release.customFormatScore}"},{"label":"Release","style":"codeblock","value":"{release.releaseTitle}"}],"heading":"{_.instance}","image":"fanart","subtitle":"{_.noun} upgraded","title":"{_.title}"},"default":{"color":"#7289da","heading":"{_.instance}","image":false,"subtitle":"{_.event}","title":"{_.title}"}}` | ---------------------------------------------------------------------- # |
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
| podAnnotations.checksum/code | string | `"{{ .Files.Get \"files/matrix_arr.py\" | sha256sum }}"` |  |
| podAnnotations.checksum/config | string | `"{{ toYaml .Values.appConfig | sha256sum }}"` |  |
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
