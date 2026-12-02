variable "path" {
  description = "Parameter path prefix without trailing slash, e.g. /visihq/prod/infra."
  type        = string

  validation {
    condition     = startswith(var.path, "/") && !endswith(var.path, "/")
    error_message = "path must start with / and must not end with /."
  }
}

variable "plain_parameters" {
  description = "Non-secret values, stored as String."
  type        = map(string)
  default     = {}
}

variable "secure_parameter_names" {
  description = "Names of the secret values (keys of secure_parameters)."
  type        = list(string)
  default     = []
}

variable "secure_parameters" {
  description = "Secret values, stored as SecureString (AWS-managed aws/ssm key)."
  type        = map(string)
  default     = {}
  sensitive   = true
}
