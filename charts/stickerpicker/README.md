# stickerpicker

![Version: 1.0.0](https://img.shields.io/badge/Version-1.0.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: c4ac072](https://img.shields.io/badge/AppVersion-c4ac072-informational?style=flat-square)

Static Matrix sticker picker widget, loaded by Element as an unauthenticated iframe

**Homepage:** <https://github.com/maunium/stickerpicker>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/maunium/stickerpicker>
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
| autoscaling | object | `{"enabled":false,"maxReplicas":1,"minReplicas":1,"targetCPUUtilizationPercentage":80}` | Must be present even when disabled - common.deployment reads .Values.autoscaling.enabled with no nil guard and fails to render otherwise. Staying off by default: one pod serves static files, and every replica would re-clone from GitHub on start for no benefit. |
| env[0].name | string | `"TZ"` |  |
| env[0].value | string | `"UTC"` |  |
| extraImages.clonePicker | object | `{"repository":"mirror.gcr.io/alpine/git","tag":"v2.54.0"}` | git, for the clone-picker initContainer. The COMMIT it checks out is pinned separately and deliberately - see the comment there; this only tracks the git client used to fetch it. |
| extraImages.fetchThumbs | object | `{"repository":"mirror.gcr.io/library/python","tag":"3.15-alpine"}` | python, for the fetch-thumbs initContainer. Stdlib only (urllib, json), so the interpreter minor version is free to move. |
| image.pullPolicy | string | `"IfNotPresent"` |  |
| image.repository | string | `"mirror.gcr.io/nginxinc/nginx-unprivileged"` |  |
| image.tag | string | `"1.29-alpine"` |  |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  WARNING: DO NOT PUT AN AUTH PROXY IN FRONT OF THIS ROUTE.  WHY IT CANNOT WORK. This page is loaded by Element as a CROSS-ORIGIN IFRAME (a Matrix widget, sandboxed). A forward-auth redirect to a login portal cannot complete inside a sandboxed frame - the portal would either be refused framing or render a login form the user cannot see, and the session cookie it tried to set would be a third-party cookie that Chrome and Safari block outright. The visible symptom is a blank sticker drawer, with nothing in any log that names the cause. The same reasoning applies to OIDC: there is no server here to hold a session, and the app has no notion of logging in.  WHY IT IS ACCEPTABLE. Nothing secret is served. The content is the upstream static files (public on GitHub) plus `packs/*.json` and the preview thumbnails the `fetch-thumbs` initContainer downloads - metadata and preview images for stickers a consumer deliberately chose to publish. The Matrix token that initContainer uses is NOT in the nginx container and is never reachable over HTTP - only the images it already fetched are. The stickers themselves are ordinary Matrix media and stay behind the homeserver's authenticated media; this origin never serves them.  WARNING: Nothing must set X-Frame-Options or a CSP frame-ancestors on this route either - Element has to be able to frame it.  No homepage tile annotations make sense here: this URL is not something a human visits, it is only ever loaded by Element. |
| initContainers[0] | object | `{"args":["set -e\ngit clone --depth 1 https://github.com/maunium/stickerpicker /tmp/src\ncd /tmp/src\ngit fetch --depth 1 origin c4ac072dd33ae5c89144d0222103786c8d8c1ba4\ngit checkout c4ac072dd33ae5c89144d0222103786c8d8c1ba4\ncp -r web/. /usr/share/nginx/html/\necho \"served commit:\"\ngit rev-parse HEAD\nls -1 /usr/share/nginx/html/\n"],"command":["sh","-c"],"image":"{{ include \"common.imageRef\" (dict \"ctx\" $ \"key\" \"clonePicker\") }}","name":"clone-picker","resources":{"limits":{"memory":"128Mi"},"requests":{"cpu":"50m","memory":"32Mi"}},"volumeMounts":[{"mountPath":"/usr/share/nginx/html","name":"html"}]}` | Fetch the picker's static assets. They are NOT vendored into this chart: they are ~20 files of upstream JavaScript this chart does not modify, and copying them here would mean carrying a fork with no intention of maintaining it.    source: https://github.com/maunium/stickerpicker   commit: c4ac072dd33ae5c89144d0222103786c8d8c1ba4  ("Mark as unmaintained")  WARNING: PINNED TO A COMMIT, NOT A BRANCH. A branch would mean the bytes served could change on any pod restart - a node drain silently shipping different JavaScript, with no git commit here to explain it and nothing to roll back to. The repository is archived, so this commit will never move; keep it in step with appVersion in Chart.yaml.  WARNING: This makes pod start depend on github.com being reachable. Accepted: the failure mode is a pod stuck in Init with a readable git error, it affects only the sticker drawer, and nothing else depends on it. |
| initContainers[1] | object | `{"args":["import json, os, pathlib, urllib.error, urllib.parse, urllib.request\n\nbase = os.environ[\"HOMESERVER\"]\ntoken = os.environ[\"ACCESS_TOKEN\"]\nout = pathlib.Path(\"/thumbs\")\nout.mkdir(parents=True, exist_ok=True)\n\nwanted = {}\nfor pack in sorted(pathlib.Path(\"/packs\").glob(\"*.json\")):\n    if pack.name == \"index.json\":\n        continue\n    try:\n        data = json.loads(pack.read_text(encoding=\"utf-8\"))\n    except ValueError as e:\n        print(f\"{pack.name}: unreadable ({e})\", flush=True)\n        continue\n    for sticker in data.get(\"stickers\", []):\n        mxc = sticker.get(\"url\", \"\")\n        if mxc.startswith(\"mxc://\"):\n            server, _, media = mxc[len(\"mxc://\"):].partition(\"/\")\n            if media:\n                wanted[media] = server\n\nok = fail = 0\nfor media, server in sorted(wanted.items()):\n    target = out / media\n    if target.exists():\n        continue\n    url = (f\"{base}/_matrix/client/v1/media/thumbnail/{server}/\"\n           f\"{urllib.parse.quote(media)}?width=128&height=128&method=scale\")\n    req = urllib.request.Request(url, headers={\"Authorization\": f\"Bearer {token}\"})\n    try:\n        with urllib.request.urlopen(req, timeout=30) as r:\n            target.write_bytes(r.read())\n        ok += 1\n    except (urllib.error.URLError, OSError) as e:\n        fail += 1\n        print(f\"{media}: {e}\", flush=True)\n\nprint(f\"thumbnails: {ok} fetched, {fail} failed, {len(wanted)} referenced\", flush=True)\nif wanted and not ok:\n    raise SystemExit(\"no thumbnail could be fetched - check the stickerpicker token\")\n"],"command":["python3","-c"],"env":[{"name":"HOMESERVER","value":"http://localhost:8008"},{"name":"ACCESS_TOKEN","valueFrom":{"secretKeyRef":{"key":"ACCESS_TOKEN","name":"stickerpicker-media"}}}],"image":"{{ include \"common.imageRef\" (dict \"ctx\" $ \"key\" \"fetchThumbs\") }}","name":"fetch-thumbs","resources":{"limits":{"memory":"128Mi"},"requests":{"cpu":"50m","memory":"32Mi"}},"volumeMounts":[{"mountPath":"/packs","name":"packs","readOnly":true},{"mountPath":"/thumbs","name":"pack-thumbs"}]}` | Build the preview grid. The pack JSON only ever carries mxc:// URLs, while the picker asks this origin for `packs/thumbnails/<media_id>`, so something has to turn one into the other - this is that something.  WARNING: WHY A TOKEN IS UNAVOIDABLE. A homeserver implementing MSC3916 serves authenticated media only - the legacy unauthenticated endpoints are frozen and answer 404 - so the anonymous fetch this used to be cannot be revived. The replacement endpoint needs a bearer token. It should belong to a plain, non-admin bot account whose only power is reading media, and it never leaves the pod: the token is used by this initContainer and is not present in the nginx container at all.  WARNING: TALK TO THE HOMESERVER'S CLUSTER-INTERNAL SERVICE, NOT A PUBLIC NAME. Going out through a public hostname would hairpin through a gateway and make pod start depend on external DNS and a public certificate.  Failures of individual stickers are tolerated (one broken preview), but a run in which NOTHING downloaded is fatal - that is a dead token or a dead homeserver, and failing here is far easier to diagnose than a silently empty drawer. |
| livenessProbe | object | `{"httpGet":{"path":"/","port":"http"},"initialDelaySeconds":10,"periodSeconds":30,"timeoutSeconds":5}` | nginx answers / from the emptyDir the init container filled. If the clone failed the directory is empty and nginx returns 403, which is exactly the "do not send traffic here" signal wanted. |
| nodeSelector | object | `{}` |  |
| packs | object | `{"data":{}}` | Sticker pack metadata and index, served from the ConfigMap rendered by templates/packs-configmap.yaml rather than bundled `.Files.Glob` JSON. A PUBLIC chart cannot ship anyone's sticker packs, so this chart takes the pack content directly through `.Values.packs.data`, a map of `filename.json` -> the JSON content as a STRING, which a consuming GitOps repo builds from its own `packs/*.json` files, e.g.:    packs:     data:       index.json: |         {"packs": ["mypack.json"]}       mypack.json: |         {"title": "My Pack", "stickers": [...]}  This is plain UTF-8 JSON text, unlike the base64-binary pattern a chart with actual images (homepage's `images.data`) needs - a ConfigMap's `data` field accepts it directly.  WARNING: SIZE LIMIT. 90% of 1 MiB once server-side applied (see the ServerSideApply annotation in templates/packs-configmap.yaml) - the render fails with a readable message rather than letting the apply fail with one about object size. |
| podAnnotations | object | `{"checksum/packs":"{{ .Values.packs.data | toYaml | sha256sum }}"}` | Roll the pod when a pack changes. Without this the ConfigMap updates in place and nothing restarts - which for a mounted ConfigMap mostly works out, since the kubelet refreshes the files within a minute or two, but the refresh is not atomic across keys and a pack JSON can briefly reference a thumbnail that is not there yet. Rolling is cheap here; the pod has no state. |
| podSecurityContext | object | `{"fsGroup":101,"runAsGroup":101,"runAsNonRoot":true,"runAsUser":101,"seccompProfile":{"type":"RuntimeDefault"}}` | uid/gid 101 is `nginx` in nginx-unprivileged. The init container runs as the same identity so the files it writes into the emptyDir are readable by the server, and fsGroup makes the empty volume group-writable so a non-root uid can create them in the first place. |
| readinessProbe.httpGet.path | string | `"/"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `5` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| replicaCount | int | `1` |  |
| resources.limits.memory | string | `"64Mi"` |  |
| resources.requests.cpu | string | `"10m"` |  |
| resources.requests.memory | string | `"16Mi"` |  |
| securityContext.allowPrivilegeEscalation | bool | `false` |  |
| securityContext.capabilities.drop[0] | string | `"ALL"` |  |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8080` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| strategyType | string | `"RollingUpdate"` | The served content is rebuilt from scratch into an emptyDir on every start, so two pods briefly overlapping is harmless. |
| tolerations | list | `[]` |  |
| volumeMounts[0].mountPath | string | `"/usr/share/nginx/html"` |  |
| volumeMounts[0].name | string | `"html"` |  |
| volumeMounts[1] | object | `{"mountPath":"/usr/share/nginx/html/packs","name":"packs","readOnly":true}` | Nested inside the mount above. Kubernetes sorts mounts by path depth, so the ConfigMap lands on top of the cloned packs/ directory rather than being hidden by it. |
| volumeMounts[2] | object | `{"mountPath":"/usr/share/nginx/html/packs/thumbnails","name":"pack-thumbs"}` | NOT readOnly: fetch-thumbs writes into it. Nested one level deeper than the packs mount above, which is what keeps it visible - a ConfigMap mount would otherwise hide any subdirectory of itself. |
| volumes | list | `[{"emptyDir":{},"name":"html"},{"configMap":{"name":"stickerpicker-packs"},"name":"packs"},{"emptyDir":{},"name":"pack-thumbs"}]` | No postgres, no redis, no persistence. Every byte served is either cloned at start or comes from the ConfigMap, so there is no state to keep and a pod can be destroyed at any moment without losing anything. |
| volumes[0] | object | `{"emptyDir":{},"name":"html"}` | The document root. emptyDir rather than a PVC precisely so that a restart re-derives the content from the pinned commit instead of accumulating whatever a previous image version happened to leave behind. |
| volumes[1] | object | `{"configMap":{"name":"stickerpicker-packs"},"name":"packs"}` | Pack metadata, from `.Values.packs.data` via templates/packs-configmap.yaml. Mounted OVER the packs/ directory that the upstream checkout also contains (it ships an example index.json), so this chart's own packs are what the picker sees. |
| volumes[2] | object | `{"emptyDir":{},"name":"pack-thumbs"}` | The preview images. NOT a ConfigMap - see the header of templates/packs-configmap.yaml. The fetch-thumbs initContainer below fills this at pod start, which also means previews are rebuilt from the homeserver on every roll and can never drift out of step with the pack JSON next to them. |
