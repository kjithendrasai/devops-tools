#!/bin/bash
# Show current public IPs of your lab hosts (they change after stop/start).
set -euo pipefail
: "${OWNER:?export OWNER first}"
aws ec2 describe-instances \
  --filters "Name=tag:Owner,Values=$OWNER" "Name=tag:Purpose,Values=lab-env" \
            "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].{Name:Tags[?Key==`Name`]|[0].Value,ID:InstanceId,State:State.Name,PublicIP:PublicIpAddress}' \
  --output table
