# CI/CD — Continuous Integration & Continuous Deployment

Master the automation pipelines that power modern software delivery. Learn Jenkins, GitHub Actions, GitLab CI, and Argo Workflows for building, testing, and deploying code at scale.

## Why CI/CD?

In enterprise environments, manual deployments don't scale. You need:
- **Automated testing** on every commit
- **Consistent builds** across environments
- **Fast feedback** to developers (minutes, not hours)
- **Audit trail** of what was deployed when and by whom
- **Rollback capability** when things go wrong
- **Security scanning** in the pipeline (shift-left)

CI/CD pipelines make this possible.

## Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| Docker | 24.x+ | [docs.docker.com](https://docs.docker.com/engine/install/) |
| Git | 2.x+ | Pre-installed on most Linux |
| kubectl | 1.28+ | (For K8s deployments) |
| GitHub CLI | 2.x+ | `sudo dnf install gh` |

## Module Structure

```
14-cicd/
├── README.md                    # You are here
│
├── jenkins/                     # Jenkins CI/CD
│   ├── Dockerfile               # Custom Jenkins image with plugins
│   ├── docker-compose.yml       # Jenkins + Docker-in-Docker
│   ├── Jenkinsfile              # Declarative pipeline
│   ├── Jenkinsfile.scripted     # Scripted pipeline
│   ├── multibranch-pipeline.groovy
│   ├── shared-library/          # Reusable pipeline code
│   └── plugins.txt              # Required plugins list
│
├── github-actions/              # GitHub Actions workflows
│   ├── .github/workflows/
│   │   ├── ci.yml               # Build & test on PR
│   │   ├── cd.yml               # Deploy on merge to main
│   │   ├── docker-build.yml     # Build & push Docker images
│   │   ├── security-scan.yml    # Trivy, Snyk, CodeQL
│   │   ├── terraform.yml        # Infrastructure deployment
│   │   └── reusable-workflow.yml # Reusable workflow template
│   ├── composite-actions/       # Custom composite actions
│   └── self-hosted-runner/      # Setup for self-hosted runners
│
├── gitlab-ci/                   # GitLab CI/CD
│   ├── .gitlab-ci.yml           # Multi-stage pipeline
│   ├── templates/               # Job templates
│   ├── docker-registry.yml      # Docker build & push
│   ├── kubernetes-deploy.yml    # Deploy to K8s
│   └── security-scanning.yml    # SAST, DAST, dependency scan
│
└── argo-workflows/              # Argo Workflows for K8s
    ├── workflow-template.yml    # Reusable workflow template
    ├── ci-pipeline.yml          # Build, test, push
    ├── parallel-steps.yml       # Parallel execution
    └── dag-workflow.yml         # Directed Acyclic Graph workflow
```

## Quick Start

### Jenkins

```bash
# Start Jenkins with Docker-in-Docker
cd jenkins/
docker-compose up -d

# Get initial admin password
docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword

# Access Jenkins at http://localhost:8080
# Install suggested plugins + Docker, Kubernetes, Pipeline plugins

# Create a pipeline job pointing to Jenkinsfile
# Trigger a build
```

### GitHub Actions

```bash
# Copy workflow files to your repo
cp -r github-actions/.github .

# Push to GitHub
git add .github/workflows/
git commit -m "Add CI/CD workflows"
git push

# Workflows run automatically on push/PR
# View results at https://github.com/<user>/<repo>/actions
```

### GitLab CI

```bash
# Copy .gitlab-ci.yml to your repo root
cp gitlab-ci/.gitlab-ci.yml .

# Push to GitLab
git add .gitlab-ci.yml
git commit -m "Add GitLab CI pipeline"
git push

# Pipeline runs automatically
# View at https://gitlab.com/<user>/<repo>/-/pipelines
```

### Argo Workflows

```bash
# Install Argo Workflows on K8s
kubectl create ns argo
kubectl apply -n argo -f https://github.com/argoproj/argo-workflows/releases/latest/download/install.yaml

# Submit a workflow
kubectl apply -f argo-workflows/ci-pipeline.yml

# Watch progress
argo watch ci-pipeline-xxxxx

# View logs
argo logs ci-pipeline-xxxxx
```

## Pipeline Stages Explained

A typical CI/CD pipeline has these stages:

