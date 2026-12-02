{{/*
Redis, via the ot-container-kit operator already running in the cluster
(values/redis-operator.yaml).

Usage - in the chart's values.yaml:

  redis:
    enabled: true
    size: 2Gi

  extraImages:
    redis:
      repository: quay.io/opstree/redis
      tag: "v7.0.15"

and one line in templates/redis.yaml:

  {{- include "common.redis" . }}

The instance is named `<fullname>-redis` and the operator creates a matching
Service, so the connection string is:

  <fullname>-redis.<namespace>.svc.cluster.local:6379

`common.redisEnv` builds that host/port pair rather than having every chart
re-derive it.

⚠️ `extraImages.redis` is REQUIRED, and deliberately has no default here. The
version used to be hardcoded in this file as `quay.io/opstree/redis:v7.0.15`,
where nothing tracked it: no chart declared it, so Argo CD Image Updater never
saw it and it sat 33 releases behind. Declaring it per chart puts it in the
chart's own values.yaml, which is both where a human looks and where the
updater writes the resolved digest back. A chart that enables redis without it
now fails to render - loudly, at `helm lint` time - instead of silently running
a library default forever.

`redis.image` still overrides it outright, for a chart that needs a specific
build and nothing else.

NOTE: this renders a standalone `Redis`, not `RedisCluster` or
`RedisReplication`. For a cache alongside a single-replica app that is the
honest shape - a cluster would add failover machinery for a workload that
cannot fail over anyway.
*/}}
{{- define "common.redis" -}}
{{- $cfg := .Values.redis | default dict -}}
{{- if $cfg.enabled -}}
{{- $name := printf "%s-redis" (include "common.fullname" .) -}}
apiVersion: redis.redis.opstreelabs.in/v1beta2
kind: Redis
metadata:
  name: {{ $name }}
  {{- /*
    Deliberately NOT `common.labels`. That helper includes
    `common.selectorLabels` - app.kubernetes.io/name and .../instance - and the
    operator copies whatever is on this CR straight onto its pods. The app's own
    Service selects on exactly those two labels, so the Redis pod became a
    second endpoint of the application Service:

      $ kubectl get endpoints omnibus
      10.42.1.100 -> omnibus-<hash>      (the app)
      10.42.1.97  -> omnibus-redis-0     (should not be here)

    Roughly half of all requests to the app then landed on Redis and were
    refused. It presents as an intermittent connection failure, not as a
    misconfiguration, which is a bad thing to debug later.

    Only the non-selector half of the labels is applied here, plus a `name`
    scoped to this Redis, so the object is still identifiable and prunable.
  */}}
  labels:
    helm.sh/chart: {{ include "common.chart" . }}
    app.kubernetes.io/name: {{ $name }}
    app.kubernetes.io/instance: {{ .Release.Name }}
    app.kubernetes.io/component: redis
    app.kubernetes.io/managed-by: {{ .Release.Service }}
  {{- with $cfg.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  kubernetesConfig:
    {{- /* NOT `$cfg.image | default (include ...)`. Go templates evaluate both
           arguments of `default` before choosing, so the include would run -
           and `fail` - even for a chart that set redis.image explicitly. */}}
    {{- if $cfg.image }}
    image: {{ $cfg.image }}
    {{- else }}
    image: {{ include "common.imageRef" (dict "ctx" $ "key" "redis") }}
    {{- end }}
    imagePullPolicy: {{ $cfg.pullPolicy | default "IfNotPresent" }}
    {{- with $cfg.resources }}
    resources:
      {{- toYaml . | nindent 6 }}
    {{- end }}
    {{- with $cfg.existingPasswordSecret }}
    redisSecret:
      name: {{ .name }}
      key: {{ .key | default "password" }}
    {{- end }}

  {{- if $cfg.persistence }}
  # REQUIRED whenever persistence is on, and easy to miss because nothing
  # complains until the pod is already running.
  #
  # A freshly provisioned block volume (Longhorn) is an empty ext4 filesystem
  # whose root directory is owned by root. Redis runs as 999 below, so without
  # an fsGroup it cannot create anything inside its own data directory and dies
  # a second after startup with:
  #
  #   # Can't open or create append-only dir appendonlydir: Permission denied
  #
  # fsGroup makes the kubelet chgrp the volume to that GID and set setgid on
  # mount, which is the block-device equivalent of the 99:100 ownership the NFS
  # exports enforce. It has no effect on NFS, which is why persistent Redis
  # belongs on a real block device.
  #
  # ⚠️ Adding this to an ALREADY-CRASHING instance is not enough on its own. The
  # operator updates its StatefulSet but does not roll the existing pod, so the
  # old pod keeps its empty securityContext and keeps failing while the
  # StatefulSet already reads fsGroup: 999. Delete the pod to pick it up:
  #   kubectl delete pod <release>-redis-0 -n <ns>
  podSecurityContext:
    fsGroup: {{ $cfg.runAsUser | default 999 }}
  {{- end }}

  # The operator's defaults run as root with a writable root filesystem. Redis
  # needs neither.
  securityContext:
    runAsNonRoot: true
    runAsUser: {{ $cfg.runAsUser | default 999 }}
    runAsGroup: {{ $cfg.runAsUser | default 999 }}
    allowPrivilegeEscalation: false
    readOnlyRootFilesystem: true
    capabilities:
      drop: ['ALL']
    seccompProfile:
      type: RuntimeDefault

  {{- if $cfg.persistence }}
  storage:
    volumeClaimTemplate:
      spec:
        accessModes:
          - ReadWriteOnce
        {{- with $cfg.storageClass }}
        storageClassName: {{ . }}
        {{- end }}
        resources:
          requests:
            storage: {{ $cfg.size | default "1Gi" }}
  {{- end }}

  {{- with $cfg.redisConfig }}
  redisConfig:
    {{- toYaml . | nindent 4 }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Connection environment variables for the Redis above.

Usage in values.yaml, under `env`:

  {{- include "common.redisEnv" . | nindent 2 }}

Set `redis.envPrefix` when the app expects its own names, e.g. `REDIS_` gives
REDIS_HOST / REDIS_PORT.
*/}}
{{- define "common.redisEnv" -}}
{{- $cfg := .Values.redis | default dict -}}
{{- if $cfg.enabled -}}
{{- $p := $cfg.envPrefix | default "REDIS_" -}}
{{- if $cfg.envUrlName }}
{{- /* Some apps take one URL instead of a host/port pair - Django/Celery
       (REDIS_URL, CELERY_BROKER_URL) being the common case. Emitting the pair
       for those does nothing at all: the app ignores the variables it was not
       looking for and silently falls back to localhost, which then fails at
       runtime rather than at deploy time.

       No password form here on purpose. Embedding one would mean interpolating
       a secret into a plain `value:`, putting the credential in the pod spec
       where `kubectl describe` and any events surface it. A chart needing an
       authenticated URL should build it in the app's own entrypoint from the
       secretKeyRef below. */}}
- name: {{ $cfg.envUrlName }}
  value: {{ printf "redis://%s-redis.%s.svc.cluster.local:6379/%v" (include "common.fullname" .) .Release.Namespace ($cfg.envUrlDb | default 0) | quote }}
{{- else }}
- name: {{ $p }}HOST
  value: {{ printf "%s-redis.%s.svc.cluster.local" (include "common.fullname" .) .Release.Namespace | quote }}
- name: {{ $p }}PORT
  value: "6379"
{{- end }}
{{- with $cfg.existingPasswordSecret }}
- name: {{ $p }}PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ .name }}
      key: {{ .key | default "password" }}
{{- end }}
{{- end }}
{{- end }}
