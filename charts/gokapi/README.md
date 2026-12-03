# gokapi

![Version: 0.1.1](https://img.shields.io/badge/Version-0.1.1-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-gokapi)](https://artifacthub.io/packages/search?repo=t-v-charts-gokapi)

Self-hosted file sharing with expiring download links

**Homepage:** <https://gokapi.readthedocs.io/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/Forceu/Gokapi>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| autoscaling.enabled | bool | `false` |  |
| configMaps | object | `{"config":{"data":{"config.json":"{\n  \"Authentication\": {\n    \"Method\": 1,\n    \"SaltAdmin\": \"__SALT_ADMIN__\",\n    \"SaltFiles\": \"__SALT_FILES__\",\n    \"Username\": \"admin@example.com\",\n    \"HeaderKey\": \"\",\n    \"OauthProvider\": \"https://auth.example.com\",\n    \"OAuthClientId\": \"gokapi\",\n    \"OAuthClientSecret\": \"__OAUTH_CLIENT_SECRET__\",\n    \"OauthGroupScope\": \"groups\",\n    \"OAuthRecheckInterval\": 12,\n    \"OAuthGroups\": [\"admins\", \"users\"],\n    \"OnlyRegisteredUsers\": false\n  },\n  \"Port\": \":53842\",\n  \"ServerUrl\": \"https://gokapi.example.com/\",\n  \"RedirectUrl\": \"https://gokapi.example.com/admin\",\n  \"PublicName\": \"Gokapi\",\n  \"DataDir\": \"/app/data\",\n  \"DatabaseUrl\": \"sqlite:///app/data/gokapi.sqlite\",\n  \"ConfigVersion\": 22,\n  \"MaxFileSizeMB\": 20480,\n  \"MaxMemory\": 50,\n  \"ChunkSize\": 45,\n  \"MaxParallelUploads\": 4,\n  \"Encryption\": {\n    \"Level\": 0,\n    \"Cipher\": null,\n    \"Salt\": \"\",\n    \"Checksum\": \"\",\n    \"ChecksumSalt\": \"\"\n  },\n  \"UseSsl\": false,\n  \"PicturesAlwaysLocal\": false,\n  \"SaveIp\": true,\n  \"IncludeFilename\": true\n}\n"}}}` | THE CONFIGURATION, AS CODE.  This is the whole of Gokapi's config.json. Gokapi has no environment variables for any OAuth setting (internal/environment/Environment.go reads none), so the file is the only declarative surface. The `render-config` init container below copies it into /app/config and substitutes three placeholders:    __OAUTH_CLIENT_SECRET__  from a Secret (see the env entry below)   __SALT_ADMIN__           generated once, kept in /app/data/.gokapi-salts   __SALT_FILES__           generated once, kept in /app/data/.gokapi-salts  Field-by-field notes (JSON cannot carry comments) - this file ships with example.com placeholders; a consuming GitOps repo replaces every field through its own values override, but the REASONING for each field's shape does not change between deployments even though the concrete values (hostnames, identity provider, usernames) do:    Authentication.Method 1          OAuth2 / OpenID Connect.   Authentication.Username          ⚠️ the SUPER-ADMIN. In OIDC mode                                    Gokapi names users by their EMAIL                                    claim, so this must equal the                                    super-admin's real email address                                    exactly, or they log in as a                                    brand-new ordinary user while the                                    real super-admin account sits                                    unreachable.   OauthProvider                    ⚠️ NO trailing slash. go-oidc                                    compares it byte-for-byte with the                                    discovery `issuer`. A provider with                                    no fixed issuer (one that answers                                    with the request host) needs this to                                    match that host's own canonical form                                    exactly.   OAuthClientId / OAuthClientSecret the registered OIDC client.   OauthGroupScope "groups"         Gokapi uses this string as BOTH the                                    scope it requests and the claim it                                    reads, from /userinfo                                    (provider.UserInfo in oauth/Oauth.go)                                    - the identity provider must serve                                    the groups claim from THAT endpoint,                                    not only in the ID token.   OAuthGroups                     The group(s) allowed to log in at                                    all. Only Authentication.Username is                                    super-admin - everyone else in these                                    groups gets an ordinary account (own                                    uploads, shares, file requests; no                                    API menu, see env below).   OAuthRecheckInterval 12          HOURS. After this the session                                    expires and Gokapi silently re-runs                                    the OIDC flow with prompt=none; while                                    the identity provider's own session                                    is alive this is invisible. Without                                    one, a v2.2.4-era Gokapi retries with                                    prompt=consent (oauth/Oauth.go                                    isLoginRequired), so a fresh login                                    shows a consent screen once.   OnlyRegisteredUsers false        A member of an allowed OAuthGroups                                    entry logging in for the first time                                    gets an ordinary (non-admin) Gokapi                                    account. The OAuthGroups gate above                                    already limits who that can be.   Port ":53842"                   bind ALL interfaces.                                    "127.0.0.1:53842" is the setup                                    wizard's "bind to localhost" option                                    and would be unreachable from the                                    Service.   ServerUrl                       every share link is built from this.                                    Must end in "/" - Gokapi appends                                    "oauth-callback" to it to form the                                    OIDC redirect_uri.   RedirectUrl                     where a bare visit to the host is                                    sent.   DatabaseUrl                     absolute path, on the data PVC.   ConfigVersion 22                CurrentConfigVersion as of v2.2.4                                    (verified by running that image). A                                    newer image upgrades it in memory and                                    rewrites config.json in the                                    (writable) emptyDir; the next start                                    re-renders from this ConfigMap and                                    the upgrade simply runs again. If a                                    future release raises                                    minConfigVersion past what is set                                    here, the pod fails loudly with                                    "Please update to version X" - bump                                    this then.   MaxFileSizeMB 20480              20 GiB per file - size the `data`                                    persistent volume above accordingly.   ChunkSize 45 / MaxMemory 50      upstream defaults.   MaxParallelUploads 4             upstream default when unset. HTTP/2                                    has no six-connection-per-origin                                    limit the way HTTP/1.1 does, so this                                    matters less behind a gateway that                                    speaks HTTP/2 to browsers.   Encryption.Level 0               none. Enabling it later is a one-way                                    door (keys live in the DB) - do it                                    deliberately.   SaveIp true                     log the downloader's IP. This is                                    personal data under GDPR if                                    strangers download - turn it off if                                    that matters for a given deployment.   IncludeFilename true            /d/<id>/<name> links instead of                                    /d?id=<id>. Gokapi ignores the name                                    part when serving.  ⚠️ Edits here reach the pod on the next sync (checksum/config rolls it), and they OVERWRITE anything changed through Gokapi's own `--reconfigure` wizard. Treat this file as authoritative; do not reconfigure in-pod. |
| enableServiceLinks | bool | `false` |  |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1].name | string | `"GOKAPI_CONFIG_DIR"` |  |
| env[1].value | string | `"/app/config"` |  |
| env[2].name | string | `"GOKAPI_DATA_DIR"` |  |
| env[2].value | string | `"/app/data"` |  |
| env[3].name | string | `"GOKAPI_LOG_STDOUT"` |  |
| env[3].value | string | `"true"` |  |
| env[4].name | string | `"GOKAPI_DISABLE_API_MENU"` |  |
| env[4].value | string | `"true"` |  |
| env[5].name | string | `"GOKAPI_TRUSTED_PROXIES"` |  |
| env[5].value | string | `"10.0.0.0/8"` |  |
| env[6].name | string | `"GOKAPI_DISABLE_DOCKER_TRUSTED_PROXY"` |  |
| env[6].value | string | `"true"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"mirror.gcr.io/f0rc3/gokapi","tag":""}` | The Gokapi image. See https://hub.docker.com/r/f0rc3/gokapi. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  config.json's ServerUrl (below) must end in "/" - Gokapi appends "oauth-callback" to it to form the OIDC redirect_uri - and every generated share link is built from it, so it can only ever name ONE host, matching whatever single hostname is configured here. |
| initContainers[0].args[0] | string | `"set -eu\numask 077\n# The secret is pasted into JSON and into a sed replacement, so\n# restrict it to characters that are inert in both.\ncase \"$OAUTH_CLIENT_SECRET\" in\n  ''|*[!A-Za-z0-9._~-]*)\n    echo \"render-config: the OAuth client secret is empty or contains characters outside [A-Za-z0-9._~-]\" >&2\n    exit 1 ;;\nesac\n# Salts are generated ONCE and then kept with the data they\n# belong to. Gokapi otherwise invents new random ones on every\n# start (and warns).\nsalts=/app/data/.gokapi-salts\nif [ ! -s \"$salts\" ]; then\n  a=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 30)\n  f=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 30)\n  printf 'SALT_ADMIN=%s\\nSALT_FILES=%s\\n' \"$a\" \"$f\" > \"$salts\"\n  echo \"render-config: generated $salts\"\nfi\n# Read with sed rather than sourcing: the file is on a volume,\n# not in git.\nSALT_ADMIN=$(sed -n 's/^SALT_ADMIN=\\([A-Za-z0-9]*\\)$/\\1/p' \"$salts\")\nSALT_FILES=$(sed -n 's/^SALT_FILES=\\([A-Za-z0-9]*\\)$/\\1/p' \"$salts\")\n[ ${#SALT_ADMIN} -ge 20 ] && [ ${#SALT_FILES} -ge 20 ] || {\n  echo \"render-config: $salts is malformed; delete it to regenerate\" >&2; exit 1; }\nsed -e \"s|__OAUTH_CLIENT_SECRET__|$OAUTH_CLIENT_SECRET|\" \\\n    -e \"s|__SALT_ADMIN__|$SALT_ADMIN|\" \\\n    -e \"s|__SALT_FILES__|$SALT_FILES|\" \\\n    /config-src/config.json > /app/config/config.json\nif grep -q '__[A-Z_]*__' /app/config/config.json; then\n  echo \"render-config: unreplaced placeholder left in config.json\" >&2; exit 1\nfi\necho \"render-config: wrote /app/config/config.json\"\n"` |  |
| initContainers[0].command[0] | string | `"/bin/sh"` |  |
| initContainers[0].command[1] | string | `"-c"` |  |
| initContainers[0].env[0].name | string | `"OAUTH_CLIENT_SECRET"` |  |
| initContainers[0].env[0].value | string | `""` |  |
| initContainers[0].image | string | `"{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}"` |  |
| initContainers[0].imagePullPolicy | string | `"IfNotPresent"` |  |
| initContainers[0].name | string | `"render-config"` |  |
| initContainers[0].resources.limits.memory | string | `"64Mi"` |  |
| initContainers[0].resources.requests.cpu | string | `"10m"` |  |
| initContainers[0].resources.requests.memory | string | `"16Mi"` |  |
| initContainers[0].securityContext.allowPrivilegeEscalation | bool | `false` |  |
| initContainers[0].securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| initContainers[0].securityContext.readOnlyRootFilesystem | bool | `true` |  |
| initContainers[0].volumeMounts[0].mountPath | string | `"/config-src"` |  |
| initContainers[0].volumeMounts[0].name | string | `"config-src"` |  |
| initContainers[0].volumeMounts[0].readOnly | bool | `true` |  |
| initContainers[0].volumeMounts[1].mountPath | string | `"/app/config"` |  |
| initContainers[0].volumeMounts[1].name | string | `"config"` |  |
| initContainers[0].volumeMounts[2].mountPath | string | `"/app/data"` |  |
| initContainers[0].volumeMounts[2].name | string | `"data"` |  |
| initContainers[1] | object | `{"args":["set -eu\nmarker=/app/data/.gokapi-superadmin-bootstrapped\nif [ -f \"$marker\" ]; then\n  echo \"bootstrap-admin: already done ($marker exists)\"\n  exit 0\nfi\npw=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 48)\n/app/gokapi --deployment-password \"$pw\"\ntouch \"$marker\"\necho \"bootstrap-admin: super-admin created\"\n"],"command":["/bin/sh","-c"],"env":[{"name":"GOKAPI_CONFIG_DIR","value":"/app/config"},{"name":"GOKAPI_DATA_DIR","value":"/app/data"}],"image":"{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}","imagePullPolicy":"IfNotPresent","name":"bootstrap-admin","resources":{"limits":{"memory":"256Mi"},"requests":{"cpu":"10m","memory":"32Mi"}},"securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true},"volumeMounts":[{"mountPath":"/app/config","name":"config"},{"mountPath":"/app/data","name":"data"}]}` | deployment-password is upstream's documented non-interactive path (docs: Automatic Deployment): it connects the database, creates the super-admin named by Authentication.Username, and exits 0.  The password it sets is never usable - in OIDC mode /login redirects straight to /oauth-login - so a throwaway random value is correct, and it is not logged or stored anywhere.  Guarded by a marker on the PVC rather than run every start, because each run also deletes the super-admin's sessions (a forced logout on every restart). Deleting the marker is the documented way to re-run it, e.g. after changing Authentication.Username - it renames the existing super-admin. |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.periodSeconds | int | `20` |  |
| livenessProbe.timeoutSeconds | int | `3` |  |
| persistence | object | `{"data":{"accessModes":["ReadWriteOnce"],"enabled":false,"mountPath":"/app/data"}}` | /app/data holds EVERYTHING stateful: the SQLite database (users, API keys, file metadata, file requests, sessions), the uploaded files themselves, in-flight chunk temp files (Gokapi sets TMPDIR to the data dir in Docker), log.txt, and the two files the init containers keep (.gokapi-salts and the bootstrap marker). The database and the files are only meaningful together - links in one point at blobs in the other - so they share one volume rather than being split.  ⚠️ Use block storage (Longhorn or similar), NOT NFS: SQLite over NFS is a well-documented source of corruption, since NFS does not provide the POSIX file locking SQLite's journal mode depends on.  Size this relative to `MaxFileSizeMB` in configMaps.config below: an upload in flight needs its chunks plus the assembled file, so leave room for at least one maximum-size upload alongside the rest of the working set.  Disabled by default - a consuming GitOps repo should enable this through its own values override. |
| podAnnotations."sin.ipv64.de/credential-generation" | string | `"1"` |  |
| podAnnotations.checksum/config | string | `"{{ toYaml .Values.configMaps | sha256sum }}"` |  |
| podSecurityContext.fsGroup | int | `1000` |  |
| podSecurityContext.fsGroupChangePolicy | string | `"OnRootMismatch"` |  |
| podSecurityContext.runAsGroup | int | `1000` |  |
| podSecurityContext.runAsNonRoot | bool | `true` |  |
| podSecurityContext.runAsUser | int | `1000` |  |
| podSecurityContext.seccompProfile.type | string | `"RuntimeDefault"` |  |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `3` |  |
| replicaCount | int | `1` |  |
| resources.limits.memory | string | `"1Gi"` |  |
| resources.requests.cpu | string | `"50m"` |  |
| resources.requests.memory | string | `"64Mi"` |  |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| securityContext.privileged | bool | `false` |  |
| securityContext.readOnlyRootFilesystem | bool | `true` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `53842` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe.failureThreshold | int | `30` |  |
| startupProbe.httpGet.path | string | `"/"` |  |
| startupProbe.httpGet.port | string | `"http"` |  |
| startupProbe.periodSeconds | int | `3` |  |
| startupProbe.timeoutSeconds | int | `2` |  |
| strategyType | string | `"Recreate"` |  |
| volumeMounts[0].mountPath | string | `"/app/config"` |  |
| volumeMounts[0].name | string | `"config"` |  |
| volumes[0].configMap.name | string | `"gokapi-config"` |  |
| volumes[0].name | string | `"config-src"` |  |
| volumes[1].emptyDir.sizeLimit | string | `"1Mi"` |  |
| volumes[1].name | string | `"config"` |  |
