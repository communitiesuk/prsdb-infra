# non-sensitive
# tfsec:ignore:aws-sns-enable-topic-encryption
resource "aws_sns_topic" "alarm_scheduled_tasks_topic" {
  name         = "${var.environment_name}-scheduled-tasks-alarm-topic"
  display_name = "Notifications for scheduled task alarms in ${var.environment_name} environment"
}

resource "aws_sns_topic_subscription" "alarm_email_subscription" {
  topic_arn = aws_sns_topic.alarm_scheduled_tasks_topic.arn
  protocol  = "email"
  endpoint  = var.alarm_email_address
}

resource "aws_sns_topic_subscription" "alarm_rootly_subscription" {
  count                  = nonsensitive(var.rootly_webhook_url == null) ? 0 : 1
  topic_arn              = aws_sns_topic.alarm_scheduled_tasks_topic.arn
  protocol               = "https"
  endpoint               = var.rootly_webhook_url
  endpoint_auto_confirms = true
}

moved {
  from = aws_sns_topic.alarm_scheduled_tasks_dead_letter_topic
  to   = aws_sns_topic.alarm_scheduled_tasks_topic
}