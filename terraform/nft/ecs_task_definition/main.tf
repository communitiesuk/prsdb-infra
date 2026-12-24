terraform {
  required_version = "~>1.9.1"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.24"
    }
  }

  backend "s3" {
    bucket         = "prsdb-tfstate-nft"
    dynamodb_table = "tfstate-lock-nft"
    encrypt        = true
    key            = "prsdb-infra-nft-task-definition"
    region         = "eu-west-2"
  }
}

locals {
  environment_name = "nft"

  # Matches the host header the simulator's own ALB listener rule matches on (see one_login_simulator/main.tf
  # in the top-level nft module) and its SIMULATOR_URL environment variable.
  one_login_simulator_base_url = "https://${local.environment_name}.lb.register-home-to-rent.test.communities.gov.uk"
}

provider "aws" {
  region = "eu-west-2"
}

locals {
  common_environment_variables = [
    {
      name  = "ENVIRONMENT_NAME"
      value = local.environment_name
    },
    {
      name  = "RDS_URL"
      value = "jdbc:postgresql://${data.aws_ssm_parameter.database_url.value}"
    },
    {
      name  = "RDS_USERNAME"
      value = data.aws_ssm_parameter.database_username.value
    },
    {
      name  = "AWS_QUARANTINE_BUCKET"
      value = var.file_upload_buckets_created ? data.aws_ssm_parameter.quarantine_bucket[0].value : ""
    },
    {
      name  = "S3_SAFE_BUCKET_KEY"
      value = var.file_upload_buckets_created ? data.aws_ssm_parameter.safe_bucket[0].value : ""
    },
    {
      name  = "LANDLORD_BASE_URL"
      value = data.aws_ssm_parameter.landlord_base_url.value
    },
    {
      name  = "LOCAL_COUNCIL_BASE_URL"
      value = data.aws_ssm_parameter.local_council_base_url.value
    },
    {
      name  = "EMAILNOTIFICATIONS_USE_PRODUCTION_NOTIFY"
      value = contains(["production"], local.environment_name) ? "true" : "false"
    },
    {
      name  = "METRICS_CLOUDWATCH_NAMESPACE"
      value = "prsdb-webapp/${local.environment_name}"
    },
    {
      name  = "CLOUDWATCH_ECS_CLUSTER_NAME"
      value = data.aws_ssm_parameter.ecs_cluster_name.value
    },
    {
      name  = "CLOUDWATCH_ECS_SERVICE_NAME"
      value = data.aws_ssm_parameter.ecs_service_name.value
    },
    {
      name  = "CLOUDWATCH_ELASTICACHE_CLUSTER_ID"
      value = data.aws_ssm_parameter.valkey_cache_name.value
    },
    {
      name  = "CLOUDWATCH_ELASTICACHE_METRIC"
      value = "ElastiCacheProcessingUnits"
    },
    {
      name  = "CLOUDWATCH_ELASTICACHE_DIMENSION"
      value = "clusterId"
    },
    {
      name  = "CLOUDWATCH_ELASTICACHE_STATISTIC"
      value = "SUM"
    },
    {
      name  = "CLOUDFRONT_DISTRIBUTION_ID"
      value = data.aws_ssm_parameter.cloudfront_distribution_id.value
    },
    # TODO: PDJB-2551: Remove email queue once notification queue has replaced it
    {
      name  = "EMAIL_QUEUE_NAME"
      value = data.aws_ssm_parameter.email_queue_name.value
    },
    {
      name  = "NOTIFICATION_QUEUE_NAME"
      value = data.aws_ssm_parameter.notification_queue_name.value
    },
    {
      name  = "GOV_UK_PAY_MANUAL_INTERVENTION_EMAIL_ADDRESS"
      value = data.aws_ssm_parameter.gov_uk_pay_manual_intervention_email_address.value
    },
  ]
  webapp_only_environment_variables = [
    {
      name  = "JAVA_TOOL_OPTIONS"
      value = "-Dio.netty.allocator.type=pooled"
    },
    {
      name  = "ONE_LOGIN_PUBLIC_KEY"
      value = data.aws_ssm_parameter.one_login_public_key.value
    },
    {
      name  = "ONE_LOGIN_CLIENT_ID"
      value = data.aws_ssm_parameter.one_login_client_id.value
    },
    {
      name  = "ONE_LOGIN_ISSUER_URL"
      value = data.aws_ssm_parameter.one_login_issuer_url.value
    },
    {
      name  = "ONE_LOGIN_DID_URL"
      value = data.aws_ssm_parameter.one_login_did_url.value
    },
    {
      name  = "ONE_LOGIN_SIMULATOR_CLIENT_ID"
      value = data.aws_ssm_parameter.one_login_simulator_client_id.value
    },
    {
      name  = "ONE_LOGIN_SIMULATOR_PUBLIC_KEY"
      value = data.aws_ssm_parameter.one_login_simulator_public_key.value
    },
    {
      # One Login (and the simulator) requires a trailing slash on the issuer URL.
      name  = "ONE_LOGIN_SIMULATOR_ISSUER_URL"
      value = "${local.one_login_simulator_base_url}/"
    },
    {
      name  = "ONE_LOGIN_SIMULATOR_DID_URL"
      value = "${local.one_login_simulator_base_url}/.well-known/did.json"
    },
    {
      name  = "INTERNAL_ACCESS_CLIENT_ID"
      value = data.aws_ssm_parameter.internal_access_client_id.value
    },
    {
      name  = "INTERNAL_ACCESS_ISSUER_URL"
      value = data.aws_ssm_parameter.internal_access_issuer_url.value
    },
    {
      name  = "ELASTICACHE_URL"
      value = data.aws_ssm_parameter.redis_url.value
    },
    {
      name  = "ELASTICACHE_PORT"
      value = data.aws_ssm_parameter.redis_port.value
    },
    {
      name  = "SPRING_DATA_REDIS_CLUSTER_NODES"
      value = "${data.aws_ssm_parameter.valkey_endpoint.value}:${data.aws_ssm_parameter.valkey_port.value}"
    },
    {
      name  = "ELASTICACHE_CLUSTER_NODES"
      value = "${data.aws_ssm_parameter.valkey_endpoint.value}:${data.aws_ssm_parameter.valkey_port.value}"
    },
    {
      name  = "ELASTICACHE_USERNAME"
      value = data.aws_ssm_parameter.valkey_username.value
    },
    {
      name  = "EPC_REGISTER_CLIENT_ID"
      value = data.aws_ssm_parameter.epc_client_id.value
    },
    {
      name  = "EPC_REGISTER_TOKEN_URI"
      value = data.aws_ssm_parameter.epc_token_uri.value
    },
    {
      name  = "EPC_REGISTER_BASE_URL"
      value = data.aws_ssm_parameter.epc_base_url.value
    },
    {
      name  = "EPC_CERTIFICATE_BASE_URL"
      value = data.aws_ssm_parameter.epc_certificate_base_url.value
    },
    {
      name  = "ENCODED_CLIENT_ID"
      value = data.aws_ssm_parameter.encoded_client_id.value
    },
    {
      name  = "ENCODED_BASE_URL"
      value = data.aws_ssm_parameter.encoded_base_url.value
    },
    {
      name  = "PLAUSIBLE_SITE_ID"
      value = data.aws_ssm_parameter.plausible_site_id.value
    },
    {
      name  = "PLAUSIBLE_DOMAIN_ID"
      value = data.aws_ssm_parameter.plausible_domain_id.value
    },
    {
      name  = "PLAUSIBLE_TRANSACTION_EVENT_START_DATE"
      value = data.aws_ssm_parameter.plausible_transaction_event_start_date.value
    },
    {
      name  = "SENTRY_UPTIME_MONITOR_ID"
      value = data.aws_ssm_parameter.sentry_uptime_monitor_id.value
    },
    {
      name  = "SPRING_PROFILES_ACTIVE"
      value = "default, ${local.environment_name}, redis-cluster"
    },
    {
      name  = "ANNUAL_PAYMENT_AMOUNT_IN_PENCE"
      value = data.aws_ssm_parameter.annual_payment_amount_in_pence.value
    },
    {
      name  = "GRATIS_PERIOD_END_DATE"
      value = data.aws_ssm_parameter.gratis_period_end_date.value
    },
    {
      name  = "GDS_START_PAGE_URL"
      value = data.aws_ssm_parameter.gds_start_page_url.value
    },
    {
      name  = "BPL_JVM_LOADED_CLASS_COUNT"
      value = "40000"
    },
  ]
  # We set default Spring profiles for scheduled tasks to allow the application to correctly handle the case where a scheduled task is created without a dedicated profile. These should always be overridden by task-specific profiles.
  scheduled_tasks_only_environment_variables = [
    {
      name  = "SPRING_PROFILES_ACTIVE"
      value = "web-server-deactivated,scheduled-task,${local.environment_name}"
    },
  ]
  async_worker_only_environment_variables = [
    {
      name  = "SPRING_PROFILES_ACTIVE"
      value = "web-server-deactivated,email-worker,${var.file_upload_buckets_created ? "scan-result-worker," : ""}${local.environment_name}"
    },
    {
      name  = "SCAN_RESULT_QUEUE_NAME"
      value = var.file_upload_buckets_created ? data.aws_ssm_parameter.scan_result_queue_name[0].value : ""
    },
    {
      name  = "EMAILNOTIFICATIONS_ALLOWLIST_FALLBACK_ADDRESS"
      value = data.aws_ssm_parameter.notify_allowlist_fallback_email_address.value
    },
  ]
  common_secrets = [
    {
      name      = "RDS_PASSWORD"
      valueFrom = data.aws_secretsmanager_secret.database_password.arn
    },
    {
      name      = "EMAILNOTIFICATIONS_APIKEY"
      valueFrom = data.aws_secretsmanager_secret.notify_api_key.arn
    },
    {
      name      = "GOV_UK_PAY_API_KEY"
      valueFrom = data.aws_secretsmanager_secret.gov_uk_pay_api_key.arn
    },
    {
      name      = "GOV_UK_PAY_MOTO_API_KEY"
      valueFrom = data.aws_secretsmanager_secret.gov_uk_pay_moto_api_key.arn
    },
  ]
  os_api_secrets = [
    {
      name      = "OS_API_KEY"
      valueFrom = data.aws_secretsmanager_secret.os_api_key.arn
    },
  ]
  webapp_secrets = [
    {
      name      = "ELASTICACHE_PASSWORD"
      valueFrom = data.aws_secretsmanager_secret.redis_password.arn
    },
    {
      name      = "ONE_LOGIN_PRIVATE_KEY"
      valueFrom = data.aws_secretsmanager_secret.one_login_private_key.arn
    },
    {
      name      = "ONE_LOGIN_SIMULATOR_PRIVATE_KEY"
      valueFrom = data.aws_secretsmanager_secret.one_login_simulator_private_key.arn
    },
    {
      name      = "EPC_REGISTER_CLIENT_SECRET"
      valueFrom = data.aws_secretsmanager_secret.epc_client_secret.arn
    },
    {
      name      = "ENCODED_CLIENT_SECRET"
      valueFrom = data.aws_secretsmanager_secret.encoded_client_secret.arn
    },
    {
      name      = "INTERNAL_ACCESS_CLIENT_SECRET"
      valueFrom = data.aws_secretsmanager_secret.internal_access_client_secret.arn
    },
    {
      name      = "PLAUSIBLE_API_KEY"
      valueFrom = data.aws_secretsmanager_secret.plausible_api_key.arn
    },
    {
      name      = "SENTRY_API_TOKEN"
      valueFrom = data.aws_secretsmanager_secret.sentry_api_token.arn
    },
  ]
}

