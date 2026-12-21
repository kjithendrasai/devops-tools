#!/bin/bash
# Stop your lab hosts overnight to save cost, start them in the morning.
# Usage: OWNER=ravi01 ./scripts/lab-stop-start.sh stop|start
set -euo pipefail
: "${OWNER:?export OWNER first}"
ACTION="${1:?stop or start}"
IDS=$(aws ec2 describe-instances \
  --filters "Name=tag:Owner,Values=$OWNER" "Name=tag:Purpose,Values=lab-env" \
            "Name=instance-state-name,Values=running,stopped" \
  --query 'Reservations[].Instances[].InstanceId' --output text)
[ -n "$IDS" ] || { echo "No lab hosts found for $OWNER"; exit 1; }
case "$ACTION" in
  stop)  aws ec2 stop-instances --instance-ids $IDS --output table ;;
  start) aws ec2 start-instances --instance-ids $IDS --output table
         aws ec2 wait instance-running --instance-ids $IDS
         "$(dirname "$0")/lab-ips.sh" ;;
  *) echo "use stop or start"; exit 1 ;;
esac
