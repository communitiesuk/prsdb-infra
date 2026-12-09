# non-sensitive
# tfsec:ignore:aws-sns-enable-topic-encryption
resource "aws_sns_topic" "critical_alarm_sns_topic" {
  name         = "${var.environment_name}-critical-alarm-sns-topic"
  display_name = "Notifications for critical cloudwatch alarms in ${var.environment_name} environment"
}

resource "aws_sns_topic_subscription" "critical_alarm_email_subscription" {
  topic_arn = aws_sns_topic.critical_alarm_sns_topic.arn
  protocol  = "email"
  endpoint  = var.critical_alarm_email_address
}

resource "aws_sns_topic_subscription" "critical_alarm_rootly_subscription" {
  count                  = nonsensitive(var.rootly_webhook_url == null) ? 0 : 1
  topic_arn              = aws_sns_topic.critical_alarm_sns_topic.arn
  protocol               = "https"
  endpoint               = var.rootly_webhook_url
  endpoint_auto_confirms = true
}

# non-sensitive
# tfsec:ignore:aws-sns-enable-topic-encryption
resource "aws_sns_topic" "non_critical_alarm_sns_topic" {
  name         = "${var.environment_name}-non-critical-alarm-sns-topic"
  display_name = "Notifications for non-critical cloudwatch alarms in ${var.environment_name} environment"
}

resource "aws_sns_topic_subscription" "non_critical_alarm_email_subscription" {
  topic_arn = aws_sns_topic.non_critical_alarm_sns_topic.arn
  protocol  = "email"
  endpoint  = var.non_critical_alarm_email_address
}

resource "aws_sns_topic_subscription" "non_critical_alarm_rootly_subscription" {
  count                  = nonsensitive(var.rootly_webhook_url == null) ? 0 : 1
  topic_arn              = aws_sns_topic.non_critical_alarm_sns_topic.arn
  protocol               = "https"
  endpoint               = var.rootly_webhook_url
  endpoint_auto_confirms = true
}

# CloudWatch alarms can only notify SNS topics in their own region, so alarms on metrics only published in us-east-1
# (such as Route 53 health checks, and CloudFront and Shield metrics) need their own topics there.
# non-sensitive
# tfsec:ignore:aws-sns-enable-topic-encryption
resource "aws_sns_topic" "us_east_1_critical_alarm_sns_topic" {
  count    = var.create_us_east_1_alarm_topics ? 1 : 0
  provider = aws.us-east-1

  name         = "${var.environment_name}-critical-alarm-sns-topic-us-east-1"
  display_name = "Notifications for critical us-east-1 cloudwatch alarms in ${var.environment_name} environment"
}

resource "aws_sns_topic_subscription" "us_east_1_critical_alarm_email_subscription" {
  count    = var.create_us_east_1_alarm_topics ? 1 : 0
  provider = aws.us-east-1

  topic_arn = aws_sns_topic.us_east_1_critical_alarm_sns_topic[0].arn
  protocol  = "email"
  endpoint  = var.critical_alarm_email_address
}

resource "aws_sns_topic_subscription" "us_east_1_critical_alarm_rootly_subscription" {
  count    = var.create_us_east_1_alarm_topics && !nonsensitive(var.rootly_webhook_url == null) ? 1 : 0
  provider = aws.us-east-1

  topic_arn              = aws_sns_topic.us_east_1_critical_alarm_sns_topic[0].arn
  protocol               = "https"
  endpoint               = var.rootly_webhook_url
  endpoint_auto_confirms = true
}

# non-sensitive
# tfsec:ignore:aws-sns-enable-topic-encryption
resource "aws_sns_topic" "us_east_1_non_critical_alarm_sns_topic" {
  count    = var.create_us_east_1_alarm_topics ? 1 : 0
  provider = aws.us-east-1

  name         = "${var.environment_name}-non-critical-alarm-sns-topic-us-east-1"
  display_name = "Notifications for non-critical us-east-1 cloudwatch alarms in ${var.environment_name} environment"
}

resource "aws_sns_topic_subscription" "us_east_1_non_critical_alarm_email_subscription" {
  count    = var.create_us_east_1_alarm_topics ? 1 : 0
  provider = aws.us-east-1

  topic_arn = aws_sns_topic.us_east_1_non_critical_alarm_sns_topic[0].arn
  protocol  = "email"
  endpoint  = var.non_critical_alarm_email_address
}

resource "aws_sns_topic_subscription" "us_east_1_non_critical_alarm_rootly_subscription" {
  count    = var.create_us_east_1_alarm_topics && !nonsensitive(var.rootly_webhook_url == null) ? 1 : 0
  provider = aws.us-east-1

  topic_arn              = aws_sns_topic.us_east_1_non_critical_alarm_sns_topic[0].arn
  protocol               = "https"
  endpoint               = var.rootly_webhook_url
  endpoint_auto_confirms = true
}

moved {
  from = aws_sns_topic.alarm_sns_topic
  to   = aws_sns_topic.critical_alarm_sns_topic
}

moved {
  from = aws_sns_topic_subscription.alarm_email_subscription
  to   = aws_sns_topic_subscription.critical_alarm_email_subscription
}