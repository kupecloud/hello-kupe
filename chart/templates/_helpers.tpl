{{- define "hello-kupe.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "hello-kupe.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s" (include "hello-kupe.name" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{- define "hello-kupe.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" -}}
{{- end -}}

{{- define "hello-kupe.labels" -}}
helm.sh/chart: {{ include "hello-kupe.chart" . }}
app.kubernetes.io/name: {{ include "hello-kupe.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{- define "hello-kupe.selectorLabels" -}}
app.kubernetes.io/name: {{ include "hello-kupe.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "hello-kupe.hostname" -}}
{{- if .Values.httpRoute.hostname -}}
{{- $hostname := .Values.httpRoute.hostname -}}
{{- $domain := .Values.domain -}}
{{- if hasPrefix "*." $hostname -}}
{{- $suffix := trimPrefix "*." $hostname -}}
{{- if or (eq $suffix $domain) (hasSuffix (printf ".%s" $domain) $suffix) (hasSuffix (printf ".%s" $suffix) $domain) -}}
{{- fail (printf "httpRoute.hostname cannot be a wildcard that covers %s names; admission refuses it. Use one exact name." $domain) -}}
{{- end -}}
{{- end -}}
{{- $hostname -}}
{{- else -}}
{{- $tenant := required "A value for tenant is required when httpRoute.hostname is not set" .Values.tenant -}}
{{- $cluster := required "A value for cluster is required when httpRoute.hostname is not set" .Values.cluster -}}
{{- $prefix := .Values.httpRoute.hostPrefix -}}
{{- if lt (len $prefix) 3 -}}
{{- fail "httpRoute.hostPrefix must be at least 3 characters" -}}
{{- end -}}
{{- if contains "--" $prefix -}}
{{- fail "httpRoute.hostPrefix cannot contain --" -}}
{{- end -}}
{{- $label := printf "%s--%s--%s" $prefix $cluster $tenant -}}
{{- if gt (len $label) 63 -}}
{{- fail "Generated hostname first label exceeds the 63-character limit" -}}
{{- end -}}
{{- printf "%s.%s" $label .Values.domain -}}
{{- end -}}
{{- end -}}
