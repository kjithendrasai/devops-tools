#!/bin/bash
# t2.micro CI host bootstrap (Day 2 fallback). Rendered by Terraform templatefile(): host_role=${host_role}
# Installs base tools only. Jenkins, SonarQube, Artifactory, Trivy, Kind, Helm and
# the rest are installed by learners in the labs.
set -euxo pipefail
exec > >(tee -a /var/log/lab-bootstrap.log) 2>&1

HOST_ROLE="${host_role}"
export DEBIAN_FRONTEND=noninteractive

hostnamectl set-hostname "$HOST_ROLE-${owner}"

# --- 2 GB swap: a t2.micro has only 1 GB of memory (Jenkins, apt and Docker need more at peaks) ---
if [ ! -f /swapfile ]; then
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
  echo 'vm.swappiness=10' > /etc/sysctl.d/98-swap.conf
fi

# --- base packages ---
apt-get update -y
apt-get install -y ca-certificates curl gnupg unzip zip jq git make tree \
  python3 python3-venv python3-pip dnsutils net-tools htop

# --- region for every login shell ---
cat > /etc/profile.d/lab.sh <<PROFILE
export AWS_REGION=${region}
export AWS_DEFAULT_REGION=${region}
export OWNER=${owner}
PROFILE

# --- AWS CLI v2 ---
curl -fsSL https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip -o /tmp/awscliv2.zip
unzip -q -o /tmp/awscliv2.zip -d /tmp
/tmp/aws/install --update

# --- Terraform (HashiCorp apt repository) ---
curl -fsSL https://apt.releases.hashicorp.com/gpg | gpg --dearmor --yes -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $CODENAME main" \
  > /etc/apt/sources.list.d/hashicorp.list

# --- Docker Engine (Docker apt repository) ---
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
ARCH=$(dpkg --print-architecture)
echo "deb [arch=$ARCH signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $CODENAME stable" \
  > /etc/apt/sources.list.d/docker.list

apt-get update -y
apt-get install -y terraform docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker
usermod -aG docker ubuntu

# --- kernel settings SonarQube (Elasticsearch) needs; harmless elsewhere ---
cat > /etc/sysctl.d/99-lab.conf <<SYSCTL
vm.max_map_count=524288
fs.file-max=131072
fs.inotify.max_user_watches=524288
fs.inotify.max_user_instances=512
SYSCTL
sysctl --system

# --- workspace ---
mkdir -p /home/ubuntu/sre-training
chown -R ubuntu:ubuntu /home/ubuntu/sre-training

touch /var/lib/lab-bootstrap.done
echo "Bootstrap finished for $HOST_ROLE"
