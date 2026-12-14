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
  environment_name                   = "integration"
  critical_alarm_email_address       = "critical@example.com"
  non_critical_alarm_email_address   = "noncritical@example.com"
  cloudwatch_log_expiration_days     = 30
  ecs_cluster_name                   = "integration-app"
  ecs_service_name                   = "integration-app"
  database_identifier                = "integration-db"
  database_estimated_max_connections = 190
  database_allocated_storage         = 20
  backup_replication_kms_key_arn     = "arn:aws:kms:eu-west-1:123456789012:key/12345678-1234-1234-1234-123456789012"
  elasticache_cluster_ids            = ["legacy-001"]
  elasticache_serverless_cache_names = ["integration-prsdb-cache"]
  alb_name                           = "integration"
  cloudfront_distribution_id         = "test-distribution-id"
  alb_arn_suffix                     = "app/integration/1234567890123456"
  alb_target_group_arn_suffix        = "targetgroup/integration/1234567890123456"
  webapp_ecs_task_role_name          = "integration-webapp"
  backup_vault_kms_key_arns          = []
  backup_role_arn                    = ""
  backed_up_s3_bucket_names          = []
  elasticache_serverless_alarm_thresholds = {
    bytes     = 150000000
    ecpu_hour = 200000000
  }
}

run "legacy_and_throttling_alarms" {
  command = plan

  assert {
    condition     = aws_cloudwatch_metric_alarm.elasticache_memory_usage["legacy-001"].dimensions["CacheClusterId"] == "legacy-001" && aws_cloudwatch_metric_alarm.elasticache_throttled_commands["integration-prsdb-cache"].dimensions["clusterId"] == "integration-prsdb-cache"
    error_message = "Legacy memory and Serverless throttling alarms must use their respective dimensions."
  }

  assert {
    condition = (aws_cloudwatch_metric_alarm.elasticache_cache_bytes["integration-prsdb-cache"].dimensions["clusterId"] == "integration-prsdb-cache" &&
      aws_cloudwatch_metric_alarm.elasticache_cache_bytes["integration-prsdb-cache"].threshold == 150000000 &&
      aws_cloudwatch_metric_alarm.elasticache_cache_bytes["integration-prsdb-cache"].metric_name == "BytesUsedForCache" &&
      aws_cloudwatch_metric_alarm.elasticache_cache_bytes["integration-prsdb-cache"].statistic == "Maximum" &&
      aws_cloudwatch_metric_alarm.elasticache_cache_bytes["integration-prsdb-cache"].period == 60 &&
      length(aws_cloudwatch_metric_alarm.elasticache_cache_bytes["integration-prsdb-cache"].alarm_actions) == 1
    )
    error_message = "The Serverless cache-size alarm must always use the provisional byte threshold and maximum statistic."
  }

  assert {
    condition = (aws_cloudwatch_metric_alarm.elasticache_ecpu["integration-prsdb-cache"].dimensions["clusterId"] == "integration-prsdb-cache" &&
      aws_cloudwatch_metric_alarm.elasticache_ecpu["integration-prsdb-cache"].threshold == 200000000 &&
      aws_cloudwatch_metric_alarm.elasticache_ecpu["integration-prsdb-cache"].metric_name == "ElastiCacheProcessingUnits" &&
      aws_cloudwatch_metric_alarm.elasticache_ecpu["integration-prsdb-cache"].statistic == "Sum" &&
      aws_cloudwatch_metric_alarm.elasticache_ecpu["integration-prsdb-cache"].period == 3600 &&
      length(aws_cloudwatch_metric_alarm.elasticache_ecpu["integration-prsdb-cache"].alarm_actions) == 1
    )
    error_message = "The Serverless ECPU alarm must use the hourly threshold, sum statistic, and one-hour period."
  }

  assert {
    condition = (aws_cloudwatch_metric_alarm.elasticache_read_size["integration-prsdb-cache"].threshold == 1000000 &&
      aws_cloudwatch_metric_alarm.elasticache_read_size["integration-prsdb-cache"].evaluation_periods == 15 &&
      aws_cloudwatch_metric_alarm.elasticache_read_size["integration-prsdb-cache"].datapoints_to_alarm == 15 &&
      aws_cloudwatch_metric_alarm.elasticache_read_size["integration-prsdb-cache"].treat_missing_data == "notBreaching" &&
      length(aws_cloudwatch_metric_alarm.elasticache_read_size["integration-prsdb-cache"].alarm_actions) == 1
    )
    error_message = "The Serverless read size alarm must fire on a 1 MB average read in each of 15 consecutive minutes."
  }

  assert {
    condition = toset([
      for query in aws_cloudwatch_metric_alarm.elasticache_read_size["integration-prsdb-cache"].metric_query :
      "${query.metric[0].metric_name}:${query.metric[0].dimensions["clusterId"]}" if length(query.metric) > 0
    ]) == toset(["NetworkBytesOut:integration-prsdb-cache", "GetTypeCmds:integration-prsdb-cache"])
    error_message = "The Serverless read size alarm must divide the cache's bytes out by its read commands."
  }
}

run "invalid_usage_alarm_thresholds" {
  command = plan

  variables {
    elasticache_serverless_alarm_thresholds = {
      bytes     = 0
      ecpu_hour = 200000000
    }
  }

  expect_failures = [var.elasticache_serverless_alarm_thresholds]
}

run "missing_usage_alarm_thresholds" {
  command = plan

  variables {
    elasticache_serverless_alarm_thresholds = null
  }

  expect_failures = [var.elasticache_serverless_alarm_thresholds]
}
