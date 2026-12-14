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
        aws_cloudwatch_metric_alarm.kms_key_disabled,
        aws_cloudwatch_metric_alarm.cloudtrail_config_changes,
        aws_cloudwatch_metric_alarm.unauthorized_api_calls,
        aws_cloudwatch_metric_alarm.iam_policy_changes,
        aws_cloudwatch_metric_alarm.organization_changes,
        aws_cloudwatch_metric_alarm.s3_bucket_policy_changes,
        aws_cloudwatch_metric_alarm.console_signin_failures,
      ] : alarm.alarm_actions == toset(["arn:aws:sns:eu-west-2:123456789012:critical"])
    ])
    error_message = "Break-glass, root, SSO, backups at risk and the CIS CloudTrail alarms must page via the critical topic, as in modules/monitoring."
  }
}

run "copy_job_failure_uses_the_non_critical_topic" {
  command = apply

  assert {
    condition     = aws_cloudwatch_metric_alarm.copy_job_failure.alarm_actions == toset(["arn:aws:sns:eu-west-2:123456789012:non-critical"])
    error_message = "Copy job failures happen during a restore someone is watching, so must not page."
  }
}

run "console_signin_without_mfa_uses_the_non_critical_topic" {
  command = apply

  assert {
    condition     = aws_cloudwatch_metric_alarm.console_signin_without_mfa.alarm_actions == toset(["arn:aws:sns:eu-west-2:123456789012:non-critical"])
    error_message = "Every SSO console sign-in has no MFA in CloudTrail and already pages through the SSO alarm, so this alarm must not page as well."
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
        aws_cloudwatch_metric_alarm.kms_key_disabled,
        aws_cloudwatch_metric_alarm.cloudtrail_config_changes,
        aws_cloudwatch_metric_alarm.unauthorized_api_calls,
        aws_cloudwatch_metric_alarm.iam_policy_changes,
        aws_cloudwatch_metric_alarm.organization_changes,
        aws_cloudwatch_metric_alarm.s3_bucket_policy_changes,
        aws_cloudwatch_metric_alarm.console_signin_failures,
        aws_cloudwatch_metric_alarm.console_signin_without_mfa,
        aws_cloudwatch_metric_alarm.copy_job_failure,
      ] : length(alarm.alarm_actions) > 0 && alarm.ok_actions == alarm.alarm_actions
    ])
    error_message = "Every alarm must send OK to the same topic as ALARM, so Rootly resolves it."
  }
}

run "rootly_subscribed_to_the_critical_topic" {
  command = plan

  assert {
    condition = (aws_sns_topic_subscription.critical_alarm_rootly_subscription[0].protocol == "https" &&
      aws_sns_topic_subscription.critical_alarm_rootly_subscription[0].endpoint == "https://webhooks.rootly.com/test" &&
    aws_sns_topic_subscription.critical_alarm_rootly_subscription[0].endpoint_auto_confirms)
    error_message = "The critical alarm topic must send to Rootly over HTTPS."
  }
}

run "emails_subscribed_to_their_topics" {
  command = plan

  assert {
    condition = (aws_sns_topic_subscription.critical_alarm_email_subscription[0].protocol == "email" &&
      aws_sns_topic_subscription.critical_alarm_email_subscription[0].endpoint == "critical@example.com" &&
      aws_sns_topic_subscription.non_critical_alarm_email_subscription[0].protocol == "email" &&
    aws_sns_topic_subscription.non_critical_alarm_email_subscription[0].endpoint == "noncritical@example.com")
    error_message = "Each alarm topic must email its own address."
  }
}

run "alarms_without_notification_targets" {
  command = apply

  # Overrides the TF_VAR_ values set for the whole CI workflow
  variables {
    critical_alarm_email_address     = null
    non_critical_alarm_email_address = null
    rootly_webhook_url               = null
  }

  assert {
    condition = (length(aws_sns_topic_subscription.critical_alarm_email_subscription) == 0 &&
      length(aws_sns_topic_subscription.non_critical_alarm_email_subscription) == 0 &&
    length(aws_sns_topic_subscription.critical_alarm_rootly_subscription) == 0)
    error_message = "Without email addresses or a Rootly webhook URL, nothing must subscribe to the alarm topics."
  }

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
    error_message = "Alarms must still send to their topics, so they notify as soon as a subscription is added."
  }
}

run "each_subscription_depends_only_on_its_own_value" {
  command = plan

  variables {
    critical_alarm_email_address = null
  }

  assert {
    condition = (length(aws_sns_topic_subscription.critical_alarm_email_subscription) == 0 &&
      length(aws_sns_topic_subscription.non_critical_alarm_email_subscription) == 1 &&
    length(aws_sns_topic_subscription.critical_alarm_rootly_subscription) == 1)
    error_message = "Leaving out one value must only leave out its own subscription."
  }
}

run "critical_email_without_rootly" {
  command = plan

  variables {
    non_critical_alarm_email_address = null
    rootly_webhook_url               = null
  }

  assert {
    condition = (length(aws_sns_topic_subscription.critical_alarm_email_subscription) == 1 &&
      length(aws_sns_topic_subscription.non_critical_alarm_email_subscription) == 0 &&
    length(aws_sns_topic_subscription.critical_alarm_rootly_subscription) == 0)
    error_message = "The critical email subscription must not depend on the Rootly webhook URL or the non-critical address."
  }
}
