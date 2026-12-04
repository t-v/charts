# garage

![Version: 0.1.3](https://img.shields.io/badge/Version-0.1.3-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: v2.4.1](https://img.shields.io/badge/AppVersion-v2.4.1-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-garage)](https://artifacthub.io/packages/search?repo=t-v-charts-garage)

Garage - S3-compatible distributed object storage, tailored for self-hosting.

Vendored from upstream git rather than consumed as a dependency: upstream
publishes no Helm repository. templates/ and the base values.yaml are
copied from git.deuxfleurs.fr/Deuxfleurs/garage script/helm/garage, with
local additions (staticvolumes.yaml, bootstrap.yaml - a cluster-layout +
bucket/key bootstrap PostSync hook) marked throughout with a "sin:" comment
in the upstream copy this was vendored from, now generalized here.

Re-vendoring: replace templates/ EXCEPT staticvolumes.yaml and
bootstrap.yaml, then re-apply the local additions documented in
values.yaml.

**Homepage:** <https://garagehq.deuxfleurs.fr/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://git.deuxfleurs.fr/Deuxfleurs/garage>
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
| args | list | `[]` | Override the container arguments. |
| bootstrap | object | ``{"command":["/bin/sh","-c"],"enabled":false,"image":"{{ include \"common.imageRef\" (dict \"ctx\" $ \"key\" \"bootstrap\") }}","rbac":{"enabled":true,"rules":[{"apiGroups":[""],"resources":["secrets"],"verbs":["get","create","update","patch"]},{"apiGroups":[""],"resources":["pods"],"verbs":["get","list"]},{"apiGroups":[""],"resources":["pods/exec"],"verbs":["create"]}]},"script":"set -eu\nPOD=garage-0\nG=\"kubectl exec -n garage $POD -c garage -- /garage\"\n\necho \"[1/5] waiting for garage to answer\"\nfor i in $(seq 1 60); do\n  if $G status >/dev/null 2>&1; then break; fi\n  [ \"$i\" = \"60\" ] && { echo \"garage never became reachable\" >&2; exit 1; }\n  sleep 5\ndone\n\necho \"[2/5] cluster layout\"\nif $G status 2>/dev/null | grep -q \"NO ROLE ASSIGNED\"; then\n  NODE_ID=$($G node id -q 2>/dev/null | cut -d'@' -f1)\n  echo \"  assigning layout to ${NODE_ID}\"\n  $G layout assign -z dc1 -c 100G \"$NODE_ID\"\n  # Next version, not a fixed 1, or a re-bootstrap after any layout change\n  # fails with a version mismatch.\n  VER=$($G layout show 2>/dev/null | grep -oE 'version [0-9]+' | head -1 | awk '{print $2}' || echo 0)\n  $G layout apply --version $((VER + 1))\n  echo \"  layout applied\"\nelse\n  echo \"  layout already present, skipping\"\nfi\n\necho \"[3/5] buckets\"\nfor b in example-bucket; do\n  if $G bucket info \"$b\" >/dev/null 2>&1; then\n    echo \"  bucket $b exists\"\n  else\n    $G bucket create \"$b\"\n    echo \"  bucket $b created\"\n  fi\ndone\n\necho \"[4/5] access key\"\n# Reuse an existing key. Regenerating on every sync would silently break\n# every consumer holding the old credentials.\nif kubectl get secret garage-s3-credentials -n garage >/dev/null 2>&1; then\n  echo \"  credentials secret exists, reusing\"\nelse\n  $G key create example-writer >/dev/null\n  # Parse from `key info --show-secret`, not from `key create` output.\n  # Both print \"Secret key: <value>\" on ONE line; grabbing the line AFTER it\n  # with grep -A1 silently captures \"Created: <date>\" instead, producing a\n  # plausible-looking but wrong credential.\n  INFO=$($G key info example-writer --show-secret 2>/dev/null)\n  KEY_ID=$(echo \"$INFO\" | grep -iE '^Key ID:' | awk '{print $NF}')\n  SECRET=$(echo \"$INFO\" | grep -iE '^Secret key:' | awk '{print $NF}')\n  # A Garage secret key is 64 hex chars. Fail loudly rather than storing\n  # something that only breaks at the first write.\n  if [ \"${#SECRET}\" -ne 64 ]; then\n    echo \"parsed secret key has length ${#SECRET}, expected 64\" >&2\n    echo \"$INFO\" >&2\n    exit 1\n  fi\n  if [ -z \"$KEY_ID\" ] || [ -z \"$SECRET\" ]; then\n    echo \"could not parse key output:\" >&2; echo \"$INFO\" >&2; exit 1\n  fi\n  kubectl create secret generic garage-s3-credentials -n garage \\\n    --from-literal=AWS_ACCESS_KEY_ID=\"$KEY_ID\" \\\n    --from-literal=AWS_SECRET_ACCESS_KEY=\"$SECRET\"\n  echo \"  key created and stored\"\nfi\n\necho \"[5/5] grant bucket access\"\nKEY_ID=$(kubectl get secret garage-s3-credentials -n garage \\\n          -o jsonpath='{.data.AWS_ACCESS_KEY_ID}' | base64 -d)\nfor b in example-bucket; do\n  $G bucket allow --read --write --owner \"$b\" --key \"$KEY_ID\"\ndone\n\necho \"bootstrap complete\"\n$G status 2>/dev/null | tail -5\n","ttlSecondsAfterFinished":3600}`` | Cluster layout + bucket/key bootstrap.  A fresh Garage node has NO cluster layout: the pod is Running and healthy and every S3 request fails until a layout is assigned and committed. Upstream documents this as a manual `garage layout assign`, which git cannot reproduce on its own. This renders it as a PostSync hook instead, so a rebuilt cluster bootstraps itself.  Runs on every sync, so it must stay idempotent - every step checks current state first before changing anything.  Disabled by default - the example script below creates one placeholder bucket and one access key. A consuming GitOps repo should replace the whole `script` with its own bucket/key list through its own values override; see the comments inside the script for what each step is actually checking for and why. |
| command | list | `[]` | Override the container entrypoint. |
| commonLabels | object | `{}` | Additional labels to add to all resources created by this chart |
| deployment.kind | string | `"StatefulSet"` | Switchable to DaemonSet |
| deployment.podManagementPolicy | string | `"OrderedReady"` | If using statefulset, allow Parallel or OrderedReady (default) |
| deployment.replicaCount | int | `1` | Number of StatefulSet replicas/garage nodes to start |
| environment | object | `{}` | Extra container env vars, as a list of {name, value} objects (same shape as a Pod container's env) |
| extraImages.bootstrap.repository | string | `"mirror.gcr.io/alpine/k8s"` |  |
| extraImages.bootstrap.tag | string | `"1.37.1"` |  |
| extraImages.init.repository | string | `"mirror.gcr.io/library/busybox"` |  |
| extraImages.init.tag | string | `"stable"` |  |
| extraVolumeMounts | object | `{}` | Extra volume mounts, as a list of mount objects (same shape as a container's volumeMounts) |
| extraVolumes | object | `{}` | Extra volumes, as a list of volume objects (same shape as a PodSpec's volumes) |
| fullnameOverride | string | `""` |  |
| garage.additionalTopLevelConfig | string | `""` | Additional configuration to append to garage.toml. Use a multi-line string for custom config. Example:  additionalTopLevelConfig: |-    data_fsync = true |
| garage.admin.apiBindAddr | string | `"[::]:3903"` |  |
| garage.blockSize | string | `"1048576"` | Defaults is 1MB, an increase can result in better performance in certain scenarios https://garagehq.deuxfleurs.fr/documentation/reference-manual/configuration/#block_size |
| garage.bootstrapPeers | list | `[]` | This is not required if you use the integrated kubernetes discovery |
| garage.compressionLevel | string | `"0"` | zstd compression level of stored blocks https://garagehq.deuxfleurs.fr/documentation/reference-manual/configuration/#compression_level |
| garage.consistencyMode | string | `"consistent"` | By default, enable read-after-write consistency guarantees, see the consistency_mode section at https://garagehq.deuxfleurs.fr/documentation/reference-manual/configuration/#consistency_mode |
| garage.dbEngine | string | `"lmdb"` | Can be changed for better performance on certain systems, use "sqlite" to prioritize durability https://garagehq.deuxfleurs.fr/documentation/reference-manual/configuration/#db_engine |
| garage.existingConfigMap | string | `""` | if not empty string, allow using an existing ConfigMap for the garage.toml, if set, ignores garage.toml |
| garage.existingRpcSecret | string | `""` | If you want to provide an rpcSecret within an existing k8s secret, specify the secret name here, and store the value under the secret key `rpcSecret` the default secret will not be created  ⚠️ STRONGLY RECOMMENDED when deploying through a GitOps controller that renders with `helm template` (Argo CD, Flux) rather than `helm upgrade`.  The chart-generated Secret (templates/secret.yaml) tries to keep the existing value across renders with a Helm `lookup` call, falling back to a fresh random value only when nothing exists yet. `lookup` ALWAYS returns empty under `helm template` - there is no live cluster to query - so every single render mints a brand new secret. That damage is invisible at render time: the init container that populates the real garage.toml from this value reads it through a secretKeyRef, which Kubernetes resolves ONCE at pod start, so a running pod keeps the value it started with. It only surfaces at the next restart, which can then fail to rejoin itself to its own previous data silently.  Point this at a separately-managed Secret (e.g. a SealedSecret in a GitOps repo) with a DIFFERENT name than the one this chart would generate, to avoid two different owners both claiming the same object. |
| garage.garageTomlString | string | `""` | String Template for the garage configuration if set, ignores above values. Values can be templated, see https://garagehq.deuxfleurs.fr/documentation/reference-manual/configuration/ |
| garage.kubernetesDiscovery | bool | `false` | Set to true to render a [kubernetes_discovery] section in garage.toml.  Made explicitly conditional (upstream renders it unconditionally): a single-node cluster has no peers to discover, and without this guard the node publish call fails every 60s with `ApiError: 404 page not found` because the garagenodes.deuxfleurs.fr CRD this needs is absent unless actually deployed - noisy logs that hide real errors. Enable this (and deploy the CRD) for a genuine multi-node Garage cluster. |
| garage.kubernetesSkipCrd | bool | `false` | Set to true if you want to use k8s discovery but install the CRDs manually outside of the helm chart, for example if you operate at namespace level without cluster resources |
| garage.metadataAutoSnapshotInterval | string | `"6h"` | If this value is set, Garage will automatically take a snapshot of the metadata DB file at a regular interval and save it in the metadata directory.  🚨 THE ONLY RECOVERY PATH after an LMDB corruption on a replicationFactor: 1 node. Garage's own docs document restoring the newest snapshot (Operations > Recovering from failures > "Replacement scenario 3: corrupted metadata") as the fix for exactly this - a server that panics on every single restart with something like `decode error: invalid resync queue key: expected 40 bytes, got N`, which is what a torn LMDB write from an unclean shutdown looks like. That panic happens too fast after startup (often under a second) for the documented *live* repair commands (`garage repair clear-resync-queue`) to be issued over RPC - there is no reachable window. The snapshot restore is offline and does not depend on the server staying up.  ⚠️ Periodically verify snapshots are actually usable, not just present: `find <metadata_dir>/snapshots -maxdepth 2 -type f` should show a real file inside recent timestamped directories, not just an empty directory (which indicates the snapshot attempt itself failed silently). |
| garage.noClusterRole | bool | `false` | Set to true if you want to use roles instead of cluster roles |
| garage.replicationFactor | string | `"1"` | Default to 3 replicas, see the replication_factor section at https://garagehq.deuxfleurs.fr/documentation/reference-manual/configuration/#replication_factor  ⚠️ A replication_factor of 1 has NO redundancy: a single corrupted or torn LMDB write (e.g. from a hard node reboot while Garage is mid-write) is unrecoverable through normal cluster operation, because there is no second copy of the metadata to resync from. Garage's own documentation calls this out directly under "Metadata and data have the same replication factor" in its Known Issues page. Only acceptable on a genuinely single-node deployment, and only with `metadataAutoSnapshotInterval` set so there is at least a recent, restorable snapshot - see the comment there. |
| garage.rpcBindAddr | string | `"[::]:3901"` | Port used for node-to-node RPC |
| garage.rpcSecret | string | `""` | If not given, a random secret will be generated and stored in a Secret object |
| garage.s3.api.bindAddr | string | `"[::]:3900"` |  |
| garage.s3.api.region | string | `"us-east-1"` | A signature label only - it does not affect where anything is physically stored, but S3 SigV4 requires the client and server to agree on it. Several common S3 clients (barman-cloud, Velero's kopia/restic backends) default to us-east-1 with no documented way to override it from their own configuration, so matching that here avoids a confusing "AccessDenied ... Invalid signature" that reads like a credentials problem rather than a region mismatch. |
| garage.s3.api.rootDomain | string | `".s3.garage.tld"` |  |
| garage.s3.web.bindAddr | string | `"[::]:3902"` |  |
| garage.s3.web.index | string | `"index.html"` |  |
| garage.s3.web.rootDomain | string | `".web.garage.tld"` |  |
| garage.singleNode | bool | `true` | Start Garage with `--single-node`, run one StatefulSet replica, and render replication_factor = 1 in the generated garage.toml, if using garageTomlString or existingConfigMap, set replication_factor = 1 yourself. |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"mirror.gcr.io/dxflrs/amd64_garage"` | default to amd64 docker image |
| image.tag | string | `""` | set the image tag, please prefer using the chart version and not this, to avoid compatibility issues |
| imagePullSecrets | list | `[]` | set if you need credentials to pull your custom image |
| ingress.s3.api.annotations | object | `{}` | Rely _either_ on the className or the annotation below but not both! If you want to use the className, set className: "nginx" and replace "nginx" by an Ingress controller name, examples [here](https://kubernetes.io/docs/concepts/services-networking/ingress-controllers). |
| ingress.s3.api.enabled | bool | `false` |  |
| ingress.s3.api.hosts[0] | object | `{"host":"s3.garage.tld","paths":[{"path":"/","pathType":"Prefix"}]}` | garage S3 API endpoint, to be used with awscli for example |
| ingress.s3.api.hosts[1] | object | `{"host":"*.s3.garage.tld","paths":[{"path":"/","pathType":"Prefix"}]}` | garage S3 API endpoint, DNS style bucket access |
| ingress.s3.api.labels | object | `{}` |  |
| ingress.s3.api.tls | list | `[]` |  |
| ingress.s3.web.annotations | object | `{}` | Rely _either_ on the className or the annotation below but not both! If you want to use the className, set className: "nginx" and replace "nginx" by an Ingress controller name, examples [here](https://kubernetes.io/docs/concepts/services-networking/ingress-controllers). |
| ingress.s3.web.enabled | bool | `false` |  |
| ingress.s3.web.hosts[0] | object | `{"host":"*.web.garage.tld","paths":[{"path":"/","pathType":"Prefix"}]}` | wildcard website access with bucket name prefix |
| ingress.s3.web.hosts[1] | object | `{"host":"mywebpage.example.com","paths":[{"path":"/","pathType":"Prefix"}]}` | specific bucket access with FQDN bucket |
| ingress.s3.web.labels | object | `{}` |  |
| ingress.s3.web.tls | list | `[]` |  |
| initImage.pullPolicy | string | `"IfNotPresent"` |  |
| livenessProbe | object | `{}` |  |
| monitoring.metrics.enabled | bool | `false` | If true, a service for monitoring is created with a prometheus.io/scrape annotation |
| monitoring.metrics.serviceMonitor.enabled | bool | `false` | If true, a ServiceMonitor CRD is created for a prometheus operator https://github.com/coreos/prometheus-operator |
| monitoring.metrics.serviceMonitor.interval | string | `"15s"` |  |
| monitoring.metrics.serviceMonitor.labels | object | `{}` |  |
| monitoring.metrics.serviceMonitor.path | string | `"/metrics"` |  |
| monitoring.metrics.serviceMonitor.relabelings | list | `[]` |  |
| monitoring.metrics.serviceMonitor.scheme | string | `"http"` |  |
| monitoring.metrics.serviceMonitor.scrapeTimeout | string | `"10s"` |  |
| monitoring.metrics.serviceMonitor.tlsConfig | object | `{}` |  |
| monitoring.tracing.sink | string | `""` | specify a sink endpoint for OpenTelemetry Traces, eg. `http://localhost:4317` |
| nameOverride | string | `""` |  |
| nodeSelector | object | `{}` |  |
| persistence.data.hostPath | string | `"/var/lib/garage/data"` |  |
| persistence.data.size | string | `"500Gi"` |  |
| persistence.data.storageClass | string | `"nfs-static"` |  |
| persistence.enabled | bool | `true` |  |
| persistence.meta.hostPath | string | `"/var/lib/garage/meta"` |  |
| persistence.meta.size | string | `"5Gi"` |  |
| persistence.meta.storageClass | string | `"longhorn"` |  |
| podAnnotations | object | `{}` | additional pod annotations |
| podSecurityContext | object | `{"fsGroup":100,"fsGroupChangePolicy":"OnRootMismatch","runAsGroup":100,"runAsNonRoot":true,"runAsUser":99}` | Not the upstream image default of 1000. Only correct if the data volume is an NFS export that squashes every client to a fixed uid/gid regardless of the pod's own UID (all_squash) - match podSecurityContext to whatever that export actually squashes to, or Garage's writes fail with "IO error: Permission denied" because the server-side permission check runs as "other". |
| priorityClassName | string | `""` | Optional priority class name to assign to the pods. See https://kubernetes.io/docs/concepts/scheduling-eviction/pod-priority-preemption/ |
| readinessProbe | object | `{}` |  |
| resources | object | `{"limits":{"memory":"2048Mi"},"requests":{"cpu":"100m","memory":"512Mi"}}` | Sized for a small backup-target deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures rather than as slowness.  @schema additionalProperties: true required: [] properties:   requests:     additionalProperties: true     required: []   limits:     additionalProperties: true     required: [] @schema |
| securityContext.capabilities | object | `{"drop":["ALL"]}` | The default security context is heavily restricted, feel free to tune it to your requirements |
| securityContext.readOnlyRootFilesystem | bool | `true` |  |
| service.admin.annotations | object | `{}` | Annotations to add to the admin API service |
| service.admin.enabled | bool | `false` | Expose admin API internally as a Kubernetes service. NOTE: the admin API is excluded by default as it is not consistent across nodes |
| service.annotations | object | `{}` | Annotations to add to the service |
| service.s3.api.port | int | `3900` |  |
| service.s3.web.port | int | `3902` |  |
| service.type | string | `"ClusterIP"` | You can rely on any service to expose your cluster - ClusterIP (+ Ingress) - NodePort (+ Ingress) - LoadBalancer |
| serviceAccount.annotations | object | `{}` | Annotations to add to the service account |
| serviceAccount.create | bool | `true` | Specifies whether a service account should be created |
| serviceAccount.name | string | `""` | The name of the service account to use. If not set and create is true, a name is generated using the fullname template |
| staticVolumes | object | `{"data":{"accessModes":["ReadWriteOnce"],"claimRef":{"name":"data-garage-0"},"enabled":false,"nfs":{"path":"","server":""},"size":"500Gi","storageClassName":"nfs-static"}}` | Static PV for Garage's block data, bound to the PVC the StatefulSet WILL generate (data-<fullname>-0).  The upstream chart renders volumeClaimTemplates and offers no `existingClaim`, so the data volume cannot be pointed at a pre-provisioned PVC any other way. This PV is created with a claimRef matching that generated name, so the dynamically-created PVC binds to it instead of to a fresh dynamically-provisioned volume.  Disabled by default - a consuming GitOps repo should point this at its own NFS export (or remove it entirely and let `persistence.data.storageClass` dynamically provision) through its own values override.  ⚠️ claimRef.name is positional and depends on the release name (`data-<fullname>-0`) and on `deployment.replicaCount` staying 1 - a second replica would claim `data-<fullname>-1`, which has no PV defined here and would silently get an empty dynamically-provisioned volume instead of the intended export. |
| tolerations | list | `[]` |  |
