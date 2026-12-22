#!/bin/bash
# Set up an EC2 instance you already launched (for example a t3.medium or t2.medium)
# as the lab's tools host, in one run. Works on Ubuntu 22.04 / 24.04 and Amazon Linux 2023.
#
# Installs: 2 GB swap, the kernel settings SonarQube needs, Docker + Compose, Java 21,
# Jenkins (small heap), Trivy, SonarScanner, Terraform, AWS CLI, and starts SonarQube in Docker.
#
# Run from the unzipped kit:   sudo bash sre-training/scripts/setup-ec2.sh [all|jenkins|sonar|agent|monitoring]
#   all     (default) Jenkins controller, SonarQube and the build tools on one host
#   jenkins Jenkins, Trivy, Terraform, SonarScanner, AWS CLI (no SonarQube server)
#   sonar   SonarQube + PostgreSQL only
#   agent   a Jenkins build agent: Java, Docker, Trivy, Terraform, SonarScanner, AWS CLI, user jenkins
#   monitoring  Prometheus, Grafana and Alertmanager in Docker (scripts/setup-monitoring.sh)
# Every role also runs the Prometheus node exporter on port 9100.
# Safe to run again: each step skips what is already there.
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "Run it with sudo: sudo bash $0"; exit 1; }

KIT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ROLE="${1:-all}"
case "$ROLE" in all|jenkins|sonar|agent|monitoring) ;; *) echo "Role must be all, jenkins, sonar, agent or monitoring"; exit 1 ;; esac
want() { [ "$ROLE" = all ] || [ "$ROLE" = "$1" ]; }
# Build tools (Trivy, Terraform, AWS CLI, SonarScanner) go on Jenkins hosts and on agents
tools() { want jenkins || [ "$ROLE" = agent ]; }
LOG=/var/log/lab-setup.log
exec > >(tee -a "$LOG") 2>&1
step() { printf '\n===== %s =====\n' "$1"; }

. /etc/os-release
case "${ID}:${VERSION_ID}" in
  ubuntu:*)    OS=ubuntu; DEFAULT_USER=ubuntu ;;
  amzn:2023*)  OS=amzn;   DEFAULT_USER=ec2-user ;;
  *) echo "This script supports Ubuntu and Amazon Linux 2023. This host is: ${PRETTY_NAME}"; exit 1 ;;
esac
[ "$(uname -m)" = x86_64 ] || { echo "Needs an x86_64 instance (t2/t3). This one is $(uname -m)."; exit 1; }
# Users who should run docker without sudo: the AMI's default user and whoever ran sudo
LAB_USERS="$DEFAULT_USER ${SUDO_USER:-}"
echo "Role: $ROLE. Host: ${PRETTY_NAME}, $(nproc) CPUs, $(free -m | awk '/Mem:/{print $2}') MB memory. Log: $LOG"

step "1. Disk: use the whole EBS volume"
ROOT_PART=$(lsblk -lnpo NAME,MOUNTPOINT | awk '$2=="/"{print $1; exit}')
ROOT_DISK=/dev/$(lsblk -no PKNAME "$ROOT_PART" | head -1)
PART_NUM=$(cat "/sys/class/block/$(basename "$ROOT_PART")/partition" 2>/dev/null || echo "")
if [ -n "$PART_NUM" ] && command -v growpart >/dev/null; then
  if growpart "$ROOT_DISK" "$PART_NUM"; then
    if [ "$(findmnt -no FSTYPE /)" = xfs ]; then xfs_growfs -d /; else resize2fs "$ROOT_PART"; fi
  else
    echo "Partition already fills the disk."
  fi
fi
AVAIL_GB=$(df -BG --output=avail / | tail -1 | tr -dc '0-9')
echo "Free on /: ${AVAIL_GB} GB"
if [ "$AVAIL_GB" -lt 10 ]; then
  echo "Not enough disk: Jenkins, SonarQube and their images need about 10 GB free."
  echo "In the EC2 console: Volumes > this instance's volume > Actions > Modify volume > 30 GiB."
  echo "Wait a minute, then run this script again (it grows the disk by itself)."
  exit 1
