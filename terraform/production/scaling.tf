resource "aws_appautoscaling_target" "webapp" {
  count              = var.task_definition_created ? 1 : 0
  max_capacity       = local.webapp_scaling_max_capacity
  min_capacity       = 2
  resource_id        = "service/${module.ecs_service[0].ecs_cluster_name}/${module.ecs_service[0].ecs_service_name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"

  # Scheduled actions temporarily change the minimum; don't undo them on apply.
  lifecycle {
    ignore_changes = [min_capacity]
  }
}

resource "aws_appautoscaling_policy" "webapp_cpu" {
  count              = var.task_definition_created ? 1 : 0
  name               = "production-webapp-cpu"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.webapp[0].resource_id
  scalable_dimension = aws_appautoscaling_target.webapp[0].scalable_dimension
  service_namespace  = aws_appautoscaling_target.webapp[0].service_namespace

  target_tracking_scaling_policy_configuration {
    target_value       = local.webapp_scaling_cpu_target
    scale_out_cooldown = 60
    scale_in_cooldown  = 300

    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
  }
}

locals {
  webapp_scaling_max_capacity = 15
  webapp_scaling_cpu_target   = 60

  deadline_scaling_actions = merge(
    { for region, date in var.regional_deadlines : "${region}-raise" => {
      date         = formatdate("YYYY-MM-DD", timeadd("${date}T00:00:00Z", "-48h"))
      time         = "07:00:00"
      min_capacity = 6
    } },
    { for region, date in var.regional_deadlines : "${region}-restore" => {
      date         = formatdate("YYYY-MM-DD", timeadd("${date}T00:00:00Z", "48h"))
      time         = "01:00:00"
      min_capacity = 2
    } },
  )

  go_live_scaling_actions = {
    "go-live-raise" = {
      date         = "2026-12-15"
      time         = "07:00:00"
      min_capacity = 10
    }
    "go-live-restore" = {
      date         = "2026-12-23"
      time         = "01:00:00"
      min_capacity = 2
    }
  }

  scheduled_scaling_actions = merge(
    local.deadline_scaling_actions,
    local.go_live_scaling_actions,
  )
}

resource "aws_appautoscaling_scheduled_action" "deadline" {
  for_each = var.task_definition_created ? local.scheduled_scaling_actions : {}

  name               = "production-webapp-${each.key}"
  resource_id        = aws_appautoscaling_target.webapp[0].resource_id
  scalable_dimension = aws_appautoscaling_target.webapp[0].scalable_dimension
  service_namespace  = aws_appautoscaling_target.webapp[0].service_namespace
  schedule           = "at(${each.value.date}T${each.value.time})"
  timezone           = "Europe/London"

  scalable_target_action {
    min_capacity = each.value.min_capacity
    max_capacity = local.webapp_scaling_max_capacity
  }
}
