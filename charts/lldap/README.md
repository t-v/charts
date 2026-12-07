# lldap

![Version: 0.2.0](https://img.shields.io/badge/Version-0.2.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-lldap)](https://artifacthub.io/packages/search?repo=t-v-charts-lldap)

Light LDAP implementation for user management, with a web UI and password self-service

**Homepage:** <https://github.com/lldap/lldap>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/lldap/lldap>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| autoscaling | object | `{"enabled":false}` | Single replica. SQLite on an RWO volume cannot be shared, and LLDAP holds session state in memory. |
| avatars | object | `{"cacheControlMaxAge":300,"cacheMaxEntries":256,"cacheTTL":300,"enabled":false,"existingSecret":"","logLevel":"INFO","passwordKey":"password","pathPrefix":"/avatar","port":17171,"resources":{"limits":{"memory":"128Mi"},"requests":{"cpu":"10m","memory":"32Mi"}},"timeout":10,"usernameKey":"username"}` | Serve each user's avatar as an image at a URL, so an OIDC `picture` claim can point at it. Disabled by default.  WHY THIS EXISTS. An OIDC relying party takes a user's avatar from the `picture` claim, which is a URL. LLDAP stores the avatar as JPEG bytes in the `jpegPhoto` LDAP attribute and serves it at no URL, so an identity provider in front of LLDAP has nothing to map into that claim and LLDAP avatars never show up in OIDC apps. Apps that bind to LDAP directly - Nextcloud, Forgejo - read `jpegPhoto` themselves and need none of this. See https://github.com/lldap/lldap/issues/1557.  WHY A SIDECAR AND NOT A SEPARATE DEPLOYMENT. It reaches LLDAP over the pod's own loopback, so the credential it holds never crosses the pod network, and it cannot be running while LLDAP is not.  WARNING: EVERY RESPONSE IT SERVES IS UNAUTHENTICATED, by necessity. A browser rendering an app's user menu, and an app server resolving the `picture` claim, both fetch the URL with no LLDAP session and no token, so an authenticated route would 401 exactly the clients that need it. Accept knowingly: anyone who can reach the port and guess a username sees that user's avatar, and usernames are enumerable in practice. Nothing else is exposed - no route returns an email, a display name, a group, or a list of users, and a request for a user who does not exist is answered identically to one for a user with no avatar.  WARNING: `existingSecret` must name a Secret holding `username` and `password` for a DEDICATED read-only LLDAP account (`lldap_strict_readonly`), never the admin. This process reads one field of one user; a read-only account cannot alter the directory even if the secret leaks. |
| avatars.cacheControlMaxAge | int | `300` | `max-age` in the `Cache-Control` header on an avatar response. |
| avatars.cacheMaxEntries | int | `256` | Hard cap on cached avatars, to bound memory. Avatars run to several hundred KiB each. |
| avatars.cacheTTL | int | `300` | Seconds an avatar is held in memory before being read from LLDAP again. A user list can ask for every avatar at once; 0 disables caching. |
| avatars.enabled | bool | `false` | Run the avatar sidecar. |
| avatars.existingSecret | string | `""` | Secret holding `username` and `password` for the read-only LLDAP account the sidecar binds as. Required when `avatars.enabled` is true. |
| avatars.logLevel | string | `"INFO"` | Log level: DEBUG, INFO, WARNING or ERROR. |
| avatars.passwordKey | string | `"password"` | Key in `existingSecret` holding the account password. |
| avatars.pathPrefix | string | `"/avatar"` | URL path prefix. A user's avatar is served at `<prefix>/<user id>`, with an optional and meaningless `.jpg` suffix for clients that decide how to treat a response by extension. |
| avatars.port | int | `17171` | Port the sidecar listens on. Exposed as the `avatars` service port. |
| avatars.resources | object | `{"limits":{"memory":"128Mi"},"requests":{"cpu":"10m","memory":"32Mi"}}` | Resources for the sidecar. It is a single-threaded standard library HTTP server holding a few cached JPEGs. |
| avatars.timeout | int | `10` | Seconds before a request to LLDAP's own API times out. |
| avatars.usernameKey | string | `"username"` | Key in `existingSecret` holding the account name. |
| enableServiceLinks | bool | `false` | Kubernetes injects a `<SERVICE>_*` env var set for every Service in the namespace, and a release named `lldap` is exactly the `LLDAP_` prefix this image parses its own config from - see docs/COMMON-CHART.md for the identical trap on LiveKit (LIVEKIT_PORT read as --port). Nothing here consumes service-link variables - everything resolves by DNS - so turning them off costs nothing. |
| env | list | `[{"name":"LLDAP_HTTP_HOST","value":"0.0.0.0"},{"name":"LLDAP_HTTP_PORT","value":"17170"},{"name":"LLDAP_LDAP_HOST","value":"0.0.0.0"},{"name":"LLDAP_LDAP_PORT","value":"3890"},{"name":"LLDAP_DATABASE_URL","value":"sqlite:///data/users.db?mode=rwc"},{"name":"LLDAP_SMTP_OPTIONS__ENABLE_PASSWORD_RESET","value":"false"},{"name":"TZ","value":"UTC"},{"name":"LLDAP_ASSETS_PATH","value":"/web"}]` | -------------------------------------------------------------------------  LLDAP has two distinct password flows and only ONE of them needs mail:    /user/<id>/password          logged-in self-service change   NO mail   /reset-password/step1        "forgot password" email link    needs SMTP  Leaving LLDAP_SMTP_OPTIONS__ENABLE_PASSWORD_RESET unset/false means the first flow is still fully usable with no mail server - an admin resets a forgotten password in the UI and hands over a temporary one out of band, and the user changes it themselves at the URL above. If the second flow is wanted, a consuming GitOps repo sets the LLDAP_SMTP_OPTIONS__* env vars and flips that one to "true" - nothing else here has to change.  @schema items:   type: object   additionalProperties: true @schema |
| envFrom | list | `[]` | Everything below is environment-specific and has no safe default: the base DN (changing it later rewrites every user/group DN in the directory, so treat it as effectively permanent), the admin DN/email, the public URL used to build password-reset links, and the jwt_secret/key_seed/initial-admin-password trio (sealed as a Secret, not plaintext - key_seed in particular derives the key that encrypts stored passwords, so losing or changing it makes every existing password unverifiable).  @schema items:   type: object   additionalProperties: true @schema |
| extraImages | object | `{"avatars":{"repository":"mirror.gcr.io/library/python","tag":"3.13-alpine"}}` | Images for containers that are NOT `image.repository`. Declared here so the version is a tracked value rather than a literal buried in a template, and so an image automation controller can maintain the digest.  `avatars` runs the avatar sidecar below. A stock Python image: the program is standard library only, so there is nothing to install and nothing to build. |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/lldap/lldap","tag":""}` | The LLDAP image. See https://github.com/lldap/lldap/pkgs/container/lldap.  The digest matters more here than for most charts. A tag is a mutable pointer that upstream can re-push at any time; a digest is content-addressed and cannot. If a consuming GitOps repo's Argo CD Image Updater commits `latest@sha256:...` back to its own values, every version this directory has ever run becomes a revertible commit - a meaningful safety net for an authentication component. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: DO NOT PUT THIS BEHIND AN AUTH PROXY. If the deployment that authenticates against this directory also protects this UI with the SAME directory, it creates a circular dependency: a user whose password is not working cannot sign in, so they cannot reach the page whose entire purpose is changing that password. The same loop locks out the admin during any LDAP outage - exactly when the directory UI is most needed. LLDAP has its own session-based login and its own admin/user separation, so the page is not unauthenticated - it simply authenticates against itself. |
| initContainers | list | `[{"args":["set -eu\ncp -a /app/app/. /web/\n{{- if .Values.theme.enabled }}\nfor f in /theme-src/*; do\n  name=$(basename \"$f\")\n  case \"$name\" in\n    *.css)\n      # -L dereferences the ConfigMap's symlinks into real files.\n      # Appended, not replaced: upstream's rules stay, these land\n      # after them and win at equal specificity.\n      cat -- \"$f\" >> /web/static/style.css\n      ;;\n    *)\n      cp -L -- \"$f\" \"/web/static/$name\"\n      ;;\n  esac\ndone\n{{- end }}\necho \"seed-theme: style.css $(wc -c < /web/static/style.css) bytes\"\n"],"command":["/bin/sh","-c"],"image":"{{ .Values.image.repository }}:{{ .Values.image.tag }}{{ with .Values.image.digest }}@{{ . }}{{ end }}","imagePullPolicy":"IfNotPresent","name":"seed-theme","resources":{"limits":{"memory":"128Mi"},"requests":{"cpu":"10m","memory":"32Mi"}},"volumeMounts":[{"mountPath":"/web","name":"web"},{"mountPath":"/theme-src","name":"theme-src","readOnly":true}]}]` | The seed-theme initContainer. Only copies branding assets when theme.enabled is true; otherwise it serves the image's own front end unmodified, still relocated to /web so the deployment shape is identical either way.  @schema items:   type: object   additionalProperties: true @schema |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.httpGet.path | string | `"/health"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.periodSeconds | int | `20` |  |
| livenessProbe.timeoutSeconds | int | `3` |  |
| persistence | object | `{"data":{"enabled":false,"mountPath":"/data"}}` | SQLite on a persistent volume rather than a database operator cluster. LLDAP is commonly the identity source of truth for everything else, so every component between it and its data is a component that can lock everyone out; SQLite is LLDAP's own default, runs in ~15 MiB, and removes an entire extra operator and network hop from the auth path.  Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  WARNING: `backup: true` is not optional once enabled. The directory is not reconstructible from git: passwords are hashed with a server-side key and users can change them without anything being written back to a repo. |
| podAnnotations | object | see values.yaml | Roll the pod when any branding file changes. Without this the ConfigMap updates and nothing happens: seed-theme only runs at pod start, so the running server keeps serving the previously copied assets indefinitely. |
| readinessProbe | object | `{"exec":{"command":["/app/lldap","healthcheck"]},"failureThreshold":3,"periodSeconds":15,"timeoutSeconds":5}` | Deliberately NOT an httpGet. The LDAP consumer never touches the HTTP port, so an HTTP probe proves nothing about the thing that actually has a consumer: LDAP could be wedged while /health happily returns 200, and nothing would notice. `lldap healthcheck` is the binary's own check and covers both: it opens a real LDAP search against localhost and GETs /health on the HTTP port. It is also what upstream's Dockerfile HEALTHCHECK runs.  WARNING: Consequence worth knowing - if LDAP wedges while HTTP stays healthy, the pod goes 0/1 and STAYS there, since liveness is HTTP-only and nothing restarts it. That is the intended trade-off: a visible, inspectable 0/1 pod beats an automatic restart loop on the authentication path. |
| resources | object | `{"limits":{"memory":"256Mi"},"requests":{"cpu":"50m","memory":"64Mi"}}` | Repo convention: always set requests and a memory limit, never a CPU limit. Upstream reports ~15 MiB at rest; this is generous on purpose since OOMKilling an identity provider takes authentication down. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `17170` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.ports[0].targetPort | int | `17170` |  |
| services.main.ports[1].name | string | `"ldap"` |  |
| services.main.ports[1].port | int | `3890` |  |
| services.main.ports[1].protocol | string | `"TCP"` |  |
| services.main.ports[1].targetPort | int | `3890` |  |
| services.main.ports[2].name | string | `"avatars"` |  |
| services.main.ports[2].port | int | `17171` |  |
| services.main.ports[2].protocol | string | `"TCP"` |  |
| services.main.ports[2].targetPort | int | `17171` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe | object | see values.yaml | Health probes. See the comment above for why `/health`, not `/`. |
| strategyType | string | `"Recreate"` | RWO volume: a second pod cannot attach it while the first holds it, so a RollingUpdate would deadlock waiting for a volume that never detaches. |
| theme.data | object | `{}` |  |
| theme.enabled | bool | `false` |  |
| volumeMounts[0].mountPath | string | `"/web"` |  |
| volumeMounts[0].name | string | `"web"` |  |
| volumeMounts[0].readOnly | bool | `true` |  |
| volumes[0].configMap.name | string | `"lldap-theme"` |  |
| volumes[0].name | string | `"theme-src"` |  |
| volumes[1].emptyDir | object | `{}` |  |
| volumes[1].name | string | `"web"` |  |
