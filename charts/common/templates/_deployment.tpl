{{/*
Common Deployment.

Normally rendered once per chart:

  {{- include "common.deployment" . }}

Charts that need MORE THAN ONE deployment pass a component context instead. The
caller supplies `.component` (a name suffix) and `.values` (a values subtree
merged over the chart's own), which is how a single chart can emit e.g. an API
server and a worker without hand-writing either:

  {{- range $name, $c := .Values.components }}
  ---
  {{- include "common.deployment" (dict "root" $ "component" $name "values" $c) }}
  {{- end }}

The component variant appends `-<component>` to the name and adds a
`component: <name>` label to both the selector and the pod template, so the
Deployments do not fight over each other's pods.
*/}}
{{- define "common.deployment" -}}
{{- $root := .root | default . -}}
{{- $component := "" -}}
{{- $v := $root.Values -}}
{{- if and (kindIs "map" .) (hasKey . "component") -}}
{{- $component = .component -}}
{{- $v = mergeOverwrite (deepCopy $root.Values) (.values | default dict) -}}
{{- end -}}
{{- $fullName := include "common.fullname" $root -}}
{{- if $component -}}
{{- $fullName = printf "%s-%s" $fullName $component -}}
{{- end -}}
{{- $ctx := dict "Values" $v "Chart" $root.Chart "Release" $root.Release "Capabilities" $root.Capabilities "Template" $root.Template -}}
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ $fullName }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    {{- with $component }}
    component: {{ . }}
    {{- end }}
