variable "environment_name" {
  description = "must be: production-backup"
  type        = string
  validation {
    condition     = contains(["production-backup"], var.environment_name)
    error_message = "Environment must be: production-backup"
  }
}

variable "critical_alarm_email_address" {
  description = "Email address to receive critical CloudWatch alarm notifications, or null to not email them"
  type        = string
  default     = null
  sensitive   = true
}

variable "non_critical_alarm_email_address" {
  description = "Email address to receive non-critical CloudWatch alarm notifications, or null to not email them"
  type        = string
  default     = null
  sensitive   = true
}

variable "rootly_webhook_url" {
  description = "Webhook URL of the Rootly CloudWatch alert source that pages on-call, or null to not send critical alarms to Rootly"
  type        = string
  default     = null
  sensitive   = true
}

variable "break_glass_user_name" {
  description = "Name of the break-glass IAM user, to alarm when it is used or its credentials change"
  type        = string
}
