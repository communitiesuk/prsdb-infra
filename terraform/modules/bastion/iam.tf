data "aws_iam_policy_document" "bastion_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ssm_bastion" {
  name               = "${var.environment_name}-bastion-role"
  assume_role_policy = data.aws_iam_policy_document.bastion_assume_role.json
}

resource "aws_iam_role_policy_attachment" "ssm_bastion_attachment" {
  role       = aws_iam_role.ssm_bastion.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

locals {
  # AWS gives each region's patch manager bucket a different suffix
  patch_manager_bucket_names = {
    "eu-west-1" = "aws-patch-manager-eu-west-1-5522fb710"
    "eu-west-2" = "aws-patch-manager-eu-west-2-902a2bc74"
  }
}

# tfsec:ignore:aws-iam-no-policy-wildcards
data "aws_iam_policy_document" "ssm_bastion_s3" {
  statement {
    effect  = "Allow"
    actions = ["s3:GetObject"]
    resources = [
      "arn:aws:s3:::amazon-ssm-${data.aws_region.current.region}/*",
      "arn:aws:s3:::aws-ssm-${data.aws_region.current.region}/*",
      "arn:aws:s3:::patch-baseline-snapshot-${data.aws_region.current.region}/*",
      "arn:aws:s3:::${local.patch_manager_bucket_names[data.aws_region.current.region]}/*",
    ]
  }
}

resource "aws_iam_role_policy" "ssm_bastion_s3" {
  name = "bastion-ssm-s3-policy-${var.environment_name}"
  role = aws_iam_role.ssm_bastion.id

  policy = data.aws_iam_policy_document.ssm_bastion_s3.json
}

resource "aws_iam_instance_profile" "ssm_bastion" {
  name = "${var.environment_name}-bastion-instance-profile"
  role = aws_iam_role.ssm_bastion.name
}

# Service role for SSM Maintenance Window to execute patch tasks
data "aws_iam_policy_document" "ssm_maintenance_window_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ssm.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ssm_maintenance_window" {
  name               = "${var.environment_name}-ssm-maintenance-window-role"
  assume_role_policy = data.aws_iam_policy_document.ssm_maintenance_window_assume_role.json
}

resource "aws_iam_role_policy_attachment" "ssm_maintenance_window" {
  role       = aws_iam_role.ssm_maintenance_window.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonSSMMaintenanceWindowRole"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_iam_policy_document" "bastion_logs_assume_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:aws:ec2:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:vpc-flow-log/*"]
    }
  }
}

resource "aws_iam_role" "bastion_logs" {
  name               = "bastion-logs-role-${var.environment_name}"
  assume_role_policy = data.aws_iam_policy_document.bastion_logs_assume_role.json
}

# tfsec:ignore:aws-iam-no-policy-wildcards
data "aws_iam_policy_document" "bastion_logs" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = ["*"]
  }

  statement {
    effect = "Allow"
    actions = [
      "kms:Encrypt",
      "kms:ReEncrypt*",
      "kms:Decrypt",
      "kms:GenerateDataKey*",
      "kms:Describe*"
    ]
    resources = [module.bastion_logs.kms_key_arn]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["logs.${data.aws_region.current.region}.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "bastion_logs" {
  name = "bastion-logs-cloudwatch-policy-${var.environment_name}"
  role = aws_iam_role.bastion_logs.id

  policy = data.aws_iam_policy_document.bastion_logs.json
}