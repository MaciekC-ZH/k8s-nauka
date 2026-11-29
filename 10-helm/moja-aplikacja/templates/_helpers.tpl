{{- define "moja-aplikacja.labels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
environment: {{ .Values.environment | default "default" }}
{{- end -}}