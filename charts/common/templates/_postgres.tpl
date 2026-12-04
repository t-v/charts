{{/*
CloudNativePG Cluster.

Replaces the hand-written extra-manifests/<app>/postgres.yaml files, which were
five near-identical copies differing only in name, database and size. Those also
had to live in a DIFFERENT Argo Application to the app that used them, so the
database and its consumer could sync independently and in either order.

Usage - in the chart's values.yaml:

  postgres:
    enabled: true
    size: 2Gi

and one line in templates/postgres.yaml:

  {{- include "common.postgres" . }}

The Cluster is named `<fullname>-db`, and CloudNativePG then generates a Secret
called `<fullname>-db-app` holding host/port/dbname/username/password. Consume
it with `common.postgresEnv` rather than hardcoding those keys.
*/}}
{{- define "common.postgres" -}}
{{- $cfg := .Values.postgres | default dict -}}
{{- if $cfg.enabled -}}
{{- $name := printf "%s-db" (include "common.fullname" .) -}}
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: {{ $name }}
  labels:
    {{- include "common.labels" . | nindent 4 }}
  {{- with $cfg.annotations }}
  annotations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
spec:
  instances: {{ $cfg.instances | default 1 }}
  {{- /* tpl'd so the operand image can be declared alongside every other image
         the chart runs:

           imageName: '{{ include "common.imageRef" (dict "ctx" $ "key" "postgres") }}'

         A CNPG operand with a non-default image (immich's VectorChord build)
         is otherwise a literal nothing tracks, which is how it ended up the
         stalest image in the repo. Plain strings are unaffected. */}}
  {{- with $cfg.imageName }}
  imageName: {{ tpl . $ }}
  {{- end }}
  {{- /*
    imageCatalogRef pins the operand image by *major version* instead of by
    tag. CloudNativePG refuses to start if the image's actual major does not
    match, which catches an accidental major-version jump at apply time rather
    than after the data directory has already been touched.

    Needed for databases that require a non-default image - TimescaleDB, for
    example, ships its extension and the barman-cloud binaries that in-tree
    backup depends on. Use `catalog.enabled` in values to render the catalog
    alongside the Cluster.
  */}}
  {{- with $cfg.imageCatalogRef }}
  imageCatalogRef:
    apiGroup: postgresql.cnpg.io
    kind: {{ .kind | default "ImageCatalog" }}
    name: {{ required "postgres.imageCatalogRef.name is required" .name }}
    major: {{ required "postgres.imageCatalogRef.major is required" .major }}
  {{- end }}

  storage:
    size: {{ $cfg.size | default "1Gi" }}
    {{- with $cfg.storageClass }}
    storageClass: {{ . }}
    {{- end }}

  # Disables CloudNativePG's own CA/server certificate generation. Nothing here
  # connects over TLS - traffic stays inside the cluster network - and leaving
  # it on means a cert that silently expires and takes the database with it.
  certificates:
    clientCASecret: ""
    serverCASecret: ""

  bootstrap:
    initdb:
      # Defaults to the chart name, which is almost always what is wanted and
      # keeps these blocks down to `enabled: true` in most charts.
      database: {{ $cfg.database | default (include "common.fullname" .) }}
      owner: {{ $cfg.owner | default $cfg.database | default (include "common.fullname" .) }}
      {{- with $cfg.encoding }}
      encoding: {{ . }}
      {{- end }}
      {{- /*
        Collation. Almost no app needs these - leave them unset and initdb uses
        the operand image's default (en_US.UTF-8), which is right for anything
        that sorts human-readable text.

        Set them ONLY when an app demands it. Synapse is the motivating case: it
        requires LC_COLLATE=C / LC_CTYPE=C and REFUSES TO START otherwise, because
        it relies on byte-order string comparison for room-state resolution.
        Overriding that check with Synapse's `allow_unsafe_locale` is the wrong
        fix - the mismatch produces subtly wrong ordering, not a clean failure.

        ⚠️ initdb runs EXACTLY ONCE, at cluster creation. Changing these values
        on an existing cluster silently does nothing: the rendered manifest
        changes, Argo reports Synced, and the database keeps its original
        collation. Fixing it after the fact means a dump/restore into a new
        cluster, so get it right before the first sync.
      */}}
      {{- with $cfg.localeCollate }}
      localeCollate: {{ . }}
      {{- end }}
      {{- with $cfg.localeCType }}
      localeCType: {{ . }}
      {{- end }}
      {{- with $cfg.postInitSQL }}
      # Runs once, as superuser, against the `postgres` ADMIN database - before
      # the application database is even created. This is the only place to
      # create a SECOND database alongside the app's main one:
      #
      #   postgres:
      #     postInitSQL:
      #       - CREATE DATABASE "<app>-log" OWNER "<app>"
      #
      # Motivating case: Radarr/Sonarr/Lidarr/Prowlarr each want two databases
      # (a main one and a `-log` one for log-level events), and CNPG's
      # single-database bootstrap has no other way to produce the second one.
      #
      # ⚠️ Queries here run with FULL SUPERUSER privilege, same warning CNPG's
      # own docs give for postInitApplicationSQL below - a bad statement aborts
      # the whole bootstrap and leaves the cluster incomplete.
      postInitSQL:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $cfg.postInitApplicationSQL }}
      # Runs once, as superuser, inside the application database immediately
      # after it is created. This is the only practical place to CREATE
      # EXTENSION: the app user CloudNativePG generates is deliberately not a
      # superuser, so an app that expects to install its own extensions cannot.
      postInitApplicationSQL:
        {{- toYaml . | nindent 8 }}
      {{- end }}

  {{- /*
    CloudNativePG defaults to UID 26, which is the postgres user in its own
    operand images. A third-party image built around a different UID - the
    TimescaleDB HA images use 1000 - cannot read the data directory the
    operator prepares, and initdb fails with:

      stat /var/lib/postgresql/data/pgdata: permission denied

    Override both when using such an image. fsGroup must match too, or the
    mounted volume stays group-owned by 26.
  */}}
  {{- with $cfg.podSecurityContext }}
  podSecurityContext:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with $cfg.securityContext }}
  securityContext:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with $cfg.resources }}
  resources:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with $cfg.postgresql }}
  postgresql:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- /*
    BACKUP: either the in-tree barmanObjectStore (deprecated, REMOVED in
    CloudNativePG 1.32.0) or the Barman Cloud Plugin. Never both - the
    operator rejects a Cluster that sets `backup.barmanObjectStore` and names
    the barman-cloud plugin at the same time.

    `postgres.objectStore.enabled` selects the plugin path. It renders the
    `plugins:` entry here and a separate ObjectStore CR via
    `common.postgresObjectStore`; `postgres.backup` is then ignored, and the
    retention policy moves INTO the ObjectStore (the plugin reads it there,
    not from the Cluster).

    WARNING: switching an existing Cluster between these two triggers a
    ROLLING RESTART of every instance. It is a single atomic change - the
    operator will not let the old and new paths overlap - so WAL archiving
    briefly has no writer. Schedule it.
  */}}
  {{- if $cfg.objectStore }}{{- if $cfg.objectStore.enabled }}
  plugins:
    - name: barman-cloud.cloudnative-pg.io
      {{- /* Exactly one plugin per Cluster may claim the WAL archiver role.
             Without this the plugin is loaded but archives nothing, and the
             cluster reports healthy while its WAL piles up on disk. */}}
      isWALArchiver: true
      parameters:
        barmanObjectName: {{ $cfg.objectStore.name | default (printf "%s-db-store" (include "common.fullname" .)) }}
        {{- with $cfg.objectStore.serverName }}
        {{- /* Only set this to adopt an archive written under a DIFFERENT
               name. Unset, the plugin uses the Cluster name, which is what
               the in-tree implementation also did - so an in-place migration
               keeps writing to the same prefix and existing backups stay
               reachable. */}}
        serverName: {{ . }}
        {{- end }}
  {{- end }}{{- end }}
  {{- if not (and $cfg.objectStore $cfg.objectStore.enabled) }}
  {{- with $cfg.backup }}
  backup:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- end }}
{{- end }}
{{- end }}

