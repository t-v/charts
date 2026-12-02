# adguard

![Version: 0.3.0](https://img.shields.io/badge/Version-0.3.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-adguard)](https://artifacthub.io/packages/search?repo=t-v-charts-adguard)

Network-wide ad and tracker blocking DNS server with a web UI

**Homepage:** <https://github.com/AdguardTeam/AdGuardHome>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/AdguardTeam/AdGuardHome>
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
| image | object | `{"pullPolicy":"IfNotPresent","repository":"adguard/adguardhome","tag":""}` | The AdGuard Home image. See https://github.com/AdguardTeam/AdGuardHome/pkgs/container/adguardhome.  ⚠️ Pin to the OFFICIAL AdguardTeam image only. This chart's persistence layout (`/opt/adguardhome/conf` + `/opt/adguardhome/work`, see `persistence` below) and runtime user (root in-container, relying on the volume's own ownership) match the official image's entrypoint (`-c /opt/adguardhome/conf/AdGuardHome.yaml -w /opt/adguardhome/work`) and nothing else. A third-party rebuild that uses different paths or a non-root UID (for example `ghcr.io/11notes/adguard`, which expects `/adguard/etc/config.yaml` + `/adguard/var`) will silently ignore both mounts and boot on a throwaway default config instead of failing loudly. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration for the web UI. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  ⚠️ AdGuard Home's web UI has its own login, but putting an SSO ExtAuthz policy in front of it on a public hostname is still worth considering: the UI can rewrite every DNS rewrite/blocklist for the whole network. |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/opt/adguardhome/conf"},"work":{"enabled":false,"mountPath":"/opt/adguardhome/work"}}` | Config and work-directory storage. Disabled by default - a consuming GitOps repo should promote both to real persistent storage through its own values override, since AdGuard Home re-generates a throwaway default config (losing every DNS rewrite and blocklist) if either is backed only by the pod's ephemeral filesystem.  These paths are dictated by the official image's entrypoint arguments (see the warning on `image` above) - changing `mountPath` without matching the image's own `-c`/`-w` flags breaks persistence silently rather than failing to start.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| resources | object | `{"limits":{"memory":"512Mi"},"requests":{"cpu":"50m","memory":"256Mi"}}` | Sized from observed usage in a real deployment. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":3000,"protocol":"TCP"},{"name":"dns-udp","port":53,"protocol":"UDP","targetPort":53},{"name":"dns-tcp","port":53,"protocol":"TCP","targetPort":53},{"name":"dns-tls","port":853,"protocol":"UDP","targetPort":853},{"name":"dhcp","port":784,"protocol":"UDP","targetPort":784}],"type":"ClusterIP"}}` | Service configuration. AdGuard Home serves DNS, DHCP and its web UI off a single pod, so every protocol it can speak is exposed here rather than only the web UI port - a consumer not using DHCP or DNS-over-TLS/QUIC can simply not route to those ports, but they still need to exist on the Service for a LoadBalancer-type deployment to actually replace a hardware router's resolver. |
| strategyType | string | `"Recreate"` |  |
