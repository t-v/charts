# fileflows

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: stable](https://img.shields.io/badge/AppVersion-stable-informational?style=flat-square)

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
| jobs | object | `{"library-integrity":{"activeDeadlineSeconds":3600,"args":["/scripts/library-integrity.py"],"backoffLimit":2,"command":["python3"],"concurrencyPolicy":"Forbid","enabled":false,"env":[{"name":"PYTHONUNBUFFERED","value":"1"},{"name":"SCAN_ROOTS","value":"/media"},{"name":"APPRISE_URL","value":""},{"name":"APPRISE_TAG","value":""}],"image":"{{ include \"common.imageRef\" (dict \"ctx\" . \"key\" \"integrity\") }}","kind":"CronJob","resources":{"limits":{"memory":"256Mi"},"requests":{"cpu":"50m","memory":"64Mi"}},"restartPolicy":"OnFailure","schedule":"0 5 * * 0","volumeMounts":[{"mountPath":"/scripts","name":"scripts"}],"volumes":[{"configMap":{"defaultMode":365,"name":"{{ include \"common.fullname\" . }}-scripts"},"name":"scripts"}]},"seed-flows":{"enabled":true,"hook":"PostSync","image":"{{ include \"common.imageRef\" (dict \"ctx\" . \"key\" \"seed\") }}","kind":"Job","resources":{"limits":{"memory":"128Mi"},"requests":{"cpu":"10m","memory":"32Mi"}},"restartPolicy":"OnFailure","script":"set -eu\nAPI=\"http://localhost:5000\"\n\necho \"waiting for FileFlows to answer...\"\ni=0\nuntil curl -sf --max-time 5 \"$API/api/status\" >/dev/null 2>&1; do\n  i=$((i+1))\n  [ \"$i\" -ge 60 ] && { echo \"FileFlows did not come up after 5 minutes\"; exit 1; }\n  sleep 5\ndone\necho \"FileFlows is up\"\n\nrc=0\nfor f in /flows/*.json; do\n  [ -e \"$f\" ] || continue\n  name=$(basename \"$f\")\n  # PUT, not POST: POST is 405 on this API, and PUT upserts on the Uid\n  # embedded in the document.\n  code=$(curl -s -o /tmp/out -w '%{http_code}' --max-time 30 \\\n           -X PUT -H 'Content-Type: application/json' \\\n           --data @\"$f\" \"$API/api/flow\")\n  if [ \"$code\" = \"200\" ]; then\n    echo \"ok   $name\"\n  else\n    echo \"FAIL $name (HTTP $code)\"\n    head -c 300 /tmp/out; echo\n    rc=1\n  fi\ndone\nexit $rc\n","volumeMounts":[{"mountPath":"/flows","name":"flows"}],"volumes":[{"configMap":{"name":"fileflows-flows"},"name":"flows"}]}}` | Flow definitions pushed into FileFlows from git.  FileFlows keeps flows in its own database on the config PVC - runtime state, invisible to a redeploy. A flow built in the UI exists only there; rebuild from git and the processing pipeline is gone. So three example flows ship as JSON in files/ and are pushed in by the seed-flows job below, making the pipeline reproducible - files/*.json is the source, the UI is only a preview.  ⚠️ The Uid inside each JSON file is FIXED. That is what makes `PUT /api/flow` an upsert - re-running creates nothing new, it overwrites the same flow. A random Uid would add a duplicate flow on every single sync.  ⚠️ Seeding a flow does NOT make it run. The shipped flows have `Enabled: false` and no library points at them, so this job only changes the catalogue. Processing starts only when a library is pointed at a flow in the UI - deliberately a human step: the Executor ends in ReplaceOriginal, which overwrites the source file, and doing that across an entire library unattended is not something to opt into by accident.  What ships (see files/ for the full flow graphs):    SIN - Validate + Fix Audio          A full-decode health check                                       (ffmpeg -f null, not a metadata/                                       ffprobe peek - that does NOT catch a                                       truncated download or a bad block                                       mid-file), remux to MKV, and convert                                       the audio to AC3 5.1. No video                                       re-encode, so minutes per file and                                       safe to run broadly. A failed check                                       attempts a lossless stream-copy                                       repair and verifies duration is                                       preserved before trusting it - "no                                       errors after remux" is NOT enough on                                       its own, since a stream-copy remux                                       of a truncated file can look clean                                       while silently dropping the tail of                                       the video. Both outcomes (repaired /                                       deleted) notify over Apprise.   SIN - Validate + Fix Audio + H264   the same, plus H.264 video                                       normalisation for whatever cannot                                       already be hardware-decoded by the                                       playback device. Cheap if most of                                       the library is already H.264,                                       because the health-check function                                       skips already-compatible codecs.   SIN - Validate + Fix Audio + HEVC   the same, plus HEVC re-encoding.                                       EXPENSIVE with no GPU - point this                                       at a new-files-only library filtered                                       by creation date, never a whole                                       back-catalogue.  ⚠️ The H264/HEVC flows use FfmpegBuilderVideoEncodeSimple, not the paid FfmpegBuilderVideoEncodeOptimized element - proven at runtime on the free build ("The flow element FfmpegBuilderVideoEncodeOptimized requires a paid licence"). Simple has no built-in skip-if-already-this-codec and no size guard, so both flows reimplement that logic by hand in a Function node, reading the codec with ffprobe rather than trusting `Variables.VideoCodec` (measured empty/"(unknown)" at this point in the flow on a file ffprobe reports correctly - trusting it would have meant every file took the "leave it alone" branch).  Every flow's Apprise node posts to the Apprise HTTP API directly (`tag`, `title`, `body` fields) rather than the FileFlows Apprise plugin element - the plugin needs a ServerUrl set in its own Settings page, so wire that in before relying on it, or keep using curl directly as these flows do. Point `APPRISE_URL`/the Apprise node's target at a real Apprise instance through a values override; the files ship with an example.com placeholder. |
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
