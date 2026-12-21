# ~/sre-training/infra/main.tf
module "network" {
  source = "./modules/network"
  name   = var.owner
}

data "aws_ssm_parameter" "ami" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

resource "aws_instance" "demo" {
  ami                         = data.aws_ssm_parameter.ami.value
  instance_type               = var.instance_type
  subnet_id                   = module.network.subnet_id
  vpc_security_group_ids      = [module.network.sg_id]
  associate_public_ip_address = false
  root_block_device {
    encrypted   = true
    volume_type = "gp3"
    volume_size = 10
  }
  metadata_options { http_tokens = "required" }
  tags = { Name = "${var.owner}-demo" }
}

resource "aws_s3_bucket" "lab" {
  bucket = var.lab_bucket
}

resource "aws_s3_bucket_public_access_block" "lab" {
  bucket                  = aws_s3_bucket.lab.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "instance_id" { value = aws_instance.demo.id }
output "vpc_id" { value = module.network.vpc_id }
output "lab_bucket" { value = aws_s3_bucket.lab.id }
