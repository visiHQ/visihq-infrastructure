# =============================================================================
# SECURITY GROUPS = firewalls for our AWS resources
# =============================================================================
#
# A security group decides which traffic is allowed IN (ingress) and OUT (egress).
# Anything not allowed here is blocked automatically.
#
# This file creates 3 security groups:
#
#   1. app   -> the EC2 server (website, API, workers, superAdmin)
#   2. rds   -> the PostgreSQL database
#   3. redis -> the Redis queue (BullMQ)
#
# How traffic flows:
#
#   Internet ──(80/443)──> app (EC2) ──(5432)──> rds   (database)
#                                    └─(6379)──> redis (queues)
#
# The database and Redis can ONLY be reached from the EC2 server,
# never directly from the internet.
#
# Ports 3000 (Next.js) and 8000 (Express API) are NOT opened on purpose:
# nginx receives traffic on 80/443 and forwards it to them inside the server.
#
# Where the values come from:
#   - admin_ingress_cidrs and ssh_ingress_cidrs -> environments/prod/terraform.tfvars
#   - everything else is fixed in this file
# =============================================================================

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}


# =============================================================================
# 1. APP SECURITY GROUP (the EC2 server)
# =============================================================================

# The security group itself (an empty firewall). Rules are added below.
#
# Attached to: the EC2 instance (modules/ec2)
# Protects these services running on that server:
#   - nginx                     -> receives all web traffic (80/443/8080/8081)
#   - Next.js frontend          -> PM2 process "frontend", port 3000 (internal only)
#   - Express backend API       -> PM2 process "backend", port 8000 (internal only)
#   - BullMQ worker groups      -> PM2 "workers-scan / enrich / crawler / aggregate"
#   - superAdmin panel          -> static files served by nginx
resource "aws_security_group" "app" {
  name        = "${var.name}-app"
  description = "VisiHQ app EC2: nginx, API, superAdmin"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-app" }
}

# Rule: allow HTTP (80) and HTTPS (443) from anyone on the internet.
# "0.0.0.0/0" means "any IP address".
#
# Used by:
#   - Users' browsers        -> https://visihq.ai (Next.js frontend)
#   - Frontend API calls     -> https://visihq.ai/api/... (Express backend)
#   - superAdmin API calls   -> https://visihq.ai/api/superadmin/...
#   - Shopify app requests   -> https://visihq.ai/:platform/:storeId/api/...
#   - Live scan progress     -> Server-Sent Events (SSE) over /api
#   - OAuth callbacks        -> Google login, Shopify app install
#   - Let's Encrypt (certbot)-> port 80, to renew the SSL certificate
#   - Port 80 also redirects every visitor to HTTPS
resource "aws_vpc_security_group_ingress_rule" "app_public" {
  for_each = toset(["80", "443"]) # creates one rule for 80 and one for 443

  security_group_id = aws_security_group.app.id
  description       = "Public web (nginx)"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}

# Build the list of admin rules: every allowed IP x every admin port.
# Example: 2 IPs x 2 ports = 4 rules.
locals {
  admin_rules = {
    for pair in setproduct(var.admin_ingress_cidrs, ["8080", "8081"]) :
    "${pair[0]}-${pair[1]}" => { cidr = pair[0], port = tonumber(pair[1]) }
  }
}

# Rule: allow ports 8080 and 8081 only from the IPs in admin_ingress_cidrs
# (set in terraform.tfvars). Best practice: only your office / VPN IP.
#
# Used by:
#   - 8080 -> Backend API over plain HTTP (http://<server-ip>:8080).
#             Only for direct testing / debugging. The frontend and superAdmin
#             both call the API through https://visihq.ai (port 443), so 8080
#             could be closed by leaving it out.
#   - 8081 -> superAdmin panel (http://<server-ip>:8081): the internal admin UI
#             for scans, brands, third-party settings, countries, dashboard.
#             The page loads from 8081, but its API calls go to https://visihq.ai.
resource "aws_vpc_security_group_ingress_rule" "app_admin" {
  for_each = local.admin_rules

  security_group_id = aws_security_group.app.id
  description       = "API (8080) / superAdmin (8081)"
  cidr_ipv4         = each.value.cidr
  ip_protocol       = "tcp"
  from_port         = each.value.port
  to_port           = each.value.port
}

