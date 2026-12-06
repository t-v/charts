# common

![Version: 0.5.1](https://img.shields.io/badge/Version-0.5.1-informational?style=flat-square) ![Type: library](https://img.shields.io/badge/Type-library-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-common)](https://artifacthub.io/packages/search?repo=t-v-charts-common)

A Helm library chart of shared templates for app and media-server charts

**Homepage:** <https://github.com/t-v/charts/tree/main/charts/common>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/t-v/charts>

## Requirements

Kubernetes: `>=1.23.0-0`

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| additionalAnnotations | object | `{}` | Extra annotations merged onto every object this chart renders. |
| additionalLabels | object | `{}` | Extra labels merged onto every object this chart renders. |
| affinity | object | `{}` | Pod affinity. Leaving this EMPTY does not mean "no affinity" - `common.deployment` and `common.jobs` apply a default (see `common.affinity` in `_helpers.tpl`) that scores non-control-plane nodes higher, so workload drifts to workers without any chart opting in. Setting a value here REPLACES that default outright rather than merging with it. |
| affinityWorkerWeight | int | `20` | How strongly to prefer workers over the control plane, 0-100. LOWER means the control plane gets MORE work - the opposite of the intuitive reading. See `common.affinity` in `_helpers.tpl` for the full reasoning and the incident that set the default. |
| autoscaling | object | `{"enabled":false,"maxReplicas":100,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Horizontal Pod Autoscaler configuration.  ⚠️ `enabled` must always be set explicitly, even to `false` - `common.deployment` reads it with no nil guard and the render fails otherwise. |
| containerName | string | `""` | Name override for the primary container, for charts rendering more than one container shape. Defaults to the chart name. |
| env | list | `[]` | Environment variables for the primary container, in the usual `{name, value}` / `{name, valueFrom}` Kubernetes shape. |
| extraContainers | list | `[]` | Additional sidecar containers, rendered through `tpl` so they can reference `.Values` (e.g. `common.imageRef`). |
| extraEnv | list | `[]` | Additional environment variables appended after `env`, for templates that build on a chart's own env list without restating it. |
| extraImages | object | `{}` | Every image the chart runs that is NOT `image` above - sidecars, init containers, the Redis an operator starts, a bootstrap job's kubectl.  Declaring them here lets `common.imageRef` resolve the string the pod spec needs, and gives Flux image automation a values path to write to - so the resolved digest is committed back next to the tag and a bad image is revertible with `git revert`.  ```yaml extraImages:   redis:     repository: quay.io/opstree/redis     tag: "v7.0.15"     digest: "sha256:..."   # maintained by Flux image automation ``` |
| hostNetwork | bool | `false` | Run the pod in the host network namespace. Pair with `dnsPolicy: ClusterFirstWithHostNet` if cluster DNS is still needed. |
| image | object | `{"digest":"","pullPolicy":"IfNotPresent","repository":"","tag":""}` | The app's primary image. Everything else the chart runs - sidecars, init containers, the Redis an operator starts, a bootstrap job's kubectl - goes in `extraImages` below instead. |
| ingress | object | `{"annotations":{},"enabled":false,"hosts":[],"service":"main"}` | Gateway API HTTPRoute configuration. `templates/ingress.yaml` renders an HTTPRoute, not an Ingress - there is no ingress controller in this cluster. |
| ingress.service | string | `"main"` | Which entry of `services` this route sends traffic to. |
| jobs | object | `{}` |  |
| livenessProbe | object | `{}` | Liveness probe for the primary container, passed through verbatim. |
| nodeSelector | object | `{}` | Node selector for the primary workload. |
| persistence | object | `{"enabled":false}` | Persistence configuration.  The MAP form (no `enabled` key at this level) takes one entry per volume, and the key is the volume name used in the pod:  ```yaml persistence:   config:     enabled: true     mountPath: /config     nfs: {server: nas.example.lan, path: /mnt/user/config_data/<app>}     size: 5Gi     backup: true ```  Two backup flags, and they are NOT the same thing:    - `backup: true` adds the `backup: "true"` LABEL to the PVC. That makes     the claim selectable, and keeps the PVC object in the Velero backup so     a rebuilt cluster recreates and rebinds it. It says nothing about the     contents.   - `fsBackup` controls whether Velero's node-agent COPIES the contents, by     naming this volume in the pod's `backup.velero.io/backup-volumes`     annotation. Unset, it derives as `backup && nfs`, because an NFS static     PV is invisible to Longhorn (and therefore Velero's job), while a     Longhorn volume is already covered by Longhorn's own recurring backups.  Set `fsBackup` explicitly only to override that rule. The single-claim form below (no key, just `enabled: true`) is legacy and does NOT read `backup` / `fsBackup` at all - setting either there is a silent no-op. |
| podSecurityContext | object | `{}` | Container-level podSecurityContext override. |
| prometheusRelease | string | `"kube-prometheus-stack"` | The release label kube-prometheus-stack's Prometheus requires on every ServiceMonitor (`serviceMonitorSelector.matchLabels.release`). Applied automatically by `common.servicemonitor`; change it only if the stack is ever reinstalled under a different release name. |
| readinessProbe | object | `{}` | Readiness probe for the primary container, passed through verbatim. |
| resources | object | `{"limits":{},"requests":{}}` | Resource requests/limits for the primary container. Deliberately no default CPU limit is implied here - CFS throttling starves health handlers and shows up as mysterious probe failures rather than slowness; set `limits` per chart only when genuinely needed. |
| secrets | object | `{}` | Secret configuration, keyed by secret name.  ```yaml secrets:   main:     type: Opaque     stringData:       username: admin     data:       password: base64encodedstring ``` |
| securityContext | object | `{}` | Pod-level securityContext override. |
| serviceAccount | object | `{"annotations":{},"automount":false,"create":false,"name":""}` | ServiceAccount configuration for the primary workload. |
| serviceMonitors | object | `{}` | Prometheus Operator ServiceMonitor configuration, keyed by SERVICE NAME to match `services` above: `serviceMonitors.main` scrapes `services.main`.  The helper fails the render if the service or the port name does not exist, because both of those otherwise produce a ServiceMonitor that is created successfully and silently never scraped.  ```yaml serviceMonitors:   main:     enabled: true     port: http          # optional, defaults to the service's first port     path: /metrics     interval: 60s     scrapeTimeout: 10s     # selectorLabels: {}   # only needed when a chart has several services     #                      # sharing a port name - see _servicemonitor.tpl ``` |
| services | object | `{}` | Multi-service configuration, keyed by service name.  ```yaml services:   main:     type: ClusterIP     ports:       - name: http         port: 80         protocol: TCP ``` |
| startupProbe | object | `{}` | Startup probe for the primary container, passed through verbatim. |
| strategyType | string | `"RollingUpdate"` | Deployment strategy type. |
| terminationGracePeriodSeconds | string | `nil` | Grace period for pod termination, in seconds. Unset uses the Kubernetes default (30s). |
| tolerations | list | `[]` | Tolerations for the primary workload. |
| volumeMounts | list | `[]` | Volume mounts for the primary container.  ```yaml volumeMounts:   - name: config     mountPath: /config   - name: data     mountPath: /data ``` |
| volumes | object | `{}` | Volume configuration, keyed by volume name.  ```yaml volumes:   config:     type: nfs     nfs:       path: /mnt/user/config_data/...       server: nas.example.lan   data:     type: pvc     persistentVolumeClaim:       claimName: data-pvc ``` |
