{{- define "cshield.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "cshield.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- $name := default .Chart.Name .Values.nameOverride -}}
{{- if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "cshield.selectorLabels" -}}
app.kubernetes.io/name: {{ include "cshield.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "cshield.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{ include "cshield.selectorLabels" . }}
app.kubernetes.io/version: {{ .Values.image.tag | default .Chart.AppVersion | quote }}
app.kubernetes.io/component: node-agent
app.kubernetes.io/part-of: coretishield
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{- define "cshield.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
{{- default (include "cshield.fullname" .) .Values.serviceAccount.name -}}
{{- else -}}
{{- default "default" .Values.serviceAccount.name -}}
{{- end -}}
{{- end -}}

{{- define "cshield.image" -}}
{{- if .Values.image.digest -}}
{{- printf "%s@%s" .Values.image.repository .Values.image.digest -}}
{{- else -}}
{{- printf "%s:%s" .Values.image.repository (.Values.image.tag | default .Chart.AppVersion) -}}
{{- end -}}
{{- end -}}

{{- define "cshield.hostNetwork" -}}
{{- if or .Values.hostNetwork .Values.enforcement.enabled -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{/* Agent config overlay merged over the enrolled agent.json (see cmd/cshield-agent applyOverlay). */}}
{{- define "cshield.overlay" -}}
{{- $o := dict
  "root" "/host"
  "proc_root" "/host/proc"
  "environment" .Values.environment
  "criticality" .Values.criticality
  "internet_exposed" .Values.internetExposed
  "exec_version" false
  "evidence_quota_mb" (int .Values.agent.evidenceQuotaMB)
  "evidence_retention_days" (int .Values.agent.evidenceRetentionDays)
  "identity" (dict "report_hostname" .Values.agent.identity.reportHostname "report_addresses" false)
  "self_update" (dict "disabled" true)
  "remediation" (dict "enabled" false "allow_restart" false)
  "enforcement" (dict
      "enabled" .Values.enforcement.enabled
      "adapters" .Values.enforcement.adapters
      "allowlist" .Values.enforcement.allowlist
      "allow_private" .Values.enforcement.allowPrivate
      "max_blocks" (int .Values.enforcement.maxBlocks)
      "max_ttl_seconds" (int .Values.enforcement.maxTTLSeconds)
      "allow_permanent" (default false .Values.enforcement.allowPermanent)
      "fleet_key_file" (ternary "/etc/coretishield/enroll/fleet-key" "" (default false .Values.enforcement.fleetKey)))
-}}
{{- $p := .Values.posture | default dict -}}
{{- $_ := set $o "k8s_posture" (dict
  "enabled" (default false $p.enabled)
  "interval_minutes" (int (default 30 $p.intervalMinutes))
  "approved_registries" (default list $p.approvedRegistries)
  "default_deny_namespaces" $p.defaultDenyNamespaces
  "election" (default "lease" $p.election)
  "lease_name" (default "coretishield-posture" $p.leaseName)
  "namespace" .Release.Namespace
  "agent_selector" (printf "app.kubernetes.io/name=%s,app.kubernetes.io/instance=%s" (include "cshield.name" .) .Release.Name)) -}}
{{- $tl := .Values.trafficLayers | default dict -}}
{{- $_ := set $o "traffic_layers" (dict
  "enabled" (ternary $tl.enabled true (hasKey $tl "enabled"))
  "interval_minutes" (int (default 30 $tl.intervalMinutes))) -}}
{{- $ra := .Values.remoteActions | default dict -}}
{{- $_ := set $o "remote_actions" (dict
  "enabled" (ternary $ra.enabled true (hasKey $ra "enabled"))
  "operate" (ternary $ra.operate true (hasKey $ra "operate"))
  "disabled_actions" (default list $ra.disabledActions)) -}}
{{- $is := .Values.imageScanning | default dict -}}
{{- $_ := set $o "image_scanning" (dict
  "enabled" (and (hasKey $is "enabled") $is.enabled)
  "mode" "kubernetes"
  "trivy_path" "/usr/local/bin/trivy"
  "download" false
  "timeout_seconds" (int (default 600 $is.timeoutSeconds))
  "max_image_mib" (int (default 2048 $is.maxImageMiB))
  "memory_mib" (int (default 512 $is.memoryMiB))
  "rescan_hours" (int (default 24 $is.rescanHours))
  "max_per_cycle" (int (default 5 $is.maxPerCycle))) -}}
{{- $ext := .Values.extSensors | default dict -}}
{{- $es := dict -}}
{{- $wz := $ext.wazuh | default dict -}}
{{- if $wz.enabled -}}
{{- $_ := set $es "wazuh" (dict "enabled" true "path" (default "/var/ossec/logs/alerts/alerts.json" $wz.alertsPath)) -}}
{{- end -}}
{{- $fc := $ext.falco | default dict -}}
{{- if $fc.enabled -}}
{{- $_ := set $es "falco" (dict "enabled" true "path" (default "/var/log/falco/events.json" $fc.alertsPath)) -}}
{{- end -}}
{{- $tg := $ext.tetragon | default dict -}}
{{- if $tg.enabled -}}
{{- $_ := set $es "tetragon" (dict "enabled" true "path" (default "/var/run/cilium/tetragon/tetragon.log" $tg.exportPath)) -}}
{{- end -}}
{{- $oq := $ext.osquery | default dict -}}
{{- if $oq.enabled -}}
{{- $_ := set $es "osquery" (dict "enabled" true "path" (default "/var/log/osquery/osqueryd.results.log" $oq.resultsPath)) -}}
{{- end -}}
{{- $cs := $ext.crowdsec | default dict -}}
{{- if $cs.enabled -}}
{{- $_ := set $es "crowdsec" (dict "enabled" true "url" (default "http://127.0.0.1:8080" $cs.lapiURL) "key_file" (default "/etc/coretishield/crowdsec-bouncer.key" $cs.keyFile)) -}}
{{- end -}}
{{- if $es -}}
{{- $_ := set $o "ext_sensors" $es -}}
{{- end -}}
{{- $rt := .Values.runtime | default dict -}}
{{- $_ := set $o "runtime" (dict "container_scope" (eq (toString $rt.containerScope) "true") "privilege" (ne (toString $rt.privilege) "false") "inbound_observations" (ne (toString $rt.inboundObservations) "false") "inbound_window_minutes" (int (default 60 $rt.inboundWindowMinutes))) -}}
{{- $o = mergeOverwrite $o (deepCopy .Values.agent.extraConfig) -}}
{{- /* These are owned by the chart and cannot be overridden by extraConfig. */ -}}
{{- $_ := set $o "self_update" (dict "disabled" true) -}}
{{- $_ := set $o "remediation" (dict "enabled" false "allow_restart" false) -}}
{{- $_ := set $o "root" "/host" -}}
{{- $_ := set $o "proc_root" "/host/proc" -}}
{{- /* Remote shell: chart-owned so extraConfig cannot switch it on. */ -}}
{{- $rs := .Values.remoteShell | default dict -}}
{{- $_ := set $o "remote_shell" (dict
  "enabled" (eq (toString $rs.enabled) "true")
  "allow_root" (eq (toString $rs.allowRoot) "true")
  "run_as" (default "cshield-shell" $rs.runAs)
  "mode" "nsenter") -}}
{{- $o | toPrettyJson -}}
{{- end -}}

{{/* Host paths of enabled file-based ext sensors; mounted read-only
     (their directories) only when hostMounts.root is off. */}}
{{- define "cshield.extSensorDirs" -}}
{{- $ext := .Values.extSensors | default dict -}}
{{- $dirs := list -}}
{{- range $k, $pk := dict "wazuh" "alertsPath" "falco" "alertsPath" "tetragon" "exportPath" "osquery" "resultsPath" -}}
{{- $s := index $ext $k | default dict -}}
{{- if and $s.enabled (index $s $pk) -}}
{{- $dirs = append $dirs (dir (index $s $pk)) -}}
{{- end -}}
{{- end -}}
{{- $cs := $ext.crowdsec | default dict -}}
{{- if and $cs.enabled $cs.keyFile -}}
{{- $dirs = append $dirs (dir $cs.keyFile) -}}
{{- end -}}
{{- $dirs | uniq | sortAlpha | toJson -}}
{{- end -}}
