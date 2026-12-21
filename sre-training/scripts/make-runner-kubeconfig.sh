#!/bin/bash
# Build a kubeconfig for the gitlab-runner user that can only use the gitlab-deployer service account.
# Run as ubuntu on the lab host after: kubectl apply -f k8s/runner-rbac.yaml
set -euo pipefail
SERVER=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}')
CA=$(kubectl config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')
TOKEN=$(kubectl -n lab-ci create token gitlab-deployer --duration=72h)
OUT=$(mktemp)
cat > "$OUT" <<KCFG
apiVersion: v1
kind: Config
clusters:
- name: kind-sre
  cluster:
    server: $SERVER
    certificate-authority-data: $CA
users:
- name: gitlab-deployer
  user:
    token: $TOKEN
contexts:
- name: deployer@kind-sre
  context:
    cluster: kind-sre
    user: gitlab-deployer
    namespace: lab-ci
current-context: deployer@kind-sre
KCFG
sudo install -d -o gitlab-runner -g gitlab-runner -m 700 /home/gitlab-runner/.kube
sudo install -o gitlab-runner -g gitlab-runner -m 600 "$OUT" /home/gitlab-runner/.kube/config
rm -f "$OUT"
sudo -u gitlab-runner kubectl auth can-i create deployments -n lab-ci    # expect yes
sudo -u gitlab-runner kubectl auth can-i create deployments -n lab-dev   # expect no
