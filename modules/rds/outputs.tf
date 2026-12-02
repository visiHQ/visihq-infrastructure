output "instance_identifier" {
  value = aws_db_instance.this.identifier
}

output "address" {
  value = aws_db_instance.this.address
}

output "port" {
  value = aws_db_instance.this.port
}

output "master_username" {
  value = aws_db_instance.this.username
}

output "master_password" {
  value     = var.master_password
  sensitive = true
}

output "database_url" {
  description = "Connection string in the format the backend's DATABASE_URL uses."
  value       = "postgresql://${aws_db_instance.this.username}:${urlencode(var.master_password)}@${aws_db_instance.this.address}:${aws_db_instance.this.port}/${var.db_name}?sslmode=require"
  sensitive   = true
}
