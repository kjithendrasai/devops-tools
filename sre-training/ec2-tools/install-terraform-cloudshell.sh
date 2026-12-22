#!/bin/bash
# Install Terraform into ~/bin inside AWS CloudShell (persists between sessions).
set -euo pipefail
VER=$(curl -fsSL https://checkpoint-api.hashicorp.com/v1/check/terraform | python3 -c 'import sys,json; print(json.load(sys.stdin)["current_version"])')
echo "Installing Terraform $VER"
mkdir -p "$HOME/bin"
curl -fsSL "https://releases.hashicorp.com/terraform/$VER/terraform_${VER}_linux_amd64.zip" -o /tmp/terraform.zip
unzip -o -q /tmp/terraform.zip -d "$HOME/bin"
grep -q 'HOME/bin' "$HOME/.bashrc" || echo 'export PATH=$HOME/bin:$PATH' >> "$HOME/.bashrc"
export PATH="$HOME/bin:$PATH"
terraform version
