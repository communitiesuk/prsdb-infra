resource "aws_cloudtrail" "main" {
  name                          = local.trail_name
  s3_bucket_name                = module.cloudtrail_bucket.bucket
  kms_key_id                    = aws_kms_key.cloudtrail.arn
  include_global_service_events = true
  is_multi_region_trail         = true
  cloud_watch_logs_group_arn    = "${module.cloudtrail_log_group.log_group_arn}:*"
  cloud_watch_logs_role_arn     = aws_iam_role.cloudtrail_cloudwatch.arn
  enable_log_file_validation    = true
  enable_logging                = true

  advanced_event_selector {
    name = "Log management events"

    field_selector {
      field  = "eventCategory"
      equals = ["Management"]
    }
  }

  # CloudTrail checks it can write to the bucket, use the key and deliver to the log group when the trail is created
  depends_on = [
    module.cloudtrail_bucket,
    aws_kms_key_policy.cloudtrail,
    aws_iam_role_policy_attachment.cloudtrail_cloudwatch,
  ]
}

resource "aws_kms_key" "cloudtrail" {
  description             = local.trail_name
  enable_key_rotation     = true
  rotation_period_in_days = 180
}

resource "aws_kms_alias" "cloudtrail" {
  name          = "alias/cloudtrail-${var.environment_name}"
  target_key_id = aws_kms_key.cloudtrail.key_id
}

resource "aws_kms_key_policy" "cloudtrail" {
  key_id = aws_kms_key.cloudtrail.id
  policy = data.aws_iam_policy_document.cloudtrail_kms.json
}

data "aws_iam_policy_document" "cloudtrail_kms" {
  statement {
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }

    actions = ["kms:*"]

    resources = [aws_kms_key.cloudtrail.arn]
  }

  statement {
    sid = "AllowCloudTrailToEncryptLogs"

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    actions = ["kms:GenerateDataKey*"]

    resources = [aws_kms_key.cloudtrail.arn]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }
}

module "cloudtrail_bucket" {
  source = "../s3_bucket"

  bucket_name                        = local.trail_name
  access_log_bucket_name             = "${local.trail_name}-access-logs"
  access_s3_log_expiration_days      = local.cloudtrail_log_retention_days
  policy                             = data.aws_iam_policy_document.cloudtrail_bucket.json
  kms_key_arn                        = aws_kms_key.cloudtrail.arn
  noncurrent_version_expiration_days = null
  prefix_expiration_rules = [
    {
      id              = "expire-cloudtrail-logs"
      prefix          = "AWSLogs/"
      expiration_days = local.cloudtrail_log_retention_days
    },
  ]
}

data "aws_iam_policy_document" "cloudtrail_bucket" {
  statement {
    sid     = "AWSCloudTrailAclCheck"
    actions = ["s3:GetBucketAcl"]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    resources = [module.cloudtrail_bucket.bucket_arn]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }

  statement {
    sid     = "AWSCloudTrailWrite"
    actions = ["s3:PutObject"]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    resources = ["${module.cloudtrail_bucket.bucket_arn}/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }
}

module "cloudtrail_log_group" {
  source = "../encrypted_log_group"

  log_group_name     = local.trail_name
  log_retention_days = local.cloudtrail_log_retention_days
}

data "aws_iam_policy_document" "cloudtrail_cloudwatch_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role" "cloudtrail_cloudwatch" {
  name               = "cloudtrail-cloudwatch-role-${var.environment_name}"
  assume_role_policy = data.aws_iam_policy_document.cloudtrail_cloudwatch_assume_role.json
}

# tfsec:ignore:aws-iam-no-policy-wildcards
data "aws_iam_policy_document" "cloudtrail_cloudwatch" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams",
    ]

    resources = ["${module.cloudtrail_log_group.log_group_arn}:*:*"]
  }

  statement {
    actions = [
      "kms:Encrypt",
      "kms:ReEncrypt*",
      "kms:Decrypt",
      "kms:GenerateDataKey*",
      "kms:Describe*",
    ]

    resources = [module.cloudtrail_log_group.kms_key_arn]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["logs.${data.aws_region.current.region}.amazonaws.com"]
    }
  }
}

resource "aws_iam_policy" "cloudtrail_cloudwatch" {
  name   = "cloudtrail-cloudwatch-policy-${var.environment_name}"
  policy = data.aws_iam_policy_document.cloudtrail_cloudwatch.json
}

resource "aws_iam_role_policy_attachment" "cloudtrail_cloudwatch" {
  role       = aws_iam_role.cloudtrail_cloudwatch.name
  policy_arn = aws_iam_policy.cloudtrail_cloudwatch.arn
}
