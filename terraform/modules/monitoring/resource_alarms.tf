resource "aws_cloudwatch_metric_alarm" "webapp_at_max_capacity" {
  count               = var.webapp_scaling_max_capacity == null ? 0 : 1
  alarm_name          = "${var.ecs_service_name}-at-max-capacity"
  alarm_description   = "Webapp desired task count has been at maximum for over 10 minutes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = "DesiredTaskCount"
  namespace           = "ECS/ContainerInsights"
  evaluation_periods  = 11
  period              = 60
  threshold           = var.webapp_scaling_max_capacity
  statistic           = "Minimum"
  treat_missing_data  = "missing"

  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.ecs_service_name
  }

  alarm_actions = [aws_sns_topic.non_critical_alarm_sns_topic.arn]
}

resource "aws_cloudwatch_metric_alarm" "webapp_running_below_minimum" {
  count               = var.webapp_scaling_min_capacity == null ? 0 : 1
  alarm_name          = "${var.ecs_service_name}-running-below-minimum"
  alarm_description   = "Webapp running task count has been below the configured minimum for 5 minutes"
  comparison_operator = "LessThanThreshold"
  metric_name         = "RunningTaskCount"
  namespace           = "ECS/ContainerInsights"
  evaluation_periods  = 5
  period              = 60
  threshold           = var.webapp_scaling_min_capacity
  statistic           = "Minimum"
  treat_missing_data  = "breaching"

  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.ecs_service_name
  }

  alarm_actions = [aws_sns_topic.critical_alarm_sns_topic.arn]
}

