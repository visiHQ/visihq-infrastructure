# Instance role for the app EC2. Replaces the static ACCESS_KEY / SECRET_ACCESS_KEY the
# backend uses for S3 today (server.sh USE_INSTANCE_ROLE=1 once this role is attached).
#
# - SSM Session Manager (shell / SSH tunnel without opening port 22)
# - CloudWatch agent (metrics + logs; reads its config from AmazonCloudWatch-* parameters)
# - S3: get/put/delete objects under the app's prefix only (artifacts + avatars)

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

data "aws_iam_policy_document" "ec2_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = "${var.name}-app-ec2"
  assume_role_policy = data.aws_iam_policy_document.ec2_trust.json
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "cloudwatch_agent" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

# Matches what src/integrations/aws/s3-*.service.ts does: Put/Get/Head on artifacts,
# plus Delete for replaced avatars. Head is authorised by s3:GetObject.
data "aws_iam_policy_document" "s3_artifacts" {
  statement {
    sid       = "AppObjects"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${var.artifacts_bucket_arn}/${var.artifacts_prefix}/*"]
  }
}

resource "aws_iam_role_policy" "s3_artifacts" {
  name   = "s3-ai-artifacts"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.s3_artifacts.json
}

resource "aws_iam_instance_profile" "app" {
  name = "${var.name}-app-ec2"
  role = aws_iam_role.app.name
}
