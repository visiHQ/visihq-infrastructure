variable "name" {
  description = "Name prefix."
  type        = string
}

variable "environment" {
  description = "Environment name, used in log group paths (/visihq/<env>/...)."
  type        = string
}

variable "region" {
  description = "AWS region (for EC2 recover/reboot alarm actions)."
  type        = string
}

variable "alert_emails" {
  description = "Emails subscribed to alarms and budget alerts."
  type        = list(string)
  default     = []
}

variable "instance_id" {
  description = "App EC2 instance ID."
  type        = string
}

variable "db_instance_identifier" {
  description = "RDS instance identifier."
  type        = string
}

variable "redis_cache_cluster_id" {
  description = "ElastiCache member cluster ID."
  type        = string
}

variable "rds_connections_alarm_threshold" {
  description = "Alarm when DB connections exceed this."
  type        = number
  default     = 80
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention."
  type        = number
  default     = 30
}

variable "monthly_budget_usd" {
  description = "Monthly AWS cost budget."
  type        = number
}
