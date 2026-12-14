resource "aws_secretsmanager_secret" "database_password" {
  name                    = "tf-${var.environment_name}-prsdb-database-password"
  description             = "Password for prsdb webapp database user"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "random_password" "database_password" {
  length  = 32
  special = false
}

resource "aws_secretsmanager_secret_version" "database_password" {
  secret_id     = aws_secretsmanager_secret.database_password.id
  secret_string = random_password.database_password.result
}

resource "aws_secretsmanager_secret" "redis_password" {
  name                    = "tf-${var.environment_name}-prsdb-redis-password"
  description             = "Password for prsdb webapp to access redis"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "random_password" "redis_password" {
  length  = 32
  special = false
}

resource "aws_secretsmanager_secret_version" "redis_password" {
  secret_id     = aws_secretsmanager_secret.redis_password.id
  secret_string = random_password.redis_password.result
}

resource "aws_secretsmanager_secret" "one_login_private_key" {
  name                    = "tf-${var.environment_name}-one-login-private-key"
  description             = "Private key for One Login"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "aws_secretsmanager_secret" "notify_api_key" {
  name                    = "tf-${var.environment_name}-notify-api-key"
  description             = "API key for Notify"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "aws_secretsmanager_secret" "os_api_key" {
  name                    = "tf-${var.environment_name}-os-api-key"
  description             = "API key for OS"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "aws_secretsmanager_secret" "plausible_api_key" {
  name                    = "tf-${var.environment_name}-prsdb-plausible-api-key"
  description             = "API key for Plausible analytics"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "aws_secretsmanager_secret" "sentry_api_token" {
  name                    = "tf-${var.environment_name}-prsdb-sentry-api-token"
  description             = "API token for Sentry, used to read uptime monitor stats"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "aws_secretsmanager_secret" "gov_uk_pay_api_key" {
  name                    = "tf-${var.environment_name}-prsdb-gov-uk-pay-api-key"
  description             = "API key for GOV.UK Pay"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "aws_secretsmanager_secret" "gov_uk_pay_moto_api_key" {
  name                    = "tf-${var.environment_name}-prsdb-gov-uk-pay-moto-api-key"
  description             = "API key for the GOV.UK Pay MOTO account"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "aws_secretsmanager_secret" "epc_register_client_secret" {
  name                    = "tf-${var.environment_name}-prsdb-epc-client-secret"
  description             = "Client secret for the EPC register client secret"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "aws_secretsmanager_secret" "encoded_client_secret" {
  name                    = "tf-${var.environment_name}-prsdb-encoded-client-secret"
  description             = "Client secret for the Encoded API"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}

resource "aws_secretsmanager_secret" "internal_access_client_secret" {
  name                    = "tf-${var.environment_name}-internal-access-client-secret"
  description             = "Client secret for Internal Access OAuth"
  recovery_window_in_days = 0
  kms_key_id              = aws_kms_key.prsdb_webapp_secrets.arn
}