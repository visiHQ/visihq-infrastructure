variable "zone_name" {
  description = "Hosted zone, e.g. visihq.ai."
  type        = string
}

variable "record_names" {
  description = "Full record names, e.g. [\"visihq.ai\"]."
  type        = list(string)
}

variable "ip_address" {
  description = "Target IPv4 (the Elastic IP)."
  type        = string
}

variable "ttl" {
  description = "Record TTL in seconds. Lower it a day before a cutover."
  type        = number
  default     = 300
}
