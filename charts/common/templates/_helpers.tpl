{{/*
Expand the name of the chart.
*/}}
{{- define "common.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "common.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "common.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "common.labels" -}}
helm.sh/chart: {{ include "common.chart" . }}
{{ include "common.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- with .Values.additionalLabels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
Common annotations
*/}}
{{- define "common.annotations" -}}
{{- with .Values.additionalAnnotations }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "common.selectorLabels" -}}
app.kubernetes.io/name: {{ include "common.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "common.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "common.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
`common.ingress.apiVersion` and `common.ingress.pathType` were removed with
_ingress.tpl. There is no ingress controller in this cluster - `ingress:` in a
values file renders a Gateway API HTTPRoute via common.httproute.
*/}}

{{/*
Strip the digest from a tag.

Argo CD Image Updater writes `<tag>@sha256:<digest>` back into values.yaml, so
`image.tag` is usually NOT a bare tag. That is deliberate - the digest is the
only thing that makes a rollback to an exact image possible - but the ImageUpdater
CR's own `imageName` must carry the TAG it is tracking, not the digest it last
resolved. Feeding the digest back in pins the tracker to the image it already
found and it never updates again.

  v1.2.3@sha256:abc...  ->  v1.2.3
  latest                ->  latest
*/}}
{{- define "common.cleanTag" -}}
{{- $t := . | toString -}}
{{- if contains "@" $t }}{{ first (splitList "@" $t) }}{{ else }}{{ $t }}{{ end -}}
{{- end -}}

{{/*
Resolve one entry of `.Values.extraImages` to a full `repository:tag` string.

Every image a chart runs that is NOT `image.repository` - sidecars, init
containers, the Redis the operator starts, the bootstrap job's kubectl - used to
be a literal buried in a template or a values file. Nothing tracked them, so
they went stale silently: the Redis default in _redis.tpl was 33 releases behind
before anyone looked.

`extraImages` makes them first-class values, which gives two things at once:
the version is declared in the chart that runs it, and common.imageupdater can
derive an ImageUpdater entry for it with a helm write-back target - so the
digest lands back in git next to the tag, and a bad image can be reverted by
reverting a commit.

  # values.yaml
  extraImages:
    redis:
      repository: quay.io/opstree/redis
      tag: "v7.0.15"

  # template, or any values string that is rendered through tpl
  {{ include "common.imageRef" (dict "ctx" $ "key" "redis") }}

The DIGEST IS KEPT here, unlike common.cleanTag above: this is what actually
runs, and running the exact bytes git records is the entire point.

A digest may be written either way round:

  extraImages:
    redis:
      repository: quay.io/opstree/redis
      tag: v7.0.5
      digest: sha256:...        # preferred - Flux maintains this field

or inline in `tag` as `v7.0.5@sha256:...`, which is what Argo CD Image
Updater wrote. Both render identically. The separate field is preferred
because Flux image-automation writes tag and digest through different
setters, and its tag setter emits a BARE tag - an inline digest would be
dropped on the first automated update.

`defaultRepository` / `defaultTag` are a fallback for library templates that
must keep rendering for a chart which has not declared the entry yet:

  {{ include "common.imageRef" (dict "ctx" $ "key" "dependencyWait"
       "defaultRepository" "mirror.gcr.io/library/busybox" "defaultTag" "1.37") }}

With no default and no values entry this FAILS the render on purpose. A missing
image is a mistake worth seeing at `helm lint` time rather than as an
ImagePullBackOff.
*/}}
{{- define "common.imageRef" -}}
{{- $ctx := .ctx | default . -}}
{{- $key := .key -}}
{{- $entry := get ($ctx.Values.extraImages | default dict) $key -}}
{{- if not (kindIs "map" $entry) -}}
{{- $entry = dict -}}
{{- end -}}
{{- $repository := $entry.repository | default .defaultRepository -}}
{{- if not $repository -}}
{{- fail (printf "common.imageRef: no repository for image %q - set extraImages.%s.repository in the chart's values.yaml, or pass defaultRepository" $key $key) -}}
{{- end -}}
{{- $tag := $entry.tag | default .defaultTag | default "latest" -}}
{{- /* A defaultDigest belongs to the defaultRepository and defaultTag it was
       written for. Applying it to an entry that overrode either would paste
       one image's digest onto another's name and render something that can
       never be pulled - verified: overriding only the repository produced
       alpine:3.22@<busybox digest>. So the fallback applies ONLY when the
       caller took both defaults. */ -}}
{{- $digest := $entry.digest | default "" -}}
{{- if and (not $digest) (not $entry.repository) (not $entry.tag) -}}
{{- $digest = .defaultDigest | default "" -}}
{{- end -}}
{{- if $digest -}}
{{- printf "%s:%s@%s" $repository ($tag | toString) ($digest | toString) -}}
{{- else -}}
{{- printf "%s:%s" $repository ($tag | toString) -}}
{{- end -}}
{{- end -}}

{{/*
Pod affinity, with a cluster-wide default that keeps workload OFF the control
plane.

The default is written as a NEGATIVE match on the control-plane role rather
than a positive match on a worker hostname or label:

  node-role.kubernetes.io/control-plane  DoesNotExist

so a node joined tomorrow is preferred automatically by virtue of not being a
control-plane node. Nothing here enumerates nodes, and adding a worker needs no
change to any chart.

⚠️ `preferred`, never `required`. A control-plane node can carry far more RAM
than a worker (or vice versa) in a small, asymmetric homelab-style cluster, so
a hard rule would leave pods Pending the moment the workers filled up - the
scheduler could not fall back. Soft means "score the workers higher", and
placement still succeeds on the control plane when that is the only node that
fits.

This is a SCORING nudge, not isolation. It does not stop a pod landing on the
control plane, and it does not move pods that are already running - affinity is
IgnoredDuringExecution, so existing pods are only re-placed when something else
reschedules them. Pods created by operators (CNPG, the Redis operator) and by
remote charts never pass through this template at all.

A chart that sets its own `affinity:` REPLACES this wholesale - that is the
escape hatch for anything that must sit on a specific node.

⚠️ THE 100-WEIGHT BASELINE TERM IS LOAD-BEARING. DO NOT "SIMPLIFY" IT AWAY.
It matches EVERY node (kubernetes.io/hostname exists everywhere), so it looks
redundant - it scores nothing on its own. It is the only reason the control
plane is reachable at all, and it is what makes the other weight mean anything.

NodeAffinity normalises its scores across nodes before use. DefaultNormalizeScore
does `score = 100 * score / maxCount`, so the best node is always rescaled to
exactly 100 and the rest in proportion. With ONE term the matching node gets 100
and the control plane gets 0 *whatever weight is written next to it* - 10 and 0
normalise straight back to 100 and 0. The weight of a single term is decorative.

That is measured, not theoretical. A single-term affinity in an asymmetric
two-node cluster (one large control-plane node, one small worker) was observed
to drive the small worker to dangerously high memory utilisation while the
large control-plane node sat nearly idle, ending in a disk-pressure eviction
storm that took stateful workloads down mid-operation. The documented "scoring
nudge" was absolute.

With the baseline pinned at 100, the control plane scores

    100 * 100 / (affinityWorkerWeight + 100)

so the SMALLER affinityWorkerWeight is, the more competitive the control plane
becomes. That is the opposite of the intuitive reading, which is exactly why it
is spelled out here.

⚠️ The knob is the worker weight, NOT the baseline, because the API caps weight
at 1-100 (`must be in the range 1-100`). There is no room to raise the baseline
above 100, so the only way to close the gap is to lower the worker term.

Reference points, with the default scheduler weights (NodeAffinity 2,
NodeResourcesFit 1, BalancedAllocation 1, ImageLocality 1):

  100 -> control plane scores 50, i.e. 100 points of node-affinity to overcome.
         MEASURED INSUFFICIENT in practice: least-allocated alone was not
         enough to outweigh ImageLocality favouring the worker that already has
         every image cached, so the worker kept winning and a rebalance
         attempt went backwards.
   20 -> control plane scores 83, ~33 points to overcome. Default.
    0 -> term omitted entirely, no preference at all, pure resource scheduling.

⚠️ Changing this moves NOTHING by itself. IgnoredDuringExecution means running
pods stay where they are; the balance only shifts as pods are recreated. In
this repo that recreation is itself triggered by editing this template, because
it changes every pod spec - expect a cluster-wide rolling restart, and plan
around any scheduled maintenance jobs that would rather not have their backing
services restart mid-run.
*/}}
{{- define "common.affinity" -}}
{{- $v := .values | default .Values -}}
{{- with $v.affinity }}
{{- toYaml . }}
{{- else }}
{{- /* ⚠️ NOT `| default 20` - 0 is meaningful (it drops the preference
       entirely) and Helm's `default` fires on 0, so the one setting someone
       would reach for to turn this off would silently render as 20. Same trap
       as replicaCount: 0 rendering replicas: 1. */ -}}
{{- $worker := 20 }}
{{- if hasKey $v "affinityWorkerWeight" }}{{ $worker = $v.affinityWorkerWeight }}{{ end }}
{{- if or (lt (int $worker) 0) (gt (int $worker) 100) }}
{{- fail (printf "affinityWorkerWeight must be 0-100, got %v - the Kubernetes API rejects anything outside 1-100 and 0 means 'no preference'" $worker) }}
{{- end }}
nodeAffinity:
  preferredDuringSchedulingIgnoredDuringExecution:
{{- if gt (int $worker) 0 }}
  - weight: {{ $worker }}
    preference:
      matchExpressions:
      - key: node-role.kubernetes.io/control-plane
        operator: DoesNotExist
{{- end }}
  # Matches every node on purpose - see the normalisation note above.
  - weight: 100
    preference:
      matchExpressions:
      - key: kubernetes.io/hostname
        operator: Exists
{{- end }}
{{- end -}}
