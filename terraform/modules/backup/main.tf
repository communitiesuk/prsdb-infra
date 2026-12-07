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
