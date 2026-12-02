{{/*
Image Updater CRD Template
This template generates an ImageUpdater CRD for argocd-image-updater
when integration.argocdImageUpdater configuration is provided in values.

The image LIST is derived here, not handed in. A consuming GitOps repo used to
inject a single `images:` entry built from its own generator, which meant
exactly one image per app was tracked - the primary - and every sidecar, init
container and operator image in the chart was invisible to the updater and
quietly rotted (the Redis default in _redis.tpl was 33 releases behind before
anyone looked). The chart knows what images it runs; the consuming repo does
not. So the consumer only supplies `defaultTag` - the tag it names for this
app - plus the write-back configuration, and the list is built here from:

  1. .Values.image                                 the primary container image
  2. .Values.extraImages                            everything else the chart runs
  3. .Values.integration.argocdImageUpdater.images  verbatim escape hatch, for
                                                     anything the two rules
                                                     above cannot express

Every derived entry defaults to `updateStrategy: digest` with a helm write-back
target, which is the combination that makes a revert possible: the updater
follows the TAG and writes the resolved `<tag>@sha256:<digest>` back to
wherever the consuming repo's writeBackConfig points. The running image is
therefore always recorded in git, and going back to a known-good one is a
`git revert` rather than an archaeology session against a registry.

⚠️ `integration.argocdImageUpdater.enabled` defaults to `false` and MUST stay
that way in this chart's own values.yaml. This chart is published and consumed
by GitOps repos other than the one that wrote it - Argo CD Image Updater and
its write-back target are specific to one consumer's repository layout, so
enabling this by default would mean every other consumer inherits a live CR
pointed at write-back config that makes no sense for them. A consuming
ApplicationSet turns this on explicitly, the same way apps/local-
applicationset.yaml in github.com/t-v/sin does via helm.valuesObject.

⚠️ Emits NOTHING when the derived list is empty. An ImageUpdater with an empty
`images:` is worse than no ImageUpdater at all - it is a live CR that looks
configured and tracks nothing.
*/}}

{{- define "common.imageupdater" -}}
{{- $root := . }}
{{- $imageUpdater := (.Values.integration | default dict).argocdImageUpdater | default dict }}
{{- if $imageUpdater.enabled }}
{{- $defaultStrategy := $imageUpdater.defaultUpdateStrategy | default "digest" }}
{{- $entries := list }}

{{- /* 1. PRIMARY - .Values.image, written back to image.repository/image.tag.

       The tag is cleaned of any digest before it goes into imageName: the
       updater tracks a tag and resolves a digest, so handing it back the
       digest it resolved last time would freeze it there forever.

       `image.autoUpdate: false` opts one chart's primary out while leaving its
       secondary images tracked. It exists because the ApplicationSet forces
       `imageUpdater.enabled: true` on every local chart, so a chart whose
       primary must not move unattended (immich - one-way startup migrations)
       has no other way to say so from its own values. */}}
{{- $image := .Values.image | default dict }}
{{- $primaryAuto := true }}
{{- if hasKey $image "autoUpdate" }}
{{- $primaryAuto = $image.autoUpdate }}
{{- end }}
{{- if and $image.repository $primaryAuto }}
{{- $primaryTag := include "common.cleanTag" ($image.tag | default $imageUpdater.defaultTag | default "latest") }}
{{- $settings := dict "updateStrategy" ($image.updateStrategy | default $defaultStrategy) }}
{{- with $image.allowTags }}{{- $_ := set $settings "allowTags" . }}{{- end }}
{{- with $image.ignoreTags }}{{- $_ := set $settings "ignoreTags" . }}{{- end }}
{{- with $image.pullSecret }}{{- $_ := set $settings "pullSecret" . }}{{- end }}
{{- with $image.platforms }}{{- $_ := set $settings "platforms" . }}{{- end }}
{{- $entries = append $entries (dict
      "alias" ($imageUpdater.primaryAlias | default $root.Chart.Name)
      "imageName" (printf "%s:%s" $image.repository $primaryTag)
      "commonUpdateSettings" $settings
      "manifestTargets" (dict "helm" (dict "name" "image.repository" "tag" "image.tag"))) }}
{{- end }}

