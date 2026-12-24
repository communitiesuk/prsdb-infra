resource "aws_ssm_parameter" "notification_queue_name" {
  name  = "${var.environment_name}-prsdb-notification-queue-name"
  type  = "String"
  value = aws_sqs_queue.notification_queue.name
}
