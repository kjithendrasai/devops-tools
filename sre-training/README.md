# DevOps, DevSecOps & SRE lab kit

Put this folder in your Git repository (handbook Part 0); each trainee forks it. The trainer handbook
(DevOps_SRE_Trainer_Handbook.docx) walks through every file.

| Folder | Purpose |
|---|---|
| ec2-tools/ | Terraform for the shared class lab (Jenkins + SonarQube, Artifactory, monitoring, one agent per trainee, Windows desktop). Start with ec2-tools/README.md. Handbook Part L |
| monitoring/stack/ | Prometheus, Grafana, Alertmanager: dashboards, SLO rules, alerts. Started by scripts/setup-monitoring.sh |
| lab-env/ | Terraform: builds the lab (VPC, tools host, lab host, IAM role). Run from AWS CloudShell. Handbook Part A |
| scripts/ | Terraform in CloudShell, state bucket, host IPs, stop/start, host check, runner kubeconfig |
| tools/ | Install scripts and compose files: Jenkins, Trivy, SonarQube, SonarScanner, Artifactory OSS, kubectl/Kind/Helm/k6, GitLab Runner |
| infra/, import-demo/ | Day 1 Terraform labs |
| jenkins/ | Jenkinsfile levels 1 to 7, and 9 (run the app and watch it in Grafana); level 8 is tf-modules/Jenkinsfile. Handbook Part C |
| tf-modules/ | Reusable modules + envs/dev + Jenkinsfile that deploys them. Handbook Part B |
| app.py, test_app.py, Dockerfile, requirements.txt | Sample app used all week |
| Jenkinsfile, Jenkinsfile-test | Full CI pipeline (= jenkins level 6) and a first test pipeline |
| .github/workflows/ | GitHub Actions: fmt, validate, Trivy, plan with OIDC |
| .gitlab-ci.yml | GitLab CI/CD to Kubernetes with manual promotion |
| k8s/, helm/, tf-k8s/, monitoring/*.yaml, load.js | Days 3 to 5 (Kubernetes versions of the alert and ServiceMonitor) |
| fallback-t2micro/ | Day 2 on one t2.micro per trainee: Jenkins with swap, SonarQube Cloud, artifacts in S3. Handbook Part F |
| scripts/verify-tools.sh | Smoke test: PASS/FAIL for every installed tool |

Using it in your own GitHub repo (for example devops-lab, branch master):

    unzip DevOps_SRE_Lab_Kit.zip -d /tmp/kit && rsync -a /tmp/kit/sre-training/ ./
    git config core.hooksPath scripts/git-hooks   # blocks .terraform/, state files and files over 50 MB
    git add . && git status --short               # check: nothing under .terraform/
    git commit -m "Add lab kit" && git push origin master

.gitignore keeps every .terraform folder, state file and personal tfvars out of Git.
If a push already failed with "GH001: Large files detected", follow handbook Part 0.4.

Quick start (CloudShell):

    cd sre-training && bash scripts/install-terraform-cloudshell.sh && source ~/.bashrc
    cd lab-env && cp terraform.tfvars.example terraform.tfvars   # set owner and allowed_cidr
    terraform init && terraform plan -out=env.tfplan && terraform apply env.tfplan

Tested in a sandbox: unit tests and app endpoints run; Terraform parsed and cross-checked,
YAML linted, shell syntax-checked. Not applied to AWS from the sandbox: run terraform validate
and a plan once before class.
