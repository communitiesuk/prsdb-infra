variable "environment_name" {
  description = "Environment whose backups are copied into the vault; must be one of: nft or production"
  type        = string
  validation {
    condition     = contains(["nft", "production"], var.environment_name)
    error_message = "Environment must be one of: nft or production"
  }
}

variable "source_account_id" {
  description = "ID of the AWS account the environment runs in, which copies its backups into the vault"
  type        = string
}

variable "min_retention_days" {
  description = "Minimum retention the vault lock allows for new recovery points; copies with a shorter retention fail"
  type        = number
}

variable "max_retention_days" {
  description = "Maximum retention the vault lock allows for new recovery points; copies with a longer retention fail"
  type        = number
  validation {
    condition     = var.max_retention_days >= var.min_retention_days
    error_message = "Maximum retention must be at least the minimum retention"
  }
}
