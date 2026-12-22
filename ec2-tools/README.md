# DevOps and SRE lab on AWS: complete setup guide

One shared lab for the whole class, built by the trainer with one Terraform run. Follow this guide from top to bottom.

**What gets built** (Asia Pacific Hyderabad, ap-south-2, default VPC)

| Server | Size | What runs on it | Who uses it |
|---|---|---|---|
| `class-tools` (Ubuntu 24.04) | t3.medium, 4 GB | Jenkins controller and SonarQube | Everyone, in the browser |
| `class-artifactory` (Ubuntu 24.04) | t3.medium, 4 GB | JFrog Artifactory OSS with PostgreSQL | Everyone, through the pipelines |
| `agent-<name>`, one per trainee (Ubuntu 24.04) | t3.small, 2 GB | Jenkins build agent: Docker, Trivy, Terraform, SonarScanner, Python, AWS CLI, kubectl, Kind, Helm, k6 | That trainee's builds (Jenkins label = their name) |
| `class-monitoring` (Ubuntu 24.04) | t3.small, 2 GB | Prometheus, Grafana and Alertmanager in Docker | Everyone: dashboards, PromQL and alerts (Days 4 and 5) |
| `<name>-win` (Windows Server 2022) | t3.small, 2 GB | Edge with shortcuts to Jenkins, SonarQube, Artifactory, Grafana, Prometheus and Alertmanager | Usually only the trainer |

How it fits together:
- Every trainee signs in to the **one** Jenkins with their own user and works in their own folder. Their builds run on **their own agent** (label `userN`), so one trainee's build never slows down another's.
- SonarQube and Artifactory are shared: each trainee has their own SonarQube project (`sre-lab-userN`) and their own Artifactory folder (`training-local/userN/`).
- Prometheus watches every Linux server (node exporter, port 9100) and each trainee's sample app (port 8080 on their agent). It finds them by their AWS tags, so a new agent shows up by itself, and it labels the app with `owner=userN`. Grafana has two ready dashboards, **Lab servers** and **Sample app SLO**, and each trainee has their own Grafana login.
- Nothing is installed on the trainees' laptops. They only need a browser, and Git for their own repository. Where they sit does not matter (Hyderabad, Bangalore, home): every server is in the Hyderabad region and Jenkins, SonarQube and Artifactory are reachable over the internet. In the AWS console they choose the region Asia Pacific (Hyderabad) to see their agent.
- The Windows desktop is for anyone whose network blocks ports 8080, 9000, 8082, 3000 and 9090 (office networks often do). It opens in the browser through the AWS console and reaches every server on its private address.

**Time:** about 10 minutes of typing, then about 20 minutes of waiting while the servers install themselves.

---

## Part 0. Put the lab kit in S3 (trainer)

Every Linux server downloads the lab kit from S3 when it starts. On your laptop or in CloudShell:
```
aws s3 cp DevOps_SRE_Lab_Kit.zip s3://devops-sre-lab-03/kit/DevOps_SRE_Lab_Kit.zip --region ap-south-2
aws s3 ls s3://devops-sre-lab-03/kit/ --region ap-south-2
```

---

## Part 1. Create the lab with Terraform (trainer, once)

**1. Get the code.** Unzip `EC2_Tools_Terraform.zip` into a new folder and open the `ec2-tools` folder in VS Code (File > Open Folder). AWS CloudShell works too: upload the zip, `unzip -o EC2_Tools_Terraform.zip && cd ec2-tools`, then `bash install-terraform-cloudshell.sh && source ~/.bashrc`.

**2. Set the class list.**
```
cp terraform.tfvars.example terraform.tfvars
```
Open `terraform.tfvars` and list everyone who needs an agent, yourself included:
```
trainees      = ["trainer", "user1", "user2", "user3", "user4", "user5", "user6", "user7"]
windows_users = ["trainer"]
```
Each name becomes an agent (`agent-user5`), a Jenkins label (`user5`), a Jenkins user and a Jenkins folder. Use lowercase. To add a trainee later, add the name and run plan and apply again: only the new agent is created.

