# fileflows

![Version: 0.1.3](https://img.shields.io/badge/Version-0.1.3-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: stable](https://img.shields.io/badge/AppVersion-stable-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-fileflows)](https://artifacthub.io/packages/search?repo=t-v-charts-fileflows)

Rule-based media processing and transcoding, with a shipped health-check-and-remux flow

**Homepage:** <https://fileflows.com/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/revenz/FileFlows>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| appriseUrl | string | `"http://apprise.example.com:8000/notify/example"` | An empty Apprise target disables nothing by itself (an empty URL still gets curl'd and simply fails each time, which is harmless but noisy in the job's own run history inside FileFlows) - point this at a real Apprise (or any Apprise-API-compatible) instance. |
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| extraImages.integrity.repository | string | `"mirror.gcr.io/library/python"` |  |
| extraImages.integrity.tag | string | `"3.13-alpine"` |  |
| extraImages.seed.repository | string | `"quay.io/curl/curl"` |  |
| extraImages.seed.tag | string | `"8.22.0"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"mirror.gcr.io/revenz/fileflows","tag":""}` | The FileFlows image. See https://hub.docker.com/r/revenz/fileflows.  `stable` rather than `latest` on purpose. Upstream publishes both: `latest` is updated daily-to-weekly and explicitly documented as possibly carrying experimental or unstable changes, while `stable` is the tested release, cut roughly monthly. There is little reason to ride the unstable channel for a transcoder that rewrites media in place. |
| ingress.enabled | bool | `false` |  |
| ingress.hosts | list | `[]` |  |
| jobs.library-integrity.activeDeadlineSeconds | int | `3600` |  |
| jobs.library-integrity.args[0] | string | `"/scripts/library-integrity.py"` |  |
| jobs.library-integrity.backoffLimit | int | `2` |  |
| jobs.library-integrity.command[0] | string | `"python3"` |  |
| jobs.library-integrity.concurrencyPolicy | string | `"Forbid"` |  |
| jobs.library-integrity.enabled | bool | `false` |  |
| jobs.library-integrity.env[0].name | string | `"PYTHONUNBUFFERED"` |  |
| jobs.library-integrity.env[0].value | string | `"1"` |  |
| jobs.library-integrity.env[1].name | string | `"SCAN_ROOTS"` |  |
| jobs.library-integrity.env[1].value | string | `"/media"` |  |
| jobs.library-integrity.env[2].name | string | `"APPRISE_URL"` |  |
| jobs.library-integrity.env[2].value | string | `""` |  |
| jobs.library-integrity.env[3].name | string | `"APPRISE_TAG"` |  |
| jobs.library-integrity.env[3].value | string | `""` |  |
| jobs.library-integrity.image | string | `"{{ include \"common.imageRef\" (dict \"ctx\" . \"key\" \"integrity\") }}"` |  |
| jobs.library-integrity.kind | string | `"CronJob"` |  |
| jobs.library-integrity.resources.limits.memory | string | `"256Mi"` |  |
| jobs.library-integrity.resources.requests.cpu | string | `"50m"` |  |
| jobs.library-integrity.resources.requests.memory | string | `"64Mi"` |  |
| jobs.library-integrity.restartPolicy | string | `"OnFailure"` |  |
| jobs.library-integrity.schedule | string | `"0 5 * * 0"` |  |
| jobs.library-integrity.volumeMounts[0].mountPath | string | `"/scripts"` |  |
| jobs.library-integrity.volumeMounts[0].name | string | `"scripts"` |  |
| jobs.library-integrity.volumes[0].configMap.defaultMode | int | `365` |  |
| jobs.library-integrity.volumes[0].configMap.name | string | `"{{ include \"common.fullname\" . }}-scripts"` |  |
| jobs.library-integrity.volumes[0].name | string | `"scripts"` |  |
| jobs.seed-flows.enabled | bool | `true` |  |
| jobs.seed-flows.hook | string | `"PostSync"` |  |
| jobs.seed-flows.image | string | `"{{ include \"common.imageRef\" (dict \"ctx\" . \"key\" \"seed\") }}"` |  |
| jobs.seed-flows.kind | string | `"Job"` |  |
| jobs.seed-flows.resources.limits.memory | string | `"128Mi"` |  |
| jobs.seed-flows.resources.requests.cpu | string | `"10m"` |  |
| jobs.seed-flows.resources.requests.memory | string | `"32Mi"` |  |
| jobs.seed-flows.restartPolicy | string | `"OnFailure"` |  |
| jobs.seed-flows.script | string | `"set -eu\nAPI=\"http://localhost:5000\"\n\necho \"waiting for FileFlows to answer...\"\ni=0\nuntil curl -sf --max-time 5 \"$API/api/status\" >/dev/null 2>&1; do\n  i=$((i+1))\n  [ \"$i\" -ge 60 ] && { echo \"FileFlows did not come up after 5 minutes\"; exit 1; }\n  sleep 5\ndone\necho \"FileFlows is up\"\n\nrc=0\nfor f in /flows/*.json; do\n  [ -e \"$f\" ] || continue\n  name=$(basename \"$f\")\n  # PUT, not POST: POST is 405 on this API, and PUT upserts on the Uid\n  # embedded in the document.\n  code=$(curl -s -o /tmp/out -w '%{http_code}' --max-time 30 \\\n           -X PUT -H 'Content-Type: application/json' \\\n           --data @\"$f\" \"$API/api/flow\")\n  if [ \"$code\" = \"200\" ]; then\n    echo \"ok   $name\"\n  else\n    echo \"FAIL $name (HTTP $code)\"\n    head -c 300 /tmp/out; echo\n    rc=1\n  fi\ndone\nexit $rc\n"` |  |
| jobs.seed-flows.volumeMounts[0].mountPath | string | `"/flows"` |  |
| jobs.seed-flows.volumeMounts[0].name | string | `"flows"` |  |
| jobs.seed-flows.volumes[0].configMap.name | string | `"fileflows-flows"` |  |
| jobs.seed-flows.volumes[0].name | string | `"flows"` |  |
| livenessProbe.failureThreshold | int | `5` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| persistence | object | `{"data":{"enabled":false,"mountPath":"/app/Data"},"logs":{"enabled":false,"mountPath":"/app/Logs"}}` | Config/data storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  `data` holds configuration and the application database - FileFlows keeps its flows, libraries and history there. `logs` is per-file processing logs, split out on purpose: these are verbose and disposable (upstream explicitly documents that losing them does not affect operation), so keeping them on a separate volume means a backup of the data directory stays small and worth taking.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| resources | object | `{"limits":{"memory":"6144Mi"},"requests":{"cpu":"500m","memory":"4096Mi"}}` | Transcoding is CPU-hungry by nature, and the internal agent will use whatever it is given. The memory default here is sized for ffmpeg on 4K source material - raise it if transcodes of larger files OOMKill. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts, not as slowness. It would also make transcodes arbitrarily slow rather than merely low-priority. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `5000` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe.failureThreshold | int | `60` |  |
| startupProbe.httpGet.path | string | `"/"` |  |
| startupProbe.httpGet.port | string | `"http"` |  |
| startupProbe.periodSeconds | int | `10` |  |
| strategyType | string | `"Recreate"` |  |
| volumeMounts[0].mountPath | string | `"/temp"` |  |
| volumeMounts[0].name | string | `"temp"` |  |
| volumeMounts[1].mountPath | string | `"/app/common"` |  |
| volumeMounts[1].name | string | `"common"` |  |
| volumes | list | `[{"emptyDir":{},"name":"temp"},{"emptyDir":{},"name":"common"}]` | Media libraries and scratch space. Empty by default - a consuming GitOps repo mounts its own shares and scratch disk through its own values override, at the SAME paths its other media apps (the *arrs, a media server) use. This matters: the *arrs hand FileFlows paths like `/media/series/...`, and if the two disagree about where a file lives, libraries silently scan nothing. @schema items:   type: object   additionalProperties: true @schema |
