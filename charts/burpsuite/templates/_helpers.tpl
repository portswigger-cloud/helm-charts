{{- define "burpsuite.oidc.validate" -}}
{{- if not (kindIs "bool" .Values.oidc.enabled) -}}
{{- fail "oidc.enabled must be a boolean" -}}
{{- end -}}
{{- $scim := .Values.oidc.scim | default dict -}}
{{- if and (hasKey $scim "enabled") (not (kindIs "bool" $scim.enabled)) -}}
{{- fail "oidc.scim.enabled must be a boolean" -}}
{{- end -}}
{{- if and .Values.oidc.enabled $scim.enabled (not (kindIs "bool" $scim.useTls)) -}}
{{- fail "oidc.scim.useTls must be set to a boolean when SCIM is enabled" -}}
{{- end -}}
{{- range $key := list "requireScim" "blockScimPasswords" -}}
{{- $value := index $.Values.oidc $key -}}
{{- if not (or (kindIs "invalid" $value) (kindIs "bool" $value)) -}}
{{- fail (printf "oidc.%s must be a boolean or unset" $key) -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Expand the name of the chart.
*/}}
{{- define "burpsuite.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified web app name.
*/}}
{{- define "burpsuite.web.fullname" -}}
{{- $name := include "burpsuite.fullname" . | trunc 59 | trimSuffix "-" }}
{{- printf "%s-web" $name }}
{{- end }}

{{/*
Create a default fully qualified enterprise app name.
*/}}
{{- define "burpsuite.enterprise.fullname" -}}
{{- $name := include "burpsuite.fullname" . | trunc 52 | trimSuffix "-" }}
{{- printf "%s-enterprise" $name }}
{{- end }}

{{- define "burpsuite.enterprise.version" -}}
{{- coalesce .Values.enterprise.image.tag .Values.global.image.tag .Chart.AppVersion }}
{{- end -}}

{{- define "burpsuite.enterprise.image" -}}
{{- if include "burpsuite.fencedStandby.enabled" . -}}
{{- include "burpsuite.fencedStandby.image" (list . "enterprise") -}}
{{- else if .Values.enterprise.image.sha256 -}}
{{- printf "%s/%s:%s@sha256:%s" (.Values.enterprise.image.registry | default .Values.global.image.registry) .Values.enterprise.image.repository (include "burpsuite.enterprise.version" .) (trimPrefix "sha256:" .Values.enterprise.image.sha256) }}
{{- else -}}
{{- printf "%s/%s:%s" (.Values.enterprise.image.registry | default .Values.global.image.registry) .Values.enterprise.image.repository (include "burpsuite.enterprise.version" .) }}
{{- end -}}
{{- end -}}

{{- define "burpsuite.web.version" -}}
{{- coalesce .Values.web.image.tag .Values.global.image.tag .Chart.AppVersion }}
{{- end -}}

{{- define "burpsuite.web.image" -}}
{{- if include "burpsuite.fencedStandby.enabled" . -}}
{{- include "burpsuite.fencedStandby.image" (list . "web") -}}
{{- else if .Values.web.image.sha256 -}}
{{- printf "%s/%s:%s@sha256:%s" (.Values.web.image.registry | default .Values.global.image.registry) .Values.web.image.repository (include "burpsuite.web.version" .) (trimPrefix "sha256:" .Values.web.image.sha256) }}
{{- else -}}
{{- printf "%s/%s:%s" (.Values.web.image.registry | default .Values.global.image.registry) .Values.web.image.repository (include "burpsuite.web.version" .) }}
{{- end -}}
{{- end -}}

{{- define "burpsuite.agent.version" -}}
{{- coalesce .Values.agent.image.tag .Values.global.image.tag .Chart.AppVersion }}
{{- end -}}

{{- define "burpsuite.agent.image" -}}
{{- printf "%s/%s:%s" (.Values.agent.image.registry | default .Values.global.image.registry) .Values.agent.image.repository (include "burpsuite.agent.version" .) }}
{{- end -}}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "burpsuite.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "burpsuite.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "burpsuite.labels" -}}
helm.sh/chart: {{ include "burpsuite.chart" . }}
{{ include "burpsuite.selectorLabels" . }}
app.kubernetes.io/version: {{ (include "burpsuite.enterprise.version" .) | replace "+" "_" | trunc 63 | trimSuffix "-" | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "burpsuite.selectorLabels" -}}
app.kubernetes.io/name: {{ include "burpsuite.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Pod labels
*/}}
{{- define "burpsuite.pod.labels" -}}
{{ include "burpsuite.selectorLabels" . }}
app.kubernetes.io/version: {{ (include "burpsuite.enterprise.version" .) | replace "+" "_" | trunc 63 | trimSuffix "-" | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
"true" when the fenced standby is on, else empty. Tolerates a null fencedStandby key.
*/}}
{{- define "burpsuite.fencedStandby.enabled" -}}
{{- if (.Values.fencedStandby | default dict).enabled }}true{{ end -}}
{{- end }}

