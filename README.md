# visihq-infrastructure

Terraform for VisiHQ's AWS infrastructure (ap-south-1). **Phase 1**: network, data
stores, IAM, monitoring and backups. The apps are still deployed with each repo's
`server.sh` onto PM2, unchanged. Docker / ECR / GitHub Actions app deploys are phase 2.

```
Users ─> visihq.ai (Elastic IP) ─> EC2 (public subnet, ap-south-1a)
                                     nginx :80/:443 ─> Next.js :3000, API :8000
                                     :8080 API (HTTP), :8081 superAdmin
                                     PM2: backend + workers-{scan,enrich,crawler,aggregate}
                                        │
                     ┌──────────────────┴──────────────────┐
              RDS PostgreSQL                        ElastiCache Redis
         (private subnets A+B)                   (private subnets A+B)
                                        S3 via gateway endpoint
```

## Layout

| Path | What |
|---|---|
| `bootstrap/` | One-time: Terraform state bucket + GitHub OIDC roles (plan / apply) |
| `environments/prod/` | Production stack: wires the modules together |
| `modules/vpc` | VPC, 1 public + 2 private subnets, IGW, route tables, S3 gateway endpoint |
| `modules/security-groups` | app (80/443 public; 8080/8081 restricted), rds and redis (from app only) |
| `modules/iam` | EC2 role: SSM Session Manager, CloudWatch agent, S3 on the app prefix |
| `modules/ec2` | Ubuntu 24.04 instance, encrypted gp3, IMDSv2, Elastic IP (new or existing) |
| `modules/rds` | PostgreSQL, private, encrypted, PITR, optional restore from snapshot |
| `modules/elasticache` | Redis with `noeviction` (BullMQ), private, no TLS/AUTH (app SG only) |
| `modules/s3` | Creates the AI artifacts bucket: TLS-only, private, encrypted |
| `modules/parameter-store` | Publishes endpoints/passwords to `/visihq/prod/infra/*` |
| `modules/cloudwatch` | Alarms, log groups, CloudWatch agent config, SNS email, AWS Budget |
| `modules/backup` | Daily AWS Backup of the instance (EBS) |
| `modules/route53` | Optional A records (only if DNS changes) |
| `scripts/ec2-user-data.sh` | First-boot provisioning: nvm/Node/PM2, nginx, certbot, Chrome, RDS CA, swap, CW agent |
| `scripts/promote-infra-params.sh` | Cutover: copy DB/Redis values into the backend's SSM path |
| `docs/cutover-runbook.md` | Moving production from the current server to this stack |

## Secrets

- Third-party API keys and app config stay in SSM `/visihq/prod/backend` (managed by the
  backend's `scripts/env-to-ssm-json.mjs`), never in Terraform.
- The RDS master password is set by you, never committed: locally in
  `environments/prod/secrets.auto.tfvars` (gitignored) as `db_master_password = "..."`,
  and in GitHub as the repository secret `DB_MASTER_PASSWORD`. Terraform keeps it in
  state (encrypted, versioned, private S3 bucket) and writes `DATABASE_URL` to an SSM
  SecureString under `/visihq/prod/infra`. Anyone with access to the state bucket can read it.
- Redis has no password (no TLS); it is reachable only from the app instance.
- No `.pem`, `.env` or secret `.tfvars` files belong in this repo (see `.gitignore`).

## First-time setup

Requirements: Terraform >= 1.10, AWS CLI v2, an AWS session with admin rights (`aws login`).

```bash
# 1. State bucket + GitHub roles
cd bootstrap
terraform init
terraform apply
terraform output     # note the role ARNs

# Optional: move bootstrap's own state into the bucket it created:
#   add a backend "s3" block (key = "bootstrap/terraform.tfstate") and run
#   terraform init -migrate-state

# 2. Production stack
cd ../environments/prod
#   check terraform.tfvars first (DB version/user/name, key pair, alert emails)
terraform init
terraform plan       # review: everything, including the S3 bucket, shows as "will be created"
terraform apply
```

3. In GitHub: create the `visihq-infrastructure` repo, push, add the repository
   variables `AWS_PLAN_ROLE_ARN` and `AWS_APPLY_ROLE_ARN`, and create the `prod`
   environment with required reviewers. From then on, changes go through pull requests.

Creating the stack does **not** move production. It builds a new environment
alongside the current server. Follow [docs/cutover-runbook.md](docs/cutover-runbook.md)
to switch over.

## Server access without port 22 (SSH over SSM)

Port 22 is closed by default. Install the
[Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html),
then add to `~/.ssh/config` (instance ID from `terraform output app_instance_id`):

```
Host 16.4.138.19 visihq-prod
  HostName i-0123456789abcdef0
  User ubuntu
  IdentityFile /c/Users/sta/Downloads/visihq-dev.pem
  ProxyCommand aws ssm start-session --target %h --document-name AWS-StartSSHSession --parameters portNumber=%p --region ap-south-1
```

Because the `Host` line matches the IP the `server.sh` scripts use, they keep working
unchanged. Plain shell: `aws ssm start-session --target <instance-id>`.

Database from your laptop (private RDS), e.g. for Prisma Studio:

```bash
aws ssm start-session --target <instance-id> \
  --document-name AWS-StartPortForwardingSessionToRemoteHost \
  --parameters host=<rds_address>,portNumber=5432,localPortNumber=15432
# then connect to localhost:15432
```

## Cost (approx., ap-south-1, on-demand, monthly)

| Item | ~USD |
|---|---|
| EC2 t3.medium + 40 GB gp3 | 35 |
| RDS db.t3.medium single-AZ + 100 GB gp3 | 65–80 |
| ElastiCache cache.t4g.micro | 12 |
| Elastic IP (public IPv4) | 4 |
| CloudWatch, Backup, SSM, S3 endpoint | 5–10 |

## Phase 2 (not in this repo yet)

Dockerfiles, ECR, GitHub Actions build/deploy, `stop_grace_period` matching PM2's
`kill_timeout` values, logs to stdout, a release step that runs `prisma migrate deploy`.



<!-- test for checking -->