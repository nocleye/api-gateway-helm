{{- define "gw.name" -}}
{{- default "api-gateway" .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "gw.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := include "gw.name" . }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{- define "gw.supportName" -}}
{{- printf "%s-support" (include "gw.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "gw.selectorLabels" -}}
app.kubernetes.io/name: {{ include "gw.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "gw.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{ include "gw.selectorLabels" . }}
app.kubernetes.io/version: {{ .Values.image.tag | default .Chart.AppVersion | trunc 63 | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: nocleye
{{- end }}

{{- define "gw.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "gw.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{- define "gw.image" -}}
{{- if .Values.image.digest }}
{{- printf "%s@%s" .Values.image.repository .Values.image.digest }}
{{- else }}
{{- printf "%s:%s" .Values.image.repository (.Values.image.tag | default .Chart.AppVersion) }}
{{- end }}
{{- end }}

{{/* The gateway listener first, then the port that only redirects to HTTPS. */}}
{{- define "gw.ports" -}}
{{- .Values.gateway.port }}
{{- if (.Values.httpsRedirect).enabled }},{{ .Values.httpsRedirect.port }}{{ end }}
{{- end }}

{{- define "gw.configMapName" -}}
{{- default (include "gw.fullname" .) .Values.config.existingConfigMap }}
{{- end }}

{{- define "gw.tokenSecretName" -}}
{{- default (printf "%s-support-token" (include "gw.fullname" .)) .Values.support.token.existingSecret }}
{{- end }}

{{/* Fails the render early when the values cannot produce a working gateway. */}}
{{- define "gw.validate" -}}
{{- $sources := 0 }}
{{- if .Values.config.content }}{{ $sources = add1 $sources }}{{ end }}
{{- if .Values.config.inline }}{{ $sources = add1 $sources }}{{ end }}
{{- if .Values.config.existingConfigMap }}{{ $sources = add1 $sources }}{{ end }}
{{- if ne (int $sources) 1 }}
{{- fail "Set exactly one of config.content, config.inline or config.existingConfigMap (for example: --set-file config.content=gateway.yaml)." }}
{{- end }}
{{- if and .Values.tls.enabled (not .Values.tls.existingSecret) }}
{{- fail "tls.enabled needs tls.existingSecret: a kubernetes.io/tls Secret with tls.crt and tls.key." }}
{{- end }}
{{- if and .Values.metrics.serviceMonitor.enabled (not .Values.metrics.enabled) }}
{{- fail "metrics.serviceMonitor.enabled needs metrics.enabled." }}
{{- end }}
{{- if (.Values.httpsRedirect).enabled }}
{{- if eq (int .Values.httpsRedirect.servicePort) (int .Values.service.port) }}
{{- fail "httpsRedirect.servicePort and service.port must differ: set service.port to 443." }}
{{- end }}
{{- if has (int .Values.httpsRedirect.port) (list (int .Values.gateway.port) (int .Values.support.port)) }}
{{- fail "httpsRedirect.port must differ from gateway.port and support.port." }}
{{- end }}
{{- end }}
{{- end }}

{{/* Env shared by the gateway container and the config check test. */}}
{{- define "gw.configEnv" -}}
- name: GATEWAY_CONFIG_PATH
  value: {{ .Values.config.fileName | quote }}
{{- with .Values.extraEnv }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/* One projected volume: the config at the root, auths/ and certs/ below it. */}}
{{- define "gw.filesVolume" -}}
- name: gateway-files
  projected:
    defaultMode: 0440
    sources:
      - configMap:
          name: {{ include "gw.configMapName" . }}
          items:
            - key: {{ .Values.config.fileName }}
              path: {{ .Values.config.fileName }}
      {{- if .Values.tls.enabled }}
      - secret:
          name: {{ .Values.tls.existingSecret }}
          items:
            - key: tls.crt
              path: certs/{{ .Values.tls.certFile }}
            - key: tls.key
              path: certs/{{ .Values.tls.keyFile }}
      {{- end }}
      {{- range $dir := list "auths" "certs" }}
      {{- range (index $.Values $dir) }}
      - secret:
          name: {{ .secretName }}
          items:
            {{- range .items }}
            - key: {{ .key }}
              path: {{ $dir }}/{{ .path | default .key }}
            {{- end }}
      {{- end }}
      {{- end }}
{{- end }}
