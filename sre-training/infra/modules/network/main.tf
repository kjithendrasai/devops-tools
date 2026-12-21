# ~/sre-training/infra/modules/network/main.tf
variable "name" { type = string }

resource "aws_vpc" "lab" {
  cidr_block           = "10.40.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "${var.name}-vpc" }
}

resource "aws_subnet" "lab" {
  vpc_id     = aws_vpc.lab.id
  cidr_block = "10.40.1.0/24"
  tags       = { Name = "${var.name}-private" }
}

resource "aws_route_table" "lab" {
  vpc_id = aws_vpc.lab.id
}

resource "aws_route_table_association" "lab" {
  subnet_id      = aws_subnet.lab.id
  route_table_id = aws_route_table.lab.id
}

resource "aws_security_group" "lab" {
  name        = "${var.name}-demo-sg"
  description = "Isolated demo instance; no inbound rules"
  vpc_id      = aws_vpc.lab.id
}

output "vpc_id" { value = aws_vpc.lab.id }
output "subnet_id" { value = aws_subnet.lab.id }
output "sg_id" { value = aws_security_group.lab.id }
