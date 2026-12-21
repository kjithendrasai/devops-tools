#!/bin/bash
# Tune Jenkins for a 1 GB t2.micro. Run after tools/install-jenkins.sh:
#   sudo bash fallback-t2micro/jenkins-small-memory.sh
set -euo pipefail
swapon --show | grep -q . || { echo "No swap found: the CI host bootstrap adds 2 GB; check /var/log/lab-bootstrap.log"; exit 1; }
mkdir -p /etc/systemd/system/jenkins.service.d
cat > /etc/systemd/system/jenkins.service.d/override.conf <<'CONF'
[Service]
# 512 MB heap and the serial garbage collector keep Jenkins small on a 1 GB host
Environment="JAVA_OPTS=-Djava.awt.headless=true -Xmx512m -XX:+UseSerialGC"
CONF
systemctl daemon-reload
systemctl restart jenkins
sleep 20
systemctl --no-pager status jenkins | head -5
free -m
echo "Set the Built-In Node to 1 executor (Manage Jenkins > Nodes) so only one build runs at a time."
