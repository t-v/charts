{{/*
Static NFS PersistentVolume.

Renders a PV for every entry in .Values.persistence that declares an `nfs:`
block. Paired 1:1 with the PVC rendered by common.pvc.

Why this exists
---------------
Inline `nfs:` volumes in a pod spec are invisible to Velero, which selects
PersistentVolumeClaims. Promoting a config mount to a real PV+PVC pair makes it
a first-class, labelled, selectable object that can be backed up.

Only *config* should be promoted. Media shares (series/movies/downloads) must
stay as raw inline volumes in .Values.volumes so they can never be pulled into
the backup set.

Binding correctness
-------------------
Static NFS binding needs all four of these or it silently misbehaves:

  storageClassName  on BOTH PV and PVC - an empty class lets the default
                    provisioner hijack the claim
  claimRef          on the PV          - stops another PVC binding first
  volumeName        on the PVC         - forces the exact pairing
  Retain            reclaim policy     - PVC deletion must never erase config

PV names are cluster-scoped, so they are prefixed with the namespace to stay
unique across releases.

Usage in values.yaml
--------------------
  persistence:
    config:
      enabled: true
      nfs:
        server: nas.example.lan
        path: /mnt/user/config_data/myapp
      size: 5Gi
      backup: true
*/}}

{{/*
Cluster-unique PV name: <namespace>-<fullname>-<key>
*/}}
{{- define "common.pvName" -}}
{{- $root := .root -}}
{{- printf "%s-%s-%s" $root.Release.Namespace (include "common.fullname" $root) .key | trunc 253 | trimSuffix "-" -}}
{{- end -}}

{{- define "common.pv" -}}
{{- $root := . -}}
{{- if .Values.persistence -}}
{{- if not (hasKey .Values.persistence "enabled") -}}
{{- range $key, $pvc := .Values.persistence }}
{{- if and (kindIs "map" $pvc) $pvc.enabled $pvc.nfs }}
---
apiVersion: v1
kind: PersistentVolume
metadata:
  name: {{ include "common.pvName" (dict "root" $root "key" $key) | quote }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    {{- if $pvc.backup }}
    backup: "true"
    {{- end }}
    {{- with $pvc.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
spec:
  capacity:
    storage: {{ $pvc.size | default "10Gi" | quote }}
  accessModes:
    {{- /* RWX is correct for NFS: access modes are scheduling metadata only and
           NFS enforces nothing. RWO can block rescheduling when a replacement
           pod starts before the old one has fully terminated. */}}
    {{- toYaml ($pvc.accessModes | default (list "ReadWriteMany")) | nindent 4 }}
  persistentVolumeReclaimPolicy: {{ $pvc.reclaimPolicy | default "Retain" }}
  storageClassName: {{ $pvc.storageClassName | default "nfs-static" | quote }}
  claimRef:
    namespace: {{ $root.Release.Namespace }}
    name: {{ $pvc.claimName | default (printf "%s-%s" (include "common.fullname" $root) $key) | quote }}
  {{- with ($pvc.mountOptions | default (list "nfsvers=4.1" "hard" "noatime")) }}
  mountOptions:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  nfs:
    server: {{ required (printf "persistence.%s.nfs.server is required" $key) $pvc.nfs.server | quote }}
    path: {{ required (printf "persistence.%s.nfs.path is required" $key) $pvc.nfs.path | quote }}
{{- end }}
{{- end }}
{{- end -}}
{{- end -}}
{{- end -}}
