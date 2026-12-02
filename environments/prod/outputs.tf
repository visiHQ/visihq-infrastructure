output "vpc_id" {
  value = module.vpc.vpc_id
}

output "app_instance_id" {
  description = "Use as the SSM / SSH-over-SSM target."
  value       = module.ec2.instance_id
}

output "app_public_ip" {
  value = module.ec2.public_ip
}

output "rds_address" {
  value = module.rds.address
}

output "redis_endpoint" {
  value = module.elasticache.primary_endpoint
}

output "app_role_arn" {
  value = module.iam.role_arn
}

output "alerts_sns_topic_arn" {
  value = module.cloudwatch.sns_topic_arn
}

output "infra_parameters" {
  description = "SSM parameters Terraform publishes for the app."
  value       = module.parameter_store.parameter_names
}
