# Redis for BullMQ queues and the scan / website-intelligence pub/sub channels.
#
# - maxmemory-policy noeviction: BullMQ requirement. The ElastiCache default
#   (volatile-lru) can silently evict job keys.
# - In-transit encryption is on (required for the AUTH token), so the backend must
#   connect with TLS: REDIS_TLS=true (see src/config/redisConnection.config.ts).
# - Single node, no replica: the queues are rebuildable and this keeps cost down.

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    random = {
      source = "hashicorp/random"
    }
  }
}

resource "random_password" "auth_token" {
  length  = 48
  special = false # ElastiCache AUTH tokens reject several special characters
}

resource "aws_elasticache_subnet_group" "this" {
  name       = "${var.name}-redis"
  subnet_ids = var.subnet_ids
}

resource "aws_elasticache_parameter_group" "this" {
  name   = "${var.name}-redis${var.engine_major_version}-bullmq"
  family = "redis${var.engine_major_version}"

  parameter {
    name  = "maxmemory-policy"
    value = "noeviction"
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_elasticache_replication_group" "this" {
  replication_group_id = "${var.name}-redis"
  description          = "VisiHQ BullMQ queues and pub/sub"

  engine               = "redis"
  engine_version       = var.engine_version
  node_type            = var.node_type
  num_cache_clusters   = 1
  port                 = 6379
  parameter_group_name = aws_elasticache_parameter_group.this.name

  subnet_group_name  = aws_elasticache_subnet_group.this.name
  security_group_ids = var.security_group_ids

  automatic_failover_enabled = false
  multi_az_enabled           = false

  at_rest_encryption_enabled = true
  transit_encryption_enabled = true
  auth_token                 = random_password.auth_token.result

  snapshot_retention_limit = var.snapshot_retention_days
  snapshot_window          = "18:00-19:00"         # 23:30-00:30 IST
  maintenance_window       = "sun:21:30-sun:22:30" # Mon 03:00-04:00 IST

  auto_minor_version_upgrade = true
  apply_immediately          = false
}
