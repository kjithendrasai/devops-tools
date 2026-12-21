# ---------- lookups ----------
data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

locals {
  name = "micro-${var.owner}"
  az   = data.aws_availability_zones.available.names[0]
}

# ---------- network ----------
resource "aws_vpc" "lab" {
  cidr_block           = "10.50.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "${local.name}-vpc" }
}

resource "aws_internet_gateway" "lab" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "${local.name}-igw" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = "10.50.1.0/24"
  availability_zone       = local.az
  map_public_ip_on_launch = true
  tags                    = { Name = "${local.name}-public" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.lab.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.lab.id
  }
  tags = { Name = "${local.name}-public-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# ---------- security group ----------
resource "aws_security_group" "lab" {
  name        = "${local.name}-sg"
  description = "Lab hosts: tool ports from allowed_cidr only"
  vpc_id      = aws_vpc.lab.id
  tags        = { Name = "${local.name}-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "from_trainee" {
  for_each          = var.lab_ports
  security_group_id = aws_security_group.lab.id
  description       = "${each.key} from trainee"
  cidr_ipv4         = var.allowed_cidr
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
}

resource "aws_vpc_security_group_ingress_rule" "between_hosts" {
  security_group_id            = aws_security_group.lab.id
  description                  = "All traffic between lab hosts"
  referenced_security_group_id = aws_security_group.lab.id
  ip_protocol                  = "-1"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.lab.id
  description       = "Outbound for packages, images, APIs"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ---------- IAM role for both hosts ----------
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lab_host" {
  name               = "${local.name}-host-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

# Session Manager access plus what the course labs create: EC2/VPC, S3, ECR, SSM AMI lookups.
locals {
  host_policies = [
    "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore",
    "arn:aws:iam::aws:policy/AmazonEC2FullAccess",
    "arn:aws:iam::aws:policy/AmazonVPCFullAccess",
    "arn:aws:iam::aws:policy/AmazonS3FullAccess",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser",
  ]
}

resource "aws_iam_role_policy_attachment" "lab_host" {
  for_each   = toset(local.host_policies)
  role       = aws_iam_role.lab_host.name
  policy_arn = each.value
}

resource "aws_iam_instance_profile" "lab_host" {
  name = "${local.name}-host-profile"
  role = aws_iam_role.lab_host.name
}

# ---------- hosts ----------
locals {
  hosts = {
    ci = var.instance_type
  }
}

resource "aws_instance" "host" {
  for_each               = local.hosts
  ami                    = data.aws_ssm_parameter.ubuntu.value
  instance_type          = each.value
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.lab.id]
  iam_instance_profile   = aws_iam_instance_profile.lab_host.name
  key_name               = var.key_name

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_gb
    encrypted   = true
  }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2 # lets containers on the host reach the instance role
  }

  user_data = templatefile("${path.module}/user-data/base.sh", {
    host_role = each.key
    region    = var.region
    owner     = var.owner
  })
  user_data_replace_on_change = true

  tags = { Name = "${local.name}-${each.key}" }

  depends_on = [aws_iam_role_policy_attachment.lab_host]
}
