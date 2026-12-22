pipeline {

    agent {
        kubernetes {
            defaultContainer 'node-tool'
            yamlFile 'agent.yaml'
        }
    }

    environment {
        DH_REPO = 'lubiano83/tarea-final'
        GH_REPO = 'ghcr.io/lubiano83/tarea-final'
        K8S_NAMESPACE = 'ns-jose-pablo-lubiano'
        DEPLOYMENT = 'app-jose-pablo-lubiano'
        CONTAINER_NAME = 'tarea-final'
        IMAGE_TAG = 'jose-pablo-lubiano'
        APP_VERSION = '3.0.0'
    }

    stages {

        stage('install') {
            steps {
                sh 'corepack enable'
                sh 'pnpm --version'
                sh 'node --version'
                sh 'pnpm install --frozen-lockfile'
            }
        }

        stage('test') {
            steps {
                sh 'pnpm lint'
                sh 'pnpm test'
            }
        }

        stage('build') {
            steps {
                sh 'pnpm build'
            }
        }

        stage('push') {
            steps {
                container('buildkit') {
                    sh 'buildctl-daemonless.sh -v'

                    sh '''
                        export DOCKER_CONFIG=/docker-config/registries

                        buildctl-daemonless.sh build \
                        --frontend dockerfile.v0 \
                        --local context=. \
                        --local dockerfile=. \
                        --output "type=image,\\"name=${DH_REPO}:${IMAGE_TAG},${DH_REPO}:${APP_VERSION},${GH_REPO}:${IMAGE_TAG},${GH_REPO}:${APP_VERSION}\\",push=true"
                    '''
                }
            }
        }

        stage('deploy') {
            steps {
                container('kubectl-tool') {
                    sh '''
                        kubectl get deployments -n ${K8S_NAMESPACE}

                        kubectl set image deployment/${DEPLOYMENT} \
                        ${CONTAINER_NAME}=${DH_REPO}:${IMAGE_TAG} \
                        -n ${K8S_NAMESPACE}

                        kubectl rollout restart deployment/${DEPLOYMENT} \
                        -n ${K8S_NAMESPACE}

                        kubectl rollout status deployment/${DEPLOYMENT} \
                        -n ${K8S_NAMESPACE} \
                        --timeout=180s
                    '''
                }
            }
        }
    }
}