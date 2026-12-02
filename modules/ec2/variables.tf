variable "name" {
  description = "Name prefix."
  type        = string
}

variable "instance_type" {
  description = "EC2 type. API + 4 worker groups + Next.js + Chromium need at least 4 GB RAM."
  type        = string
}

variable "subnet_id" {
  description = "Public subnet."
  type        = string
}

variable "security_group_ids" {
  description = "Security groups for the instance."
  type        = list(string)
}

variable "instance_profile_name" {
  description = "IAM instance profile."
  type        = string
}

variable "key_name" {
  description = "Existing EC2 key pair name for SSH (used by the server.sh deploy scripts). Null = no key."
  type        = string
  default     = null
}

variable "root_volume_size_gb" {
  description = "Root EBS size (code, node_modules, builds, logs, swap)."
  type        = number
}

variable "user_data" {
  description = "First-boot provisioning script."
  type        = string
}

variable "existing_eip_allocation_id" {
  description = "Allocation ID (eipalloc-...) of an existing Elastic IP to attach. Null = create a new one."
  type        = string
  default     = null
}

variable "backup_tag_value" {
  description = "Value of the Backup tag AWS Backup selects on."
  type        = string
  default     = "daily"
}