module "webapp_ecs_task_definition" {
  source                       = "../../modules/ecs_task"
  environment_name             = local.environment_name
  container_image              = var.image_name
  container_port               = 8080
  ecs_task_execution_role_arn  = data.aws_iam_role.ecs_task_execution.arn
  ecs_task_execution_role_name = data.aws_iam_role.ecs_task_execution.name
  ecs_task_role_arn            = data.aws_iam_role.webapp_ecs_task.arn
  # TODO: consider what our requirements are for the instance
  task_cpu              = 2048
  task_memory           = 4096
  task_name             = "prsdb-webapp"
  environment_variables = concat(local.common_environment_variables, local.webapp_only_environment_variables)
  secrets               = concat(local.common_secrets, local.os_api_secrets, local.webapp_secrets)
}

module "async_worker_ecs_task_definition" {
  source                       = "../../modules/ecs_task"
  environment_name             = local.environment_name
  container_image              = var.image_name
  container_port               = 8080
  ecs_task_execution_role_arn  = data.aws_iam_role.ecs_task_execution.arn
  ecs_task_execution_role_name = data.aws_iam_role.ecs_task_execution.name
  ecs_task_role_arn            = data.aws_iam_role.async_worker_ecs_task.arn
  task_cpu                     = 512
  task_memory                  = 1024
  task_name                    = "prsdb-async-worker"
  environment_variables        = concat(local.common_environment_variables, local.async_worker_only_environment_variables)
  secrets                      = local.common_secrets
  tags = {
    Type = "async-worker"
  }
}

