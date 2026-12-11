terraform {
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.10"
    }
    grafana = {
      source  = "grafana/grafana"
      version = "~> 4.44"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.14"
    }
  }
}

ephemeral "vault_kv_secret_v2" "grafana_admin" {
  mount = "kv-infra"
  name  = "grafana/admin/credentials"
}

provider "grafana" {
  url  = var.grafana_url
  auth = "${ephemeral.vault_kv_secret_v2.grafana_admin.data["admin_user"]}:${ephemeral.vault_kv_secret_v2.grafana_admin.data["admin_password"]}"
}

resource "grafana_folder" "alerts" {
  title = "Alerts"
  uid   = "alerts"
}

resource "grafana_mute_timing" "always" {
  name = "always"

  intervals {}
}

resource "grafana_notification_policy" "root" {
  contact_point = "grafana-default-email"
  group_by      = ["grafana_folder", "alertname"]

  policy {
    mute_timings = [grafana_mute_timing.always.name]
  }
}

module "vault_alerts" {
  source            = "../../shared/grafana-alertrules"
  group_name        = "vault"
  folder_title      = "Vault"
  parent_folder_uid = grafana_folder.alerts.uid
  rules = [
    {
      name        = "VaultDown"
      expr        = "up{job=~\".*vault.*\"} == 0"
      for         = "5m"
      severity    = "critical"
      summary     = "Vault instance is down"
      description = "Vault instance {{ $labels.instance }} has been down for more than 5 minutes."
    },
    {
      name        = "VaultSealed"
      expr        = "vault_core_unsealed == 0"
      for         = "1m"
      severity    = "critical"
      summary     = "Vault instance is sealed"
      description = "Vault instance {{ $labels.instance }} is sealed. Immediate action required to unseal."
    },
    {
      name        = "VaultHighResponseTime"
      expr        = "histogram_quantile(0.99, rate(vault_barrier_get_bucket[5m])) > 0.5"
      for         = "10m"
      severity    = "warning"
      summary     = "Vault high response time"
      description = "Vault instance {{ $labels.instance }} p99 barrier get latency is {{ $values.B.Value | humanize }}s, exceeding 0.5s threshold."
    },
    {
      name        = "VaultHighErrorRate"
      expr        = "rate(vault_audit_log_request_failure[5m]) > 0"
      for         = "5m"
      severity    = "warning"
      summary     = "Vault audit log request failures detected"
      description = "Vault instance {{ $labels.instance }} is experiencing audit log request failures at a rate of {{ $values.B.Value | humanize }}/s."
    },
    {
      name        = "VaultLeaderLost"
      expr        = "vault_core_active == 0"
      for         = "5m"
      severity    = "critical"
      summary     = "Vault has no active leader"
      description = "No active Vault leader detected on {{ $labels.instance }} for more than 5 minutes."
    },
    {
      name        = "VaultTokenExpiringSoon"
      expr        = "vault_token_lookup_ttl < 3600"
      for         = "5m"
      severity    = "warning"
      summary     = "Vault token expiring soon"
      description = "Vault token on {{ $labels.instance }} has a TTL of {{ $values.B.Value | humanize }}s, which is less than 1 hour."
    },
    {
      name        = "VaultPKICertIssuanceFailure"
      expr        = "increase(vault_secret_kv_count{mount_point=\"pki_int\"}[10m]) == 0 and increase(vault_route_handle_request_count{mount_point=\"pki_int\"}[10m]) > 0"
      for         = "10m"
      severity    = "warning"
      summary     = "Vault PKI certificate issuance failure"
      description = "PKI certificate issuance requests are being made on {{ $labels.instance }} but no new certificates are being issued."
    },
  ]
  providers = {
    grafana = grafana
  }
}

