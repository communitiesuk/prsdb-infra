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
    key            = "prsdb-infra-nft"
    region         = "eu-west-2"
  }
}

provider "aws" {
  region = "eu-west-2"
}

provider "aws" {
  alias  = "us-east-1"
  region = "us-east-1"
}

provider "aws" {
  alias  = "eu-west-1"
  region = "eu-west-1"
}

locals {
  environment_name = "nft"
  multi_az         = true
  application_port = 8080
  database_port    = 5432
  redis_port       = 6379

  app_host                  = "${local.environment_name}.register-home-to-rent.test.communities.gov.uk"
  search_landlord_host      = "${local.environment_name}.search-landlord-home-information.test.communities.gov.uk"
  check_home_to_rent_host   = "${local.environment_name}.check-home-to-rent-registration.test.communities.gov.uk"
  load_balancer_domain_name = "${local.environment_name}.lb.register-home-to-rent.test.communities.gov.uk"

  cloudwatch_log_expiration_days = 60
  database_allocated_storage     = 100
  database_max_allocated_storage = 500

  # Default max_connections for the instance class, found by running SHOW max_connections on the database
  # (see "Connecting to the database" in the ReadMe). Only used for alarm thresholds; this doesn't set max_connections
  # on the database. If the max connections alarm triggers, worth double checking that this value is still close to reality.
  database_estimated_max_connections = 190

  scheduled_tasks = jsondecode(file("${path.module}/scheduled_tasks.json"))

  ip_allowlist = [
    # Softwire
    "31.221.86.178/32",
    "167.98.33.82/32",
    "87.224.105.250/32",
    "87.224.116.242/32",
    "45.150.142.210/32",
    # Made Tech
    "79.173.131.202/32",
    "172.166.224.214/32",
    # MHCLG
    "4.158.35.41/32",
    # AWS Continuum (eu-west-2)
    "13.42.228.66/32",
    "16.60.62.58/32",
    "35.176.240.10/32",
  ]
}

module "networking" {
  source                       = "../modules/networking"
  vpc_cidr_block               = "10.1.0.0/16"
  environment_name             = local.environment_name
  number_of_availability_zones = 2
  number_of_isolated_subnets   = 2 # RDS requires there to be 2 subnets in different AZs even when multi-AZ is disabled
  use_regional_nat_gateway     = true
  retain_zonal_nat_gateway     = true

  vpc_flow_cloudwatch_log_expiration_days = local.cloudwatch_log_expiration_days
}

module "frontdoor" {
  source = "../modules/frontdoor"

  providers = {
    aws.us-east-1 = aws.us-east-1
  }

  ssl_certs_created = var.ssl_certs_created
  environment_name  = local.environment_name
  public_subnet_ids = module.networking.public_subnets[*].id
  vpc_id            = module.networking.vpc.id
  application_port  = local.application_port
  cloudfront_domain_names = [
    local.app_host,
    local.search_landlord_host,
    local.check_home_to_rent_host
  ]
  load_balancer_domain_name     = local.load_balancer_domain_name
  cloudfront_certificate_arn    = module.certificates.cloudfront_certificate_arn
  load_balancer_certificate_arn = module.certificates.load_balancer_certificate_arn
  url_rewriter_extra_exceptions = ["local"]
  ip_allowlist                  = local.ip_allowlist
  simulator_host                = local.load_balancer_domain_name
  nft_council_authorize_host    = local.search_landlord_host
  simulator_allowed_ips = concat(
    local.ip_allowlist,
    module.networking.nat_gateway_ip == null ? [] : ["${module.networking.nat_gateway_ip}/32"]
  )
  simulator_regional_nat_gateway_ips = [for ip in module.networking.nat_gateway_ips : "${ip}/32"]
  detectify_ips = [
    "52.17.9.21/32",
    "52.17.98.131/32",
    # N. Virginia
    "107.20.158.220/32",
    "3.234.180.95/32",
    "34.234.177.119/32",
    # Mumbai
    "13.126.5.12/32",
    "3.7.157.159/32",
    "3.7.173.162/32",
    # AWS Continuum (eu-west-2)
    "13.42.228.66/32",
    "16.60.62.58/32",
    "35.176.240.10/32",
  ]
  cloudwatch_log_expiration_days = local.cloudwatch_log_expiration_days
  use_aws_shield_advanced        = true
  maintenance_mode_on            = var.maintenance_mode_on
}

