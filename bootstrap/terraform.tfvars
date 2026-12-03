region = "us-west-2"

# Change if you create the infrastructure repo under a different name.
github_repository = "visiHQ/visihq-infrastructure"

# The org's OIDC sub claim includes IDs (seen in CloudTrail):
#   repo:visiHQ@317769942/visihq-infrastructure@1480351908:ref:refs/heads/main
github_oidc_sub_repository = "visiHQ@317769942/visihq-infrastructure@1480351908"

# The provider was created by hand in the console, so look it up instead of creating it.
create_github_oidc_provider = false
prod_environment_name       = "prod"
