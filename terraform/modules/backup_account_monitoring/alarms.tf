locals {
  backups_at_risk_metric_name = "${var.environment_name}-backups-at-risk"
}

resource "aws_cloudwatch_log_metric_filter" "break_glass_user_activity" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-break-glass-user-activity"
  pattern        = <<EOT
    {($.userIdentity.userName = "${var.break_glass_user_name}") ||
     (($.requestParameters.userName = "${var.break_glass_user_name}") && ($.readOnly IS FALSE))}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-break-glass-user-activity"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "break_glass_user_activity" {
  alarm_name          = "${var.environment_name}-break-glass-user-activity"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.break_glass_user_activity.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    The ${var.break_glass_user_name} user signed in or tried to sign in, made an AWS API call, or had its credentials changed in the ${var.environment_name} account.
    It should only be used when Entra ID, and so AWS SSO, is unavailable. Find the events in the ${module.cloudtrail_log_group.name} log group
    and check with the people who hold its credentials that this was expected. If it wasn't, delete its login profile and any access keys, and raise a security incident.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "root_account_usage" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-root-account-usage"
  pattern        = <<EOT
    {($.userIdentity.type = "Root") &&
     ($.userIdentity.invokedBy NOT EXISTS) &&
     ($.eventType != "AwsServiceEvent")}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-root-account-usage"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "root_account_usage" {
  alarm_name          = "${var.environment_name}-root-account-usage"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.root_account_usage.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    The root user of the ${var.environment_name} account was used. Find the events in the ${module.cloudtrail_log_group.name} log group,
    check with the platform team, who manage root access, that this was expected, and raise a security incident if it wasn't.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "assume_role_with_saml" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-assume-role-with-saml"
  pattern        = <<EOT
    {($.eventName = "AssumeRoleWithSAML")}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-assume-role-with-saml"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "assume_role_with_saml" {
  alarm_name          = "${var.environment_name}-assume-role-with-saml"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.assume_role_with_saml.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    Someone signed in to the ${var.environment_name} account through AWS SSO, in the AWS Console or from the command line using AWS Vault.
    If nobody posted in the Production Alarms chat first, find the AssumeRoleWithSAML event in the ${module.cloudtrail_log_group.name} log group to see who it was.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "backup_vault_tampering" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-backup-vault-tampering"
  pattern        = <<EOT
    {($.eventSource = "backup.amazonaws.com") &&
     ($.eventType = "AwsApiCall") &&
     ($.userIdentity.type != "AWSService") &&
     (($.eventName = "DeleteBackupVault") ||
      ($.eventName = "DeleteRecoveryPoint") ||
      ($.eventName = "UpdateRecoveryPointLifecycle") ||
      ($.eventName = "PutBackupVaultAccessPolicy") ||
      ($.eventName = "DeleteBackupVaultAccessPolicy") ||
      ($.eventName = "PutBackupVaultLockConfiguration") ||
      ($.eventName = "DeleteBackupVaultLockConfiguration"))}
  EOT

  metric_transformation {
    name      = local.backups_at_risk_metric_name
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "kms_key_disabled" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-kms-key-disabled"
  pattern        = <<EOT
    {($.eventSource = "kms.amazonaws.com") &&
     (($.eventName = "DisableKey") ||
      ($.eventName = "ScheduleKeyDeletion"))}
  EOT

  metric_transformation {
    name      = local.backups_at_risk_metric_name
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "trail_changed" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-trail-changed"
  pattern        = <<EOT
    {($.eventSource = "cloudtrail.amazonaws.com") &&
     (($.eventName = "StopLogging") ||
      ($.eventName = "DeleteTrail") ||
      ($.eventName = "UpdateTrail") ||
      ($.eventName = "PutEventSelectors") ||
      ($.eventName = "PutInsightSelectors"))}
  EOT

  metric_transformation {
    name      = local.backups_at_risk_metric_name
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "backups_at_risk" {
  alarm_name          = local.backups_at_risk_metric_name
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = local.backups_at_risk_metric_name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    In the ${var.environment_name} account, someone tried to delete a backup vault or recovery point, shorten a recovery point's retention, or change a vault access policy or Vault Lock;
    a KMS key was disabled or scheduled for deletion; or the ${aws_cloudtrail.main.name} trail, which these alarms rely on, was stopped or changed.
    Terraform changes to vault access policies, Vault Locks or the trail also raise this alarm. Otherwise, find the event in the ${module.cloudtrail_log_group.name} log group,
    re-enable the key or cancel its deletion, start the trail logging again, and raise a security incident.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}