module "certificates" {
  source = "../modules/certificates"

  providers = {
    aws.us-east-1 = aws.us-east-1
  }

  cloudfront_domain_name    = local.app_host
  load_balancer_domain_name = local.load_balancer_domain_name
  cloudfront_additional_names = [
    local.search_landlord_host,
    local.check_home_to_rent_host
  ]
  load_balancer_additional_names = [
    "${local.environment_name}.lb.search-landlord-home-information.test.communities.gov.uk",
    "${local.environment_name}.lb.check-home-to-rent-registration.test.communities.gov.uk"
  ]
}

module "ecr" {
  source = "../modules/ecr"

  environment_name            = local.environment_name
  image_retention_count       = 3
  create_simulator_repository = true
}

module "github_actions_access" {
  source = "../modules/github_actions_access"

  environment_name                         = local.environment_name
  push_ecr_image_policy_arn                = module.ecr.push_ecr_image_policy_arn
  db_username_ssm_parameter_arn            = module.database.database_username_ssm_parameter_arn
  db_url_ssm_parameter_arn                 = module.database.database_url_ssm_parameter_arn
  db_password_secret_arn                   = module.secrets.database_password_secret_arn
  secrets_kms_key_arn                      = module.secrets.secrets_kms_key_arn
  bastion_host_arns                        = module.bastion.bastion_instance_arns
  ecs_service_arn                          = var.task_definition_created ? module.ecs_service[0].ecs_service_arn : ""
  ecs_task_execution_role_arn              = module.ecr.ecs_task_execution_role_arn
  webapp_ecs_task_role_arn                 = module.ecr.webapp_ecs_task_role_arn
  task_definition_created                  = var.task_definition_created
  ecr_describe_images_policy_arn           = module.ecr.describe_ecr_images_policy_arn
  performance_runner_cloudfront_ip_set_arn = module.frontdoor.performance_runner_cloudfront_ip_set_arn
  performance_runner_regional_ip_set_arn   = module.frontdoor.performance_runner_regional_ip_set_arn
  performance_runner_security_group_arn    = var.task_definition_created ? module.frontdoor.load_balancer.simulator_security_group_arn : null
  performance_runner_service_arn           = var.task_definition_created ? module.one_login_simulator[0].service_arn : null
  performance_runner_scalable_target_arn   = var.task_definition_created ? aws_appautoscaling_target.webapp[0].arn : null
  enable_performance_runner_access         = var.task_definition_created
  one_login_simulator_repository_arn       = module.ecr.one_login_simulator_repository_arn
  enable_one_login_simulator_mirror_access = true
}

module "read_only_investigator" {
  source = "../modules/read_only_investigator"

  environment_name = local.environment_name
}

module "secrets" {
  source = "../modules/secrets"

  environment_name               = local.environment_name
  webapp_task_execution_role_arn = module.ecr.ecs_task_execution_role_arn
  webapp_task_execution_role_id  = module.ecr.ecs_task_execution_role_id
}

module "parameters" {
  source = "../modules/ssm"

  environment_name       = local.environment_name
  landlord_base_url      = local.app_host
  local_council_base_url = local.search_landlord_host
}

module "bastion" {
  source = "../modules/bastion"

  bastion_subnet_ids = module.networking.private_subnets[*].id
  environment_name   = local.environment_name
  main_vpc_id        = module.networking.vpc.id
  vpc_cidr_block     = module.networking.vpc.cidr_block

  bastion_ssm_patch_cloudwatch_log_expiration_days = local.cloudwatch_log_expiration_days
}

module "database" {
  source = "../modules/rds"

  providers = {
    aws.eu-west-1 = aws.eu-west-1
  }

