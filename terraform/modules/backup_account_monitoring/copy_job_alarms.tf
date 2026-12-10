resource "aws_cloudwatch_event_rule" "copy_job_failure" {
  name        = "${var.environment_name}-copy-job-failure"
  description = "Capture AWS Backup copy jobs in this account, such as copies back for a restore, that failed or partially failed"

  event_pattern = jsonencode({
    source      = ["aws.backup"]
    detail-type = ["Copy Job State Change"]
    detail = {
      state = ["FAILED", "PARTIAL"]
    }
  })
}

module "copy_job_failure_log_group" {
  source = "../encrypted_log_group"

  log_group_name     = "${var.environment_name}-copy-job-failure"
  log_retention_days = 30
}

data "aws_iam_policy_document" "copy_job_failure_log_policy" {
  statement {
    effect  = "Allow"
    actions = ["logs:CreateLogStream"]

    resources = [
      "${module.copy_job_failure_log_group.log_group_arn}:*"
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
      "${module.copy_job_failure_log_group.log_group_arn}:*:*"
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
      values   = [aws_cloudwatch_event_rule.copy_job_failure.arn]
      variable = "aws:SourceArn"
    }
  }
}

resource "aws_cloudwatch_log_resource_policy" "copy_job_failure_log_policy" {
  policy_document = data.aws_iam_policy_document.copy_job_failure_log_policy.json
  policy_name     = "${var.environment_name}-copy-job-failure-log-policy"
}

resource "aws_cloudwatch_event_target" "copy_job_failure_to_logs" {
  rule = aws_cloudwatch_event_rule.copy_job_failure.name
  arn  = module.copy_job_failure_log_group.log_group_arn
}

resource "aws_cloudwatch_log_metric_filter" "copy_job_failure" {
  log_group_name = module.copy_job_failure_log_group.name
  name           = "${var.environment_name}-copy-job-failure"
  pattern        = "{ $.source = \"aws.backup\" }"

  metric_transformation {
    name      = "${var.environment_name}-copy-job-failure"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "copy_job_failure" {
  alarm_name          = "${var.environment_name}-copy-job-failure"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.copy_job_failure.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    An AWS Backup copy job in the ${var.environment_name} account failed or partially failed, so a copy back to NFT or production for a restore may be incomplete.
    Find the event in the ${module.copy_job_failure_log_group.name} log group and the job under Jobs in the AWS Backup console, fix the cause, then copy the recovery point again.
  EOT
  alarm_actions     = local.non_critical_alarm_actions
  ok_actions        = local.non_critical_alarm_actions
}
