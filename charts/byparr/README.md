# byparr

![Version: 0.1.8](https://img.shields.io/badge/Version-0.1.8-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-byparr)](https://artifacthub.io/packages/search?repo=t-v-charts-byparr)

A proxy server that bypasses Cloudflare and DDoS-Guard protection, using a headless browser - a FlareSolverr-compatible API

**Homepage:** <https://github.com/ThePhaseless/Byparr>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/ThePhaseless/Byparr>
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
| autoscaling.targetMemoryUtilizationPercentage | int | `80` |  |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| env[1].name | string | `"LOG_LEVEL"` |  |
| env[1].value | string | `"INFO"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/thephaseless/byparr","tag":""}` | The Byparr image. See https://github.com/ThePhaseless/Byparr/pkgs/container/byparr. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default and should stay that way for most deployments.  ⚠️ Byparr is a HEADLESS PROXY API with no authentication of its own - on a public hostname it is an open request proxy, and SSO in front of it does not help: the clients that consume it (Prowlarr, Jackett, etc.) are non-browser clients that cannot follow an OIDC redirect either. Reach it over cluster DNS instead:   http://<release-name>.<namespace>.svc.cluster.local:8191/ Enable ingress only for a deliberately-scoped debugging need, and prefer `kubectl port-forward` for that over a route at all. |
| livenessProbe | object | `{"failureThreshold":5,"httpGet":{"path":"/health","port":"http"},"initialDelaySeconds":15,"periodSeconds":15,"timeoutSeconds":30}` | Loosened from the Kubernetes probe defaults (1s timeout / 3 tries, i.e. the probe gives up after 3s). A real Cloudflare challenge solve can legitimately take 30-65s with `/health` blocked behind the same single-threaded solver - the Kubernetes defaults kill a healthy pod mid-solve (CrashLoopBackOff, not an actual crash). |
| persistence | object | `{"cache":{"enabled":false,"mountPath":"/cache"}}` | Browser engine cache (downloaded binaries, ~700MB). Disabled by default - a consuming GitOps repo should promote this to real persistent storage through its own values override so the cache survives a restart instead of being re-downloaded every time the pod moves. Read-mostly once populated, so this is a good candidate for a storage class that skips backup/replication overhead if one is available - the cache can always be rebuilt from the internet.  See `persistence` in the `common` library chart's values for the full shape. |
| podSecurityContext | object | `{"fsGroup":1000}` | ⚠️ Required if `persistence.cache` below is backed by a real block volume rather than emptyDir, and only discovered by deploying: the container runs as uid/gid 1000, but a freshly provisioned volume is typically mounted root:root 0755, so the app cannot write to it -      invisible-core: could not resolve the session locale     (PermissionError: [Errno 13] Permission denied)  and the readiness probe never passes. fsGroup makes the kubelet chown the volume to that group and set setgid on it. This did not arise with an emptyDir, which inherits permissive defaults - a real block device does not. /tmp is unaffected either way, since tmpfs is mounted world-writable with the sticky bit regardless. |
| readinessProbe.failureThreshold | int | `5` |  |
| readinessProbe.httpGet.path | string | `"/health"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `15` |  |
| readinessProbe.periodSeconds | int | `15` |  |
| readinessProbe.timeoutSeconds | int | `30` |  |
| resources | object | `{"limits":{"memory":"4096Mi"},"requests":{"cpu":"300m","memory":"3072Mi"}}` | Sized from observed usage in a real deployment. Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures and restarts rather than as slowness.  ⚠️ If `/tmp` is backed by a memory-medium emptyDir (see `volumes` below), its usage is charged to THIS pod's memory cgroup - size the limit to cover the app's own working set plus the full `sizeLimit` of that volume, or an otherwise-healthy browser session can trip an OOMKill that has nothing to do with the app itself. |
| serviceAccount.automount | bool | `true` |  |
| serviceAccount.create | bool | `true` |  |
| services | object | `{"main":{"ports":[{"name":"http","port":8191,"protocol":"TCP"}],"type":"ClusterIP"}}` | Service configuration. |
| strategyType | string | `"Recreate"` |  |
| tmpReaper | object | `{"enabled":true,"intervalSeconds":300,"maxAgeMinutes":15,"mountPath":"/tmp","patterns":["invisible_*","invpw-*"],"resources":{"limits":{"memory":"32Mi"},"requests":{"cpu":"5m","memory":"8Mi"}},"securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true,"runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000},"volumeName":"tmp"}` | Sidecar that deletes browser profiles Byparr left behind in `/tmp`.  WARNING: The "deletes it on close" above does not hold when a session dies mid-solve. Byparr 3.1.1 then leaves its `invisible_profile_*`, `invisible_tmp_*` and `invpw-*` directories behind (upstream ThePhaseless/Byparr#462). Measured in a real deployment: 50 orphaned profiles over three days filled the 512Mi tmpfs, every solve failed with `OSError: [Errno 28] No space left on device`, and Prowlarr reported the Cloudflare-protected indexers as unavailable.  A liveness restart does NOT fix this. An emptyDir lives as long as the POD, not the container, so the restarted container comes back to the same full `/tmp`. Only deleting the pod, or this reaper, clears it.  A solve takes at most about a minute, so anything older than `maxAgeMinutes` is orphaned. Directories are matched by name at the top level of `mountPath` only. |
| tmpReaper.intervalSeconds | int | `300` | Seconds between sweeps. |
| tmpReaper.maxAgeMinutes | int | `15` | Minimum age, by mtime, before a matching directory is removed. |
| tmpReaper.patterns | list | `["invisible_*","invpw-*"]` | Top-level directory names to reap, as `find -name` globs. |
| tmpReaper.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"readOnlyRootFilesystem":true,"runAsGroup":1000,"runAsNonRoot":true,"runAsUser":1000}` | Same uid/gid as the Byparr image. The profiles are created mode 0700, so any other user cannot delete them. |
| tmpReaper.volumeName | string | `"tmp"` | Must match the name of the `/tmp` volume in `volumes` above. |
| volumeMounts | list | `[{"mountPath":"/tmp","name":"tmp"}]` | `/tmp` as a memory-backed emptyDir. Byparr's browser engine creates a scratch profile per session and deletes it on close, so nothing here needs to survive a restart - writing it to disk buys nothing but disk I/O. Measured in a real deployment: a disk-backed `/tmp` was the majority of this app's disk writes, dominated by SQLite profile journalling (cookies/key/storage databases), not by anything in `persistence.cache` below.  ⚠️ `sizeLimit` is not optional. A memory-backed emptyDir is charged to the pod's memory cgroup (see the warning on `resources` above), so an unbounded one turns a runaway browser session into an OOMKill of the whole pod. With a limit, the same runaway instead gets ENOSPC inside the browser - a failure contained to one session. @schema items:   type: object   additionalProperties: true @schema |
| volumes[0].emptyDir.medium | string | `"Memory"` |  |
| volumes[0].emptyDir.sizeLimit | string | `"512Mi"` |  |
| volumes[0].name | string | `"tmp"` |  |
