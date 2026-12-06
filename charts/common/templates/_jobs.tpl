{{/*
Generic Job / CronJob handler.

Charts regularly need work that is not a long-running server: a one-off API call
after the workload is up, a nightly prune, a database export. Hand-rolling a Job
per chart means every chart re-derives the same four decisions - hook or not,
labels, RBAC, and what happens to the logs afterwards - and gets at least one of
them wrong.

This renders every entry of .Values.jobs as either a Job or a CronJob, with
optional ServiceAccount/Role(Binding) alongside. Helm iterates maps in sorted
key order, so the output is deterministic regardless of how values.yaml is
written.

Usage in values.yaml:

  jobs:
    prune-transcodes:
      enabled: true
      kind: CronJob
      schedule: "0 3 * * *"
      image: quay.io/curl/curl:8.22.0
      script: |
        echo "do the thing"

and one line in templates/jobs.yaml:

  {{- include "common.jobs" . }}

Objects are named <fullname>-<key>, so the map key is the only thing that has to
be unique within a chart.

Two rules that are easy to get wrong:

  A Job that runs as an Argo hook MUST be idempotent. Hooks fire on every sync,
  not just the first - check current state before changing anything.

  A CronJob must NEVER be a hook. `hook` is therefore optional and unset by
  default; a hook CronJob would be deleted and recreated on every sync, and
  `hook-delete-policy` would take its history with it.

Defaults worth knowing:
  hook                 unset - plain resource, no Argo hook annotations
  hookDeletePolicy     BeforeHookCreation - the previous Job is removed on the
                         next run, so logs of the last attempt survive for
                         inspection. This is also why ttlSecondsAfterFinished
                         has no default: a TTL would delete those logs.
  syncWave             1 for the workload when hook is set, and one lower for
                         the RBAC objects - see the comment at the RBAC block
  backoffLimit         6 - a job that waits on a workload which is still
                         starting needs the retries
  restartPolicy        OnFailure
  concurrencyPolicy    Forbid - an overlapping backup/prune run is a far more
                         common homelab failure than a missed one
  command              ["/bin/sh", "-c"]
  activeDeadlineSeconds unset. Worth setting on anything that touches NFS: a
                         hung mount blocks forever, and under the Forbid policy
                         above one stuck run silently suppresses every run
                         after it. The deadline turns that into a failed job,
                         which KubeJobFailed already alerts on.
*/}}
{{- define "common.jobs" -}}
{{- $root := . -}}
{{- range $key, $cfg := (.Values.jobs | default dict) }}
{{- if $cfg.enabled }}
{{- include "common.jobs.render" (dict "root" $root "key" $key "cfg" $cfg) }}
{{- end }}
{{- end }}
{{- end -}}

