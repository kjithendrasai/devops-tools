# Build your DevOps tools server on AWS, step by step

You create one EC2 server with Terraform, log in to it with SSH, and install each tool yourself:
Docker, Jenkins, SonarQube, Trivy, Terraform, AWS CLI, SonarScanner, and Kubernetes (kubectl, Kind, Helm).

- Region: Asia Pacific (Hyderabad), ap-south-2
- Server: Ubuntu 24.04, t3.medium (2 vCPU, 4 GB), 30 GB disk
- Every name starts with your lab name, for example `user23`, so 30 people can share one AWS account

---

## Part 1. Create the server with Terraform (on your laptop)

Mac: Terminal. Windows: Git Bash. You need Terraform, the AWS CLI and `aws configure` done.

**1. Check your AWS login.** It must print your own user (for example `.../User-23`).
```
aws sts get-caller-identity
```

**2. Put the `ec2-tools` folder in your repo and go into it.**
```
cd ~/devops-lab/ec2-tools
```
The folder has these files:

| File | What it does |
|---|---|
| `versions.tf` | Terraform and provider versions; AWS region; no keys in code |
| `variables.tf` | Your lab name, instance size, disk size, who may connect |
| `main.tf` | Default VPC and subnet, Ubuntu image, SSH key, security group, IAM role, EC2 instance |
| `outputs.tf` | Public IP, SSH command, Jenkins and SonarQube addresses |
| `.gitignore` | Keeps `.terraform/`, state files, `.pem` keys and `terraform.tfvars` out of Git |

**3. Set your lab name.** Lowercase, your own number.
```
cp terraform.tfvars.example terraform.tfvars
```
Open `terraform.tfvars` and set `owner = "user23"` (your number).

**4. Create the server.**
```
terraform init
terraform fmt
terraform validate
terraform plan -out=tools.tfplan
terraform apply tools.tfplan
```
`plan` should say **11 to add**. `apply` takes about 1 minute and prints:
```
public_ip     = "18.60.x.x"
ssh_command   = "ssh -i user23-key.pem ubuntu@18.60.x.x"
jenkins_url   = "http://18.60.x.x:8080"
sonarqube_url = "http://18.60.x.x:9000"
```
Terraform also saved your private key as `user23-key.pem` in this folder. Never commit it (`.gitignore` already blocks it).

What Terraform created:
- **Key pair** `user23-key`: the lock on the server; your `.pem` file is the key.
- **Security group** `user23-tools-sg`: opens port 22 (SSH), 8080 (Jenkins) and 9000 (SonarQube).
- **IAM role** `user23-tools-role`: lets Jenkins on the server run Terraform and use S3 without access keys.
- **EC2 instance** `user23-tools`: in the account's default VPC (a region allows only 5 VPCs, so we share the default one).

---

## Part 2. Log in to the server

Wait 1 minute after `apply`, then run the `ssh_command` it printed:
```
ssh -i user23-key.pem ubuntu@18.60.x.x
```
Type `yes` the first time. The prompt changes to `ubuntu@ip-172-31-...`: you are on the server.

If SSH does not work (for example a blocked office network): EC2 console > your instance > **Connect** > **EC2 Instance Connect** > Connect.

Everything below runs **on the server**.

---

## Part 3. Install the tools, one at a time

### 3.1 Prepare the server (swap and kernel settings)
4 GB is small for Jenkins plus SonarQube, so add 2 GB of swap. SonarQube's search engine needs a higher memory-map limit.
```
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
echo 'vm.max_map_count=524288' | sudo tee /etc/sysctl.d/99-sonarqube.conf
sudo sysctl --system
free -m
```
Check: `free -m` shows `Swap: 2047`.

### 3.2 Docker
```
sudo apt-get update
sudo apt-get install -y docker.io docker-compose-v2 unzip
sudo systemctl enable --now docker
sudo usermod -aG docker ubuntu
exit
```
`exit` logs you out so your new group takes effect. Log in again with the same `ssh` command, then check:
```
docker run --rm hello-world
docker compose version
```

### 3.3 Jenkins
Jenkins needs Java 21. Then add the Jenkins package repository and install.
```
sudo apt-get install -y fontconfig openjdk-21-jre
java -version
sudo curl -fsSL -o /usr/share/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
echo "deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" | sudo tee /etc/apt/sources.list.d/jenkins.list
sudo apt-get update
sudo apt-get install -y jenkins
```
Give Jenkins a 512 MB memory limit so it fits next to SonarQube, and let it run Docker:
```
sudo mkdir -p /etc/systemd/system/jenkins.service.d
printf '[Service]\nEnvironment="JAVA_OPTS=-Djava.awt.headless=true -Xmx512m -XX:+UseSerialGC"\n' | sudo tee /etc/systemd/system/jenkins.service.d/override.conf
sudo usermod -aG docker jenkins
sudo systemctl daemon-reload
sudo systemctl restart jenkins
sudo systemctl status jenkins --no-pager | head -5
sudo cat /var/lib/jenkins/secrets/initialAdminPassword
```
Open `jenkins_url` in your browser, paste the password, choose **Install suggested plugins**, and create your admin user.

