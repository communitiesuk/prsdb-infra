output "non_critical_alarm_sns_topic_arn" {
  value       = aws_sns_topic.non_critical_alarm_sns_topic.arn
  description = "ARN of the SNS topic for non-critical CloudWatch alarms"
}

output "critical_alarm_sns_topic_arn" {
  value       = aws_sns_topic.critical_alarm_sns_topic.arn
  description = "ARN of the SNS topic for critical CloudWatch alarms"
}

output "us_east_1_critical_alarm_sns_topic_arn" {
  value       = var.create_us_east_1_alarm_topics ? aws_sns_topic.us_east_1_critical_alarm_sns_topic[0].arn : null
  description = "ARN of the SNS topic for critical CloudWatch alarms in us-east-1, or null when it is not created"
}

output "us_east_1_non_critical_alarm_sns_topic_arn" {
  value       = var.create_us_east_1_alarm_topics ? aws_sns_topic.us_east_1_non_critical_alarm_sns_topic[0].arn : null
  description = "ARN of the SNS topic for non-critical CloudWatch alarms in us-east-1, or null when it is not created"
}