spec:
  {{- if not $v.autoscaling.enabled }}
  {{- /*
    ⚠️ NOT `$v.replicaCount | default 1`.

    Helm's `default` fires on any EMPTY value, and 0 is empty. So
    `replicaCount: 0` rendered `replicas: 1` - the deployment stayed up and
    nothing anywhere reported a problem.

    That matters because scaling to zero through git is the ONLY sanctioned way
    to stop an app in this repo (AGENTS.md forbids `kubectl scale`). It is what
    a maintenance window looks like: the Synapse -> MAS migration has to run
    against a homeserver that is not serving, or clients keep minting sessions
    into a database that is being copied out from under them.

    The bug was found by rendering the chart and reading `spec.replicas`, not
    by trusting the expression. Verify any change here the same way:

        helm template synapse charts/synapse --set replicaCount=0 \
          | grep -A1 '^spec:'

    `kindIs "invalid"` is the nil test - it is true only when the key is
    genuinely absent, so an explicit 0 survives while a chart that never
    mentions replicaCount still defaults to 1.
  */}}
  replicas: {{ if kindIs "invalid" $v.replicaCount }}1{{ else }}{{ $v.replicaCount }}{{ end }}
  {{- end }}
  strategy:
    type: {{ $v.strategyType | default "RollingUpdate" }}
  selector:
    matchLabels:
      {{- include "common.selectorLabels" $root | nindent 6 }}
      {{- with $component }}
      component: {{ . }}
      {{- end }}
  template:
    metadata:
      {{- /*
        Velero file-system backup is opt-in per POD, by naming volumes in
        `backup.velero.io/backup-volumes`. Deriving that list here means the
        annotation and the PVC's `backup: "true"` label come from one flag and
        cannot drift.

        Hand-maintaining the annotation was the alternative and it fails quietly
        in the worst possible direction - a volume missing from the list is not
        an error, it simply produces no PodVolumeBackup, and nothing reports it
        until a restore comes back empty. That is the exact shape of the fault
        this closes (docs/BACKUP-INVENTORY.md: PVCs labelled, visible to Velero,
        and `podvolumebackups` ever created = 0).

        ⚠️ `backup: true` ALONE IS NOT THE CONDITION. It marks a volume as worth
        keeping; it does not say which system keeps it, and the two tiers have
        different owners:

          Tier B  Longhorn volumes  -> Longhorn recurring backups, block-level
                                       dedup, straight to the same NAS
          Tier C  static NFS PVs    -> nothing, until node-agent. Longhorn
                                       cannot see them at all

        Opting a Longhorn volume in here backs it up TWICE to the same NAS by
        two different mechanisms, which is what values/velero.yaml's header
        rules out. Today that would be synapse `media` (20Gi), lldap `data` and
        bindery `config`.

        So the test is `nfs` - the thing that makes a volume invisible to
        Longhorn is the same thing that makes it Velero's job. `fsBackup`
        overrides it in either direction for a volume that does not fit the
        rule; set it deliberately and say why.

        Only entries with a `mountPath` qualify, matching common.persistenceVolumes -
        a volume the pod does not mount cannot be backed up through it.
      */}}
      {{- $backupVols := list -}}
      {{- if and $v.persistence (not (hasKey $v.persistence "enabled")) -}}
      {{- range $key, $p := $v.persistence -}}
      {{- if and (kindIs "map" $p) $p.enabled $p.mountPath -}}
      {{- $wanted := and $p.backup (not (empty $p.nfs)) -}}
      {{- if not (kindIs "invalid" $p.fsBackup) -}}
      {{- $wanted = $p.fsBackup -}}
      {{- end -}}
      {{- if $wanted -}}
      {{- $backupVols = append $backupVols $key -}}
      {{- end -}}
      {{- end -}}
      {{- end -}}
      {{- end -}}
      {{- if or $v.podAnnotations $backupVols }}
      annotations:
        {{- with $v.podAnnotations }}
        {{- /*
          Rendered through tpl so values can carry template expressions. The
          motivating case is a config checksum:

            podAnnotations:
              checksum/config: '{{ toYaml .Values.configMaps | sha256sum }}'

          which rolls the pod whenever its ConfigMap changes. Without that a
          config-only edit leaves Argo reporting Synced while the running pod
          still serves the old content.
        */}}
        {{- tpl (toYaml .) $ | nindent 8 }}
        {{- end }}
        {{- with $backupVols }}
        backup.velero.io/backup-volumes: {{ sortAlpha . | join "," | quote }}
        {{- end }}
      {{- end }}
      labels:
        {{- include "common.labels" $root | nindent 8 }}
        {{- with $component }}
        component: {{ . }}
        {{- end }}
        {{- with $v.podLabels }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
    spec:
      {{- /*
        Kubernetes injects <SERVICE>_PORT style variables for every Service in
        the namespace. Apps whose own configuration uses the same names then
        read a `tcp://10.43.x.x:1234` URL where they expect a port number and
        fail in confusing ways - Immich is the known case here.
      */}}
      {{- if hasKey $v "enableServiceLinks" }}
      enableServiceLinks: {{ $v.enableServiceLinks }}
      {{- end }}
      {{- with $v.terminationGracePeriodSeconds }}
      terminationGracePeriodSeconds: {{ . }}
      {{- end }}
      {{- with $v.imagePullSecrets }}
      imagePullSecrets:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $v.dnsConfig }}
      dnsConfig:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- /* dnsPolicy is only meaningful alongside hostNetwork: a pod on the
             host network keeps the host's resolver unless told otherwise, so
             anything that needs cluster DNS must set ClusterFirstWithHostNet. */}}
      {{- with $v.dnsPolicy }}
      dnsPolicy: {{ . }}
      {{- end }}
      serviceAccountName: {{ include "common.serviceAccountName" $root }}
      securityContext:
        {{- toYaml $v.podSecurityContext | nindent 8 }}
      {{- if $v.hostNetwork }}
      hostNetwork: {{ $v.hostNetwork }}
      {{- end }}
      {{- /* Alternate container runtime - the usual reason is an NVIDIA GPU,
             where `runtimeClassName: nvidia` selects the runtime that injects
             the driver. Intel/AMD VA-API transcoding does NOT need this; those
             work through device plugin resources under `resources.limits`,
             which already pass through verbatim. */}}
      {{- with $v.runtimeClassName }}
      runtimeClassName: {{ . }}
      {{- end }}
      {{- $enabledInitContainers := list }}
      {{- range $initContainer := $v.initContainers }}
      {{- if or (not (hasKey $initContainer "enabled")) (eq (tpl (toString $initContainer.enabled) $ctx) "true") }}
      {{- $enabledInitContainers = append $enabledInitContainers (omit $initContainer "enabled") }}
      {{- end }}
      {{- end }}
      {{- $waits := include "common.dependencyWaits" $ctx }}
      {{- if or $enabledInitContainers (trim $waits) }}
      initContainers:
        {{- /* Dependency waits run FIRST - initContainers execute in order, and
               anything the chart defines (config rendering, permission fixes)
               generally assumes its backing service is reachable. */}}
        {{- with trim $waits }}
        {{- tpl . $ctx | nindent 8 }}
        {{- end }}
        {{- with $enabledInitContainers }}
        {{- tpl (toYaml .) $ctx | nindent 8 }}
        {{- end }}
      {{- end }}
      containers:
        - name: {{ $v.containerName | default (default $root.Chart.Name $component) }}
          securityContext:
            {{- toYaml $v.securityContext | nindent 12 }}
          {{- /* repository:tag@digest when a digest is set, repository:tag when
                 it is not.

                 WHY ALL THREE PARTS. The digest is what actually pins the
                 image - a registry resolves it and ignores the tag - but a
                 bare repository@sha256:... tells a human nothing about WHICH
                 release is running. Keeping the tag makes the reference
                 readable and lets anyone confirm at a glance that the digest
                 belongs to the tag they expect.

                 WHY A SEPARATE image.digest FIELD rather than a tag holding
                 "latest@sha256:...". Flux's image-automation writes tag and
                 digest through different setters, and its :tag setter emits a
                 BARE tag - tested on this cluster, it rewrote
                 latest@sha256:0000... to latest, silently unpinning the
                 digest. So the two must be separate values for automation to
                 maintain them. */}}
          image: "{{ $v.image.repository }}:{{ $v.image.tag | default $root.Chart.AppVersion }}{{ with $v.image.digest }}@{{ . }}{{ end }}"
          imagePullPolicy: {{ $v.image.pullPolicy | default "IfNotPresent" }}
          {{- with $v.command }}
          command:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with $v.args }}
          args:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with $v.env }}
          env:
            {{- tpl (toYaml .) $ctx | nindent 12 }}
          {{- end }}
          {{- with $v.extraEnv }}
            {{- tpl (toYaml .) $ctx | nindent 12 }}
          {{- end }}
          {{- with $v.envFrom }}
          envFrom:
            {{- tpl (toYaml .) $ctx | nindent 12 }}
          {{- end }}
          ports:
            {{- range $serviceName, $serviceValues := $v.services }}
            {{- range $serviceValues.ports }}
            - name: {{ .name }}
              containerPort: {{ .port }}
              protocol: {{ .protocol | default "TCP" }}
            {{- end }}
            {{- end }}
          {{- if $v.livenessProbe }}
          livenessProbe:
            {{- toYaml $v.livenessProbe | nindent 12 }}
          {{- end }}
          {{- if $v.readinessProbe }}
          readinessProbe:
            {{- toYaml $v.readinessProbe | nindent 12 }}
          {{- end }}
          {{- if $v.startupProbe }}
          startupProbe:
            {{- toYaml $v.startupProbe | nindent 12 }}
          {{- end }}
          resources:
            {{- toYaml $v.resources | nindent 12 }}
          {{- /* Mounts come from two places: hand-written .Values.volumeMounts,
                 and .Values.persistence entries that declare a mountPath. Both
                 are emitted under one volumeMounts key - a second one would
                 silently win and drop the first. */}}
          {{- $pMounts := include "common.persistenceVolumeMounts" $ctx }}
          {{- if or $v.volumeMounts (trim $pMounts) }}
          volumeMounts:
            {{- with $v.volumeMounts }}
            {{- toYaml . | nindent 12 }}
            {{- end }}
            {{- with (trim $pMounts) }}
            {{- . | nindent 12 }}
            {{- end }}
          {{- end }}
      {{- /* tpl'd, like initContainers above, so a sidecar can resolve its
             image from `extraImages` instead of carrying a literal:

               extraContainers:
               - name: engine
                 image: '{{ include "common.imageRef" (dict "ctx" $ "key" "engine") }}'

             Sidecar images were the least visible images in the repo - not in
             `image`, not in any template, tracked by nothing. */}}
      {{- with $v.extraContainers }}
        {{- tpl (toYaml .) $ctx | nindent 8 }}
      {{- end }}
      {{- $pVolumes := include "common.persistenceVolumes" $ctx }}
      {{- if or $v.volumes (trim $pVolumes) }}
      volumes:
        {{- with $v.volumes }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
        {{- with (trim $pVolumes) }}
        {{- . | nindent 8 }}
        {{- end }}
      {{- end }}
      {{- with $v.nodeSelector }}
      nodeSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      affinity:
        {{- include "common.affinity" (dict "values" $v) | nindent 8 }}
      {{- with $v.tolerations }}
      tolerations:
        {{- toYaml . | nindent 8 }}
      {{- end }}
{{- end }}
