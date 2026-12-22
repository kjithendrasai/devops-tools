#!/bin/bash
# Install JFrog Artifactory OSS + PostgreSQL on its own Ubuntu server. Run: sudo bash install-artifactory.sh
# Log: /var/log/artifactory-setup.log
# Terraform (ec2-tools, create_artifactory = true) runs the same steps at first boot.
exec > >(tee -a /var/log/artifactory-setup.log) 2>&1
set -eux
hostnamectl set-hostname class-artifactory || true

# 2 GB swap for start-up peaks
if [ ! -f /swapfile ]; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# Docker and Docker Compose from Ubuntu's own packages
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y docker.io docker-compose-v2
systemctl enable --now docker
usermod -aG docker ubuntu

# Artifactory home and database settings (JFrog's Docker Compose layout)
mkdir -p /opt/jfrog/artifactory/var/etc
cat > /opt/jfrog/artifactory/var/etc/system.yaml <<'YAML'
shared:
  database:
    type: postgresql
    driver: org.postgresql.Driver
    url: jdbc:postgresql://postgres:5432/artifactory
    username: artifactory
    password: artifactory
YAML
chown -R 1030:1030 /opt/jfrog/artifactory/var

mkdir -p /opt/artifactory-compose
cat > /opt/artifactory-compose/compose.yaml <<'YAML'
services:
  postgres:
    image: postgres:16
    environment:
      POSTGRES_USER: artifactory
      POSTGRES_PASSWORD: artifactory
      POSTGRES_DB: artifactory
    volumes:
      - artifactory_db:/var/lib/postgresql/data
    restart: unless-stopped
  artifactory:
    image: releases-docker.jfrog.io/jfrog/artifactory-oss:latest
    depends_on:
      - postgres
    ports:
      - "8081:8081"
      - "8082:8082"
    ulimits:
      nproc: 65535
      nofile:
        soft: 32000
        hard: 40000
    volumes:
      - /opt/jfrog/artifactory/var:/var/opt/jfrog/artifactory
    restart: unless-stopped
volumes:
  artifactory_db:
YAML
docker compose -f /opt/artifactory-compose/compose.yaml up -d
echo "Artifactory starting: http://<private IP>:8082 in about 3 minutes. Sign in admin / password."