{{/*
Renders one entry: optional RBAC first, then the workload, each as its own
document. Called directly by common.bootstrapJob, which synthesises a config
dict rather than reading .Values.jobs.
*/}}
{{- define "common.jobs.render" -}}
{{- $root := .root -}}
{{- $key := .key -}}
{{- $cfg := .cfg -}}
{{- $name := printf "%s-%s" (include "common.fullname" $root) $key -}}
{{- $kind := $cfg.kind | default "Job" -}}
{{- if not (has $kind (list "Job" "CronJob")) -}}
{{- fail (printf "jobs.%s.kind must be \"Job\" or \"CronJob\", got %q" $key $kind) -}}
{{- end -}}
{{- if and $cfg.script $cfg.args -}}
{{- fail (printf "jobs.%s: script and args are mutually exclusive - set one, not both" $key) -}}
{{- end -}}
{{- if and (not $cfg.script) (not $cfg.args) -}}
{{- required (printf "jobs.%s: either script or args is required" $key) $cfg.script -}}
{{- end -}}
{{- $sa := $cfg.serviceAccount | default dict -}}
{{- $rbac := $cfg.rbac | default dict -}}
{{- $rbacOn := $rbac.enabled | default false -}}
{{- $saCreate := or ($sa.create | default false) $rbacOn -}}
{{- $saName := default $name $sa.name -}}
{{- $useSA := or $saCreate (not (empty $sa.name)) -}}
{{- $scope := $rbac.scope | default "namespace" -}}
{{- if and $rbacOn (not (has $scope (list "namespace" "cluster"))) -}}
{{- fail (printf "jobs.%s.rbac.scope must be \"namespace\" or \"cluster\", got %q" $key $scope) -}}
{{- end -}}
{{- $hook := $cfg.hook -}}
{{- /* A sync-wave is only meaningful alongside a hook, or when the chart
       explicitly asks for one to order plain resources. Defaulting it on an
       ordinary CronJob would add a no-op annotation to every chart. */ -}}
{{- $hasWave := hasKey $cfg "syncWave" -}}
{{- $wave := printf "%v" ($cfg.syncWave | default "1") -}}
{{- /* Hook weights run low first. RBAC must exist before the Job that uses it,
       or the Job fails with a permissions error on first sync. */ -}}
{{- $rbacWave := printf "%d" (sub (atoi $wave) 1) -}}
{{- $workloadAnn := include "common.jobs.argoAnnotations" (dict "cfg" $cfg "hook" $hook "wave" $wave "explicitWave" $hasWave) | trim -}}
{{- $rbacAnn := include "common.jobs.argoAnnotations" (dict "cfg" $cfg "hook" $hook "wave" $rbacWave "explicitWave" $hasWave) | trim -}}
{{- if $saCreate }}
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: {{ $saName }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    {{- with $cfg.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- if or $rbacAnn $cfg.annotations }}
  annotations:
    {{- with $rbacAnn }}
    {{- . | nindent 4 }}
    {{- end }}
    {{- with $cfg.annotations }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- end }}
{{- end }}
{{- if $rbacOn }}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: {{ if eq $scope "cluster" }}ClusterRole{{ else }}Role{{ end }}
metadata:
  name: {{ $name }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    {{- with $cfg.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- if or $rbacAnn $cfg.annotations }}
  annotations:
    {{- with $rbacAnn }}
    {{- . | nindent 4 }}
    {{- end }}
    {{- with $cfg.annotations }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- end }}
rules:
  {{- toYaml (required (printf "jobs.%s.rbac.rules is required when rbac.enabled" $key) $rbac.rules) | nindent 2 }}
---
apiVersion: rbac.authorization.k8s.io/v1
kind: {{ if eq $scope "cluster" }}ClusterRoleBinding{{ else }}RoleBinding{{ end }}
metadata:
  name: {{ $name }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    {{- with $cfg.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- if or $rbacAnn $cfg.annotations }}
  annotations:
    {{- with $rbacAnn }}
    {{- . | nindent 4 }}
    {{- end }}
    {{- with $cfg.annotations }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- end }}
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: {{ if eq $scope "cluster" }}ClusterRole{{ else }}Role{{ end }}
  name: {{ $name }}
subjects:
  - kind: ServiceAccount
    name: {{ $saName }}
    namespace: {{ $root.Release.Namespace }}
{{- end }}
{{- /* No right-trim: the newline this action leaves behind is what puts the
       document separator below on a line of its own. */}}
{{- $podSpec := include "common.jobs.podSpec" (dict "root" $root "key" $key "cfg" $cfg "name" $name "saName" $saName "useSA" $useSA) }}
---
{{- if eq $kind "CronJob" }}
apiVersion: batch/v1
kind: CronJob
metadata:
  name: {{ $name }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    {{- with $cfg.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- if or $workloadAnn $cfg.annotations }}
  annotations:
    {{- with $workloadAnn }}
    {{- . | nindent 4 }}
    {{- end }}
    {{- with $cfg.annotations }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- end }}
