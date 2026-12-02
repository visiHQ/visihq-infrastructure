output "instance_id" {
  value = aws_instance.app.id
}

output "public_ip" {
  value = var.existing_eip_allocation_id == null ? aws_eip.app[0].public_ip : data.aws_eip.existing[0].public_ip
}

output "private_ip" {
  value = aws_instance.app.private_ip
}
