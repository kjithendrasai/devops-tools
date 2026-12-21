output "public_ip" {
  value = aws_instance.tools.public_ip
}

output "ssh_command" {
  value = "ssh -i ${var.owner}-key.pem ubuntu@${aws_instance.tools.public_ip}"
}

output "jenkins_url" {
  value = "http://${aws_instance.tools.public_ip}:8080"
}

output "sonarqube_url" {
  value = "http://${aws_instance.tools.public_ip}:9000"
}

output "instance_id" {
  value = aws_instance.tools.id
}
