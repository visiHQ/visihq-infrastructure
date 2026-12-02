variable "name" {
  description = "Name prefix."
  type        = string
}

variable "artifacts_bucket_arn" {
  description = "ARN of the AI artifacts bucket."
  type        = string
}

variable "artifacts_prefix" {
  description = "Key prefix the app writes under (S3_AI_ARTIFACTS_PREFIX, e.g. production)."
  type        = string
}
