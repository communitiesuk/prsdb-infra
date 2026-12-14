resource "aws_iam_role" "copy_back" {
  name               = "prsdb-AWSBackup-copy-back-role-${var.environment_name}"
  assume_role_policy = data.aws_iam_policy_document.copy_back_assume_role.json
}

data "aws_iam_policy_document" "copy_back_assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

data "aws_iam_policy" "backup" {
  arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "copy_back_backup" {
  role       = aws_iam_role.copy_back.name
  policy_arn = data.aws_iam_policy.backup.arn
}

data "aws_iam_policy_document" "copy_back_kms" {
  statement {
    sid = "UseBackupVaultKey"
    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncryptFrom",
      "kms:ReEncryptTo",
      "kms:GenerateDataKey",
      "kms:GenerateDataKeyWithoutPlaintext",
      "kms:DescribeKey",
    ]
    resources = [aws_kms_key.backup_vault.arn]
  }

  statement {
    sid       = "GrantBackupVaultKeyToAwsResources"
    actions   = ["kms:CreateGrant"]
    resources = [aws_kms_key.backup_vault.arn]

    condition {
      test     = "Bool"
      variable = "kms:GrantIsForAWSResource"
      values   = ["true"]
    }
  }
}

resource "aws_iam_policy" "copy_back_kms" {
  name   = "backup-vault-kms-${var.environment_name}"
  policy = data.aws_iam_policy_document.copy_back_kms.json
}

resource "aws_iam_role_policy_attachment" "copy_back_kms" {
  role       = aws_iam_role.copy_back.name
  policy_arn = aws_iam_policy.copy_back_kms.arn
}