### 3.4 SonarQube (in Docker, with PostgreSQL)
```
mkdir -p ~/sonarqube && cd ~/sonarqube
cat > compose.yaml <<'EOF'
services:
  sonarqube:
    image: sonarqube:community
    depends_on: [db]
    environment:
      SONAR_JDBC_URL: jdbc:postgresql://db:5432/sonar
      SONAR_JDBC_USERNAME: sonar
      SONAR_JDBC_PASSWORD: sonar
    ports: ["9000:9000"]
    ulimits:
      nofile: {soft: 131072, hard: 131072}
    volumes: [sonarqube_data:/opt/sonarqube/data, sonarqube_extensions:/opt/sonarqube/extensions, sonarqube_logs:/opt/sonarqube/logs]
    restart: unless-stopped
  db:
    image: postgres:16
    environment: {POSTGRES_USER: sonar, POSTGRES_PASSWORD: sonar, POSTGRES_DB: sonar}
    volumes: [sonar_db:/var/lib/postgresql/data]
    restart: unless-stopped
volumes: {sonarqube_data: {}, sonarqube_extensions: {}, sonarqube_logs: {}, sonar_db: {}}
EOF
docker compose up -d
docker compose ps
cd ~
```
Wait about 2 minutes, then open `sonarqube_url`. Sign in as `admin` / `admin` and set a new password.

### 3.5 Trivy (security scanner)
```
curl -fsSL https://aquasecurity.github.io/trivy-repo/deb/public.key | sudo gpg --dearmor --yes -o /usr/share/keyrings/trivy.gpg
echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" | sudo tee /etc/apt/sources.list.d/trivy.list
sudo apt-get update
sudo apt-get install -y trivy
trivy --version
```

### 3.6 Terraform and AWS CLI
```
sudo snap install terraform --classic
sudo snap install aws-cli --classic
terraform version
aws sts get-caller-identity
```
The last command shows `assumed-role/user23-tools-role/...`: the server uses its IAM role, no keys needed.

### 3.7 SonarScanner (lets Jenkins send code to SonarQube)
```
VER=8.5.0.16571
curl -fsSLO https://binaries.sonarsource.com/Distribution/sonar-scanner-cli/sonar-scanner-cli-$VER-linux-x64.zip
sudo unzip -q -o sonar-scanner-cli-$VER-linux-x64.zip -d /opt
sudo ln -sfn /opt/sonar-scanner-$VER-linux-x64/bin/sonar-scanner /usr/local/bin/sonar-scanner
sonar-scanner --version
sudo systemctl restart jenkins
```

### 3.8 Kubernetes: kubectl, Kind and Helm
Kind runs a whole Kubernetes cluster inside Docker on this one server.
```
KVER=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
curl -fsSLO https://dl.k8s.io/release/$KVER/bin/linux/amd64/kubectl
sudo install -m 0755 kubectl /usr/local/bin/kubectl
curl -fsSL -o kind https://github.com/kubernetes-sigs/kind/releases/latest/download/kind-linux-amd64
sudo install -m 0755 kind /usr/local/bin/kind
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
kubectl version --client
kind version
helm version --short
```
Create the cluster and check it:
```
kind create cluster --name lab
kubectl get nodes
kubectl create deployment hello --image=nginx
kubectl get pods -w
```
Press Ctrl+C when the pod shows `Running`.

Memory tip: Jenkins, SonarQube and Kubernetes together nearly fill 4 GB. On Kubernetes days, pause SonarQube with `cd ~/sonarqube && docker compose stop`, and start it again with `docker compose start`.

### 3.9 Check everything
```
free -m
systemctl is-active jenkins docker
docker ps --format 'table {{.Names}}\t{{.Status}}'
curl -s localhost:9000/api/system/status
kubectl get nodes
```
You want: `active active`, SonarQube `"status":"UP"`, and the Kind node `Ready`.

---

## Part 4. Save money: stop or delete

Stop the server after class (your data stays). On your laptop, in `ec2-tools`:
```
aws ec2 stop-instances --region ap-south-2 --instance-ids $(terraform output -raw instance_id)
```
Start it again from the EC2 console (the public IP changes after a stop).

Delete everything at the end of the course (run on your laptop, in `ec2-tools`):
```
terraform destroy
```

## Because the server is public
Ports 8080 and 9000 are open to the internet. Finish the Jenkins setup wizard and change the SonarQube admin password straight after installing them. To limit access to your own IP, set `allowed_cidr = "<your IP>/32"` in `terraform.tfvars` and run plan and apply again.