{{/*
Connection environment variables for the Cluster above.

CloudNativePG creates `<cluster>-app` with host/port/dbname/username/password,
so the credentials are never written down anywhere - not in values, not in a
SealedSecret. This helper wires them into a container by reference.

Usage in values.yaml, under `env`:

  env:
    - name: TZ
      value: Europe/Brussels
  {{- include "common.postgresEnv" . | nindent 2 }}

Or with a prefix, when the app expects its own variable names:

  postgres:
    envPrefix: DB_        # -> DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD

Apps that want a single URL can use `envUrlName` instead, which maps CNPG's
ready-made `uri` key:

  postgres:
    envUrlName: DATABASE_URL
*/}}
{{- define "common.postgresEnv" -}}
{{- $cfg := .Values.postgres | default dict -}}
{{- if $cfg.enabled -}}
{{- $secret := printf "%s-db-app" (include "common.fullname" .) -}}
{{- $p := $cfg.envPrefix | default "" -}}
{{- if $cfg.envUrlName }}
- name: {{ $cfg.envUrlName }}
  valueFrom:
    secretKeyRef:
      name: {{ $secret }}
      key: uri
{{- else }}
- name: {{ $p }}HOST
  valueFrom:
    secretKeyRef:
      name: {{ $secret }}
      key: host
