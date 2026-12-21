variable "name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "ingress_rules" {
  description = "Inbound rules keyed by a short name"
  type = map(object({
    port = number
    cidr = string
  }))
}

resource "aws_security_group" "this" {
  name        = "${var.name}-sg"
  description = "Managed by Terraform (Jenkins pipeline lab)"
  vpc_id      = var.vpc_id
  tags        = { Name = "${var.name}-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each          = var.ingress_rules
  security_group_id = aws_security_group.this.id
  description       = each.key
  cidr_ipv4         = each.value.cidr
  ip_protocol       = "tcp"
  from_port         = each.value.port
  to_port           = each.value.port
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.this.id
  description       = "all outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

output "sg_id" {
  value = aws_security_group.this.id
}
