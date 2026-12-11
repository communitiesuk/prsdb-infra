terraform {
  required_version = "~>1.9.1"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.24"
    }
    awscc = {
      source  = "hashicorp/awscc"
      version = "~> 1.112"
    }
  }

  backend "s3" {
    bucket         = "prsdb-tfstate-production-backup"
    dynamodb_table = "tfstate-lock-production-backup"
    encrypt        = true
    key            = "prsdb-infra-production-backup"
    region         = "eu-west-2"
  }
}

provider "aws" {
  region              = "eu-west-2"
  allowed_account_ids = ["874783665258"]
}

provider "awscc" {
  region = "eu-west-2"
}

module "break_glass_user" {
  source           = "../modules/break_glass_user"
  environment_name = "production-backup"
}

module "nft_backup_vault" {
  source             = "../modules/backup_account_vault"
  environment_name   = "nft"
  source_account_id  = "448120078528"
  min_retention_days = 7
  max_retention_days = 35
}

module "production_backup_vault" {
  source             = "../modules/backup_account_vault"
  environment_name   = "production"
  source_account_id  = "879161327637"
  min_retention_days = 90
  max_retention_days = 365
}

module "monitoring" {
  source                           = "../modules/backup_account_monitoring"
  environment_name                 = "production-backup"
  critical_alarm_email_address     = var.critical_alarm_email_address
  non_critical_alarm_email_address = var.non_critical_alarm_email_address
  rootly_webhook_url               = var.rootly_webhook_url
  break_glass_user_name            = module.break_glass_user.user_name
}
