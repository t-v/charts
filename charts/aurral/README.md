# aurral

![Version: 0.1.5](https://img.shields.io/badge/Version-0.1.5-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-aurral)](https://artifacthub.io/packages/search?repo=t-v-charts-aurral)

Self-hosted music discovery, request and download manager

**Homepage:** <https://github.com/lklynet/aurral>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/lklynet/aurral>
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
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1] | object | `{"name":"TRUST_PROXY","value":"1"}` | A HOP COUNT, NOT A BOOLEAN. backend/server.js maps this onto Express's `trust proxy`: unset defaults to `1` (trust exactly one proxy in front); `"true"` trusts the ENTIRE X-Forwarded-For chain, which lets express-rate-limit be sidestepped by varying a header - including on the login form. Set this to the number of reverse proxies actually in front of this Service, never `"true"`. |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/lklynet/aurral","tag":""}` | The Aurral image. See https://github.com/lklynet/aurral/pkgs/container/aurral.  ⚠️ Pin to a specific version rather than `:latest` or unattended digest tracking within a major version. Aurral has shipped at least one breaking change hidden inside a point release of a single major version (a metadata backend it depended on was retired weeks after release) - read the release notes before moving this pin, not just the major version number. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override. |
| livenessProbe.failureThreshold | int | `3` |  |
| livenessProbe.httpGet.path | string | `"/"` |  |
| livenessProbe.httpGet.port | string | `"http"` |  |
| livenessProbe.initialDelaySeconds | int | `30` |  |
| livenessProbe.periodSeconds | int | `10` |  |
| livenessProbe.successThreshold | int | `1` |  |
| livenessProbe.timeoutSeconds | int | `10` |  |
| persistence | object | `{"data":{"enabled":false,"mountPath":"/config"}}` | Config (SQLite database) storage. Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override.  See `persistence` in the `common` library chart's values for the full shape (`nfs:`, `backup:`, `mountPath:`).  ⚠️ mountPath must be `/config` - Aurral 3+ only reads its database from there and refuses to start otherwise. |
| readinessProbe.failureThreshold | int | `3` |  |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `30` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.successThreshold | int | `1` |  |
| readinessProbe.timeoutSeconds | int | `10` |  |
| resources | object | `{"limits":{"memory":"1536Mi"},"requests":{"cpu":"75m","memory":"896Mi"}}` | Requests are a scheduling floor, not the peak: without them the scheduler sees a fraction of real usage and can overcommit a node. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts, not as slowness.  This is a Node process whose heap grows under load (a library scan or discovery refresh), so size both requests and limits from a measured working set under real use, not from an idle pod - a request sized from idle usage lies to the scheduler and risks the node overcommitting. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":3001,"protocol":"TCP"}],"type":"ClusterIP"}}` | Service configuration. |
| strategyType | string | `"Recreate"` | Recreate, and it is load-bearing for a SQLite app: two pods holding the database during a rolling update risks corruption, because SQLite's locking relies on shared memory a network filesystem does not provide coherently, and even on block storage a second pod would simply fail to attach an RWO volume rather than share it - Recreate avoids that deadlock either way. |
