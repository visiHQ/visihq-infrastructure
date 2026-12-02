#!/bin/bash
# Cutover helper: copies the Terraform-published connection values from
#   /visihq/<env>/infra/*     (written by Terraform)
# into
#   /visihq/<env>/backend/*   (what backend/visihq_backend/server.sh deploys from)
#
# Only the keys below are touched; API keys and all other backend config stay as they are.
# SSM keeps every previous version, so a promotion can be rolled back with
#   aws ssm get-parameter-history --name /visihq/prod/backend/<KEY> --with-decryption
#
# Usage (Git Bash, after `aws login`):
#   ./scripts/promote-infra-params.sh            # dry run: shows what would change
#   ./scripts/promote-infra-params.sh --apply    # writes the values
# Then run backend server.sh to deploy them.

set -euo pipefail
export MSYS_NO_PATHCONV=1 # keep /visihq/... paths intact under Git Bash

ENVIRONMENT="${ENVIRONMENT:-prod}"
AWS_REGION="${AWS_REGION:-ap-south-1}"
SRC="/visihq/$ENVIRONMENT/infra"
DST="/visihq/$ENVIRONMENT/backend"
APPLY=0
[ "${1:-}" = "--apply" ] && APPLY=1

# key:type
KEYS="DATABASE_URL:SecureString REDIS_PASSWORD:SecureString REDIS_HOST:String REDIS_PORT:String REDIS_TLS:String"

echo "Promote $SRC -> $DST ($AWS_REGION)$([ $APPLY = 1 ] || echo ' [dry run]')"

for entry in $KEYS; do
  key="${entry%%:*}"
  type="${entry##*:}"

  new="$(aws ssm get-parameter --region "$AWS_REGION" --name "$SRC/$key" \
    --with-decryption --query Parameter.Value --output text)"
  old="$(aws ssm get-parameter --region "$AWS_REGION" --name "$DST/$key" \
    --with-decryption --query Parameter.Value --output text 2>/dev/null || echo "<missing>")"

  if [ "$new" = "$old" ]; then
    echo "  $key: unchanged"
    continue
  fi

  if [ "$type" = "SecureString" ]; then
    echo "  $key: will change (secret, value not shown)"
  else
    echo "  $key: '$old' -> '$new'"
  fi

  if [ $APPLY = 1 ]; then
    aws ssm put-parameter --region "$AWS_REGION" --name "$DST/$key" \
      --type "$type" --value "$new" --overwrite >/dev/null
    echo "    written"
  fi
done

[ $APPLY = 1 ] || echo "Dry run only. Re-run with --apply to write."
