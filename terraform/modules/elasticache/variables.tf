variable "environment_name" {
  description = "must be one of: integration, test, nft, or production"
  type        = string
  validation {
    condition     = contains(["integration", "test", "nft", "production"], var.environment_name)
    error_message = "Environment must be one of: integration, test"
  }
}

variable "redis_password" {
  description = "Redis auth token and password for the Valkey user."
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

variable "snapshot_retention_limit" {
  type        = number
  description = "Days to retain automatic snapshots for Redis and Valkey; 0 disables automatic snapshots."
}

variable "vpc_id" {
  type        = string
  description = "The ID of the VPC to be associated with"
}
