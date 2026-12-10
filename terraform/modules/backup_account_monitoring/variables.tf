variable "environment_name" {
  description = "must be: production-backup"
  type        = string
  validation {
    condition     = contains(["production-backup"], var.environment_name)
    error_message = "Environment must be: production-backup"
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

variable "rootly_webhook_url" {
  description = "Webhook URL of the Rootly CloudWatch alert source that pages on-call"
  type        = string
  sensitive   = true
}

variable "break_glass_user_name" {
  description = "Name of the break-glass IAM user, to alarm when it is used or its credentials change"
  type        = string
}
