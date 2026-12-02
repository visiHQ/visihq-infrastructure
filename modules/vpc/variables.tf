variable "name" {
  description = "Name prefix for VPC resources."
  type        = string
}

variable "region" {
  description = "AWS region (used for the S3 endpoint service name)."
  type        = string
}

variable "cidr_block" {
  description = "VPC CIDR."
  type        = string
}

variable "availability_zones" {
  description = "Two AZs. The first holds the public subnet and private subnet A."
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) == 2
    error_message = "Exactly two availability zones are required."
  }
}

variable "public_subnet_cidr" {
  description = "CIDR of the public subnet (app EC2)."
  type        = string
}

variable "private_subnet_cidrs" {
  description = "CIDRs of the two private data subnets, one per AZ."
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_cidrs) == 2
    error_message = "Exactly two private subnet CIDRs are required."
  }
}
