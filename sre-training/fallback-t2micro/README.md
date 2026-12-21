# Day 2 fallback: everything on one t2.micro per trainee

Use this only while bigger instances are not approved. It does not replace lab-env/:
the main labs stay as they are.

| Day 2 topic | Main lab (t2.medium) | t2.micro fallback |
|---|---|---|
| Jenkins | tools host (t2.medium) | ci host (t2.micro, 2 GB swap, 512 MB Jenkins heap) |
| SonarQube | own server on the tools host | SonarQube Cloud (free plan, sign in with GitHub) |
| Artifactory | Artifactory OSS on the tools host | S3 bucket: artifacts/dev, then artifacts/release |
| Trivy, GitHub Actions | unchanged | unchanged |

Steps (handbook Part F):

    # 1. CloudShell: build the CI host
    cd ~/sre-training/fallback-t2micro/ci-env
    cp terraform.tfvars.example terraform.tfvars && nano terraform.tfvars
    terraform init && terraform plan -out=ci.tfplan && terraform apply ci.tfplan

    # 2. On the CI host (Session Manager, then sudo -iu ubuntu)
    git clone <your devops-lab repo URL> ~/sre-training && cd ~/sre-training
    sudo bash tools/install-jenkins.sh
    sudo bash fallback-t2micro/jenkins-small-memory.sh
    sudo bash tools/install-trivy.sh
    sudo bash tools/install-sonar-scanner.sh
    sudo systemctl restart jenkins
    bash scripts/bootstrap-state.sh          # S3 bucket for state and artifacts

    # 3. Jenkins job: Pipeline from SCM, */master, Script Path jenkins/06b-sonar-s3.Jenkinsfile (SONAR_URL https://sonarcloud.io, SONAR_ORG = your organization)

Measured in a sandbox with a 1 CPU / 1 GB limit: Jenkins 2.580.3 with this heap uses about 200 MB idle.
SonarQube needs about 2.3 GB, which is why it moves to SonarQube Cloud here.
