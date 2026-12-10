variable "critical_alarm_email_address" {
  description = "Email address to receive critical CloudWatch alarm notifications, set with TF_VAR_critical_alarm_email_address, or null to not email them"
  type        = string
  default     = null
  sensitive   = true
}

variable "non_critical_alarm_email_address" {
  description = "Email address to receive non-critical CloudWatch alarm notifications, set with TF_VAR_non_critical_alarm_email_address, or null to not email them"
  type        = string
  default     = null
  sensitive   = true
}

variable "rootly_webhook_url" {
  description = "Webhook URL of the Rootly CloudWatch alert source that pages on-call, set with TF_VAR_rootly_webhook_url, or null to not send critical alarms to Rootly"
  type        = string
  default     = null
  sensitive   = true
  validation {
    condition     = var.rootly_webhook_url != ""
    error_message = "TF_VAR_rootly_webhook_url is empty. Set it to the Rootly CloudWatch alert source's webhook URL, or unset it to not page on-call."
  }
}