  environment_name                        = local.environment_name
  database_password                       = module.secrets.database_password.result
  database_port                           = local.database_port
  allocated_storage                       = local.database_allocated_storage
  max_allocated_storage                   = local.database_max_allocated_storage
  backup_retention_period                 = 7
  db_subnet_group_name                    = module.networking.db_subnet_group_name
  instance_class                          = "db.t4g.small" # If you change this, update local.database_estimated_max_connections
  multi_az                                = local.multi_az
  vpc_id                                  = module.networking.vpc.id
  webapp_task_execution_role_name         = module.ecr.webapp_ecs_task_role_name
  bastion_group_id                        = module.bastion.security_group_id
  cross_region_backup_replication_enabled = true
  customer_managed_kms_key_enabled        = false
  cross_account_backup_account_id         = null
}

module "redis" {
  source = "../modules/elasticache"

  environment_name               = local.environment_name
  highly_available               = false
  node_type                      = "cache.t4g.micro"
  redis_password                 = module.secrets.redis_password.result
  redis_port                     = local.redis_port
  redis_subnet_group_name        = module.networking.redis_subnet_group_name
  redis_subnet_ids               = module.networking.isolated_subnets[*].id
  snapshot_retention_limit       = 7
  vpc_id                         = module.networking.vpc.id
  cloudwatch_log_expiration_days = local.cloudwatch_log_expiration_days
}

module "ecs_service" {
  count  = var.task_definition_created ? 1 : 0
  source = "../modules/ecs_service"

  environment_name                = local.environment_name
  webapp_task_desired_count       = 2
  async_worker_task_desired_count = 2
  availability_zone_rebalancing   = "ENABLED"
  application_port                = local.application_port
  database_port                   = local.database_port
  redis_port                      = module.redis.redis_port
  valkey_port                     = module.redis.valkey_reader_port
  lb_target_group_arn             = module.frontdoor.load_balancer.target_group_arn
  lb_security_group_id            = module.frontdoor.load_balancer.security_group_id
  db_security_group_id            = module.database.rds_security_group_id
  redis_security_group_id         = module.redis.redis_security_group_id
  private_subnet_ids              = module.networking.private_subnets[*].id
  vpc_id                          = module.networking.vpc.id
}

module "one_login_simulator" {
  count  = var.task_definition_created ? 1 : 0
  source = "./one_login_simulator"

  environment_name                = local.environment_name
  ecs_cluster_arn                 = module.ecs_service[0].ecs_cluster_arn
  private_subnet_ids              = module.networking.private_subnets[*].id
  vpc_id                          = module.networking.vpc.id
  https_listener_arn              = module.frontdoor.load_balancer.listener_arn
  host_header                     = local.load_balancer_domain_name
  simulator_alb_security_group_id = module.frontdoor.load_balancer.simulator_security_group_id
  vpc_endpoint_security_group_id  = module.networking.vpc_endpoint_security_group_id
  desired_count                   = var.one_login_simulator_desired_count
}

module "file_upload" {
  count                            = var.task_definition_created ? 1 : 0
  source                           = "../modules/file_upload"
  environment_name                 = local.environment_name
  webapp_task_execution_role_name  = module.ecr.webapp_ecs_task_role_name
  async_worker_ecs_task_role_name  = module.ecr.async_worker_ecs_task_role_name
  non_critical_alarm_sns_topic_arn = one(module.monitoring[*].non_critical_alarm_sns_topic_arn)
}

module "backup" {
  count  = var.task_definition_created ? 1 : 0
  source = "../modules/backup"

  providers = {
    aws.eu-west-1 = aws.eu-west-1
  }

  environment_name                 = local.environment_name
  s3_bucket_arns                   = var.task_definition_created ? [module.file_upload[0].safe_bucket_arn] : []
  backup_retention_days            = 7
  point_in_time_recovery_enabled   = true
  cross_region_copy_enabled        = true
  non_critical_alarm_sns_topic_arn = var.task_definition_created ? module.monitoring[0].non_critical_alarm_sns_topic_arn : null
  cross_account_copy = {
    backup_account_id = "874783665258"
    retention_days    = 7
  }
  database_arns = []
}

