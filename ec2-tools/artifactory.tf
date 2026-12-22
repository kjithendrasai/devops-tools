# ---------- Shared JFrog Artifactory OSS ----------
# Installs Docker and starts Artifactory + PostgreSQL by itself at first boot (about 10 minutes).
# Every trainee publishes into training-local/<name>/.

resource "aws_security_group" "artifactory" {
  count       = var.create_artifactory ? 1 : 0
  name        = "${var.prefix}-artifactory-sg"
  description = "Artifactory 8081 and 8082"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Artifactory from allowed_cidr"
    from_port   = 8081
    to_port     = 8082
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }
  ingress {
    description = "Node exporter, read by Prometheus inside the VPC"
    from_port   = 9100
    to_port     = 9100
    protocol    = "tcp"
    cidr_blocks = [local.vpc_cidr]
  }
  ingress {
    description = "Artifactory from inside the VPC (agents, Jenkins, Windows desktops)"
    from_port   = 8081
    to_port     = 8082
    protocol    = "tcp"
    cidr_blocks = [local.vpc_cidr]
  }
  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "artifactory" {
  count                       = var.create_artifactory ? 1 : 0
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.artifactory_instance_type
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.artifactory[0].id]
  key_name                    = aws_key_pair.ssh.key_name
  iam_instance_profile        = aws_iam_instance_profile.lab.name
  associate_public_ip_address = true

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }
  metadata_options {
    http_tokens = "required"
  }

  user_data = templatefile("${path.module}/user-data/artifactory.sh.tftpl", {
    owner = var.prefix
  })

  tags = {
    Name = "${var.prefix}-artifactory"
    Role = "artifactory"
  }
  depends_on = [aws_iam_role_policy_attachment.lab]
}
