{{- /*
  common.securitypolicy - render an Envoy Gateway SecurityPolicy per entry in
  .Values.securityPolicies, wiring Authelia ExtAuthz in front of an HTTPRoute.

  Replaces the 20 near-identical extra-manifests/<app>/securitypolicy.yaml
  files this pattern used to mean - they differed only in which HTTPRoute they
  targeted, never in the ExtAuthz shape itself. See docs/SSO.md for the model
  (OIDC vs ExtAuthz vs neither) and the full header/path reasoning this
  defaults from.

  Usage:

    templates/securitypolicy.yaml   {{- include "common.securitypolicy" . }}

    # values.yaml
    securityPolicies:
      main:                      # targets the chart's own HTTPRoute by default
        enabled: true

  Keyed by HTTPROUTE NAME it targets, same idiom as common.servicemonitor
  keying by Service name: `securityPolicies.main` targets the HTTPRoute named
  `<fullname>`, the chart's own route. A split-routing app (floppy, ntfy,
  navidrome and the *arr apps all do this - see common.httproute's `routes:`
  support) names the OTHER route explicitly:

    securityPolicies:
      signup:
        targetRoute: '{{ include "common.fullname" . }}-signup'

  ⚠️ THIS DOES NOT SEAL ITS OWN ReferenceGrant. Every policy this renders
  crosses into namespace `authelia` to reach the Authelia Service, and Gateway
  API requires the REFERENT side to opt in - see
  extra-manifests/authelia/referencegrant.yaml for the full mechanics and the
  16-entries-per-object cap that has silently taken down four apps at once
  before. Adding a securityPolicies entry to a new namespace without adding
  that namespace to a ReferenceGrant in the SAME commit leaves the app
  Accepted=False and Envoy answering a bare HTTP 500 - it fails CLOSED, but it
  still fails. Nothing in this chart can add itself to a grant in another
  app's extra-manifests/, because ReferenceGrant.spec.from enumerates
  namespaces by name and that file is not this chart's to template.
*/ -}}
{{- define "common.securitypolicy" -}}
{{- $root := . -}}
{{- range $name, $p := .Values.securityPolicies }}
{{- if or (not (hasKey $p "enabled")) $p.enabled }}
{{- $fullName := include "common.fullname" $root -}}
{{- $defaultRoute := $fullName -}}
{{- if ne $name "main" -}}
{{- $defaultRoute = printf "%s-%s" $fullName $name -}}
{{- end -}}
{{- $targetRoute := $p.targetRoute | default $defaultRoute -}}
---
apiVersion: gateway.envoyproxy.io/v1alpha1
kind: SecurityPolicy
metadata:
  name: {{ $fullName }}{{ if ne $name "main" }}-{{ $name }}{{ end }}-authelia
  namespace: {{ $p.namespace | default $root.Release.Namespace }}
  {{- with $p.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  targetRefs:
    - group: gateway.networking.k8s.io
      kind: HTTPRoute
      name: {{ $targetRoute }}

  extAuth:
    # Fail closed by default - every existing policy this replaces set this,
    # because none of the apps it fronted had a fallback authentication of
    # their own. A chart that genuinely wants fail-open (there is no precedent
    # for this today) can override it explicitly.
    failOpen: {{ $p.failOpen | default false }}
    timeout: {{ $p.timeout | default "10s" | quote }}

    # Envoy forwards only Host, Method, Path, Content-Length and Authorization
    # to an HTTP ext-auth service by default. Everything else has to be
    # listed - see docs/SSO.md for what each of these does and how silently it
    # fails when omitted. `cookie` in particular: without it every request
    # looks anonymous and the user is redirected to login forever.
    headersToExtAuth:
      {{- with $p.headersToExtAuth }}
      {{- toYaml . | nindent 6 }}
      {{- else }}
      - accept
      - cookie
      - proxy-authorization
      - x-forwarded-proto
      - x-forwarded-for
      - x-forwarded-host
      {{- end }}

    http:
      {{- $authelia := $p.authelia | default dict }}
      backendRefs:
        - group: ""
          kind: Service
          name: {{ $authelia.service | default "authelia" }}
          namespace: {{ $authelia.namespace | default "authelia" }}
          port: {{ $authelia.port | default 80 }}

      # Envoy APPENDS the original request path to this value, which is how
      # Authelia's ExtAuthz implementation learns what was asked for. Never
      # swap this for pathOverride, which REPLACES the path instead of
      # extending it and makes every request look like a request for the
      # endpoint root.
      path: {{ $p.path | default "/api/authz/ext-authz/" }}

      # Identity headers Authelia returns on success. Most apps this fronts
      # ignore them - they have no header-based trust of their own - but they
      # cost nothing to pass through and are what Navidrome-style integrations
      # consume instead of prompting again.
      headersToBackend:
        {{- with $p.headersToBackend }}
        {{- toYaml . | nindent 8 }}
        {{- else }}
        - Remote-User
        - Remote-Name
        - Remote-Email
        - Remote-Groups
        {{- end }}
{{- end }}
{{- end }}
{{- end }}
