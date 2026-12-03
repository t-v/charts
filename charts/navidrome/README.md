# navidrome

![Version: 0.1.1](https://img.shields.io/badge/Version-0.1.1-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-navidrome)](https://artifacthub.io/packages/search?repo=t-v-charts-navidrome)

Self-hosted music streaming server with a Subsonic-compatible API

**Homepage:** <https://www.navidrome.org/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/navidrome/navidrome>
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
| env[0].name | string | `"ND_LOGLEVEL"` |  |
| env[0].value | string | `"info"` |  |
| env[1].name | string | `"ND_MUSICFOLDER"` |  |
| env[1].value | string | `"/music"` |  |
| env[2].name | string | `"ND_DATAFOLDER"` |  |
| env[2].value | string | `"/config"` |  |
| env[3].name | string | `"ND_CACHEFOLDER"` |  |
| env[3].value | string | `"/cache"` |  |
| env[4].name | string | `"ND_ENABLEINSIGHTSCOLLECTOR"` |  |
| env[4].value | string | `"false"` |  |
| env[5] | object | `{"name":"ND_EXTAUTH_USERHEADER","value":""}` | Navidrome has NO OIDC - SSO here means trusted-header auth behind a forward-auth proxy (e.g. Authelia's ExtAuthz), with the proxy doing the actual authenticating. Disabled by default: a consuming GitOps repo enabling this MUST also set ND_EXTAUTH_TRUSTEDSOURCES (a CIDR, not a bare IP - validateIPAgainstList silently ignores anything that fails net.ParseCIDR) and ND_EXTAUTH_LOGOUTURL (an absolute URL - Navidrome REFUSES TO START on a relative path).  WARNING: THIS IS THE ENABLE SWITCH, NOT JUST A FILTER. Empty is the default and means external auth is entirely OFF - so leaving the header name set while ND_EXTAUTH_TRUSTEDSOURCES is empty does not loosen anything, it silently disables SSO. Fail-closed. |
| env[6].name | string | `"ND_EXTAUTH_TRUSTEDSOURCES"` |  |
| env[6].value | string | `""` |  |
| env[7].name | string | `"ND_EXTAUTH_LOGOUTURL"` |  |
| env[7].value | string | `""` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/navidrome/navidrome","tag":""}` | The Navidrome image. See https://github.com/navidrome/navidrome/pkgs/container/navidrome. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: disable the gateway's response timeout on this route (`timeouts.request: 0s` per path) if streaming through it. Navidrome's own web player and any Subsonic client can hold a request open past a typical 15s gateway timeout. |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config and database storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override. SQLite WAL mode needs a volume with coherent POSIX locking - avoid NFS if possible, which can stall writes and playback requests under load.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| resources | object | `{"limits":{"memory":"512Mi"},"requests":{"cpu":"10m","memory":"320Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"navidrome"` |  |
| services.main.ports[0].port | int | `4533` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"Recreate"` |  |
| volumeMounts | list | `[]` | Mount points matching `volumes` above. |
| volumes | list | `[]` | Library/download volumes. Empty by default - a consuming GitOps repo mounts its own media share here through its own values override. |
