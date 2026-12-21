output "tools_public_ip" {
  value = try(aws_instance.host["tools"].public_ip, null)
}

output "lab_public_ip" {
  value = try(aws_instance.host["lab"].public_ip, null)
}

output "instance_ids" {
  value = { for k, v in aws_instance.host : k => v.id }
}

# Trainer: share this with the trainees; they set shared_subnet_id to it.
output "subnet_id" {
  value = local.subnet_id
}

output "vpc_id" {
  value = local.vpc_id
}

output "urls" {
  value = merge(
    contains(keys(aws_instance.host), "tools") ? {
      jenkins   = "http://${aws_instance.host["tools"].public_ip}:8080"
      sonarqube = "http://${aws_instance.host["tools"].public_ip}:9000"
    } : {},
    contains(keys(aws_instance.host), "lab") ? {
      grafana = "http://${aws_instance.host["lab"].public_ip}:3000"
    } : {}
  )
}

output "connect" {
  value = { for k, v in aws_instance.host : k => "aws ssm start-session --target ${v.id}" }
}

# Paste into ~/.ssh/config on your laptop for VS Code Remote-SSH (handbook Part 0.6).
# Public IPs change after stop/start: run terraform apply -refresh-only, then terraform output -raw ssh_config again.
output "ssh_config" {
  value = var.key_name == null ? "key_name is not set: connect with Session Manager (see the connect output)" : join("", [
    for k, v in aws_instance.host : "Host lab-${var.owner}-${k}\n  HostName ${v.public_ip}\n  User ubuntu\n  IdentityFile ~/.ssh/${var.key_name}.pem\n"
  ])
}
