resource "aws_kms_key" "backup_vault" {
  description             = "KMS key used to encrypt AWS Backup recovery points copied from ${var.environment_name}."
  enable_key_rotation     = true
  rotation_period_in_days = 180

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_kms_alias" "backup_vault" {
  name          = "alias/backup-vault-${var.environment_name}"
  target_key_id = aws_kms_key.backup_vault.key_id
}

resource "aws_kms_key_policy" "backup_vault" {
  key_id = aws_kms_key.backup_vault.id
  policy = data.aws_iam_policy_document.kms_backup_vault.json
}

data "aws_iam_policy_document" "kms_backup_vault" {
  statement {
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }

    actions = ["kms:*"]

    resources = [aws_kms_key.backup_vault.arn]
  }

  statement {
    sid = "DescribeKeyFromSourceAccount"

    principals {
      type        = "AWS"
      identifiers = [local.source_account_root_arn]
    }

    actions = ["kms:DescribeKey"]

    resources = [aws_kms_key.backup_vault.arn]
  }

  statement {
    sid = "UseKeyFromSourceAccountThroughBackupAndRds"

    principals {
      type        = "AWS"
      identifiers = [local.source_account_root_arn]
    }

    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
    ]

    resources = [aws_kms_key.backup_vault.arn]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = local.backup_and_rds_services
    }
  }

  statement {
    sid = "GrantKeyFromSourceAccountToAwsResources"

    principals {
      type        = "AWS"
      identifiers = [local.source_account_root_arn]
    }

    actions = [
      "kms:CreateGrant",
      "kms:ListGrants",
      "kms:RevokeGrant",
    ]

    resources = [aws_kms_key.backup_vault.arn]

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