- name: {{ $p }}PORT
  valueFrom:
    secretKeyRef:
      name: {{ $secret }}
      key: port
- name: {{ $p }}NAME
  valueFrom:
    secretKeyRef:
      name: {{ $secret }}
      key: dbname
- name: {{ $p }}USER
  valueFrom:
    secretKeyRef:
      name: {{ $secret }}
      key: username
- name: {{ $p }}PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ $secret }}
      key: password
{{- end }}
{{- end }}
{{- end }}

{{/*
ImageCatalog for a Cluster that needs a non-default operand image.

Rendered only when postgres.catalog.enabled is true, so the common case (stock
CloudNativePG image) stays a single `enabled: true`.

  postgres:
    catalog:
      enabled: true
      images:
        - major: 18
          image: mirror.gcr.io/timescale/timescaledb-ha:pg18.1-ts2.25.0
    imageCatalogRef:
      name: <fullname>-catalog
      major: 18
*/}}
{{- define "common.postgresCatalog" -}}
{{- $cfg := .Values.postgres | default dict -}}
{{- if and $cfg.enabled $cfg.catalog $cfg.catalog.enabled -}}
apiVersion: postgresql.cnpg.io/v1
kind: ImageCatalog
metadata:
  name: {{ $cfg.catalog.name | default (printf "%s-catalog" (include "common.fullname" .)) }}
  labels:
    {{- include "common.labels" . | nindent 4 }}
spec:
  images:
    {{- toYaml (required "postgres.catalog.images is required" $cfg.catalog.images) | nindent 4 }}
{{- end }}
{{- end -}}

