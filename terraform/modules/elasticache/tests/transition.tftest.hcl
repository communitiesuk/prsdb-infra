mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["eu-west-2a", "eu-west-2b"]
    }
  }
  mock_resource "aws_elasticache_replication_group" {
    defaults = {
      primary_endpoint_address = "old-cache.example"
      member_clusters          = ["old-cache-001"]
    }
  }
}

variables {
  environment_name               = "integration"
  redis_password                 = "dummy-password-for-mock-tests-only" # pragma: allowlist secret
  highly_available               = false
  node_type                      = "cache.t4g.micro"
  redis_port                     = 6379
  redis_subnet_group_name        = "integration-redis-subnet-group"
  redis_subnet_ids               = ["subnet-a", "subnet-b"]
  snapshot_retention_limit       = 7
  vpc_id                         = "vpc-test"
  cloudwatch_log_expiration_days = 60
}

override_module {
  target = module.redis_log_group
  outputs = {
    name = "integration-redis"
  }
}

run "legacy_endpoint_remains_active" {
  command = apply

  assert {
    condition     = aws_ssm_parameter.redis_url.value == "old-cache.example" && aws_ssm_parameter.redis_port.value == "6379"
    error_message = "Task definitions must keep using the existing Redis endpoint and port before cutover."
  }

  assert {
    condition     = aws_elasticache_replication_group.main.replication_group_id == "integration-redis-replication-group" && output.redis_port == 6379
    error_message = "The existing replication group and its port must be retained."
  }

  assert {
    condition     = aws_elasticache_serverless_cache.main.name == "integration-prsdb-cache" && aws_elasticache_serverless_cache.main.major_engine_version == "8"
    error_message = "The staged Serverless cache must use the environment prefix and pinned engine."
  }

  assert {
    condition     = length(aws_elasticache_serverless_cache.main.cache_usage_limits) == 0
    error_message = "The Serverless cache must not configure storage or ECPU maxima."
  }
}