resource "aws_cloudwatch_metric_alarm" "ecs_cpu_usage" {
  alarm_name          = "${var.ecs_service_name}-cpu-usage"
  alarm_description   = "ECS CPU utilization has been >90% for over a minute"
  comparison_operator = "GreaterThanThreshold"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  evaluation_periods  = 1
  period              = 60
  threshold           = 90
  statistic           = "Average"

  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.ecs_service_name
  }

  alarm_actions = [
    aws_sns_topic.non_critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "ecs_memory_usage" {
  alarm_name          = "${var.ecs_service_name}-memory-usage"
  alarm_description   = "ECS memory usage has been >90% for over a minute"
  comparison_operator = "GreaterThanThreshold"
  metric_name         = "MemoryUtilization"
  namespace           = "AWS/ECS"
  evaluation_periods  = 1
  period              = 60
  threshold           = 90
  statistic           = "Average"

  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.ecs_service_name
  }

  alarm_actions = [
    aws_sns_topic.non_critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "ecs_task_start_failure" {
  alarm_name          = "${var.ecs_service_name}-ecs-task-start-failure"
  alarm_description   = "An ECS task has failed to start and reach a healthy state"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.ecs_task_start_failure.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_actions = [
    aws_sns_topic.non_critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "rds_cpu_usage" {
  alarm_name          = "${var.database_identifier}-cpu-usage"
  alarm_description   = "RDS Database CPU utilization has been >90% for over a minute"
  comparison_operator = "GreaterThanThreshold"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  evaluation_periods  = 1
  period              = 60
  threshold           = 90
  statistic           = "Average"

  dimensions = {
    DBInstanceIdentifier = var.database_identifier
  }

  alarm_actions = [
    aws_sns_topic.non_critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "rds_storage" {
  alarm_name          = "${var.database_identifier}-storage"
  alarm_description   = "RDS Database free storage has been below 10% of the initial allocation for over a minute"
  comparison_operator = "LessThanThreshold"
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  evaluation_periods  = 1
  period              = 60
  threshold           = var.database_allocated_storage * 0.1 * 1024 * 1024 * 1024
  statistic           = "Minimum"

  dimensions = {
    DBInstanceIdentifier = var.database_identifier
  }

  alarm_actions = [
    aws_sns_topic.non_critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "rds_connections" {
  alarm_name          = "${var.database_identifier}-connections"
  alarm_description   = "RDS Database connections have been >80% of max_connections (${var.database_estimated_max_connections}) for 5 minutes"
  comparison_operator = "GreaterThanThreshold"
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  evaluation_periods  = 5
  period              = 60
  threshold           = floor(var.database_estimated_max_connections * 0.8)
  statistic           = "Average"

  dimensions = {
    DBInstanceIdentifier = var.database_identifier
  }

  alarm_actions = [
    aws_sns_topic.critical_alarm_sns_topic.arn,
  ]
  ok_actions = [
    aws_sns_topic.critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "elasticache_cpu_usage" {
  for_each = var.elasticache_cluster_ids

  alarm_name          = "${each.value}-cpu-usage"
  alarm_description   = "ElastiCache CPU utilization has been >90% for over a minute"
  comparison_operator = "GreaterThanThreshold"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ElastiCache"
  evaluation_periods  = 1
  period              = 60
  threshold           = 90
  statistic           = "Average"

  dimensions = {
    CacheClusterId = each.value
  }

  alarm_actions = [
    aws_sns_topic.non_critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "elasticache_memory_usage" {
  for_each = var.elasticache_cluster_ids

  alarm_name          = "${each.value}-memory-usage"
  alarm_description   = "ElastiCache memory usage has been >90% for over a minute"
  comparison_operator = "GreaterThanThreshold"
  metric_name         = "DatabaseMemoryUsagePercentage"
  namespace           = "AWS/ElastiCache"
  evaluation_periods  = 1
  period              = 60
  threshold           = 90
  statistic           = "Average"

  dimensions = {
    CacheClusterId = each.value
  }

  alarm_actions = [
    aws_sns_topic.non_critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "elasticache_throttled_commands" {
  for_each = var.elasticache_serverless_cache_names

  alarm_name          = "${each.value}-throttled-commands"
  alarm_description   = "ElastiCache Serverless has throttled one or more commands in a minute"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = "ThrottledCmds"
  namespace           = "AWS/ElastiCache"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  dimensions = {
    clusterId = each.value
  }

  alarm_actions = [
    aws_sns_topic.non_critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "elasticache_cache_bytes" {
  for_each = var.elasticache_serverless_cache_names

  alarm_name          = "${each.value}-cache-bytes"
  alarm_description   = "ElastiCache Serverless data storage exceeds the configured threshold"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = "BytesUsedForCache"
  namespace           = "AWS/ElastiCache"
  evaluation_periods  = 1
  period              = 60
  threshold           = var.elasticache_serverless_alarm_thresholds.bytes
  statistic           = "Maximum"
  treat_missing_data  = "notBreaching"
  dimensions          = { clusterId = each.value }
  alarm_actions       = [aws_sns_topic.non_critical_alarm_sns_topic.arn]
}

resource "aws_cloudwatch_metric_alarm" "elasticache_ecpu" {
  for_each = var.elasticache_serverless_cache_names

  alarm_name          = "${each.value}-ecpu"
  alarm_description   = "ElastiCache Serverless ECPU consumption exceeds the configured per-minute threshold"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = "ElastiCacheProcessingUnits"
  namespace           = "AWS/ElastiCache"
  evaluation_periods  = 1
  period              = 60
  threshold           = var.elasticache_serverless_alarm_thresholds.ecpu_minute
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"
  dimensions          = { clusterId = each.value }
  alarm_actions       = [aws_sns_topic.non_critical_alarm_sns_topic.arn]
}

resource "aws_cloudwatch_metric_alarm" "alb_5xx_errors" {
  alarm_name          = "${var.alb_name}-5xx-errors"
  alarm_description   = "There have been >100 5xx responses at the ALB in a minute"
  comparison_operator = "GreaterThanThreshold"
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  evaluation_periods  = 1
  period              = 60
  threshold           = 100
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
  }

  alarm_actions = [
    aws_sns_topic.non_critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "alb_4xx_errors" {
  alarm_name          = "${var.alb_name}-4xx-errors"
  alarm_description   = "There have been >500 4xx responses at the ALB in 5 minutes"
  comparison_operator = "GreaterThanThreshold"
  metric_name         = "HTTPCode_Target_4XX_Count"
  namespace           = "AWS/ApplicationELB"
  evaluation_periods  = 1
  period              = 300
  threshold           = 500
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
  }

  alarm_actions = [
    aws_sns_topic.non_critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "alb_no_healthy_hosts" {
  alarm_name          = "${var.alb_name}-no-healthy-hosts"
  alarm_description   = "There have been no healthy ALB hosts for over a minute"
  comparison_operator = "LessThanThreshold"
  metric_name         = "HealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Minimum"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
    TargetGroup  = var.alb_target_group_arn_suffix
  }

  alarm_actions = [
    aws_sns_topic.critical_alarm_sns_topic.arn,
  ]
}

resource "aws_cloudwatch_metric_alarm" "ecs_task_failed_elb_health_checks" {
  alarm_name          = "${var.ecs_service_name}-ecs-task-failed-elb-health-checks"
  alarm_description   = "ECS has stopped a task because it failed ELB health checks"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.ecs_task_failed_elb_health_checks.name
  namespace           = "LogMetrics"
  evaluation_periods  = 60
  period              = 60
  datapoints_to_alarm = 1
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_actions = [
    aws_sns_topic.critical_alarm_sns_topic.arn,
  ]
}
