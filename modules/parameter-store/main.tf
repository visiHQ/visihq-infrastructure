# Publishes values Terraform knows (endpoints, generated passwords) to SSM under a
# path of its own, e.g. /visihq/prod/infra/REDIS_HOST.
#
# It deliberately does NOT write to /visihq/prod/backend (what server.sh deploys from):
# that path holds the live app config and the third-party API keys, which stay out of
# Terraform. At cutover, scripts/promote-infra-params.sh copies the relevant values over.

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

resource "aws_ssm_parameter" "plain" {
  for_each = var.plain_parameters

  name  = "${var.path}/${each.key}"
  type  = "String"
  value = each.value
}

# for_each keys come from a non-sensitive list; values are looked up from the sensitive map.
resource "aws_ssm_parameter" "secure" {
  for_each = toset(var.secure_parameter_names)

  name  = "${var.path}/${each.key}"
  type  = "SecureString"
  value = var.secure_parameters[each.key]
}
