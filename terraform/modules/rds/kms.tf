data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  backup_account_root_arns = var.cross_account_backup_account_id == null ? [] : ["arn:aws:iam::${var.cross_account_backup_account_id}:root"]
  backup_and_rds_services = [
    "backup.${data.aws_region.current.region}.amazonaws.com",
    "rds.${data.aws_region.current.region}.amazonaws.com",
  ]
}

resource "aws_kms_key" "performance_insights" {
  description             = "KMS key used for db performance insights."
  enable_key_rotation     = true
  rotation_period_in_days = 180
}

resource "aws_kms_alias" "performance_insights" {
  name          = "alias/rds-performance-insights-${var.environment_name}"
  target_key_id = aws_kms_key.performance_insights.key_id
}

resource "aws_kms_key_policy" "performance_insights" {
  key_id = aws_kms_key.performance_insights.id
  policy = data.aws_iam_policy_document.kms_performance_insights.json
}

data "aws_iam_policy_document" "kms_performance_insights" {
  statement {
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }

    actions = ["kms:*"]

    resources = [aws_kms_key.performance_insights.arn]
  }
}

resource "aws_kms_key" "database" {
  count = var.customer_managed_kms_key_enabled ? 1 : 0

  description             = "KMS key used to encrypt the database and its backups."
  enable_key_rotation     = true
  rotation_period_in_days = 180

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_kms_alias" "database" {
  count = var.customer_managed_kms_key_enabled ? 1 : 0

  name          = "alias/rds-database-${var.environment_name}"
  target_key_id = aws_kms_key.database[0].key_id
}

resource "aws_kms_key_policy" "database" {
  count = var.customer_managed_kms_key_enabled ? 1 : 0

  key_id = aws_kms_key.database[0].id
  policy = data.aws_iam_policy_document.kms_database[0].json
}

data "aws_iam_policy_document" "kms_database" {
  count = var.customer_managed_kms_key_enabled ? 1 : 0

  statement {
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }

    actions = ["kms:*"]

    resources = [aws_kms_key.database[0].arn]
  }

  dynamic "statement" {
    for_each = local.backup_account_root_arns

    content {
      sid = "DescribeKeyFromBackupAccount"

      principals {
        type        = "AWS"
        identifiers = [statement.value]
      }

      actions = ["kms:DescribeKey"]

      resources = [aws_kms_key.database[0].arn]
    }
  }

  dynamic "statement" {
    for_each = local.backup_account_root_arns

    content {
      sid = "UseKeyFromBackupAccountThroughBackupAndRds"

      principals {
        type        = "AWS"
        identifiers = [statement.value]
      }

      actions = [
        "kms:Encrypt",
        "kms:Decrypt",
        "kms:ReEncrypt*",
        "kms:GenerateDataKey*",
      ]

      resources = [aws_kms_key.database[0].arn]

      condition {
        test     = "StringEquals"
        variable = "kms:ViaService"
        values   = local.backup_and_rds_services
      }
    }
  }

  dynamic "statement" {
    for_each = local.backup_account_root_arns

    content {
      sid = "GrantKeyFromBackupAccountToAwsResources"

      principals {
        type        = "AWS"
        identifiers = [statement.value]
      }

      actions = [
        "kms:CreateGrant",
        "kms:ListGrants",
        "kms:RevokeGrant",
      ]

      resources = [aws_kms_key.database[0].arn]

      condition {
        test     = "Bool"
        variable = "kms:GrantIsForAWSResource"
        values   = ["true"]
      }

      condition {
        test     = "StringEquals"
        variable = "kms:ViaService"
        values   = local.backup_and_rds_services
      }
    }
  }
}
