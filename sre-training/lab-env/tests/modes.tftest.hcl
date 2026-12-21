mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["ap-south-2a", "ap-south-2b"] }
  }
  mock_data "aws_ssm_parameter" {
    defaults = { value = "ami-0123456789abcdef0" }
  }
  mock_data "aws_subnet" {
    defaults = { vpc_id = "vpc-shared0000000001" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
}

variables {
  region       = "ap-south-2"
  owner        = "trainer"
  allowed_cidr = "203.0.113.10/32"
}

run "trainer_own_network" {
  command = plan
  assert {
    condition     = length(aws_vpc.lab) == 1 && length(aws_subnet.public) == 1
    error_message = "trainer should get its own VPC and subnet"
  }
  assert {
    condition     = length(aws_instance.host) == 2 && aws_instance.host["tools"].instance_type == "t2.medium"
    error_message = "two t2.medium hosts expected"
  }
}

run "trainee_shared_tools_only" {
  command = plan
  variables {
    owner            = "user23"
    shared_subnet_id = "subnet-0abc123def4567890"
    host_roles       = ["tools"]
  }
  assert {
    condition     = length(aws_vpc.lab) == 0 && length(aws_internet_gateway.lab) == 0 && length(aws_subnet.public) == 0
    error_message = "trainee must not create a VPC"
  }
  assert {
    condition     = keys(aws_instance.host) == ["tools"] && aws_instance.host["tools"].subnet_id == "subnet-0abc123def4567890"
    error_message = "one tools host in the shared subnet expected"
  }
  assert {
    condition     = aws_security_group.lab.vpc_id == "vpc-shared0000000001"
    error_message = "security group must be in the shared VPC"
  }
}

run "bad_role_rejected" {
  command = plan
  variables {
    host_roles = ["jenkins"]
  }
  expect_failures = [var.host_roles]
}
