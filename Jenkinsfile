pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 25, unit: 'MINUTES')
    }

    triggers {
        pollSCM('H/15 * * * *')
    }

    environment {
        APP_NAME = 'hospital-management'
        APP_PORT = '8080'

        AWS_REGION = 'us-east-1'
        AWS_ACCOUNT_ID = '194154437225'
        ECR_REPOSITORY = 'hospital-management'
        ECR_REGISTRY = '194154437225.dkr.ecr.us-east-1.amazonaws.com'
        ECR_IMAGE = '194154437225.dkr.ecr.us-east-1.amazonaws.com/hospital-management'
        IMAGE_TAG = "build-${BUILD_NUMBER}"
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
                    set -eu

                    docker build --pull \
                      -t ${ECR_IMAGE}:${IMAGE_TAG} .

                    echo "Built image: ${ECR_IMAGE}:${IMAGE_TAG}"
                '''
            }
        }

        stage('Trivy Image Scan') {
            steps {
                sh '''
                    trivy image \
                      --severity HIGH,CRITICAL \
                      --exit-code 0 \
                      ${ECR_IMAGE}:${IMAGE_TAG}
                '''
            }
        }

        stage('ECR Login and Push') {
            steps {
                sh '''
                    set -eu

                    aws sts get-caller-identity

                    aws ecr get-login-password \
                      --region ${AWS_REGION} \
                    | docker login \
                      --username AWS \
                      --password-stdin ${ECR_REGISTRY}

                    docker push ${ECR_IMAGE}:${IMAGE_TAG}

                    echo "Image successfully pushed to ECR"
                '''
            }
        }

        stage('Deploy from ECR to EC2') {
            steps {
                sh '''
                    set -eu

                    NEW_IMAGE="${ECR_IMAGE}:${IMAGE_TAG}"
                    PREVIOUS="${APP_NAME}-previous"

                    echo "Pulling deployment image from ECR..."
                    docker pull "${NEW_IMAGE}"

                    # Remove any stale rollback container.
                    docker rm -f "${PREVIOUS}" >/dev/null 2>&1 || true

                    # Preserve the currently running application.
                    if docker inspect "${APP_NAME}" >/dev/null 2>&1; then
                        docker stop "${APP_NAME}"
                        docker rename "${APP_NAME}" "${PREVIOUS}"
                    fi

                    restore_previous() {
                        docker rm -f "${APP_NAME}" >/dev/null 2>&1 || true

                        if docker inspect "${PREVIOUS}" >/dev/null 2>&1; then
                            docker rename "${PREVIOUS}" "${APP_NAME}"
                            docker start "${APP_NAME}"
                            echo "Previous application version restored."
                        fi
                    }

                    # Start the new ECR image.
                    if ! docker run -d \
                        --name "${APP_NAME}" \
                        --restart unless-stopped \
                        -p ${APP_PORT}:8080 \
                        "${NEW_IMAGE}"; then

                        restore_previous
                        exit 1
                    fi

                    # Wait for application HTTP response.
                    HEALTHY=0

                    for attempt in $(seq 1 12); do
                        if curl -fsS \
                            http://127.0.0.1:${APP_PORT}/ \
                            >/dev/null; then

                            HEALTHY=1
                            break
                        fi

                        echo "Waiting for application... attempt ${attempt}/12"
                        sleep 5
                    done

                    if [ "${HEALTHY}" -ne 1 ]; then
                        echo "New deployment failed health verification."
                        restore_previous
                        exit 1
                    fi

                    # Deployment passed; remove rollback container.
                    docker rm -f "${PREVIOUS}" >/dev/null 2>&1 || true

                    echo "Deployment successful: ${NEW_IMAGE}"
                    curl -I http://127.0.0.1:${APP_PORT}/
                '''
            }
        }
    }

    post {
        success {
            echo 'Hospital Management CI/CD pipeline completed successfully.'
        }

        failure {
            echo 'Pipeline failed. Check stage logs and deployment status.'
        }

        always {
            sh '''
                free -h
                docker ps --format "table {{.Names}}\\t{{.Image}}\\t{{.Status}}\\t{{.Ports}}"
            '''
        }
    }
}
