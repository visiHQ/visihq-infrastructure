variable "bucket_name" {
  description = "Existing AI artifacts bucket name."
  type        = string
}

variable "manage_versioning" {
  description = "Enable versioning. Cannot be turned off afterwards (only suspended)."
  type        = bool
  default     = false
}

variable "manage_lifecycle" {
  description = "Manage lifecycle rules. Replaces any rules already on the bucket."
  type        = bool
  default     = false
}

variable "noncurrent_version_expiration_days" {
  description = "Days before old object versions are deleted (needs versioning)."
  type        = number
  default     = 30
}
