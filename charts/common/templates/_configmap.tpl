{{/*
Common configmap definition
*/}}

{{- define "common.configmaps" -}}
{{- range $name, $configmap := .Values.configMaps }}
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ include "common.fullname" $ }}-{{ $name }}
  labels:
    {{- include "common.labels" $ | nindent 4 }}
    {{- with $configmap.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- with $configmap.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
data:
  {{- toYaml $configmap.data | nindent 2 }}
{{- end }}
{{- end }}
