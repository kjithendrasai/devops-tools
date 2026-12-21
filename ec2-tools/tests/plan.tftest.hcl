mock_provider "aws" {
  mock_data "aws_vpc" { defaults = { id = "vpc-123" } }
  mock_data "aws_subnets" { defaults = { ids = ["subnet-b", "subnet-a"] } }
  mock_data "aws_ami" { defaults = { id = "ami-123" } }
  mock_data "aws_iam_policy_document" { defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" } }
}
mock_provider "tls" {}
mock_provider "local" {}

run "creates_named_resources" {
  command = apply
  variables { owner = "user23" }
  assert {
    condition     = aws_instance.tools.instance_type == "t3.medium" && aws_instance.tools.subnet_id == "subnet-a"
    error_message = "instance type or subnet wrong"
  }
  assert {
    condition     = aws_security_group.tools.name == "user23-tools-sg" && aws_key_pair.ssh.key_name == "user23-key"
    error_message = "names must start with owner"
  }
  assert {
    condition     = length(aws_security_group.tools.ingress) == 3
    error_message = "expected 3 inbound rules"
  }
}

run "rejects_bad_owner" {
  command = plan
  variables { owner = "User-23" }
  expect_failures = [var.owner]
}
