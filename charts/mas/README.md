# mas

![Version: 0.1.11](https://img.shields.io/badge/Version-0.1.11-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-mas)](https://artifacthub.io/packages/search?repo=t-v-charts-mas)

Matrix Authentication Service - the OIDC-native authentication front end for Synapse

**Homepage:** <https://github.com/element-hq/matrix-authentication-service>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/element-hq/matrix-authentication-service>
* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

| Repository | Name | Version |
|------------|------|---------|
| oci://ghcr.io/t-v/charts | common | >=0.1.0 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| args | list | `["server","--config","/conf/config.yaml"]` | The image's ENTRYPOINT is `mas-cli`, so this is `mas-cli server`. Migrations are deliberately NOT disabled with --no-migrate: MAS runs pending schema migrations at startup and also syncs `upstream_oauth2` and `clients` from the config into its database - both of which a consuming GitOps repo's own config.yaml relies on. |
| autoscaling.enabled | bool | `false` |  |
| autoscaling.maxReplicas | int | `100` |  |
| autoscaling.minReplicas | int | `1` |  |
| autoscaling.targetCPUUtilizationPercentage | int | `80` |  |
| configMaps | object | see values.yaml | Everything under configMaps.config.data.config.yaml is a GENERIC starting point. A consuming GitOps repo overrides the whole block with its own real hostnames, homeserver endpoint, upstream OIDC provider (if any) and admin_users/registration allowlist through its own values override - none of this has a safe environment-specific default. @schema additionalProperties: true @schema |
| extraImages.dependencyWait.repository | string | `"mirror.gcr.io/library/busybox"` |  |
| extraImages.dependencyWait.tag | string | `"1.37"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/element-hq/matrix-authentication-service","tag":""}` | The MAS image. See https://github.com/element-hq/matrix-authentication-service/pkgs/container/matrix-authentication-service.  WARNING: consider pinning this to an exact version rather than `latest` in a consuming GitOps repo. MAS owns every session on the homeserver and its schema migrations run automatically at startup - an unattended update that breaks login is not a config revert, it is a database-schema rollback. The blast radius and recovery cost are both worse here than for most other apps. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: single-domain is strongly recommended. MAS becomes the OIDC ISSUER, and an issuer is as permanent as a Matrix server_name: it is baked into every token it signs and compared on every validation. A second hostname would be a second identity for something that can only have one.  WARNING: no ExtAuthz/forward-auth SecurityPolicy belongs in front of this route, and that is not a judgement call. MAS *is* the login page - putting an auth proxy in front of it would require authenticating in order to authenticate, and would break every Matrix client, which speaks the compat API with a bearer token and follows no redirect. |
| livenessProbe | object | `{"httpGet":{"path":"/health","port":"internal"},"initialDelaySeconds":20,"periodSeconds":30,"timeoutSeconds":5}` | Probes hit the INTERNAL listener, not the public one. `health` is only mounted there, and pointing a probe at the public port would be testing the login page rather than the service. |
| podAnnotations | object | see values.yaml | Rolls the pod whenever the rendered config changes. Without this a config-only edit syncs cleanly while the running pod keeps the old config. |
| podSecurityContext.fsGroup | int | `10000` |  |
| postgres | object | `{"database":"mas","enabled":false,"owner":"mas"}` | Database (CloudNativePG). Disabled by default - a consuming GitOps repo should enable this (and point storageClass/backup at real infrastructure) through its own values override. No C collation requirement: that is a Synapse constraint about byte-order room-state ordering and has no equivalent here. |
| readinessProbe.httpGet.path | string | `"/health"` |  |
| readinessProbe.httpGet.port | string | `"internal"` |  |
| readinessProbe.initialDelaySeconds | int | `10` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| replicaCount | int | `1` | ONE REPLICA. Not a scaling decision - schema migrations run at startup, and two pods starting together can race each other on them. |
| resources | object | `{"limits":{"memory":"512Mi"},"requests":{"cpu":"50m","memory":"128Mi"}}` | Deliberately NO cpu limit. Argon2id is CPU-bound by design, and CFS throttling during a login burst would show up as logins that hang rather than as a resource alert. |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.readOnlyRootFilesystem | bool | `true` |  |
| securityContext.runAsGroup | int | `10000` |  |
| securityContext.runAsNonRoot | bool | `true` |  |
| securityContext.runAsUser | int | `10000` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.internal | object | `{"ports":[{"name":"internal","port":8081,"protocol":"TCP"}],"type":"ClusterIP"}` | SEPARATE LISTENER, and it must not be routed. Carries `adminapi` (full control over every account), `prometheus` and `health`. MAS's own docs say the admin API is safe to expose because it is gated by the urn:mas:admin scope, but there is no reason to take that bet when a second ClusterIP port costs nothing - there is deliberately no HTTPRoute for this port in this chart; it is reachable only from inside the cluster. |
| services.main | object | `{"ports":[{"name":"http","port":8080,"protocol":"TCP"}],"type":"ClusterIP"}` | Public: everything a browser or a Matrix client talks to. |
| volumeMounts[0].mountPath | string | `"/conf"` |  |
| volumeMounts[0].name | string | `"config"` |  |
| volumeMounts[0].readOnly | bool | `true` |  |
| volumeMounts[1].mountPath | string | `"/secrets"` |  |
| volumeMounts[1].name | string | `"secrets"` |  |
| volumeMounts[1].readOnly | bool | `true` |  |
| volumeMounts[2].mountPath | string | `"/db"` |  |
| volumeMounts[2].name | string | `"db"` |  |
| volumeMounts[2].readOnly | bool | `true` |  |
| volumes[0].configMap.name | string | `"mas-config"` |  |
| volumes[0].name | string | `"config"` |  |
| volumes[1].name | string | `"secrets"` |  |
| volumes[1].secret.defaultMode | int | `288` |  |
| volumes[1].secret.secretName | string | `"mas-secrets"` |  |
| volumes[2].name | string | `"db"` |  |
| volumes[2].secret.defaultMode | int | `288` |  |
| volumes[2].secret.secretName | string | `"mas-db-app"` |  |
