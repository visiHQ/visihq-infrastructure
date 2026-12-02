# ------------------------------------------------------------------- general

variable "project" {
  type    = string
  default = "visihq"
}

variable "environment" {
  type    = string
  default = "prod"
}

variable "region" {
  type    = string
  default = "us-west-2"
}

# ------------------------------------------------------------------- network

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "availability_zones" {
  type    = list(string)
  default = ["us-west-2a", "us-west-2b"]
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "private_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.2.0/24", "10.0.3.0/24"]
}

variable "admin_ingress_cidrs" {
  description = "Who can reach 8080 (API over HTTP) and 8081 (superAdmin). Narrow this to office/VPN IPs."
  type        = list(string)
}

variable "ssh_ingress_cidrs" {
  description = "Port 22 sources. Leave empty and use SSH over SSM (see README)."
  type        = list(string)
  default     = []
}

# ----------------------------------------------------------------------- EC2

variable "instance_type" {
  type    = string
  default = "t3.medium"
}

variable "root_volume_size_gb" {
  type    = number
  default = 40
}

variable "key_name" {
  description = "Existing EC2 key pair used by the server.sh deploy scripts."
  type        = string
  default     = null
}

variable "existing_eip_allocation_id" {
  description = "Set at cutover to the allocation ID of the current production Elastic IP to move it onto the new instance."
  type        = string
  default     = null
}

variable "node_major_version" {
  description = "Node.js major installed via nvm (build.mjs targets node22)."
  type        = string
  default     = "22"
}

variable "swap_size_gb" {
  type    = number
  default = 2
}

# ----------------------------------------------------------------------- RDS

variable "db_instance_class" {
  type    = string
  default = "db.t4g.small"
}

variable "db_engine_version" {
  description = "Must be >= the current production Postgres version when restoring its snapshot."
  type        = string
  default     = "16"
}

variable "db_engine_major_version" {
  type    = string
  default = "16"
}

variable "db_name" {
  type = string
}

variable "db_master_username" {
  type = string
}

# No default and not in terraform.tfvars: set it in environments/prod/secrets.auto.tfvars
# (gitignored) locally, and from the DB_MASTER_PASSWORD secret in GitHub Actions.
variable "db_master_password" {
  description = "RDS master password. 8-128 characters; RDS rejects /, @, \" and spaces."
  type        = string
  sensitive   = true
}

variable "db_snapshot_identifier" {
  description = "Snapshot of the current production DB to restore from. Null = empty DB."
  type        = string
  default     = null
}

variable "db_allocated_storage_gb" {
  type    = number
  default = 20
}

variable "db_max_allocated_storage_gb" {
  type    = number
  default = 100
}

variable "db_multi_az" {
  type    = bool
  default = false
}

variable "db_deletion_protection" {
  type    = bool
  default = true
}

variable "db_skip_final_snapshot" {
  type    = bool
  default = false
}

# --------------------------------------------------------------------- Redis

variable "redis_node_type" {
  type    = string
  default = "cache.t4g.micro"
}

variable "redis_engine_version" {
  type    = string
  default = "7.1"
}

variable "redis_engine_major_version" {
  type    = string
  default = "7"
}

# ------------------------------------------------------------------------ S3

variable "artifacts_bucket_name" {
  description = "AI artifacts bucket (S3_AI_ARTIFACTS_BUCKET); created by Terraform. Name is global across AWS."
  type        = string
}

variable "artifacts_prefix" {
  description = "S3_AI_ARTIFACTS_PREFIX."
  type        = string
  default     = "production"
}

variable "artifacts_manage_versioning" {
  type    = bool
  default = false
}

variable "artifacts_manage_lifecycle" {
  type    = bool
  default = false
}

# ---------------------------------------------------------------- monitoring

variable "alert_emails" {
  type    = list(string)
  default = []
}

variable "monthly_budget_usd" {
  type    = number
  default = 250
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "backup_retention_days" {
  type    = number
  default = 7
}

# ----------------------------------------------------------------------- DNS

variable "manage_dns" {
  description = "Create Route 53 A records for the app. Not needed if the old Elastic IP is moved."
  type        = bool
  default     = false
}

variable "dns_zone_name" {
  type    = string
  default = "visihq.ai"
}

variable "dns_record_names" {
  type    = list(string)
  default = ["visihq.ai"]
}
