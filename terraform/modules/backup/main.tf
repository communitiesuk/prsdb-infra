terraform {
  required_version = "~>1.9.1"

  required_providers {
    aws = {
      source                = "hashicorp/aws"
      version               = "~> 6.24"
      configuration_aliases = [aws.eu-west-1]
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

data "aws_organizations_organization" "current" {
  return_organization_only = true
}

locals {
  backup_service           = "backup.${data.aws_region.current.region}.amazonaws.com"
  backup_account_root_arns = var.cross_account_copy == null ? [] : ["arn:aws:iam::${var.cross_account_copy.backup_account_id}:root"]
}
