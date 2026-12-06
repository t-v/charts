{{/*
Wait-for-dependency initContainers.

Apps that talk to a database on startup do not politely retry - most exit, and
Kubernetes restarts them with exponential backoff: 10s, 20s, 40s, 80s, 160s,
then capped at 5 minutes. After a cold boot the database is usually 1-3 minutes
behind the app, so the app burns several restarts and can then sit in a 5-minute
backoff long after its database became available. Measured on one real recovery:
immich 6 restarts, autobrr 5, suwayomi 5, jellystat 4.

A tiny initContainer that blocks until the port answers removes all of it. The
pod simply waits in Init, then starts once and stays up.

Waits are derived automatically from what the chart already declares - enabling
`postgres` or `redis` is enough, nothing else to configure:

  postgres:
    enabled: true          # -> waits for <fullname>-db-rw:5432
  redis:
    enabled: true          # -> waits for <fullname>-redis:6379

Anything else (a database defined in extra-manifests/, or a service in another
namespace) is listed explicitly:

  dependencies:
    - name: db             # optional, defaults to host
      host: autobrr-db-rw
      port: 5432

Set `dependencies: []` and leave postgres/redis disabled to opt out entirely.

The wait image comes from `extraImages.dependencyWait`, so each chart that
renders a wait declares it and Flux image automation digest-pins it there:

  extraImages:
    dependencyWait:
      repository: mirror.gcr.io/library/busybox
      tag: "1.37"

Unlike `extraImages.redis` this one keeps a library default (busybox:1.37), so
enabling postgres on a new chart still renders. Declaring it is what makes it
TRACKED - the default is only a floor, and it is the thing that went stale
here before.

⚠️ These MUST fail open. `timeoutSeconds` bounds the wait and the container then
exits 0 regardless, so a dependency that never arrives delays the app rather
than replacing one crashloop with a permanent Init hang - which is strictly
harder to diagnose. The app's own restart behaviour remains the backstop.
*/}}
{{- define "common.dependencyWaits" -}}
{{- $waits := list -}}

{{- /* CloudNativePG: the operator publishes <cluster>-rw, and common.postgres
       names the cluster <fullname>-db. Always the read-WRITE service - the -ro
       and -r endpoints exist before the primary is promoted, so waiting on
       those returns early and defeats the point. */ -}}
{{- $pg := .Values.postgres | default dict -}}
{{- if $pg.enabled -}}
{{- $waits = append $waits (dict
      "name" "postgres"
      "host" (printf "%s-db-rw" (include "common.fullname" .))
      "port" 5432) -}}
{{- end -}}

{{- /* Redis, as created by common.redis. */ -}}
{{- $redis := .Values.redis | default dict -}}
{{- if $redis.enabled -}}
{{- $waits = append $waits (dict
      "name" "redis"
      "host" (printf "%s-redis" (include "common.fullname" .))
      "port" 6379) -}}
{{- end -}}

{{- range .Values.dependencies | default list -}}
{{- $waits = append $waits . -}}
{{- end -}}

{{- $timeout := .Values.dependencyTimeoutSeconds | default 300 -}}

{{- /* `dependencyWaitImage` stays as a blunt override. Resolved OUTSIDE the
       range so the lookup happens once, and with an if/else rather than
       `| default (include ...)` because Go templates evaluate both arguments
       of `default` regardless of which one wins. */ -}}
{{- $waitImage := .Values.dependencyWaitImage -}}
{{- if not $waitImage -}}
{{- /* The default carries a DIGEST as well as a tag. Without it an app that
       never declares extraImages.dependencyWait runs an unpinned busybox,
       which is most of them - the wait container is injected automatically.
       `defaultDigest` is only a fallback: an app that declares the entry
       itself supplies its own, and Flux maintains that one. */ -}}
{{- $waitImage = include "common.imageRef" (dict "ctx" . "key" "dependencyWait" "defaultRepository" "mirror.gcr.io/library/busybox" "defaultTag" "1.37" "defaultDigest" "sha256:a7dbc319b1438115a207e11930dc4bb3e643dcb3ec0bdd694bb36cd8fad289ec") -}}
{{- end -}}

{{- range $w := $waits }}
- name: wait-for-{{ $w.name | default $w.host }}
  image: {{ $waitImage }}
  command:
    - sh
    - -c
    - |
      end=$(( $(date +%s) + {{ $timeout }} ))
      until nc -z {{ $w.host }} {{ $w.port }} 2>/dev/null; do
        if [ "$(date +%s)" -ge "$end" ]; then
          echo "timed out waiting for {{ $w.host }}:{{ $w.port }} after {{ $timeout }}s - starting anyway"
          exit 0
        fi
        sleep 2
      done
      echo "{{ $w.host }}:{{ $w.port }} is up"
  resources:
    requests:
      cpu: 10m
      memory: 16Mi
    limits:
      memory: 32Mi
  securityContext:
    runAsNonRoot: true
    runAsUser: 65534
    readOnlyRootFilesystem: true
    allowPrivilegeEscalation: false
    capabilities:
      drop:
        - ALL
{{- end }}
{{- end }}
