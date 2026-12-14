mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["eu-west-2a", "eu-west-2b", "eu-west-2c"]
    }
  }
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_region" {
    defaults = {
      region = "eu-west-2"
    }
  }
}
mock_provider "aws" {
  alias = "us-east-1"
}
mock_provider "aws" {
  alias = "eu-west-1"
}
mock_provider "random" {}

variables {
  task_definition_created          = false
  critical_alarm_email_address     = "critical@example.com"
  non_critical_alarm_email_address = "noncritical@example.com"
  rootly_webhook_url               = "https://webhooks.rootly.com/test"
}

run "deadline_windows" {
  command = plan

  assert {
    condition = local.deadline_scaling_actions == {
      west_midlands-raise          = { date = "2027-03-12", time = "07:00:00", min_capacity = 6 }
      west_midlands-restore        = { date = "2027-03-16", time = "01:00:00", min_capacity = 2 }
      east_of_england-raise        = { date = "2027-04-12", time = "07:00:00", min_capacity = 6 }
      east_of_england-restore      = { date = "2027-04-16", time = "01:00:00", min_capacity = 2 }
      east_midlands-raise          = { date = "2027-05-12", time = "07:00:00", min_capacity = 6 }
      east_midlands-restore        = { date = "2027-05-16", time = "01:00:00", min_capacity = 2 }
      south_east-raise             = { date = "2027-06-12", time = "07:00:00", min_capacity = 6 }
      south_east-restore           = { date = "2027-06-16", time = "01:00:00", min_capacity = 2 }
      yorkshire_and_humber-raise   = { date = "2027-07-12", time = "07:00:00", min_capacity = 6 }
      yorkshire_and_humber-restore = { date = "2027-07-16", time = "01:00:00", min_capacity = 2 }
      north_west-raise             = { date = "2027-08-12", time = "07:00:00", min_capacity = 6 }
      north_west-restore           = { date = "2027-08-16", time = "01:00:00", min_capacity = 2 }
      north_east-raise             = { date = "2027-09-12", time = "07:00:00", min_capacity = 6 }
      north_east-restore           = { date = "2027-09-16", time = "01:00:00", min_capacity = 2 }
      london-raise                 = { date = "2027-10-12", time = "07:00:00", min_capacity = 6 }
      london-restore               = { date = "2027-10-16", time = "01:00:00", min_capacity = 2 }
      south_west-raise             = { date = "2027-11-12", time = "07:00:00", min_capacity = 6 }
      south_west-restore           = { date = "2027-11-16", time = "01:00:00", min_capacity = 2 }
    }

    error_message = "Each registration deadline must have the correct raise and restore window."
  }
}

run "scheduled_actions" {
  command = plan

  variables {
    task_definition_created = true
  }

  override_module {
    target = module.redis
    outputs = {
      redis_cluster_ids       = ["production-redis-001"]
      redis_security_group_id = "sg-12345678"
      redis_port              = 6379
      serverless_cache_name   = "production-prsdb-cache"
    }
  }

  assert {
    condition = length(aws_appautoscaling_scheduled_action.deadline) == 20 && alltrue([
      for key, expected in local.deadline_scaling_actions :
      aws_appautoscaling_scheduled_action.deadline[key].timezone == "Europe/London" &&
      aws_appautoscaling_scheduled_action.deadline[key].schedule == "at(${expected.date}T${expected.time})" &&
      tonumber(aws_appautoscaling_scheduled_action.deadline[key].scalable_target_action[0].min_capacity) == expected.min_capacity &&
      tonumber(aws_appautoscaling_scheduled_action.deadline[key].scalable_target_action[0].max_capacity) == 15
    ])
    error_message = "Each regional deadline must create a one-time London action with the expected capacity."
  }

  assert {
    condition = try(
      aws_appautoscaling_scheduled_action.deadline["go-live-raise"].schedule == "at(2026-12-15T07:00:00)" &&
      aws_appautoscaling_scheduled_action.deadline["go-live-raise"].timezone == "Europe/London" &&
      tonumber(aws_appautoscaling_scheduled_action.deadline["go-live-raise"].scalable_target_action[0].min_capacity) == 10 &&
      tonumber(aws_appautoscaling_scheduled_action.deadline["go-live-raise"].scalable_target_action[0].max_capacity) == 15 &&
      aws_appautoscaling_scheduled_action.deadline["go-live-restore"].schedule == "at(2026-12-23T01:00:00)" &&
      aws_appautoscaling_scheduled_action.deadline["go-live-restore"].timezone == "Europe/London" &&
      tonumber(aws_appautoscaling_scheduled_action.deadline["go-live-restore"].scalable_target_action[0].min_capacity) == 2 &&
      tonumber(aws_appautoscaling_scheduled_action.deadline["go-live-restore"].scalable_target_action[0].max_capacity) == 15,
      false
    )
    error_message = "The national go-live window must set the expected capacity in Europe/London."
  }

  assert {
    condition = (aws_appautoscaling_target.webapp[0].min_capacity == 2 &&
      aws_appautoscaling_target.webapp[0].max_capacity == 15 &&
      aws_appautoscaling_policy.webapp_cpu[0].target_tracking_scaling_policy_configuration[0].target_value == 60 &&
      aws_appautoscaling_policy.webapp_cpu[0].target_tracking_scaling_policy_configuration[0].scale_out_cooldown == 60 &&
    aws_appautoscaling_policy.webapp_cpu[0].target_tracking_scaling_policy_configuration[0].scale_in_cooldown == 300)
    error_message = "Production scaling must use the approved capacity, CPU target and cooldowns."
  }
}

run "configured_deadlines" {
  command = plan

  variables {
    task_definition_created = true
    regional_deadlines      = { custom_region = "2028-01-14" }
  }

  override_module {
    target = module.redis
    outputs = {
      redis_cluster_ids       = ["production-redis-001"]
      redis_security_group_id = "sg-12345678"
      redis_port              = 6379
      serverless_cache_name   = "production-prsdb-cache"
    }
  }

  assert {
    condition = (length(aws_appautoscaling_scheduled_action.deadline) == 4 &&
      aws_appautoscaling_scheduled_action.deadline["custom_region-raise"].schedule == "at(2028-01-12T07:00:00)" &&
    aws_appautoscaling_scheduled_action.deadline["custom_region-restore"].schedule == "at(2028-01-16T01:00:00)")
    error_message = "Custom regional deadlines must generate their own paired one-time actions."
  }
}

run "invalid_deadline" {
  command = plan

  variables {
    regional_deadlines = { custom_region = "not-a-date" }
  }

  expect_failures = [var.regional_deadlines]
}
