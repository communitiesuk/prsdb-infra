variable "environment_name" {
  description = "must be one of: integration, test, nft, or production"
  type        = string
  validation {
    condition     = contains(["integration", "test", "nft", "production"], var.environment_name)
    error_message = "Environment must be one of: integration, test"
  }
}

variable "redis_password" {
  description = "Password for the Valkey user"
  type        = string
  sensitive   = true
}

variable "highly_available" {
  type        = bool
  description = "Whether the existing Redis replication group has a replica."
}

variable "node_type" {
  type        = string
  description = "Instance type of the existing Redis replication group."
}

variable "redis_port" {
  type        = number
  description = "Port of the existing Redis replication group."
}

variable "redis_subnet_group_name" {
  type        = string
  description = "Subnet group of the existing Redis replication group."
}

variable "backup_window" {
  type        = string
  description = "Backup window for the existing Redis replication group."
  default     = "02:30-03:30"
}

variable "maintenance_window" {
  type        = string
  description = "Maintenance window for the existing Redis replication group."
  default     = "sun:23:00-mon:01:30"
}

variable "cloudwatch_log_expiration_days" {
  type        = number
  description = "Number of days to retain Redis slow logs."
}

variable "redis_subnet_ids" {
  type        = list(string)
  description = "IDs of the isolated subnets for the serverless cache endpoint."
}

variable "serverless_usage_limits" {
  description = "Maximum storage in GB and ECPU per second, agreed after usage and cost review."
  type = object({
    storage_gb      = number
    ecpu_per_second = number
  })
  default = null

  validation {
    condition = var.serverless_usage_limits == null ? true : try(
      var.serverless_usage_limits.storage_gb >= 1 &&
      var.serverless_usage_limits.storage_gb <= 5000 &&
      floor(var.serverless_usage_limits.storage_gb) == var.serverless_usage_limits.storage_gb &&
      var.serverless_usage_limits.ecpu_per_second >= 1000 &&
      var.serverless_usage_limits.ecpu_per_second <= 15000000 &&
      floor(var.serverless_usage_limits.ecpu_per_second) == var.serverless_usage_limits.ecpu_per_second,
      false
    )
    error_message = "Serverless limits must be whole numbers: storage from 1 to 5000 GB and ECPU from 1000 to 15000000 per second."
  }
}

variable "snapshot_retention_limit" {
  type        = number
  description = "The number of days automatic serverless cache snapshots are retained before being deleted. If 0 then backups are turned off"
}

variable "vpc_id" {
  type        = string
  description = "The ID of the VPC to be associated with"
}
