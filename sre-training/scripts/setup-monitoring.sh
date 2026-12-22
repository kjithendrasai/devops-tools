#!/bin/bash
# Start the class monitoring stack (Prometheus, Alertmanager, Grafana) on this server.
# setup-ec2.sh monitoring runs it for you. To run it by hand:
#   sudo bash sre-training/scripts/setup-monitoring.sh [lab-tag] [region]
# lab-tag is the Terraform prefix (default: class). Prometheus finds every running
# EC2 server tagged Lab=<lab-tag> in the region, so new agents show up by themselves.
# Needs Docker with Compose, and an instance role that may call ec2:DescribeInstances.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run it with sudo: sudo bash $0"; exit 1; }
KIT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DEST=/opt/lab-monitoring

imds() {
  local t; t=$(curl -fs -m 2 -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 60" || true)
  curl -fs -m 2 -H "X-aws-ec2-metadata-token: $t" "http://169.254.169.254/latest/$1" || true
}
LAB="${1:-${LAB_TAG:-}}"
if [ -z "$LAB" ]; then LAB=$(imds meta-data/tags/instance/Lab); fi
LAB="${LAB:-class}"
REGION="${2:-${AWS_REGION:-}}"
if [ -z "$REGION" ]; then REGION=$(imds meta-data/placement/region); fi
REGION="${REGION:-ap-south-2}"
echo "Monitoring servers tagged Lab=$LAB in $REGION"

command -v docker >/dev/null || { echo "Docker is missing: run setup-ec2.sh monitoring instead"; exit 1; }
docker compose version >/dev/null || { echo "Docker Compose is missing: run setup-ec2.sh monitoring instead"; exit 1; }

install -d "$DEST"
cp -r "$KIT_DIR/monitoring/stack/." "$DEST/"
sed -e "s/__REGION__/$REGION/g" -e "s/__LAB__/$LAB/g" "$DEST/prometheus.yml.template" > "$DEST/prometheus.yml"
chmod -R a+rX "$DEST"

cd "$DEST"
docker compose pull -q
docker compose up -d
# Reload Prometheus in case it was already running with an older file
curl -s -X POST -m 5 http://localhost:9090/-/reload >/dev/null || true

echo "Waiting for Prometheus and Grafana..."
for i in $(seq 1 60); do
  if curl -fs -m 2 http://localhost:9090/-/ready >/dev/null && curl -fs -m 2 http://localhost:3000/api/health >/dev/null; then
    echo "Prometheus, Alertmanager and Grafana are running."
    IP=$(imds meta-data/public-ipv4); IP=${IP:-<public IP>}
    echo "Grafana:      http://$IP:3000   (admin / admin, change it at first sign-in)"
    echo "Prometheus:   http://$IP:9090   (Status > Targets shows every server it scrapes)"
    echo "Alertmanager: http://$IP:9093"
    echo "Logins for trainees: bash $KIT_DIR/scripts/grafana-users.sh http://$IP:3000 user1 user2 ..."
    exit 0
  fi
  sleep 3
done
echo "Not ready after 3 minutes. See: cd $DEST && sudo docker compose ps && sudo docker compose logs --tail 50"
exit 1