fi

step "2. Swap (2 GB) and kernel settings for SonarQube"
if ! swapon --show | grep -q /swapfile; then
  [ -f /swapfile ] || fallocate -l 2G /swapfile 2>/dev/null || dd if=/dev/zero of=/swapfile bs=1M count=2048
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi
cat > /etc/sysctl.d/99-lab.conf <<'SYSCTL'
vm.swappiness=10
vm.max_map_count=524288
fs.file-max=131072
fs.inotify.max_user_watches=524288
fs.inotify.max_user_instances=512
SYSCTL
sysctl --system >/dev/null

step "3. Packages (Docker; for Jenkins hosts also Java 21, Jenkins, Trivy, Terraform)"
if [ "$OS" = ubuntu ]; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -y
  apt-get install -y ca-certificates curl gnupg unzip zip jq git wget python3 python3-venv python3-pip fontconfig openjdk-21-jre
  CODENAME=$VERSION_CODENAME
  install -m 0755 -d /etc/apt/keyrings
  # Docker
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $CODENAME stable" \
    > /etc/apt/sources.list.d/docker.list
  # Terraform
  curl -fsSL https://apt.releases.hashicorp.com/gpg | gpg --dearmor --yes -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
  echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $CODENAME main" \
    > /etc/apt/sources.list.d/hashicorp.list
  # Trivy
  curl -fsSL https://aquasecurity.github.io/trivy-repo/deb/public.key | gpg --dearmor --yes -o /usr/share/keyrings/trivy.gpg
  echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" \
    > /etc/apt/sources.list.d/trivy.list
  # Jenkins LTS (2026 signing key; falls back to the 2023 key if the new one is not published)
  curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key -o /usr/share/keyrings/jenkins-keyring.asc \
    || curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2023.key -o /usr/share/keyrings/jenkins-keyring.asc
  echo "deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
    > /etc/apt/sources.list.d/jenkins.list
  apt-get update -y
  PKGS="docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin"
  if tools; then PKGS="$PKGS terraform trivy"; fi
  if want jenkins; then PKGS="$PKGS jenkins"; fi
  apt-get install -y $PKGS
else
  dnf install -y --allowerasing git jq unzip zip wget tar gzip fontconfig dnf-plugins-core \
    java-21-amazon-corretto-headless docker
  # Docker Compose plugin (not packaged for Amazon Linux)
  if ! docker compose version >/dev/null 2>&1; then
    mkdir -p /usr/local/lib/docker/cli-plugins
    curl -fsSL https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64 \
      -o /usr/local/lib/docker/cli-plugins/docker-compose
    chmod +x /usr/local/lib/docker/cli-plugins/docker-compose
  fi
  # Terraform
  [ -f /etc/yum.repos.d/hashicorp.repo ] || dnf config-manager --add-repo https://rpm.releases.hashicorp.com/AmazonLinux/hashicorp.repo
  # Trivy
  cat > /etc/yum.repos.d/trivy.repo <<'REPO'
[trivy]
name=Trivy repository
baseurl=https://aquasecurity.github.io/trivy-repo/rpm/releases/$basearch/
gpgcheck=1
enabled=1
gpgkey=https://aquasecurity.github.io/trivy-repo/rpm/public.key
REPO
  # Jenkins LTS
  curl -fsSL https://pkg.jenkins.io/redhat-stable/jenkins.repo -o /etc/yum.repos.d/jenkins.repo
  rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io-2026.key \
    || rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io-2023.key
  if tools; then dnf install -y terraform trivy python3-pip; fi
  if want jenkins; then dnf install -y jenkins; fi
fi

step "4. Docker service and groups"
systemctl enable --now docker
if [ "$ROLE" = agent ] && ! id jenkins >/dev/null 2>&1; then
  useradd -m -s /bin/bash jenkins   # Jenkins connects to the agent as this user over SSH
