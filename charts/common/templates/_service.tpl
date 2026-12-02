{{- define "common.service" -}}
{{- $root := . -}}
{{- range $serviceName, $serviceValues := .Values.services }}
{{- if and (not (and $.Values.unifiedService $.Values.unifiedService.enabled)) (or (not (hasKey $serviceValues "enabled")) $serviceValues.enabled) }}
---
apiVersion: v1
kind: Service
metadata:
  name: {{ include "common.fullname" $root }}{{ if ne $serviceName "main" }}-{{ $serviceName }}{{ end }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    {{- with $serviceValues.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  {{- with $serviceValues.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  type: {{ $serviceValues.type | default "ClusterIP" }}
  {{- if and (eq $serviceValues.type "LoadBalancer") }}
  # Enable single-stack support
  ipFamilyPolicy: SingleStack
  ipFamilies:
    - IPv4
  {{- with $serviceValues.loadBalancerIP }}
  loadBalancerIP: {{ . | quote }}
  {{- end }}
  {{- with $serviceValues.clusterIP }}
  clusterIP: {{ . | quote }}
  {{- end }}
  {{- end }}
  {{- with $serviceValues.externalTrafficPolicy }}
  externalTrafficPolicy: {{ . }}
  {{- end }}
  {{- with $serviceValues.loadBalancerSourceRanges }}
  loadBalancerSourceRanges:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with $serviceValues.externalIPs }}
  externalIPs:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  ports:
    {{- range $serviceValues.ports }}
    - port: {{ .port }}
      targetPort: {{ .targetPort | default .port }}
      protocol: {{ .protocol | default "TCP" }}
      name: {{ .name }}
      {{- if (and (eq $serviceValues.type "NodePort") .nodePort) }}
      nodePort: {{ .nodePort }}
      {{- end }}
    {{- end }}
  selector:
    {{- include "common.selectorLabels" $root | nindent 4 }}
{{- end }}
{{- end }}
{{- end }}