module "seaweedfs_alerts" {
  source            = "../../shared/grafana-alertrules"
  group_name        = "seaweedfs"
  folder_title      = "SeaweedFS Alerts"
  parent_folder_uid = grafana_folder.alerts.uid
  rules = [
    {
      name        = "SeaweedFSMasterDown"
      expr        = "up{job=~\".*seaweedfs-master.*\"} == 0"
      for         = "5m"
      severity    = "critical"
      summary     = "SeaweedFS master is down"
      description = "SeaweedFS master {{ $labels.instance }} has been down for more than 5 minutes."
    },
    {
      name        = "SeaweedFSVolumeServerDown"
      expr        = "up{job=~\".*seaweedfs-volume.*\"} == 0"
      for         = "5m"
      severity    = "critical"
      summary     = "SeaweedFS volume server is down"
      description = "SeaweedFS volume server {{ $labels.instance }} has been down for more than 5 minutes."
    },
    {
      name        = "SeaweedFSFilerDown"
      expr        = "up{job=~\".*seaweedfs-filer.*\"} == 0"
      for         = "5m"
      severity    = "critical"
      summary     = "SeaweedFS filer is down"
      description = "SeaweedFS filer {{ $labels.instance }} has been down for more than 5 minutes."
    },
    {
      name        = "SeaweedFSDiskUsageHigh"
      expr        = "seaweedfs_disk_used_bytes / seaweedfs_disk_total_bytes > 0.85"
      for         = "10m"
      severity    = "warning"
      summary     = "SeaweedFS disk usage high"
      description = "SeaweedFS node {{ $labels.instance }} disk usage is {{ $values.B.Value | humanizePercentage }}, exceeding 85% threshold."
    },
  ]
  providers = {
    grafana = grafana
  }
}

module "cert_manager_alerts" {
  source            = "../../shared/grafana-alertrules"
  group_name        = "cert-manager"
  folder_title      = "cert-manager"
  parent_folder_uid = grafana_folder.alerts.uid
  rules = [
    {
      name        = "CertManagerDown"
      expr        = "up{job=~\".*cert-manager.*\"} == 0"
      for         = "5m"
      severity    = "critical"
      summary     = "cert-manager is down"
      description = "cert-manager instance {{ $labels.instance }} has been down for more than 5 minutes."
    },
    {
      name        = "CertificateExpiringSoon"
      expr        = "(certmanager_certificate_expiration_timestamp_seconds - time()) < 604800"
      for         = "1h"
      severity    = "warning"
      summary     = "Certificate expiring soon"
      description = "Certificate {{ $labels.name }} in namespace {{ $labels.namespace }} will expire in less than 7 days."
    },
    {
      name        = "CertificateExpiryCritical"
      expr        = "(certmanager_certificate_expiration_timestamp_seconds - time()) < 86400"
      for         = "10m"
      severity    = "critical"
      summary     = "Certificate expiry critical"
      description = "Certificate {{ $labels.name }} in namespace {{ $labels.namespace }} will expire in less than 24 hours."
    },
    {
      name        = "CertificateNotReady"
      expr        = "certmanager_certificate_ready_status{condition=\"False\"} == 1"
      for         = "15m"
      severity    = "warning"
      summary     = "Certificate is not ready"
      description = "Certificate {{ $labels.name }} in namespace {{ $labels.namespace }} has been in a not-ready state for more than 15 minutes."
    },
  ]
  providers = {
    grafana = grafana
  }
}

locals {
  bookstore_access_logs = "{service_name=~\".+\"} | namespace=\"bookstore\" | json | __error__=\"\" | user_uid != \"\""
}