fi
if [ "$ROLE" = agent ]; then install -d -o jenkins -g jenkins /home/jenkins/agent; fi
for u in $LAB_USERS jenkins; do
  if id "$u" >/dev/null 2>&1; then usermod -aG docker "$u"; fi
done

if tools; then
step "5. AWS CLI"
if ! command -v aws >/dev/null; then
  curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
  rm -rf /tmp/aws && unzip -q -o /tmp/awscliv2.zip -d /tmp && /tmp/aws/install --update
fi
aws --version

fi

if want jenkins; then
# 512 MB heap when Jenkins shares the host with SonarQube, 1 GB when it has the host to itself
HEAP=512m; [ "$ROLE" = jenkins ] && HEAP=1g
step "6. Jenkins: $HEAP heap"
mkdir -p /etc/systemd/system/jenkins.service.d
cat > /etc/systemd/system/jenkins.service.d/override.conf <<CONF
[Service]
Environment="JAVA_OPTS=-Djava.awt.headless=true -Xmx$HEAP -XX:+UseSerialGC"
CONF
systemctl daemon-reload
systemctl enable jenkins
systemctl restart jenkins
fi

if tools; then
step "7. SonarScanner"
command -v sonar-scanner >/dev/null || bash "$KIT_DIR/tools/install-sonar-scanner.sh"
if want jenkins; then systemctl restart jenkins; fi
fi

if want sonar; then
  step "8. SonarQube + PostgreSQL in Docker"
  docker compose -f "$KIT_DIR/tools/sonarqube/compose.yaml" up -d
fi

step "9. Prometheus node exporter (port 9100, read by the class monitoring server)"
if docker inspect node-exporter >/dev/null 2>&1; then
  docker start node-exporter >/dev/null
else
  docker run -d --name node-exporter --restart unless-stopped --net host --pid host \
    -v /:/host:ro,rslave prom/node-exporter:latest --path.rootfs=/host
fi

if [ "$ROLE" = monitoring ]; then
  step "10. Prometheus, Grafana and Alertmanager"
  bash "$KIT_DIR/scripts/setup-monitoring.sh"
fi

# The lab files belong to the login user, not root
if [ -n "${SUDO_USER:-}" ]; then chown -R "$SUDO_USER": "$KIT_DIR"; fi

step "Done"
TOKEN=$(curl -s -m 2 -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 60" || true)
IP=$(curl -s -m 2 -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/public-ipv4 || true)
IP=${IP:-<public IP>}
if want jenkins; then
  for i in $(seq 1 30); do [ -f /var/lib/jenkins/secrets/initialAdminPassword ] && break; sleep 4; done
  echo "Jenkins:   http://$IP:8080"
  # Print the first password only to a person at the terminal, not into boot logs others can read
  if [ -n "${SUDO_USER:-}" ]; then
    echo "           first password: $(cat /var/lib/jenkins/secrets/initialAdminPassword 2>/dev/null)"
  else
    echo "           first password: sudo cat /var/lib/jenkins/secrets/initialAdminPassword"
  fi
fi
if want sonar; then echo "SonarQube: http://$IP:9000   admin / admin, change it at first sign-in (ready in about 2 minutes)"; fi
if [ "$ROLE" = monitoring ]; then echo "Grafana:   http://$IP:3000   Prometheus: http://$IP:9090   Alertmanager: http://$IP:9093"; fi
if [ "$ROLE" = agent ]; then echo "Build agent ready: the Jenkins controller connects as user jenkins over SSH (folder /home/jenkins/agent)"; fi
echo "Setup finished for role: $ROLE"
if [ -n "${SUDO_USER:-}" ]; then
  echo "Next: type exit, connect again (so docker works without sudo), then:"
  echo "      cd $KIT_DIR && bash scripts/verify-tools.sh"
fi
