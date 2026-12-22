mock_provider "aws" {
  mock_data "aws_vpc" { defaults = { id = "vpc-123", cidr_block = "172.31.0.0/16" } }
  mock_data "aws_subnets" { defaults = { ids = ["subnet-b", "subnet-a"] } }
  mock_data "aws_ami" { defaults = { id = "ami-123" } }
  mock_data "aws_iam_policy_document" { defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" } }
  mock_resource "aws_instance" { defaults = { private_ip = "172.31.5.10", public_ip = "16.0.0.1" } }
}
mock_provider "tls" {
  mock_resource "tls_private_key" {
    defaults = {
      public_key_openssh = "ssh-rsa AAAAtest jenkins"
      private_key_pem    = "-----BEGIN RSA PRIVATE KEY-----\nTEST\n-----END RSA PRIVATE KEY-----\n"
    }
  }
}
mock_provider "local" {}

run "class_of_three" {
  command = apply
  variables {
    trainees = ["trainer", "user1", "user2"]
  }
  assert {
    condition     = length(aws_instance.agent) == 3 && aws_instance.agent["user1"].instance_type == "t3.small"
    error_message = "one t3.small agent per trainee"
  }
  assert {
    condition     = aws_instance.agent["user2"].tags.Name == "agent-user2" && strcontains(aws_instance.agent["user2"].user_data, "setup-ec2.sh agent") && strcontains(aws_instance.agent["user2"].user_data, "ssh-rsa AAAAtest")
    error_message = "agent boot script must install the agent role and authorize the controller key"
  }
  assert {
    condition     = aws_instance.tools.instance_type == "t3.medium" && strcontains(aws_instance.tools.user_data, "setup-ec2.sh all") && !strcontains(aws_instance.tools.user_data, "authorized_keys")
    error_message = "tools server runs role all and has no agent key"
  }
  assert {
    condition     = length(aws_instance.artifactory) == 1 && length(aws_instance.windows) == 1 && aws_instance.windows["trainer"].tags.Name == "trainer-win"
    error_message = "shared Artifactory and one Windows desktop for the trainer"
  }
  assert {
    condition     = strcontains(local_sensitive_file.jenkins_setup.content, "['user1', '172.31.5.10']") && strcontains(local_sensitive_file.jenkins_setup.content, "BEGIN RSA PRIVATE KEY")
    error_message = "Jenkins setup script must list the agents and carry the key"
  }
  assert {
    condition     = strcontains(aws_instance.windows["trainer"].user_data, "http://172.31.5.10:8080") && strcontains(aws_instance.windows["trainer"].user_data, ":8082")
    error_message = "Windows shortcuts"
  }
  assert {
    condition     = length(aws_instance.monitoring) == 1 && aws_instance.monitoring[0].instance_type == "t3.small" && strcontains(aws_instance.monitoring[0].user_data, "setup-ec2.sh monitoring") && strcontains(aws_instance.monitoring[0].user_data, "LAB_TAG=class") && aws_instance.monitoring[0].metadata_options[0].http_put_response_hop_limit == 2
    error_message = "monitoring server runs role monitoring and lets Prometheus in Docker reach the instance role"
  }
  assert {
    condition     = aws_instance.agent["user1"].tags.Role == "agent" && aws_instance.agent["user1"].tags.Owner == "user1" && aws_instance.tools.tags.Role == "tools" && aws_instance.artifactory[0].tags.Role == "artifactory" && aws_instance.windows["trainer"].tags.Role == "windows"
    error_message = "Role and Owner tags drive Prometheus discovery and the owner label"
  }
  assert {
    condition     = strcontains(local_sensitive_file.jenkins_setup.content, "LAB_GRAFANA_URL', 'http://172.31.5.10:3000'") && strcontains(local_sensitive_file.jenkins_setup.content, "LAB_PROMETHEUS_URL', 'http://172.31.5.10:9090'")
    error_message = "Jenkins knows where Grafana and Prometheus are"
  }
  assert {
    condition     = strcontains(aws_instance.windows["trainer"].user_data, "Grafana\" \"http://172.31.5.10:3000") && strcontains(aws_instance.artifactory[0].user_data, "node-exporter")
    error_message = "Grafana shortcut on the desktop and node exporter on Artifactory"
  }
  assert {
    condition     = contains([for r in aws_security_group.monitoring[0].ingress : r.from_port], 3000) && contains([for r in aws_security_group.artifactory[0].ingress : r.from_port], 9100)
    error_message = "Grafana open to allowed_cidr; node exporter reachable on Artifactory"
  }
}

run "no_artifactory_no_windows" {
  command = plan
  variables {
    trainees           = ["user5"]
    create_artifactory = false
    create_monitoring  = false
    windows_users      = []
  }
  assert {
    condition     = length(aws_instance.artifactory) == 0 && length(aws_instance.windows) == 0 && length(aws_instance.monitoring) == 0
    error_message = "optional servers skipped"
  }
}

run "rejects_bad_name" {
  command = plan
  variables { trainees = ["User-5"] }
  expect_failures = [var.trainees]
}
