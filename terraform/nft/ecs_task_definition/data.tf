data "aws_iam_role" "ecs_task_execution" {
  name = "${local.environment_name}-ecs-task-execution"
}

data "aws_iam_role" "webapp_ecs_task" {
  name = "${local.environment_name}-webapp-ecs-task"
}

data "aws_iam_role" "async_worker_ecs_task" {
  name = "${local.environment_name}-async-worker-ecs-task"
}

data "aws_ssm_parameter" "one_login_public_key" {
  name = "${local.environment_name}-one-login-public-key"
}

data "aws_ssm_parameter" "one_login_client_id" {
  name = "${local.environment_name}-one-login-client-id"
}

data "aws_ssm_parameter" "one_login_issuer_url" {
  name = "${local.environment_name}-one-login-issuer-url"
}

data "aws_ssm_parameter" "one_login_did_url" {
  name = "${local.environment_name}-one-login-did-url"
}

data "aws_ssm_parameter" "one_login_simulator_client_id" {
  name = "${local.environment_name}-one-login-simulator-client-id"
}

data "aws_ssm_parameter" "one_login_simulator_public_key" {
  name = "${local.environment_name}-one-login-simulator-public-key"
}

data "aws_secretsmanager_secret" "one_login_simulator_private_key" {
  name = "tf-${local.environment_name}-one-login-simulator-private-key"
}

data "aws_ssm_parameter" "database_username" {
  name = "${local.environment_name}-prsdb-database-username"
}

data "aws_ssm_parameter" "database_url" {
  name = "${local.environment_name}-prsdb-database-url"
}

data "aws_secretsmanager_secret" "database_password" {
  name = "tf-${local.environment_name}-prsdb-database-password"
}

data "aws_ssm_parameter" "redis_url" {
  name = "${local.environment_name}-prsdb-redis-url"
}

data "aws_ssm_parameter" "redis_port" {
  name = "${local.environment_name}-prsdb-redis-port"
}

data "aws_ssm_parameter" "valkey_endpoint" {
  name = "${local.environment_name}-prsdb-valkey-endpoint"
}

data "aws_ssm_parameter" "valkey_port" {
  name = "${local.environment_name}-prsdb-valkey-port"
}

data "aws_ssm_parameter" "valkey_username" {
  name = "${local.environment_name}-prsdb-valkey-username"
}

data "aws_ssm_parameter" "valkey_cache_name" {
  name = "${local.environment_name}-prsdb-valkey-cache-name"
}

# CloudWatch metric dimension identifiers read by the System Operator dashboard.
data "aws_ssm_parameter" "ecs_cluster_name" {
  name = "${local.environment_name}-prsdb-ecs-cluster-name"
}

data "aws_ssm_parameter" "ecs_service_name" {
  name = "${local.environment_name}-prsdb-ecs-service-name"
}

data "aws_ssm_parameter" "cloudfront_distribution_id" {
  name = "${local.environment_name}-prsdb-cloudfront-distribution-id"
}

data "aws_secretsmanager_secret" "redis_password" {
  name = "tf-${local.environment_name}-prsdb-redis-password"
}

data "aws_ssm_parameter" "internal_access_client_id" {
  name = "${local.environment_name}-internal-access-client-id"
}

data "aws_ssm_parameter" "internal_access_issuer_url" {
  name = "${local.environment_name}-internal-access-issuer-url"
}

data "aws_secretsmanager_secret" "internal_access_client_secret" {
  name = "tf-${local.environment_name}-internal-access-client-secret"
}

data "aws_secretsmanager_secret" "one_login_private_key" {
  name = "tf-${local.environment_name}-one-login-private-key"
}

data "aws_secretsmanager_secret" "notify_api_key" {
  name = "tf-${local.environment_name}-notify-api-key"
}

data "aws_secretsmanager_secret" "os_api_key" {
  name = "tf-${local.environment_name}-os-api-key"
}

data "aws_secretsmanager_secret" "plausible_api_key" {
  name = "tf-${local.environment_name}-prsdb-plausible-api-key"
}

data "aws_secretsmanager_secret" "sentry_api_token" {
  name = "tf-${local.environment_name}-prsdb-sentry-api-token"
}

