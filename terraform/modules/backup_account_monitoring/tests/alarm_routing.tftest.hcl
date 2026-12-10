mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_resource "aws_kms_key" {
    defaults = {
      arn = "arn:aws:kms:eu-west-2:123456789012:key/12345678-1234-1234-1234-123456789012"
    }
  }
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock"
    }
  }
  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::123456789012:policy/mock"
    }
  }
}

# These tests apply, so that the alarm topic ARNs are known. The encrypted log groups prevent destroy, so they're
# replaced here to let the test tear down.
override_module {
  target = module.cloudtrail_log_group
  outputs = {
    log_group_arn = "arn:aws:logs:eu-west-2:123456789012:log-group:cloudtrail"
    name          = "cloudtrail"
    kms_key_arn   = "arn:aws:kms:eu-west-2:123456789012:key/12345678-1234-1234-1234-123456789012"
  }
}

override_module {
  target = module.copy_job_failure_log_group
  outputs = {
    log_group_arn = "arn:aws:logs:eu-west-2:123456789012:log-group:copy-job-failure"
    name          = "copy-job-failure"
    kms_key_arn   = "arn:aws:kms:eu-west-2:123456789012:key/12345678-1234-1234-1234-123456789012"
  }
}

override_resource {
  target = aws_sns_topic.critical_alarm_sns_topic
  values = {
    arn = "arn:aws:sns:eu-west-2:123456789012:critical"
  }
}

override_resource {
  target = aws_sns_topic.non_critical_alarm_sns_topic
  values = {
    arn = "arn:aws:sns:eu-west-2:123456789012:non-critical"
  }
}

variables {
  environment_name                 = "production-backup"
  critical_alarm_email_address     = "critical@example.com"
  non_critical_alarm_email_address = "noncritical@example.com"
  rootly_webhook_url               = "https://webhooks.rootly.com/test"
  break_glass_user_name            = "production-backup-break-glass"
}

run "paging_alarms_use_the_critical_topic" {
  command = apply

  assert {
    condition = alltrue([
      for alarm in [
        aws_cloudwatch_metric_alarm.break_glass_user_activity,
        aws_cloudwatch_metric_alarm.root_account_usage,
        aws_cloudwatch_metric_alarm.assume_role_with_saml,
        aws_cloudwatch_metric_alarm.backups_at_risk,
      ] : alarm.alarm_actions == toset(["arn:aws:sns:eu-west-2:123456789012:critical"])
    ])
    error_message = "Break-glass, root, SSO and backups at risk alarms must page via the critical topic."
  }
}

run "copy_job_failure_uses_the_non_critical_topic" {
  command = apply

  assert {
    condition     = aws_cloudwatch_metric_alarm.copy_job_failure.alarm_actions == toset(["arn:aws:sns:eu-west-2:123456789012:non-critical"])
    error_message = "Copy job failures happen during a restore someone is watching, so must not page."
  }
}

run "every_alarm_resolves_through_its_alarm_topic" {
  command = apply

  assert {
    condition = alltrue([
      for alarm in [
        aws_cloudwatch_metric_alarm.break_glass_user_activity,
        aws_cloudwatch_metric_alarm.root_account_usage,
        aws_cloudwatch_metric_alarm.assume_role_with_saml,
        aws_cloudwatch_metric_alarm.backups_at_risk,
        aws_cloudwatch_metric_alarm.copy_job_failure,
      ] : length(alarm.alarm_actions) > 0 && alarm.ok_actions == alarm.alarm_actions
    ])
    error_message = "Every alarm must send OK to the same topic as ALARM, so Rootly resolves it."
  }
}

run "rootly_subscribed_to_the_critical_topic" {
  command = plan

  assert {
    condition = (aws_sns_topic_subscription.critical_alarm_rootly_subscription.protocol == "https" &&
      aws_sns_topic_subscription.critical_alarm_rootly_subscription.endpoint == "https://webhooks.rootly.com/test" &&
    aws_sns_topic_subscription.critical_alarm_rootly_subscription.endpoint_auto_confirms)
    error_message = "The critical alarm topic must send to Rootly over HTTPS."
  }
}
