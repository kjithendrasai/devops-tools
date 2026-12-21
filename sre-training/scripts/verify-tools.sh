#!/bin/bash
# Smoke test: checks that the tools installed on this host are running.
# Run on the tools host and on the lab host: bash scripts/verify-tools.sh
# Prints PASS / FAIL / SKIP for each check and exits 1 if anything failed.
set -uo pipefail
fail=0
pass() { printf '  PASS  %s\n' "$1"; }
bad()  { printf '  FAIL  %s  (%s)\n' "$1" "$2"; fail=1; }
skip() { printf '  SKIP  %s  (not installed here)\n' "$1"; }
http() { curl -s -o /dev/null -m 5 -w '%{http_code}' "$1"; }

echo "Host: $(hostname)   Memory: $(free -m | awk '/Mem:/{print $2" MB"}')   CPUs: $(nproc)"
echo "== Base tools"
for c in aws terraform docker git python3 jq; do
  command -v "$c" >/dev/null && pass "$c: $($c --version 2>&1 | head -1)" || bad "$c" "not on PATH"
done
docker info >/dev/null 2>&1 && pass "docker daemon reachable without sudo" || bad "docker daemon" "run newgrp docker or log in again"
aws sts get-caller-identity --query Arn --output text >/dev/null 2>&1 && pass "AWS identity: $(aws sts get-caller-identity --query Arn --output text)" || bad "AWS identity" "no instance role or credentials"

echo "== Jenkins (tools host)"
if [ -f /usr/share/java/jenkins.war ]; then
  systemctl is-active --quiet jenkins && pass "jenkins service active" || bad "jenkins service" "sudo systemctl status jenkins"
  code=$(http http://localhost:8080/login); [ "$code" = 200 ] && pass "Jenkins answers on :8080" || bad "Jenkins on :8080" "HTTP $code"
  id -nG jenkins 2>/dev/null | grep -qw docker && pass "jenkins user is in the docker group" || bad "jenkins docker group" "sudo usermod -aG docker jenkins && sudo systemctl restart jenkins"
else skip "Jenkins"; fi

echo "== Trivy"
command -v trivy >/dev/null && pass "trivy: $(trivy --version 2>/dev/null | head -1)" || skip "Trivy"

echo "== SonarQube (tools host)"
if docker ps --format '{{.Image}}' 2>/dev/null | grep -q sonarqube; then
  st=$(curl -s -m 5 http://localhost:9000/api/system/status | grep -o '"status":"[A-Z_]*"' | cut -d'"' -f4)
  [ "$st" = UP ] && pass "SonarQube status UP" || bad "SonarQube" "status ${st:-no answer}; wait 2 min or check docker compose logs"
  command -v sonar-scanner >/dev/null && pass "sonar-scanner: $(sonar-scanner --version 2>/dev/null | grep -o 'SonarScanner CLI [0-9.]*' | head -1)" || bad "sonar-scanner" "sudo bash tools/install-sonar-scanner.sh"
else skip "SonarQube"; fi

echo "== Artifactory (tools host)"
if docker ps --format '{{.Image}}' 2>/dev/null | grep -q artifactory; then
  r=$(curl -s -m 5 http://localhost:8082/artifactory/api/system/ping)
  [ "$r" = OK ] && pass "Artifactory ping OK" || bad "Artifactory" "ping answered '${r:-nothing}'; first start takes 2 to 4 min"
else skip "Artifactory"; fi

echo "== Kubernetes tools (lab host)"
if command -v kubectl >/dev/null; then
  pass "kubectl: $(kubectl version --client 2>/dev/null | head -1)"
  for c in kind helm k6; do command -v $c >/dev/null && pass "$c installed" || bad "$c" "sudo bash tools/install-k8s-tools.sh"; done
  if kubectl get nodes >/dev/null 2>&1; then
    nr=$(kubectl get nodes --no-headers | grep -vc ' Ready ')
    [ "$nr" = 0 ] && pass "cluster nodes Ready ($(kubectl config current-context))" || bad "cluster nodes" "$nr node(s) not Ready"
  else skip "Kubernetes cluster"; fi
else skip "Kubernetes tools"; fi

echo "== GitLab Runner (lab host)"
command -v gitlab-runner >/dev/null && { sudo -n gitlab-runner verify >/dev/null 2>&1 && pass "gitlab-runner verify" || bad "gitlab-runner" "sudo gitlab-runner verify"; } || skip "GitLab Runner"

echo
[ $fail = 0 ] && echo "All checks passed." || echo "Some checks failed: fix the FAIL lines above."
exit $fail
