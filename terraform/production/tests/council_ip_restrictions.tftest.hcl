mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["eu-west-2a", "eu-west-2b", "eu-west-2c"]
    }
  }
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_region" {
    defaults = {
      region = "eu-west-2"
    }
  }
}
mock_provider "aws" {
  alias = "us-east-1"
}
mock_provider "aws" {
  alias = "eu-west-1"
}
mock_provider "random" {}

run "production_global_restriction_disabled" {
  command = plan

  variables {
    ip_restrictions_on               = false
    task_definition_created          = false
    critical_alarm_email_address     = "critical@example.com"
    non_critical_alarm_email_address = "noncritical@example.com"
    rootly_webhook_url               = "https://webhooks.rootly.com/test"
  }

  assert {
    condition     = length(local.ip_allowlist) == 0 && length(local.council_ip_allowlist) > 0
    error_message = "Disabling the global restriction must not empty the production council allowlist."
  }
}

run "production_global_restriction_enabled" {
  command = plan

  variables {
    ip_restrictions_on               = true
    task_definition_created          = false
    critical_alarm_email_address     = "critical@example.com"
    non_critical_alarm_email_address = "noncritical@example.com"
    rootly_webhook_url               = "https://webhooks.rootly.com/test"
  }

  assert {
    condition     = tolist(local.ip_allowlist) == tolist(concat(local.council_ip_allowlist, local.sentry_uptime_ips)) && length(local.council_ip_allowlist) > 0
    error_message = "The global restriction must use the production council allowlist plus the Sentry uptime monitoring IPs."
  }
}
