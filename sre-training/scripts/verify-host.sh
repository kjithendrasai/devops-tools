#!/bin/bash
# Run on a lab host after it boots. Prints each tool and the AWS identity.
set -uo pipefail
echo "Host: $(hostname)  Region: ${AWS_REGION:-unset}"
test -f /var/lib/lab-bootstrap.done && echo "Bootstrap: done" || echo "Bootstrap: still running (tail -f /var/log/lab-bootstrap.log)"
for c in "aws --version" "terraform version" "docker version --format {{.Server.Version}}" "git --version" "python3 --version" "jq --version"; do
  printf '%-45s ' "$c"; $c 2>&1 | head -1 || true
done
echo "AWS identity (instance role):"
aws sts get-caller-identity --output table