module "security_alerts" {
  source            = "../../shared/grafana-alertrules"
  group_name        = "user-anomaly"
  folder_title      = "Security"
  parent_folder_uid = grafana_folder.alerts.uid
  datasource_uid    = "loki"
  datasource_type   = "loki"
  rules = [
    {
      name        = "UserRequestRateHigh"
      expr        = "sum by (user_uid) (count_over_time(${local.bookstore_access_logs} [5m])) > 1500"
      for         = "5m"
      severity    = "warning"
      summary     = "User is issuing an abnormal request volume"
      description = "user_uid {{ $labels.user_uid }} made {{ $values.B.Value | humanize }} backend requests in 5 minutes (> 5 req/s sustained); likely automation or scraping."
    },
    {
      name        = "UserClientErrorBurst"
      expr        = "sum by (user_uid) (count_over_time(${local.bookstore_access_logs} | status >= 400 | status < 500 [5m])) > 100"
      for         = "5m"
      severity    = "warning"
      summary     = "User is generating a burst of 4xx responses"
      description = "user_uid {{ $labels.user_uid }} received {{ $values.B.Value | humanize }} 4xx responses in 5 minutes; probing, fuzzing or a broken client."
    },
    {
      name        = "UserAuthorizationDenied"
      expr        = "sum by (user_uid) (count_over_time(${local.bookstore_access_logs} | status = 403 [5m])) > 20"
      for         = "0s"
      severity    = "critical"
      summary     = "User repeatedly denied by authorization"
      description = "user_uid {{ $labels.user_uid }} hit {{ $values.B.Value | humanize }} 403s in 5 minutes; likely enumerating other users' resources."
    },
    {
      name        = "UserOrderPlacementBurst"
      expr        = "sum by (user_uid) (count_over_time(${local.bookstore_access_logs} | app=\"order\" | method=\"POST\" | path=\"/api/v1/orders/saga/place\" [10m])) > 10"
      for         = "0s"
      severity    = "warning"
      summary     = "User placing orders at an abnormal rate"
      description = "user_uid {{ $labels.user_uid }} started {{ $values.B.Value | humanize }} place-order sagas in 10 minutes."
    },
    {
      name        = "UserCancellationBurst"
      expr        = "sum by (user_uid) (count_over_time(${local.bookstore_access_logs} | app=\"order\" | method=\"POST\" | path=~\"/api/v1/orders/[^/]+/cancellation\" [1h])) > 5"
      for         = "0s"
      severity    = "warning"
      summary     = "User cancelling orders at an abnormal rate"
      description = "user_uid {{ $labels.user_uid }} requested {{ $values.B.Value | humanize }} order cancellations in 1 hour; possible refund farming."
    },
    {
      name        = "UserReviewWriteBurst"
      expr        = "sum by (user_uid) (count_over_time(${local.bookstore_access_logs} | app=\"customer\" | method=\"POST\" | path=~\"/api/v1/customers/[^/]+/reviews\" [10m])) > 20"
      for         = "0s"
      severity    = "warning"
      summary     = "User posting reviews at an abnormal rate"
      description = "user_uid {{ $labels.user_uid }} posted {{ $values.B.Value | humanize }} reviews in 10 minutes; likely review spam."
    },
    {
      name        = "ClientIpManyUsers"
      expr        = "count by (client_ip) (sum by (client_ip, user_uid) (count_over_time(${local.bookstore_access_logs} [15m]))) > 10"
      for         = "0s"
      severity    = "critical"
      summary     = "Single client IP acting as many users"
      description = "client_ip {{ $labels.client_ip }} authenticated as {{ $values.B.Value | humanize }} distinct users in 15 minutes; credential stuffing or shared automation."
    },
    {
      name            = "EdgeRateLimitTripping"
      datasource_uid  = "prometheus"
      datasource_type = "prometheus"
      expr            = "sum by (destination_service) (rate(istio_requests_total{reporter=\"source\", response_code=\"429\"}[5m])) > 1"
      for             = "5m"
      severity        = "warning"
      summary         = "Edge rate limit is rejecting traffic"
      description     = "{{ $labels.destination_service }} is returning {{ $values.B.Value | humanize }} 429/s for 5 minutes; either an attack is being throttled or the bucket is too small."
    },
    {
      name            = "AuthFailureSpike"
      datasource_uid  = "prometheus"
      datasource_type = "prometheus"
      expr            = "sum by (destination_service) (rate(istio_requests_total{reporter=\"destination\", destination_workload_namespace=\"bookstore\", response_code=~\"401|403\"}[5m])) > 5"
      for             = "5m"
      severity        = "warning"
      summary         = "Authentication/authorization failures spiking"
      description     = "{{ $labels.destination_service }} is rejecting {{ $values.B.Value | humanize }} req/s with 401/403 for 5 minutes; credential stuffing or token replay."
    },
  ]
  providers = {
    grafana = grafana
  }
}

