# deluge

![Version: 0.1.4](https://img.shields.io/badge/Version-0.1.4-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-deluge)](https://artifacthub.io/packages/search?repo=t-v-charts-deluge)

Lightweight BitTorrent client with a web UI, daemon/client model

**Homepage:** <https://deluge-torrent.org/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/deluge-torrent/deluge>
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
| env[0].name | string | `"PUID"` |  |
| env[0].value | string | `"99"` |  |
| env[1].name | string | `"PGID"` |  |
| env[1].value | string | `"100"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/linuxserver/deluge","tag":""}` | The Deluge image. See https://github.com/linuxserver/docker-deluge/pkgs/container/deluge. |
| ingress | object | `{"enabled":false,"hosts":[],"service":"main"}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. `service: main` routes to the web UI - the only one of the three Services that makes sense behind an HTTP(S) gateway. |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| resources | object | `{"limits":{"memory":"512Mi"},"requests":{"cpu":"10m","memory":"128Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"daemon":{"ports":[{"name":"daemon","port":58846,"protocol":"TCP"}],"type":"ClusterIP"},"main":{"ports":[{"name":"http","port":8112,"protocol":"TCP"}],"type":"ClusterIP"},"torrent":{"ports":[{"name":"torrent-tcp","port":6881,"protocol":"TCP"},{"name":"torrent-udp","port":6881,"protocol":"UDP"}],"type":"ClusterIP"}}` | Service configuration. Deluge exposes three distinct ports: the web UI, the daemon port for remote clients (Thin Client / other UIs connecting to this instance), and the BitTorrent port itself.  The torrent Service is ClusterIP by default here - a consumer wanting inbound BitTorrent connections to actually reach this pod from the internet should override its type to NodePort (and set a real `nodePort`) or LoadBalancer, since neither works meaningfully behind a typical HTTP(S) gateway. |
| strategyType | string | `"Recreate"` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | Download/library volumes. Empty by default - a consuming GitOps repo mounts its own download share here through its own values override. |
