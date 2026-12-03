# floppy

![Version: 0.1.1](https://img.shields.io/badge/Version-0.1.1-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-floppy)](https://artifacthub.io/packages/search?repo=t-v-charts-floppy)

Self-hosted media tracker and diary (Trakt / Letterboxd / TV Time alternative)

**Homepage:** <https://dannyvfilms.github.io/floppy>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/dannyvfilms/Floppy>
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
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| bootstrap | object | `{"command":["/bin/sh","-c"],"enabled":false,"env":[{"name":"DB_HOST","value":""},{"name":"DB_PORT","value":"5432"},{"name":"DB_NAME","value":""},{"name":"DB_USER","value":""},{"name":"DB_PASSWORD","value":""},{"name":"SECRET","value":""},{"name":"FLOPPY_WEBHOOK_TOKEN","value":""},{"name":"FLOPPY_WEBHOOK_USER","value":""},{"name":"PIN_SCRIPT","value":"import os\nimport sys\n\nfrom users.models import User\n\nusername = os.environ[\"FLOPPY_WEBHOOK_USER\"]\ntoken = os.environ[\"FLOPPY_WEBHOOK_TOKEN\"].strip()\n\nif not token:\n    sys.exit(\"FLOPPY_WEBHOOK_TOKEN is empty\")\n\nuser = User.objects.filter(username=username).first()\nif user is None:\n    # Expected on a freshly restored cluster: accounts are\n    # created by the first SSO login, so there is nobody to pin\n    # yet. Exit clean - failing here would leave the GitOps\n    # tooling permanently Degraded for a condition that resolves\n    # itself on its own. The next sync pins it.\n    print(\"user %r does not exist yet - nothing to pin\" % username)\n    raise SystemExit(0)\n\nif user.token == token:\n    print(\"token already pinned for %r\" % username)\n    raise SystemExit(0)\n\n# User.token is unique=True. Assigning a value another account\n# already holds would raise IntegrityError mid-save; say why\n# instead.\nif User.objects.filter(token=token).exclude(pk=user.pk).exists():\n    sys.exit(\"another account already holds this token - refusing\")\n\nuser.token = token\nuser.save(update_fields=[\"token\"])\nprint(\"pinned token for %r\" % username)\n"}],"image":"{{ .Values.image.repository }}:{{ .Values.image.tag }}","script":"set -eu\ncd /floppy\n\n# PostSync already implies a healthy Deployment, so the database is\n# up. This only covers the window where Postgres is failing over.\ni=1\nwhile [ \"$i\" -le 30 ]; do\n    if echo 'pass' | python manage.py shell >/dev/null 2>&1; then\n        break\n    fi\n    echo \"[$i/30] waiting for floppy's database\"\n    i=$((i + 1))\n    sleep 5\ndone\n\n# manage.py shell propagates the exit code - a SystemExit(\"message\")\n# from the script above fails the Job rather than logging and\n# returning 0.\npython manage.py shell -c \"$PIN_SCRIPT\"\n","ttlSecondsAfterFinished":3600}` | Pins a known user's API token to a fixed, reproducible value, so that an external webhook URL (e.g. a Jellyfin plugin pointed at Floppy's /webhook/jellyfin/<token>) can be committed to git.  Floppy generates users.User.token itself (a random token_urlsafe(24)) and exposes no API for reading or setting it - the webhook view looks up User.objects.get(token=...) directly. Reading the generated value out of Postgres by hand and sealing that works too, but leaves a cluster rebuilt from backup with a different token and a webhook URL that 401s - this bootstrap job makes the token itself reproducible instead.  ⚠️ Clicking "Regenerate" on Floppy's Integrations page breaks any webhook built against the old token. Nothing in Floppy reports it - the caller just starts getting 401s and tracking silently stops. The next sync of this job puts the pinned value back. Use a separate, unpinned App Token for anything else, which is what they are for - they are scoped and revocable one at a time.  Disabled by default - a consuming GitOps repo supplies real FLOPPY_WEBHOOK_TOKEN/FLOPPY_WEBHOOK_USER values (from a Secret) through its own values override before enabling this. |
| enableServiceLinks | bool | `false` |  |
| env[0].name | string | `"PUID"` |  |
| env[0].value | string | `"1000"` |  |
| env[1].name | string | `"PGID"` |  |
| env[1].value | string | `"1000"` |  |
| env[2].name | string | `"SECRET"` |  |
| env[2].value | string | `"changeme-generate-a-real-random-value"` |  |
| env[3].name | string | `"DEMO_ACCOUNT_ENABLED"` |  |
| env[3].value | string | `"False"` |  |
| env[4].name | string | `"URLS"` |  |
| env[4].value | string | `"https://floppy.example.com"` |  |
| env[5].name | string | `"USE_X_FORWARDED_PROTO"` |  |
| env[5].value | string | `"True"` |  |
| env[6].name | string | `"USE_X_FORWARDED"` |  |
| env[6].value | string | `"True"` |  |
| env[7].name | string | `"BACKUP_DIR"` |  |
| env[7].value | string | `"/floppy/backups"` |  |
| extraImages.dependencyWait.repository | string | `"mirror.gcr.io/library/busybox"` |  |
| extraImages.dependencyWait.tag | string | `"1.37"` |  |
| extraImages.redis.repository | string | `"quay.io/opstree/redis"` |  |
| extraImages.redis.tag | string | `"v7.0.15"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/dannyvfilms/floppy","tag":""}` | The Floppy image. See https://github.com/dannyvfilms/Floppy/pkgs/container/floppy.  ⚠️ The registry can lag GitHub releases - a GitHub tag does not always have a corresponding image tag yet. Check the tag actually resolves before bumping to a brand-new release. |
| ingress.enabled | bool | `false` |  |
| ingress.hosts | list | `[]` |  |
| livenessProbe.failureThreshold | int | `5` |  |
| livenessProbe.httpGet.httpHeaders[0].name | string | `"Host"` |  |
| livenessProbe.httpGet.httpHeaders[0].value | string | `"floppy.example.com"` |  |
| livenessProbe.httpGet.path | string | `"/ping/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `60` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| postgres | object | `{"enabled":false,"envPrefix":"DB_"}` | PostgreSQL. Floppy's docs are explicit that SQLite must NOT live on a network filesystem ("Do not put the SQLite file on a network filesystem such as NFS, SMB/CIFS, or a NAS share.") - it runs SQLite in WAL mode, which needs POSIX locking that NFS does not provide coherently. Postgres sidesteps that entirely.  Disabled by default - a consuming GitOps repo should enable this (and point storageClass/backup at real infrastructure) through its own values override. See `postgres` in the `common` library chart's values for the full shape.  ⚠️ Enabling `postgres.enabled` is NOT enough by itself. `env` is a plain array, which Helm REPLACES rather than merges - so a consuming values override must also replace the whole `env` list and add the five DB_* entries wired to CNPG's generated Secret (named `<fullname>-db-app`), each as `valueFrom: {secretKeyRef: {name: <fullname>-db-app, key: ...}}` for host/port/dbname/username/password. See `common.postgresEnv` in the `common` library chart for the exact shape - it cannot be `include`'d directly inside this array because values.yaml is parsed as YAML before any templating happens. |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.httpHeaders[0].name | string | `"Host"` |  |
| readinessProbe.httpGet.httpHeaders[0].value | string | `"floppy.example.com"` |  |
| readinessProbe.httpGet.path | string | `"/health/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `20` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| redis.enabled | bool | `true` |  |
| redis.envUrlName | string | `"REDIS_URL"` |  |
| redis.persistence | bool | `false` |  |
| resources | object | `{"limits":{"memory":"2Gi"},"requests":{"cpu":"50m","memory":"768Mi"}}` | Floppy reads its cgroup memory limit and sizes itself into standard / constrained / minimal tiers, so the limit here is a real tuning input rather than only a backstop. 2Gi keeps it in the standard tier. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8000` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| socialProviders | string | `"allauth.socialaccount.providers.openid_connect"` | SSO against an OIDC provider (Authelia, Authentik, etc.).  Floppy uses django-allauth. The provider block is a JSON document containing the client secret, so the whole thing should be supplied from a sealed/mounted Secret via SOCIALACCOUNT_PROVIDERS_FILE rather than an env var - the documented pattern for exactly this case.  Callback URL is /accounts/oidc/<provider_id>/login/callback/, where provider_id is the `provider_id` inside that JSON. It must match the redirect_uris entry on the OIDC client verbatim.  Floppy DOES implement PKCE (OAUTH_PKCE_ENABLED), so an OIDC client can safely be registered with require_pkce: true.  ⚠️ REGISTRATION is a single switch over BOTH signup paths, local and SSO - allauth's social signup delegates to the same account adapter (socialaccount/adapter.py -> get_account_adapter().is_open_for_signup()). So REGISTRATION=False is not "SSO only": it blocks SSO signup as well. A first SSO login would complete the entire OIDC exchange and then die on Floppy's "Sign Up Closed" page, which reads like an SSO fault and is not one - creating an account by hand does not help either, since allauth still runs the signup flow for a user with no linked SocialAccount.  ⚠️ SOCIALACCOUNT_ONLY is NOT what closes local signup. It was tried as the whole fix and it still published an open registration form: allauth only skips signup/ in its OWN urls.py, which Floppy overrides with its own CustomSignupView (always registered, unconditionally) - and the SOCIALACCOUNT_ONLY non-GET guard is on the login view, not the signup view. For signup it only hides the form fields, which looks identical to "closed" in a browser and is not a control. What it DOES do: the login guard is real, so local PASSWORD login returns 403 on POST - making SSO the only way to authenticate.  If the goal is "SSO-only, no open public registration", the actual fix is to leave REGISTRATION=True (so SSO signup keeps working) and close the local signup form at the REVERSE PROXY/GATEWAY layer instead - Floppy registers the signup URL unconditionally, so no app-level setting can close it while leaving SSO able to create accounts. |
| startupProbe.failureThreshold | int | `120` |  |
| startupProbe.httpGet.httpHeaders[0].name | string | `"Host"` |  |
| startupProbe.httpGet.httpHeaders[0].value | string | `"floppy.example.com"` |  |
| startupProbe.httpGet.path | string | `"/ping/"` |  |
| startupProbe.httpGet.port | string | `"http"` |  |
| startupProbe.periodSeconds | int | `5` |  |
| strategyType | string | `"Recreate"` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | Scheduled CSV exports and raw database snapshots, and Floppy's own OIDC/SSO secrets. Empty by default - a consuming GitOps repo mounts its own backup share and SSO secret through its own values override. |
