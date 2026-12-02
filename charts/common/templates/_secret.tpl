{{/*
Common secret template
*/}}
{{- define "common.secret" -}}
{{- if .Values.secrets -}}
{{- range $name, $secretValues := .Values.secrets }}
---
apiVersion: v1
kind: Secret
metadata:
  name: {{ include "common.fullname" $ }}-{{ $name }}
  labels:
    {{- include "common.labels" $ | nindent 4 }}
    {{- with $secretValues.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- with $secretValues.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
type: {{ $secretValues.type | default "Opaque" }}
{{- if $secretValues.stringData }}
stringData:
  {{- toYaml $secretValues.stringData | nindent 2 }}
{{- end }}
{{- if $secretValues.data }}
data:
  {{- toYaml $secretValues.data | nindent 2 }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}