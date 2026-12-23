pipeline {
    agent any
    environment {
        IMAGE = 'sghosh17/sre-lab'
        TAG   = "${env.BUILD_NUMBER}"
        NS    = 'user23'
    }
    stages {
        stage('Build image') {
            steps {
                sh 'docker build -t $IMAGE:$TAG .'
            }
        }
        stage('Push to Docker Hub') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'docker-user23',
                                 usernameVariable: 'DH_USER', passwordVariable: 'DH_TOKEN')]) {
                    sh '''
                        echo "$DH_TOKEN" | docker login -u "$DH_USER" --password-stdin
                        docker push $IMAGE:$TAG
                        docker logout
                    '''
                }
            }
        }
        stage('Deploy to Kubernetes') {
            steps {
                sh '''
                
                    kubectl create namespace $NS --dry-run=client -o yaml | kubectl apply -f -
                    kubectl create deployment sre-lab --image=$IMAGE:$TAG --port=8080 -n $NS \
                      --dry-run=client -o yaml | kubectl apply -f -
                    kubectl rollout status deployment/sre-lab -n $NS --timeout=180s
                    kubectl get pods -n $NS -o wide
                '''
            }
        }
    }
}