# speedtest-tracker

![Version: 0.1.3](https://img.shields.io/badge/Version-0.1.3-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

Self-hosted internet speed test monitoring, scheduled runs via the Ookla Speedtest CLI

**Homepage:** <https://speedtest-tracker.dev/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/alexjustesen/speedtest-tracker>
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
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| dependencies | list | `[]` | Block startup until Postgres answers. Disabled by default - a consuming GitOps repo enabling its own Postgres should add an entry naming that Cluster's -rw service, e.g.:    dependencies:     - name: postgres       host: <release>-db-rw       port: 5432 |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[10].name | string | `"DB_USERNAME"` |  |
| env[10].value | string | `"speedtest"` |  |
| env[11].name | string | `"DB_PASSWORD"` |  |
| env[11].value | string | `"CHANGEME"` |  |
| env[12] | object | `{"name":"APP_URL","value":"http://localhost"}` | APP_URL/ASSET_URL must match the public URL EXACTLY - a mismatch breaks asset loading and CSRF-protected form submissions. A consuming GitOps repo overrides both to its real hostname. |
| env[13].name | string | `"ASSET_URL"` |  |
| env[13].value | string | `"http://localhost"` |  |
| env[14].name | string | `"SPEEDTEST_SCHEDULE"` |  |
| env[14].value | string | `"0 * * * *"` |  |
| env[15].name | string | `"PRUNE_RESULTS_OLDER_THAN"` |  |
| env[15].value | string | `"90"` |  |
| env[1].name | string | `"PUID"` |  |
| env[1].value | string | `"99"` |  |
| env[2].name | string | `"PGID"` |  |
| env[2].value | string | `"100"` |  |
| env[3] | object | `{"name":"APP_KEY","value":"base64:CHANGE_ME_GENERATE_A_REAL_KEY"}` | Application key. REQUIRED - Laravel refuses to start without one. Generate with `php artisan key:generate --show` from the running container, or any APP_KEY generator that produces a base64: value in the expected format. |
| env[4].name | string | `"DISPLAY_TIMEZONE"` |  |
| env[4].value | string | `"UTC"` |  |
| env[5].name | string | `"APP_TIMEZONE"` |  |
| env[5].value | string | `"UTC"` |  |
| env[6] | object | `{"name":"DB_CONNECTION","value":"pgsql"}` | Postgres connection. Disabled/placeholder by default - a consuming GitOps repo wires this at its own CNPG Cluster's generated Secret, or at a hand-run Postgres instance. Hand-mapped as separate DB_* vars rather than one DATABASE_URL, since this is the shape Laravel's own config/database.php reads natively. |
| env[7].name | string | `"DB_HOST"` |  |
| env[7].value | string | `"CHANGEME"` |  |
| env[8].name | string | `"DB_PORT"` |  |
| env[8].value | string | `"5432"` |  |
| env[9].name | string | `"DB_DATABASE"` |  |
| env[9].value | string | `"speedtest"` |  |
| extraImages.dependencyWait | object | `{"repository":"mirror.gcr.io/busybox","tag":"1.37"}` | busybox for the wait-for-postgres initContainer common.deployment injects from the `dependencies:` entry below. |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/linuxserver/speedtest-tracker","tag":""}` | The speedtest-tracker image. See https://github.com/linuxserver/docker-speedtest-tracker/pkgs/container/speedtest-tracker. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: Speedtest Tracker has no SSO of its own - see the admin-password initContainer below for how this chart handles the "forgot password, mail is unconfigured" lockout trap instead. |
| initContainers | list | `[]` | Admin password, made declarative. Disabled by default - a consuming GitOps repo enabling this must also set the matching env vars above.  WHY THIS EXISTS. Speedtest Tracker authenticates against a bcrypt hash in its own `users` table and nothing else - it has no SSO, and if mail.php is unconfigured the "forgot password" link sends nothing. That combination means a forgotten password locks the account out permanently, with the data intact and unreachable. Sealing the credential into git makes the account recoverable from the repository like everything else.  WARNING: AN initContainer, NOT a bootstrap PostSync hook - and that is a correctness decision, not a style one. Argo diffs live-vs-desired on NON-hook manifests, so a commit that only adds a hook renders no diff, no sync operation happens, and the hook never fires while the app sits Synced and Healthy. An initContainer is part of the Deployment, so it both triggers the sync and reruns on every pod start - the stronger guarantee anyway: the password is correct whenever the app is actually running, not merely at the moment someone last synced.  It runs AFTER the `dependencies:` wait above - common.deployment emits dependency waits first - so Postgres is already reachable by this point.  WARNING: THIS MAKES GIT AUTHORITATIVE. Changing the password in the app's own UI is reverted the next time the pod restarts.  WARNING: It only ever UPDATES an existing row; it will not create a user. If the address in the secret matches nothing it fails loudly - and because this is an initContainer, failing loudly means CrashLoopBackOff rather than a silent no-op. That is deliberate: a typo that quietly created a second admin account would be worse.  @schema items:   type: object   additionalProperties: true @schema |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.initialDelaySeconds | int | `30` |  |
| livenessProbe.periodSeconds | int | `10` |  |
| livenessProbe.successThreshold | int | `1` |  |
| livenessProbe.tcpSocket.port | string | `"http"` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override. |
| podSecurityContext | object | `{}` |  |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.initialDelaySeconds | int | `30` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.successThreshold | int | `1` |  |
| readinessProbe.tcpSocket.port | string | `"http"` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| resources | object | `{"limits":{"memory":"512Mi"},"requests":{"cpu":"10m","memory":"224Mi"}}` | Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts, not as slowness. |
| securityContext | object | `{}` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| serviceMonitors | object | `{"main":{"enabled":false,"interval":"60s","path":"/prometheus"}}` | Prometheus metrics. Disabled by default.  WARNING: the path is /prometheus. It is NOT /metrics, and it is NOT under /api - both return 404 on the live app. The exporter is switched on inside the app itself (`prometheus_enabled` in its settings table), not by an env var.  WARNING: these are GAUGES REFLECTING THE LATEST RESULT ONLY, republished unchanged until the next scheduled test. A 60s scrape interval therefore records the same value repeatedly between tests. Alert on the value itself; rate() and increase() over these series are meaningless. |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `80` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` |  |
| tolerations | list | `[]` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | Library/download volumes. Empty by default - a consuming GitOps repo mounts its own volumes here through its own values override (for example a TLS CA certificate for a Postgres connection requiring SSL). |
