# ~/sre-training/infra/versions.tf  (Session 1: local state, no backend yet)
terraform {
  required_version = ">= 1.10, < 2.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "sre-training", Owner = var.owner }
  }
}

variable "region" { type = string }
variable "owner" { type = string }
variable "lab_bucket" { type = string }
variable "instance_type" {
  type    = string
  default = "t2.micro"
}
