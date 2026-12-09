locals {
  # GuardDuty raises this high severity finding when Malware Protection for S3 finds an infected upload in the quarantine bucket:
  # https://docs.aws.amazon.com/guardduty/latest/ug/gdu-malware-protection-s3-finding-types.html
  # The webapp already handles infected uploads, so these findings raise the non-critical alarm instead of the critical one.
  guardduty_uploaded_malware_finding_type = "Object:S3/MaliciousFile"
}

resource "aws_cloudwatch_event_rule" "guardduty_findings" {
  name        = "${var.environment_name}-guardduty-findings"
  description = "Capture GuardDuty findings with a severity of 4 or more (medium, high, critical and attack sequences)"

  event_pattern = jsonencode({
    source      = ["aws.guardduty"]
    detail-type = ["GuardDuty Finding"]
    detail = {
      severity = [{ numeric = [">=", 4] }]
    }
  })
}

module "guardduty_findings_log_group" {
  source = "../encrypted_log_group"

  log_group_name     = "${var.environment_name}-guardduty-findings"
  log_retention_days = var.cloudwatch_log_expiration_days
}

data "aws_iam_policy_document" "guardduty_findings_log_policy" {
  statement {
    effect  = "Allow"
    actions = ["logs:CreateLogStream"]

    resources = [
      "${module.guardduty_findings_log_group.log_group_arn}:*"
    ]

    principals {
      type = "Service"
      identifiers = [
        "events.amazonaws.com",
        "delivery.logs.amazonaws.com"
      ]
    }
  }

  statement {
    effect  = "Allow"
    actions = ["logs:PutLogEvents"]

    resources = [
      "${module.guardduty_findings_log_group.log_group_arn}:*:*"
    ]

    principals {
      type = "Service"
      identifiers = [
        "events.amazonaws.com",
        "delivery.logs.amazonaws.com"
      ]
    }

    condition {
      test     = "ArnEquals"
      values   = [aws_cloudwatch_event_rule.guardduty_findings.arn]
      variable = "aws:SourceArn"
    }
  }
}

resource "aws_cloudwatch_log_resource_policy" "guardduty_findings_log_policy" {
  policy_document = data.aws_iam_policy_document.guardduty_findings_log_policy.json
  policy_name     = "${var.environment_name}-guardduty-findings-log-policy"
}

resource "aws_cloudwatch_event_target" "guardduty_findings_to_logs" {
  rule = aws_cloudwatch_event_rule.guardduty_findings.name
  arn  = module.guardduty_findings_log_group.log_group_arn
}

resource "aws_cloudwatch_log_metric_filter" "guardduty_high_severity" {
  log_group_name = module.guardduty_findings_log_group.name
  name           = "${var.environment_name}-guardduty-high-severity"
  pattern        = "{ $.detail.severity >= 7 && $.detail.type != \"${local.guardduty_uploaded_malware_finding_type}\" }"

  metric_transformation {
    name      = "${var.environment_name}-guardduty-high-severity"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "guardduty_high_severity" {
  alarm_name          = "${var.environment_name}-guardduty-high-severity"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.guardduty_high_severity.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    GuardDuty reported a high or critical severity finding, or an attack sequence, so there may be an active threat in the ${var.environment_name} account.
    Find the event in the ${module.guardduty_findings_log_group.name} log group, review the finding in the GuardDuty console in eu-west-2,
    and raise it with the platform team, who administer GuardDuty and can add a suppression rule for the finding once it is resolved.
  EOT
  alarm_actions     = [aws_sns_topic.critical_alarm_sns_topic.arn]
  ok_actions        = [aws_sns_topic.critical_alarm_sns_topic.arn]
}

resource "aws_cloudwatch_log_metric_filter" "guardduty_medium_severity" {
  log_group_name = module.guardduty_findings_log_group.name
  name           = "${var.environment_name}-guardduty-medium-severity"
  pattern        = "{ $.detail.severity >= 4 && ($.detail.severity < 7 || $.detail.type = \"${local.guardduty_uploaded_malware_finding_type}\") }"

  metric_transformation {
    name      = "${var.environment_name}-guardduty-medium-severity"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "guardduty_medium_severity" {
  alarm_name          = "${var.environment_name}-guardduty-medium-severity"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.guardduty_medium_severity.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    GuardDuty reported a medium severity finding, or an ${local.guardduty_uploaded_malware_finding_type} finding for an infected upload caught in the quarantine bucket, in the ${var.environment_name} account.
    Find the event in the ${module.guardduty_findings_log_group.name} log group and review the finding in the GuardDuty console in eu-west-2.
    The webapp already handles infected uploads, so ${local.guardduty_uploaded_malware_finding_type} findings usually need no action unless they become frequent.
    Raise other findings with the platform team if they need action.
  EOT
  alarm_actions     = [aws_sns_topic.non_critical_alarm_sns_topic.arn]
  ok_actions        = [aws_sns_topic.non_critical_alarm_sns_topic.arn]
}
