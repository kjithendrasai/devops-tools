pipeline {
    agent any
    // {
    //     label 'agent-shared-1'
    // }
    // tools {
    //     jdk 'jdk-27'
    // }
    parameters {
        string (name: 'TARGET', defaultValue: 'dev', description: 'Environment value')
        choice (name: 'LEVEL', choices: ['quick', 'full'], description: 'How much to run')
        booleanParam(name: 'Fail_on_purpose', defaultValue: false, description: 'Fail the build')
    }
    environment {
        APP_NAME = 'sre-lab'
        greetings = "building ${env.JOB_NAME}"
        AWS_DEFAULT_REGION    = 'ap-south-2'
        AWS_ACCESS_KEY_ID     = credentials('aws-access-key-id')
        AWS_SECRET_ACCESS_KEY = credentials('aws-secret-access-key')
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
                aws sts get-caller-identity
                terraform init
                terraform plan
                '''
            }
        }
        stage('apply'){
            steps {
                sh '''
                cd ec2-tools
                terraform apply -auto-approve
                '''
            }
        }
    }
}