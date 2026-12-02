{{/*
Post-install bootstrap Job, with optional RBAC.

⚠️ LEGACY SHIM. New charts should use `common.jobs` (_jobs.tpl), which renders
Jobs *and* CronJobs, supports volumes, envFrom, cluster-scoped RBAC and more
than one job per chart. This helper is a thin adapter that maps the older
`.Values.bootstrap` shape onto that engine and is kept only so charts/garage and
charts/floppy keep rendering what they render today. The equivalent `jobs:`
entry is a PostSync hook at sync-wave 1, named `<fullname>-bootstrap`.

Some applications cannot be fully configured by their manifests alone: they need
a one-off API call after the workload is running. Garage needs a cluster layout
assigned before it will serve S3 at all; without it the pod is Running and
healthy and every request fails.

Doing that by hand leaves the cluster in a state git cannot reproduce. This
renders it as an Argo PostSync hook instead, so a rebuilt cluster bootstraps
itself.

Usage in values.yaml:

  bootstrap:
    enabled: true
    image: mirror.gcr.io/bitnamilegacy/kubectl:1.33.4
    rbac:
      enabled: true
      rules:
        - apiGroups: [""]
          resources: ["secrets"]
          verbs: ["get", "create"]
    script: |
      echo "do the thing"

and one line in templates/bootstrap.yaml:

  {{ include "common.bootstrapJob" . }}

The script MUST be idempotent. It runs as a PostSync hook, so it executes on
every sync, not just the first - check current state before changing anything.

Defaults worth knowing:
  hook-delete-policy BeforeHookCreation - the previous Job is removed on the
    next run, so logs of the last attempt survive for inspection
  backoffLimit 6 - bootstrap usually waits on a workload that is still starting
  restartPolicy OnFailure

Hook weights run low first. RBAC must exist before the Job that uses it, or the
Job fails with a permissions error on first sync, so the RBAC objects stay at
wave 0 and the Job at wave 1.

The one deliberate behavioural change versus the original implementation is the
pod-template labels: they no longer carry common.selectorLabels, because that
made every bootstrap pod a transient endpoint of the application's own Service.
See the ⚠️ in common.jobs.podLabels.
*/}}
{{- define "common.bootstrapJob" -}}
{{- $cfg := .Values.bootstrap | default dict -}}
{{- if $cfg.enabled -}}
{{- /* `command` defaults to bash here, not sh: the existing scripts were
       written against it. common.jobs defaults to sh. */ -}}
{{- $job := dict
      "enabled" true
      "kind" "Job"
      "hook" "PostSync"
      "hookDeletePolicy" "BeforeHookCreation"
      "syncWave" "1"
      "backoffLimit" ($cfg.backoffLimit | default 6)
      "restartPolicy" "OnFailure"
      "image" ($cfg.image | default "mirror.gcr.io/bitnamilegacy/kubectl:1.33.4")
      "imagePullPolicy" ($cfg.imagePullPolicy | default "IfNotPresent")
      "command" ($cfg.command | default (list "/bin/bash" "-c"))
      "script" (required "bootstrap.script is required" $cfg.script)
      "resources" ($cfg.resources | default (dict "requests" (dict "cpu" "10m" "memory" "64Mi") "limits" (dict "memory" "256Mi")))
-}}
{{- with $cfg.ttlSecondsAfterFinished }}{{- $_ := set $job "ttlSecondsAfterFinished" . }}{{- end }}
{{- with $cfg.env }}{{- $_ := set $job "env" . }}{{- end }}
{{- if and $cfg.rbac $cfg.rbac.enabled }}
{{- $_ := set $job "rbac" (dict
      "enabled" true
      "scope" "namespace"
      "rules" (required "bootstrap.rbac.rules is required when rbac.enabled" $cfg.rbac.rules)) -}}
{{- end }}
{{- include "common.jobs.render" (dict "root" . "key" "bootstrap" "cfg" $job) }}
{{- end }}
{{- end -}}
