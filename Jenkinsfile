pipeline {
    agent 
    {
        label 'agent-shared-1'
    }
    tools {
        jdk 'jdk-27'
    }
    parameters {
        string (name: 'TARGET', defaultValue: 'dev', description: 'Environment value')
        choice (name: 'LEVEL', choices: ['quick', 'full'], description: 'How much to run')
        booleanParam(name: 'Fail_on_purpose', defaultValue: false, description: 'Fail the build')
    }
    environment {
        APP_NAME = 'sre-lab'
        greetings = "building ${env.JOB_NAME}"
    }

    stages {
        stage('Always run'){
            steps{
                echo "Target is ${params.TARGET}, level is ${params.LEVEL}"
            }
        }
        stage('when full') {
            when { expression { params.LEVEL == 'full' }}
            steps {
                echo "Running the full set"
            }
        }
        stage('info') {
            steps {
                echo "${greetings}, build number ${env.BUILD_NUMBER}"
            }
        }
        stage('Hello') {
            steps {
                echo 'Hello World'
            }
        }
        stage('Tools') {
            steps {
                sh '''
                    git --version
                    docker --version
                    terraform version
                    python3 --version
                    java --version
                '''
            }
        }
        stage('plan'){
            steps {
                sh '''
                cd ec2-tools
                terraform init
                terraform plan
                '''
            }
        }
    }
}