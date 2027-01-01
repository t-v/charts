{{- /* Each app's own default port, for deriving `url` when it is unset. */ -}}
{{- define "exportarr.defaultPorts" -}}
{{- dict "sonarr" 8989 "radarr" 7878 "lidarr" 8686 "prowlarr" 9696 "bazarr" 6767 "readarr" 8787 "sabnzbd" 8080 | toJson -}}
{{- end -}}

{{- /* The app URL: `url` if set, else http://<app>:<its default port>. */ -}}
{{- define "exportarr.url" -}}
{{- $ports := include "exportarr.defaultPorts" . | fromJson -}}
{{- .Values.url | default (printf "http://%s:%v" .Values.app (get $ports .Values.app)) -}}
{{- end -}}
