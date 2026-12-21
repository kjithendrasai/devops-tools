#!/bin/bash
# Launch DevOps tools hosts from AWS CloudShell (Hyderabad, ap-south-2). Nothing to install on a laptop.
#
#   bash sre-training/scripts/launch-tools.sh class    (trainer, once)
#       class-jenkins : Jenkins, Trivy, Terraform, SonarScanner   -> http://<ip>:8080
#       class-sonar   : SonarQube + PostgreSQL                    -> http://<ip>:9000
#   bash sre-training/scripts/launch-tools.sh user05   (each trainee, own number)
#       user05-tools  : Jenkins and SonarQube together on one host -> :8080 and :9000
#
# Each host installs itself at first boot with scripts/setup-ec2.sh (about 15 minutes).
# Optional settings: INSTANCE_TYPE (default t3.medium), ALLOWED_CIDR (default 0.0.0.0/0 = public),
# KIT_BUCKET (default devops-sre-lab-03). Safe to run again: it skips what already exists.
set -euo pipefail
# Accept User-23, user23 or USER_23: all become user23
NAME=$(printf '%s' "${1:-}" | tr 'A-Z' 'a-z' | tr -d '_ ')
[[ "$NAME" =~ ^user-[0-9]+$ ]] && NAME="user${NAME#user-}"
[[ "$NAME" =~ ^[a-z0-9-]+$ ]] || { echo "Usage: bash $0 class   or   bash $0 user23"; exit 1; }
export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-ap-south-2}"
TYPE="${INSTANCE_TYPE:-t3.medium}"
BUCKET="${KIT_BUCKET:-devops-sre-lab-03}"
KIT_KEY="kit/DevOps_SRE_Lab_Kit.zip"
CIDR="${ALLOWED_CIDR:-0.0.0.0/0}"
ROLE=devops-lab-ec2-role
SG_NAME=devops-class-tools

echo "Region $AWS_DEFAULT_REGION, size $TYPE, open to $CIDR"

echo "== 1. Lab kit in S3"
# The trainer's run uploads the zip, found in this folder, the home folder or Downloads (CloudShell or a Mac)
if [ "$NAME" = class ]; then
  for z in "${KIT_ZIP:-}" ./DevOps_SRE_Lab_Kit.zip "$HOME/DevOps_SRE_Lab_Kit.zip" "$HOME/Downloads/DevOps_SRE_Lab_Kit.zip"; do
    if [ -n "$z" ] && [ -f "$z" ]; then
      aws s3 cp "$z" "s3://$BUCKET/$KIT_KEY" --only-show-errors && echo "   uploaded $z"; break
    fi
  done
fi
aws s3 ls "s3://$BUCKET/$KIT_KEY" >/dev/null || { echo "Kit not found at s3://$BUCKET/$KIT_KEY (the trainer runs 'class' first)"; exit 1; }
echo "   s3://$BUCKET/$KIT_KEY"

echo "== 2. Instance role $ROLE"
if ! aws iam get-role --role-name "$ROLE" >/dev/null 2>&1; then
  aws iam create-role --role-name "$ROLE" --assume-role-policy-document \
    '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"ec2.amazonaws.com"},"Action":"sts:AssumeRole"}]}' >/dev/null
  for p in AmazonSSMManagedInstanceCore AmazonEC2FullAccess AmazonVPCFullAccess AmazonS3FullAccess AmazonEC2ContainerRegistryPowerUser; do
    aws iam attach-role-policy --role-name "$ROLE" --policy-arn "arn:aws:iam::aws:policy/$p"
  done
  echo "   created"
fi
if ! aws iam get-instance-profile --instance-profile-name "$ROLE" >/dev/null 2>&1; then
  aws iam create-instance-profile --instance-profile-name "$ROLE" >/dev/null
  aws iam add-role-to-instance-profile --instance-profile-name "$ROLE" --role-name "$ROLE"
  echo "   instance profile created"
fi

