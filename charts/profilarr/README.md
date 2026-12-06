# profilarr

![Version: 0.1.6](https://img.shields.io/badge/Version-0.1.6-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

Configuration management platform for Radarr/Sonarr - quality profiles and custom formats, synced from a PCD-format git repo

**Homepage:** <https://dictionarry.dev>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/Dictionarry-Hub/profilarr>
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
| autoscaling | object | `{"enabled":false,"maxReplicas":1,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Must stay disabled: see replicaCount above. |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1] | object | `{"name":"ORIGIN","value":"http://localhost:6868"}` | ORIGIN is REQUIRED behind most reverse proxies/gateways and is the most likely thing to break. Profilarr is a SvelteKit app, and SvelteKit rejects any form POST whose Origin header does not match the server's own idea of its URL ("Cross-site POST form submissions are forbidden"). Without this the UI loads fine and then every save silently 403s. Must match the ingress host, scheme included. A consuming GitOps repo overrides this to its real public URL. |
| env[2] | object | `{"name":"PARSER_HOST","value":"localhost"}` | Parser sidecar, see extraContainers below. Same pod, so localhost. |
| env[3].name | string | `"PARSER_PORT"` |  |
| env[3].value | string | `"5000"` |  |
| extraContainers | list | `[{"image":"{{ include \"common.imageRef\" (dict \"ctx\" $ \"key\" \"parser\") }}","imagePullPolicy":"IfNotPresent","name":"parser","ports":[{"containerPort":5000,"name":"parser","protocol":"TCP"}],"resources":{"limits":{"memory":"512Mi"},"requests":{"cpu":"10m","memory":"64Mi"}}}]` | Optional C# parser used for custom-format and quality-profile testing. Linking, syncing and everything else works without it; it only powers the "test a release against this format" feature. Runs in the same pod so it needs no Service of its own and is not reachable from outside.  @schema items:   type: object   additionalProperties: true @schema |
| extraImages.parser | object | `{"repository":"ghcr.io/dictionarry-hub/profilarr-parser","tag":"latest"}` | The optional C# parser sidecar, see extraContainers below. Upstream only publishes a floating `latest` tag for it - `updateStrategy: digest` (common's own default for every extraImages entry) resolves that to a real pin written back to git, which is the only way to turn a floating tag into something reproducible. |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/dictionarry-hub/profilarr","tag":""}` | The profilarr image. See https://github.com/Dictionarry-Hub/profilarr/pkgs/container/profilarr. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  Profilarr enforces its own authentication (AUTH defaults to "on"; unauthenticated API calls return 401 and the UI redirects to /auth/login) - worth knowing before exposing this, since it stores API keys for every *arr instance and can rewrite their entire configuration. |
| livenessProbe | object | `{"failureThreshold":5,"httpGet":{"path":"/","port":"http"},"initialDelaySeconds":30,"periodSeconds":30,"timeoutSeconds":10}` | "/" is the web UI. There is no documented dedicated health endpoint, and with AUTH on the app still serves the login page unauthenticated, so this is a valid liveness signal without needing credentials. |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Holds the SQLite database, linked PCD databases (git clones) and all profile state - the whole application state. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override. |
| podSecurityContext | object | `{}` |  |
| readinessProbe.failureThreshold | int | `5` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `15` |  |
| readinessProbe.periodSeconds | int | `20` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| replicaCount | int | `1` | Single writer against a SQLite DB. More than one replica corrupts it. |
| resources | object | `{"limits":{"memory":"1Gi"},"requests":{"cpu":"10m","memory":"384Mi"}}` | Deno/SvelteKit runtime plus a .NET parser sidecar. Mostly idle; spikes while cloning databases or running a sync against the *arr apps. Deliberately NO cpu limit: CFS throttling starves health handlers and surfaces as mysterious probe failures rather than as slowness. |
| securityContext | object | `{}` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `6868` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.ports[0].targetPort | int | `6868` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` |  |
| tolerations | list | `[]` |  |
