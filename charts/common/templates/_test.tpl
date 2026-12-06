{{/*
Generate a test for checking service ports when ingress is enabled
*/}}
{{- define "common.test" -}}
{{- if .Values.ingress.enabled -}}
{{- $serviceName := .Values.ingress.service | default "main" -}}
{{- $servicePort := 80 -}}
{{- if hasKey .Values.services $serviceName -}}
  {{- with (index .Values.services $serviceName) -}}
    {{- range .ports -}}
      {{- $servicePort = .port -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
apiVersion: v1
kind: Pod
metadata:
  name: "{{ include "common.fullname" . }}-test-connection"
  {{- /*
    Deliberately NOT `common.labels`, for the reason spelled out at length in
    _redis.tpl: that helper includes `common.selectorLabels`, and the app's own
    Service selects on exactly those two labels. A bare Pod carrying them joins
    the Service as an endpoint, and requests start landing on a container whose
    only job is to run one wget and exit.

    It is a `helm.sh/hook: test` Pod, so Argo CD never applies it and this has
    never actually bitten - but `helm test` against a live release would have
    done it, and the same mistake in _bootstrap.tpl was real.
  */}}
  labels:
    helm.sh/chart: {{ include "common.chart" . }}
    app.kubernetes.io/name: {{ include "common.fullname" . }}-test-connection
    app.kubernetes.io/instance: {{ .Release.Name }}
    app.kubernetes.io/component: test
    app.kubernetes.io/managed-by: {{ .Release.Service }}
  annotations:
    "helm.sh/hook": test
spec:
  containers:
    - name: wget
      {{- /* Was a bare `busybox`, i.e. a floating :latest that nothing tracked
             and nothing recorded. Resolved through extraImages like every
             other image, but with a default so no chart has to declare one for
             a hook Argo never applies - add `extraImages.test` to a chart to
             pin or track it there. */}}
      image: {{ include "common.imageRef" (dict "ctx" . "key" "test" "defaultRepository" "mirror.gcr.io/library/busybox" "defaultTag" "1.37" "defaultDigest" "sha256:a7dbc319b1438115a207e11930dc4bb3e643dcb3ec0bdd694bb36cd8fad289ec") | quote }}
      command: ['wget']
      args:
        - '--spider'  # Only check HTTP response, don't download content
        - '--timeout=1'  # Fail fast if service is not responding
        - '{{ include "common.fullname" . }}:{{ $servicePort }}/health'
  restartPolicy: Never
{{- end -}}
{{- end -}}
