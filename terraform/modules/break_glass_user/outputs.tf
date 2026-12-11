output "user_name" {
  description = "Name of the break-glass IAM user"
  value       = aws_iam_user.break_glass.name
}
