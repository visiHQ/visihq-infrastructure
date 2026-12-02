variable "name" {
  description = "Name prefix."
  type        = string
}

variable "retention_days" {
  description = "Days to keep each daily backup."
  type        = number
  default     = 7
}

variable "backup_tag_value" {
  description = "Resources tagged Backup=<this> are backed up."
  type        = string
  default     = "daily"
}
