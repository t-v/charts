# rflood

![Version: 0.1.0](https://img.shields.io/badge/Version-0.1.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

rTorrent with the Flood web UI

**Homepage:** <https://hotio.dev/containers/rflood/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/hotio/rflood>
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
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1].name | string | `"PUID"` |  |
| env[1].value | string | `"99"` |  |
| env[2].name | string | `"PGID"` |  |
| env[2].value | string | `"100"` |  |
| env[3].name | string | `"UMASK"` |  |
| env[3].value | string | `"002"` |  |
| env[4].name | string | `"FLOOD_AUTH"` |  |
| env[4].value | string | `"true"` |  |
| extraImages.init | object | `{"repository":"mirror.gcr.io/busybox","tag":"latest"}` | busybox for the remove-stale-lock initContainer below. |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/hotio/rflood","tag":""}` | The rflood image. See https://github.com/hotio/rflood/pkgs/container/rflood. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| initContainers | list | `[{"command":["sh","-c","rm -f /config/session/rtorrent.lock"],"image":"{{ include \"common.imageRef\" (dict \"ctx\" $ \"key\" \"init\") }}","name":"remove-stale-lock","volumeMounts":[{"mountPath":"/config","name":"config"}]}]` | Clears a stale rTorrent session lock on every pod start. rTorrent leaves this file behind on an unclean shutdown, and a stale lock makes the next start refuse the session rather than resuming it.  @schema items:   type: object   additionalProperties: true @schema |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http-tcp"` |  |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage (rTorrent session, Flood settings). Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| podSecurityContext | object | `{}` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http-tcp"` |  |
| resources | object | `{"limits":{"memory":"704Mi"},"requests":{"cpu":"10m","memory":"288Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. |
| securityContext | object | `{}` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http-tcp","port":3000,"protocol":"TCP"},{"name":"http-udp","port":3000,"protocol":"UDP"}],"type":"ClusterIP"},"rtorrent":{"ports":[{"name":"rtorrent-tcp","port":50000,"protocol":"TCP"},{"name":"rtorrent-udp","port":50000,"protocol":"UDP"}],"type":"ClusterIP"}}` | Two Services: the Flood web UI, and the rTorrent listener for peer connections. A consuming GitOps repo exposing rTorrent externally typically uses a NodePort or LoadBalancer here, since it is not an HTTP service and cannot go through a gateway/ingress. |
| strategyType | string | `"Recreate"` | Only one instance may own the /config lockfile and session state. |
| tolerations | list | `[]` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | Library/download volumes. Empty by default - a consuming GitOps repo mounts its own downloads share here through its own values override. |