**3. Create everything.** In VS Code: **Terminal > Run Task**, then in this order:

| Task | Runs | Expected |
|---|---|---|
| Lab: check AWS login | `aws sts get-caller-identity` | Your own user, e.g. `.../User-23` |
| Lab: init | `terraform init` | Terraform has been successfully initialized |
| Lab: test (no AWS changes) | `terraform fmt -check`, `validate`, `terraform test` against a simulated AWS | 3 passed, 0 failed |
| Lab: plan | `terraform plan -out=lab.tfplan` | **32 to add** for 8 trainees and 1 Windows desktop (23 + one per trainee + one per desktop) |
| Lab: apply the saved plan | `terraform apply lab.tfplan` | Apply complete after about 3 minutes |

Without VS Code, type the same commands in a terminal in the `ec2-tools` folder.

**4. Read the outputs** (Lab: outputs, or `terraform output`):

| Output | What it is |
|---|---|
| `jenkins_url` | Public address (laptops) and private address (Windows desktop) |
| `sonarqube_url`, `sonar_url_for_pipelines` | SonarQube; the pipelines use the private one |
| `artifactory_url` | Browser address and the pipelines' Artifactory address |
| `grafana_url`, `prometheus_url`, `alertmanager_url` | The monitoring server: public address (laptops) and private address (Windows desktop) |
| `agents` | Each agent's name and private IP |
| `jenkins_setup_script` | `jenkins-class-setup.groovy`, written next to the code (Part 4) |
| `windows_desktops`, `windows_key_file`, `windows_password_commands` | For Part 3 |