{{/*
The image built with the lease gate for one container, from fencedStandby.image. Fails unless it is pinned to
a digest. Usage: include "burpsuite.fencedStandby.image" (list . "enterprise")
*/}}
{{- define "burpsuite.fencedStandby.image" -}}
{{- $context := index . 0 -}}
{{- $container := index . 1 -}}
{{- $ref := get ($context.Values.fencedStandby.image | default dict) $container | default "" | toString -}}
{{- if not (regexMatch "^[^@[:space:]]+@sha256:[0-9a-f]{64}$" $ref) -}}
{{- fail (printf "fencedStandby.image.%s must be the %s image built with the lease gate, pinned to a digest (<image>@sha256:<digest>), got %q" $container $container $ref) -}}
{{- end -}}
{{- $ref -}}
{{- end }}

{{/*
At most one pod, or fencedStandby.replicas while the fenced standby is on and the instance is active.
*/}}
{{- define "burpsuite.replicas" -}}
{{- $replicas := min .Values.replicaCount 1 -}}
{{- if and (include "burpsuite.fencedStandby.enabled" .) (gt (int $replicas) 0) -}}
{{- int .Values.fencedStandby.replicas -}}
{{- else -}}
{{- $replicas -}}
{{- end -}}
{{- end }}

{{/*
pod.affinity, plus, while the fenced standby is on, a rule that puts each copy on its own node.
*/}}
{{- define "burpsuite.pod.affinity" -}}
{{- $affinity := deepCopy (.Values.pod.affinity | default dict) -}}
{{- if include "burpsuite.fencedStandby.enabled" . -}}
{{- $podAntiAffinity := get $affinity "podAntiAffinity" | default dict -}}
{{- $required := get $podAntiAffinity "requiredDuringSchedulingIgnoredDuringExecution" | default list -}}
{{- $term := dict "topologyKey" "kubernetes.io/hostname" "labelSelector" (dict "matchLabels" (include "burpsuite.selectorLabels" . | fromYaml)) -}}
{{- $_ := set $podAntiAffinity "requiredDuringSchedulingIgnoredDuringExecution" (append $required $term) -}}
{{- $_ := set $affinity "podAntiAffinity" $podAntiAffinity -}}
{{- end -}}
{{- if $affinity -}}
{{- tpl (toYaml $affinity) . -}}
{{- end -}}
{{- end }}

{{/*
topologySpreadConstraints, plus, while the fenced standby is on, a preference for copies in different zones.
Kubernetes rejects two constraints with the same topologyKey and whenUnsatisfiable, so a zone / ScheduleAnyway
constraint already in the values is kept in place of it.
*/}}
{{- define "burpsuite.pod.topologySpreadConstraints" -}}
{{- $constraints := .Values.topologySpreadConstraints | default list -}}
{{- $hasZoneSpread := false -}}
{{- range $constraints -}}
{{- if and (eq (toString .topologyKey) "topology.kubernetes.io/zone") (eq (toString .whenUnsatisfiable) "ScheduleAnyway") -}}
{{- $hasZoneSpread = true -}}
{{- end -}}
{{- end -}}
{{- if and (include "burpsuite.fencedStandby.enabled" .) (not $hasZoneSpread) -}}
{{- $constraints = append $constraints (dict "maxSkew" 1 "topologyKey" "topology.kubernetes.io/zone" "whenUnsatisfiable" "ScheduleAnyway" "labelSelector" (dict "matchLabels" (include "burpsuite.selectorLabels" . | fromYaml))) -}}
{{- end -}}
{{- if $constraints -}}
{{- tpl (toYaml $constraints) . -}}
{{- end -}}
{{- end }}

{{/*
A container's startup probe failureThreshold: as set, or at least fencedStandby.startupProbeFailureThreshold
while the fenced standby is on. Usage: include "burpsuite.startupProbeFailureThreshold" (list . <threshold>)
*/}}
{{- define "burpsuite.startupProbeFailureThreshold" -}}
{{- $context := index . 0 -}}
{{- $threshold := index . 1 -}}
{{- if include "burpsuite.fencedStandby.enabled" $context -}}
{{- max $threshold $context.Values.fencedStandby.startupProbeFailureThreshold -}}
{{- else -}}
{{- $threshold -}}
{{- end -}}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "burpsuite.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "burpsuite.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Fetch given field from existing enterprise secret or generate a new random value
*/}}
{{- define "burpsuite.enterprise.fetchOrCreateSecretField" -}}
{{- $context := index . 0 -}}
{{- $secretFieldName := index . 1 -}}

{{- $secretObj := (lookup "v1" "Secret" $context.Release.Namespace  "enterprise-env") | default dict }}
{{- $secretData := (get $secretObj "data") | default dict }}
{{- $secretFieldValue := (get $secretData $secretFieldName) | default (randAlphaNum 30 | b64enc) }}
{{- $secretFieldValue -}}
{{- end -}}

