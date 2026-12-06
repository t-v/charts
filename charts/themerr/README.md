# themerr

![Version: 0.1.4](https://img.shields.io/badge/Version-0.1.4-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

Theme song and trailer manager for Plex and Jellyfin using ThemerrDB

**Homepage:** <https://themerr.lizardbyte.dev/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/LizardByte/Themerr>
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
| autoscaling | object | `{"enabled":false,"maxReplicas":100,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Single replica regardless: SQLite on an RWO volume cannot be shared. |
| enableServiceLinks | bool | `false` | WARNING: Kubernetes injects `<SERVICE>_*` variables for every Service in the namespace, built from the UPPERCASED SERVICE NAME. If a consumer's release name happens to match its own env-var parsing prefix (as `themerr` does for `THEMERR_*` settings, e.g. THEMERR_TOKEN_KEY_FILE above), the injected service-link variables collide with the app's own config scheme - the same class of bug documented on this organization's livekit and lldap charts. Disabling service links costs nothing here and closes that trap before it springs. |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1] | object | `{"name":"PUID","value":"1000"}` | The image drops from root to this uid/gid. Matched by fsGroup below so the config volume and the mounted token-key secret are group-readable by that user. |
| env[2].name | string | `"PGID"` |  |
| env[2].value | string | `"1000"` |  |
| env[3] | object | `{"name":"THEMERR_TOKEN_KEY_FILE","value":"/run/secrets/themerr_token_key"}` | Path, not the key itself - Themerr reads the file. A consuming GitOps repo mounts its own sealed token-key Secret and overrides this path if different. |
| extraImages.alpine | object | `{"repository":"mirror.gcr.io/alpine","tag":"3.22"}` | The seed-config initContainer below. Only busybox/coreutils surface is touched (test, cat, chown, chmod, grep). |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"lizardbyte/themerr","tag":""}` | The themerr image. LizardByte publishes this on Docker Hub; ghcr.io is NOT a usable alternative today - verified, the anonymous token request for ghcr.io/lizardbyte/themerr is refused and the package page 404s, which is a hard ImagePullBackOff rather than a rate limit. Re-check package visibility before switching registries. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: a tile is a LINK, which is all that works here: Themerr's web UI sends frame-busting headers and refuses to render inside an iframe, so no embedded/widget variant of a dashboard tile can ever work. |
| initContainers | list | see values.yaml | Seeds config.ini with SSL disabled on first start only. See the comment above for why there are no env-var overrides instead. @schema items:   type: object   additionalProperties: true @schema |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.tcpSocket.port | string | `"http"` |  |
| livenessProbe.timeoutSeconds | int | `5` |  |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | /config holds the SQLite database, config.ini and the logs. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  WARNING: prefer a block-device-backed storage class over an NFS share this is SQLite, and SQLite over NFS depends on lock semantics nobody should be betting a database on.  WARNING: backing this up is not decoration if real credentials end up here. The database holds the media server API key and OAuth tokens for every signed-in server, encrypted with the token key below. Losing the volume means re-adding every server by hand. |
| podSecurityContext | object | `{"fsGroup":1000}` | fsGroup makes an empty config volume and a 0440 secret file readable/writable by the uid/gid the container drops to. Harmless if a future image stays root. |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/status"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.periodSeconds | int | `15` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources | object | `{"limits":{"memory":"1Gi"},"requests":{"cpu":"50m","memory":"256Mi"}}` | Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts, not as slowness.  WARNING: the memory ceiling is headroom, not a measurement. The work this app does is yt-dlp plus a bundled Deno runtime solving YouTube's challenge, a workload class known to OOM at lower limits elsewhere. If it is ever killed (reason OOMKilled, exit 137 - NOT a liveness-probe event, which is the kubelet dialling an already-dead process), bound the concurrency before raising this again. |
| securityContext | object | `{}` |  |
| securityPolicies | object | `{"main":{"enabled":false}}` | Authelia-style ExtAuthz SecurityPolicy support, keyed by HTTPRoute name (see common.securitypolicy). Disabled by default - a consuming GitOps repo supplying its own auth proxy enables this against its own ExtAuthz service.  WORTH DOING EVEN THOUGH THE APP HAS ITS OWN LOGIN, for two reasons:   1. The one-time setup link the first container start prints is valid      until used, and only printed to the container console. Between      first start and that first login the app is a hostname on the      public internet with an open enrolment link - ExtAuthz closes that      window.   2. The app stores the Jellyfin/Plex API key and OAuth tokens for      every signed-in media server. A single app-level auth bug would      otherwise be the whole of the protection; with ExtAuthz in front      it is only half of it.  WARNING: THIS COVERS THE HTTPROUTE, NOT THE PORT. Everything - web UI, API and the Jellyfin connector plugin repository - is served on one port. The split that keeps the connector working is ROUTED vs IN-CLUSTER, not one port vs another: the media server fetches /jellyfin/connector/manifest.json over cluster DNS, which never traverses the gateway and never meets this policy - required, since a .NET plugin-repository client cannot follow an auth-proxy redirect. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":9494,"protocol":"TCP","targetPort":9494}],"type":"ClusterIP"}}` | ONE port, not two. It serves the web UI, the API *and* the Jellyfin connector repository.  WARNING: DO NOT expose a second "connector-only" port. Upstream documents a companion HTTP-only port for when the admin UI runs HTTPS with a self-signed certificate the media server's .NET client refuses to trust - but nothing ever listens on it once SSL is seeded off (see the seed-config initContainer below), and a Service endpoint entry with no listening socket behind it causes a silent connection hang rather than a fast refusal. |
| startupProbe | object | `{"failureThreshold":30,"periodSeconds":10,"tcpSocket":{"port":"http"}}` | THE SPLIT HERE IS DELIBERATE AND IT GUARDS THE SSL DECISION BELOW.  liveness/startup are TCP, readiness is HTTP. If /config/config.ini ever ends up with `SSL = True` (the upstream default - see seed-config), the port speaks TLS and an HTTP probe gets a handshake it cannot parse:    TCP probe   -> still passes (the socket is open)      -> NO restart loop   HTTP probe  -> fails                                  -> pod stays 0/1  which is a visible, inspectable 0/1 pod plus an HTTPRoute with no endpoints, instead of a crash loop that hides the cause.  WARNING: READINESS PROBES `/status`, NOT `/`. This is verified, and `/` is a trap. `/` 302s to `/login`, which 302s to `/setup` while no admin account exists, and `/setup` answers 403 without the one-time setup token. The kubelet FOLLOWS those redirects, so it lands on the 403 and the pod never goes Ready - which is a DEADLOCK, not a slow start: an unready pod is absent from the Service's endpoints, so the HTTPRoute has nothing to route to and the web UI needed to create that admin account is unreachable.  `/status` is the endpoint upstream's own container healthcheck uses, it is declared for GET and HEAD, and it is the ONLY route upstream's own API docs exempt from the bearer-auth requirement - independent of login and setup state, which is exactly what a readiness probe needs.  WARNING: It is also plain HTTP only because the init container seeds SSL = False. Flipping SSL back on in Settings > Network serves HTTPS on this same port and this probe starts failing - change the scheme here if that is ever done. |
| strategyType | string | `"Recreate"` | Recreate, not RollingUpdate.  /config is typically a ReadWriteOnce volume, so a second pod cannot attach it while the first still holds it: RollingUpdate waits for the new pod to be Ready and the new pod waits for a volume that will never detach. |
| tolerations | list | `[]` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | The Fernet key that encrypts stored media-server credentials. Empty by default - a consuming GitOps repo seals its own token key as a Secret and references it here.  WARNING: IT MUST LIVE OUTSIDE /config. Themerr reads it from the path in THEMERR_TOKEN_KEY_FILE and will generate an EPHEMERAL one if the file is missing - which looks fine until the next restart, when every media server has to be signed in again because nothing can decrypt the stored tokens. Keeping it in git (sealed) rather than on the PVC means a volume rebuild does not invalidate the credentials either. Rotating it is NOT a cosmetic change: it invalidates every stored token. |
