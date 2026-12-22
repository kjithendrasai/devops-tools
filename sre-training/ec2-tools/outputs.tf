output "jenkins_url" {
  description = "Public address (from a laptop) and private address (from a Windows desktop or an agent)"
  value       = "http://${aws_instance.tools.public_ip}:8080  or  http://${aws_instance.tools.private_ip}:8080"
}

output "sonarqube_url" {
  value = "http://${aws_instance.tools.public_ip}:9000  or  http://${aws_instance.tools.private_ip}:9000"
}

output "sonar_url_for_pipelines" {
  description = "SONAR_URL parameter in the Jenkinsfiles (agents reach SonarQube by its private IP)"
  value       = "http://${aws_instance.tools.private_ip}:9000"
}

output "artifactory_url" {
  description = "Browser address, and ART_URL for the pipelines"
  value       = var.create_artifactory ? "http://${aws_instance.artifactory[0].private_ip}:8082 (browser)  and  http://${aws_instance.artifactory[0].private_ip}:8082/artifactory (ART_URL)" : null
}

output "tools_instance_id" {
  value = aws_instance.tools.id
}

output "agents" {
  description = "Agent name = Jenkins label: private IP"
  value       = { for n, a in aws_instance.agent : n => a.private_ip }
}

output "jenkins_setup_script" {
  description = "Paste this file into Jenkins > Manage Jenkins > Script Console after the first login"
  value       = local_sensitive_file.jenkins_setup.filename
}

output "windows_desktops" {
  value = { for n, w in aws_instance.windows : n => w.id }
}

output "windows_key_file" {
  description = "Upload this file in Fleet Manager (Key pair) to open a Windows desktop"
  value       = "${var.prefix}-win-key.pem"
}

output "windows_password_commands" {
  description = "Print a desktop's Administrator password (for an RDP app), about 5 minutes after apply"
  value       = { for n, w in aws_instance.windows : n => "aws ec2 get-password-data --region ${var.region} --instance-id ${w.id} --priv-launch-key ${var.prefix}-win-key.pem --query PasswordData --output text" }
}

output "grafana_url" {
  description = "Grafana: public address (from a laptop) and private address (from a Windows desktop)"
  value       = var.create_monitoring ? "http://${aws_instance.monitoring[0].public_ip}:3000  or  http://${aws_instance.monitoring[0].private_ip}:3000" : null
}

output "prometheus_url" {
  description = "Prometheus (Status > Targets lists every server it reads)"
  value       = var.create_monitoring ? "http://${aws_instance.monitoring[0].public_ip}:9090  or  http://${aws_instance.monitoring[0].private_ip}:9090" : null
}

output "alertmanager_url" {
  value = var.create_monitoring ? "http://${aws_instance.monitoring[0].public_ip}:9093  or  http://${aws_instance.monitoring[0].private_ip}:9093" : null
}
