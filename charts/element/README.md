# element

![Version: 0.2.3](https://img.shields.io/badge/Version-0.2.3-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: latest](https://img.shields.io/badge/AppVersion-latest-informational?style=flat-square)

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/t-v-charts-element)](https://artifacthub.io/packages/search?repo=t-v-charts-element)

Element Web - a Matrix chat client, served as a static bundle by nginx

**Homepage:** <https://element.io/>

## Maintainers

| Name | Email | URL |
| ---- | ------ | --- |
| t-v |  | <https://github.com/t-v> |

## Source Code

* <https://github.com/element-hq/element-web>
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
| configMaps | object | `{"config":{"data":{"config.json":"{\n  \"default_server_config\": {\n    \"m.homeserver\": {\n      \"base_url\": \"https://matrix.example.com\",\n      \"server_name\": \"matrix.example.com\"\n    }\n  },\n  \"disable_custom_urls\": true,\n  \"disable_guests\": true,\n  \"disable_3pid_login\": true,\n  \"integrations_ui_url\": \"\",\n  \"integrations_rest_url\": \"\",\n  \"integrations_widgets_urls\": [],\n  \"brand\": \"Element\",\n  \"default_theme\": \"dark\",\n  \"show_labs_settings\": false,\n  \"room_directory\": {\n    \"servers\": [\"matrix.example.com\"]\n  },\n  \"element_call\": {\n    \"use_exclusively\": true\n  },\n  \"setting_defaults\": {\n    \"breadcrumbs\": true\n  }\n}\n"}}}` | -------------------------------------------------------------------------  ⚠️ HOW THIS FILE ACTUALLY REACHES NGINX - it is not the obvious path.  nginx's root is /usr/share/nginx/html, which is a SYMLINK to /app. But the `location /config` block does NOT serve from there: the image's /docker-entrypoint.d/18-load-element-modules.sh runs      cp /app/config*.json /tmp/element-web-config/  at startup and nginx serves /config* out of /tmp/element-web-config.  The consequence is that mounting a ConfigMap at /app/config.json (subPath, so the rest of /app survives) IS picked up - the entrypoint copies it before nginx starts. Verified by mounting a marked file and curling /config.json back, rather than assumed from the nginx config.  ⚠️ subPath is not optional. Mounting the ConfigMap as a directory over /app would replace the entire application bundle with one file.  ⚠️ EVERY FIELD HERE IS A DEFAULT, not this chart's opinion of what a deployment should look like - replace the whole config.json through a consuming GitOps repo's own values override to point at a real homeserver. The notes below explain WHY each field is shaped this way, because the reasoning does not change between deployments even though the values (hostnames, branding) do. |
| env[0].name | string | `"ELEMENT_WEB_PORT"` |  |
| env[0].value | string | `"8080"` |  |
| image | object | `{"pullPolicy":"IfNotPresent","repository":"ghcr.io/element-hq/element-web","tag":""}` | The Element Web image. See https://github.com/element-hq/element-web/pkgs/container/element-web.  WARNING: ELEMENT_WEB_PORT=8080 IS MANDATORY. THE IMAGE'S OWN DEFAULT IS BROKEN.  The image sets ELEMENT_WEB_PORT=80 in its Dockerfile and runs as uid 101 (`nginx`), non-root. Those two facts contradict each other: starting the image unmodified crashloops immediately with    bind() to 0.0.0.0:80 failed (13: Permission denied)  8080 is also what the image's own ExposedPorts declares, so this is the value upstream actually tests - the env default is the outlier. Verified by running the image, not inferred from the Dockerfile. This env entry is part of this chart's defaults for exactly that reason - removing it does not degrade anything gracefully; the pod never becomes ready. |
| ingress | object | `{"enabled":false,"hosts":[]}` | Gateway API HTTPRoute configuration. Disabled by default - a consuming GitOps repo supplies a real hostname through its own values override.  A consumer should generally NOT put an ExtAuthz/SSO policy in front of this route. Element is a static bundle; there is nothing behind the route to protect - all authentication happens when the bundle talks to the homeserver configured in `configMaps.config` below. Gating the page itself adds a redundant second login for no real gain, and breaks consistency with Element Desktop/mobile, which talk to the homeserver directly and would then follow different access rules than the web client. |
| livenessProbe | object | `{"httpGet":{"path":"/version","port":"http"},"initialDelaySeconds":15,"periodSeconds":30,"timeoutSeconds":5}` | /version is the cheapest 200 the image serves - a handful of bytes, no-cache, and no dependency on the configured homeserver being up. Probing "/" would work too but pulls the whole index.html through on every check, and probing /config.json would make the pod's health depend on this ConfigMap parsing, which the readiness of a static file server should not. |
| podAnnotations | object | see values.yaml | Rolls the pod when config.json changes. Without this an edit syncs cleanly and Argo reports Synced while the running pod still serves the old config. |
| podSecurityContext | object | `{}` |  |
| readinessProbe.httpGet.path | string | `"/version"` |  |
| readinessProbe.httpGet.port | string | `"http"` |  |
| readinessProbe.initialDelaySeconds | int | `5` |  |
| readinessProbe.periodSeconds | int | `10` |  |
| readinessProbe.timeoutSeconds | int | `5` |  |
| resources | object | `{"limits":{"memory":"128Mi"},"requests":{"cpu":"10m","memory":"32Mi"}}` | Deliberately NO cpu limit - CFS throttling starves health handlers and shows up as mysterious probe failures rather than as slowness. |
| securityContext | object | `{"allowPrivilegeEscalation":false,"runAsGroup":101,"runAsUser":101}` | Matches the image: it runs as uid/gid 101 (`nginx`) and its writable paths (/var/cache/nginx, /tmp) are already owned by that user. Set explicitly so a future base-image change that starts as root is caught here rather than silently running the web server with more privilege than it needs. |
| serviceAccount.automount | bool | `false` |  |
| serviceAccount.create | bool | `true` |  |
| services.main.ports[0].name | string | `"http"` |  |
| services.main.ports[0].port | int | `8080` |  |
| services.main.ports[0].protocol | string | `"TCP"` |  |
| services.main.type | string | `"ClusterIP"` |  |
| volumeMounts[0].mountPath | string | `"/app/config.json"` |  |
| volumeMounts[0].name | string | `"config"` |  |
| volumeMounts[0].readOnly | bool | `true` |  |
| volumeMounts[0].subPath | string | `"config.json"` |  |
| volumes[0].configMap.name | string | `"element-config"` |  |
| volumes[0].name | string | `"config"` |  |
