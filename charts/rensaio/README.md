# rensaio

![Version: 0.1.6](https://img.shields.io/badge/Version-0.1.6-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

Manga series manager and downloader using Mihon/Tachiyomi extensions, with native OIDC

**Homepage:** <https://rensaio.com/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/maxpiva/Rensaio>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity | object | `{}` |  |
| autoscaling | object | `{"enabled":false,"maxReplicas":1,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Must stay disabled: one SQLite file on NFS, one library. |
| env | list | `[{"name":"TZ","value":"UTC"},{"name":"PUID","value":"99"},{"name":"PGID","value":"100"},{"name":"UMASK","value":"022"},{"name":"RENSAIO_DATADIR","value":"/config"},{"name":"RENSAIO_STORAGEDIR","value":"/series"},{"name":"Oidc__Enabled","value":"false"}]` | NO DATABASE SERVICE. State is SQLite under /config, alongside settings and a `logs` folder. Do not add a CNPG Cluster or a `dependencies:` wait - there is nothing to wait for.  @schema items:   type: object   additionalProperties: true @schema |
| env[1] | object | `{"name":"PUID","value":"99"}` | The entrypoint starts as root, chowns /config, then drops to PUID:PGID via gosu. |
| env[4] | object | `{"name":"RENSAIO_DATADIR","value":"/config"}` | WARNING: MANDATORY ON KUBERNETES. WITHOUT THESE THE APP CRASHES ON STARTUP.  Rensaio auto-detects "am I in a container?" and only then defaults its data directory to /config and its library to /series. THAT DETECTION CANNOT SUCCEED on Kubernetes. EnvironmentSetup.IsDocker tests exactly three things, all false under containerd/RKE2 with a cgroup v2 namespace:    /.dockerenv exists          -> created by the DOCKER DAEMON specifically   $container contains a name  -> a Podman/systemd-nspawn convention   /proc/1/cgroup names a known runtime -> hidden by a cgroup NAMESPACE,                                           reads literally `0::/`  So IsDocker is false, ResolveDataDirectory() falls through to .NET's ApplicationData, HOME is unset in the image, and the path degrades to the WORKDIR - producing:    Unhandled exception. System.UnauthorizedAccessException:     Access to the path '/app/Rensaio' is denied.  /app is root-owned and the process has already gosu-dropped privileges, so it cannot create it.  WARNING: Do NOT "fix" this by chowning /app, by running as root, or by adding an emptyDir at /app/Rensaio: all three would make the app write its database to EPHEMERAL CONTAINER STORAGE while /config sits mounted and empty. It would start cleanly and lose everything on restart - far worse than the crash.  RENSAIO_DATADIR is checked FIRST in ResolveDataDirectory(), before IsDocker, so it short-circuits the broken detection entirely. |
| env[5] | object | `{"name":"RENSAIO_STORAGEDIR","value":"/series"}` | Needed for the same reason, and easy to miss because it fails SILENTLY. WriteToAppSettingsAsync only defaults the library to /series `if (IsDocker)`, so without this `StorageFolder` is never written to appsettings.json at all - no crash, just an app that does not know where its library is. |
| env[6] | object | `{"name":"Oidc__Enabled","value":"false"}` | OpenID Connect. Disabled by default; a consuming GitOps repo enables this against its own IdP. Rensaio's `Oidc` config section maps to env vars in the `Oidc__Key` form, and env OVERRIDES both appsettings.json and anything saved from Settings -> Security (the corresponding Settings fields become read-only) - that is why this is set here and not left to the UI: Settings lives on the PVC, which is runtime state a GitOps repo cannot manage.  PKCE is always used by this app; register it CONFIDENTIAL (public: false) with a secret at the IdP. |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"mirror.gcr.io/maxpiva/rensaio","tag":""}` | The Rensaio image. See https://hub.docker.com/r/maxpiva/rensaio/tags - Docker Hub publishes only `latest` for this image (amd64+arm64), so an A digest pin from Flux image automation is the only way to get a real pin. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: do NOT put an auth proxy (Authelia ExtAuthz or similar) on this route. Rensaio serves an OPDS server and an MCP server on per-user random paths (e.g. /door-pebble and /door-pebble/mcp) for reader apps and LLM tooling - those are machine clients, and a forward-auth 302 to a login portal breaks them exactly like it would break ntfy or floppy's API. OIDC below is the auth layer; stacking ExtAuthz on top means logging in twice while breaking every non-browser client. |
| livenessProbe | object | `{"failureThreshold":3,"initialDelaySeconds":30,"periodSeconds":15,"tcpSocket":{"port":"http"}}` | readiness IS httpGet: this app is a .NET backend serving its own bundle, not a Next.js/SPA server with a blanket catch-all, so a 200 here is a real signal the HTTP pipeline answers.  WARNING: liveness stays tcpSocket ON PURPOSE. This app runs Chromium (jcef) and a JVM bridge, and a RESTART CANNOT FIX a wedged renderer or a long scan - it would only abort work in progress. Withdrawing endpoints (readiness) is cheap and reversible; killing is not. |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage - settings, the SQLite database and a `logs` folder. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override. |
| podAnnotations | object | `{}` | WARNING: bump this by hand whenever the OIDC client secret is rotated, if `Oidc__ClientSecret` below is wired to a secretKeyRef. secretKeyRef env vars are resolved exactly ONCE, at container start - re-sealing a secret updates the Secret object, but the running pod keeps serving the OLD value forever until something else restarts it. The only symptom is `invalid_client` at the token endpoint, which looks like an IdP misconfiguration rather than a stale pod. |
| podSecurityContext | object | `{}` | WARNING: THIS CONTAINER MUST START AS ROOT. DO NOT ADD runAsNonRoot/runAsUser HERE.  Rensaio's entrypoint chowns /config and then drops privileges ITSELF via gosu, to the PUID/PGID set in env above. Upstream's own chart ships only `allowPrivilegeEscalation: false` + `privileged: false` for exactly this reason. Forcing a non-root uid means the chown fails and the entrypoint never reaches the application.  The uid the process actually ends up running as is therefore PUID:PGID, it is just reached by gosu rather than by the kubelet. |
| readinessProbe.failureThreshold | int | `6` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `10` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| replicaCount | int | `1` |  |
| resources | object | `{"limits":{"memory":"4Gi"},"requests":{"cpu":"100m","memory":"1536Mi"}}` | MEMORY-INTENSIVE, and the limit is deliberately higher than upstream's. Extensions needing a browser context (anti-bot / Cloudflare bypass) spawn Chromium renderer processes (`jcef_helper --type=renderer`) at roughly 80-200 MB each, on top of the .NET host and the IKVM/JVM Android bridge:    .NET + IKVM/JVM + SQLite + static bundle   ~512 MB  (upstream's own request)   CEF browser + GPU + utility processes      ~150-300 MB before any renderer   cefMaxRenderers=4  x  80-200 MB            ~320-800 MB   -------------------------------------------------------------   steady-state worst case                    ~1.6 GB  Upstream's 2Gi limit is therefore about 400 MB above the worst case it permits by default - and a memory limit is enforced by an OOM kill, not by back-pressure. Upstream also documents "a short transition window" where live renderers exceed the cap while the watchdog reaps them, so the peak can legitimately sit above that sum. 4Gi is ~2.5x the computed worst case, which buys headroom for that window plus parallel searches and image decode.  cefMaxRenderers, cefIdleTimeoutMs and cefWebViewPoolEnabled are Settings -> Server values. They live on the PVC as runtime state and are NOT GitOps-managed. Raising cefMaxRenderers raises the ceiling this limit has to cover: budget ~200 MB per extra renderer.  No CPU limit: CFS throttling on a process that spawns Chromium turns a slow scan into a stalled one. |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.privileged | bool | `false` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `9833` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` | One container, one SQLite database on /config and one library on /series. A rolling update would briefly run two pods against all three. |
| tolerations | list | `[]` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | The manga library, read-write. Empty by default - a consuming GitOps repo mounts its own share here through its own values override.  WARNING: NOTHING ELSE MAY MANAGE THIS SHARE CONCURRENTLY. Rensaio normalises filenames and writes `cover.jpg` and `rensaio.json` into the series folders it owns. Two automation brains renaming the same files is how a library quietly reorganises itself. |
