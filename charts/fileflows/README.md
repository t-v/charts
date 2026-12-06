# fileflows

![Version: 0.1.10](https://img.shields.io/badge/Version-0.1.10-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: stable](https://img.shields.io/badge/AppVersion-stable-informational?style=flat-square)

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
| jobs | object | see values.yaml | The seed-flows PostSync hook waits for the FileFlows API, then PUTs the flows from files/*.json so a fresh install starts with them already configured. |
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
| volumes | list | see values.yaml | Media libraries and scratch space for in-flight transcodes. Empty by default - a consuming GitOps repo mounts its own shares and scratch disk through its own values override, at the SAME paths its other media apps (the *arrs, a media server) use - the *arrs hand FileFlows paths like `/media/series/...`, and if the two disagree about where a file lives, libraries silently scan nothing.  WARNING: Scratch should be neither a network share (a transcode writes the entire output file here before moving it into place, so a network share pushes every byte across the network twice) nor an emptyDir in production - that lives on the node's root filesystem, the same spindle as the control plane's own state and every container image. FileFlows runs several transcode runners concurrently, each with its own Runner-<uuid> directory, and a handful of parallel 4K jobs can measure in the tens of gigabytes with nothing bounding them - filling the node's root disk this way can trigger kubelet's DiskPressure eviction and take down everything else scheduled on that node, not just this pod. This chart defaults to emptyDir anyway, purely so it runs out of the box; point `volumes` at a dedicated local disk through a values override before running anything beyond a smoke test. @schema items:   type: object   additionalProperties: true @schema |
