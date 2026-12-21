#!/bin/bash
# Install kubectl, Kind, Helm and k6 on the lab host. Run with: sudo bash tools/install-k8s-tools.sh
# Uses the latest stable releases; write the versions printed at the end into your notes.
set -euo pipefail
cd /tmp
# kubectl (latest stable, checksum verified)
KVER=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
curl -fsSLO "https://dl.k8s.io/release/$KVER/bin/linux/amd64/kubectl"
curl -fsSLO "https://dl.k8s.io/release/$KVER/bin/linux/amd64/kubectl.sha256"
echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check
install -m 0755 kubectl /usr/local/bin/kubectl
# Kind (latest GitHub release)
curl -fsSL -o kind https://github.com/kubernetes-sigs/kind/releases/latest/download/kind-linux-amd64
install -m 0755 kind /usr/local/bin/kind
# Helm 3 (official install script)
curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3
bash get_helm.sh
# k6 (Grafana apt repository)
curl -fsSL https://dl.k6.io/key.gpg | gpg --dearmor --yes -o /usr/share/keyrings/k6-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/k6-archive-keyring.gpg] https://dl.k6.io/deb stable main" \
  > /etc/apt/sources.list.d/k6.list
apt-get update -y && apt-get install -y k6
echo "---- installed versions ----"
kubectl version --client
kind version
helm version --short
k6 version
