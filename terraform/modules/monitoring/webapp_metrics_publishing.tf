# Allows the webapp ECS task role to publish JVM/process metrics to CloudWatch
# via Micrometer and read metrics for the System Operator dashboards.
# Only GetDashboard supports resource-level permissions, so a wildcard is required elsewhere.
# See https://docs.aws.amazon.com/service-authorization/latest/reference/list_amazoncloudwatch.html
# tfsec:ignore:aws-iam-no-policy-wildcards
data "aws_iam_policy_document" "webapp_publish_cloudwatch_metrics" {
  statement {
    actions   = ["cloudwatch:PutMetricData", "cloudwatch:GetMetricStatistics", "cloudwatch:GetMetricWidgetImage"]
    resources = ["*"]
    effect    = "Allow"
  }

  statement {
    actions   = ["cloudwatch:GetDashboard"]
    resources = [aws_cloudwatch_dashboard.system_health_overview.dashboard_arn]
    effect    = "Allow"
  }
}

resource "aws_iam_policy" "webapp_publish_cloudwatch_metrics" {
  name   = "${var.environment_name}-webapp-publish-cloudwatch-metrics"
  policy = data.aws_iam_policy_document.webapp_publish_cloudwatch_metrics.json
}

resource "aws_iam_role_policy_attachment" "webapp_publish_cloudwatch_metrics" {
  role       = var.webapp_ecs_task_role_name
  policy_arn = aws_iam_policy.webapp_publish_cloudwatch_metrics.arn
}
