pipeline {
  agent any

  parameters {
    choice(name: 'ACTION', choices: ['deploy', 'rollback'], description: 'deploy to roll out, rollback to restore the previous image')
    booleanParam(name: 'BROKEN', defaultValue: false, description: 'build the API in a crashing state to practice rollback')
  }

  environment {
    DIND = 'tcp://dind:2375'
    HOST = 'unix:///var/run/host.sock'
  }

  stages {
    stage('Checkout') {
      steps {
        checkout scm
        script {
          env.VERSION = readFile('VERSION').trim()
          env.SHA = sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()
          echo "VERSION=${env.VERSION} SHA=${env.SHA} ACTION=${params.ACTION} BROKEN=${params.BROKEN}"
        }
      }
    }

    stage('Build') {
      when {
        expression { params.ACTION == 'deploy' }
      }
      steps {
        sh """
          set -e
          docker -H ${DIND} build --build-arg VERSION=${env.VERSION} --build-arg SIMULATE_CRASH=${params.BROKEN} -t registry:5000/api:${env.SHA}-${env.VERSION} ./app/backend
          docker -H ${DIND} build --build-arg VERSION=${env.VERSION} -t registry:5000/web:${env.SHA}-${env.VERSION} ./app/frontend
          docker -H ${DIND} push registry:5000/api:${env.SHA}-${env.VERSION}
          docker -H ${DIND} push registry:5000/web:${env.SHA}-${env.VERSION}
        """
      }
    }

    stage('Test') {
      steps {
        sh """
          set -e
          docker -H ${DIND} run --rm -v /repo/app/backend:/src -w /src mcr.microsoft.com/dotnet/sdk:10.0 sh -c 'rm -rf bin obj tests/backend.Tests/bin tests/backend.Tests/obj && dotnet test backend.slnx'
          docker -H ${DIND} run --rm -v /repo/app/frontend:/src -w /src node:22-alpine sh -c 'rm -rf dist && npm ci && npx ng build --configuration production'
        """
      }
    }

    stage('Deploy') {
      steps {
        script {
          if (params.ACTION == 'rollback') {
            sh """
              set -e
              docker -H ${HOST} service rollback demo_api
              docker -H ${HOST} service rollback demo_web
            """
          } else {
            sh """
              set -e
              docker -H ${HOST} service update --env-add APP_VERSION=${env.VERSION} --image localhost:5000/api:${env.SHA}-${env.VERSION} demo_api
              docker -H ${HOST} service update --image localhost:5000/web:${env.SHA}-${env.VERSION} demo_web
            """
          }
        }
      }
    }

    stage('Verify') {
      steps {
        sh '''
          set -e
          for i in $(seq 1 20); do
            api=$(curl -fsS http://host.docker.internal:8080/api/version)
            web=$(curl -fsS http://host.docker.internal:8080/assets/version.json | sed -E 's/.*"version"[[:space:]]*:[[:space:]]*"([^"]+)".*/\\1/')
            health=$(curl -fsS http://host.docker.internal:8080/api/health)
            echo "$i api=$api web=$web health=$health"
            test "$api" = "$web"
            test "$health" = "ok"
            sleep 0.5
          done
        '''
      }
    }
  }
}