locals {
  scheduled_tasks = jsondecode(file("${path.module}/../scheduled_tasks.json"))
}

module "scheduled_tasks_ecs_task_definitions" {
  source                       = "../../modules/ecs_task"
  for_each                     = local.scheduled_tasks
  environment_name             = local.environment_name
  container_image              = var.image_name
  container_port               = 8080
  ecs_task_execution_role_arn  = data.aws_iam_role.ecs_task_execution.arn
  ecs_task_execution_role_name = data.aws_iam_role.ecs_task_execution.name
  ecs_task_role_arn            = data.aws_iam_role.webapp_ecs_task.arn
  # TODO: consider what our requirements are for the instance
  task_cpu              = 2048
  task_memory           = 4096
  task_name             = "prsdb-${each.key}-scheduled-task"
  environment_variables = concat(local.common_environment_variables, local.scheduled_tasks_only_environment_variables)
  secrets               = concat(local.common_secrets, local.os_api_secrets)
  tags = {
    Type              = "scheduled-task"
    ScheduledTaskName = each.key
  }
}

module "nft_seed" {
  source                       = "./nft_seed"
  environment_name             = local.environment_name
  image_name                   = var.image_name
  ecs_task_execution_role_arn  = data.aws_iam_role.ecs_task_execution.arn
  ecs_task_execution_role_name = data.aws_iam_role.ecs_task_execution.name
  webapp_ecs_task_role_arn     = data.aws_iam_role.webapp_ecs_task.arn
  webapp_ecs_task_role_name    = data.aws_iam_role.webapp_ecs_task.name
  common_environment_variables = local.common_environment_variables
  common_secrets               = concat(local.common_secrets, local.os_api_secrets)
  database_url                 = data.aws_ssm_parameter.database_url.value
  database_username            = data.aws_ssm_parameter.database_username.value
  database_password_secret_arn = data.aws_secretsmanager_secret.database_password.arn
  epc_certificate_base_url     = data.aws_ssm_parameter.epc_certificate_base_url.value
  # Coordinate NFT schedule additions with the webapp's separate fail-closed inventory and its tests.
  scheduled_task_names = keys(local.scheduled_tasks)
}

module "one_login_simulator" {
  source = "./one_login_simulator"

  environment_name             = local.environment_name
  image                        = "${data.aws_ecr_repository.one_login_simulator.repository_url}@${var.one_login_simulator_image_digest}"
  ecs_task_execution_role_arn  = data.aws_iam_role.ecs_task_execution.arn
  ecs_task_execution_role_name = data.aws_iam_role.ecs_task_execution.name
  one_login_client_id          = data.aws_ssm_parameter.one_login_simulator_client_id.value
  one_login_public_key         = data.aws_ssm_parameter.one_login_simulator_public_key.value
}

# Published so the webapp's NFT readiness workflow can read the approved digest at runtime
# instead of hardcoding a second copy of this value. This remains this stack's variable as the
# single source of truth; the parameter is just a runtime-readable projection of it.
resource "aws_ssm_parameter" "one_login_simulator_approved_image_digest" {
  name  = "${local.environment_name}-one-login-simulator-approved-image-digest"
  type  = "String"
  value = var.one_login_simulator_image_digest
}
