#!/bin/bash
# Install GitLab Runner on the lab host (shell executor). Run with: sudo bash tools/install-gitlab-runner.sh
set -euo pipefail
curl -fsSL https://packages.gitlab.com/install/repositories/runner/gitlab-runner/script.deb.sh -o /tmp/runner-repo.sh
bash /tmp/runner-repo.sh
apt-get install -y gitlab-runner
usermod -aG docker gitlab-runner
gitlab-runner --version
echo "Next: sudo gitlab-runner register  (see the handbook, Day 4)"