echo "== 3. Security group $SG_NAME (ports 8080 and 9000)"
VPC=$(aws ec2 describe-vpcs --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId' --output text)
[ "$VPC" != None ] || { echo "No default VPC in $AWS_DEFAULT_REGION. Ask the trainer."; exit 1; }
SG=$(aws ec2 describe-security-groups --filters Name=group-name,Values=$SG_NAME Name=vpc-id,Values="$VPC" \
     --query 'SecurityGroups[0].GroupId' --output text)
if [ "$SG" = None ]; then
  SG=$(aws ec2 create-security-group --group-name $SG_NAME --vpc-id "$VPC" \
       --description "DevOps class tools: Jenkins 8080, SonarQube 9000" --query GroupId --output text)
  for port in 8080 9000; do
    aws ec2 authorize-security-group-ingress --group-id "$SG" --protocol tcp --port $port --cidr "$CIDR" >/dev/null
  done
fi
echo "   $SG"

echo "== 4. Launch"
AMI=$(aws ssm get-parameter --name /aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id \
      --query Parameter.Value --output text)
if [ "$NAME" = class ]; then HOSTS="class-jenkins:jenkins class-sonar:sonar"; else HOSTS="$NAME-tools:all"; fi
for h in $HOSTS; do
  HOST=${h%%:*}; HROLE=${h##*:}
  ID=$(aws ec2 describe-instances --filters Name=tag:Name,Values="$HOST" Name=instance-state-name,Values=pending,running,stopping,stopped \
       --query 'Reservations[].Instances[].InstanceId' --output text)
  if [ -n "$ID" ]; then echo "   $HOST already exists ($ID)"; continue; fi
  USERDATA="#!/bin/bash
set -e
snap install aws-cli --classic
cd /home/ubuntu
/snap/bin/aws s3 cp s3://$BUCKET/$KIT_KEY kit.zip --region $AWS_DEFAULT_REGION
python3 -m zipfile -e kit.zip .
chown -R ubuntu:ubuntu sre-training kit.zip
hostnamectl set-hostname $HOST
bash sre-training/scripts/setup-ec2.sh $HROLE"
  # A new role takes a few seconds before EC2 accepts it, so retry
  for try in 1 2 3 4 5 6; do
    if ID=$(aws ec2 run-instances --image-id "$AMI" --instance-type "$TYPE" --security-group-ids "$SG" \
         --iam-instance-profile Name=$ROLE \
         --block-device-mappings 'DeviceName=/dev/sda1,Ebs={VolumeSize=30,VolumeType=gp3}' \
         --metadata-options HttpTokens=required \
         --user-data "$USERDATA" \
         --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$HOST},{Key=Owner,Value=$NAME}]" \
         --query 'Instances[0].InstanceId' --output text 2>/tmp/launch.err); then
      echo "   $HOST launched ($ID)"; break
    fi
    grep -q iamInstanceProfile /tmp/launch.err || { cat /tmp/launch.err; exit 1; }
    echo "   waiting for the role to be ready ($try)"; sleep 10
    [ "$try" = 6 ] && { echo "EC2 still rejects the role. Run this script again in a minute."; exit 1; }
  done
done

echo "== 5. Addresses"
NAMES=$(for h in $HOSTS; do printf '%s,' "${h%%:*}"; done)
aws ec2 wait instance-running --filters Name=tag:Name,Values="${NAMES%,}"
for h in $HOSTS; do
  HOST=${h%%:*}; HROLE=${h##*:}
  IP=$(aws ec2 describe-instances --filters Name=tag:Name,Values="$HOST" Name=instance-state-name,Values=running \
       --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
  case $HROLE in
    jenkins) echo "   Jenkins:   http://$IP:8080" ;;
    sonar)   echo "   SonarQube: http://$IP:9000" ;;
    all)     echo "   Jenkins:   http://$IP:8080";  echo "   SonarQube: http://$IP:9000" ;;
  esac
done
cat <<'NEXT'

The hosts are installing themselves now. They are ready in about 15 minutes.
Jenkins first password: EC2 console > the host > Connect > Session Manager > Connect, then run
   sudo cat /var/lib/jenkins/secrets/initialAdminPassword
Install progress:  sudo tail -f /var/log/lab-setup.log   (ends with "Setup finished")
NEXT
