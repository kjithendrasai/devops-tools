# One shared lab for the whole class:
#   <prefix>-tools        Jenkins controller + SonarQube (+ Trivy, Terraform for demos)
#   <prefix>-artifactory  JFrog Artifactory OSS
#   agent-<name>          one small Jenkins build agent per trainee, label = <name>
#   <name>-win            Windows desktops (usually only the trainer)

# ---------- Network: the account's default VPC ----------
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

locals {
  subnet_id = sort(data.aws_subnets.default.ids)[0]
  vpc_cidr  = data.aws_vpc.default.cidr_block
  trainees  = toset(var.trainees)
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

# ---------- Keys ----------
# Login key for the Linux servers (saved as <prefix>-key.pem)
resource "tls_private_key" "ssh" {
  algorithm = "ED25519"
}

resource "aws_key_pair" "ssh" {
  key_name   = "${var.prefix}-key"
  public_key = tls_private_key.ssh.public_key_openssh
}

resource "local_sensitive_file" "ssh_key" {
  filename        = "${path.module}/${var.prefix}-key.pem"
  content         = tls_private_key.ssh.private_key_openssh
  file_permission = "0400"
}

# Key the Jenkins controller uses to log in to every agent as user jenkins (RSA: the SSH Build Agents plugin reads it)
resource "tls_private_key" "agent" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# ---------- IAM role for every server: Session Manager, plus what pipelines need (Terraform, S3, ECR) ----------
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lab" {
  name               = "${var.prefix}-lab-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "lab" {
  for_each = toset([
    "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore",
    "arn:aws:iam::aws:policy/AmazonEC2FullAccess",
    "arn:aws:iam::aws:policy/AmazonVPCFullAccess",
    "arn:aws:iam::aws:policy/AmazonS3FullAccess",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser",
  ])
  role       = aws_iam_role.lab.name
  policy_arn = each.value
}

resource "aws_iam_instance_profile" "lab" {
  name = "${var.prefix}-lab-profile"
  role = aws_iam_role.lab.name
}

# ---------- Firewalls ----------
resource "aws_security_group" "tools" {
  name        = "${var.prefix}-tools-sg"
  description = "Jenkins 8080 and SonarQube 9000 from allowed_cidr; everything from inside the VPC"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Jenkins"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }
  ingress {
    description = "SonarQube"
    from_port   = 9000
    to_port     = 9000
    protocol    = "tcp"
    cidr_blocks = [var.allowed_cidr]
  }
  ingress {
    description = "Any port from inside the VPC"
    from_port   = 0
    to_port     = 65535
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

resource "aws_security_group" "agent" {
  name        = "${var.prefix}-agent-sg"
  description = "Agents: SSH from the Jenkins controller and any port from inside the VPC only"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Any port from inside the VPC (controller SSH, apps on Kubernetes days)"
    from_port   = 0
    to_port     = 65535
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

# ---------- Shared tools server: Jenkins controller + SonarQube ----------
resource "aws_instance" "tools" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.tools_instance_type
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.tools.id]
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

  user_data = templatefile("${path.module}/user-data/bootstrap.sh.tftpl", {
    host_name        = "${var.prefix}-tools"
    role             = "all"
    lab              = var.prefix
    region           = var.region
    kit_s3_uri       = var.kit_s3_uri
    agent_public_key = ""
  })

  tags = {
    Name = "${var.prefix}-tools"
    Role = "tools"
  }
  depends_on = [aws_iam_role_policy_attachment.lab]
}

# ---------- One build agent per trainee ----------
resource "aws_instance" "agent" {
  for_each                    = local.trainees
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.agent_instance_type
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.agent.id]
  key_name                    = aws_key_pair.ssh.key_name
  iam_instance_profile        = aws_iam_instance_profile.lab.name
  associate_public_ip_address = true # outbound internet for packages; nothing is open inbound from outside

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }
  metadata_options {
    http_tokens = "required"
  }

  user_data = templatefile("${path.module}/user-data/bootstrap.sh.tftpl", {
    host_name        = "${each.key}-agent"
    role             = "agent"
    lab              = var.prefix
    region           = var.region
    kit_s3_uri       = var.kit_s3_uri
    agent_public_key = trimspace(tls_private_key.agent.public_key_openssh)
  })

  tags = {
    Name  = "agent-${each.key}"
    Owner = each.key
    Role  = "agent" # Prometheus scrapes the sample app on every Role=agent server
  }
  depends_on = [aws_iam_role_policy_attachment.lab]
}

# ---------- The Jenkins script that registers the agents, users and folders ----------
resource "local_sensitive_file" "jenkins_setup" {
  filename = "${path.module}/jenkins-class-setup.groovy"
  content = templatefile("${path.module}/user-data/jenkins-class-setup.groovy.tftpl", {
    agent_private_key = trimspace(tls_private_key.agent.private_key_pem)
    agents            = { for n, a in aws_instance.agent : n => a.private_ip }
    sonar_url         = "http://${aws_instance.tools.private_ip}:9000"
    art_url           = var.create_artifactory ? "http://${aws_instance.artifactory[0].private_ip}:8082/artifactory" : ""
    prometheus_url    = var.create_monitoring ? "http://${aws_instance.monitoring[0].private_ip}:9090" : ""
    grafana_url       = var.create_monitoring ? "http://${aws_instance.monitoring[0].private_ip}:3000" : ""
  })
  file_permission = "0600"
}
