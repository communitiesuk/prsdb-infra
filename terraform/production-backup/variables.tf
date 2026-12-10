variable "critical_alarm_email_address" {
  description = "Email address to receive critical CloudWatch alarm notifications, set with TF_VAR_critical_alarm_email_address"
  type        = string
  sensitive   = true
}

variable "non_critical_alarm_email_address" {
  description = "Email address to receive non-critical CloudWatch alarm notifications, set with TF_VAR_non_critical_alarm_email_address"
  type        = string
  sensitive   = true
}

variable "rootly_webhook_url" {
  description = "Webhook URL of the Rootly CloudWatch alert source that pages on-call, set with TF_VAR_rootly_webhook_url"
  type        = string
  sensitive   = true
  validation {
    condition     = length(var.rootly_webhook_url) > 0
    error_message = "Set TF_VAR_rootly_webhook_url to the Rootly CloudWatch alert source's webhook URL, so alarms page on-call."
  }
}
