output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "cw_agent_config_parameter" {
  description = "SSM parameter the CloudWatch agent loads at boot."
  value       = aws_ssm_parameter.cw_agent_config.name
}
