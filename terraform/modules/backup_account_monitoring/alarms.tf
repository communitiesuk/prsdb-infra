locals {
  backups_at_risk_metric_name = "${var.environment_name}-backups-at-risk"
  session_issuer_arn          = "$.userIdentity.sessionContext.sessionIssuer.arn"
  account_role_arn_prefix     = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role"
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

resource "aws_cloudwatch_log_metric_filter" "trail_changed" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-trail-changed"
  pattern        = <<EOT
    {($.eventSource = "cloudtrail.amazonaws.com") &&
     (($.eventName = "PutEventSelectors") ||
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
    In the ${var.environment_name} account, someone tried to delete a backup vault or recovery point, shorten a recovery point's retention, or change a vault access policy or Vault Lock,
    or changed which events the ${aws_cloudtrail.main.name} trail, which these alarms rely on, logs.
    Terraform changes to vault access policies, Vault Locks or the trail's event selectors also raise this alarm. Otherwise, find the event in the ${module.cloudtrail_log_group.name} log group,
    put the trail's event selectors back to logging all management events, and raise a security incident.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "kms_key_disabled" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-kms-key-disabled"
  pattern        = <<EOT
    {($.eventSource = kms.amazonaws.com) &&
     (($.eventName = DisableKey) ||
      ($.eventName = ScheduleKeyDeletion))}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-kms-key-disabled"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "kms_key_disabled" {
  alarm_name          = "${var.environment_name}-kms-key-disabled"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.kms_key_disabled.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    A KMS key in the ${var.environment_name} account was disabled or scheduled for deletion. Without the backup vault keys, their recovery points can't be restored,
    and without the trail and log group keys, these alarms stop working. Find the event in the ${module.cloudtrail_log_group.name} log group,
    re-enable the key or cancel its deletion, and raise a security incident if it wasn't expected.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "cloudtrail_config_changes" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-cloudtrail-config-changes"
  pattern        = <<EOT
    {($.eventName = CreateTrail) ||
     ($.eventName = UpdateTrail) ||
     ($.eventName = DeleteTrail) ||
     ($.eventName = StartLogging) ||
     ($.eventName = StopLogging)}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-cloudtrail-config-changes"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "cloudtrail_config_changes" {
  alarm_name          = "${var.environment_name}-cloudtrail-config-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.cloudtrail_config_changes.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    A CloudTrail trail in the ${var.environment_name} account was created, changed, deleted, started or stopped. If it was the ${aws_cloudtrail.main.name} trail and Terraform didn't change it,
    these alarms may have stopped working: find the event in the ${module.cloudtrail_log_group.name} log group, start the trail logging again, and raise a security incident.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "unauthorized_api_calls" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-unauthorized-api-calls"
  pattern        = <<EOT
    {(($.errorCode = UnauthorizedOperation) ||
      ($.errorCode = AccessDenied)) &&
     ((${local.session_issuer_arn} NOT EXISTS) ||
      ((${local.session_issuer_arn} != "${local.account_role_arn_prefix}/WizAccess-Role") &&
       (${local.session_issuer_arn} != "${local.account_role_arn_prefix}/aws-reserved/sso.amazonaws.com/*")))}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-unauthorized-api-calls"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "unauthorized_api_calls" {
  alarm_name          = "${var.environment_name}-unauthorized-api-calls"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.unauthorized_api_calls.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 3
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    There have been 3 or more unauthorized AWS API calls in a minute in the ${var.environment_name} account, other than by Wiz's scanner or AWS SSO users.
    Find the events in the ${module.cloudtrail_log_group.name} log group to see who made them, and raise a security incident if they weren't expected.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "iam_policy_changes" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-iam-policy-changes"
  pattern        = <<EOT
    {($.eventName = DeleteGroupPolicy) ||
     ($.eventName = DeleteRolePolicy) ||
     ($.eventName = DeleteUserPolicy) ||
     ($.eventName = PutGroupPolicy) ||
     ($.eventName = PutRolePolicy) ||
     ($.eventName = PutUserPolicy) ||
     ($.eventName = CreatePolicy) ||
     ($.eventName = DeletePolicy) ||
     ($.eventName = CreatePolicyVersion) ||
     ($.eventName = DeletePolicyVersion) ||
     ($.eventName = AttachRolePolicy) ||
     ($.eventName = DetachRolePolicy) ||
     ($.eventName = AttachUserPolicy) ||
     ($.eventName = DetachUserPolicy) ||
     ($.eventName = AttachGroupPolicy) ||
     ($.eventName = DetachGroupPolicy)}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-iam-policy-changes"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "iam_policy_changes" {
  alarm_name          = "${var.environment_name}-iam-policy-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.iam_policy_changes.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    An IAM policy was created, changed, attached, detached or deleted in the ${var.environment_name} account. Terraform changes to IAM policies, such as the break-glass group's copy of the developer_role policy, also raise this alarm.
    Otherwise, find the event in the ${module.cloudtrail_log_group.name} log group, undo the change, and raise a security incident.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "organization_changes" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-organization-changes"
  pattern        = <<EOT
    {($.eventSource = organizations.amazonaws.com) &&
     (($.eventName = AcceptHandshake) ||
      ($.eventName = AttachPolicy) ||
      ($.eventName = CreateAccount) ||
      ($.eventName = CreateOrganizationalUnit) ||
      ($.eventName = CreatePolicy) ||
      ($.eventName = DeclineHandshake) ||
      ($.eventName = DeleteOrganization) ||
      ($.eventName = DeleteOrganizationalUnit) ||
      ($.eventName = DeletePolicy) ||
      ($.eventName = DetachPolicy) ||
      ($.eventName = DisablePolicyType) ||
      ($.eventName = EnablePolicyType) ||
      ($.eventName = InviteAccountToOrganization) ||
      ($.eventName = LeaveOrganization) ||
      ($.eventName = MoveAccount) ||
      ($.eventName = RemoveAccountFromOrganization) ||
      ($.eventName = UpdatePolicy) ||
      ($.eventName = UpdateOrganizationalUnit))}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-organization-changes"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "organization_changes" {
  alarm_name          = "${var.environment_name}-organization-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.organization_changes.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    Someone in the ${var.environment_name} account changed the AWS organisation, for example by trying to leave it. Find the event in the ${module.cloudtrail_log_group.name} log group,
    check with the platform team, who manage the organisation, that it was expected, and raise a security incident if it wasn't.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "s3_bucket_policy_changes" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-s3-bucket-policy-changes"
  pattern        = <<EOT
    {($.eventSource = s3.amazonaws.com) &&
     (($.eventName = PutBucketAcl) ||
      ($.eventName = PutBucketPolicy) ||
      ($.eventName = PutBucketCors) ||
      ($.eventName = PutBucketLifecycle) ||
      ($.eventName = PutBucketReplication) ||
      ($.eventName = DeleteBucketPolicy) ||
      ($.eventName = DeleteBucketCors) ||
      ($.eventName = DeleteBucketLifecycle) ||
      ($.eventName = DeleteBucketReplication))}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-s3-bucket-policy-changes"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "s3_bucket_policy_changes" {
  alarm_name          = "${var.environment_name}-s3-bucket-policy-changes"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.s3_bucket_policy_changes.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    An S3 bucket's policy, ACL, CORS, lifecycle or replication settings were changed in the ${var.environment_name} account. Terraform changes to the trail's buckets also raise this alarm.
    Otherwise, find the event in the ${module.cloudtrail_log_group.name} log group, undo the change, and raise a security incident.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "console_signin_failures" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-console-signin-failures"
  pattern        = <<EOT
    {($.eventName = ConsoleLogin) &&
     ($.errorMessage = "Failed authentication")}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-console-signin-failures"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "console_signin_failures" {
  alarm_name          = "${var.environment_name}-console-signin-failures"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.console_signin_failures.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    Someone failed to sign in to the ${var.environment_name} account's console as the break-glass user or the root user. Find the event in the ${module.cloudtrail_log_group.name} log group,
    check with the people who hold the credentials that it was them, and raise a security incident if it wasn't.
  EOT
  alarm_actions     = local.critical_alarm_actions
  ok_actions        = local.critical_alarm_actions
}

resource "aws_cloudwatch_log_metric_filter" "console_signin_without_mfa" {
  log_group_name = module.cloudtrail_log_group.name
  name           = "${var.environment_name}-console-signin-without-mfa"
  pattern        = <<EOT
    {($.eventName = ConsoleLogin) &&
     ($.additionalEventData.MFAUsed != Yes)}
  EOT

  metric_transformation {
    name      = "${var.environment_name}-console-signin-without-mfa"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "console_signin_without_mfa" {
  alarm_name          = "${var.environment_name}-console-signin-without-mfa"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  metric_name         = aws_cloudwatch_log_metric_filter.console_signin_without_mfa.name
  namespace           = "LogMetrics"
  evaluation_periods  = 1
  period              = 60
  threshold           = 1
  statistic           = "Sum"
  treat_missing_data  = "notBreaching"

  alarm_description = <<-EOT
    Someone signed in to the ${var.environment_name} account's console without MFA. AWS records every AWS SSO console sign-in this way, as the MFA happens in Entra ID,
    and those also raise the ${var.environment_name}-assume-role-with-saml alarm. Otherwise, find the event in the ${module.cloudtrail_log_group.name} log group,
    and if it was the break-glass or root user, check it was expected and set up its MFA device.
  EOT
  alarm_actions     = local.non_critical_alarm_actions
  ok_actions        = local.non_critical_alarm_actions
}
