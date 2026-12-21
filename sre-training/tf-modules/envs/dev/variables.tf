variable "region" {
  type    = string
  default = "us-east-1"
}

variable "owner" {
  description = "Trainee id, passed by Jenkins (-var owner=...)"
  type        = string
}

variable "env" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

variable "public_subnet_cidrs" {
  type = list(string)
}

variable "instance_type" {
  type    = string
  default = "t2.micro"
}

variable "allowed_cidr" {
  description = "Who may open the demo web page (your /32)"
  type        = string
}
