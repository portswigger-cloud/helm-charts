{{- define "burpsuite.enterprise.initContainerTemplates" -}}
- name: init-burp-download
  image: {{ include "burpsuite.enterprise.image" . }}
  envFrom:
    - configMapRef:
        name: enterprise-env
  command:
    - 'sh'
    - '-c'
    - |
      set -eux

      mkdir -p /tmp/keystores
      mkdir -p /tmp/prefs
      mkdir -p /tmp/burp
      mkdir -p /tmp/logs
      mkdir -p /tmp/data/tmp

      cp -rn /home/burpsuite/burp/* /tmp/burp/ || echo Unable to copy Scanner JAR to volume mount
  volumeMounts:
    - name: home-burpsuite
      mountPath: /tmp
  securityContext:
    capabilities:
      drop:
      - ALL
    readOnlyRootFilesystem: true
    allowPrivilegeEscalation: false
    runAsNonRoot: true
- name: init-enterprise-server-keystore
  image: {{ include "burpsuite.enterprise.image" . }}
  resources:
    limits:
      cpu:
      memory:
    requests:
      cpu:
      memory:
  envFrom:
    - configMapRef:
        name: enterprise-env
    - secretRef:
        name: enterprise-env
  command:
    - 'sh'
    - '-c'
    - |
      set -eux

      /usr/local/burpsuite_enterprise/bin/createKeystore es $BSEE_HTTPS_KEYSTORE_LOCATION $BSEE_HTTPS_KEYSTORE_PASSWORD
  volumeMounts:
    - name: home-burpsuite
      mountPath: /home/burpsuite
  securityContext:
    capabilities:
      drop:
      - ALL
    readOnlyRootFilesystem: true
    allowPrivilegeEscalation: false
    runAsNonRoot: true
{{- $waitForReady := .Values.database.waitForReady | default dict }}
{{- if and (not .Values.database.useEmbedded) $waitForReady.enabled }}
{{- $authority := regexReplaceAll "^(jdbc:)?(postgres(ql)?:)?//" (toString .Values.database.externalUrl) "" }}
{{- $authority = regexReplaceAll "[/?].*$" $authority "" }}
{{- $authority = regexReplaceAll "^.*@" $authority "" }}
{{- $authority = $authority | splitList "," | first | default "" }}
{{- $parsedHost := "" }}
{{- $parsedPort := "" }}
{{- if hasPrefix "[" $authority }}
{{- $parsedHost = regexFind "^\\[[^\\]]*\\]" $authority | trimPrefix "[" | trimSuffix "]" }}
{{- $parsedPort = regexFind "[0-9]+$" (trimPrefix (printf "[%s]:" $parsedHost) $authority) }}
{{- else if regexMatch ":[0-9]+$" $authority }}
{{- $parsedHost = regexReplaceAll ":[0-9]+$" $authority "" }}
{{- $parsedPort = regexFind "[0-9]+$" $authority }}
{{- else }}
{{- $parsedHost = $authority }}
{{- end }}
{{- $host := $waitForReady.host | default $parsedHost | default "postgres-rw" }}
{{- $port := $waitForReady.port | default $parsedPort | default "5432" | toString }}
{{- $user := .Values.database.users.enterprise.connectionUsername | default .Values.database.users.enterprise.username }}
{{- $timeout := int ($waitForReady.timeoutSeconds | default 0) }}
- name: wait-for-postgres
  image: {{ include "burpsuite.database.image" . }}
  resources:
    limits:
      memory: 32Mi
    requests:
      cpu: 10m
      memory: 32Mi
  env:
    - name: PGHOST
      value: {{ $host | quote }}
    - name: PGPORT
      value: {{ $port | quote }}
    - name: PGUSER
      value: {{ $user | quote }}
    - name: WAIT_TIMEOUT_SECONDS
      value: {{ $timeout | quote }}
  command:
    - 'sh'
    - '-c'
    - |
      set -eu

      # pg_isready exit codes: 0 accepting connections, 1 rejecting (starting up), 2 no response, 3 no attempt.
      # -U is required: the pod's uid has no passwd entry, so without it libpq exits 3 without connecting.
      timeout=$WAIT_TIMEOUT_SECONDS
      start=$(date +%s)
      while :; do
        rc=0
        pg_isready -h "$PGHOST" -p "$PGPORT" -U "$PGUSER" -t 3 || rc=$?
        if [ "$rc" -eq 0 ]; then exit 0; fi
        if [ "$rc" -eq 3 ]; then echo "pg_isready could not attempt a connection (invalid parameters)" >&2; exit 1; fi
        if [ "$timeout" -gt 0 ] && [ $(( $(date +%s) - start )) -ge "$timeout" ]; then
          echo "timed out after ${timeout}s waiting for postgres at $PGHOST:$PGPORT" >&2
          exit 1
        fi
        echo "waiting for postgres at $PGHOST:$PGPORT"
        sleep 3
      done
  securityContext:
    capabilities:
      drop:
      - ALL
    readOnlyRootFilesystem: true
    allowPrivilegeEscalation: false
    runAsNonRoot: true
{{- end }}
{{- end -}}