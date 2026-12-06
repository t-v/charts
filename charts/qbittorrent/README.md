# qbittorrent

![Version: 0.1.5](https://img.shields.io/badge/Version-0.1.5-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

BitTorrent client with a web UI

**Homepage:** <https://www.qbittorrent.org/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/qbittorrent/qBittorrent>
* <https://github.com/qbittorrent/docker-qbittorrent-nox>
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
| args[0] | string | `"rm -f /config/qBittorrent/config/lockfile /config/qBittorrent/config/ipc-socket 2>/dev/null\nexec /sbin/tini -g -- /entrypoint.sh\n"` |  |
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| command | list | `["/bin/sh","-c"]` | Clears a stale lock before qBittorrent starts, on EVERY container start.  This has to be in the main container's command, not an initContainer. An initContainer runs once per POD; when the qBittorrent container dies, Kubernetes restarts it inside the same pod and the initContainer does NOT run again - a container that dies holding the lock would otherwise restart against its own lock forever.  Safe here because this Deployment is replicas: 1 with strategyType Recreate, so no second instance can legitimately hold the lock.  `exec` matters: it replaces the shell so tini stays PID 1 and signals still reach qBittorrent. The image's entrypoint is   /sbin/tini -g -- /entrypoint.sh and that is reproduced exactly below. |
| env[0].name | string | `"QBTPUID_VERSION"` |  |
| env[0].value | string | `"latest"` |  |
| env[1].name | string | `"QBT_LEGAL_NOTICE"` |  |
| env[1].value | string | `"confirm"` |  |
| env[2].name | string | `"QBT_CONFIG_PATH"` |  |
| env[2].value | string | `"/config"` |  |
| env[3].name | string | `"QBT_DOWNLOADS_PATH"` |  |
| env[3].value | string | `"/downloads"` |  |
| env[4].name | string | `"QBT_TORRENTING_PORT"` |  |
| env[4].value | string | `"6881"` |  |
| env[5].name | string | `"QBT_WEBUI_PORT"` |  |
| env[5].value | string | `"8080"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/qbittorrent/docker-qbittorrent-nox","tag":""}` | The qbittorrent-nox image. See https://github.com/qbittorrent/docker-qbittorrent-nox/pkgs/container/docker-qbittorrent-nox. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| livenessProbe.failureThreshold | int | `5` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"},"temp-downloads":{"enabled":false,"mountPath":"/downloads"}}` | Claims, in the KEYED form (NOT the enabled-at-top-level shape, which means "one unnamed PVC for the whole chart" and cannot express a second claim). Both entries disabled by default - a consuming GitOps repo promotes them through its own values override.  WARNING: `temp-downloads` is in-flight download scratch space - fast local storage, not backed up, this is transient data by definition. `config` is session state (torrents, resume data, settings) and should be backed up. |
| podSecurityContext.fsGroup | int | `100` |  |
| podSecurityContext.runAsGroup | int | `100` |  |
| podSecurityContext.runAsUser | int | `99` |  |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources | object | `{"limits":{"memory":"4Gi"},"requests":{"cpu":"100m","memory":"512Mi"}}` | WARNING: this is a CEILING for a download burst, not a sizing of resting usage. Measuring an idle pod and fitting to it is a known mistake here - qBittorrent's own `memory_working_set_limit` is a config-file setting, not an enforced cgroup limit, and it does not cap real growth: heap tracks the download rate almost exactly and keeps climbing for as long as a burst lasts. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts, not as slowness. |
| securityContext.runAsGroup | int | `100` |  |
| securityContext.runAsUser | int | `99` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"bittorrent":{"ports":[{"name":"qbit-tcp","port":6881,"protocol":"TCP"},{"name":"qbit-udp","port":6881,"protocol":"UDP"}],"type":"ClusterIP"},"main":{"ports":[{"name":"http","port":8080,"protocol":"TCP"}],"type":"ClusterIP"}}` | Two Services: the web UI, and the BitTorrent listener for peer connections. A consuming GitOps repo exposing the BitTorrent port externally typically uses a NodePort or LoadBalancer here, since it is not an HTTP service and cannot go through a gateway/ingress. |
| startupProbe | object | `{"failureThreshold":30,"httpGet":{"path":"/","port":"http"},"periodSeconds":5}` | Probe timings are deliberate, not the chart's own earlier default of timeoutSeconds: 1.  WARNING: a slow /config filesystem (an NFS mount, for example) can take longer than a second to respond, and three of those in a row get the container SIGKILLed - qBittorrent leaves `lockfile` behind when it dies that way. Every restart after that sees the lock, decides another instance owns the config, and exits 0 within a second with NO log output at all, which reads like the container doing nothing rather than refusing to start.  The startupProbe absorbs a slow first read of the torrent state, and the wider liveness timeout stops a slow round-trip from being read as death. |
| strategyType | string | `"Recreate"` | Only one instance may own the /config lockfile and the resume data. |
| tolerations | list | `[]` |  |
| volumeMounts | list | `[{"mountPath":"/run","name":"run"}]` | Mount points matching `volumes` above. |
| volumes | list | `[{"emptyDir":{},"name":"run"}]` | Library/download volumes. A consuming GitOps repo mounts its own downloads share here through its own values override, in addition to the `run` scratch volume below.  @schema items:   required: [] @schema |
