{{/*
Gateway API HTTPRoute.

DUAL-DOMAIN HOSTNAMES
---------------------
Every service here answers on TWO names - the primary `primary.example.com` one and
the legacy `legacy.example.com` one - so a route carries both:

  ingress:
    hosts:
      - host: myapp.primary.example.com
        aliases:
          - myapp.legacy.example.com
        paths:
          - path: /
            pathType: Prefix

⚠️ `aliases` exists instead of simply listing a second `- host:` entry because
`rules` in Gateway API are NOT per-hostname: they apply to every hostname on
the route. A second host entry with the same paths therefore emits a DUPLICATE
rule - the same match and the same backendRef twice - which is wasted xDS at
best and ambiguous precedence at worst. Aliases add the name to `hostnames`
and nothing else, which is exactly what is wanted.

⚠️ ORDER MATTERS, TWICE, and neither reason is routing. Homepage's Gateway API
discovery builds each tile's link out of the FIRST hostname and the FIRST rule:

    https://<spec.hostnames[0]><spec.rules[0].matches[0].path.value>

so both lists are read positionally by something outside this chart.

 1. `host:` must be the primary `primary.example.com` name and the legacy name an
    alias, not the reverse.
 2. The catch-all `/` must be the FIRST entry in `paths:`. A more specific
    path listed first - e.g. an `/api/...` route carrying its own timeout -
    becomes rules[0] and every tile then links to that API endpoint instead of
    the UI, not the application itself. Verified against real output: this
    ordering mistake produced broken tiles on several charts before the rule
    above was written down.

Routing itself is indifferent to both: Gateway API selects a rule by match
SPECIFICITY (longest prefix wins), so reordering `paths` never changes which
backend serves a request.

Both names are served by the SAME gateway listener, which carries a
certificate for each domain and selects between them by SNI. That is why there
is no `sectionName` to think about here. See
extra-manifests/envoy-gateway/gateway.yaml.
*/}}
{{- define "common.httproute" -}}
{{- if .Values.ingress.enabled -}}
{{- $fullName := include "common.fullname" . -}}
{{- $serviceName := .Values.ingress.service | default "main" -}}
{{- if hasKey .Values.services $serviceName -}}
{{- $service := index .Values.services $serviceName -}}
{{- if $service.ports -}}
{{- $svcPort := $service.ports | first -}}
{{- $parentRefs := .Values.ingress.parentRefs | default (list (dict "name" "eg" "namespace" "envoy-gateway-system" "sectionName" "https")) -}}
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: {{ $fullName }}
  labels:
    {{- include "common.labels" . | nindent 4 }}
  {{- with .Values.ingress.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  parentRefs:
    {{- toYaml $parentRefs | nindent 4 }}
  hostnames:
    {{- range .Values.ingress.hosts }}
    - {{ .host | quote }}
    {{- range .aliases }}
    - {{ . | quote }}
    {{- end }}
    {{- end }}
  rules:
    {{- range .Values.ingress.hosts }}
    {{- range .paths }}
    - matches:
        - path:
            type: PathPrefix
            value: {{ .path }}
      backendRefs:
        - name: {{ $fullName }}{{- if ne $serviceName "main" }}-{{ $serviceName }}{{- end }}
          port: {{ .port | default $svcPort.port }}
      {{- $timeouts := .timeouts | default $.Values.ingress.timeouts }}
      {{- with $timeouts }}
      timeouts:
        {{- toYaml . | nindent 8 }}
      {{- end }}
    {{- end }}
    {{- end }}
{{- end }}
{{- end }}
{{- end }}
{{- end }}

{{- /*
Additional named HTTPRoutes alongside the chart's own, for the "split
routing" pattern: an app that needs one path guarded by an auth proxy
(SecurityPolicy ExtAuthz) and another path - a machine/API endpoint, or a path
with its own authentication - that must stay OUTSIDE it, or a signup/public
form that must be gated while the rest of the app is not.

WHY A SEPARATE HTTPRoute AT ALL, rather than another rule on the chart's own
route: a SecurityPolicy (see common.securitypolicy) attaches to a whole
HTTPRoute object - targetRefs names a route, never a rule inside one - so a
guarded and an unguarded half sharing a hostname have no way to exist on the
same object. Gateway API resolves the overlap by match SPECIFICITY (longest
path prefix wins), not by which Application synced first or which object
listed its rule first.

Usage - in the chart's values.yaml:

  ingress:
    hosts: [...]            # the chart's own route, as above
    routes:
      api:                  # -> HTTPRoute named <fullname>-api
        hosts:
          - host: myapp.primary.example.com
            aliases:
              - myapp.legacy.example.com
            paths:
              - path: /api/v3/manualimport
                timeouts:
                  request: 0s
              - path: /api
              - path: /feed
              - path: /ping
              - path: /signalr

and one line in templates/ingress.yaml, alongside the existing include:

  {{- include "common.httproute" . }}
  {{- include "common.httprouteExtra" . }}

Each entry takes the SAME per-host shape as `ingress.hosts` above (host,
aliases, paths, each path's port/timeouts), plus one more that the main route
has no use for:

  filters: a list, rendered verbatim under the rule's `filters:` key. Used by
    navidrome-subsonic to STRIP Authelia's Remote-* headers on the one route
    that has no SecurityPolicy in front of it - without that, a client could
    set Remote-User itself and be trusted as whoever it claims.

The route name is the map key, so `securityPolicies.<name>.targetRoute` in
common.securitypolicy and `ingress.routes.<name>` always agree without either
side restating the other's name.
*/ -}}
{{- define "common.httprouteExtra" -}}
{{- $root := . -}}
{{- $fullName := include "common.fullname" . -}}
{{- $serviceName := .Values.ingress.service | default "main" -}}
{{- range $name, $route := (.Values.ingress.routes | default dict) }}
{{- if or (not (hasKey $route "enabled")) $route.enabled }}
{{- $svcKey := $route.service | default $serviceName -}}
{{- if not (hasKey $root.Values.services $svcKey) }}
{{- fail (printf "ingress.routes.%s targets services.%s, which is not defined" $name $svcKey) }}
{{- end }}
{{- $service := index $root.Values.services $svcKey -}}
{{- if not $service.ports }}
{{- fail (printf "ingress.routes.%s: services.%s has no ports" $name $svcKey) }}
{{- end }}
{{- $svcPort := $service.ports | first -}}
{{- $parentRefs := $route.parentRefs | default $root.Values.ingress.parentRefs | default (list (dict "name" "eg" "namespace" "envoy-gateway-system" "sectionName" "https")) -}}
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: {{ $fullName }}-{{ $name }}
  labels:
    {{- include "common.labels" $root | nindent 4 }}
  {{- with $route.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  parentRefs:
    {{- toYaml $parentRefs | nindent 4 }}
  hostnames:
    {{- range $route.hosts }}
    - {{ .host | quote }}
    {{- range .aliases }}
    - {{ . | quote }}
    {{- end }}
    {{- end }}
  rules:
    {{- range $route.hosts }}
    {{- range .paths }}
    - matches:
        - path:
            type: PathPrefix
            value: {{ .path }}
      {{- with .filters }}
      filters:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      backendRefs:
        - group: ""
          kind: Service
          name: {{ $fullName }}{{- if ne $svcKey "main" }}-{{ $svcKey }}{{- end }}
          port: {{ .port | default $svcPort.port }}
      {{- $timeouts := .timeouts | default $route.timeouts }}
      {{- with $timeouts }}
      timeouts:
        {{- toYaml . | nindent 8 }}
      {{- end }}
    {{- end }}
    {{- end }}
{{- end }}
{{- end }}
{{- end }}
