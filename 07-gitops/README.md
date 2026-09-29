# GitOps

GitOps is an operational framework that applies DevOps best practices used for
application development -- version control, collaboration, compliance, CI/CD --
to infrastructure automation. In a GitOps workflow, Git is the single source of
truth for both application code and infrastructure definitions.

---

## Table of Contents

- [The Four GitOps Principles](#the-four-gitops-principles)
- [Push vs Pull Model](#push-vs-pull-model)
- [GitOps Tools](#gitops-tools)
- [Repository Strategies](#repository-strategies)
- [Directory Structure](#directory-structure)
- [Environment Promotion](#environment-promotion)
- [Drift Detection and Reconciliation](#drift-detection-and-reconciliation)
- [Secrets Management in GitOps](#secrets-management-in-gitops)
- [Getting Started with ArgoCD](#getting-started-with-argocd)

---

## The Four GitOps Principles

These principles were defined by the OpenGitOps project (a CNCF sandbox project)
and form the foundation of any GitOps implementation.

### 1. Declarative

The entire system -- applications, infrastructure, configuration -- must be
described declaratively. Instead of writing scripts that say "run these commands,"
you write manifests that say "the system should look like this."

```yaml
# Imperative (what NOT to do in GitOps):
#   kubectl create namespace production
#   kubectl run nginx --image=nginx:1.25 --replicas=3

# Declarative (the GitOps way):
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx
  namespace: production
spec:
  replicas: 3
  template:
    spec:
      containers:
        - name: nginx
          image: nginx:1.25
```

### 2. Versioned and Immutable

The desired state is stored in a version control system (Git), which provides
a complete audit trail. Every change is a commit with an author, timestamp,
and message. You can always answer "who changed what, when, and why."

- Every configuration change goes through a pull request
- Reviews and approvals are required before merging
- Rollback is as simple as `git revert`
- Tags and branches represent known-good states

### 3. Pulled Automatically

Agents inside the cluster (like ArgoCD or Flux) continuously pull the desired
state from Git and apply it. This is fundamentally different from CI/CD pipelines
that push changes into the cluster.

- The cluster pulls changes -- no external system needs cluster credentials
- Reduces the attack surface (no inbound access required)
- Changes are applied even if the CI/CD system is down

### 4. Continuously Reconciled

Software agents continuously observe the actual system state and attempt to
bring it in line with the desired state from Git. If someone manually changes
a resource in the cluster, the agent will detect the drift and correct it.

- Drift detection runs on a configurable interval (typically 3-5 minutes)
- Self-healing: manual changes are automatically reverted
- Alerts fire when the actual state diverges from the desired state

---

## Push vs Pull Model

### Push Model (Traditional CI/CD)

```
Developer --> Git --> CI Pipeline --> kubectl apply --> Cluster
```

- The CI/CD pipeline has credentials to access the cluster
- Changes are pushed from outside the cluster
- If the pipeline fails, changes stop flowing
- Harder to detect configuration drift

**Tools:** Jenkins, GitHub Actions, GitLab CI (when used with kubectl/helm)

### Pull Model (GitOps)

```
Developer --> Git <-- Agent (in cluster) --> Cluster
```

- An agent running inside the cluster watches the Git repository
- The agent pulls changes and applies them
- No external system needs direct cluster access
- Drift is detected and corrected automatically

**Tools:** ArgoCD, Flux, Rancher Fleet

### Which to Choose?

Most enterprises use a **hybrid approach**:
- **Push** for CI (build, test, publish container images)
- **Pull** for CD (deploy manifests to clusters via GitOps)

---

## GitOps Tools

### ArgoCD

The most popular GitOps tool for Kubernetes. Provides a web UI, CLI, and
declarative management via Custom Resources.

- Web-based dashboard for visualizing application state
- Multi-cluster support out of the box
- SSO integration (OIDC, LDAP, SAML)
- RBAC with project-level isolation
- ApplicationSets for templated multi-cluster deployments
- Health checks and sync status for all Kubernetes resources
- Used in these examples (see `argocd/` directory)

### Flux

A CNCF graduated project that takes a more modular, toolkit approach.

- Composed of specialized controllers (source, kustomize, helm, notification)
- Native support for Kustomize and Helm
- Image automation: can update Git when new container images are available
- Multi-tenancy through Kubernetes namespaces
- Lighter footprint than ArgoCD (no web UI by default)

### Rancher Fleet

GitOps at scale, designed for managing thousands of clusters.

- Built into Rancher but can run standalone
- Bundle-based deployment model
- Designed for edge computing scenarios with many small clusters

---

## Repository Strategies

### Monorepo

All environments and applications live in a single repository.

```
gitops-repo/
  apps/
    app-a/
      base/
      overlays/
        dev/
        staging/
        production/
    app-b/
      base/
      overlays/
        dev/
        staging/
        production/
  infrastructure/
    monitoring/
    ingress/
    cert-manager/
```

**Pros:**
- Single place to see everything
- Easier to make cross-cutting changes
- Simpler CI/CD setup

**Cons:**
- Access control is coarser (everyone can see everything)
- Large repos can become slow
- A bad commit can affect all environments

### Multi-Repo

Separate repositories for different concerns.

```
app-a-config/          # Application A manifests
app-b-config/          # Application B manifests
infra-config/          # Shared infrastructure
cluster-config-dev/    # Dev cluster state
cluster-config-prod/   # Prod cluster state
```

**Pros:**
- Fine-grained access control per repo
- Teams own their own repos
- Blast radius is limited

**Cons:**
- Harder to make cross-cutting changes
- More repos to manage
- Can lose the "big picture" view

### Recommendation for Beginners

Start with a **monorepo** using Kustomize overlays. It is simpler to manage
and gives you a single place to understand the full system state. Move to
multi-repo when team boundaries or security requirements demand it.

---

## Directory Structure

A well-organized GitOps repository follows a clear, predictable layout. This
is the structure used in these examples:

```
07-gitops/
  README.md                        # This file
  argocd/
    application.yml                # ArgoCD Application resource
    project.yml                    # ArgoCD AppProject with RBAC
    applicationset.yml             # ApplicationSet for multi-cluster
```

A typical production GitOps repository would look like:

```
gitops-repo/
  apps/                            # Application manifests
    frontend/
      base/                        # Base manifests (shared across envs)
        deployment.yaml
        service.yaml
        kustomization.yaml
      overlays/                    # Per-environment overrides
        dev/
          kustomization.yaml       # Dev-specific patches
          replica-count.yaml
        staging/
          kustomization.yaml
        production/
          kustomization.yaml
          replica-count.yaml
          resource-limits.yaml
    backend/
      base/
      overlays/
        dev/
        staging/
        production/
  infrastructure/                  # Cluster-wide infrastructure
    monitoring/
      prometheus/
      grafana/
    ingress/
      nginx-ingress/
    cert-manager/
    sealed-secrets/
  clusters/                        # Cluster-specific configuration
    dev-cluster/
      kustomization.yaml           # What apps/infra this cluster runs
    staging-cluster/
      kustomization.yaml
    prod-cluster/
      kustomization.yaml
  argocd/                          # ArgoCD configuration (app-of-apps)
    applications/
    projects/
    applicationsets/
```

---

## Environment Promotion

Promotion is the process of moving a change from development through staging
to production. In GitOps, promotion means updating the desired state in Git
for the target environment.

### Strategy 1: Branch-Based Promotion

```
main branch     --> dev environment
staging branch  --> staging environment
production branch --> production environment
```

A merge from `main` to `staging` promotes to staging. This is simple but
merge conflicts can be painful.

### Strategy 2: Directory-Based Promotion (Recommended)

```
overlays/dev/         --> dev environment
overlays/staging/     --> staging environment
overlays/production/  --> production environment
```

All environments live on the same branch (`main`). Promotion means updating
the image tag or configuration in the target overlay directory. This is the
Kustomize overlay approach.

```bash
# Promote to staging: update the image tag in the staging overlay
cd overlays/staging
kustomize edit set image myapp=myapp:v1.2.3
git add . && git commit -m "promote myapp v1.2.3 to staging"
git push
```

### Strategy 3: Automated Image Updates

Tools like Flux Image Automation or ArgoCD Image Updater can watch a
container registry and automatically create commits when new images appear.

```
New image pushed --> Tool detects it --> Git commit created --> Agent syncs
```

This reduces manual steps but requires careful policy configuration to avoid
promoting untested images.

### Promotion Best Practices

- Always promote the exact same image (same SHA) across environments
- Use pull requests for production promotions to enforce review
- Automate dev/staging promotions; gate production on approval
- Include smoke tests or canary analysis before marking promotion complete

---

## Drift Detection and Reconciliation

Drift occurs when the actual state of the cluster diverges from the desired
state defined in Git. Common causes include:

- Manual `kubectl edit` or `kubectl patch` commands
- Kubernetes controllers modifying resources (e.g., HPA changing replicas)
- Admission webhooks injecting sidecars or labels

### How ArgoCD Handles Drift

ArgoCD compares the desired state (from Git) with the live state (in the
cluster) on a configurable interval (default: 3 minutes).

**OutOfSync:** The live state differs from Git. ArgoCD shows this in the UI
and can optionally auto-sync to correct it.

**Self-Heal:** When enabled, ArgoCD automatically reverts manual changes.
This is configured per-application:

```yaml
syncPolicy:
  automated:
    selfHeal: true    # Revert manual changes
    prune: true       # Delete resources removed from Git
```

**Ignore Differences:** Some fields are expected to change at runtime
(like `status` or fields managed by controllers). You can tell ArgoCD
to ignore these:

```yaml
ignoreDifferences:
  - group: apps
    kind: Deployment
    jsonPointers:
      - /spec/replicas    # Let HPA manage this
```

---

## Secrets Management in GitOps

Storing secrets in Git (even private repos) is a security anti-pattern.
Several approaches exist for managing secrets in a GitOps workflow:

### Sealed Secrets (Bitnami)

Encrypts secrets client-side so they can be safely stored in Git. Only
the controller running in the cluster can decrypt them.

```bash
# Encrypt a secret
kubeseal --format yaml < secret.yaml > sealed-secret.yaml
# sealed-secret.yaml is safe to commit to Git
```

### External Secrets Operator

Syncs secrets from external secret stores (AWS Secrets Manager, HashiCorp
Vault, Azure Key Vault, GCP Secret Manager) into Kubernetes Secrets.

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: database-credentials
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: vault-backend
    kind: ClusterSecretStore
  target:
    name: db-credentials
  data:
    - secretKey: password
      remoteRef:
        key: secret/data/database
        property: password
```

### SOPS (Mozilla)

Encrypts specific values in YAML/JSON files using AWS KMS, GCP KMS, Azure
Key Vault, or PGP keys. Works well with Flux, which has native SOPS support.

### Recommendation

For production environments, use **External Secrets Operator** with a
dedicated secret store like HashiCorp Vault (see `05-devsecops/vault/`).
This provides centralized secret management, audit logging, rotation, and
dynamic secrets.

---

## Getting Started with ArgoCD

### Install ArgoCD

```bash
# Create the argocd namespace
kubectl create namespace argocd

# Install ArgoCD
kubectl apply -n argocd \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Wait for all pods to be ready
kubectl wait --for=condition=ready pod \
  --all -n argocd --timeout=300s
```

### Access the UI

```bash
# Get the initial admin password
argocd admin initial-password -n argocd

# Port-forward the ArgoCD server
kubectl port-forward svc/argocd-server -n argocd 8080:443

# Open https://localhost:8080 in your browser
# Login: admin / <password from above>
```

### Install the CLI

```bash
# Linux
curl -sSL -o argocd \
  https://github.com/argoproj/argo-cd/releases/latest/download/argocd-linux-amd64
chmod +x argocd
sudo mv argocd /usr/local/bin/

# Login
argocd login localhost:8080
```

### Deploy Your First Application

```bash
# Apply the Application manifest from this repo
kubectl apply -f argocd/application.yml

# Or use the CLI
argocd app create my-app \
  --repo https://github.com/your-org/gitops-repo.git \
  --path apps/frontend/overlays/dev \
  --dest-server https://kubernetes.default.svc \
  --dest-namespace frontend-dev \
  --sync-policy automated
```

### Verify the Deployment

```bash
# Check application status
argocd app get my-app

# Watch sync status
argocd app wait my-app --sync

# View application in the web UI at https://localhost:8080
```

---

## Further Reading

- [OpenGitOps Principles](https://opengitops.dev/) -- The CNCF-backed standard
- [ArgoCD Documentation](https://argo-cd.readthedocs.io/) -- Official ArgoCD docs
- [Flux Documentation](https://fluxcd.io/docs/) -- Official Flux docs
- [GitOps Working Group](https://github.com/gitops-working-group/gitops-working-group)
- [Kustomize Documentation](https://kustomize.io/) -- Overlay-based config management

---

## What's in This Directory

| File | Description |
|------|-------------|
| `argocd/application.yml` | ArgoCD Application manifest with sync policies |
| `argocd/project.yml` | ArgoCD AppProject with RBAC and sync windows |
| `argocd/applicationset.yml` | ApplicationSet for multi-cluster deployment |