module "monitoring" {
  count  = var.task_definition_created ? 1 : 0
  source = "../modules/monitoring"

  providers = {
    aws.us-east-1 = aws.us-east-1
  }

  elasticache_serverless_cache_names      = toset([module.redis.serverless_cache_name])
  elasticache_serverless_alarm_thresholds = var.valkey_alarm_thresholds
  environment_name                        = local.environment_name
  cloudwatch_log_expiration_days          = local.cloudwatch_log_expiration_days
  critical_alarm_email_address            = var.critical_alarm_email_address
  non_critical_alarm_email_address        = var.non_critical_alarm_email_address
  alb_name                                = module.frontdoor.load_balancer.name
  cloudfront_distribution_id              = module.frontdoor.cloudfront_distribution_id
  alb_arn_suffix                          = module.frontdoor.load_balancer.arn_suffix
  alb_target_group_arn_suffix             = module.frontdoor.load_balancer.target_group_arn_suffix
  ecs_cluster_name                        = var.task_definition_created ? module.ecs_service[0].ecs_cluster_name : ""
  ecs_service_name                        = var.task_definition_created ? module.ecs_service[0].ecs_service_name : ""
  webapp_scaling_min_capacity             = var.webapp_scaling_min_capacity
  webapp_scaling_max_capacity             = var.webapp_scaling_max_capacity
  webapp_scaling_cpu_target               = var.webapp_scaling_cpu_target
  elasticache_cluster_ids                 = toset(module.redis.redis_cluster_ids)
  database_allocated_storage              = local.database_allocated_storage
  database_max_allocated_storage          = local.database_max_allocated_storage
  database_identifier                     = module.database.database_identifier
  database_estimated_max_connections      = local.database_estimated_max_connections
  backup_replication_kms_key_arn          = module.database.backup_replication_kms_key_arn
  webapp_ecs_task_role_name               = module.ecr.webapp_ecs_task_role_name
  enable_kms_cloudtrail_events            = var.enable_kms_cloudtrail_events
  backup_vault_kms_key_arns               = var.task_definition_created ? module.backup[0].backup_vault_kms_key_arns : []
  backup_role_arn                         = var.task_definition_created ? module.backup[0].backup_role_arn : ""
  backed_up_s3_bucket_names               = var.task_definition_created ? [module.file_upload[0].safe_bucket_name] : []
}

# TODO: PDJB-2551: Remove email queue once notification queue has replaced it
module "email_queue" {
  source = "../modules/email_queue"

  environment_name                 = local.environment_name
  webapp_ecs_task_role_name        = module.ecr.webapp_ecs_task_role_name
  async_worker_ecs_task_role_name  = module.ecr.async_worker_ecs_task_role_name
  non_critical_alarm_sns_topic_arn = one(module.monitoring[*].non_critical_alarm_sns_topic_arn)
}

module "notification_queue" {
  source = "../modules/notification_queue"

  environment_name                 = local.environment_name
  webapp_ecs_task_role_name        = module.ecr.webapp_ecs_task_role_name
  async_worker_ecs_task_role_name  = module.ecr.async_worker_ecs_task_role_name
  non_critical_alarm_sns_topic_arn = one(module.monitoring[*].non_critical_alarm_sns_topic_arn)
}

module "scheduled_tasks" {
  count                   = var.task_definition_created && length(local.scheduled_tasks) > 0 ? 1 : 0
  source                  = "../modules/scheduled_tasks"
  environment_name        = local.environment_name
  private_subnet_ids      = module.networking.private_subnets[*].id
  security_group_ids      = module.ecs_service[0].ecs_security_group_ids
  schedule_expressions    = local.scheduled_tasks
  task_role_arn           = module.ecr.webapp_ecs_task_role_arn
  task_execution_role_arn = module.ecr.ecs_task_execution_role_arn
  alarm_email_address     = var.non_critical_alarm_email_address
}
