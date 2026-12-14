variable "environment_name" {
  description = "must be: production-backup"
  type        = string
  validation {
    condition     = contains(["production-backup"], var.environment_name)
    error_message = "Environment must be: production-backup"
  }
}
