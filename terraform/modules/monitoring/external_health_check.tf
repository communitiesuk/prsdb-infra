# Route 53 health check metrics are only published in us-east-1, so this alarm lives there and notifies the us-east-1
# critical alarm topic.
resource "aws_cloudwatch_metric_alarm" "external_health_check" {
  count    = var.external_health_check == null ? 0 : 1
  provider = aws.us-east-1

  alarm_name          = "${var.environment_name}-external-health-check"
  alarm_description   = <<-EOT
    The public URL has failed the Route 53 health check, which goes through CloudFront, the URL rewriter and the WAF,
    for 3 consecutive minutes.
    Runbook: ${local.ooh_runbooks.r1_external_health_check}
  EOT
  namespace           = "AWS/Route53"
  metric_name         = "HealthCheckStatus"
  dimensions          = { HealthCheckId = var.external_health_check.id }
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 3
  datapoints_to_alarm = 3
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  treat_missing_data  = "breaching"

  alarm_actions = [aws_sns_topic.us_east_1_critical_alarm_sns_topic[0].arn]
  ok_actions    = [aws_sns_topic.us_east_1_critical_alarm_sns_topic[0].arn]
}