spec:
  schedule: {{ required (printf "jobs.%s.schedule is required when kind is CronJob" $key) $cfg.schedule | quote }}
  {{- with $cfg.timeZone }}
  timeZone: {{ . | quote }}
  {{- end }}
  concurrencyPolicy: {{ dig "concurrencyPolicy" "Forbid" $cfg }}
  successfulJobsHistoryLimit: {{ dig "successfulJobsHistoryLimit" 3 $cfg }}
  failedJobsHistoryLimit: {{ dig "failedJobsHistoryLimit" 1 $cfg }}
  {{- with $cfg.startingDeadlineSeconds }}
  startingDeadlineSeconds: {{ . }}
  {{- end }}
  {{- if hasKey $cfg "suspend" }}
  suspend: {{ $cfg.suspend }}
  {{- end }}
  jobTemplate:
    metadata:
      labels:
        {{- include "common.labels" $root | nindent 8 }}
        {{- with $cfg.labels }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
    spec:
      backoffLimit: {{ dig "backoffLimit" 6 $cfg }}
      {{- with $cfg.ttlSecondsAfterFinished }}
      ttlSecondsAfterFinished: {{ . }}
      {{- end }}
      {{- with $cfg.activeDeadlineSeconds }}
      activeDeadlineSeconds: {{ . }}
      {{- end }}
      template:
        {{- $podSpec | nindent 8 }}
{{- else }}
apiVersion: batch/v1
kind: Job
metadata:
  name: {{ $name }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    {{- with $cfg.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- if or $workloadAnn $cfg.annotations }}
  annotations:
    {{- with $workloadAnn }}
    {{- . | nindent 4 }}
    {{- end }}
    {{- with $cfg.annotations }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- end }}
spec:
  backoffLimit: {{ dig "backoffLimit" 6 $cfg }}
  {{- with $cfg.ttlSecondsAfterFinished }}
  ttlSecondsAfterFinished: {{ . }}
  {{- end }}
  {{- with $cfg.activeDeadlineSeconds }}
  activeDeadlineSeconds: {{ . }}
  {{- end }}
  {{- if hasKey $cfg "suspend" }}
  suspend: {{ $cfg.suspend }}
  {{- end }}
  template:
    {{- $podSpec | nindent 4 }}
{{- end }}
{{- end -}}

{{/*
Argo CD hook annotations, plus the Helm equivalents.

`hook` is optional. With it set, the workload and its RBAC both become hooks and
need a wave. Without it, this emits nothing at all unless the chart explicitly
set a syncWave - a plain Job or CronJob must not carry hook annotations.

BOTH DIALECTS ARE EMITTED, deliberately. Argo CD reads the argocd.argoproj.io/*
keys and ignores helm.sh/hook; Helm reads helm.sh/hook and ignores the Argo
ones. A chart carrying both works under either controller, which is what lets a
consumer migrate from Argo CD to Flux without a chart fork.

WHY THIS MATTERS, found the hard way on 2026-12-06. Under Argo a hook Job is
deleted and recreated every sync, so its immutable spec.selector never has to
change in place. helm-controller has no such concept: without helm.sh/hook it
treats the Job as an ordinary resource and server-side-applies the new manifest
over the completed one, which fails with

    Job.batch "<name>" is invalid: spec.template: ... field is immutable

and - because the generated controller-uid label is baked into the stored
manifest - every subsequent retry replays the SAME dead UID, so the release
stays failed even after the Job is deleted by hand. helm.sh/hook makes Helm
manage the lifecycle itself; hook-delete-policy before-hook-creation reproduces
Argo's BeforeHookCreation exactly.
*/}}
{{- define "common.jobs.argoAnnotations" -}}
{{- $cfg := .cfg -}}
{{- if .hook }}
argocd.argoproj.io/hook: {{ .hook }}
argocd.argoproj.io/hook-delete-policy: {{ $cfg.hookDeletePolicy | default "BeforeHookCreation" }}
argocd.argoproj.io/sync-wave: {{ .wave | quote }}
{{- /* Helm equivalents. PostSync maps to post-install,post-upgrade;
       PreSync maps to pre-install,pre-upgrade. Anything else is passed
       through lowercased so an unusual Argo hook still produces something
       Helm understands rather than silently nothing. */}}
{{- $helmHook := "" }}
{{- if eq .hook "PostSync" }}{{ $helmHook = "post-install,post-upgrade" }}
{{- else if eq .hook "PreSync" }}{{ $helmHook = "pre-install,pre-upgrade" }}
{{- else if eq .hook "Sync" }}{{ $helmHook = "post-install,post-upgrade" }}
{{- end }}
{{- if $helmHook }}
helm.sh/hook: {{ $helmHook }}
helm.sh/hook-delete-policy: {{ ternary "before-hook-creation" "before-hook-creation,hook-succeeded" (ne ($cfg.hookDeletePolicy | default "BeforeHookCreation") "HookSucceeded") }}
helm.sh/hook-weight: {{ .wave | quote }}
{{- end }}
{{- else if .explicitWave }}
argocd.argoproj.io/sync-wave: {{ .wave | quote }}
{{- end }}
{{- end -}}

{{/*
Pod template shared by both shapes.

Rendered at column 0 and re-indented by the caller (nindent 4 under a Job's
spec.template, nindent 8 under a CronJob's spec.jobTemplate.spec.template), so
the pod-spec logic exists exactly once. The uniform shift preserves the relative
indentation inside `script`, which matters - see the nindent note below.
*/}}
{{- define "common.jobs.podSpec" -}}
{{- $root := .root -}}
{{- $key := .key -}}
{{- $cfg := .cfg -}}
{{- $name := .name -}}
metadata:
  labels:
    {{- include "common.jobs.podLabels" (dict "root" $root "name" $name) | nindent 4 }}
    {{- with $cfg.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- with $cfg.podAnnotations }}
  annotations:
    {{- tpl (toYaml .) $root | nindent 4 }}
  {{- end }}
spec:
  restartPolicy: {{ $cfg.restartPolicy | default "OnFailure" }}
  {{- if .useSA }}
  serviceAccountName: {{ .saName }}
  {{- end }}
  {{- with $cfg.podSecurityContext }}
  securityContext:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with $cfg.nodeSelector }}
  nodeSelector:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with $cfg.tolerations }}
  tolerations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  affinity:
    {{- include "common.affinity" (dict "values" $cfg) | nindent 4 }}
  {{- with $cfg.initContainers }}
  initContainers:
    {{- tpl (toYaml .) $root | nindent 4 }}
  {{- end }}
  containers:
    - name: {{ $key }}
      {{- /* tpl'd so a chart can reuse its own image - charts whose job talks
             to the app through the app's own tooling (a Django manage.py, a CLI
             baked into the image) need the exact same build. Hardcoding it here
             would pin a second copy of the tag that Flux image automation does
             not rewrite, so the Job would silently drift onto an older image.
             Plain strings like garage's alpine/k8s are unaffected. */}}
      image: {{ tpl (required (printf "jobs.%s.image is required" $key) $cfg.image) $root | quote }}
      imagePullPolicy: {{ $cfg.imagePullPolicy | default "IfNotPresent" }}
      command: {{ toYaml ($cfg.command | default (list "/bin/sh" "-c")) | nindent 8 }}
      {{- if $cfg.script }}
      args:
        - |
          {{- /* nindent 10 here lands the script at 14 under a Job, which
                 prefixes EVERY line with the same indent. Shell does not care.
                 Python does - an inline block arrives with its first line
                 unindented and the rest not, and dies with IndentationError.
                 Put interpreted source in an env var and exec that instead. */}}
          {{- $cfg.script | nindent 10 }}
      {{- else }}
      args:
        {{- toYaml $cfg.args | nindent 8 }}
      {{- end }}
      {{- with $cfg.env }}
      env:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $cfg.envFrom }}
      envFrom:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $cfg.volumeMounts }}
      volumeMounts:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $cfg.securityContext }}
      securityContext:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      resources:
        {{- toYaml ($cfg.resources | default (dict "requests" (dict "cpu" "10m" "memory" "64Mi") "limits" (dict "memory" "256Mi"))) | nindent 8 }}
  {{- with $cfg.extraContainers }}
  {{- tpl (toYaml .) $root | nindent 4 }}
  {{- end }}
  {{- with $cfg.volumes }}
  volumes:
    {{- tpl (toYaml .) $root | nindent 4 }}
  {{- end }}
{{- end -}}

{{/*
Pod labels for a Job pod.

⚠️ Deliberately NOT common.labels, and the difference is the whole point.
common.labels embeds common.selectorLabels, and common.service selects on
exactly common.selectorLabels. Put common.labels on a pod that is not the
application's Deployment and that pod becomes an endpoint of the application
Service - see the same warning in _redis.tpl, where roughly half of all requests
to the app landed on the wrong pod and were refused. It presents as an
intermittent connection failure, not as a misconfiguration, which is why it cost
so much to find.

So: the non-selector half of common.labels, plus a job-scoped
app.kubernetes.io/name (the full resource name, which is unique per job) and
component: job. The Service's selector needs name AND instance to match; name
never does.
*/}}
{{- define "common.jobs.podLabels" -}}
{{- $root := .root -}}
helm.sh/chart: {{ include "common.chart" $root }}
app.kubernetes.io/name: {{ .name }}
app.kubernetes.io/instance: {{ $root.Release.Name }}
app.kubernetes.io/component: job
{{- if $root.Chart.AppVersion }}
app.kubernetes.io/version: {{ $root.Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ $root.Release.Service }}
{{- with $root.Values.additionalLabels }}
{{ toYaml . }}
{{- end }}
{{- end -}}
