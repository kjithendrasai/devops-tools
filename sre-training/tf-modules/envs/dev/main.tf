data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "me" {}

locals {
  name = "${var.owner}-${var.env}"
  azs  = slice(data.aws_availability_zones.available.names, 0, length(var.public_subnet_cidrs))
}

module "vpc" {
  source              = "../../modules/vpc"
  name                = local.name
  cidr                = var.vpc_cidr
  public_subnet_cidrs = var.public_subnet_cidrs
  azs                 = local.azs
}

module "web_sg" {
  source = "../../modules/security-group"
  name   = "${local.name}-web"
  vpc_id = module.vpc.vpc_id
  ingress_rules = {
    http = { port = 80, cidr = var.allowed_cidr }
  }
}

module "web" {
  source             = "../../modules/ec2"
  name               = "${local.name}-web"
  instance_type      = var.instance_type
  subnet_id          = module.vpc.public_subnet_ids[0]
  security_group_ids = [module.web_sg.sg_id]
  user_data          = templatefile("${path.module}/web-user-data.sh", { owner = var.owner, env = var.env })
}

module "artifacts" {
  source      = "../../modules/s3"
  bucket_name = "${local.name}-artifacts-${data.aws_caller_identity.me.account_id}"
  versioning  = true
}
