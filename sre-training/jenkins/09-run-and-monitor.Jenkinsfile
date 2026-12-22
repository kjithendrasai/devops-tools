pipeline {
  agent { label 'linux-lab' }
  parameters {
    booleanParam(name: 'FAIL_MODE', defaultValue: false, description: 'Tick to make the app answer 503, so the error-rate alert fires')
    string(name: 'LOAD_SECONDS', defaultValue: '180', description: 'How long to send traffic, in seconds')
  }
  options {
    timestamps()
    timeout(time: 20, unit: 'MINUTES')
    disableConcurrentBuilds()
  }
  stages {
    stage('Check agent') {
      steps {
        sh '''
          ME="${JOB_NAME%%/*}"
          case "$NODE_NAME" in agent-*)
            [ "$ME" = "$JOB_NAME" ] || [ "$NODE_NAME" = "agent-$ME" ] || { echo "This build ran on $NODE_NAME, not on your agent agent-$ME. Change agent { label 'linux-lab' } to agent { label '$ME' } and build again."; exit 1; } ;;
          esac
          echo "Running on $NODE_NAME as $ME"
        '''
      }
    }
    stage('Build image') {
      steps {
        sh 'docker build -t sre-lab:${BUILD_NUMBER} -t sre-lab:latest .'
      }
    }
    stage('Run app on port 8080') {
      steps {
        sh '''
          docker rm -f sre-lab >/dev/null 2>&1 || true
          FM=0; [ "$FAIL_MODE" = true ] && FM=1
          docker run -d --name sre-lab --restart unless-stopped -p 8080:8080 \
            -e FAIL_MODE=$FM -e APP_VERSION=build-$BUILD_NUMBER sre-lab:latest
          for i in $(seq 1 30); do curl -fs localhost:8080/healthz && break; sleep 1; done
          echo; echo "FAIL_MODE=$FM. The metrics Prometheus reads:"
          curl -s localhost:8080/metrics | grep '^lab_http' | head -5
        '''
      }
    }
    stage('Send traffic') {
      steps {
        sh '''
          end=$(( $(date +%s) + LOAD_SECONDS )); n=0
          while [ "$(date +%s)" -lt "$end" ]; do curl -s -o /dev/null localhost:8080/; n=$((n+1)); sleep 0.2; done
          echo "Sent $n requests"
          curl -s localhost:8080/metrics | grep '^lab_http_requests_total'
        '''
      }
    }
  }
  post {
    always {
      echo "Grafana: ${env.LAB_GRAFANA_URL ?: 'ask your trainer'} > Dashboards > Lab > Sample app SLO, owner = your name. Alerts: ${env.LAB_PROMETHEUS_URL ?: 'Prometheus'}/alerts"
    }
  }
}