Terraform also writes `class-key.pem` (Linux servers), `class-win-key.pem` (Windows) and `jenkins-class-setup.groovy` (it contains the agents' key). Keep them private and never commit them; `.gitignore` already blocks them.

---

## Part 2. Wait for the servers to finish

| Server | Ready after | How to check (EC2 > the server > Connect > Session Manager) |
|---|---|---|
| Windows desktop | about 5 minutes | Fleet Manager shows it as Online (Part 3) |
| `class-tools` | about 15 minutes | `sudo tail -3 /var/log/lab-bootstrap.log` shows `All tools installed` and `Bootstrap finished` |
| Each agent | about 15 minutes | the same command on `agent-<name>` |
| `class-artifactory` | about 10 minutes | `curl -s localhost:8082/artifactory/api/system/ping` prints `OK` |
| `class-monitoring` | about 10 minutes | `sudo tail -3 /var/log/lab-bootstrap.log` shows `All tools installed`; `curl -s localhost:9090/-/ready` prints `Prometheus Server is Ready.` |

---

## Part 3. Open the Windows desktop (trainer)

1. AWS console > **Systems Manager** > **Fleet Manager**. Wait until `trainer-win` shows **Online**.
2. Select it > **Node actions** > **Connect** > **Connect with Remote Desktop**.
3. Authentication type **Key pair** > **Browse** > `class-win-key.pem` > **Connect**.
4. The desktop has shortcuts **Jenkins**, **SonarQube**, **Artifactory**, **Grafana**, **Prometheus**, **Alertmanager** and the file **Lab addresses.txt**. The first time, Edge asks a few setup questions: continue without signing in.

If Fleet Manager still says not connected after 10 minutes: EC2 > the instance > Instance state > **Reboot**, wait 5 minutes. For an RDP app (only where port 3389 is allowed), print the password with the `windows_password_commands` output and sign in as `Administrator`.

From here on, open the tools from the Windows desktop if your laptop cannot reach the public addresses.

---

## Part 4. Jenkins: first login and the class setup (trainer)

1. First password: EC2 > `class-tools` > Connect > Session Manager, then `sudo cat /var/lib/jenkins/secrets/initialAdminPassword`
2. Open Jenkins, paste the password, choose **Install suggested plugins**, create your admin user, keep the Jenkins URL, **Start using Jenkins**.
3. **Manage Jenkins > Script Console.** Open `jenkins-class-setup.groovy` (in your Terraform folder) in VS Code, copy all of it, paste it into the console and press **Run**. It:
   - adds the SSH key Jenkins uses to reach the agents (credential `agent-ssh`)
   - adds one agent per trainee (`agent-user5`, labels `user5 linux-lab`, 2 executors)
   - creates one Jenkins user and one folder per trainee, and prints each new password: **copy them now**, they are shown once
   - adds the practice credentials `demo-token` and `demo-login` (level 4)
   - stores the class addresses `LAB_SONAR_URL`, `LAB_ART_URL`, `LAB_PROMETHEUS_URL` and `LAB_GRAFANA_URL` for the pipelines
   - sets the controller's executors to 0, so builds run only on agents
4. **Manage Jenkins > Nodes:** every agent turns online within 2 minutes. An agent that is still installing shows offline; Jenkins keeps retrying by itself.
5. **Manage Jenkins > Credentials > System > Global credentials > Add Credentials**, after Parts 5 and 6:

| Kind | ID | Value |
|---|---|---|
| Secret text | `sonar-token` | the SonarQube token (Part 5) |
| Username with password | `artifactory-login` | `deployer` and its password (Part 6) |

Running the script again is safe: it updates the agents and skips users and folders that exist.

---

## Part 5. SonarQube (trainer)

1. Open SonarQube. Sign in `admin` / `admin` and set a new password.
2. Avatar (top right) > **My Account** > **Security** > Generate Tokens: name `jenkins`, type **Global Analysis Token** > **Generate**. Copy it; add it in Jenkins as `sonar-token` (Part 4 step 5).
3. Trainee logins, on `class-tools` in Session Manager (it asks for the admin password and prints each password once):
```
sudo -iu ubuntu
bash ~/sre-training/scripts/sonar-users.sh user1 user2 user3 user4 user5 user6 user7
```

---

## Part 6. Artifactory (trainer)

1. Open `http://<artifactory private IP>:8082` (Windows desktop) and sign in `admin` / `password`.
2. Welcome screens: set a new admin password, Base URL `http://<artifactory private IP>:8082`, skip the proxy, **skip** creating repositories.
3. **Administration > Repositories > Create a Repository > Local > Generic:** Repository Key `training-local` > Create Local Repository.
4. **Administration > User Management > Users > New User:** `deployer`, an email, a password. Save.
5. **Administration > User Management > Permissions > New Permission:** `training-deploy`; Resources: `training-local`; Users: `deployer` with **Read, Annotate, Deploy/Cache, Delete/Overwrite**. Save.
6. Add `deployer` in Jenkins as `artifactory-login` (Part 4 step 5).
7. Test from any agent or `class-tools` (it asks for the password and prints JSON with `downloadUri`):
```
curl -u deployer -T ~/sre-training/README.md http://<artifactory private IP>:8082/artifactory/training-local/test/README.md
```

---

## Part 7. Prometheus and Grafana (trainer)

1. Open **Prometheus** (`prometheus_url`) > **Status > Targets**. Expected: job `node` lists `class-tools`, `class-artifactory`, `class-monitoring` and every `agent-userN` as **UP**. Job `sre-lab-app` lists every agent as **DOWN** with "connection refused" until that trainee runs level 9: that is normal.
2. Open **Grafana** (`grafana_url`). Sign in `admin` / `admin` and set a new password.
3. **Dashboards > Lab**: two dashboards are ready. **Lab servers** shows CPU, memory, disk and network for every server. **Sample app SLO** shows one trainee's app (pick the `owner` at the top).
4. Trainee logins, from AWS CloudShell or any terminal that reaches Grafana (it asks for the admin password and prints each new password once; role Editor, so they can build their own panels):
```
bash ~/sre-training/scripts/grafana-users.sh http://<grafana public IP>:3000 user1 user2 user3 user4 user5 user6 user7
```
   In CloudShell, get the script first: `aws s3 cp s3://devops-sre-lab-03/kit/DevOps_SRE_Lab_Kit.zip . && unzip -oq DevOps_SRE_Lab_Kit.zip`, then use `sre-training/scripts/grafana-users.sh`.
5. Open **Alertmanager** (`alertmanager_url`). Alerts appear here when Prometheus fires them; nothing is sent by email.
6. Optional demo, before the trainees: run level 9 on your own agent (label `trainer`), once normally and once with **FAIL_MODE** ticked (Part 8, step 6).

What Prometheus has ready (file `monitoring/stack/rules.yml` in the kit):

| Name | Kind | Meaning |
|---|---|---|
| `sli:lab_availability:ratio_rate5m` | recording rule | Share of requests that returned 200 over 5 minutes, per owner (the SLI) |
| `sli:lab_latency_p95:seconds_5m` | recording rule | 95th percentile response time over 5 minutes, per owner |
| `LabAppHighErrorRate` | alert, warning | More than 5% of a trainee's requests return 5xx for 30 seconds |
| `LabAppHighLatency` | alert, warning | 95th percentile above 0.5 seconds for 2 minutes |
| `LabAppDown` | alert, info | A trainee's app has not answered for 5 minutes (normal before level 9) |
| `InstanceDown` | alert, critical | A server's node exporter has not answered for 2 minutes |
| `HostHighMemory` | alert, warning | A server above 90% memory for 5 minutes |

If a laptop cannot open ports 3000, 9090 or 9093, use the Windows desktop, as for Jenkins.

---

## Part 8. What each trainee does

**Give each trainee:** the Jenkins address, their Jenkins user and password (Part 4), their SonarQube user and password (Part 5), the Grafana address and their Grafana user and password (Part 7).

**1. Sign in.** Open Jenkins, sign in, then top right your name > **Security** (or Configure) > set your own password.

**2. Put the sample app in your GitHub repository** (laptop, in your devops-lab repository; the kit is unzipped next to it):
```
cp ../sre-training/{app.py,test_app.py,requirements.txt,Dockerfile,sonar-project.properties} .
cp -r ../sre-training/jenkins .
git add . && git commit -m "Sample app and Jenkinsfiles" && git push
```
A private repository needs a Jenkins credential with your GitHub user and a personal access token (Username with password).

**3. Create every job inside your own folder** (Jenkins > your folder `userN` > **New Item**). Name it after the level, e.g. `level1`, choose **Pipeline** > OK.
- Levels 1 to 4: paste the Jenkinsfile into **Pipeline script**.
- Levels 5 to 7: **Pipeline script from SCM** > Git > your repository URL > Branch `*/master` > Script Path `jenkins/<file>`.

**4. Use your own agent.** The Jenkinsfiles say `agent { label 'linux-lab' }`, which runs on any free agent. To run on your own agent, change `linux-lab` to your name, e.g. `agent { label 'user5' }`. Do this from level 5 onwards, and always for Terraform and Kubernetes work, because files you create stay on your agent. Levels 6 and 9 check it: run on someone else's agent, they stop at once and say which label to use.

| Level | File | Teaches | Before you run it |
|---|---|---|---|
| 1 | `01-hello.Jenkinsfile` | pipeline, agent, stages, steps, echo | nothing |
| 2 | `02-stages-env.Jenkinsfile` | agent label, environment, sh, archiveArtifacts | nothing |
| 3 | `03-params-when-post.Jenkinsfile` | parameters, options, when, error, post | run twice (the first run adds the form) |
| 4 | `04-credentials.Jenkinsfile` | credentials(), withCredentials, masking | nothing (practice credentials exist) |
| 5 | `05-python-ci.Jenkinsfile` | checkout, virtualenv, parallel, fingerprint | your repository (step 2) |
| 6 | `06-quality-security-publish.Jenkinsfile` | SonarQube gate, Trivy gate, Artifactory publish and promote | label = your name (step 4); nothing else: inside your folder, OWNER, SonarQube and Artifactory are found by themselves |
| 6b | `06b-sonar-s3.Jenkinsfile` | the same, publishing to S3 | OWNER = your name, ARTIFACT_BUCKET = `devops-sre-lab-03` |
| 7 | `07-docker-build-push.Jenkinsfile` | docker build, Trivy image scan, push | your own `dockerhub` credential, DOCKERHUB_USER |
| 9 | `09-run-and-monitor.Jenkinsfile` | run the app on your agent, send traffic, watch it in Grafana, fire an alert | the label must be your name (step 4); see step 6 |

Level 6 expected result: seven green stages; SonarQube shows `sre-lab-userN` with a passed gate; Artifactory shows the same file in `training-local/userN/dev/` and `training-local/userN/release/`; the log ends with `Promoted: same checksum`. The handbook, Part C, explains every line of every level.

**5. Your agent's terminal** (Terraform, Docker and Kubernetes labs): EC2 > `agent-userN` > Connect > Session Manager, then `sudo -iu ubuntu`. The lab kit is in `~/sre-training`. On Kubernetes days: `kind create cluster --name lab`.

**6. Monitoring hands-on (Days 4 and 5).** Create job `level9` (Pipeline script from SCM, Script Path `jenkins/09-run-and-monitor.Jenkinsfile`) with `agent { label 'userN' }`, your own name.
1. **Run it** (Build with Parameters, defaults). It builds the image, starts the app on port 8080 of your agent and sends traffic for 3 minutes. The log ends with `lab_http_requests_total{status="200"}` and a count.
2. **Find yourself in Prometheus:** Status > Targets > job `sre-lab-app`: your agent is **UP** with label `owner="userN"`.
3. **Ask Prometheus** (Graph tab, type each query, press Execute, use your own name):

| Query | Shows |
|---|---|
| `up{owner="userN"}` | 1 = Prometheus can read your app and your server |
| `lab_http_requests_total{owner="userN"}` | The counter: total requests since the app started, by status |
| `rate(lab_http_requests_total{owner="userN"}[1m])` | Requests per second (a counter only makes sense with rate) |
| `sum by (status) (rate(lab_http_requests_total{owner="userN"}[1m]))` | Requests per second split by status code |
| `histogram_quantile(0.95, sum by (le) (rate(lab_http_request_duration_seconds_bucket{owner="userN"}[5m])))` | p95 latency in seconds |
| `sli:lab_availability:ratio_rate5m{owner="userN"}` | Your availability SLI (1 = 100%), from a recording rule |
| `100 * (1 - node_memory_MemAvailable_bytes{instance="agent-userN"} / node_memory_MemTotal_bytes{instance="agent-userN"})` | Memory used on your agent, in percent |

4. **Grafana:** Dashboards > Lab > **Sample app SLO**, owner = your name. Availability near 100%, error budget left near 100%.
5. **Break it:** Build with Parameters, tick **FAIL_MODE**, Build. Within about a minute: the Error rate panel jumps to 100%, Availability falls, Error budget left goes below zero; Prometheus **Alerts** shows `LabAppHighErrorRate` for `owner=userN` as Pending, then **Firing** after 30 seconds; Alertmanager lists it.
6. **Fix it:** build again without FAIL_MODE. After a minute or two the alert goes back to inactive and Alertmanager shows it as resolved.
7. **Your own panel:** Grafana > Dashboards > New > New dashboard > Add visualization > Prometheus. Query `sum by (status) (rate(lab_http_requests_total{owner="userN"}[1m]))`, title `userN requests`, unit requests/sec. Save as `userN dashboard`.
8. **Stop the app** when you are done (Jenkins script or your agent's terminal): `docker rm -f sre-lab`. Prometheus then shows your target DOWN and, after 5 minutes, `LabAppDown`.

---

## Part 9. Every day, and at the end

- **Evening:** EC2 > select all lab servers > Instance state > **Stop**. Everything starts again by itself; agents reconnect to Jenkins within 2 minutes.
- **Morning:** start them. Private IPs stay the same. Public IPs change: Lab: outputs (or `terraform apply -refresh-only` then `terraform output`) shows the new Jenkins address.
- **Kubernetes days:** if Kind is slow on 2 GB, set `agent_instance_type = "t3.medium"` and run plan and apply: Terraform resizes the agents (they restart).
- **Monitoring:** `class-monitoring` stops and starts with the others; Prometheus keeps 7 days of data and finds the agents again by their tags.
- **End of the course:** Lab: destroy (or `terraform destroy`).

---

## Part 10. Troubleshooting

| What you see | Why | Fix |
|---|---|---|
| Laptop browser times out on :8080, :9000 or :8082 | The network blocks those ports | Use a Windows desktop (Part 3); add the person to `windows_users` and apply |
| Fleet Manager: not connected | Windows has not registered yet | Wait 5 minutes; then reboot the instance |
| Agent offline in Manage Jenkins > Nodes | Still installing, or the class script was not run | Wait for `Bootstrap finished` on the agent; open the agent > Log; run the class script again |
| Build waits: "There are no nodes with the label user5" | That agent is offline or the name is mistyped | Manage Jenkins > Nodes |
| `INSTALL FAILED` in /var/log/lab-bootstrap.log | An install step failed | Read `/var/log/lab-setup.log`; run the script it names again (safe to repeat) |
| `~/sre-training` missing | The kit was not in S3 at first boot | `cd ~ && aws s3 cp s3://devops-sre-lab-03/kit/DevOps_SRE_Lab_Kit.zip kit.zip && python3 -m zipfile -e kit.zip .` |
| `docker: permission denied` in a build | The agent joined the docker group after Jenkins connected | Manage Jenkins > Nodes > the agent > Disconnect, then Launch agent |
| Quality gate stage: 401 or Not authorized | `sonar-token` missing or wrong | New token (Part 5), update the credential |
| Publish stage: 401 / 403 / 404 | Wrong deployer password / missing permission / wrong repository | Part 6 steps 4, 5 and 3 |
| Security stage fails with findings | Trivy found HIGH or CRITICAL issues: the gate works | Read the table in the log |
| Prometheus target `sre-lab-app` DOWN, "connection refused" | That trainee's app is not running | Run level 9 on their own agent (label = their name) |
| Prometheus Targets page empty for `node` and `sre-lab-app` | Service discovery cannot list the servers | On `class-monitoring`: `cd /opt/lab-monitoring && sudo docker compose logs prometheus --tail 20`; check the servers carry the tag `Lab=class` and the instance role exists |
| `class-artifactory` DOWN in job `node` | Node exporter did not start there | On `class-artifactory`: `sudo docker start node-exporter` |
| Grafana dashboard: owner list empty or "No data" | No app has run yet, or the time range is too short | Run level 9; set the time range to Last 30 minutes |
| Grafana login fails for a trainee | User not created | Run `grafana-users.sh` again with their name (Part 7 step 4) |
| `terraform apply`: EntityAlreadyExists | A lab with the same `prefix` exists | Set `prefix = "class2"` in terraform.tfvars |

---

## Appendix A. Install by hand (to teach each tool)

Every server installs itself with `scripts/setup-ec2.sh` from the lab kit. To demonstrate an install, open a server's terminal (Session Manager, then `sudo -iu ubuntu`), show the script and the log `/var/log/lab-setup.log`, or run a command below on a spare Ubuntu server:

| Command | Installs |
|---|---|
| `sudo bash ~/sre-training/scripts/setup-ec2.sh all` | Controller: Jenkins, SonarQube, Docker, Java, Trivy, Terraform, AWS CLI, SonarScanner |
| `sudo bash ~/sre-training/scripts/setup-ec2.sh agent` | Agent: Docker, Java, Trivy, Terraform, AWS CLI, SonarScanner, user jenkins |
| `sudo bash ~/sre-training/tools/install-k8s-tools.sh` | kubectl, Kind, Helm, k6 |
| `sudo bash ~/sre-training/tools/artifactory/install-artifactory.sh` | Artifactory OSS + PostgreSQL |
| `bash ~/sre-training/scripts/verify-tools.sh` | Checks every tool and prints PASS or FAIL |

Jenkins by hand, step by step:
```
sudo apt-get install -y fontconfig openjdk-21-jre
sudo curl -fsSL -o /usr/share/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key
echo "deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" | sudo tee /etc/apt/sources.list.d/jenkins.list
sudo apt-get update && sudo apt-get install -y jenkins
sudo systemctl status jenkins --no-pager
```
The handbook, Part D, walks through every tool install screen by screen.
