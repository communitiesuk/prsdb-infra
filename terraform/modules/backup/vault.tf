resource "aws_backup_vault" "main" {
  name        = "prsdb-backup-vault-${var.environment_name}"
  kms_key_arn = aws_kms_key.backup_vault.arn

  depends_on = [aws_kms_key_policy.backup_vault]

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_backup_vault_policy" "main" {
  backup_vault_name = aws_backup_vault.main.name
  policy            = data.aws_iam_policy_document.backup_vault_main.json
}

resource "aws_backup_vault" "eu_west_1" {
  provider = aws.eu-west-1

  name        = "prsdb-backup-vault-${var.environment_name}"
  kms_key_arn = aws_kms_key.backup_vault_eu_west_1.arn

  depends_on = [aws_kms_key_policy.backup_vault_eu_west_1]

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_backup_vault_policy" "eu_west_1" {
  provider = aws.eu-west-1

  backup_vault_name = aws_backup_vault.eu_west_1.name
  policy            = data.aws_iam_policy_document.backup_vault.json
}

data "aws_iam_policy_document" "backup_vault" {
  statement {
    sid    = "DenyRecoveryPointDeletion"
    effect = "Deny"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "backup:DeleteRecoveryPoint",
      "backup:UpdateRecoveryPointLifecycle",
    ]

    resources = ["*"]
  }
}

data "aws_iam_policy_document" "backup_vault_main" {
  source_policy_documents = [data.aws_iam_policy_document.backup_vault.json]

  dynamic "statement" {
    for_each = local.backup_account_root_arns

    content {
      sid = "AllowCopiesFromBackupAccount"

      principals {
        type        = "AWS"
        identifiers = [statement.value]
      }

      actions = ["backup:CopyIntoBackupVault"]

      resources = ["*"]

      condition {
        test     = "StringEquals"
        variable = "aws:PrincipalOrgID"
        values   = [data.aws_organizations_organization.current.id]
      }
    }
  }
}
