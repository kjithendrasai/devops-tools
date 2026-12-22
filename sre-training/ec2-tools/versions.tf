terraform {
  required_version = ">= 1.6"
  required_providers {
    aws   = { source = "hashicorp/aws", version = "~> 6.0" }
    tls   = { source = "hashicorp/tls", version = "~> 4.0" }
    local = { source = "hashicorp/local", version = "~> 2.5" }
  }
}

# No keys in code: the provider uses the credentials from `aws configure`
provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project = "devops-sre-lab"
      Lab     = var.prefix
    }
  }
}
