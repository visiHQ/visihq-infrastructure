# A records in an existing hosted zone pointing at the app's Elastic IP.
# Only used if DNS changes. If the current production Elastic IP is moved onto the new
# instance at cutover (existing_eip_allocation_id), DNS does not need to change at all.

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

data "aws_route53_zone" "this" {
  name         = var.zone_name
  private_zone = false
}

resource "aws_route53_record" "a" {
  for_each = toset(var.record_names)

  zone_id = data.aws_route53_zone.this.zone_id
  name    = each.value
  type    = "A"
  ttl     = var.ttl
  records = [var.ip_address]
}