```
┌─────────┐   ┌─────────┐   ┌─────────┐   ┌─────────┐   ┌─────────┐
│ Checkout│──▶│  Build  │──▶│  Test   │──▶│ Security│──▶│ Deploy  │
└─────────┘   └─────────┘   └─────────┘   └─────────┘   └─────────┘
     │             │             │             │             │
     │             │             │             │             │
  Clone repo   Compile code  Unit tests   SAST/DAST    Push to prod
  from Git    Build Docker   Integration  Image scan   K8s/Cloud
              image         E2E tests    Vuln check   Blue/Green
```

### 1. Checkout
Clone source code from Git. In GitHub Actions, this is `actions/checkout@v4`.

### 2. Build
- Compile code (Go, Java, etc.)
- Install dependencies (`npm install`, `pip install`)
- Build Docker images
- Run linters (ESLint, Pylint)

### 3. Test
- **Unit tests**: Test individual functions
- **Integration tests**: Test component interactions
- **E2E tests**: Test full user workflows
- **Code coverage**: Ensure 80%+ coverage (configurable)

### 4. Security
- **SAST**: Static analysis (SonarQube, Snyk)
- **Dependency scanning**: Check for vulnerable libraries
- **Secret scanning**: Prevent credential leaks (gitleaks)
- **Container scanning**: Scan Docker images (Trivy, Anchore)
- **DAST**: Dynamic testing on running app

### 5. Deploy
- **Dev**: Automatic on every commit to `develop`
- **Staging**: Automatic on merge to `main`
- **Production**: Manual approval or automated canary/blue-green

## Jenkins Pipeline Example

**Jenkinsfile** (Declarative):
```groovy
pipeline {
    agent any
    
    environment {
        DOCKER_IMAGE = "myapp:${env.BUILD_NUMBER}"
        REGISTRY = "docker.io/myorg"
    }
    
    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }
        
        stage('Build') {
            steps {
                sh 'docker build -t ${DOCKER_IMAGE} .'
            }
        }
        
        stage('Test') {
            parallel {
                stage('Unit Tests') {
                    steps {
                        sh 'docker run ${DOCKER_IMAGE} pytest tests/unit'
                    }
                }
                stage('Lint') {
                    steps {
                        sh 'docker run ${DOCKER_IMAGE} flake8 .'
                    }
                }
            }
        }
        
        stage('Security Scan') {
            steps {
                sh 'trivy image ${DOCKER_IMAGE}'
            }
        }
        
        stage('Push') {
            when {
                branch 'main'
            }
            steps {
                sh '''
                    docker tag ${DOCKER_IMAGE} ${REGISTRY}/${DOCKER_IMAGE}
                    docker push ${REGISTRY}/${DOCKER_IMAGE}
                '''
            }
        }
        
        stage('Deploy') {
            when {
                branch 'main'
            }
            steps {
                sh 'kubectl set image deployment/myapp app=${REGISTRY}/${DOCKER_IMAGE}'
            }
        }
    }
    
    post {
        always {
            cleanWs()
        }
        failure {
            emailext to: 'team@example.com',
                     subject: "Build Failed: ${env.JOB_NAME} #${env.BUILD_NUMBER}",
                     body: "Check console output at ${env.BUILD_URL}"
        }
    }
}
```

## GitHub Actions Workflow Example

**.github/workflows/ci.yml**:
```yaml
name: CI Pipeline

on:
  push:
    branches: [main, develop]
  pull_request:
    branches: [main]

env:
  REGISTRY: ghcr.io
  IMAGE_NAME: ${{ github.repository }}

jobs:
  build-and-test:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      packages: write
    
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      
      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v3
      
      - name: Log in to Container Registry
        uses: docker/login-action@v3
        with:
          registry: ${{ env.REGISTRY }}
          username: ${{ github.actor }}
          password: ${{ secrets.GITHUB_TOKEN }}
      
      - name: Build Docker image
        uses: docker/build-push-action@v5
        with:
          context: .
          push: false
          tags: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
          cache-from: type=gha
          cache-to: type=gha,mode=max
      
      - name: Run tests
        run: |
          docker run ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }} \
            pytest tests/ --cov=app --cov-report=xml
      
      - name: Security scan
        uses: aquasecurity/trivy-action@master
        with:
          image-ref: ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
          format: 'sarif'
          output: 'trivy-results.sarif'
      
      - name: Upload scan results
        uses: github/codeql-action/upload-sarif@v2
        with:
          sarif_file: 'trivy-results.sarif'
      
      - name: Push image
        if: github.ref == 'refs/heads/main'
        uses: docker/build-push-action@v5
        with:
          context: .
          push: true
          tags: |
            ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:${{ github.sha }}
            ${{ env.REGISTRY }}/${{ env.IMAGE_NAME }}:latest
```

