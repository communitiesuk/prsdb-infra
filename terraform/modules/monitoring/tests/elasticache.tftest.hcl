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
  database_allocated_storage         = 20
  backup_replication_kms_key_arn     = "arn:aws:kms:eu-west-1:123456789012:key/12345678-1234-1234-1234-123456789012"
  elasticache_cluster_ids            = ["legacy-001"]
  elasticache_serverless_cache_names = ["integration-prsdb-cache"]
  alb_name                           = "integration"
  alb_arn_suffix                     = "app/integration/1234567890123456"
  alb_target_group_arn_suffix        = "targetgroup/integration/1234567890123456"
  webapp_ecs_task_role_name          = "integration-webapp"
  backup_vault_kms_key_arns          = []
  backup_role_arn                    = ""
  backed_up_s3_bucket_names          = []
}

run "legacy_and_throttling_alarms" {
  command = plan

  assert {
    condition     = aws_cloudwatch_metric_alarm.elasticache_memory_usage["legacy-001"].dimensions["CacheClusterId"] == "legacy-001" && aws_cloudwatch_metric_alarm.elasticache_throttled_commands["integration-prsdb-cache"].dimensions["clusterId"] == "integration-prsdb-cache"
    error_message = "Legacy memory and Serverless throttling alarms must use their respective dimensions."
  }

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.elasticache_cache_bytes) == 0 && length(aws_cloudwatch_metric_alarm.elasticache_ecpu) == 0
    error_message = "Unagreed usage thresholds must not produce guessed alarms."
  }
}

run "configured_usage_alarms" {
  command = plan

  variables {
    elasticache_serverless_alarm_thresholds = {
      bytes       = 8000000000
      ecpu_minute = 480000
    }
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.elasticache_cache_bytes["integration-prsdb-cache"].metric_name == "BytesUsedForCache" && aws_cloudwatch_metric_alarm.elasticache_cache_bytes["integration-prsdb-cache"].threshold == 8000000000 && aws_cloudwatch_metric_alarm.elasticache_cache_bytes["integration-prsdb-cache"].statistic == "Maximum"
    error_message = "The cache-size alarm must use the configured byte threshold and maximum statistic."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.elasticache_ecpu["integration-prsdb-cache"].metric_name == "ElastiCacheProcessingUnits" && aws_cloudwatch_metric_alarm.elasticache_ecpu["integration-prsdb-cache"].threshold == 480000 && aws_cloudwatch_metric_alarm.elasticache_ecpu["integration-prsdb-cache"].statistic == "Sum" && aws_cloudwatch_metric_alarm.elasticache_ecpu["integration-prsdb-cache"].period == 60
    error_message = "The ECPU alarm must use the configured per-minute threshold and sum statistic."
  }
}
