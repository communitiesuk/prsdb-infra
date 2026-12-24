data "aws_iam_policy_document" "send_to_notification_queue" {
  statement {
    effect    = "Allow"
    actions   = ["sqs:SendMessage", "sqs:GetQueueUrl", "sqs:GetQueueAttributes"]
    resources = [aws_sqs_queue.notification_queue.arn]
  }

  statement {
    effect    = "Allow"
    actions   = ["kms:GenerateDataKey", "kms:Decrypt"]
    resources = [aws_kms_key.notification_queue.arn]
  }
}

resource "aws_iam_policy" "send_to_notification_queue" {
  name   = "${var.environment_name}-send-to-notification-queue"
  policy = data.aws_iam_policy_document.send_to_notification_queue.json
}

resource "aws_iam_role_policy_attachment" "webapp_send_to_notification_queue" {
  role       = var.webapp_ecs_task_role_name
  policy_arn = aws_iam_policy.send_to_notification_queue.arn
}

resource "aws_iam_role_policy_attachment" "async_worker_send_to_notification_queue" {
  role       = var.async_worker_ecs_task_role_name
  policy_arn = aws_iam_policy.send_to_notification_queue.arn
}

data "aws_iam_policy_document" "consume_notification_queue" {
  statement {
    effect = "Allow"
    actions = [
      "sqs:ReceiveMessage",
      "sqs:DeleteMessage",
      "sqs:ChangeMessageVisibility",
      "sqs:GetQueueUrl",
      "sqs:GetQueueAttributes",
    ]
    resources = [aws_sqs_queue.notification_queue.arn]
  }

  statement {
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [aws_kms_key.notification_queue.arn]
  }
}

resource "aws_iam_policy" "consume_notification_queue" {
  name   = "${var.environment_name}-consume-notification-queue"
  policy = data.aws_iam_policy_document.consume_notification_queue.json
}

resource "aws_iam_role_policy_attachment" "async_worker_consume_notification_queue" {
  role       = var.async_worker_ecs_task_role_name
  policy_arn = aws_iam_policy.consume_notification_queue.arn
}
