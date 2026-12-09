variable "environment_name" {
  description = "must be one of: integration, test, nft, or production"
  type        = string
  validation {
    condition     = contains(["integration", "test", "nft", "production"], var.environment_name)
    error_message = "Environment must be one of: integration, test, nft, or production"
  }
}

variable "critical_alarm_email_address" {
  description = "Email address to receive critical CloudWatch alarm notifications"
  type        = string
}

variable "non_critical_alarm_email_address" {
  description = "Email address to receive non-critical CloudWatch alarm notifications"
  type        = string
}

variable "cloudwatch_log_expiration_days" {
  type        = number
  description = "Number of days to retain cloudwatch logs for"
}

variable "ecs_cluster_name" {
  description = "Name of ECS cluster to create alarms for"
  type        = string
}

variable "ecs_service_name" {
  description = "Name of ECS service to create alarms for"
  type        = string
}

variable "database_identifier" {
  description = "Identifier of DB instance to create alarms for"
  type        = string
}

variable "database_estimated_max_connections" {
  description = "Estimated max_connections of RDS instance, used only to set connection alarm thresholds"
  type        = number
  validation {
    condition     = var.database_estimated_max_connections > 0
    error_message = "Database max_connections must be positive."
  }
}

variable "database_allocated_storage" {
  description = "Allocated storage of RDS instance to create alarms for"
  type        = number
}

variable "database_max_allocated_storage" {
  description = "Maximum RDS storage in GiB, or null when autoscaling is disabled."
  type        = number
  default     = null
}

variable "backup_replication_kms_key_arn" {
  description = "ARN of the KMS key encrypting cross-region replicated RDS automated backups"
  type        = string
}

variable "elasticache_serverless_cache_names" {
  description = "Names of ElastiCache Serverless caches to create alarms for"
  type        = set(string)
  default     = []
}

variable "elasticache_cluster_ids" {
  description = "IDs of existing Redis clusters to create alarms for"
  type        = set(string)
  default     = []
}

variable "elasticache_serverless_alarm_thresholds" {
  description = "Provisional warning thresholds in bytes and ECPUs per minute; review after representative usage."
  type = object({
    bytes       = number
    ecpu_minute = number
  })
  validation {
    condition = var.elasticache_serverless_alarm_thresholds != null ? (
      var.elasticache_serverless_alarm_thresholds.bytes > 0 &&
      var.elasticache_serverless_alarm_thresholds.ecpu_minute > 0
    ) : false
    error_message = "Serverless cache byte and ECPU alarm thresholds must be provided and positive."
  }
}

variable "cloudfront_distribution_id" {
  description = "ID of the webapp CloudFront distribution for the system health dashboard"
  type        = string
}

variable "alb_name" {
  description = "Name of ALB to create alarms for"
  type        = string
}

variable "alb_arn_suffix" {
  description = "ARN suffix of ALB to create alarms for"
  type        = string
}

variable "alb_target_group_arn_suffix" {
  description = "ARN suffix of target group of ALB to create alarms for"
  type        = string
}

variable "webapp_ecs_task_role_name" {
  description = "Name of the webapp ECS task role to grant monitoring permissions to"
  type        = string
}

variable "enable_kms_cloudtrail_events" {
  type        = bool
  description = "Whether to log KMS  events to CloudTrail"
  default     = true
}
variable "webapp_scaling_cpu_target" {
  description = "CPU utilisation percentage targeted by webapp autoscaling, or null when disabled"
  type        = number
  default     = null
}

variable "webapp_scaling_max_capacity" {
  description = "Maximum webapp task count for scaling alarms, or null when autoscaling is disabled"
  type        = number
  default     = null
}
variable "webapp_scaling_min_capacity" {
  description = "Configured minimum webapp task count for scaling alarms, or null when autoscaling is disabled"
  type        = number
  default     = null
}

variable "backup_vault_kms_key_arns" {
  description = "ARNs of the KMS keys encrypting the AWS Backup vaults, to alarm when they are disabled or scheduled for deletion"
  type        = list(string)
}

variable "backup_role_arn" {
  description = "ARN of the AWS Backup role, whose own changes to the backed-up buckets' notification settings are expected"
  type        = string
}

variable "backed_up_s3_bucket_names" {
  description = "Names of the S3 buckets backed up by AWS Backup, to alarm when their notification settings change"
  type        = list(string)
}

variable "create_us_east_1_critical_alarm_topic" {
  description = "Whether to create a critical alarm SNS topic in us-east-1, needed by alarms on metrics only published there, such as Route 53 health checks"
  type        = bool
  default     = false
}

variable "external_health_check" {
  description = "Route 53 health check on the public URL to alarm on from us-east-1, or null to skip the external health check alarm"
  type = object({
    id = string
  })
  default = null

  validation {
    condition     = var.external_health_check == null || var.create_us_east_1_critical_alarm_topic
    error_message = "The external health check alarm needs the us-east-1 critical alarm topic, so create_us_east_1_critical_alarm_topic must be true."
  }
}

variable "rootly_webhook_url" {
  description = "Webhook URL of the Rootly CloudWatch alert source, or null to not send critical alarms to Rootly"
  type        = string
  default     = null
  sensitive   = true
}