## GitLab CI Pipeline Example

**.gitlab-ci.yml**:
```yaml
stages:
  - build
  - test
  - security
  - deploy

variables:
  DOCKER_IMAGE: $CI_REGISTRY_IMAGE:$CI_COMMIT_SHORT_SHA
  DOCKER_DRIVER: overlay2

before_script:
  - docker login -u $CI_REGISTRY_USER -p $CI_REGISTRY_PASSWORD $CI_REGISTRY

build:
  stage: build
  script:
    - docker build -t $DOCKER_IMAGE .
    - docker push $DOCKER_IMAGE
  only:
    - main
    - develop

test:unit:
  stage: test
  script:
    - docker run $DOCKER_IMAGE pytest tests/unit --junitxml=report.xml
  artifacts:
    reports:
      junit: report.xml

test:integration:
  stage: test
  script:
    - docker-compose up -d
    - docker-compose exec -T app pytest tests/integration
    - docker-compose down

security:sast:
  stage: security
  script:
    - docker run --rm -v $(pwd):/src returntocorp/semgrep semgrep --config=auto /src

security:trivy:
  stage: security
  script:
    - trivy image --exit-code 1 --severity HIGH,CRITICAL $DOCKER_IMAGE

deploy:staging:
  stage: deploy
  script:
    - kubectl config use-context staging
    - kubectl set image deployment/myapp app=$DOCKER_IMAGE
    - kubectl rollout status deployment/myapp
  only:
    - main
  environment:
    name: staging

deploy:production:
  stage: deploy
  script:
    - kubectl config use-context production
    - kubectl set image deployment/myapp app=$DOCKER_IMAGE
    - kubectl rollout status deployment/myapp
  only:
    - main
  when: manual
  environment:
    name: production
```

## Best Practices

### Pipeline Design
- **Keep pipelines fast**: Parallelize tests, use caching
- **Fail fast**: Run quick checks first (linting, unit tests)
- **Idempotent**: Pipeline should produce same result on re-run
- **Versioned**: Store pipeline config in Git with code

### Security
- **Never store secrets in code**: Use CI/CD secret management
- **Scan dependencies**: Fail builds on high/critical vulnerabilities
- **Sign artifacts**: Verify build provenance
- **Least privilege**: CI/CD service accounts should have minimal permissions

### Testing
- **80%+ code coverage**: Track and enforce
- **Run tests in containers**: Consistent environment
- **Separate unit/integration/E2E**: Different cadences
- **Test in production-like environment**: Staging mirrors prod

### Deployments
- **Blue/Green**: Zero downtime, instant rollback
- **Canary**: Gradual rollout to subset of users
- **Feature flags**: Decouple deploy from release
- **Automated rollback**: Revert on failed health checks

### Observability
- **Log everything**: Build logs, test results, deployment events
- **Track metrics**: Build time, failure rate, MTTR
- **Alert on failures**: Notify team immediately
- **Audit trail**: Who deployed what when

## Integration with Other Modules

- **01-docker**: Build images in CI/CD
- **02-terraform**: Deploy infrastructure in pipelines
- **04-monitoring**: Send metrics to Prometheus
- **05-devsecops**: Security scanning in pipelines
- **07-gitops**: ArgoCD watches Git for deployments
- **13-kubernetes**: Deploy to K8s clusters

## Resources

- [Jenkins Documentation](https://www.jenkins.io/doc/)
- [GitHub Actions Docs](https://docs.github.com/en/actions)
- [GitLab CI/CD](https://docs.gitlab.com/ee/ci/)
- [Argo Workflows](https://argoproj.github.io/workflows/)
- [DORA Metrics](https://cloud.google.com/blog/products/devops-sre/using-the-four-keys-to-measure-your-devops-performance)

## Next Steps

After setting up CI/CD:
1. **GitOps** (module 07) — Automate deployments with ArgoCD
2. **Kubernetes** (module 13) — Deploy containerized apps
3. **Monitoring** (module 04) — Track pipeline performance
