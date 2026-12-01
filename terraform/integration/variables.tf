variable "valkey_usage_limits" {
  description = "Serverless maximum storage in GB and ECPU per second, set after usage and cost review."
  type = object({
    storage_gb      = number
    ecpu_per_second = number
  })
  default = null
}

variable "valkey_alarm_thresholds" {
  description = "Provisional Serverless warning thresholds in bytes and ECPUs per minute; review after representative usage."
  type = object({
    bytes       = number
    ecpu_minute = number
  })
  default = {
    bytes       = 150000000
    ecpu_minute = 20000
  }
  nullable = false
}

variable "ssl_certs_created" {
  description = "Indicates whether ssl certificates have already been manually created"
  type        = bool
  default     = true
}

variable "task_definition_created" {
  description = "Indicates whether the initial task definition has been created"
  type        = bool
  default     = true
}

variable "critical_alarm_email_address" {
  description = "Email address to receive critical CloudWatch alarm notifications"
  type        = string
  sensitive   = true
}

variable "non_critical_alarm_email_address" {
  description = "Email address to receive non-critical CloudWatch alarm notifications"
  type        = string
  sensitive   = true
}

variable "maintenance_mode_on" {
  type        = bool
  description = "Indicates whether maintenance mode is on"
  default     = false
}

variable "enable_kms_cloudtrail_events" {
  type        = bool
  description = "Whether to log KMS  events to CloudTrail"
  default     = true
}
