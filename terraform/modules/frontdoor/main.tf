locals {
  cloudfront_header_name = "X-CLOUDFRONT-HEADER"
  nft_oauth_exceptions   = var.environment_name == "nft" && var.simulator_host != null
  oauth_callback_label   = "prsdb:oauth-callback"
  oauth_callback_paths = [
    "/login/oauth2/code/one-login",
    "/local-council/login/oauth2/code/internal-access",
  ]
}

terraform {
  required_version = "~>1.9.1"

  required_providers {
    aws = {
      source                = "hashicorp/aws"
      version               = "~> 6.24"
      configuration_aliases = [aws.us-east-1]
    }
    random = {
      version = "~>3.5"
      source  = "hashicorp/random"
    }
  }
}
