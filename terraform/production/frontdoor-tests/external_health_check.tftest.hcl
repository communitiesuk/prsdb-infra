mock_provider "aws" {}
mock_provider "aws" {
  alias = "us-east-1"
}
mock_provider "random" {}

variables {
  environment_name               = "production"
  ssl_certs_created              = false
  public_subnet_ids              = ["subnet-12345678", "subnet-87654321"]
  vpc_id                         = "vpc-12345678"
  application_port               = 8080
  cloudfront_domain_names        = ["register.example.gov.uk", "council.example.gov.uk"]
  load_balancer_domain_name      = "lb.example.gov.uk"
  cloudwatch_log_expiration_days = 30
  use_aws_shield_advanced        = true
  local_council_ip_restriction = {
    public_host = "register.example.gov.uk"
    allowlist   = ["192.0.2.1/32"]
  }
}

run "external_health_check_configured" {
  command = plan

  module {
    source = "../modules/frontdoor"
  }
  providers = {
    aws           = aws
    aws.us-east-1 = aws.us-east-1
    random        = random
  }

  variables {
    external_health_check_host = "register.example.gov.uk"
  }

  assert {
    condition = (aws_route53_health_check.external[0].type == "HTTPS" &&
      aws_route53_health_check.external[0].fqdn == "register.example.gov.uk" &&
      aws_route53_health_check.external[0].port == 443 &&
      aws_route53_health_check.external[0].resource_path == "/healthcheck" &&
      aws_route53_health_check.external[0].enable_sni == true &&
      aws_route53_health_check.external[0].request_interval == 30 &&
      aws_route53_health_check.external[0].failure_threshold == 3 &&
      aws_route53_health_check.external[0].search_string == null &&
      aws_route53_health_check.external[0].tags["Name"] == "production-external-health-check"
    )
    error_message = "The external health check must be an HTTPS, status-code-only check on the public host's /healthcheck."
  }

  assert {
    condition     = length(aws_shield_protection_health_check_association.cloudfront) == 1 && length(aws_shield_protection_health_check_association.load_balancer) == 1
    error_message = "The health check must be associated with both the CloudFront and ALB Shield protections."
  }

  assert {
    condition     = output.external_health_check != null
    error_message = "The module must output the external health check when one is configured."
  }
}

run "external_health_check_without_shield" {
  command = plan

  module {
    source = "../modules/frontdoor"
  }
  providers = {
    aws           = aws
    aws.us-east-1 = aws.us-east-1
    random        = random
  }

  variables {
    external_health_check_host = "register.example.gov.uk"
    use_aws_shield_advanced    = false
  }

  assert {
    condition     = length(aws_route53_health_check.external) == 1 && length(aws_shield_protection_health_check_association.cloudfront) == 0 && length(aws_shield_protection_health_check_association.load_balancer) == 0
    error_message = "Without Shield Advanced, the health check must still be created but not associated."
  }
}

run "external_health_check_not_configured" {
  command = plan

  module {
    source = "../modules/frontdoor"
  }
  providers = {
    aws           = aws
    aws.us-east-1 = aws.us-east-1
    random        = random
  }

  assert {
    condition = (length(aws_route53_health_check.external) == 0 &&
      length(aws_shield_protection_health_check_association.cloudfront) == 0 &&
      length(aws_shield_protection_health_check_association.load_balancer) == 0 &&
      output.external_health_check == null
    )
    error_message = "Environments without an external health check host must not create the check or associations."
  }
}

run "external_health_check_host_with_scheme_rejected" {
  command = plan

  module {
    source = "../modules/frontdoor"
  }
  providers = {
    aws           = aws
    aws.us-east-1 = aws.us-east-1
    random        = random
  }

  variables {
    external_health_check_host = "https://register.example.gov.uk/healthcheck"
  }

  expect_failures = [var.external_health_check_host]
}

run "external_health_check_host_not_a_cloudfront_alias" {
  command = plan

  module {
    source = "../modules/frontdoor"
  }
  providers = {
    aws           = aws
    aws.us-east-1 = aws.us-east-1
    random        = random
  }

  variables {
    external_health_check_host = "other.example.gov.uk"
  }

  expect_failures = [aws_route53_health_check.external]
}

run "external_health_check_host_blocked_by_council_restriction" {
  command = plan

  module {
    source = "../modules/frontdoor"
  }
  providers = {
    aws           = aws
    aws.us-east-1 = aws.us-east-1
    random        = random
  }

  variables {
    external_health_check_host = "council.example.gov.uk"
  }

  expect_failures = [aws_route53_health_check.external]
}
