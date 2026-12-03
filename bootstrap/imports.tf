# The GitHub roles were first created by hand in the console; adopt them instead of
# failing with EntityAlreadyExists. Terraform then rewrites their trust policies to
# match main.tf. Safe to delete this file after the first successful apply.

import {
  to = aws_iam_role.github_plan
  id = "visihq-github-terraform-plan"
}

import {
  to = aws_iam_role.github_apply
  id = "visihq-github-terraform-apply"
}
