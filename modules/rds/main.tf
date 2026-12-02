# PostgreSQL in the private subnets. Single-AZ by default to keep cost down.
#
# Password: generated here and kept in Terraform state (encrypted, versioned S3 bucket).
# RDS-managed Secrets Manager passwords were avoided on purpose: they rotate every 7 days,
# which would silently break the static DATABASE_URL the backend reads from SSM.
#
# Cutover: set snapshot_identifier to a snapshot of the current production database and
# the instance is restored from it (see docs/cutover-runbook.md).

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    random = {
      source = "hashicorp/random"
    }
  }
}

resource "random_password" "master" {
  length  = 32
  special = true
  # URL-safe only, so the password can go into DATABASE_URL without percent-encoding.
  override_special = "-_"
}

resource "aws_db_subnet_group" "this" {
  name       = "${var.name}-db"
  subnet_ids = var.subnet_ids
  tags       = { Name = "${var.name}-db" }
}

resource "aws_db_parameter_group" "this" {
  name   = "${var.name}-pg${var.engine_major_version}"
  family = "postgres${var.engine_major_version}"

  # The backend connects with sslmode=require and the RDS CA bundle.
  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }

  # Log statements slower than 1s (visible in CloudWatch Logs).
  parameter {
    name  = "log_min_duration_statement"
    value = "1000"
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_db_instance" "this" {
  identifier = "${var.name}-postgres"

  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = var.instance_class

  # When restoring from a snapshot, name/user come from the snapshot. The built-in
  # "postgres" database always exists, so it is never passed as an extra DB to create.
  snapshot_identifier = var.snapshot_identifier
  db_name             = var.snapshot_identifier == null && var.db_name != "postgres" ? var.db_name : null
  username            = var.snapshot_identifier == null ? var.master_username : null
  password            = random_password.master.result

  allocated_storage     = var.allocated_storage_gb
  max_allocated_storage = var.max_allocated_storage_gb
  storage_type          = "gp3"
  storage_encrypted     = true

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = var.security_group_ids
  parameter_group_name   = aws_db_parameter_group.this.name
  publicly_accessible    = false
  multi_az               = var.multi_az
  ca_cert_identifier     = "rds-ca-rsa2048-g1"

  backup_retention_period  = var.backup_retention_days
  backup_window            = "19:00-20:00"         # 00:30-01:30 IST
  maintenance_window       = "sun:20:30-sun:21:30" # Mon 02:00-03:00 IST
  copy_tags_to_snapshot    = true
  delete_automated_backups = false

  auto_minor_version_upgrade = true
  apply_immediately          = false

  performance_insights_enabled          = true
  performance_insights_retention_period = 7 # free tier
  enabled_cloudwatch_logs_exports       = ["postgresql"]

  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = "${var.name}-postgres-final"

  tags = { Name = "${var.name}-postgres" }

  lifecycle {
    # Changing the snapshot after creation must not silently rebuild the database.
    # To restore again, use: terraform apply -replace=module.rds.aws_db_instance.this
    ignore_changes = [snapshot_identifier]
  }
}
