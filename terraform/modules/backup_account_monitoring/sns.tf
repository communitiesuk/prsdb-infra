locals {
  critical_alarm_actions     = [aws_sns_topic.critical_alarm_sns_topic.arn]
  non_critical_alarm_actions = [aws_sns_topic.non_critical_alarm_sns_topic.arn]
}

# non-sensitive
# tfsec:ignore:aws-sns-enable-topic-encryption
resource "aws_sns_topic" "critical_alarm_sns_topic" {
  name         = "${var.environment_name}-critical-alarm-sns-topic"
  display_name = "Notifications for critical cloudwatch alarms in ${var.environment_name} environment"
}

resource "aws_sns_topic_subscription" "critical_alarm_email_subscription" {
  count     = nonsensitive(var.critical_alarm_email_address == null) ? 0 : 1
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
  count     = nonsensitive(var.non_critical_alarm_email_address == null) ? 0 : 1
  topic_arn = aws_sns_topic.non_critical_alarm_sns_topic.arn
  protocol  = "email"
  endpoint  = var.non_critical_alarm_email_address
}

resource "aws_sns_topic_policy" "cloudwatch_to_critical_alarm_sns" {
  arn    = aws_sns_topic.critical_alarm_sns_topic.arn
  policy = data.aws_iam_policy_document.cloudwatch_to_critical_sns_policy_document.json
}

resource "aws_sns_topic_policy" "cloudwatch_to_non_critical_alarm_sns" {
  arn    = aws_sns_topic.non_critical_alarm_sns_topic.arn
  policy = data.aws_iam_policy_document.cloudwatch_to_non_critical_sns_policy_document.json
}

data "aws_iam_policy_document" "cloudwatch_to_critical_sns_policy_document" {
  statement {
    sid       = "AllowCloudWatchPublish"
    effect    = "Allow"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.critical_alarm_sns_topic.arn]

    principals {
      type        = "Service"
      identifiers = ["cloudwatch.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.critical_alarm_sns_topic.arn]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

data "aws_iam_policy_document" "cloudwatch_to_non_critical_sns_policy_document" {
  statement {
    sid       = "AllowCloudWatchPublish"
    effect    = "Allow"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.non_critical_alarm_sns_topic.arn]

    principals {
      type        = "Service"
      identifiers = ["cloudwatch.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.non_critical_alarm_sns_topic.arn]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}
