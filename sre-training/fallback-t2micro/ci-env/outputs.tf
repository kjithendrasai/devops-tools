output "ci_public_ip" {
  value = aws_instance.host["ci"].public_ip
}

output "instance_id" {
  value = aws_instance.host["ci"].id
}

output "jenkins_url" {
  value = "http://${aws_instance.host["ci"].public_ip}:8080"
}

output "connect" {
  value = "aws ssm start-session --target ${aws_instance.host["ci"].id}"
}
