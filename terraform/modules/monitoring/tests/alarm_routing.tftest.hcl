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
mock_provider "aws" {
  alias = "us-east-1"
}

# These tests apply, so that the alarm topic ARNs are known. The encrypted log groups prevent destroy, so they're
# replaced here to let the test tear down.
override_module {
  target = module.cloudtrail_cloudwatch_group
  outputs = {
    log_group_arn = "arn:aws:logs:eu-west-2:123456789012:log-group:cloudtrail"
    name          = "cloudtrail"
    kms_key_arn   = "arn:aws:kms:eu-west-2:123456789012:key/12345678-1234-1234-1234-123456789012"
  }
}

override_module {
  target = module.ecs_events_log_group
  outputs = {
    log_group_arn = "arn:aws:logs:eu-west-2:123456789012:log-group:ecs-events"
    name          = "ecs-events"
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
  environment_name                 = "production"
  critical_alarm_email_address     = "critical@example.com"
  non_critical_alarm_email_address = "noncritical@example.com"
  # Overrides the TF_VAR_rootly_webhook_url set for the whole CI workflow
  rootly_webhook_url             = null
  cloudwatch_log_expiration_days = 30
  ecs_cluster_name               = "production-app"
  ecs_service_name               = "production-app"
  database_identifier            = "production-database"
  database_allocated_storage     = 100
  backup_replication_kms_key_arn = "arn:aws:kms:eu-west-1:123456789012:key/12345678-1234-1234-1234-123456789012"
  elasticache_cluster_ids        = []
  alb_name                       = "alb-production"
  cloudfront_distribution_id     = "test-distribution-id"
  alb_arn_suffix                 = "app/alb-production/1234567890123456"
  alb_target_group_arn_suffix    = "targetgroup/production/1234567890123456"
  webapp_ecs_task_role_name      = "production-webapp"
  backup_vault_kms_key_arns      = ["arn:aws:kms:eu-west-2:123456789012:key/12345678-1234-1234-1234-123456789012"]
  backup_role_arn                = "arn:aws:iam::123456789012:role/prsdb-AWSBackup-role-production"
  backed_up_s3_bucket_names      = ["prsdb-uploaded-files-production"]
  webapp_scaling_min_capacity    = 2
  webapp_scaling_max_capacity    = 12
  elasticache_serverless_alarm_thresholds = {
    bytes       = 150000000
    ecpu_minute = 20000
  }
}

run "paging_alarms_use_the_critical_topic" {
  command = apply

  assert {
    condition = alltrue([
      for alarm in [
        aws_cloudwatch_metric_alarm.assume_role_with_saml,
        aws_cloudwatch_metric_alarm.rds_backup_replication_at_risk,
        aws_cloudwatch_metric_alarm.s3_backup_at_risk,
        aws_cloudwatch_metric_alarm.rds_cpu_usage,
        aws_cloudwatch_metric_alarm.rds_storage,
      ] : alarm.alarm_actions == toset(["arn:aws:sns:eu-west-2:123456789012:critical"])
    ])
    error_message = "Alarms the on-call developer can act on must page via the critical topic."
  }
}

run "non_actionable_alarms_use_the_non_critical_topic" {
  command = apply

  assert {
    condition = alltrue([
      for alarm in [
        aws_cloudwatch_metric_alarm.webapp_running_below_minimum[0],
        aws_cloudwatch_metric_alarm.ecs_task_failed_elb_health_checks,
      ] : alarm.alarm_actions == toset(["arn:aws:sns:eu-west-2:123456789012:non-critical"])
    ])
    error_message = "Alarms the on-call developer can't act on out of hours must not page."
  }
}

run "database_thresholds" {
  command = apply

  assert {
    condition = (aws_cloudwatch_metric_alarm.rds_cpu_usage.threshold == 90 &&
      aws_cloudwatch_metric_alarm.rds_cpu_usage.period == 60 &&
      aws_cloudwatch_metric_alarm.rds_cpu_usage.evaluation_periods == 15 &&
    aws_cloudwatch_metric_alarm.rds_cpu_usage.datapoints_to_alarm == 15)
    error_message = "Database CPU must alarm after 15 minutes over 90%."
  }

  assert {
    condition = (aws_cloudwatch_metric_alarm.rds_storage.threshold == 5 * 1024 * 1024 * 1024 &&
      aws_cloudwatch_metric_alarm.rds_storage.period == 60 &&
    aws_cloudwatch_metric_alarm.rds_storage.evaluation_periods == 5)
    error_message = "Database storage must alarm after 5 minutes under 5 GiB free."
  }
}

run "database_storage_description_with_autoscaling" {
  command = plan

  variables {
    database_max_allocated_storage = 500
  }

  assert {
    condition     = strcontains(aws_cloudwatch_metric_alarm.rds_storage.alarm_description, "autoscaling")
    error_message = "With storage autoscaling, the description must say autoscaling isn't keeping up."
  }
}

run "database_storage_description_without_autoscaling" {
  command = plan

  assert {
    condition     = !strcontains(aws_cloudwatch_metric_alarm.rds_storage.alarm_description, "autoscaling")
    error_message = "Without storage autoscaling, the description must not mention it."
  }
}

run "every_alarm_resolves_through_its_alarm_topic" {
  command = apply

  variables {
    elasticache_cluster_ids            = ["production-redis"]
    elasticache_serverless_cache_names = ["production-prsdb-cache"]
  }

  assert {
    condition = alltrue([
      for alarm in concat(
        [
          aws_cloudwatch_metric_alarm.assume_role_with_saml,
          aws_cloudwatch_metric_alarm.unauthorized_api_calls,
          aws_cloudwatch_metric_alarm.iam_policy_changes,
          aws_cloudwatch_metric_alarm.cloudtrail_config_changes,
          aws_cloudwatch_metric_alarm.s3_bucket_policy_changes,
          aws_cloudwatch_metric_alarm.network_gateway_changes,
          aws_cloudwatch_metric_alarm.route_tables_changes,
          aws_cloudwatch_metric_alarm.vpc_changes,
          aws_cloudwatch_metric_alarm.organization_changes,
          aws_cloudwatch_metric_alarm.rds_backup_replication_at_risk,
          aws_cloudwatch_metric_alarm.s3_backup_at_risk,
          aws_cloudwatch_metric_alarm.webapp_at_max_capacity[0],
          aws_cloudwatch_metric_alarm.webapp_running_below_minimum[0],
          aws_cloudwatch_metric_alarm.ecs_cpu_usage,
          aws_cloudwatch_metric_alarm.ecs_memory_usage,
          aws_cloudwatch_metric_alarm.ecs_task_start_failure,
          aws_cloudwatch_metric_alarm.rds_cpu_usage,
          aws_cloudwatch_metric_alarm.rds_storage,
          aws_cloudwatch_metric_alarm.alb_no_healthy_hosts,
          aws_cloudwatch_metric_alarm.ecs_task_failed_elb_health_checks,
        ],
        values(aws_cloudwatch_metric_alarm.alb_error_rate),
        values(aws_cloudwatch_metric_alarm.elasticache_cpu_usage),
        values(aws_cloudwatch_metric_alarm.elasticache_memory_usage),
        values(aws_cloudwatch_metric_alarm.elasticache_throttled_commands),
        values(aws_cloudwatch_metric_alarm.elasticache_cache_bytes),
        values(aws_cloudwatch_metric_alarm.elasticache_ecpu),
      ) : length(alarm.alarm_actions) > 0 && alarm.ok_actions == alarm.alarm_actions
    ])
    error_message = "Every alarm must send OK to the same topic as ALARM, so Rootly resolves it."
  }
}
run "rootly_not_subscribed_without_a_webhook_url" {
  command = plan

  assert {
    condition = (length(aws_sns_topic_subscription.critical_alarm_rootly_subscription) == 0 &&
    length(aws_sns_topic_subscription.non_critical_alarm_rootly_subscription) == 0)
    error_message = "Only environments given a Rootly webhook URL subscribe Rootly."
  }
}

run "rootly_subscribed_to_both_alarm_topics" {
  command = plan

  variables {
    rootly_webhook_url = "https://webhooks.rootly.com/test"
  }

  assert {
    condition = alltrue([
      for subscription in [
        aws_sns_topic_subscription.critical_alarm_rootly_subscription[0],
        aws_sns_topic_subscription.non_critical_alarm_rootly_subscription[0],
      ] : subscription.protocol == "https" && subscription.endpoint == "https://webhooks.rootly.com/test"
    ])
    error_message = "Both alarm topics must send to Rootly over HTTPS."
  }
}
run "paging_alarms_link_their_ooh_runbook" {
  command = plan

  assert {
    condition = alltrue([
      for alarm in [
        { description = aws_cloudwatch_metric_alarm.assume_role_with_saml.alarm_description, page = "1152417824" },
        { description = aws_cloudwatch_metric_alarm.unauthorized_api_calls.alarm_description, page = "1152188664" },
        { description = aws_cloudwatch_metric_alarm.iam_policy_changes.alarm_description, page = "1152188664" },
        { description = aws_cloudwatch_metric_alarm.cloudtrail_config_changes.alarm_description, page = "1152516123" },
        { description = aws_cloudwatch_metric_alarm.s3_bucket_policy_changes.alarm_description, page = "1152188664" },
        { description = aws_cloudwatch_metric_alarm.network_gateway_changes.alarm_description, page = "1152188664" },
        { description = aws_cloudwatch_metric_alarm.route_tables_changes.alarm_description, page = "1152188664" },
        { description = aws_cloudwatch_metric_alarm.vpc_changes.alarm_description, page = "1152188664" },
        { description = aws_cloudwatch_metric_alarm.organization_changes.alarm_description, page = "1152122999" },
        { description = aws_cloudwatch_metric_alarm.rds_backup_replication_at_risk.alarm_description, page = "1152385039" },
        { description = aws_cloudwatch_metric_alarm.s3_backup_at_risk.alarm_description, page = "1152385039" },
        { description = aws_cloudwatch_metric_alarm.rds_cpu_usage.alarm_description, page = "1152057465" },
        { description = aws_cloudwatch_metric_alarm.rds_storage.alarm_description, page = "1152417806" },
        { description = aws_cloudwatch_metric_alarm.alb_no_healthy_hosts.alarm_description, page = "1151959147" },
        { description = aws_cloudwatch_metric_alarm.alb_error_rate["5xx-target"].alarm_description, page = "1152450600" },
        { description = aws_cloudwatch_metric_alarm.alb_error_rate["5xx-elb"].alarm_description, page = "1152450600" },
      ] : endswith(trimspace(alarm.description), "Runbook: https://mhclgdigital.atlassian.net/wiki/spaces/PDDH/pages/${alarm.page}")
      && length(alarm.description) <= 1024
    ])
    error_message = "Each paging alarm's description must end with a link to its runbook in the OOH playbook."
  }

  assert {
    condition = alltrue([
      for alarm in [aws_cloudwatch_metric_alarm.alb_error_rate["4xx-target"], aws_cloudwatch_metric_alarm.alb_error_rate["4xx-elb"]] :
      !strcontains(alarm.alarm_description, "Runbook")
    ])
    error_message = "4xx alarms don't page, so have no OOH runbook."
  }
}