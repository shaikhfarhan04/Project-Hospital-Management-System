pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 20, unit: 'MINUTES')
    }

    triggers {
        pollSCM('H/15 * * * *')
    }

    environment {
        APP_NAME = 'hospital-management'
        IMAGE_NAME = 'hospital-management'
        APP_PORT = '8080'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                sh 'git log -1 --oneline'
            }
        }

        stage('Validate') {
            steps {
                sh '''
                    set -eu
                    test -f Dockerfile
                    test -d assets
                    ls *.html >/dev/null
                    echo "Project validation passed"
                '''
            }
        }

        stage('Trivy Filesystem Scan') {
            steps {
                sh '''
                    trivy fs \
                      --scanners vuln,misconfig,secret \
                      --severity HIGH,CRITICAL \
                      --exit-code 0 \
                      --skip-dirs .git \
                      .
                '''
            }
        }

        stage('Docker Build') {
            steps {
                sh '''
                    docker build --pull \
                      -t ${IMAGE_NAME}:${BUILD_NUMBER} .
                '''
            }
        }

        stage('Trivy Image Scan') {
            steps {
                sh '''
                    trivy image \
                      --severity HIGH,CRITICAL \
                      --exit-code 0 \
                      ${IMAGE_NAME}:${BUILD_NUMBER}
                '''
            }
        }

        stage('Deploy to EC2') {
            steps {
                sh '''
                    set -eu

                    NEW_IMAGE="${IMAGE_NAME}:${BUILD_NUMBER}"

                    docker rm -f ${APP_NAME}-previous >/dev/null 2>&1 || true

                    if docker inspect ${APP_NAME} >/dev/null 2>&1; then
                        docker stop ${APP_NAME}
                        docker rename ${APP_NAME} ${APP_NAME}-previous
                    fi

                    if ! docker run -d \
                        --name ${APP_NAME} \
                        --restart unless-stopped \
                        -p ${APP_PORT}:8080 \
                        "${NEW_IMAGE}"; then

                        docker rm -f ${APP_NAME} >/dev/null 2>&1 || true

                        if docker inspect ${APP_NAME}-previous >/dev/null 2>&1; then
                            docker rename ${APP_NAME}-previous ${APP_NAME}
                            docker start ${APP_NAME}
                        fi

                        echo "Deployment failed; previous version restored"
                        exit 1
                    fi

                    HEALTHY=0

                    for attempt in $(seq 1 12); do
                        if curl -fsS http://127.0.0.1:${APP_PORT}/ >/dev/null; then
                            HEALTHY=1
                            break
                        fi
                        sleep 5
                    done

                    if [ "$HEALTHY" -ne 1 ]; then
                        docker rm -f ${APP_NAME} >/dev/null 2>&1 || true

                        if docker inspect ${APP_NAME}-previous >/dev/null 2>&1; then
                            docker rename ${APP_NAME}-previous ${APP_NAME}
                            docker start ${APP_NAME}
                        fi

                        echo "Smoke test failed; previous version restored"
                        exit 1
                    fi

                    docker rm -f ${APP_NAME}-previous >/dev/null 2>&1 || true

                    echo "Deployment successful"
                    curl -I http://127.0.0.1:${APP_PORT}/
                '''
            }
        }
    }

    post {
        success {
            echo 'Hospital Management deployment completed successfully.'
        }

        failure {
            echo 'Pipeline failed. Review the stage logs and deployment status.'
        }

        always {
            sh 'free -h'
            sh 'docker ps --format "table {{.Names}}\\t{{.Status}}\\t{{.Ports}}"'
        }
    }
}
