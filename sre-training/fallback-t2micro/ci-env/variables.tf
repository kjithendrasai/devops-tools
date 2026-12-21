variable "region" {
  description = "AWS region for the lab"
  type        = string
  default     = "us-east-1"
}

variable "owner" {
  description = "Your unique id (lower case letters and digits), used in names and tags"
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{2,15}$", var.owner))
    error_message = "owner must be 3-16 lower-case letters/digits and start with a letter."
  }
}

variable "allowed_cidr" {
  description = "Your LAPTOP's public IP as a /32 (open https://checkip.amazonaws.com on the laptop, not in CloudShell)."
  type        = string
  validation {
    condition     = can(cidrhost(var.allowed_cidr, 0)) && var.allowed_cidr != "0.0.0.0/0"
    error_message = "allowed_cidr must be a valid CIDR such as 203.0.113.10/32, not 0.0.0.0/0."
  }
}

variable "instance_type" {
  description = "The CI host size. t2.micro is the only size allowed today; change it once a bigger one is approved."
  type        = string
  default     = "t2.micro"
}

variable "root_volume_gb" {
  description = "Root disk size (the AWS free tier covers 30 GB)"
  type        = number
  default     = 30
}

variable "key_name" {
  description = "Optional EC2 key pair name for SSH. Leave null to use Session Manager only."
  type        = string
  default     = null
}

variable "lab_ports" {
  description = "Ports opened to allowed_cidr"
  type        = map(number)
  default = {
    ssh     = 22
    jenkins = 8080
  }
}