# Rule: allow SSH (22) only from the IPs in ssh_ingress_cidrs
# (set in terraform.tfvars). If that list is empty, port 22 stays CLOSED
# and you connect through AWS SSM Session Manager instead (see README).
# Never use "0.0.0.0/0" here: bots try to break into open SSH ports.
#
# Used by:
#   - Deploy scripts -> backend/server.sh, frontend/server.sh, superAdmin/server.sh
#                       (git pull, npm ci, build, PM2 restart, nginx reload)
#   - Developers     -> logging in to check logs, `pm2 status`, debugging
resource "aws_vpc_security_group_ingress_rule" "app_ssh" {
  for_each = toset(var.ssh_ingress_cidrs) # one rule per allowed IP

  security_group_id = aws_security_group.app.id
  description       = "Direct SSH (prefer SSM Session Manager)"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

# Rule: allow ALL outgoing traffic from the server.
# ip_protocol "-1" means "all protocols, all ports".
#
# Used by:
#   - Scan workers        -> OpenAI, Gemini, Perplexity, Anthropic, DataForSEO, Cloro
#   - Enrichment workers  -> OpenAI (brand/source classification), Omkar, Apify
#                            (Reddit / YouTube data)
#   - Crawler worker      -> fetching the websites cited in AI answers
#   - Website intelligence-> Chrome loading customer websites
#   - Email worker        -> SMTP server (verification, invites, password reset)
#   - Backend API         -> Google auth, Shopify API, IPinfo
#   - Backend + workers   -> RDS (5432) and Redis (6379) inside the VPC
#   - AWS services        -> S3 (artifacts, avatars), SSM, CloudWatch agent
#   - Deploys / updates   -> GitHub (git pull), npm, apt, Let's Encrypt
resource "aws_vpc_security_group_egress_rule" "app_all" {
  security_group_id = aws_security_group.app.id
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}


# =============================================================================
# 2. RDS SECURITY GROUP (PostgreSQL database)
# =============================================================================

# The database firewall.
#
# Attached to: the RDS PostgreSQL instance (modules/rds)
resource "aws_security_group" "rds" {
  name        = "${var.name}-rds"
  description = "VisiHQ Postgres: app EC2 only"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-rds" }
}

# Rule: allow PostgreSQL (5432) ONLY from servers that have the app security group.
# Instead of an IP address, we point to the app security group itself,
# so it keeps working even if the EC2 server's IP changes.
#
# Used by (all through Prisma, on the EC2 server):
#   - Backend API          -> users, projects, prompts, scans, opportunities, ...
#   - All 4 worker groups  -> save scan results, brands, sources, opportunities
#   - Deploys              -> `prisma migrate deploy` in backend/server.sh
#   - Laptop access        -> only via SSM port forwarding through the server (README)
resource "aws_vpc_security_group_ingress_rule" "rds_from_app" {
  security_group_id            = aws_security_group.rds.id
  description                  = "Postgres from app EC2"
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}


# =============================================================================
# 3. REDIS SECURITY GROUP (ElastiCache, used by BullMQ job queues)
# =============================================================================

# The Redis firewall.
#
# Attached to: the ElastiCache Redis cluster (modules/elasticache)
resource "aws_security_group" "redis" {
  name        = "${var.name}-redis"
  description = "VisiHQ Redis (BullMQ): app EC2 only"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-redis" }
}

# Rule: allow Redis (6379) ONLY from servers that have the app security group.
# Same idea as the database rule above.
#
# Used by (on the EC2 server):
#   - Backend API        -> adds jobs to queues (start scan, send email,
#                           website intelligence, prompt generation)
#   - All 4 worker groups-> pick up jobs from queues and add follow-up jobs
#                           (scan -> brand mention -> aggregation -> opportunities)
#   - Live updates       -> pub/sub channels (scan:job:<id>) that tell the API to push
#                           progress to the browser over SSE
#   - Scheduler          -> prompt-changes repeating job (workers-aggregate)
resource "aws_vpc_security_group_ingress_rule" "redis_from_app" {
  security_group_id            = aws_security_group.redis.id
  description                  = "Redis from app EC2"
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 6379
  to_port                      = 6379
}

# Note: RDS and Redis have no outbound rules. They don't need any, because
# security groups automatically allow the reply to a request that came in.
