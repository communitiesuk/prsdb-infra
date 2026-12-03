resource "aws_ssm_parameter" "redis_url" {
  name  = "${var.environment_name}-prsdb-redis-url"
  type  = "String"
  value = aws_elasticache_replication_group.main.primary_endpoint_address
}

resource "aws_ssm_parameter" "redis_port" {
  name  = "${var.environment_name}-prsdb-redis-port"
  type  = "String"
  value = var.redis_port
}

# Published for the webapp ECS task definition (separate Terraform state) to read,
# so the System Operator dashboard can query ElastiCache metrics from CloudWatch.
# The dashboard uses a member-node ID; the first sorted member is not necessarily the primary.
resource "aws_ssm_parameter" "redis_cluster_id" {
  name  = "${var.environment_name}-prsdb-redis-cluster-id"
  type  = "String"
  value = sort(tolist(aws_elasticache_replication_group.main.member_clusters))[0]
}

resource "aws_ssm_parameter" "valkey_endpoint" {
  name  = "${var.environment_name}-prsdb-valkey-endpoint"
  type  = "String"
  value = aws_elasticache_serverless_cache.main.endpoint[0].address
}

resource "aws_ssm_parameter" "valkey_port" {
  name  = "${var.environment_name}-prsdb-valkey-port"
  type  = "String"
  value = aws_elasticache_serverless_cache.main.endpoint[0].port
}

resource "aws_ssm_parameter" "valkey_username" {
  name  = "${var.environment_name}-prsdb-valkey-username"
  type  = "String"
  value = aws_elasticache_user.webapp.user_name
}

resource "aws_ssm_parameter" "valkey_cache_name" {
  name  = "${var.environment_name}-prsdb-valkey-cache-name"
  type  = "String"
  value = aws_elasticache_serverless_cache.main.name
}