# netbootxyz

![Version: 0.1.1](https://img.shields.io/badge/Version-0.1.1-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-netbootxyz)](https://artifacthub.io/packages/search?repo=t-v-charts-netbootxyz)

Network boot (PXE/iPXE/TFTP) server for OS installers, with a customizable boot menu

**Homepage:** <https://netboot.xyz/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/netbootxyz/netboot.xyz>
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
| autoscaling | object | `{"enabled":false,"maxReplicas":1,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Must stay disabled: single writer on /config and typically a single fixed LoadBalancer IP. |
| customMenu | object | `{"content":"#!ipxe\n# ---------------------------------------------------------------------------\n# Example personalised netboot menu.\n# ---------------------------------------------------------------------------\n\n:start\nisset ${arch} && goto skip_arch_detect ||\ncpuid --ext 29 && set arch x86_64 || set arch i386\niseq ${buildarch} arm64 && set arch arm64 ||\n:skip_arch_detect\nisset ${ip} || dhcp\n\n# FIX: Point netboot_host to your local server/cluster IP\nset netboot_host {{ .Values.customMenu.host }}\n\n# Bypass local TFTP for configuration files and pull boot.cfg from\n# netboot.xyz's own stable public HTTP endpoint instead.\nisset ${boot_domain} || set boot_domain boot.netboot.xyz\nchain --autofree http://${boot_domain}/boot.cfg ||\n\n:main_menu\nclear menu\nmenu Boot Menu\nitem --gap\nitem nbxyz    netboot.xyz - full menu\nitem shell    iPXE shell\nitem local    Boot from local disk\nitem --gap\n\nchoose target || goto main_menu\ngoto ${target} ||\ngoto main_menu\n\n:nbxyz\nchain http://${boot_domain}/menu.ipxe || goto failed\ngoto main_menu\n\n:shell\necho Type 'exit' to return to the menu.\nshell\ngoto main_menu\n\n:local\necho Booting from local disk ...\nexit 1\n\n:failed\necho\necho Boot failed. Press any key to return to the menu.\nprompt\ngoto main_menu\n","enabled":false,"host":"0.0.0.0"}` | Personalised boot menu, rendered into a ConfigMap and copied onto the assets share by the seed-menu initContainer below, into a directory nginx already serves on port 80.  It is deliberately NOT written into /config/menus. netboot.xyz re-downloads that entire directory whenever the menu release changes, so anything placed there is silently reverted on the next refresh. The assets share is the chart's own volume instead.  Disabled by default. `content` below is a GENERIC example using the placeholder `host` value - a consuming GitOps repo should set `customMenu.host` to its own Service address (the MetalLB IP or similar clients fetch the menu from during PXE, before any DNS search domain is reliable) and replace `content` with its own menu. |
| env[0] | object | `{"name":"TZ","value":"UTC"}` | PUID/PGID deliberately LEFT UNSET so the image keeps its own uid 1000. Forcing it to match an NFS squash UID (for example) "fixes" TFTP and then breaks nginx, which has its own baked-in uids for /var/lib/nginx and /run/nginx - see the note on the config volume below for why the real fix is to keep /config off NFS entirely. |
| env[1].name | string | `"WEB_APP_PORT"` |  |
| env[1].value | string | `"3000"` |  |
| env[2].name | string | `"NGINX_PORT"` |  |
| env[2].value | string | `"80"` |  |
| env[3] | object | `{"name":"TFTPD_OPTS","value":"--tftp-single-port"}` | REQUIRED if TFTP is published through a LoadBalancer/NAT that only forwards a single port. dnsmasq normally answers a read request from a fresh random high port, which works on a flat LAN but breaks behind anything that only forwards 69/udp - every transfer dies after the initial handshake. --tftp-single-port keeps the whole exchange on port 69. |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/netbootxyz/netbootxyz","tag":""}` | The netboot.xyz image. See https://github.com/netbootxyz/netboot.xyz/pkgs/container/netbootxyz. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: netboot.xyz's configuration UI has NO authentication of its own - it will happily let anyone edit boot menus and download images. A consuming GitOps repo exposing this publicly should gate the route behind its own auth proxy.  This route only ever covers the web config UI port. The actual netboot service (TFTP and the asset HTTP server) cannot go through an HTTP(S) gateway/ingress at all - a PXE ROM cannot follow a redirect or log in to an auth proxy - and stays reachable only via the Service's own address. |
| initContainers | list | `[{"args":["set -eu\nmkdir -p /assets/sin\ncp /menu-src/menu.ipxe /assets/sin/menu.ipxe\necho \"seeded menu:\"\nls -l /assets/sin/menu.ipxe\n"],"command":["sh","-c"],"enabled":"{{ .Values.customMenu.enabled }}","image":"{{ .Values.image.repository }}:{{ .Values.image.tag }}","imagePullPolicy":"{{ .Values.image.pullPolicy }}","name":"seed-menu","volumeMounts":[{"mountPath":"/assets","name":"assets"},{"mountPath":"/menu-src","name":"menu-src","readOnly":true}]}]` | Copies the rendered menu onto the assets share before netboot.xyz starts. Runs on every start and overwrites unconditionally, so the ConfigMap stays authoritative. Uses the app image rather than pulling a second one.  WARNING: do not mount the menu ConfigMap directly into the assets share (e.g. at /assets/sin) instead of using this copy step. A nested bind mount of a ConfigMap inside a network share can silently rot: the container-side bind is created once by the container runtime at container start, while the node-side mount is reconciled independently - a share remount can leave the container serving a directory nothing repopulates, with no error anywhere.  WARNING: gated on customMenu.enabled - the menu-src volume only exists (see `volumes` above) once that ConfigMap is rendered, so this initContainer must not run without it. A consuming GitOps repo that mounts its own `assets`/`menu-src` volumes still needs to add its own equivalent entry here (initContainers is NOT auto-populated from customMenu by this chart beyond this one default entry).  @schema items:   type: object   additionalProperties: true @schema |
| livenessProbe.failureThreshold | int | `5` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `30` |  |
| livenessProbe.periodSeconds | int | `30` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| nodeSelector | object | `{}` |  |
| persistence | object | `{"enabled":false}` | Config volume (boot menu files and web application config). Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  WARNING: a block-device-backed storage class (Longhorn or similar) is strongly preferred over an NFS export that squashes ownership. dnsmasq serves TFTP with --tftp-secure, which only hands out files owned by the uid it runs as - an export that squashes every file to a different uid and refuses chown makes every TFTP read request fail with "Permission denied", which looks like a network fault (the handshake completes, then the transfer times out) rather than a filesystem one. Nothing here is precious: netboot.xyz re-downloads menus/ and regenerates its own endpoint list on every start. |
| podAnnotations | object | `{"checksum/menu":"{{ toYaml .Values.customMenu | sha256sum }}"}` | Rolls the pod whenever the menu changes, so the initContainer re-copies it. Without this a menu edit updates the ConfigMap, a GitOps tool reports Synced, and the share keeps serving the previous menu until something else restarts the pod. |
| podSecurityContext | object | `{}` |  |
| readinessProbe.failureThreshold | int | `5` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `15` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| replicaCount | int | `1` |  |
| resources.limits.memory | string | `"512Mi"` |  |
| resources.requests.cpu | string | `"50m"` |  |
| resources.requests.memory | string | `"128Mi"` |  |
| securityContext | object | `{}` |  |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":3000,"protocol":"TCP","targetPort":3000},{"name":"tftp","port":69,"protocol":"UDP","targetPort":69},{"name":"assets","port":80,"protocol":"TCP","targetPort":80}],"type":"ClusterIP"}}` | netboot.xyz needs fixed, well-known ports (TFTP 69/udp is not proxyable through a typical HTTP(S) gateway), so a consuming GitOps repo typically gives this its own LoadBalancer address (e.g. via MetalLB) rather than routing it through an ingress/gateway. |
| strategyType | string | `"Recreate"` | Only one instance may own the /config volume and a fixed LoadBalancer IP if one is used. |
| tolerations | list | `[]` |  |
| volumeMounts | list | `[]` |  |
| volumes | list | `[]` | Mirrored bootable assets (live CDs and other files). Empty by default - a consuming GitOps repo mounts its own assets share here through its own values override. |