data "aws_secretsmanager_secret" "gov_uk_pay_api_key" {
  name = "tf-${local.environment_name}-prsdb-gov-uk-pay-api-key"
}

data "aws_secretsmanager_secret" "gov_uk_pay_moto_api_key" {
  name = "tf-${local.environment_name}-prsdb-gov-uk-pay-moto-api-key"
}

data "aws_ssm_parameter" "quarantine_bucket" {
  count = var.file_upload_buckets_created ? 1 : 0
  name  = "${local.environment_name}-prsdb-quarantine-bucket"
}

data "aws_ssm_parameter" "safe_bucket" {
  count = var.file_upload_buckets_created ? 1 : 0
  name  = "${local.environment_name}-prsdb-uploaded-files"
}

data "aws_ssm_parameter" "scan_result_queue_name" {
  count = var.file_upload_buckets_created ? 1 : 0
  name  = "${local.environment_name}-prsdb-scan-result-queue-name"
}

data "aws_secretsmanager_secret" "epc_client_secret" {
  name = "tf-${local.environment_name}-prsdb-epc-client-secret"
}

data "aws_ssm_parameter" "epc_client_id" {
  name = "${local.environment_name}-prsdb-epc-client-id"
}

data "aws_ssm_parameter" "epc_token_uri" {
  name = "${local.environment_name}-prsdb-epc-token-uri"
}

data "aws_ssm_parameter" "epc_base_url" {
  name = "${local.environment_name}-prsdb-epc-register-base-url"
}

data "aws_ssm_parameter" "epc_certificate_base_url" {
  name = "${local.environment_name}-prsdb-epc-certificate-base-url"
}

data "aws_secretsmanager_secret" "encoded_client_secret" {
  name = "tf-${local.environment_name}-prsdb-encoded-client-secret"
}

data "aws_ssm_parameter" "encoded_client_id" {
  name = "${local.environment_name}-prsdb-encoded-client-id"
}

data "aws_ssm_parameter" "encoded_base_url" {
  name = "${local.environment_name}-prsdb-encoded-base-url"
}

data "aws_ssm_parameter" "landlord_base_url" {
  name = "${local.environment_name}-prsdb-landlord-base-url"
}

data "aws_ssm_parameter" "local_council_base_url" {
  name = "${local.environment_name}-prsdb-local-council-base-url"
}

data "aws_ssm_parameter" "plausible_site_id" {
  name = "${local.environment_name}-prsdb-plausible-site-id"
}

data "aws_ssm_parameter" "plausible_domain_id" {
  name = "${local.environment_name}-prsdb-plausible-domain-id"
}

data "aws_ssm_parameter" "plausible_transaction_event_start_date" {
  name = "${local.environment_name}-prsdb-plausible-transaction-event-start-date"
}

data "aws_ssm_parameter" "sentry_uptime_monitor_id" {
  name = "${local.environment_name}-prsdb-sentry-uptime-monitor-id"
}

data "aws_ecr_repository" "one_login_simulator" {
  name = "nft-one-login-simulator"
}

data "aws_ssm_parameter" "annual_payment_amount_in_pence" {
  name = "${local.environment_name}-prsdb-gov-uk-pay-annual-payment-amount-in-pence"
}

data "aws_ssm_parameter" "gratis_period_end_date" {
  name = "${local.environment_name}-prsdb-gov-uk-pay-gratis-period-end-date"
}

data "aws_ssm_parameter" "gds_start_page_url" {
  name = "${local.environment_name}-prsdb-gds-start-page-url"
}

data "aws_ssm_parameter" "gov_uk_pay_manual_intervention_email_address" {
  name = "${local.environment_name}-prsdb-gov-uk-pay-manual-intervention-email-address"
}

# TODO: PDJB-2551: Remove email queue once notification queue has replaced it
data "aws_ssm_parameter" "email_queue_name" {
  name = "${local.environment_name}-prsdb-email-queue-name"
}

data "aws_ssm_parameter" "notification_queue_name" {
  name = "${local.environment_name}-prsdb-notification-queue-name"
}

data "aws_ssm_parameter" "notify_allowlist_fallback_email_address" {
  name = "${local.environment_name}-prsdb-notify-allowlist-fallback-email-address"
}
