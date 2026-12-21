#!/bin/bash
# Create the Artifactory home folder and system.yaml that points at the postgres container.
set -euo pipefail
mkdir -p /opt/jfrog/artifactory/var/etc
cat > /opt/jfrog/artifactory/var/etc/system.yaml <<'YAML'
shared:
  database:
    type: postgresql
    driver: org.postgresql.Driver
    url: jdbc:postgresql://postgres:5432/artifactorydb
    username: artifactory
    password: password
YAML
chown -R 1030:1030 /opt/jfrog/artifactory/var
echo "Prepared /opt/jfrog/artifactory/var"
