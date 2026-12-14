data "aws_caller_identity" "current" {}

locals {
  break_glass_name = "${var.environment_name}-break-glass"
  own_user_arn     = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/$${aws:username}"
}

data "aws_iam_roles" "developer" {
  name_regex  = "^AWSReservedSSO_developer_role_"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

data "awscc_iam_role_policy" "developer" {
  id = "AwsSSOInlinePolicy|${one(data.aws_iam_roles.developer.names)}"
}

data "aws_iam_role_policy_attachments" "developer" {
  role_name = one(data.aws_iam_roles.developer.names)
}

resource "aws_iam_user" "break_glass" {
  name = local.break_glass_name

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_iam_group" "break_glass" {
  name = local.break_glass_name
}

resource "aws_iam_group_membership" "break_glass" {
  name  = local.break_glass_name
  group = aws_iam_group.break_glass.name
  users = [aws_iam_user.break_glass.name]
}

resource "aws_iam_policy" "developer" {
  name        = "${local.break_glass_name}-developer"
  description = "Copy of the developer_role SSO permission set's inline policy"
  policy      = data.awscc_iam_role_policy.developer.policy_document
}

resource "aws_iam_group_policy_attachment" "developer" {
  group      = aws_iam_group.break_glass.name
  policy_arn = aws_iam_policy.developer.arn
}

resource "aws_iam_group_policy_attachment" "developer_managed" {
  for_each = toset([for policy in coalesce(data.aws_iam_role_policy_attachments.developer.attached_policies, []) : policy.policy_arn])

  group      = aws_iam_group.break_glass.name
  policy_arn = each.value
}

resource "aws_iam_policy" "credentials" {
  name   = "${local.break_glass_name}-credentials"
  policy = data.aws_iam_policy_document.credentials.json
}

resource "aws_iam_group_policy_attachment" "credentials" {
  group      = aws_iam_group.break_glass.name
  policy_arn = aws_iam_policy.credentials.arn
}

# tfsec:ignore:aws-iam-no-policy-wildcards
data "aws_iam_policy_document" "credentials" {
  statement {
    sid       = "ViewPasswordPolicyAndMfaDevices"
    actions   = ["iam:GetAccountPasswordPolicy", "iam:ListVirtualMFADevices"]
    resources = ["*"]
  }

  statement {
    sid       = "CreateOwnVirtualMfaDevice"
    actions   = ["iam:CreateVirtualMFADevice"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:mfa/$${aws:username}*"]
  }

  statement {
    sid = "ManageOwnMfaAndPassword"
    actions = [
      "iam:ChangePassword",
      "iam:CreateLoginProfile",
      "iam:DeactivateMFADevice",
      "iam:EnableMFADevice",
      "iam:GetLoginProfile",
      "iam:GetMFADevice",
      "iam:GetUser",
      "iam:ListMFADevices",
      "iam:ResyncMFADevice",
      "iam:UpdateLoginProfile",
    ]
    resources = [local.own_user_arn]
  }

  statement {
    sid    = "DenyAllExceptMfaSetupWithoutMfa"
    effect = "Deny"
    not_actions = [
      "iam:ChangePassword",
      "iam:CreateVirtualMFADevice",
      "iam:EnableMFADevice",
      "iam:GetAccountPasswordPolicy",
      "iam:GetMFADevice",
      "iam:GetUser",
      "iam:ListMFADevices",
      "iam:ListVirtualMFADevices",
      "iam:ResyncMFADevice",
      "sts:GetSessionToken",
    ]
    resources = ["*"]

    condition {
      test     = "BoolIfExists"
      variable = "aws:MultiFactorAuthPresent"
      values   = ["false"]
    }
  }
}
