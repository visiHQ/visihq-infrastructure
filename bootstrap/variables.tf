variable "region" {
  description = "AWS region for the state bucket."
  type        = string
  default     = "us-west-2"
}

variable "github_repository" {
  description = "GitHub repository (owner/name) whose Actions may assume the Terraform roles."
  type        = string
}

variable "github_oidc_sub_repository" {
  description = "Repository as it appears in the OIDC sub claim, when the org customises it (e.g. owner@123/repo@456). Null = github_repository."
  type        = string
  default     = null
}

variable "create_github_oidc_provider" {
  description = "Create the GitHub Actions OIDC provider. Set false if the account already has one (only one per account is allowed)."
  type        = bool
  default     = true
}

variable "prod_environment_name" {
  description = "GitHub Actions environment that gates production applies (configure required reviewers on it in GitHub)."
  type        = string
  default     = "prod"
}
