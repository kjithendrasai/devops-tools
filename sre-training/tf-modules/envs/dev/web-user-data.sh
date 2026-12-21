#!/bin/bash
set -eux
apt-get update -y
apt-get install -y nginx
cat > /var/www/html/index.html <<HTML
<html><body style="font-family:sans-serif">
<h1>Deployed by Jenkins + Terraform</h1>
<p>Owner: ${owner} &nbsp; Environment: ${env}</p>
</body></html>
HTML
systemctl enable --now nginx