module "database_alerts" {
  source            = "../../shared/grafana-alertrules"
  group_name        = "database"
  folder_title      = "Database"
  parent_folder_uid = grafana_folder.alerts.uid
  rules = [
    {
      name            = "PostgresAuthFailed"
      datasource_uid  = "loki"
      datasource_type = "loki"
      expr            = "sum by (k8s_pod_name) (count_over_time({k8s_namespace_name=\"bookstore\", k8s_container_name=\"postgres\"} |= \"password authentication failed\" [5m])) > 10"
      for             = "5m"
      severity        = "warning"
      summary         = "Postgres is rejecting logins"
      description     = "{{ $labels.pod }} logged {{ $values.B.Value | humanize }} password authentication failures in 5 minutes; an application pool is most likely still using a stale password after a Vault static-role rotation."
    },
    {
      name        = "HikariConnectionTimeout"
      expr        = "sum by (pod, pool_name) (increase(hikaricp_connections_timeout_total[5m])) > 0"
      for         = "5m"
      severity    = "warning"
      summary     = "HikariCP connection acquisition is timing out"
      description = "Pool {{ $labels.pool_name }} on {{ $labels.pod }} timed out {{ $values.B.Value | humanize }} connection acquisitions in 5 minutes; the pool cannot reach the database or is exhausted."
    },
    {
      name          = "VaultDbRotationFailed"
      expr          = "increase(vault_database_UpdateUser_error[1h]) > 0"
      for           = "0s"
      severity      = "critical"
      summary       = "Vault database static-role rotation failed"
      description   = "Vault recorded {{ $values.B.Value | humanize }} database UpdateUser errors on {{ $labels.instance }} in the last hour; a static-role password rotation did not complete and the credential in Vault may no longer match the database."
      no_data_state = "OK"
    },
  ]
  providers = {
    grafana = grafana
  }
}

module "logging_pipeline_alerts" {
  source            = "../../shared/grafana-alertrules"
  group_name        = "logging-pipeline"
  folder_title      = "Observability"
  parent_folder_uid = grafana_folder.alerts.uid
  rules = [
    {
      name        = "AlloyExporterQueueNearFull"
      expr        = "max by (job, component_id) (otelcol_exporter_queue_size{job=~\"alloy-.*\"}) / max by (job, component_id) (otelcol_exporter_queue_capacity{job=~\"alloy-.*\"}) > 0.9"
      for         = "5m"
      severity    = "warning"
      summary     = "Alloy exporter sending queue is almost full"
      description = "{{ $labels.component_id }} on {{ $labels.job }} has its sending queue {{ $values.B.Value | humanizePercentage }} full for 5 minutes; the downstream (Kafka, Loki, Tempo or Prometheus) is not accepting data and new records are about to be dropped. After a node reboot the Kafka exporters stay stuck until alloy-gateway is restarted."
    },
    {
      name        = "AlloyExporterSendFailed"
      expr        = "sum by (job, component_id) (increase(otelcol_exporter_send_failed_log_records_total{job=~\"alloy-.*\"}[10m])) > 0"
      for         = "10m"
      severity    = "warning"
      summary     = "Alloy exporter is failing to send log records"
      description = "{{ $labels.component_id }} on {{ $labels.job }} failed to send {{ $values.B.Value | humanize }} log records in 10 minutes; check the destination and the exporter queue."
    },
    {
      name        = "LokiSamplesDiscarded"
      expr        = "sum by (reason) (increase(loki_discarded_samples_total[10m])) > 0"
      for         = "10m"
      severity    = "warning"
      summary     = "Loki is discarding log samples"
      description = "Loki discarded {{ $values.B.Value | humanize }} samples in 10 minutes with reason {{ $labels.reason }}; rate limits, line size, stream limits or stale timestamps are dropping logs before they are stored."
    },
  ]
  providers = {
    grafana = grafana
  }
}

locals {
  valkey_outage_impact = "identity-valkey outage denies every authenticated mesh request with 403 (revocation/risk lookups fail closed); oauth2-proxy-valkey outage logs every admin-web user out."
}

