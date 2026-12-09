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
}
mock_provider "aws" {
  alias = "us-east-1"
}

variables {
  environment_name                   = "production"
  critical_alarm_email_address       = "critical@example.com"
  non_critical_alarm_email_address   = "noncritical@example.com"
  cloudwatch_log_expiration_days     = 30
  ecs_cluster_name                   = "production-app"
  ecs_service_name                   = "production-app"
  database_identifier                = "production-db"
  database_allocated_storage         = 20
  backup_replication_kms_key_arn     = "arn:aws:kms:eu-west-1:123456789012:key/12345678-1234-1234-1234-123456789012"
  elasticache_serverless_cache_names = ["production-prsdb-cache"]
  alb_name                           = "production"
  alb_arn_suffix                     = "app/production/1234567890123456"
  alb_target_group_arn_suffix        = "targetgroup/production/1234567890123456"
  webapp_ecs_task_role_name          = "production-webapp"
  backup_vault_kms_key_arns          = []
  backup_role_arn                    = ""
  backed_up_s3_bucket_names          = []
  cloudfront_distribution_id         = "test-distribution-id"
  # Overrides the TF_VAR_rootly_webhook_url set for the whole CI workflow
  rootly_webhook_url = null
  elasticache_serverless_alarm_thresholds = {
    bytes       = 150000000
    ecpu_minute = 20000
  }
}

run "external_health_check_configured" {
  command = plan

  variables {
    create_us_east_1_alarm_topics = true
    external_health_check = {
      id = "abcdef12-3456-7890-abcd-ef1234567890"
    }
  }

  assert {
    condition = (aws_cloudwatch_metric_alarm.external_health_check[0].alarm_name == "production-external-health-check" &&
      aws_cloudwatch_metric_alarm.external_health_check[0].namespace == "AWS/Route53" &&
      aws_cloudwatch_metric_alarm.external_health_check[0].metric_name == "HealthCheckStatus" &&
      aws_cloudwatch_metric_alarm.external_health_check[0].dimensions["HealthCheckId"] == "abcdef12-3456-7890-abcd-ef1234567890" &&
      aws_cloudwatch_metric_alarm.external_health_check[0].statistic == "Minimum" &&
      aws_cloudwatch_metric_alarm.external_health_check[0].period == 60 &&
      aws_cloudwatch_metric_alarm.external_health_check[0].evaluation_periods == 3 &&
      aws_cloudwatch_metric_alarm.external_health_check[0].datapoints_to_alarm == 3 &&
      aws_cloudwatch_metric_alarm.external_health_check[0].comparison_operator == "LessThanThreshold" &&
      aws_cloudwatch_metric_alarm.external_health_check[0].threshold == 1 &&
      aws_cloudwatch_metric_alarm.external_health_check[0].treat_missing_data == "breaching"
    )
    error_message = "The external health check alarm must fire when the Route 53 health check is unhealthy for 3 consecutive minutes."
  }

  assert {
    condition = (length(aws_cloudwatch_metric_alarm.external_health_check[0].alarm_actions) == 1 &&
      length(aws_cloudwatch_metric_alarm.external_health_check[0].ok_actions) == 1
    )
    error_message = "The alarm must notify the us-east-1 critical topic on alarm and recovery."
  }

  assert {
    condition     = endswith(trimspace(aws_cloudwatch_metric_alarm.external_health_check[0].alarm_description), "Runbook: https://mhclgdigital.atlassian.net/wiki/spaces/PDDH/pages/1152090210")
    error_message = "The external health check alarm pages, so its description must end with a link to its runbook."
  }
}

run "us_east_1_alarm_topics_without_health_check" {
  command = plan

  variables {
    create_us_east_1_alarm_topics = true
  }

  assert {
    condition = (aws_sns_topic.us_east_1_critical_alarm_sns_topic[0].name == "production-critical-alarm-sns-topic-us-east-1" &&
      aws_sns_topic_subscription.us_east_1_critical_alarm_email_subscription[0].endpoint == "critical@example.com" &&
      aws_sns_topic_subscription.us_east_1_critical_alarm_email_subscription[0].protocol == "email" &&
      length(aws_sns_topic_policy.cloudwatch_to_us_east_1_critical_alarm_sns) == 1
    )
    error_message = "The us-east-1 critical topic must email the critical alarm address."
  }

  assert {
    condition = (aws_sns_topic.us_east_1_non_critical_alarm_sns_topic[0].name == "production-non-critical-alarm-sns-topic-us-east-1" &&
      aws_sns_topic_subscription.us_east_1_non_critical_alarm_email_subscription[0].endpoint == "noncritical@example.com" &&
      aws_sns_topic_subscription.us_east_1_non_critical_alarm_email_subscription[0].protocol == "email" &&
      length(aws_sns_topic_policy.cloudwatch_to_us_east_1_non_critical_alarm_sns) == 1
    )
    error_message = "The us-east-1 non-critical topic must email the non-critical alarm address."
  }

  assert {
    condition = (length(aws_sns_topic_subscription.us_east_1_critical_alarm_rootly_subscription) == 0 &&
    length(aws_sns_topic_subscription.us_east_1_non_critical_alarm_rootly_subscription) == 0)
    error_message = "Only environments given a Rootly webhook URL subscribe Rootly."
  }

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.external_health_check) == 0
    error_message = "The external health check alarm must not be created without a health check."
  }
}

run "us_east_1_alarm_topics_not_enabled" {
  command = plan

  assert {
    condition = (length(aws_cloudwatch_metric_alarm.external_health_check) == 0 &&
      length(aws_sns_topic.us_east_1_critical_alarm_sns_topic) == 0 &&
      length(aws_sns_topic_subscription.us_east_1_critical_alarm_email_subscription) == 0 &&
      length(aws_sns_topic_policy.cloudwatch_to_us_east_1_critical_alarm_sns) == 0 &&
      length(aws_sns_topic.us_east_1_non_critical_alarm_sns_topic) == 0 &&
      length(aws_sns_topic_subscription.us_east_1_non_critical_alarm_email_subscription) == 0 &&
      length(aws_sns_topic_policy.cloudwatch_to_us_east_1_non_critical_alarm_sns) == 0 &&
      length(aws_sns_topic_subscription.us_east_1_critical_alarm_rootly_subscription) == 0 &&
      length(aws_sns_topic_subscription.us_east_1_non_critical_alarm_rootly_subscription) == 0
    )
    error_message = "Environments without the us-east-1 alarm topics enabled must not create them or any us-east-1 alarms."
  }
}

run "external_health_check_requires_us_east_1_alarm_topics" {
  command = plan

  variables {
    external_health_check = {
      id = "abcdef12-3456-7890-abcd-ef1234567890"
    }
  }

  expect_failures = [var.external_health_check]
}

run "rootly_subscribed_to_us_east_1_alarm_topics" {
  command = plan

  variables {
    create_us_east_1_alarm_topics = true
    rootly_webhook_url            = "https://webhooks.rootly.com/test"
  }

  assert {
    condition = alltrue([
      for subscription in [
        aws_sns_topic_subscription.us_east_1_critical_alarm_rootly_subscription[0],
        aws_sns_topic_subscription.us_east_1_non_critical_alarm_rootly_subscription[0],
      ] : subscription.protocol == "https" && subscription.endpoint == "https://webhooks.rootly.com/test"
    ])
    error_message = "Both us-east-1 alarm topics must send to Rootly over HTTPS."
  }
}