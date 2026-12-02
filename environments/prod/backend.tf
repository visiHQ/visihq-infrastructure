# Remote state in the bucket created by ../../bootstrap.
# use_lockfile = S3-native state locking (Terraform >= 1.10), no DynamoDB table needed.
terraform {
  backend "s3" {
    bucket       = "visihq-terraform-state-453388807236"
    key          = "prod/terraform.tfstate"
    region       = "us-west-2"
    encrypt      = true
    use_lockfile = true
  }
}
