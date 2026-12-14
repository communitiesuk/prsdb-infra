variable "environment_name" {
  description = "must be one of: integration, test, nft, production, or production-backup"
  type        = string
  validation {
    condition     = contains(["integration", "test", "nft", "production", "production-backup"], var.environment_name)
    error_message = "Environment must be one of: integration, test, nft, production, or production-backup"
  }
}