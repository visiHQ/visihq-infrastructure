# Production values. No secrets in this file: generated passwords live in state and
# SSM, third-party API keys stay in SSM (/visihq/prod/backend) only.

region             = "us-west-2"
environment        = "prod"
availability_zones = ["us-west-2a", "us-west-2b"] # public + private A in the first, private B in the second

# Who can reach :8080 (API over HTTP) and :8081 (superAdmin). This matches today's
# open setup; narrow it to office / VPN IPs, e.g. ["203.0.113.10/32"].
admin_ingress_cidrs = ["0.0.0.0/0"]
ssh_ingress_cidrs   = []

instance_type       = "t3.large" # 2 vCPU, 8 GB RAM; Ubuntu 24.04 AMI is set in modules/ec2
root_volume_size_gb = 50
key_name            = "visihq" # key pair must exist in us-west-2 before apply (visihq.pem)

# Set at cutover to the current production IP's allocation ID (eipalloc-...).
existing_eip_allocation_id = null

# ---- Database: check these against the current RDS before the first apply
#   aws rds describe-db-instances --query 'DBInstances[].[DBInstanceIdentifier,EngineVersion,MasterUsername,AllocatedStorage,DBInstanceClass]'
db_instance_class       = "db.t3.medium" # 2 vCPU, 4 GB RAM; storage type is gp3 (set in modules/rds)
db_engine_version       = "16"
db_engine_major_version = "16"
# From backend .env.production DATABASE_URL; confirm against SSM /visihq/prod/backend/DATABASE_URL.
# db_master_password is a secret: set it in secrets.auto.tfvars (gitignored), not here.
db_name                     = "postgres"
db_master_username          = "postgres"
db_allocated_storage_gb     = 100
db_max_allocated_storage_gb = 200 # storage autoscaling ceiling; must be larger than allocated
db_snapshot_identifier      = null
db_deletion_protection      = true
db_skip_final_snapshot      = false

redis_node_type      = "cache.t4g.micro"
redis_engine_version = "7.1"

artifacts_bucket_name       = "visihq-ai-artifacts-prod-453388807236"
artifacts_prefix            = "production"
artifacts_manage_versioning = false # versioning stays disabled
artifacts_manage_lifecycle  = true  # cleans up incomplete multipart uploads after 7 days

alert_emails       = [] # e.g. ["alerts@your-domain"]; each address must confirm the SNS email
monthly_budget_usd = 250

manage_dns = false
