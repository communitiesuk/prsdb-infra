terraform {
  required_version = "~>1.9.1"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.24"
    }
  }

  backend "s3" {
    bucket         = "prsdb-tfstate-production-backup"
    dynamodb_table = "tfstate-lock-production-backup"
    encrypt        = true
    key            = "prsdb-infra-production-backup-tfstate"
    region         = "eu-west-2"
  }
}

provider "aws" {
  region              = "eu-west-2"
  allowed_account_ids = ["874783665258"]
}

module "terraform_backend" {
  source           = "../../modules/terraform_backend"
  environment_name = "production-backup"
}
