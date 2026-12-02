variable "name" {
  description = "Name prefix."
  type        = string
}

variable "vpc_id" {
  description = "VPC to create the security groups in."
  type        = string
}

variable "admin_ingress_cidrs" {
  description = "IPv4 CIDRs allowed to reach ports 8080 (API over HTTP) and 8081 (superAdmin)."
  type        = list(string)
}

variable "ssh_ingress_cidrs" {
  description = "IPv4 CIDRs allowed on port 22. Empty = closed (use SSM Session Manager)."
  type        = list(string)
  default     = []
}
