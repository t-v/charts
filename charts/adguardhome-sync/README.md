# adguardhome-sync

![Version: 0.2.7](https://img.shields.io/badge/Version-0.2.7-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-adguardhome-sync)](https://artifacthub.io/packages/search?repo=t-v-charts-adguardhome-sync)

Replicates AdGuard Home configuration from one authoritative instance to one or more replicas

**Homepage:** <https://github.com/bakito/adguardhome-sync>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/bakito/adguardhome-sync>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| args | list | `["run","--config","/config/adguardhome-sync.yaml"]` | Reads its config from the mounted file rather than environment variables. |
| autoscaling | object | `{"enabled":false}` | Must stay disabled: see replicaCount above. |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/bakito/adguardhome-sync","tag":""}` | The adguardhome-sync image. See https://github.com/bakito/adguardhome-sync/pkgs/container/adguardhome-sync. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default, and should stay that way for most deployments - the API is basic-auth only with no read-only mode, so anything that reaches it can rewrite every AdGuard instance it manages. Reach it deliberately instead:   kubectl port-forward -n <namespace> svc/<release-name> 8181:8181 |
| livenessProbe | object | `{"failureThreshold":5,"httpGet":{"path":"/livez","port":"http"},"initialDelaySeconds":20,"periodSeconds":30,"timeoutSeconds":10}` | /livez and /readyz are the only endpoints exempt from the API's basic auth (along with /healthz, /liveness, /readiness and /) - everything else would 401 and restart the pod forever. |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage. Disabled by default - a consuming GitOps repo should promote this to a real NFS-backed or Longhorn-backed PV through its own values override, since the config file holds admin credentials for every AdGuard instance this syncs and should not be templated into a public chart's values. See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| readinessProbe | object | `{"failureThreshold":3,"httpGet":{"path":"/readyz","port":"http"},"initialDelaySeconds":15,"periodSeconds":60,"timeoutSeconds":10}` | /readyz reports 503 unless the origin AND every replica are in "success" state, so NotReady here means "sync is failing", not "the process is broken". Nothing routes traffic to this pod, so NotReady costs nothing and makes a silent sync failure (bad credentials, unreachable instance) visible in `kubectl get pods`. |
| replicaCount | int | `1` | Only one replica of THIS pod: two would double every sync run against the same origin/replica targets. Must stay 1 - `autoscaling` below must stay disabled for the same reason. |
| resources | object | `{"limits":{"memory":"128Mi"},"requests":{"cpu":"10m","memory":"32Mi"}}` | Idle almost always; it wakes on the cron schedule in the config file, syncs, and goes back to sleep. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":8181,"protocol":"TCP","targetPort":8181}],"type":"ClusterIP"}}` | Service configuration. The sync API (status/manual trigger) only - no DNS traffic goes through this Service. |
| strategyType | string | `"Recreate"` | The config lives on a shared volume when `persistence` is enabled below - never run two versions of this pod at once against it. |
