# ddns-updater

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-ddns-updater)](https://artifacthub.io/packages/search?repo=t-v-charts-ddns-updater)

Dynamic DNS updater for many providers in one pod, with a status web UI

**Homepage:** <https://github.com/qdm12/ddns-updater>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/qdm12/ddns-updater>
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
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1] | object | `{"name":"CONFIG_FILEPATH","value":"/config/config.json"}` | The config is mounted READ-ONLY from a Secret, so it cannot live in the data directory: ddns-updater also writes updates.json next to it, and pointing both at the same path fails every cycle with "ERROR opening file: open /updater/data/updates.json: read-only file system". Config on its own read-only mount, data directory on a writable emptyDir - see `volumes`/`volumeMounts` below. |
| env[2].name | string | `"DATADIR"` |  |
| env[2].value | string | `"/updater/data"` |  |
| env[3] | object | `{"name":"PERIOD","value":"5m"}` | How often to re-check the public IP. 5m is well inside every provider's tolerance and means a real IP change is corrected quickly. |
| env[4] | object | `{"name":"PUBLICIP_HTTP_PROVIDERS","value":"ipify"}` | Resolve the public IP over HTTPS, not DNS. If cluster DNS is ever intermittently unreliable, resolving a provider hostname over it on every cycle turns each failed lookup into a lost update. Fetching a public IP-echo service (ipify, by default here) over HTTPS and caching the address means a transient DNS fault no longer costs an update cycle. |
| env[5] | object | `{"name":"RESOLVER_ADDRESS","value":"1.1.1.1:53"}` | ⚠️ Set this to a PUBLIC resolver, not an in-cluster one, if this instance's own domain is ever rewritten by an internal DNS server (a common split-horizon pattern: an internal resolver answers an app's own public hostname with the cluster's internal gateway address, so local clients reach it directly instead of hairpinning out and back). If ddns-updater resolves its own record through that same internal resolver to check whether an update is needed, it sees the internal address, compares it to the real public address, concludes the record is stale, and rewrites it EVERY CYCLE forever - against a provider that rate-limits updates. Pointing the resolver at a public server instead makes the comparison meaningful, and also means this pod's own updates do not depend on cluster DNS being healthy. |
| env[6] | object | `{"name":"IPV6_PREFIX","value":"/128"}` | IPv4 only by default. Set to a real prefix length only if this instance's own domains also need an AAAA record maintained. |
| env[7].name | string | `"LOG_LEVEL"` |  |
| env[7].value | string | `"info"` |  |
| env[8].name | string | `"LOG_CALLER"` |  |
| env[8].value | string | `"hidden"` |  |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"mirror.gcr.io/qmcgaw/ddns-updater"` |  |
| image.tag | string | `""` |  |
| ingress | object | `{"enabled":false,"hosts":[]}` | Status UI - worth publishing, because it is the ONLY place the current state is visible. ddns-updater logs only when it CHANGES something, so once a record is correct the logs go quiet and a healthy updater looks identical to a dead one in `kubectl logs`. The UI shows each record's current value, when it last changed and the last error.  ⚠️ It has NO authentication of its own, and it displays every domain this instance answers for. Put an auth proxy (Authelia ExtAuthz or equivalent) in front before enabling this - it is read-only (the UI cannot edit records or credentials), so the exposure is disclosure, not control, but disclosure of every domain and its current DNS state is still worth gating. |
| livenessProbe.failureThreshold | int | `5` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `10` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| podSecurityContext | object | `{"runAsGroup":1000,"runAsUser":1000}` | The image runs as uid 1000 and only ever READS the mounted config, so no fsGroup or chown is needed - which is why this can sit on a secret mount rather than needing a writable volume. |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `5` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources.limits.memory | string | `"128Mi"` |  |
| resources.requests.cpu | string | `"10m"` |  |
| resources.requests.memory | string | `"32Mi"` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8000` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` | Recreate, not RollingUpdate. Two updaters briefly running together would both resolve and both PUT the same record - harmless, but it doubles the request rate against providers that rate-limit updates, for no benefit. |
| volumeMounts[0].mountPath | string | `"/config"` |  |
| volumeMounts[0].name | string | `"config"` |  |
| volumeMounts[0].readOnly | bool | `true` |  |
| volumeMounts[1].mountPath | string | `"/updater/data"` |  |
| volumeMounts[1].name | string | `"data"` |  |
| volumes | list | `[{"name":"config","secret":{"items":[{"key":"config.json","path":"config.json"}],"secretName":"ddns-updater-config"}},{"emptyDir":{},"name":"data"}]` | TWO separate mounts, deliberately. The config carries credentials inline, so it comes from a Secret and is read-only. But ddns-updater also writes updates.json into its DATA directory, and pointing both at the same path makes that write fail every cycle. Keeping them apart lets the credentials stay read-only while the app still has somewhere to write.  The data volume is an emptyDir rather than a PVC by default: updates.json is only a human-readable change history for the status UI, the DNS records themselves are the source of truth, and it is usually not worth a volume for it. History resets on restart.  `volumes.config.secret.secretName` must name a Secret a consuming GitOps repo provisions separately - see the warning at the top of this file. @schema items:   type: object   additionalProperties: true @schema |
