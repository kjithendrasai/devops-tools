variable "prefix" {
  description = "Start of every shared resource name (servers, keys, firewalls, role)."
  type        = string
  default     = "class"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,15}$", var.prefix))
    error_message = "Use lowercase letters, digits and dashes."
  }
}

variable "trainees" {
  description = "One Jenkins build agent, Jenkins user and folder per name, e.g. [\"trainer\", \"user1\", \"user2\"]. The name is also the agent label."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for n in var.trainees : can(regex("^[a-z][a-z0-9-]{1,20}$", n))])
    error_message = "Trainee names: lowercase letters, digits and dashes, e.g. user5."
  }
}

variable "region" {
  description = "AWS region: Asia Pacific (Hyderabad)"
  type        = string
  default     = "ap-south-2"
}

variable "allowed_cidr" {
  description = "Who may reach Jenkins, SonarQube, Artifactory and RDP from the internet. 0.0.0.0/0 = anyone."
  type        = string
  default     = "0.0.0.0/0"
}

variable "kit_s3_uri" {
  description = "Where every Linux server downloads the lab kit at first boot."
  type        = string
  default     = "s3://devops-sre-lab-03/kit/DevOps_SRE_Lab_Kit.zip"
}

variable "tools_instance_type" {
  description = "Shared Jenkins controller + SonarQube server. t3.medium = 2 vCPU, 4 GB."
  type        = string
  default     = "t3.medium"
}

variable "agent_instance_type" {
  description = "Build agent per trainee. t3.small = 2 vCPU, 2 GB. Use t3.medium on Kubernetes days if Kind is slow."
  type        = string
  default     = "t3.small"
}

variable "create_artifactory" {
  description = "true = create the shared Artifactory server."
  type        = bool
  default     = true
}

variable "artifactory_instance_type" {
  description = "Artifactory server. JFrog asks for 4 GB, so t3.medium."
  type        = string
  default     = "t3.medium"
}

variable "create_monitoring" {
  description = "true = create the shared monitoring server (Prometheus, Grafana, Alertmanager)."
  type        = bool
  default     = true
}

variable "monitoring_instance_type" {
  description = "Monitoring server. t3.small = 2 vCPU, 2 GB, enough for a class of 30."
  type        = string
  default     = "t3.small"
}

variable "windows_users" {
  description = "One Windows desktop per name, for people whose network blocks the lab ports. Usually just the trainer."
  type        = list(string)
  default     = ["trainer"]
  validation {
    condition     = alltrue([for n in var.windows_users : can(regex("^[a-z][a-z0-9-]{1,20}$", n))])
    error_message = "Lowercase letters, digits and dashes."
  }
}

variable "windows_instance_type" {
  description = "Windows desktop size. t3.small (2 GB) runs Edge smoothly; t3.micro (1 GB) works but is slow."
  type        = string
  default     = "t3.small"
}
