terraform {
  required_version = "~>1.9.1"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.24"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

data "aws_organizations_organization" "current" {
  return_organization_only = true
}

locals {
  source_account_root_arn = "arn:aws:iam::${var.source_account_id}:root"
  backup_and_rds_services = [
    "backup.${data.aws_region.current.region}.amazonaws.com",
    "rds.${data.aws_region.current.region}.amazonaws.com",
  ]
}
