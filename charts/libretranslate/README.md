# libretranslate

![Version: 0.1.4](https://img.shields.io/badge/Version-0.1.4-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-libretranslate)](https://artifacthub.io/packages/search?repo=t-v-charts-libretranslate)

Self-hosted, offline-capable translation API

**Homepage:** <https://github.com/LibreTranslate/LibreTranslate>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/LibreTranslate/LibreTranslate>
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
| env[0].name | string | `"LT_HOST"` |  |
| env[0].value | string | `"0.0.0.0"` |  |
| env[1].name | string | `"LT_PORT"` |  |
| env[1].value | string | `"5000"` |  |
| env[2].name | string | `"LT_LOAD_ONLY"` |  |
| env[2].value | string | `"en"` |  |
| env[3].name | string | `"LT_UPDATE_MODELS"` |  |
| env[3].value | string | `"false"` |  |
| env[4].name | string | `"LT_THREADS"` |  |
| env[4].value | string | `"4"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/libretranslate/libretranslate","tag":""}` | The LibreTranslate image. See https://github.com/LibreTranslate/LibreTranslate/pkgs/container/libretranslate.  The init container below references .Values.image rather than hardcoding a tag, so both containers always run the same build. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: LibreTranslate has no authentication whatsoever - the API is wide open to anyone who can reach it. A consuming GitOps repo exposing this publicly should gate the route behind its own auth proxy. |
| initContainers | list | `[{"args":["set -e\nPKGS=/home/libretranslate/.local/share/argos-translate/packages\nmkdir -p \"$PKGS\"\nif [ -z \"$(ls -A \"$PKGS\")\" ]; then\n  echo \"installing models for: ${LT_LOAD_ONLY}\"\n  /app/venv/bin/python /app/scripts/install_models.py \\\n      --load_only_lang_codes \"${LT_LOAD_ONLY}\"\nelse\n  echo \"models already present, skipping download\"\nfi\n"],"command":["/bin/bash","-c"],"env":[{"name":"LT_LOAD_ONLY","value":"en"}],"image":"{{ .Values.image.repository }}:{{ .Values.image.tag }}{{ with .Values.image.digest }}@{{ . }}{{ end }}","name":"install-models","volumeMounts":[{"mountPath":"/home/libretranslate/.local/share/argos-translate","name":"models"},{"mountPath":"/app/db","name":"db"}]}]` | Pre-download the language models before the app starts.  This is the whole reason the upstream chart disabled its probes: with an empty volume LibreTranslate fetches models on first request and appears hung. Doing it in an init container means the main container only starts once the models are on disk, so the probes below can stay strict.  @schema items:   type: object   additionalProperties: true @schema |
| livenessProbe.failureThreshold | int | `5` |  |
| livenessProbe.httpGet.path | string | `"/languages"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| persistence | object | `{"accessModes":["ReadWriteOnce"],"enabled":false,"size":"10Gi"}` | Models are downloaded once by the `install-models` init container below and then reused. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override, matched to whatever UID/GID the image runs as (see podSecurityContext below).  RWO is sufficient: one replica, strategyType Recreate. |
| podSecurityContext | object | `{}` |  |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/languages"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources | object | `{"limits":{"memory":"2Gi"},"requests":{"cpu":"200m","memory":"1Gi"}}` | Translation is CPU-bound and bursty; throttling it with a CPU limit would show up as timeouts in callers rather than as slowness here. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `5000` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.ports[0].targetPort | int | `5000` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe | object | `{"failureThreshold":60,"httpGet":{"path":"/languages","port":"http"},"periodSeconds":5,"timeoutSeconds":5}` | The models are already on disk by the time this container starts, so a normal startup budget is enough. No failureThreshold: 99999 - a probe that can never fail cannot restart a wedged pod. |
| strategyType | string | `"Recreate"` |  |
| volumeMounts[0].mountPath | string | `"/home/libretranslate/.local/share/argos-translate"` |  |
| volumeMounts[0].name | string | `"models"` |  |
| volumeMounts[1].mountPath | string | `"/app/db"` |  |
| volumeMounts[1].name | string | `"db"` |  |
| volumes[0].name | string | `"models"` |  |
| volumes[0].persistentVolumeClaim.claimName | string | `"libretranslate"` |  |
| volumes[1].emptyDir | object | `{}` |  |
| volumes[1].name | string | `"db"` |  |
