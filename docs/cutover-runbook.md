# Cutover runbook: current server -> Terraform stack

Goal: move production from the current EC2 (16.4.138.19, Redis on the box, RDS in the
old VPC) to the Terraform-managed VPC with the least downtime and an easy way back.

Expected downtime: roughly 20–45 minutes, mostly the RDS snapshot + restore.

## 0. Before the day

1. `aws login`, then record the current setup:
   ```bash
   aws rds describe-db-instances --query 'DBInstances[].[DBInstanceIdentifier,EngineVersion,MasterUsername,AllocatedStorage,DBInstanceClass]'
   aws ec2 describe-addresses --query 'Addresses[].[PublicIp,AllocationId,InstanceId]'
   ```
   - Set `db_engine_version` / `db_engine_major_version` >= the current version, and
     `db_allocated_storage_gb` >= the current storage, in `environments/prod/terraform.tfvars`.
   - If `16.4.138.19` appears in `describe-addresses`, it is an Elastic IP and can be
     moved: note its `AllocationId`. If it does not, it is an auto-assigned IP that cannot
     be moved; plan a DNS change (`manage_dns = true`, or update DNS at your registrar)
     and update `SSH_HOST` / API URLs in the three `server.sh` and `.env.production` files.
2. Check the live S3 bucket before Terraform touches it:
   ```bash
   aws s3api get-bucket-policy --bucket visihq-ai-artifacts-prod-614374456805
   aws s3api get-bucket-lifecycle-configuration --bucket visihq-ai-artifacts-prod-614374456805
   ```
   The Terraform bucket policy only has the deny-non-TLS statement. If the live policy has
   more, add those statements to `modules/s3` first.
3. Redis runs without TLS or a password, so no backend change is needed. Make sure
   `REDIS_PASSWORD` is not set in the backend's SSM path for the new stack: Redis has no
   password, and ioredis logs a warning on every connection when one is supplied.

## 1. Build the new stack (no impact on production)

```bash
cd environments/prod
terraform apply
```

For a rehearsal with real data, restore from a recent automated snapshot of the current
database: set `db_snapshot_identifier` and, for the rehearsal only,
`db_deletion_protection = false` and `db_skip_final_snapshot = true`.

Then prepare the instance (via `aws ssm start-session --target <instance-id>`):

1. Check provisioning: `tail -n 30 /var/log/visihq-bootstrap.log` ends with "finished".
2. Clone the backend and frontend repos into `/var/www/backend` and `/var/www/frontend`
   (superAdmin is uploaded as a tarball by its `server.sh`, no clone needed). Cloning
   needs the GitHub deploy key: copy it from the old server's `~/.ssh/` or add a new one.
3. Copy the TLS certificates from the old server so nginx works before DNS points here:
   ```bash
   # old server
   sudo tar czf /tmp/letsencrypt.tgz -C /etc letsencrypt
   # copy to the new server (scp via your laptop), then on the new server:
   sudo tar xzf /tmp/letsencrypt.tgz -C /etc && sudo rm /tmp/letsencrypt.tgz
   ```
4. Deploy to the new instance for the rehearsal. The `server.sh` scripts hard-code
   `SSH_HOST="ubuntu@16.4.138.19"`, so either change that line locally (don't commit it)
   or temporarily point the `Host 16.4.138.19` entry in `~/.ssh/config` (README) at the
   new instance ID. For config, backend `server.sh` honours `SSM_PATH`: copy
   `/visihq/prod/backend/*` to `/visihq/rehearsal/backend/*`, overwrite `DATABASE_URL`,
   `REDIS_HOST`, `REDIS_PORT` there with the values from
   `/visihq/prod/infra/*`, and deploy with `SSM_PATH=/visihq/rehearsal/backend ./server.sh`.
   Careful: a rehearsal on a copy of production data uses the real API keys and SMTP, so
   the prompt-changes scheduler and emails are live. Keep the rehearsal short, and
   `pm2 stop all` on the new instance when done.

## 2. Cutover

1. **Stop new work.** Pause scans from superAdmin and wait until the BullMQ queues on the
   old server are empty: jobs in the old server's local Redis are not migrated.
   (`_drain-all-queues.ts` deletes jobs; do not use it for this.)
2. **Stop the old apps:** on the old server, `pm2 stop all`.
3. **Final DB snapshot** of the current RDS:
   ```bash
   aws rds create-db-snapshot --db-instance-identifier <old-db> --db-snapshot-identifier visihq-cutover-$(date +%Y%m%d%H%M)
   aws rds wait db-snapshot-available --db-snapshot-identifier <that id>
   ```
4. **Restore it** into the new stack: set `db_snapshot_identifier` to it, then
   ```bash
   terraform apply -replace=module.rds.aws_db_instance.this   # if a rehearsal DB exists
   # or plain `terraform apply` if no DB was created yet
   ```
   Afterwards set `db_deletion_protection = true`, `db_skip_final_snapshot = false`, apply.
5. **Point the backend config at the new DB and Redis:**
   ```bash
   ./scripts/promote-infra-params.sh           # review
   ./scripts/promote-infra-params.sh --apply
   ```
6. **Move the IP:** set `existing_eip_allocation_id` to the old Elastic IP's allocation ID,
   `terraform apply`. The old instance loses that IP; the new one gets it.
   Then `ssh-keygen -R 16.4.138.19` on your laptop (the host key changed).
7. **Deploy** from your laptop: backend `server.sh` with `USE_INSTANCE_ROLE=1` (drops the
   static S3 keys; the instance role replaces them), then frontend and superAdmin `server.sh`.
8. **Verify:** `https://visihq.ai`, `/health`, login, start a small scan and watch it reach
   brand aggregation; `pm2 status`; CloudWatch alarms all OK; superAdmin on :8081.

## 3. Rollback (before the old stack is deleted)

1. Set `existing_eip_allocation_id = null` and apply (or re-associate the IP to the old
   instance in the console).
2. Restore the previous SSM values (`aws ssm get-parameter-history`) for the promoted keys.
3. `pm2 start all` on the old server. Writes made on the new DB after cutover are not on
   the old DB.

## 4. After a week of stable running

- Stop, then terminate the old EC2; delete the old RDS (with a final snapshot) and its VPC
  resources if they are no longer used.
- Delete the static IAM user keys (`ACCESS_KEY` / `SECRET_ACCESS_KEY`) the backend used for S3.
- Narrow `admin_ingress_cidrs` to office/VPN IPs.
