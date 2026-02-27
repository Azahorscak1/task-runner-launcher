{{/*
Expand the name of the chart (task-runner-launcher).
*/}}
{{- define "task-runner-launcher.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name (namespaced to avoid global conflicts).
*/}}
{{- define "task-runner-launcher.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := include "task-runner-launcher.name" . }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Standard labels (recommended: https://helm.sh/docs/chart_best_practices/labels/#standard-labels)
*/}}
{{- define "task-runner-launcher.labels" -}}
helm.sh/chart: {{ include "task-runner-launcher.chart" . }}
app.kubernetes.io/name: {{ include "task-runner-launcher.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Chart name and version for the chart label.
*/}}
{{- define "task-runner-launcher.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}