{{/*
ObjectStore for the Barman Cloud Plugin.

The plugin reads its S3 configuration from this CR instead of from the Cluster
spec, which is the whole point of the split: CloudNativePG REMOVES in-tree
`spec.backup.barmanObjectStore` in 1.32.0.

`.spec.configuration` takes exactly the same shape as the old
`barmanObjectStore` block, so a migration is a copy - with ONE exception:

  retentionPolicy moves from the Cluster to the ObjectStore.

In-tree it lived at `spec.backup.retentionPolicy`. Here it is a TOP-LEVEL
field of the ObjectStore spec, a sibling of `configuration`, not inside it.
Nested in `configuration` it is silently ignored and nothing is ever pruned.

  postgres:
    enabled: true
    objectStore:
      enabled: true
      retentionPolicy: "14d"
      configuration:
        destinationPath: "s3://cnpg/sonarr/sonarr-db"
        endpointURL: "http://garage.garage.svc.cluster.local:3900"
        s3Credentials: { ... }

WARNING: `configuration.serverName` must stay UNSET. It exists only for API
compatibility with the in-tree type; the plugin's own docs say to leave it
empty and use the `serverName` PLUGIN PARAMETER on the Cluster instead (see
postgres.objectStore.serverName). Setting it here does not do what it looks
like it does.
*/}}
{{- define "common.postgresObjectStore" -}}
{{- $cfg := .Values.postgres | default dict -}}
{{- $os := $cfg.objectStore | default dict -}}
{{- if and $cfg.enabled $os.enabled -}}
apiVersion: barmancloud.cnpg.io/v1
kind: ObjectStore
metadata:
  name: {{ $os.name | default (printf "%s-db-store" (include "common.fullname" .)) }}
  labels:
    {{- include "common.labels" . | nindent 4 }}
spec:
  configuration:
    {{- toYaml (required "postgres.objectStore.configuration is required when objectStore.enabled" $os.configuration) | nindent 4 }}
  {{- /* Top-level, NOT under configuration. See the warning above. */}}
  {{- with $os.retentionPolicy }}
  retentionPolicy: {{ . | quote }}
  {{- end }}
  {{- with $os.instanceSidecarConfiguration }}
  instanceSidecarConfiguration:
    {{- toYaml . | nindent 4 }}
  {{- end }}
{{- end }}
{{- end -}}

{{/*
ScheduledBackup for a Cluster with barmanObjectStore configured.

WAL archiving alone is not a backup strategy. Point-in-time recovery replays WAL
forward from a base backup, so without periodic base backups the replay chain
grows without bound and retentionPolicy can never prune anything - it cannot
delete WAL that is still needed to reach the oldest recoverable point.

  postgres:
    scheduledBackup:
      enabled: true
      schedule: "0 30 2 * * *"   # six fields: CNPG includes seconds

Rendered by common.postgres callers automatically when enabled.
*/}}
{{- define "common.postgresScheduledBackup" -}}
{{- $cfg := .Values.postgres | default dict -}}
{{- $sb := $cfg.scheduledBackup | default dict -}}
{{- $os := $cfg.objectStore | default dict -}}
{{- /* A ScheduledBackup needs SOME backup target: either the in-tree block or
       the plugin's ObjectStore. With neither, it would reference a Cluster
       that cannot back up and fail on every run. */}}
{{- if and $cfg.enabled $sb.enabled (or $cfg.backup $os.enabled) -}}
apiVersion: postgresql.cnpg.io/v1
kind: ScheduledBackup
metadata:
  name: {{ printf "%s-db-backup" (include "common.fullname" .) }}
  labels:
    {{- include "common.labels" . | nindent 4 }}
spec:
  {{- /* CNPG cron has SIX fields - the first is seconds. A standard five-field
         expression is rejected, or worse, silently shifted. */}}
  schedule: {{ $sb.schedule | default "0 30 2 * * *" | quote }}
  backupOwnerReference: self
  cluster:
    name: {{ printf "%s-db" (include "common.fullname" .) }}
  {{- if $os.enabled }}
  {{- /* The plugin owns the backup path, so the method must name it. Left as
         barmanObjectStore against a plugin-backed Cluster, every scheduled
         run fails - the operator has no in-tree store to write to. */}}
  method: plugin
  pluginConfiguration:
    name: barman-cloud.cloudnative-pg.io
  {{- else }}
  method: barmanObjectStore
  {{- end }}
{{- end }}
{{- end -}}

