{{/*
Common PersistentVolumeClaim template
*/}}
{{- define "common.pvc" -}}
{{- if .Values.persistence -}}
{{- if hasKey .Values.persistence "enabled" -}}
{{- if .Values.persistence.enabled -}}
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ .Values.persistence.claimName | default (include "common.fullname" .) | quote }}
  labels:
    {{- include "common.labels" . | nindent 4 }}
    {{- with .Values.persistence.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- with .Values.persistence.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  accessModes:
    {{- if .Values.persistence.accessModes }}
    {{- toYaml .Values.persistence.accessModes | nindent 4 }}
    {{- else }}
    - ReadWriteOnce
    {{- end }}
  resources:
    requests:
      storage: {{ .Values.persistence.size | default "10Gi" | quote }}
  {{- $storageClass := .Values.persistence.storageClassName | default .Values.persistence.storageClass }}
  {{- with $storageClass }}
  storageClassName: {{ . | quote }}
  {{- end }}
  {{- with .Values.persistence.volumeMode }}
  volumeMode: {{ . | quote }}
  {{- end }}
  {{- with .Values.persistence.selector }}
  selector:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with .Values.persistence.dataSource }}
  dataSource:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with .Values.persistence.dataSourceRef }}
  dataSourceRef:
    {{- toYaml . | nindent 4 }}
  {{- end }}
{{- end -}}
{{- else -}}
{{- $root := . -}}
{{- range $key, $pvc := .Values.persistence }}
{{- if and (kindIs "map" $pvc) $pvc.enabled }}
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ $pvc.claimName | default (printf "%s-%s" (include "common.fullname" $root) $key) | quote }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    {{- if $pvc.backup }}
    backup: "true"
    {{- end }}
    {{- with $pvc.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- with $pvc.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  accessModes:
    {{- if $pvc.accessModes }}
    {{- toYaml $pvc.accessModes | nindent 4 }}
    {{- else if $pvc.nfs }}
    {{- /* RWX for NFS: see _pv.tpl */}}
    - ReadWriteMany
    {{- else }}
    - ReadWriteOnce
    {{- end }}
  resources:
    requests:
      storage: {{ $pvc.size | default "10Gi" | quote }}
  {{- if $pvc.nfs }}
  {{- /* Static NFS binding: volumeName + a non-empty storageClassName are both
         required, or the default provisioner can hijack the claim. */}}
  volumeName: {{ include "common.pvName" (dict "root" $root "key" $key) | quote }}
  storageClassName: {{ $pvc.storageClassName | default "nfs-static" | quote }}
  {{- else }}
  {{- $storageClass := $pvc.storageClassName | default $pvc.storageClass }}
  {{- with $storageClass }}
  storageClassName: {{ . | quote }}
  {{- end }}
  {{- end }}
  {{- with $pvc.volumeMode }}
  volumeMode: {{ . | quote }}
  {{- end }}
  {{- with $pvc.selector }}
  selector:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with $pvc.dataSource }}
  dataSource:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with $pvc.dataSourceRef }}
  dataSourceRef:
    {{- toYaml . | nindent 4 }}
  {{- end }}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
common.persistence renders the PV (when nfs is declared) and the PVC together,
so a chart only needs one include.
*/}}
{{- define "common.persistence" -}}
{{- include "common.pv" . -}}
{{- include "common.pvc" . -}}
{{- end -}}

{{/*
Pod volumes and volumeMounts derived from .Values.persistence.

Gated on `mountPath`
--------------------
An entry is wired into the pod ONLY if it sets `mountPath`. That gate is what
makes this safe to add to a shared chart: every pre-existing persistence user
(garage, and the charts that hand-write a persistentVolumeClaim volume) omits
mountPath, so none of them change. A chart opts in by moving its config mount
out of .Values.volumes and into .Values.persistence with a mountPath.

Without the gate, adding this would emit a SECOND volume with the same name for
those charts and the pod spec would be rejected as a duplicate.

The `enabled`-at-top-level form is skipped for the same reason it is skipped in
common.pv: that shape means "one unnamed PVC for the whole chart" and its keys
are not volume names (garage uses it for meta/data with its own mounting).

The volume name is the persistence KEY, so a migration is a straight swap - the
existing volumeMount keeps working because it referred to that same name.
*/}}
{{- define "common.persistenceVolumes" -}}
{{- if .Values.persistence -}}
{{- if not (hasKey .Values.persistence "enabled") -}}
{{- $root := . -}}
{{- range $key, $p := .Values.persistence }}
{{- if and (kindIs "map" $p) $p.enabled $p.mountPath }}
- name: {{ $key }}
  persistentVolumeClaim:
    claimName: {{ $p.claimName | default (printf "%s-%s" (include "common.fullname" $root) $key) | quote }}
{{- end }}
{{- end }}
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "common.persistenceVolumeMounts" -}}
{{- if .Values.persistence -}}
{{- if not (hasKey .Values.persistence "enabled") -}}
{{- range $key, $p := .Values.persistence }}
{{- if and (kindIs "map" $p) $p.enabled $p.mountPath }}
- name: {{ $key }}
  mountPath: {{ $p.mountPath | quote }}
  {{- with $p.subPath }}
  subPath: {{ . | quote }}
  {{- end }}
  {{- if $p.readOnly }}
  readOnly: true
  {{- end }}
{{- end }}
{{- end }}
{{- end -}}
{{- end -}}
{{- end -}}
