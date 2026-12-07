{{- define "burpsuite.web.containerTemplate" -}}
{{- include "burpsuite.oidc.validate" . }}
- image: {{ include "burpsuite.web.image" . }}
  imagePullPolicy: Always
  name: web
  resources:
    requests:
      memory: {{ .Values.web.resources.memory }}
      cpu: {{ .Values.web.resources.cpu }}
      ephemeral-storage: 1.5Gi
    limits:
      memory: {{ .Values.web.resources.memory }}
  ports:
  - name: web-http
    containerPort: 8080
  - name: web-health
    containerPort: 8088
  - name: web-scim
    containerPort: 8089
  {{- if (.Values.agenticTesting | default dict).enabled }}
  - name: web-burp-at
    containerPort: {{ .Values.agenticTesting.instance.chatPort }}
  {{- end }}
  startupProbe:
    httpGet:
      port: web-health
      path: /health/readiness
    failureThreshold: {{ include "burpsuite.startupProbeFailureThreshold" (list . .Values.web.startupProbe.failureThreshold) }}
    periodSeconds: {{ .Values.web.startupProbe.periodSeconds }}
    timeoutSeconds: {{ .Values.web.startupProbe.timeoutSeconds }}
  livenessProbe:
    httpGet:
      port: web-health
      path: /health/liveness
    failureThreshold: 3
    periodSeconds: 10
    timeoutSeconds: 2
    successThreshold: 1
  readinessProbe:
    httpGet:
      port: web-health
      path: /health/readiness
    failureThreshold: 1
    periodSeconds: 10
    timeoutSeconds: 2
    successThreshold: 1
  securityContext:
    capabilities:
      drop:
      - ALL
    readOnlyRootFilesystem: true
    allowPrivilegeEscalation: false
    runAsNonRoot: true
  envFrom:
    - configMapRef:
        name: web-env
    - secretRef:
        name: web-env
    {{- with .Values.web.envFrom }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
  env:
    - name: KUBERNETES_NODE_NAME
      valueFrom:
        fieldRef:
          fieldPath: spec.nodeName
    - name: KUBERNETES_POD_NAME
      valueFrom:
        fieldRef:
          fieldPath: metadata.name
    - name: KUBERNETES_NAMESPACE
      valueFrom:
        fieldRef:
          fieldPath: metadata.namespace
    - name: KUBERNETES_POD_IP
      valueFrom:
        fieldRef:
          fieldPath: status.podIP
  {{- if .Values.oidc.enabled }}
    - name: BSEE_OIDC_CLIENT_SECRET
      valueFrom:
        secretKeyRef:
          name: {{ required "oidc.clientSecretRef.name is required when OIDC is enabled" .Values.oidc.clientSecretRef.name | quote }}
          key: {{ required "oidc.clientSecretRef.key is required when OIDC is enabled" .Values.oidc.clientSecretRef.key | quote }}
  {{- with .Values.oidc.scim }}
  {{- if .enabled }}
    - name: BSEE_SCIM_BEARER_TOKEN
      valueFrom:
        secretKeyRef:
          name: {{ required "oidc.scim.bearerTokenSecretRef.name is required when SCIM is enabled" (.bearerTokenSecretRef | default dict).name | quote }}
          key: {{ required "oidc.scim.bearerTokenSecretRef.key is required when SCIM is enabled" (.bearerTokenSecretRef | default dict).key | quote }}
  {{- with ((.certificate | default dict).secretRef | default dict) }}
  {{- if .name }}
    - name: BSEE_SCIM_CERTIFICATE_BASE64
      valueFrom:
        secretKeyRef:
          name: {{ .name | quote }}
          key: {{ required "oidc.scim.certificate.secretRef.base64Key is required when a certificate Secret is set" .base64Key | quote }}
  {{- with .passwordKey }}
    - name: BSEE_SCIM_CERTIFICATE_PASSWORD
      valueFrom:
        secretKeyRef:
          name: {{ $.Values.oidc.scim.certificate.secretRef.name | quote }}
          key: {{ . | quote }}
  {{- end }}
  {{- end }}
  {{- end }}
  {{- end }}
  {{- end }}
  {{- end }}
  {{- with .Values.web.env }}
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- if include "burpsuite.fencedStandby.enabled" . }}
    - name: BSEE_HA_LEASE_ENABLED
      value: "true"
  {{- end }}
  volumeMounts:
  - mountPath: /home/burpsuite
    name: home-burpsuite
  - mountPath: /tmp
    name: tmp
{{- end -}}
