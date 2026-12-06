# synapse

![Version: 0.1.11](https://img.shields.io/badge/Version-0.1.11-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 1.161.0](https://img.shields.io/badge/AppVersion-1.161.0-informational?style=flat-square)

Synapse - the Matrix homeserver

**Homepage:** <https://element-hq.github.io/synapse>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/element-hq/synapse>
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
| args | list | see values.yaml | Entrypoint arguments. See the comment above for why `run` must come first and why `--config-path` is repeated. |
| autoscaling | object | `{"enabled":false,"maxReplicas":1,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Must be present even when false: common.deployment reads .Values.autoscaling.enabled with no nil guard.  And it should stay false permanently in any deployment. Synapse's main process is not horizontally scalable - running two replicas against one database corrupts the stream positions. Scaling out means the worker architecture, which is a different chart shape entirely.  A second, quieter reason once msc4108 is enabled: the QR sign-in rendezvous channel is held in PROCESS MEMORY, not in Postgres. Two replicas would split those sessions and QR logins would fail intermittently - the worst failure mode, because it looks like a flaky camera.  WARNING: autoscaling.enabled: true would REMOVE the `replicas:` field entirely and with it the maintenance switch above. |
| configMaps | object | see values.yaml | The full homeserver.yaml. See the inline comments in the source file for the reasoning behind each setting. |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| extraImages.dependencyWait.repository | string | `"mirror.gcr.io/library/busybox"` |  |
| extraImages.dependencyWait.tag | string | `"1.37"` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"ghcr.io/element-hq/synapse"` |  |
| image.tag | string | `""` |  |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: A LONG-POLL ENDPOINT LIVES HERE, AND A GENERIC GATEWAY REQUEST TIMEOUT WILL BREAK IT SILENTLY. `/_matrix/client/v3/sync` is a long poll: clients ask for `timeout=30000` and Synapse correctly holds the connection open for up to 30s, answering early only when something actually happens. If a consumer's gateway applies any route timeout shorter than that (many default to 15s), the gateway hangs up at the halfway point and the client sees a mysterious intermittent disconnect that looks client-side and is not. Set `ingress.hosts[].paths[].timeouts.request: 0s` (or a value comfortably above 30s) on the route this chart renders.  A consumer should also NOT put an ExtAuthz/forward-auth policy in front of this route. Matrix clients are not browsers: Element Desktop, Element on Android/iOS and every bot or bridge speak the client-server API with a bearer token and follow no redirect. Putting forward-auth in front of a homeserver breaks all of them at once, including Element Web itself, whose XHRs would get HTML back. Authentication happens INSIDE Synapse instead, via its own `password_config`/SSO provider configuration. |
| initContainers | list | see values.yaml | A single init container that renders the CNPG-generated password into Synapse's database config before the main container starts. See the comment above for why this cannot be an env var instead. @schema items:   type: object   additionalProperties: true @schema |
| integration.argocdImageUpdater.enabled | bool | `false` |  |
| livenessProbe | object | `{"httpGet":{"path":"/health","port":"http"},"initialDelaySeconds":30,"periodSeconds":30,"timeoutSeconds":10}` | /health is served on every HTTP listener regardless of the `resources` list, so it answers even though only the `client` resource is enabled by default. It is a static 200 - it says the reactor is alive, not that the database is happy, which is exactly what a liveness probe should test. |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"media":{"accessModes":["ReadWriteOnce"],"enabled":false,"mountPath":"/data","size":"20Gi"}}` | Media: uploaded images, avatars and thumbnails. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  WARNING: `mountPath` is the gate in common.persistenceVolumes - an entry without it creates the PVC and then never mounts it, which looks like a working deploy right up until a restart loses every upload.  WARNING: backup is worth enabling - this is not reconstructible from git or from the database: the events reference mxc:// URIs whose bytes live only here. |
| podAnnotations | object | see values.yaml | Rolls the pod whenever homeserver.yaml changes. Rendered through tpl by common.deployment. Without it a config edit syncs cleanly and Argo reports Synced while the running pod still serves the previous config. |
| podSecurityContext | object | `{"fsGroup":991}` | WARNING: fsGroup 991 is not cosmetic.  /start.py runs as root, then gosu's to 991:991 before exec'ing Synapse (it hardcodes that pair when it finds itself running as uid 0 and no UID env var is set). So the process that must write /data and read /secrets is 991, not root. fsGroup makes a freshly provisioned volume and the secret tmpfs group-owned by 991. |
| postgres | object | see values.yaml | Database (CloudNativePG). Disabled by default. common.postgres creates Cluster `<fullname>-db` and CNPG publishes the credentials as Secret `<fullname>-db-app`. They are never written down here. |
| readinessProbe.httpGet.path | string | `"/health"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `10` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| replicaCount | int | `1` | WARNING: MAINTENANCE SWITCH - 0 MEANS THE HOMESERVER IS DOWN.  Set to 0 ONLY for a planned migration, and put it back to 1 immediately after - this is the recommended way to stop this app without deleting it.  This depends on charts/common rendering `replicas:` with a real nil test rather than Helm's `default`, which fires on 0 because 0 is an empty value. Re-verify after touching either file, because the failure is completely silent - render with replicaCount=0 and confirm spec.replicas is 0, not 1. |
| resources | object | `{"limits":{"memory":"2Gi"},"requests":{"cpu":"100m","memory":"512Mi"}}` | Deliberately NO cpu limit - CFS throttling starves the health handlers and surfaces as mysterious probe failures and restarts rather than as slowness. |
| securityContext | object | `{}` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8008` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| startupProbe | object | `{"failureThreshold":30,"httpGet":{"path":"/health","port":"http"},"periodSeconds":10}` | First start runs the full schema migration against an empty database, which takes considerably longer than a normal boot. 30 * 10s of grace keeps the liveness probe from killing it half way through. |
| strategyType | string | `"Recreate"` | The media store is a ReadWriteOnce volume by default, so two pods can never overlap on it. RollingUpdate would try exactly that and deadlock on Multi-Attach. |
| tolerations | list | `[]` |  |
| volumeMounts[0].mountPath | string | `"/conf"` |  |
| volumeMounts[0].name | string | `"config"` |  |
| volumeMounts[0].readOnly | bool | `true` |  |
| volumeMounts[1].mountPath | string | `"/conf-rendered"` |  |
| volumeMounts[1].name | string | `"conf-rendered"` |  |
| volumeMounts[1].readOnly | bool | `true` |  |
| volumes | list | `[{"configMap":{"name":"synapse-config"},"name":"config"},{"emptyDir":{},"name":"conf-rendered"}]` | Disabled by default: a consuming GitOps repo supplies its own sealed secrets (signing key, macaroon/form/registration secrets) and appservice registrations through its own values override. See the notes above for which paths Synapse expects each one at.  WARNING: signing.key is not rotatable, whichever Secret ends up supplying it. It signs every event this server produces; regenerating it invalidates the signature on everything already in the database. Generate it ONCE, seal it, and treat losing it as losing the homeserver.  @schema items:   required: [] @schema |
