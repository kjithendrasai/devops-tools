variable "owner" {
  description = "Your lab name, lowercase, e.g. user23. Every resource name starts with it."
  type        = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,20}$", var.owner))
    error_message = "Use lowercase letters, digits and dashes, e.g. user23."
  }
}

variable "region" {
  description = "AWS region: Asia Pacific (Hyderabad)"
  type        = string
  default     = "ap-south-2"
}

variable "instance_type" {
  description = "t3.medium = 2 vCPU, 4 GB: enough for Jenkins and SonarQube together"
  type        = string
  default     = "t3.medium"
}

variable "disk_gb" {
  description = "Root disk size. Docker images for SonarQube and Jenkins builds need about 10 GB."
  type        = number
  default     = 30
}

variable "allowed_cidr" {
  description = "Who may reach SSH, Jenkins and SonarQube. 0.0.0.0/0 = anyone (public)."
  type        = string
  default     = "0.0.0.0/0"
}
