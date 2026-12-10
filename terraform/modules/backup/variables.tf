variable "environment_name" {
  description = "must be one of: integration, test, nft, or production"
  type        = string
  validation {
    condition     = contains(["integration", "test", "nft", "production"], var.environment_name)
    error_message = "Environment must be one of: integration, test, nft, or production"
  }
}

variable "s3_bucket_arns" {
  description = "ARNs of the S3 buckets to back up. Each bucket must have versioning and EventBridge notifications enabled"
  type        = list(string)
}

variable "backup_retention_days" {
  description = "Number of days to keep point in time recovery backups, daily snapshots and their cross-region copies"
  type        = number
  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35
    error_message = "Backup retention must be between 1 and 35 days, the maximum for continuous backups"
  }
}

variable "point_in_time_recovery_enabled" {
  description = "Whether to take continuous backups of the S3 buckets for point in time recovery. Turning this off keeps existing recovery points until they expire"
  type        = bool
}

variable "cross_region_copy_enabled" {
  description = "Whether to copy daily snapshots of the S3 buckets to eu-west-1. Turning this off keeps existing snapshots and copies until they expire"
  type        = bool
}

variable "cross_account_copy" {
  description = "Backup account to copy daily snapshots of the S3 buckets to, and how many days to keep the copies, or null to not copy them. The account must have a prsdb-backup-vault-<environment> backup vault in the same region whose Vault Lock allows the retention. When set, the eu-west-2 backup vault and its key also accept copies back from that account"
  type = object({
    backup_account_id = string
    retention_days    = number
  })
  validation {
    condition     = var.cross_account_copy == null ? true : can(regex("^[0-9]{12}$", var.cross_account_copy.backup_account_id)) && var.cross_account_copy.retention_days >= 1
    error_message = "Backup account ID must be 12 digits and cross-account copy retention at least 1 day"
  }
}

variable "non_critical_alarm_sns_topic_arn" {
  description = "ARN of the SNS topic that non-critical backup failure alarms notify, or null while the environment's monitoring has not been created"
  type        = string
  default     = null
}

variable "database_arns" {
  description = "ARNs of the RDS databases to snapshot daily and copy to the backup account, or an empty list to not back them up with AWS Backup. Needs cross_account_copy, and each database's KMS key must allow the backup account"
  type        = list(string)
  validation {
    condition     = length(var.database_arns) == 0 || var.cross_account_copy != null
    error_message = "Database backups need cross_account_copy"
  }
}
