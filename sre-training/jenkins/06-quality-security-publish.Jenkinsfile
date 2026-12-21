pipeline {
  agent { label 'linux-lab' }
  parameters {
    string(name: 'OWNER', defaultValue: '', description: 'Your unique id (used in the SonarQube project key and artifact name)')
    string(name: 'ART_URL', defaultValue: 'http://localhost:8082/artifactory', description: 'Artifactory base URL')
  }
  options {
    timestamps()
    timeout(time: 20, unit: 'MINUTES')
  }
  environment {
    ARTIFACT = "sre-lab-${params.OWNER}-${env.BUILD_NUMBER}.tar.gz"
  }
  stages {
    stage('Test') {
      steps {
        sh 'python3 -m venv .venv && .venv/bin/pip install -q -r requirements.txt coverage'
        sh '.venv/bin/coverage run -m unittest -v && .venv/bin/coverage xml'
      }
    }
    stage('Quality') {
      steps {
        withSonarQubeEnv('sonar-lab') {
          sh "sonar-scanner -Dsonar.projectKey=sre-lab-${params.OWNER} -Dsonar.projectName=sre-lab-${params.OWNER}"
        }
      }
    }
    stage('Quality gate') {
      steps {
        timeout(time: 5, unit: 'MINUTES') {
          waitForQualityGate abortPipeline: true
        }
      }
    }
    stage('Security') {
      steps {
        sh 'trivy fs --scanners vuln,secret,misconfig --severity HIGH,CRITICAL --exit-code 1 .'
      }
    }
    stage('Package') {
      steps {
        sh 'tar -czf "$ARTIFACT" app.py requirements.txt Dockerfile && sha256sum "$ARTIFACT" | tee "$ARTIFACT.sha256"'
        archiveArtifacts artifacts: 'sre-lab-*.tar.gz*', fingerprint: true
      }
    }
    stage('Publish') {
      steps {
        withCredentials([string(credentialsId: 'artifactory-token', variable: 'ART_TOKEN')]) {
          sh 'curl --fail-with-body -H "Authorization: Bearer $ART_TOKEN" -T "$ARTIFACT" "$ART_URL/training-local/$ARTIFACT"'
        }
      }
    }
  }
  post {
    always { deleteDir() }
  }
}
