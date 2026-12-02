terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Bootstrap creates the state bucket itself, so it starts with local state.
  # After the first apply you can move it into the bucket (see README).
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "visihq"
      Stack     = "bootstrap"
      ManagedBy = "terraform"
    }
  }
}
