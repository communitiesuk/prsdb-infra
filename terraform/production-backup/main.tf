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
