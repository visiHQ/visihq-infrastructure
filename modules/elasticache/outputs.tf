output "replication_group_id" {
  value = aws_elasticache_replication_group.this.id
}

output "primary_cache_cluster_id" {
  description = "Member cluster ID (used for CloudWatch metrics)."
  value       = tolist(aws_elasticache_replication_group.this.member_clusters)[0]
}

output "primary_endpoint" {
  value = aws_elasticache_replication_group.this.primary_endpoint_address
}

output "port" {
  value = aws_elasticache_replication_group.this.port
}

output "auth_token" {
  value     = random_password.auth_token.result
  sensitive = true
}
