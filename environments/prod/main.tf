locals {
  name = "${var.project}-${var.environment}" # visihq-prod
}

module "vpc" {
  source = "../../modules/vpc"

  name                 = local.name
  region               = var.region
  cidr_block           = var.vpc_cidr
  availability_zones   = var.availability_zones
  public_subnet_cidr   = var.public_subnet_cidr
  private_subnet_cidrs = var.private_subnet_cidrs
}

module "security_groups" {
  source = "../../modules/security-groups"

  name                = local.name
  vpc_id              = module.vpc.vpc_id
  admin_ingress_cidrs = var.admin_ingress_cidrs
  ssh_ingress_cidrs   = var.ssh_ingress_cidrs
}

module "s3" {
  source = "../../modules/s3"

  bucket_name       = var.artifacts_bucket_name
  manage_versioning = var.artifacts_manage_versioning
  manage_lifecycle  = var.artifacts_manage_lifecycle
}

module "iam" {
  source = "../../modules/iam"

  name                 = local.name
  artifacts_bucket_arn = module.s3.bucket_arn
  artifacts_prefix     = var.artifacts_prefix
}

module "rds" {
  source = "../../modules/rds"

  name                     = local.name
  subnet_ids               = module.vpc.private_subnet_ids
  security_group_ids       = [module.security_groups.rds_security_group_id]
  instance_class           = var.db_instance_class
  engine_version           = var.db_engine_version
  engine_major_version     = var.db_engine_major_version
  db_name                  = var.db_name
  master_username          = var.db_master_username
  snapshot_identifier      = var.db_snapshot_identifier
  allocated_storage_gb     = var.db_allocated_storage_gb
  max_allocated_storage_gb = var.db_max_allocated_storage_gb
  multi_az                 = var.db_multi_az
  deletion_protection      = var.db_deletion_protection
  skip_final_snapshot      = var.db_skip_final_snapshot
}

module "elasticache" {
  source = "../../modules/elasticache"

  name                 = local.name
  subnet_ids           = module.vpc.private_subnet_ids
  security_group_ids   = [module.security_groups.redis_security_group_id]
  node_type            = var.redis_node_type
  engine_version       = var.redis_engine_version
  engine_major_version = var.redis_engine_major_version
}

module "ec2" {
  source = "../../modules/ec2"

  name                       = local.name
  instance_type              = var.instance_type
  subnet_id                  = module.vpc.public_subnet_id
  security_group_ids         = [module.security_groups.app_security_group_id]
  instance_profile_name      = module.iam.instance_profile_name
  key_name                   = var.key_name
  root_volume_size_gb        = var.root_volume_size_gb
  existing_eip_allocation_id = var.existing_eip_allocation_id

  user_data = templatefile("${path.module}/../../scripts/ec2-user-data.sh", {
    region                    = var.region
    node_major_version        = var.node_major_version
    nvm_version               = "v0.40.3"
    swap_size_gb              = var.swap_size_gb
    cw_agent_config_parameter = module.cloudwatch.cw_agent_config_parameter
  })
}

module "cloudwatch" {
  source = "../../modules/cloudwatch"

  name                   = local.name
  environment            = var.environment
  region                 = var.region
  alert_emails           = var.alert_emails
  instance_id            = module.ec2.instance_id
  db_instance_identifier = module.rds.instance_identifier
  redis_cache_cluster_id = module.elasticache.primary_cache_cluster_id
  monthly_budget_usd     = var.monthly_budget_usd
  log_retention_days     = var.log_retention_days
}

module "backup" {
  source = "../../modules/backup"

  name           = local.name
  retention_days = var.backup_retention_days
}

module "route53" {
  source = "../../modules/route53"
  count  = var.manage_dns ? 1 : 0

  zone_name    = var.dns_zone_name
  record_names = var.dns_record_names
  ip_address   = module.ec2.public_ip
}

# Values the app needs, published to /visihq/prod/infra/* (NOT the live
# /visihq/prod/backend path). scripts/promote-infra-params.sh copies them at cutover.
module "parameter_store" {
  source = "../../modules/parameter-store"

  path = "/${var.project}/${var.environment}/infra"

  plain_parameters = {
    REDIS_HOST             = module.elasticache.primary_endpoint
    REDIS_PORT             = tostring(module.elasticache.port)
    REDIS_TLS              = "true"
    DB_HOST                = module.rds.address
    DB_PORT                = tostring(module.rds.port)
    DB_NAME                = var.db_name
    DB_USERNAME            = module.rds.master_username
    S3_AI_ARTIFACTS_BUCKET = module.s3.bucket_name
    S3_AI_ARTIFACTS_PREFIX = var.artifacts_prefix
    AWS_REGION             = var.region
    EC2_INSTANCE_ID        = module.ec2.instance_id
    EC2_PUBLIC_IP          = module.ec2.public_ip
  }

  secure_parameter_names = ["DATABASE_URL", "REDIS_PASSWORD"]
  secure_parameters = {
    DATABASE_URL   = module.rds.database_url
    REDIS_PASSWORD = module.elasticache.auth_token
  }
}
