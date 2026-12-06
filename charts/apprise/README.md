# apprise

![Version: 0.3.8](https://img.shields.io/badge/Version-0.3.8-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-apprise)](https://artifacthub.io/packages/search?repo=t-v-charts-apprise)

Apprise API - a notification gateway for 100+ services behind one HTTP API

**Homepage:** <https://github.com/caronc/apprise-api>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/caronc/apprise-api>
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
| command | list | `["/bin/sh","-c","python -m pip install --no-cache-dir packaging && exec /opt/apprise/webapp/supervisord-startup\n"]` | `packaging` is not bundled in the upstream image but is required by the bundled supervisord startup script on recent `latest` builds. |
| env[0].name | string | `"PUID"` |  |
| env[0].value | string | `"99"` |  |
| env[1].name | string | `"PGID"` |  |
| env[1].value | string | `"100"` |  |
| env[2].name | string | `"APPRISE_STATEFUL_MODE"` |  |
| env[2].value | string | `"simple"` |  |
| env[3].name | string | `"APPRISE_WORKER_COUNT"` |  |
| env[3].value | string | `"1"` |  |
| env[4].name | string | `"APPRISE_ADMIN"` |  |
| env[4].value | string | `"y"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/caronc/apprise","tag":""}` | The Apprise API image. See https://github.com/caronc/apprise-api/pkgs/container/apprise. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  ⚠️ apprise-api has NO authentication of its own. Every one of its config endpoints (`/cfg/<key>`, `/json/urls/<key>`) can be read and rewritten by anyone who can reach this route, and those URLs carry the credentials for every downstream notification service it talks to. Put an auth proxy (Authelia ExtAuthz or equivalent) in front of the public hostname before enabling this - see the consuming repo's own SecurityPolicy / extra-manifests equivalent for the reference shape. |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.httpGet.path | string | `"/status"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `30` |  |
| livenessProbe.periodSeconds | int | `10` |  |
| livenessProbe.successThreshold | int | `1` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| persistence | object | `{"config":{"enabled":false,"mountPath":"/config"}}` | Config storage. Disabled by default - apprise-api keeps its notification URL config here, so a consuming GitOps repo should promote this to a real NFS-backed or Longhorn-backed PV through its own values override rather than running with ephemeral storage.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`). |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/status"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `30` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.successThreshold | int | `1` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| resources | object | `{"limits":{"memory":"640Mi"},"requests":{"cpu":"10m","memory":"256Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":8000,"protocol":"TCP"}],"type":"ClusterIP"}}` | Service configuration. |
| strategyType | string | `"Recreate"` |  |
