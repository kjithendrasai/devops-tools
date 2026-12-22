# ---------- Shared monitoring server: Prometheus, Grafana, Alertmanager ----------
# Prometheus finds every running server tagged Lab=<prefix> by itself (EC2 service discovery):
#   job node        node exporter on port 9100 of every Linux server
#   job sre-lab-app the sample app on port 8080 of every Role=agent server, labelled owner=<trainee>
# Grafana has two dashboards ready: "Lab servers" and "Sample app SLO".

resource "aws_security_group" "monitoring" {
  count       = var.create_monitoring ? 1 : 0
  name        = "${var.prefix}-monitoring-sg"
  description = "Grafana 3000, Prometheus 9090, Alertmanager 9093"
  vpc_id      = data.aws_vpc.default.id

  dynamic "ingress" {
    for_each = { grafana = 3000, prometheus = 9090, alertmanager = 9093 }
    content {
      description = "${ingress.key} from allowed_cidr"
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = [var.allowed_cidr]
    }
  }
  ingress {
    description = "All TCP from inside the VPC (Windows desktops, Jenkins, node exporter)"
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

resource "aws_instance" "monitoring" {
  count                       = var.create_monitoring ? 1 : 0
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.monitoring_instance_type
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.monitoring[0].id]
  key_name                    = aws_key_pair.ssh.key_name
  iam_instance_profile        = aws_iam_instance_profile.lab.name # ec2:DescribeInstances for service discovery
  associate_public_ip_address = true

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2         # Prometheus runs in a container and needs the role's credentials
    instance_metadata_tags      = "enabled" # setup-monitoring.sh can read its own Lab tag
  }

  user_data = templatefile("${path.module}/user-data/bootstrap.sh.tftpl", {
    host_name        = "${var.prefix}-monitoring"
    role             = "monitoring"
    lab              = var.prefix
    region           = var.region
    kit_s3_uri       = var.kit_s3_uri
    agent_public_key = ""
  })

  tags = {
    Name = "${var.prefix}-monitoring"
    Role = "monitoring"
  }
  depends_on = [aws_iam_role_policy_attachment.lab]
}
