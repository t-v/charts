{{/*
Standalone static PersistentVolumes.

Different from common.pv, which renders a PV *and* its matching PVC from
.Values.persistence. This one renders only the PV, bound to a claim name the
chart does not create itself.

That is the case whenever something else generates the PVC:

  - a StatefulSet volumeClaimTemplate  (claim is `<template>-<sts>-<ordinal>`)
  - an operator that creates its own claims
  - a vendored upstream chart with no `existingClaim` option

Usage in values.yaml:

  staticVolumes:
    data:
      enabled: true
      size: 500Gi
      claimRef:
        name: data-myapp-0        # the name the StatefulSet WILL generate
        namespace: myapp          # optional, defaults to the release namespace
      nfs:
        server: nas.example.lan
        path: /mnt/user/backup/myapp

and one line in templates/staticvolumes.yaml:

  {{ include "common.staticVolumes" . }}

Binding correctness
-------------------
A static PV needs all of these or it silently misbehaves:

  storageClassName   non-empty on BOTH PV and PVC, or the default provisioner
                     can satisfy the claim first with an empty volume
  claimRef           on the PV, so no other PVC can bind to it
  Retain             so deleting the claim never erases the data

PV names are cluster-scoped and are prefixed with the namespace to stay unique.

Fragility worth knowing
-----------------------
claimRef.name must match the generated claim EXACTLY. For a StatefulSet that
name is positional: `<volumeClaimTemplate>-<statefulset>-<ordinal>`. If the
release name changes, or replicas scale beyond the PVs defined here, the extra
pods get dynamically provisioned volumes instead and the mismatch is silent -
the pod starts, it is simply pointing at empty storage. Pin replicaCount when
relying on this.
*/}}

{{- define "common.staticVolumeName" -}}
{{- $root := .root -}}
{{- printf "%s-%s-%s" $root.Release.Namespace (include "common.fullname" $root) .key | trunc 253 | trimSuffix "-" -}}
{{- end -}}

{{- define "common.staticVolumes" -}}
{{- $root := . -}}
{{- range $key, $v := .Values.staticVolumes }}
{{- if and (kindIs "map" $v) $v.enabled }}
---
apiVersion: v1
kind: PersistentVolume
metadata:
  name: {{ $v.name | default (include "common.staticVolumeName" (dict "root" $root "key" $key)) | quote }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    app.kubernetes.io/component: {{ $key }}
    {{- if $v.backup }}
    backup: "true"
    {{- end }}
    {{- with $v.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
spec:
  capacity:
    {{- /* Not enforced for NFS; only has to be >= the PVC request for the
           binding to be accepted. */}}
    storage: {{ $v.size | default "10Gi" | quote }}
  accessModes:
    {{- toYaml ($v.accessModes | default (list "ReadWriteOnce")) | nindent 4 }}
  persistentVolumeReclaimPolicy: {{ $v.reclaimPolicy | default "Retain" }}
  storageClassName: {{ $v.storageClassName | default "nfs-static" | quote }}
  {{- with $v.claimRef }}
  claimRef:
    namespace: {{ .namespace | default $root.Release.Namespace }}
    name: {{ required "staticVolumes.<key>.claimRef.name is required" .name | quote }}
  {{- end }}
  {{- if $v.nfs }}
  {{- with ($v.mountOptions | default (list "nfsvers=4.2" "hard" "noatime")) }}
  mountOptions:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  nfs:
    server: {{ required "staticVolumes.<key>.nfs.server is required" $v.nfs.server | quote }}
    path: {{ required "staticVolumes.<key>.nfs.path is required" $v.nfs.path | quote }}
  {{- else if $v.hostPath }}
  hostPath:
    path: {{ $v.hostPath.path | quote }}
    type: {{ $v.hostPath.type | default "DirectoryOrCreate" | quote }}
  {{- end }}
{{- end }}
{{- end }}
{{- end -}}
