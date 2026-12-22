# ---------- Windows desktops (usually only the trainer) ----------
# Open Jenkins, SonarQube and Artifactory in a browser inside AWS, so an office network that
# blocks ports 8080, 9000 and 8082 does not matter. Connect with Fleet Manager in the AWS console.

data "aws_ami" "windows" {
  count       = length(var.windows_users) > 0 ? 1 : 0
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["Windows_Server-2022-English-Full-Base-*"]
  }
}

# Windows needs an RSA key: AWS encrypts the Administrator password with it.
resource "tls_private_key" "windows" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "windows" {
  key_name   = "${var.prefix}-win-key"
  public_key = tls_private_key.windows.public_key_openssh
}

resource "local_sensitive_file" "windows_key" {
  filename        = "${path.module}/${var.prefix}-win-key.pem"
  content         = tls_private_key.windows.private_key_pem
  file_permission = "0400"
}

resource "aws_security_group" "windows" {
  name        = "${var.prefix}-win-sg"
  description = "RDP 3389 (optional; Fleet Manager needs no inbound port)"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "RDP"
    from_port   = 3389
    to_port     = 3389
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }
  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "windows" {
  for_each                    = toset(var.windows_users)
  ami                         = data.aws_ami.windows[0].id
  instance_type               = var.windows_instance_type
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.windows.id]
  key_name                    = aws_key_pair.windows.key_name
  iam_instance_profile        = aws_iam_instance_profile.lab.name
  associate_public_ip_address = true

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }
  metadata_options {
    http_tokens = "required"
  }

  # Desktop shortcuts to the shared tools, by private IP (it does not change on stop and start)
  user_data = templatefile("${path.module}/user-data/windows.ps1.tftpl", {
    tools_ip       = aws_instance.tools.private_ip
    artifactory_ip = var.create_artifactory ? aws_instance.artifactory[0].private_ip : ""
    monitoring_ip  = var.create_monitoring ? aws_instance.monitoring[0].private_ip : ""
  })

  tags = {
    Name  = "${each.key}-win"
    Owner = each.key
    Role  = "windows"
  }
  depends_on = [aws_iam_role_policy_attachment.lab]
}
