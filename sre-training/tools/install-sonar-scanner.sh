#!/bin/bash
# Install SonarScanner CLI into /opt and link it onto the PATH. Run with: sudo bash tools/install-sonar-scanner.sh
set -euo pipefail
VER="8.5.0.16571"   # latest listed on docs.sonarsource.com when this kit was written
cd /tmp
curl -fsSLO "https://binaries.sonarsource.com/Distribution/sonar-scanner-cli/sonar-scanner-cli-${VER}-linux-x64.zip"
rm -rf "/opt/sonar-scanner-${VER}-linux-x64"
unzip -q -o "sonar-scanner-cli-${VER}-linux-x64.zip" -d /opt
ln -sfn "/opt/sonar-scanner-${VER}-linux-x64/bin/sonar-scanner" /usr/local/bin/sonar-scanner
sonar-scanner --version
