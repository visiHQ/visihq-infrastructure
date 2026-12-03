#!/bin/bash
# First-boot provisioning for the VisiHQ app EC2 (Ubuntu 24.04, x86_64).
# Rendered by Terraform templatefile(): $${name} placeholders are filled in by Terraform,
# so shell variables in this file are written as $NAME (no braces) on purpose.
#
# Installs what the three server.sh deploy scripts expect to already be there:
#   nvm + Node + PM2 (as ubuntu), nginx, certbot, git, google-chrome (website renderer),
#   the RDS CA bundle, /var/www/{backend,frontend,superadmin}, swap, CloudWatch agent.
# It does NOT clone the app repos (that needs the GitHub deploy key) or issue
# certificates (that needs DNS). See docs/cutover-runbook.md for those steps.
#
# Runs once. Output: /var/log/visihq-bootstrap.log (also shipped to CloudWatch).

set -euo pipefail
exec > >(tee -a /var/log/visihq-bootstrap.log) 2>&1
echo "=== VisiHQ bootstrap started $(date -Is)"

export DEBIAN_FRONTEND=noninteractive
APP_USER=ubuntu
APP_HOME=/home/ubuntu

# ------------------------------------------------------------------ packages
apt-get update -y
apt-get install -y --no-install-recommends \
  ca-certificates curl gnupg git jq unzip build-essential \
  nginx certbot python3-certbot-nginx \
  postgresql-client redis-tools

# ---------------------------------------------------------------------- swap
# next build on the server needs headroom (frontend server.sh uses 1.5 GB heap).
if [ ! -f /swapfile ]; then
  fallocate -l ${swap_size_gb}G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
  echo 'vm.swappiness=10' > /etc/sysctl.d/99-visihq-swap.conf
  sysctl --system >/dev/null
fi

# ------------------------------------------------------- google chrome (amd64)
# The website-intelligence renderer looks for /usr/bin/google-chrome(-stable).
install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://dl.google.com/linux/linux_signing_key.pub \
  | gpg --dearmor -o /etc/apt/keyrings/google-chrome.gpg
echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main" \
  > /etc/apt/sources.list.d/google-chrome.list
apt-get update -y
apt-get install -y google-chrome-stable

# ------------------------------------------------------------ RDS CA bundle
# ecosystem.config.js sets NODE_EXTRA_CA_CERTS to this path.
RDS_CA=/etc/ssl/rds/global-bundle.pem
mkdir -p /etc/ssl/rds
curl -fsSL -o "$RDS_CA" https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem
chmod 644 "$RDS_CA"

# ------------------------------------------------------------- app folders
for dir in /var/www/backend /var/www/frontend /var/www/superadmin; do
  mkdir -p "$dir"
  chown "$APP_USER:$APP_USER" "$dir"
done

# ------------------------------------------------------ nvm + Node + PM2
sudo -u "$APP_USER" -H bash -c '
  set -euo pipefail
  curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/${nvm_version}/install.sh | bash
  export NVM_DIR="$HOME/.nvm"
  . "$NVM_DIR/nvm.sh"
  nvm install ${node_major_version}
  nvm alias default ${node_major_version}
  npm install -g pm2
  pm2 install pm2-logrotate
  pm2 set pm2-logrotate:max_size 50M
  pm2 set pm2-logrotate:retain 7
  pm2 save
'
NODE_BIN="$(sudo -u "$APP_USER" -H bash -c '. "$HOME/.nvm/nvm.sh" && dirname "$(command -v node)"')"
# Start PM2 (and the saved process list) on boot.
env PATH="$PATH:$NODE_BIN" "$NODE_BIN/pm2" startup systemd -u "$APP_USER" --hp "$APP_HOME"

# ------------------------------------------------------------------- nginx
# Site configs are installed by the backend and superAdmin server.sh scripts.
rm -f /etc/nginx/sites-enabled/default
systemctl enable nginx
systemctl restart nginx

# --------------------------------------------------------- SSM agent check
# Preinstalled on Canonical's AMIs; needed for Session Manager (no port 22).
if ! snap list amazon-ssm-agent >/dev/null 2>&1; then
  snap install amazon-ssm-agent --classic
fi
systemctl enable --now snap.amazon-ssm-agent.amazon-ssm-agent.service || true

# -------------------------------------------------------- CloudWatch agent
CW_DEB=/tmp/amazon-cloudwatch-agent.deb
curl -fsSL -o "$CW_DEB" \
  "https://amazoncloudwatch-agent-${region}.s3.${region}.amazonaws.com/ubuntu/amd64/latest/amazon-cloudwatch-agent.deb"
dpkg -i -E "$CW_DEB"
rm -f "$CW_DEB"
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config -m ec2 -s -c "ssm:${cw_agent_config_parameter}"

touch /var/lib/visihq-bootstrap-done
echo "=== VisiHQ bootstrap finished $(date -Is)"



# test check test data