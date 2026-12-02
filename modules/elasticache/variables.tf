variable "name" {
  description = "Name prefix."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets (two AZs)."
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security groups for Redis."
  type        = list(string)
}

variable "node_type" {
  description = "Cache node type."
  type        = string
}

variable "engine_version" {
  description = "Redis engine version (BullMQ needs >= 6.2)."
  type        = string
}

variable "engine_major_version" {
  description = "Major version for the parameter group family (redis7)."
  type        = string
}

variable "snapshot_retention_days" {
  description = "Daily snapshots to keep. 0 disables snapshots."
  type        = number
  default     = 1
}
