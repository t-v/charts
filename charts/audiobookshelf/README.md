# audiobookshelf

![Version: 0.1.10](https://img.shields.io/badge/Version-0.1.10-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-audiobookshelf)](https://artifacthub.io/packages/search?repo=t-v-charts-audiobookshelf)

Self-hosted audiobook, podcast and ebook server with progress sync across web and mobile apps

**Homepage:** <https://github.com/advplyr/audiobookshelf>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/advplyr/audiobookshelf>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| autoscaling | object | `{"enabled":false,"maxReplicas":100,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Must stay disabled: a second replica would open the same SQLite database. |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/advplyr/audiobookshelf","tag":""}` | The Audiobookshelf image. See https://github.com/advplyr/audiobookshelf/pkgs/container/audiobookshelf.  ⚠️ Pin to a specific version rather than `:latest`. Audiobookshelf migrates its SQLite schema on startup - an unattended jump across releases is not something to discover while the pod is already restarting. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| livenessProbe | object | `{"failureThreshold":5,"httpGet":{"path":"/healthcheck","port":"http"},"initialDelaySeconds":30,"periodSeconds":30,"successThreshold":1,"timeoutSeconds":10}` | /healthcheck is the documented endpoint and needs no auth, so it keeps working once an auth proxy is put in front of the app - a probe pointed at `/` would start failing the moment the app began redirecting to a login.  Timeouts are deliberately generous for a config volume backed by NFS or similar network storage, which can legitimately stall under load. Liveness is slower (only it can kill the pod); readiness is tighter because it only removes the pod from Service endpoints. |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"},"metadata":{"enabled":false,"mountPath":"/metadata"}}` | Config (SQLite DB + settings) and metadata (covers, cache, backups) storage. Disabled by default - a consuming GitOps repo should promote both to real persistent storage through its own values override. Kept as two separate entries upstream because metadata is bulky and regenerable while config is not - a future metadata purge should not be able to touch the database.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| podSecurityContext | object | `{"fsGroup":100,"runAsGroup":100,"runAsUser":99}` | Audiobookshelf has NO PUID/PGID support - that is a LinuxServer convention and this is an upstream image. Its own docker-compose ships `user:` commented out, which means it runs as ROOT by default. Most NFS-style exports squash root to an unprivileged UID/GID, so root cannot write to them - set this to whatever UID/GID owns the actual storage. |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/healthcheck"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `10` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.successThreshold | int | `1` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources | object | `{"limits":{"memory":"2Gi"},"requests":{"cpu":"50m","memory":"256Mi"}}` | Requests are a scheduling floor, not the peak. Deliberately NO cpu limit - CFS throttling starves health handlers and surfaces as mysterious probe failures rather than as slowness.  The memory limit is generous because audio probing and cover extraction spike well above idle - sizing a limit from a resting pod risks an OOM loop under real use. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":80,"protocol":"TCP"}],"type":"ClusterIP"}}` | Service configuration.  ⚠️ port is 80 INSIDE the container, not the 13378 upstream's own docker-compose exposes on the host side - that number is only the conventional external port in upstream's own compose file, and using it here yields a Service pointing at nothing. |
| startupProbe | object | `{"failureThreshold":60,"httpGet":{"path":"/healthcheck","port":"http"},"periodSeconds":5}` | First start creates the SQLite database and runs every migration before the port binds. Exceeding the budget gets the container SIGKILLed mid-setup, which then repeats forever - and the logs just stop, with no error, because nothing actually failed. 60 x 5s = 300s. |
| strategyType | string | `"Recreate"` | SQLite on a network-attached config volume. Two pods holding it during a rolling update risks corruption, because SQLite's locking relies on shared memory a network filesystem does not provide coherently. |
| volumeMounts | list | `[]` | Mount points matching `volumes` above. Audiobookshelf expects distinct library roots; a consumer sharing a library with another manager (a dedicated comic/manga server, for example) should mount it read-only here to avoid two tools reorganising the same files. |
| volumes | list | `[]` | Library volumes (audiobooks, ebooks, etc). Empty by default - a consuming GitOps repo mounts its own media shares here through its own values override. See `volumeMounts` for where each should land. |
