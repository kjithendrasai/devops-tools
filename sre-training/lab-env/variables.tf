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
  description = "Your LAPTOP's public IP as a /32 (open https://checkip.amazonaws.com on the laptop, not in CloudShell). Only this CIDR can reach the lab ports."
  type        = string
  validation {
    condition     = can(cidrhost(var.allowed_cidr, 0)) && var.allowed_cidr != "0.0.0.0/0"
    error_message = "allowed_cidr must be a valid CIDR such as 203.0.113.10/32, not 0.0.0.0/0."
  }
}

variable "tools_instance_type" {
  description = "Jenkins + SonarQube host. t2.medium (4 GB) is the largest size allowed in the lab accounts; Jenkins, SonarQube and a scan fit in 4 GB"
  type        = string
  default     = "t2.medium"
}

variable "lab_instance_type" {
  description = "Learner workstation: Terraform, Docker, Kind, Helm, GitLab Runner (t2.medium is the largest size allowed)"
  type        = string
  default     = "t2.medium"
}

variable "root_volume_gb" {
  description = "Root disk size for each host"
  type        = number
  default     = 50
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
    ssh        = 22
    http       = 80
    jenkins    = 8080
    sonarqube  = 9000
    artifactui = 8082
    artifactsv = 8081
    grafana    = 3000
    prometheus = 9090
    alertmgr   = 9093
    app        = 18080
    nodeport   = 30080
  }
}

variable "shared_subnet_id" {
  description = "Trainees: the class subnet id from the trainer's terraform output. Leave null to create your own VPC (trainer)."
  type        = string
  default     = null
}

variable "host_roles" {
  description = "Which hosts to create: tools (Jenkins, SonarQube), lab (Terraform, Docker, Kubernetes) or both"
  type        = list(string)
  default     = ["tools", "lab"]
  validation {
    condition     = length(var.host_roles) > 0 && alltrue([for r in var.host_roles : contains(["tools", "lab"], r)])
    error_message = "host_roles may contain only \"tools\" and \"lab\"."
  }
}
