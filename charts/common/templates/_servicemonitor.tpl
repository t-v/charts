{{- /*
  common.servicemonitor - render a Prometheus Operator ServiceMonitor per entry
  in .Values.serviceMonitors.

  Keyed by SERVICE NAME, mirroring .Values.services, so `serviceMonitors.main`
  scrapes `services.main`. A chart that exposes app traffic and metrics on two
  different Services can therefore monitor either or both without the values
  file having to restate any of the naming.

  Usage:

    templates/servicemonitor.yaml   {{- include "common.servicemonitor" . }}

    # values.yaml
    serviceMonitors:
      main:
        enabled: true
        port: http          # optional, defaults to the service's first port
        path: /metrics

  This helper exists because ServiceMonitors fail SILENTLY in three separate
  ways, and all three are invisible in `kubectl get servicemonitor` - the object
  is created, reads back exactly as written, and is simply never scraped. Two of
  them are checked below and turned into render-time errors; the third is
  defaulted correctly so it cannot be forgotten:

    1. Wrong `release` label      -> defaulted, see $labels below
    2. Service key does not exist -> fail
    3. Port name does not exist   -> fail

  ⚠️ Every Service a chart renders carries the SAME common.selectorLabels -
  common.service does not add a per-service distinguishing label. A selector
  built only from those labels therefore matches ALL of this chart's Services,
  and Prometheus will scrape the named port on each one that has it. For a
  single-Service chart (nearly all of them here) that is exactly right. For a
  chart with several Services that share a port name, set `selectorLabels` and
  a matching `services.<name>.labels` to tell them apart.
*/ -}}
{{- define "common.servicemonitor" -}}
{{- $root := . -}}
{{- range $name, $m := .Values.serviceMonitors }}
{{- if or (not (hasKey $m "enabled")) $m.enabled }}

{{- /* Which Service to scrape. Defaults to the key, which is the whole point
       of keying this map by service name. */}}
{{- $svcKey := $m.service | default $name -}}
{{- $svc := get ($root.Values.services | default dict) $svcKey -}}
{{- if not $svc }}
{{- fail (printf "serviceMonitors.%s targets services.%s, which is not defined. Known services: %s" $name $svcKey (keys ($root.Values.services | default dict) | sortAlpha | join ", ")) }}
{{- end }}

{{- /* Resolve and CHECK the port name. A ServiceMonitor naming a port the
       Service does not expose is the most common way to end up with a monitor
       that looks perfect and scrapes nothing. */}}
{{- $portNames := list -}}
{{- range $svc.ports }}{{ $portNames = append $portNames .name }}{{ end -}}
{{- $port := $m.port | default (first $portNames) -}}
{{- if not (has $port $portNames) }}
{{- fail (printf "serviceMonitors.%s wants port %q but services.%s exposes: %s" $name $port $svcKey ($portNames | join ", ")) }}
{{- end }}

{{- /* ⚠️ The release label is NOT decoration. This cluster's Prometheus is
       deployed with
         serviceMonitorSelector: {matchLabels: {release: kube-prometheus-stack}}
       so a ServiceMonitor without it is created successfully and never
       scraped. Defaulted here so no chart has to remember it; an explicit
       additionalLabels.release still wins. */}}
{{- $labels := merge (deepCopy ($m.additionalLabels | default dict)) (dict "release" ($root.Values.prometheusRelease | default "kube-prometheus-stack")) -}}
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: {{ include "common.fullname" $root }}{{ if ne $name "main" }}-{{ $name }}{{ end }}
  {{- /* Defaults to the chart's own namespace on purpose. The Prometheus here
         watches every namespace (serviceMonitorNamespaceSelector: {}), so
         writing into `monitoring` would buy nothing and would leave an orphan
         behind in another Application's namespace when this chart is removed. */}}
  namespace: {{ $m.namespace | default $root.Release.Namespace }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
    {{- toYaml $labels | nindent 4 }}
  {{- with $m.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  namespaceSelector:
    matchNames:
      - {{ $root.Release.Namespace }}
  selector:
    matchLabels:
      {{- include "common.selectorLabels" $root | nindent 6 }}
      {{- with $m.selectorLabels }}
      {{- toYaml . | nindent 6 }}
      {{- end }}
  endpoints:
    - port: {{ $port }}
      path: {{ $m.path | default "/metrics" }}
      interval: {{ $m.interval | default "60s" }}
      scrapeTimeout: {{ $m.scrapeTimeout | default "10s" }}
      {{- with $m.scheme }}
      scheme: {{ . }}
      {{- end }}
      {{- if $m.honorLabels }}
      honorLabels: true
      {{- end }}
      {{- with $m.tlsConfig }}
      tlsConfig:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $m.bearerTokenSecret }}
      bearerTokenSecret:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $m.basicAuth }}
      basicAuth:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $m.relabelings }}
      relabelings:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $m.metricRelabelings }}
      metricRelabelings:
        {{- toYaml . | nindent 8 }}
      {{- end }}
{{- end }}
{{- end }}
{{- end }}
