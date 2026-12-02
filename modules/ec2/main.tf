# The single app instance: nginx + PM2 (backend API, 4 worker groups, Next.js) +
# superAdmin static files. Provisioned by scripts/ec2-user-data.sh on first boot;
# the apps themselves are still deployed with each repo's server.sh.

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

# Ubuntu 24.04 LTS, x86_64 (google-chrome-stable for the website renderer is amd64-only).
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "app" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = var.security_group_ids
  iam_instance_profile   = var.instance_profile_name
  key_name               = var.key_name
  user_data              = var.user_data

  disable_api_termination = true

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 2          # 2 so containers can reach IMDS in phase 2
    http_endpoint               = "enabled"
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size_gb
    encrypted             = true
    delete_on_termination = true
    tags = {
      Name   = "${var.name}-app-root"
      Backup = var.backup_tag_value
    }
  }

  tags = {
    Name   = "${var.name}-app"
    Backup = var.backup_tag_value
  }

  lifecycle {
    # A newer AMI or an edited bootstrap script must never replace the running
    # production instance. Rebuilds are deliberate: terraform apply -replace=...
    ignore_changes = [ami, user_data]
  }
}

# Either a new Elastic IP, or an existing one (e.g. the current production IP) that
# is moved onto this instance at cutover so DNS and deploy scripts stay unchanged.
resource "aws_eip" "app" {
  count  = var.existing_eip_allocation_id == null ? 1 : 0
  domain = "vpc"
  tags   = { Name = "${var.name}-app" }
}

resource "aws_eip_association" "app" {
  instance_id         = aws_instance.app.id
  allocation_id       = var.existing_eip_allocation_id == null ? aws_eip.app[0].id : var.existing_eip_allocation_id
  allow_reassociation = true
}

data "aws_eip" "existing" {
  count = var.existing_eip_allocation_id == null ? 0 : 1
  id    = var.existing_eip_allocation_id
}
