resource "aws_kms_key" "notification_queue" {
  description             = "${var.environment_name}-prsdb-notification-queue"
  enable_key_rotation     = true
  rotation_period_in_days = 180
}

resource "aws_kms_alias" "notification_queue" {
  target_key_id = aws_kms_key.notification_queue.key_id
  name          = "alias/${var.environment_name}-prsdb-notification-queue"
}
