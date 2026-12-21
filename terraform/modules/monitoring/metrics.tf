locals {
  session_issuer_arn      = "$.userIdentity.sessionContext.sessionIssuer.arn"
  account_role_arn_prefix = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role"
  # A != test never matches a missing field, so root and IAM user events (which have no session issuer) are kept
  # explicitly with NOT EXISTS
  not_terraform_admin_role = "((${local.session_issuer_arn} NOT EXISTS) || (${local.session_issuer_arn} != \"${local.account_role_arn_prefix}/github-actions-terraform-admin\"))"
}

resource "aws_cloudwatch_log_metric_filter" "assume_role_with_saml" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "assume-role-with-saml-${var.environment_name}"
  pattern        = <<EOT
    {($.eventName = "AssumeRoleWithSAML")}
  EOT

  metric_transformation {
    name      = "assume-role-with-saml-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "root_account_usage" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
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

locals {
  unauthorized_api_calls_ignored_role_names = [
    "WizAccess-Role",
    "github-actions-terraform-admin",
    "aws-reserved/sso.amazonaws.com/*",
    "${var.environment_name}-read-only-investigator",
    "aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig",
  ]
  request_bucket_name            = "$.requestParameters.bucketName"
  caller_account_id              = "$.userIdentity.accountId"
  file_upload_bucket_names_regex = "%^prsdb-uploaded-files-${var.environment_name}$|^prsdb-quarantine-${var.environment_name}$%"
  unauthorized_api_calls_clauses = [
    "($.errorCode=UnauthorizedOperation||$.errorCode=AccessDenied)",
    "($.userAgent NOT EXISTS||$.userAgent!=\"[Amazon CloudFront]\")",
  ]
  unauthorized_api_calls_metric_name = "unauthorized-api-calls-${var.environment_name}"
}

# Filter patterns are limited to 1024 characters, so unauthorized API calls are split across two filters by whether the
# event has a session issuer, and each pattern is joined without whitespace
resource "aws_cloudwatch_log_metric_filter" "unauthorized_api_calls" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "unauthorized-api-calls-${var.environment_name}"
  # The ignored role clause also limits this filter to events with a session issuer
  pattern = "{${join("&&", concat(local.unauthorized_api_calls_clauses, [
    "(${join("&&", [for name in local.unauthorized_api_calls_ignored_role_names : "(${local.session_issuer_arn}!=\"${local.account_role_arn_prefix}/${name}\")"])})",
    "((${local.session_issuer_arn}!=\"${local.account_role_arn_prefix}/${var.environment_name}-bastion-role\")||(${local.request_bucket_name} NOT EXISTS)||(${local.request_bucket_name}!=\"amazon-ssm-${data.aws_region.current.region}\")||($.eventName!=\"HeadBucket\"))",
  ]))}}"

  metric_transformation {
    name      = local.unauthorized_api_calls_metric_name
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "unauthorized_api_calls_without_session_issuer" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "unauthorized-api-calls-without-session-issuer-${var.environment_name}"
  pattern = "{${join("&&", concat(local.unauthorized_api_calls_clauses, [
    "(${local.session_issuer_arn} NOT EXISTS)",
    "((${local.request_bucket_name} NOT EXISTS)||(${local.request_bucket_name}!=${local.file_upload_bucket_names_regex})||(${local.caller_account_id} NOT EXISTS)||(${local.caller_account_id}!=\"anonymous\"))",
  ]))}}"

  metric_transformation {
    name      = local.unauthorized_api_calls_metric_name
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "iam_policy_changes" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "iam-policy-changes-${var.environment_name}"
  pattern        = <<EOT
    {(($.eventName = DeleteGroupPolicy) ||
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
     ($.eventName = AttachGroupPolicy)||
     ($.eventName = DetachGroupPolicy)) &&
     ${local.not_terraform_admin_role}}
  EOT

  metric_transformation {
    name      = "iam-policy-changes-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "cloudtrail_config_changes" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "cloudtrail-config-changes-${var.environment_name}"
  pattern        = <<EOT
    {($.eventName = CreateTrail) ||
     ($.eventName = UpdateTrail) ||
     ($.eventName = DeleteTrail) ||
     ($.eventName = StartLogging) ||
     ($.eventName = StopLogging)}
  EOT

  metric_transformation {
    name      = "cloudtrail-config-changes-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "s3_bucket_policy_changes" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "s3-bucket-policy-changes-${var.environment_name}"
  pattern        = <<EOT
    {(($.eventSource = s3.amazonaws.com) &&
     (($.eventName = PutBucketAcl) ||
      ($.eventName = PutBucketPolicy) ||
      ($.eventName = PutBucketCors) ||
      ($.eventName = PutBucketLifecycle) ||
      ($.eventName = PutBucketReplication) ||
      ($.eventName = DeleteBucketPolicy) ||
      ($.eventName = DeleteBucketCors) ||
      ($.eventName = DeleteBucketLifecycle) ||
      ($.eventName = DeleteBucketReplication))) &&
     ${local.not_terraform_admin_role}}
  EOT

  metric_transformation {
    name      = "s3-bucket-policy-changes-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "network_gateway_changes" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "network-gateway-changes-${var.environment_name}"
  pattern        = <<EOT
    {(($.eventName = CreateCustomerGateway) ||
     ($.eventName = DeleteCustomerGateway) ||
     ($.eventName = AttachInternetGateway) ||
     ($.eventName = CreateInternetGateway) ||
     ($.eventName = DeleteInternetGateway) ||
     ($.eventName = DetachInternetGateway)) &&
     ${local.not_terraform_admin_role}}
  EOT

  metric_transformation {
    name      = "network-gateway-changes-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "route_tables_changes" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "route-tables-changes-${var.environment_name}"
  pattern        = <<EOT
    {(($.eventName = CreateRoute) ||
     ($.eventName = CreateRouteTable) ||
     ($.eventName = ReplaceRoute) ||
     ($.eventName = ReplaceRouteTableAssociation) ||
     ($.eventName = DeleteRouteTable) ||
     ($.eventName = DeleteRoute) ||
     ($.eventName = DisassociateRouteTable)) &&
     ${local.not_terraform_admin_role}}
  EOT

  metric_transformation {
    name      = "route-tables-changes-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "vpc_changes" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "vpc-changes-${var.environment_name}"
  pattern        = <<EOT
    {(($.eventName = CreateVpc) ||
     ($.eventName = DeleteVpc) ||
     ($.eventName = ModifyVpcAttribute) ||
     ($.eventName = AcceptVpcPeeringConnection) ||
     ($.eventName = CreateVpcPeeringConnection) ||
     ($.eventName = DeleteVpcPeeringConnection) ||
     ($.eventName = RejectVpcPeeringConnection) ||
     ($.eventName = AttachClassicLinkVpc) ||
     ($.eventName = DetachClassicLinkVpc) ||
     ($.eventName = DisableVpcClassicLink) ||
     ($.eventName = EnableVpcClassicLink)) &&
     ${local.not_terraform_admin_role}}
  EOT

  metric_transformation {
    name      = "vpc-changes-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "organization_changes" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "organization-changes-${var.environment_name}"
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
    name      = "organization-changes-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "rds_backup_replication_at_risk" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "rds-backup-replication-at-risk-${var.environment_name}"
  pattern        = <<EOT
    {($.eventName = StopDBInstanceAutomatedBackupsReplication) ||
     ($.eventName = DeleteDBInstanceAutomatedBackup) ||
     (($.eventName = ModifyDBInstance) &&
      ($.requestParameters.backupRetentionPeriod = 0)) ||
     ((($.eventName = DisableKey) ||
       ($.eventName = ScheduleKeyDeletion)) &&
      ($.resources[0].ARN = "${var.backup_replication_kms_key_arn}"))}
  EOT

  metric_transformation {
    name      = "rds-backup-replication-at-risk-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "ecs_task_start_failure" {
  log_group_name = module.ecs_events_log_group.name
  name           = "ecs-task-start-failure-${var.environment_name}"
  pattern        = <<EOT
    {($.detail.stopCode = "TaskFailedToStart") &&
     ($.detail-type = "ECS Task State Change")}
  EOT

  metric_transformation {
    name      = "ecs-task-start-failure-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "ecs_task_failed_elb_health_checks" {
  log_group_name = module.ecs_events_log_group.name
  name           = "ecs-task-failed-elb-health-checks-${var.environment_name}"
  pattern        = <<EOT
    {($.detail-type = "ECS Task State Change") &&
     ($.detail.group = "service:${var.ecs_service_name}") &&
     ($.detail.lastStatus = "STOPPED") &&
     ($.detail.stoppedReason = %Task failed ELB health checks%)}
  EOT

  metric_transformation {
    name      = "ecs-task-failed-elb-health-checks-${var.environment_name}"
    namespace = "LogMetrics"
    value     = "1"
  }
}

locals {
  backup_at_risk_metric_name = "backup-at-risk-${var.environment_name}"
}

resource "aws_cloudwatch_log_metric_filter" "backup_resources_deleted" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "backup-resources-deleted-${var.environment_name}"
  pattern        = <<EOT
    {($.eventSource = "backup.amazonaws.com") &&
     ($.eventType = "AwsApiCall") &&
     ($.userIdentity.type != "AWSService") &&
     (($.eventName = "DeleteBackupVault") ||
      ($.eventName = "DeleteBackupPlan") ||
      ($.eventName = "DeleteBackupSelection") ||
      ($.eventName = "DeleteRecoveryPoint"))}
  EOT

  metric_transformation {
    name      = local.backup_at_risk_metric_name
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "backup_vault_key_disabled" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "backup-vault-key-disabled-${var.environment_name}"
  pattern        = <<EOT
    {(($.eventName = DisableKey) ||
      ($.eventName = ScheduleKeyDeletion)) &&
     (${join(" || ", [for arn in var.backup_vault_kms_key_arns : "($.resources[0].ARN = \"${arn}\")"])})}
  EOT

  metric_transformation {
    name      = local.backup_at_risk_metric_name
    namespace = "LogMetrics"
    value     = "1"
  }
}

resource "aws_cloudwatch_log_metric_filter" "backup_vault_policy_changed" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "backup-vault-policy-changed-${var.environment_name}"
  pattern        = <<EOT
    {($.eventSource = "backup.amazonaws.com") &&
     (($.eventName = "PutBackupVaultAccessPolicy") ||
      ($.eventName = "DeleteBackupVaultAccessPolicy"))}
  EOT

  metric_transformation {
    name      = local.backup_at_risk_metric_name
    namespace = "LogMetrics"
    value     = "1"
  }
}

moved {
  from = aws_cloudwatch_log_metric_filter.s3_backup_resources_deleted
  to   = aws_cloudwatch_log_metric_filter.backup_resources_deleted
}

moved {
  from = aws_cloudwatch_log_metric_filter.s3_backup_vault_key_disabled
  to   = aws_cloudwatch_log_metric_filter.backup_vault_key_disabled
}

moved {
  from = aws_cloudwatch_log_metric_filter.s3_backup_vault_policy_changed
  to   = aws_cloudwatch_log_metric_filter.backup_vault_policy_changed
}

resource "aws_cloudwatch_log_metric_filter" "s3_backup_bucket_notifications_changed" {
  log_group_name = module.cloudtrail_cloudwatch_group.name
  name           = "s3-backup-bucket-notifications-changed-${var.environment_name}"
  pattern        = <<EOT
    {(($.eventName = PutBucketNotification) ||
      ($.eventName = PutBucketNotificationConfiguration)) &&
     (${join(" || ", [for name in var.backed_up_s3_bucket_names : "($.requestParameters.bucketName = \"${name}\")"])}) &&
     ((${local.session_issuer_arn} NOT EXISTS) || (${local.session_issuer_arn} != "${var.backup_role_arn}"))}
  EOT

  metric_transformation {
    name      = local.backup_at_risk_metric_name
    namespace = "LogMetrics"
    value     = "1"
  }
}
