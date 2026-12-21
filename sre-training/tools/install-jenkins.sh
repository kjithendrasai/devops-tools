#!/bin/bash
# Install Jenkins LTS on the tools host (Ubuntu 24.04). Run with: sudo bash tools/install-jenkins.sh
set -euo pipefail
apt-get update -y
apt-get install -y fontconfig openjdk-21-jre
java -version
# Jenkins LTS signing key (2026 key; see jenkins.io blog "repository signing keys changing", Dec 2025)
curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key | tee /usr/share/keyrings/jenkins-keyring.asc > /dev/null
echo "deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
  | tee /etc/apt/sources.list.d/jenkins.list > /dev/null
apt-get update -y
apt-get install -y jenkins
# Let pipelines run docker and use the tools installed on this host
usermod -aG docker jenkins
systemctl enable jenkins
systemctl restart jenkins
systemctl --no-pager status jenkins | head -5
echo "Initial admin password:"
cat /var/lib/jenkins/secrets/initialAdminPassword
