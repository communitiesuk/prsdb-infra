# TODO: PDJB-2551: Remove email queue once notification queue has replaced it
terraform {
  required_version = "~>1.9.1"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.24"
    }
  }
}