{{- define "burpsuite.enterprise.secretValue" -}}
{{- $context := index . 0 -}}
{{- $suppliedValue := index . 1 -}}
{{- $secretFieldName := index . 2 -}}
{{- if $suppliedValue -}}
{{ $suppliedValue | b64enc }}
{{- else -}}
{{ include "burpsuite.enterprise.fetchOrCreateSecretField"  (list $context $secretFieldName) }}
{{- end -}}
{{- end -}}

{{/*
Fetch given field from existing web secret or generate a new random value
*/}}
{{- define "burpsuite.web.fetchOrCreateSecretField" -}}
{{- $context := index . 0 -}}
{{- $secretFieldName := index . 1 -}}

{{- $secretObj := (lookup "v1" "Secret" $context.Release.Namespace  "web-env") | default dict }}
{{- $secretData := (get $secretObj "data") | default dict }}
{{- $secretFieldValue := (get $secretData $secretFieldName) | default (randAlphaNum 30 | b64enc) }}
{{- $secretFieldValue -}}
{{- end -}}

{{- define "burpsuite.web.secretValue" -}}
{{- $context := index . 0 -}}
{{- $suppliedValue := index . 1 -}}
{{- $secretFieldName := index . 2 -}}
{{- if $suppliedValue -}}
{{ $suppliedValue | b64enc }}
{{- else -}}
{{ include "burpsuite.web.fetchOrCreateSecretField"  (list $context $secretFieldName) }}
{{- end -}}
{{- end -}}

{{/*
Fetch given field from existing enterprise secret or generate a new random value
*/}}
{{- define "burpsuite.database.fetchOrCreateSecretField" -}}
{{- $context := index . 0 -}}
{{- $secretFieldName := index . 1 -}}

{{- $secretObj := (lookup "v1" "Secret" $context.Release.Namespace  "database-env") | default dict }}
{{- $secretData := (get $secretObj "data") | default dict }}
{{- $secretFieldValue := (get $secretData $secretFieldName) | default (randAlphaNum 30 | b64enc) }}
{{- $secretFieldValue -}}
{{- end -}}

{{- define "burpsuite.database.secretValue" -}}
{{- $context := index . 0 -}}
{{- $suppliedValue := index . 1 -}}
{{- $secretFieldName := index . 2 -}}
{{- if $suppliedValue -}}
{{ $suppliedValue | b64enc }}
{{- else -}}
{{ include "burpsuite.database.fetchOrCreateSecretField"  (list $context $secretFieldName) }}
{{- end -}}
{{- end -}}

{{- define "burpsuite.database.image" -}}
{{- if .Values.database.image.sha256 -}}
{{- printf "%s/%s:%s@sha256:%s" (.Values.database.image.registry | default .Values.global.image.registry) .Values.database.image.repository .Values.database.image.tag (trimPrefix "sha256:" .Values.database.image.sha256) }}
{{- else -}}
{{- printf "%s/%s:%s" (.Values.database.image.registry | default .Values.global.image.registry) .Values.database.image.repository .Values.database.image.tag }}
{{- end -}}
{{- end -}}

{{- define "burpsuite.database.init" -}}
{{- $enterpriseUserPassword := include "burpsuite.enterprise.secretValue" (list . .Values.database.users.enterprise.password "BSEE_ADMIN_REPOSITORY_PASSWORD") -}}
{{- $scannerUserPassword := include "burpsuite.enterprise.secretValue" (list . .Values.database.users.scanner.password "BSEE_AGENT_REPOSITORY_PASSWORD") }}
CREATE USER {{ .Values.database.users.enterprise.username }} PASSWORD '{{ $enterpriseUserPassword }}';
CREATE USER {{ .Values.database.users.scanner.username }} PASSWORD '{{ $scannerUserPassword }}';

CREATE DATABASE burp_enterprise;
ALTER DATABASE burp_enterprise OWNER TO {{ .Values.database.users.enterprise.username }};
GRANT ALL ON DATABASE burp_enterprise TO {{ .Values.database.users.enterprise.username }};

\c burp_enterprise

CREATE SCHEMA burp_enterprise AUTHORIZATION {{ .Values.database.users.enterprise.username }};
GRANT USAGE ON SCHEMA burp_enterprise TO {{ .Values.database.users.scanner.username }};
ALTER USER {{ .Values.database.users.scanner.username }} SET search_path = "burp_enterprise";
{{- end -}}

{{- define "burpsuite.database.url" -}}
{{- if .Values.database.useEmbedded -}}
jdbc:postgresql://localhost:5432/burp_enterprise
{{- else -}}
{{ .Values.database.externalUrl }}
{{- end -}}
{{- end -}}

{{/*
Renders a value that contains template.
Usage:
{{ include "burpsuite.tplvalues.render" ( dict "value" .Values.path.to.the.Value "context" $) }}
*/}}
{{- define "burpsuite.tplvalues.render" -}}
    {{- if typeIs "string" .value }}
        {{- tpl .value .context }}
    {{- else }}
        {{- tpl (.value | toYaml) .context }}
    {{- end }}
{{- end -}}