module "valkey_alerts" {
  source            = "../../shared/grafana-alertrules"
  group_name        = "valkey"
  folder_title      = "Valkey"
  parent_folder_uid = grafana_folder.alerts.uid
  rules = [
    {
      name        = "ValkeyPodNotReady"
      expr        = "kube_statefulset_replicas{namespace=\"bookstore\", statefulset=~\".+-valkey-primary\"} - kube_statefulset_status_replicas_ready{namespace=\"bookstore\", statefulset=~\".+-valkey-primary\"} > 0"
      for         = "2m"
      severity    = "critical"
      summary     = "Valkey pod is not ready"
      description = "StatefulSet {{ $labels.statefulset }} has {{ $values.B.Value | humanize }} replica(s) not ready for 2 minutes; the Valkey pod is gone or failing its probes. ${local.valkey_outage_impact}"
    },
    {
      name        = "ValkeyDown"
      expr        = "redis_up == bool 0"
      for         = "1m"
      severity    = "critical"
      summary     = "Valkey server is not responding"
      description = "The exporter on {{ $labels.instance }} ({{ $labels.job }}) cannot reach its Valkey server for 1 minute. ${local.valkey_outage_impact}"
    },
    {
      name        = "ValkeyRejectedConnections"
      expr        = "sum by (job, instance) (increase(redis_rejected_connections_total[5m])) > 0"
      for         = "0s"
      severity    = "warning"
      summary     = "Valkey is rejecting client connections"
      description = "{{ $labels.job }} ({{ $labels.instance }}) rejected {{ $values.B.Value | humanize }} connections in 5 minutes; maxclients is exhausted or a client is leaking connections."
    },
    {
      name        = "ValkeyMemoryHigh"
      expr        = "redis_memory_used_bytes / redis_memory_max_bytes > 0.9 and redis_memory_max_bytes > 0"
      for         = "10m"
      severity    = "warning"
      summary     = "Valkey memory usage high"
      description = "{{ $labels.job }} ({{ $labels.instance }}) is using {{ $values.B.Value | humanizePercentage }} of maxmemory; evictions of revocation, risk or session keys start once it is full."
    },
  ]
  providers = {
    grafana = grafana
  }
}

module "identity_authz_alerts" {
  source            = "../../shared/grafana-alertrules"
  group_name        = "identity-authz"
  folder_title      = "Identity"
  parent_folder_uid = grafana_folder.alerts.uid
  rules = [
    {
      name        = "IdentityAuthzDependencyUnavailable"
      expr        = "sum by (reason) (rate(identity_authz_decisions_total{outcome=\"deny\", reason=~\".*_unavailable\"}[5m])) > 0"
      for         = "1m"
      severity    = "critical"
      summary     = "identity authz is failing closed on an unavailable dependency"
      description = "identity /internal/authz denied {{ $values.B.Value | humanize }} req/s with reason {{ $labels.reason }} for 1 minute. revocation_unavailable / risk_unavailable mean identity-valkey is unreachable, introspect_unavailable means Keycloak is; every authenticated request to the mesh is rejected with 403 until the dependency recovers."
    },
    {
      name        = "IdentityAuthzDenyRatioHigh"
      expr        = "sum(rate(identity_authz_decisions_total{outcome=\"deny\", reason!=\"missing_bearer\"}[5m])) / sum(rate(identity_authz_decisions_total{reason!=\"missing_bearer\"}[5m])) > 0.5"
      for         = "5m"
      severity    = "warning"
      summary     = "identity authz is denying most bearer-token requests"
      description = "{{ $values.B.Value | humanizePercentage }} of bearer-token authz checks were denied over 5 minutes. Break it down with sum by (reason) (rate(identity_authz_decisions_total{outcome=\"deny\"}[5m])): inactive means expired or foreign tokens, revoked / risk_* means the denylist is doing its job, *_unavailable means a dependency outage."
    },
  ]
  providers = {
    grafana = grafana
  }
}

resource "grafana_service_account" "mcp" {
  name = "grafana_mcp"
  role = "Viewer"
}

resource "time_rotating" "grafana_mcp_token" {
  rotation_days = 90
}

resource "time_static" "grafana_mcp_token" {
  triggers = {
    rotation = time_rotating.grafana_mcp_token.id
  }
}

resource "grafana_service_account_token" "mcp" {
  name               = "grafana_mcp"
  service_account_id = grafana_service_account.mcp.id

  lifecycle {
    replace_triggered_by = [time_static.grafana_mcp_token]
  }
}

resource "vault_kv_secret_v2" "grafana_mcp_token" {
  mount = "kv-infra"
  name  = "grafana/mcp/token"
  data_json = jsonencode({
    token = grafana_service_account_token.mcp.key
  })
}
