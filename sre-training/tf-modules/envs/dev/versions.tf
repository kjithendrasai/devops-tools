terraform {
  required_version = ">= 1.10, < 2.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {} # bucket, key and region come from -backend-config in the Jenkinsfile
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project     = "sre-training"
      Owner       = var.owner
      Environment = var.env
      ManagedBy   = "jenkins-terraform"
    }
  }
}
