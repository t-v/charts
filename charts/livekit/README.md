# livekit

![Version: 0.1.4](https://img.shields.io/badge/Version-0.1.4-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-livekit)](https://artifacthub.io/packages/search?repo=t-v-charts-livekit)

Open source WebRTC SFU, the media server behind MatrixRTC (Element Call) and similar deployments

**Homepage:** <https://livekit.io/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/livekit/livekit>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| args | list | `["--config","/etc/livekit/livekit.yaml"]` | The config file is passed explicitly. Without `--config` the server looks for ./livekit.yaml in its working directory, finds nothing, and starts on a set of defaults that have auto_create ON - see the WARNING on `configMaps.config.data` below. |
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| configMaps | object | `{"config":{"data":{"livekit.yaml":"port: 7880\nrtc:\n  tcp_port: 7881\n  udp_port: 7882\n  # WARNING: MUST be true, and it is the setting most likely to\n  # need revisiting. LiveKit advertises ICE candidates to the\n  # browser. With this false it would advertise the POD ip\n  # (10.42.x or similar), which no client can reach. With it true\n  # it discovers the public address via STUN and advertises that.\n  #\n  # Consequence for LAN clients: they are handed the WAN address\n  # and therefore need NAT reflection (hairpin NAT) on the router\n  # to connect. If LAN calls fail while remote calls work, this\n  # is the setting to look at first.\n  use_external_ip: true\n  enable_loopback_candidate: false\nroom:\n  auto_create: false\nlogging:\n  level: info\n"}}}` | livekit.yaml. A consuming GitOps repo should override this with its own webhook URL and api_key name (not secret) through its own values override - see the `env` comment above for where the actual secret value lives.  WARNING: `room.auto_create` must stay false if anything in front of this (a companion auth service, for example) depends on deciding room membership itself - with it true LiveKit creates a room for ANY valid token regardless of what that decision was.  @schema additionalProperties: true @schema |
| enableServiceLinks | bool | `false` | MANDATORY, and it is not a style choice. Kubernetes injects Docker-link-style environment variables for every Service in the namespace: a Service named `livekit` produces LIVEKIT_PORT=tcp://..., and LiveKit's own CLI reads LIVEKIT_PORT as its `--port` flag. The two namespaces collide head-on and the server exits before it starts. This must stay false for any release name that matches one of LiveKit's own LIVEKIT_* settings - which, since every setting is configurable that way, is effectively any release named `livekit`. |
| env | list | `[]` | The API key/secret pair, supplied by a consuming GitOps repo through its own SealedSecret (or equivalent) and referenced here - never committed in plaintext. LiveKit accepts its key map either as `keys:` in the config file or as the LIVEKIT_KEYS environment variable in the form `<keyname>: <secret>`; the env form is used here because the config file below is a ConfigMap, plain and unencrypted. The key NAME is not a secret (it appears in `webhook.api_key`, in git); only the value is.  @schema items:   type: object   additionalProperties: true @schema |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"livekit/livekit-server","tag":""}` | The LiveKit image. See https://github.com/livekit/livekit/pkgs/container/livekit-server. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: no ExtAuthz SecurityPolicy belongs in front of this route. This endpoint is spoken by a WebRTC stack, not a browser following redirects: it authenticates with its own JWT and would simply break on a 302 to a login page. |
| livenessProbe | object | `{"httpGet":{"path":"/","port":"http"},"initialDelaySeconds":15,"periodSeconds":30,"timeoutSeconds":5}` | LiveKit answers 200 "OK" on / - cheap, and it does not depend on any companion component being up. |
| podAnnotations | object | see values.yaml | Rolls the pod whenever the rendered config changes. Without this a config-only edit syncs cleanly while the running pod keeps the old config. |
| podSecurityContext | object | `{}` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `5` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| replicaCount | int | `1` | DO NOT SCALE THIS ABOVE 1 WITHOUT REDIS. A multi-node LiveKit deployment requires Redis to share room state between instances. Two replicas without it do not share rooms: participants are silently split across pods and simply cannot see or hear each other, with no error anywhere. |
| resources | object | `{"limits":{"memory":"1Gi"},"requests":{"cpu":"100m","memory":"256Mi"}}` | Deliberately NO cpu limit - a media server is exactly the workload CFS throttling ruins, and it shows up as choppy audio rather than as an error. |
| securityContext | object | `{"allowPrivilegeEscalation":false,"runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000}` | The image runs as root by default but needs no privilege: it binds only unprivileged ports and writes nothing. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main | object | `{"ports":[{"name":"http","port":7880,"protocol":"TCP"}],"type":"ClusterIP"}` | Signalling only: WebSocket + HTTP, reached through a gateway/ingress. |
| services.media | object | `{"enabled":false,"ports":[{"name":"rtc-udp","port":7882,"protocol":"UDP"},{"name":"rtc-tcp","port":7881,"protocol":"TCP"}],"type":"LoadBalancer"}` | Media cannot go through an HTTP(S) gateway - it is UDP. Disabled by default; a consuming GitOps repo should enable this as a second Service (typically type: LoadBalancer on a dedicated address, e.g. via MetalLB) when it has a real external address to hand out. See `rtc.tcp_port`/`rtc.udp_port` in the config below, which must match whatever ports this Service exposes. |
| volumeMounts[0].mountPath | string | `"/etc/livekit"` |  |
| volumeMounts[0].name | string | `"config"` |  |
| volumeMounts[0].readOnly | bool | `true` |  |
| volumes[0].configMap.name | string | `"livekit-config"` |  |
| volumes[0].name | string | `"config"` |  |
