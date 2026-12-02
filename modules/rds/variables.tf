variable "name" {
  description = "Name prefix."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets (two AZs)."
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security groups for the DB."
  type        = list(string)
}

variable "engine_version" {
  description = "Postgres version, e.g. \"16\" or \"16.6\". A snapshot can only be restored to the same or a newer major."
  type        = string
}

variable "engine_major_version" {
  description = "Major version, used for the parameter group family (postgres16)."
  type        = string
}

variable "instance_class" {
  description = "RDS instance class."
  type        = string
}

variable "db_name" {
  description = "Database name (ignored when restoring from a snapshot, but used to build DATABASE_URL)."
  type        = string
}

variable "master_username" {
  description = "Master user. When restoring, set this to the snapshot's master user so DATABASE_URL is right."
  type        = string
}

variable "snapshot_identifier" {
  description = "Snapshot ID or ARN to restore from. Null = new empty database."
  type        = string
  default     = null
}

variable "allocated_storage_gb" {
  description = "Initial storage. Must be >= the snapshot's size when restoring."
  type        = number
}

variable "max_allocated_storage_gb" {
  description = "Storage autoscaling ceiling."
  type        = number
}

variable "multi_az" {
  description = "Standby in a second AZ (doubles DB cost)."
  type        = bool
  default     = false
}

variable "backup_retention_days" {
  description = "Automated backup retention (point-in-time recovery window)."
  type        = number
  default     = 7
}

variable "deletion_protection" {
  description = "Block deletes. Turn off only for a deliberate rebuild (e.g. cutover rehearsal)."
  type        = bool
  default     = true
}

variable "skip_final_snapshot" {
  description = "Skip the final snapshot on delete. Keep false for production data."
  type        = bool
  default     = false
}
