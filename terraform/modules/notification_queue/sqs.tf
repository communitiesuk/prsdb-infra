resource "aws_sqs_queue" "notification_dead_letter_queue" {
  name                              = "${var.environment_name}-prsdb-notification-dead-letter-queue"
  message_retention_seconds         = 1209600 # 14 days, the maximum
  kms_master_key_id                 = aws_kms_key.notification_queue.arn
  kms_data_key_reuse_period_seconds = 300
}

resource "aws_sqs_queue" "notification_queue" {
  name                              = "${var.environment_name}-prsdb-notification-queue"
  visibility_timeout_seconds        = 60
  message_retention_seconds         = 345600 # 4 days
  kms_master_key_id                 = aws_kms_key.notification_queue.arn
  kms_data_key_reuse_period_seconds = 300

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.notification_dead_letter_queue.arn
    maxReceiveCount     = 10
  })
}

resource "aws_sqs_queue_redrive_allow_policy" "notification_dead_letter_queue" {
  queue_url = aws_sqs_queue.notification_dead_letter_queue.id

  redrive_allow_policy = jsonencode({
    redrivePermission = "byQueue"
    sourceQueueArns   = [aws_sqs_queue.notification_queue.arn]
  })
}

# Apply policies to enforce SSL connections.
data "aws_iam_policy_document" "notification_queue_ssl_requests_only" {
  statement {
    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = ["sqs:*"]

    effect = "Deny"

    resources = [aws_sqs_queue.notification_queue.arn]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_sqs_queue_policy" "notification_queue" {
  queue_url = aws_sqs_queue.notification_queue.id
  policy    = data.aws_iam_policy_document.notification_queue_ssl_requests_only.json
}

data "aws_iam_policy_document" "notification_dead_letter_queue_ssl_requests_only" {
  statement {
    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = ["sqs:*"]

    effect = "Deny"

    resources = [aws_sqs_queue.notification_dead_letter_queue.arn]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_sqs_queue_policy" "notification_dead_letter_queue" {
  queue_url = aws_sqs_queue.notification_dead_letter_queue.id
  policy    = data.aws_iam_policy_document.notification_dead_letter_queue_ssl_requests_only.json
}
