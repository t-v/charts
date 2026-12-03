# lldap

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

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
| enableServiceLinks | bool | `false` | Kubernetes injects a `<SERVICE>_*` env var set for every Service in the namespace, and a release named `lldap` is exactly the `LLDAP_` prefix this image parses its own config from - see docs/COMMON-CHART.md for the identical trap on LiveKit (LIVEKIT_PORT read as --port). Nothing here consumes service-link variables - everything resolves by DNS - so turning them off costs nothing. |
| env | list | `[{"name":"LLDAP_HTTP_HOST","value":"0.0.0.0"},{"name":"LLDAP_HTTP_PORT","value":"17170"},{"name":"LLDAP_LDAP_HOST","value":"0.0.0.0"},{"name":"LLDAP_LDAP_PORT","value":"3890"},{"name":"LLDAP_DATABASE_URL","value":"sqlite:///data/users.db?mode=rwc"},{"name":"LLDAP_SMTP_OPTIONS__ENABLE_PASSWORD_RESET","value":"false"},{"name":"TZ","value":"UTC"},{"name":"LLDAP_ASSETS_PATH","value":"/web"}]` | -------------------------------------------------------------------------  LLDAP has two distinct password flows and only ONE of them needs mail:    /user/<id>/password          logged-in self-service change   NO mail   /reset-password/step1        "forgot password" email link    needs SMTP  Leaving LLDAP_SMTP_OPTIONS__ENABLE_PASSWORD_RESET unset/false means the first flow is still fully usable with no mail server - an admin resets a forgotten password in the UI and hands over a temporary one out of band, and the user changes it themselves at the URL above. If the second flow is wanted, a consuming GitOps repo sets the LLDAP_SMTP_OPTIONS__* env vars and flips that one to "true" - nothing else here has to change.  @schema items:   type: object   additionalProperties: true @schema |
| envFrom | list | `[]` | Everything below is environment-specific and has no safe default: the base DN (changing it later rewrites every user/group DN in the directory, so treat it as effectively permanent), the admin DN/email, the public URL used to build password-reset links, and the jwt_secret/key_seed/initial-admin-password trio (sealed as a Secret, not plaintext - key_seed in particular derives the key that encrypts stored passwords, so losing or changing it makes every existing password unverifiable).  @schema items:   type: object   additionalProperties: true @schema |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/lldap/lldap","tag":""}` | The LLDAP image. See https://github.com/lldap/lldap/pkgs/container/lldap.  The digest matters more here than for most charts. A tag is a mutable pointer that upstream can re-push at any time; a digest is content-addressed and cannot. If a consuming GitOps repo's Argo CD Image Updater commits `latest@sha256:...` back to its own values, every version this directory has ever run becomes a revertible commit - a meaningful safety net for an authentication component. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: DO NOT PUT THIS BEHIND AN AUTH PROXY. If the deployment that authenticates against this directory also protects this UI with the SAME directory, it creates a circular dependency: a user whose password is not working cannot sign in, so they cannot reach the page whose entire purpose is changing that password. The same loop locks out the admin during any LDAP outage - exactly when the directory UI is most needed. LLDAP has its own session-based login and its own admin/user separation, so the page is not unauthenticated - it simply authenticates against itself. |
| initContainers | list | `[{"args":["set -eu\ncp -a /app/app/. /web/\n{{- if .Values.theme.enabled }}\nfor f in /theme-src/*; do\n  name=$(basename \"$f\")\n  case \"$name\" in\n    *.css)\n      # -L dereferences the ConfigMap's symlinks into real files.\n      # Appended, not replaced: upstream's rules stay, these land\n      # after them and win at equal specificity.\n      cat -- \"$f\" >> /web/static/style.css\n      ;;\n    *)\n      cp -L -- \"$f\" \"/web/static/$name\"\n      ;;\n  esac\ndone\n{{- end }}\necho \"seed-theme: style.css $(wc -c < /web/static/style.css) bytes\"\n"],"command":["/bin/sh","-c"],"image":"{{ .Values.image.repository }}:{{ .Values.image.tag }}","imagePullPolicy":"IfNotPresent","name":"seed-theme","resources":{"limits":{"memory":"128Mi"},"requests":{"cpu":"10m","memory":"32Mi"}},"volumeMounts":[{"mountPath":"/web","name":"web"},{"mountPath":"/theme-src","name":"theme-src","readOnly":true}]}]` | The seed-theme initContainer. Only copies branding assets when theme.enabled is true; otherwise it serves the image's own front end unmodified, still relocated to /web so the deployment shape is identical either way.  @schema items:   type: object   additionalProperties: true @schema |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.httpGet.path | string | `"/health"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.periodSeconds | int | `20` |  |
| livenessProbe.timeoutSeconds | int | `3` |  |
| persistence | object | `{"data":{"enabled":false,"mountPath":"/data"}}` | SQLite on a persistent volume rather than a database operator cluster. LLDAP is commonly the identity source of truth for everything else, so every component between it and its data is a component that can lock everyone out; SQLite is LLDAP's own default, runs in ~15 MiB, and removes an entire extra operator and network hop from the auth path.  Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  WARNING: `backup: true` is not optional once enabled. The directory is not reconstructible from git: passwords are hashed with a server-side key and users can change them without anything being written back to a repo. |
| podAnnotations | object | `{"checksum/theme":"{{ .Values.theme.data | toYaml | sha256sum }}"}` | Roll the pod when any branding file changes. Without this the ConfigMap updates and nothing happens: seed-theme only runs at pod start, so the running server keeps serving the previously copied assets indefinitely. |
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
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe | object | `{"failureThreshold":20,"httpGet":{"path":"/health","port":"http"},"periodSeconds":3,"timeoutSeconds":2}` | -------------------------------------------------------------------------  WARNING: `/health` is used, NOT `/`. They are not equivalent - the frontend is served by a catch-all that answers 200 for ANY path, so a probe on `/` cannot distinguish "serving" from "serving a 404". `/health` is a dedicated route in lldap's own source and is the endpoint lldap's own healthcheck hits. |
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
