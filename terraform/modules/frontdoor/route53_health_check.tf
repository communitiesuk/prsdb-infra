# Checks the public URL from outside eu-west-2, through CloudFront, the URL rewriter and the WAF. It is status-code
# only, so maintenance mode and the IP-restriction redirect count as healthy.
resource "aws_route53_health_check" "external" {
  count = var.external_health_check_host == null ? 0 : 1

  type              = "HTTPS"
  fqdn              = var.external_health_check_host
  port              = 443
  resource_path     = "/healthcheck"
  enable_sni        = true
  request_interval  = 30
  failure_threshold = 3

  tags = {
    Name = "${var.environment_name}-external-health-check"
  }

  lifecycle {
    precondition {
      condition     = contains(var.cloudfront_domain_names, var.external_health_check_host)
      error_message = "The external health check host must be one of the CloudFront distribution's domain names."
    }
    precondition {
      condition     = var.local_council_ip_restriction == null || try(var.local_council_ip_restriction.public_host == var.external_health_check_host, false)
      error_message = "The external health check host must be the local council IP restriction's public host, otherwise the WAF blocks Route 53's health checkers."
    }
  }
}

resource "aws_shield_protection_health_check_association" "cloudfront" {
  count = var.use_aws_shield_advanced && var.external_health_check_host != null ? 1 : 0

  shield_protection_id = aws_shield_protection.cloudfront[0].id
  health_check_arn     = aws_route53_health_check.external[0].arn
}

resource "aws_shield_protection_health_check_association" "load_balancer" {
  count = var.use_aws_shield_advanced && var.external_health_check_host != null ? 1 : 0

  shield_protection_id = aws_shield_protection.load_balancer[0].id
  health_check_arn     = aws_route53_health_check.external[0].arn
}