{{- /* 2. EXTRAS - .Values.extraImages, keyed by alias. The write-back target is
       the same values path the chart already reads through common.imageRef, so
       the digest lands exactly where the image is declared. */}}
{{- range $key, $extra := (.Values.extraImages | default dict) }}
{{- if kindIs "map" $extra }}
{{- $enabled := true }}
{{- if hasKey $extra "enabled" }}
{{- $enabled = $extra.enabled }}
{{- end }}
{{- if $enabled }}
{{- if not $extra.repository }}
{{- fail (printf "common.imageupdater: extraImages.%s has no repository" $key) }}
{{- end }}
{{- $extraTag := include "common.cleanTag" ($extra.tag | default "latest") }}
{{- $settings := dict "updateStrategy" ($extra.updateStrategy | default $defaultStrategy) }}
{{- with $extra.allowTags }}{{- $_ := set $settings "allowTags" . }}{{- end }}
{{- with $extra.ignoreTags }}{{- $_ := set $settings "ignoreTags" . }}{{- end }}
{{- with $extra.pullSecret }}{{- $_ := set $settings "pullSecret" . }}{{- end }}
{{- with $extra.platforms }}{{- $_ := set $settings "platforms" . }}{{- end }}
{{- /* Plain `=`, not `:=`. Inside a range, `:=` declares a NEW variable scoped
       to this iteration, so the accumulated list is discarded every pass and
       only the last image survives. */}}
{{- $entries = append $entries (dict
      "alias" ($extra.alias | default $key)
      "imageName" (printf "%s:%s" $extra.repository $extraTag)
      "commonUpdateSettings" $settings
      "manifestTargets" (dict "helm" (dict
         "name" (printf "extraImages.%s.repository" $key)
         "tag" (printf "extraImages.%s.tag" $key)))) }}
{{- end }}
{{- end }}
{{- end }}

{{- /* 3. ESCAPE HATCH - entries written out in full, appended verbatim. */}}
{{- range $imageUpdater.images | default list }}
{{- $entries = append $entries . }}
{{- end }}

{{- if $entries }}
apiVersion: argocd-image-updater.argoproj.io/v1alpha1
kind: ImageUpdater
metadata:
  name: {{ .Release.Name }}-image-updater
  namespace: argo-cd
  labels:
    app.kubernetes.io/name: {{ .Chart.Name }}
    app.kubernetes.io/instance: {{ .Release.Name }}
    app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
spec:
  # namespace: {{ $imageUpdater.targetNamespace | default "argocd" | quote }}
  
  {{- if $imageUpdater.writeBackConfig }}
  writeBackConfig:
    {{- with $imageUpdater.writeBackConfig }}
    method: {{ .method | quote }}
    {{- if .gitConfig }}
    gitConfig:
      {{- if .gitConfig.repository }}
      repository: {{ .gitConfig.repository | quote }}
      {{- end }}
      {{- if .gitConfig.branch }}
      branch: {{ .gitConfig.branch | quote }}
      {{- end }}
      {{- if .gitConfig.writeBackTarget }}
      writeBackTarget: {{ .gitConfig.writeBackTarget | quote }}
      {{- end }}
    {{- end }}
    {{- end }}
  {{- end }}
  
  applicationRefs:
    - namePattern: {{ $imageUpdater.applicationName | quote }}
      images:
        {{- range $entries }}
        - alias: {{ .alias | quote }}
          imageName: {{ .imageName | quote }}
          {{- if .commonUpdateSettings }}
          commonUpdateSettings:
            {{- if .commonUpdateSettings.updateStrategy }}
            updateStrategy: {{ .commonUpdateSettings.updateStrategy | quote }}
            {{- end }}
            {{- if .commonUpdateSettings.allowTags }}
            allowTags: {{ .commonUpdateSettings.allowTags | quote }}
            {{- end }}
            {{- if .commonUpdateSettings.ignoreTags }}
            ignoreTags:
              {{- range .commonUpdateSettings.ignoreTags }}
              - {{ . | quote }}
              {{- end }}
            {{- end }}
            {{- if .commonUpdateSettings.pullSecret }}
            pullSecret: {{ .commonUpdateSettings.pullSecret | quote }}
            {{- end }}
            {{- if .commonUpdateSettings.platforms }}
            platforms:
              {{- range .commonUpdateSettings.platforms }}
              - {{ . | quote }}
              {{- end }}
            {{- end }}
          {{- end }}
          {{- if .manifestTargets }}
          manifestTargets:
            {{- if .manifestTargets.helm }}
            helm:
              name: {{ .manifestTargets.helm.name | quote }}
              tag: {{ .manifestTargets.helm.tag | quote }}
            {{- end }}
            {{- if .manifestTargets.kustomize }}
            kustomize:
              name: {{ .manifestTargets.kustomize.name | quote }}
            {{- end }}
          {{- end }}
        {{- end }}
{{- end }}
{{- end }}
{{- end }}
