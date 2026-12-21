#!/bin/bash
# Install Trivy from the official apt repository. Run with: sudo bash tools/install-trivy.sh
set -euo pipefail
apt-get install -y wget gnupg
wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | gpg --dearmor --yes -o /usr/share/keyrings/trivy.gpg
echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" \
  > /etc/apt/sources.list.d/trivy.list
apt-get update -y
apt-get install -y trivy
trivy --version
