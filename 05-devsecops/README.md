# DevSecOps -- Integrating Security into the DevOps Pipeline

## What is DevSecOps?

DevSecOps extends DevOps by embedding security practices into every phase of the
software development lifecycle. Rather than treating security as a final gate
before production, DevSecOps makes security a shared responsibility across
development, operations, and security teams.

The core idea: **security is not a phase -- it is a property of the entire
pipeline.**

## The Shift-Left Philosophy

Traditional security testing happens late in the development cycle ("shifting
right"), where vulnerabilities are expensive to fix and often delay releases.
Shift-left security moves testing earlier:

```
Traditional:  Code -> Build -> Test -> Deploy -> [Security Review] -> Production
Shift-Left:   [Security] -> Code -> [Security] -> Build -> [Security] -> Deploy -> Production
```

**Why shift left?**

- Bugs found during development cost 6-10x less to fix than in production.
- Developers get immediate feedback, building security awareness over time.
- Automated checks prevent entire classes of vulnerabilities from reaching production.
- Compliance evidence is generated continuously, not assembled at audit time.

## Security Pipeline Stages

A mature DevSecOps pipeline includes security checks at every stage:

### 1. Pre-Commit (Developer Workstation)
- **Secret scanning** -- Detect API keys, passwords, and tokens before they enter
  version control. Tools: gitleaks, detect-secrets, truffleHog.
- **Linting** -- Catch insecure patterns in Dockerfiles, shell scripts, Terraform,
  and application code. Tools: hadolint, shellcheck, tflint.

### 2. Static Application Security Testing (SAST)
- Analyze source code without executing it to find vulnerabilities like SQL
  injection, XSS, buffer overflows, and insecure deserialization.
- Tools: SonarQube, Semgrep, Checkmarx, CodeQL.
- Runs in CI on every pull request.

### 3. Software Composition Analysis (SCA)
- Scan third-party dependencies for known CVEs.
- Tools: Dependabot, Snyk, OWASP Dependency-Check, Renovate.
- Monitors both direct and transitive dependencies.

### 4. Container Security
- Scan container images for OS-level and application-level vulnerabilities.
- Verify base image provenance and enforce trusted registries.
- Tools: Trivy, Grype, Clair, Anchore.

### 5. Infrastructure as Code (IaC) Scanning
- Detect misconfigurations in Terraform, CloudFormation, Kubernetes manifests,
  and Helm charts before they are applied.
- Tools: Trivy, Checkov, tfsec, KICS.

### 6. Dynamic Application Security Testing (DAST)
- Test the running application by sending crafted requests and analyzing responses.
- Finds vulnerabilities that static analysis cannot, such as authentication
  bypasses and runtime injection flaws.
- Tools: OWASP ZAP, Burp Suite, Nuclei.

### 7. Policy as Code
- Express organizational security policies as code that can be version-controlled,
  tested, and enforced automatically.
- Enforce constraints like "no privileged containers" or "all resources must have
  cost-center labels."
- Tools: Open Policy Agent (OPA), Kyverno, Sentinel.

### 8. Secrets Management
- Centralized storage and dynamic generation of secrets (database credentials,
  API keys, TLS certificates).
- Secrets are never stored in code, environment variables, or config files.
- Tools: HashiCorp Vault, AWS Secrets Manager, Azure Key Vault, CyberArk.

## Directory Layout

```
05-devsecops/
|-- README.md                          # This file
|-- secret-scanning/
|   |-- pre-commit-config.yaml         # Pre-commit hooks (gitleaks, hadolint, shellcheck, tflint)
|   |-- gitleaks.toml                  # Gitleaks custom rules for secret detection
|-- sast/
|   |-- sonar-project.properties       # SonarQube project configuration
|-- container-security/
|   |-- trivy-scan.sh                  # Trivy scanning script (images, filesystem, IaC)
|-- policies/
|   |-- opa-policies/
|       |-- deny-privileged.rego       # OPA policy: deny privileged containers
|       |-- require-labels.rego        # OPA policy: enforce required labels
|-- vault/
    |-- vault-setup.sh                 # HashiCorp Vault setup and configuration
```

## Getting Started

1. Start with **secret-scanning/** -- set up pre-commit hooks on your local
   machine to prevent secrets from ever entering version control.
2. Review **sast/** to understand how static analysis fits into CI pipelines.
3. Use **container-security/** to scan your Docker images before deployment.
4. Study **policies/** to learn how organizations enforce security constraints
   at the admission controller level.
5. Explore **vault/** to understand centralized secrets management.

## Key Principles

- **Automate everything** -- Manual security reviews do not scale. Every check
  should run without human intervention.
- **Fail the build** -- If a critical vulnerability is found, the pipeline must
  stop. Security findings are not warnings; they are blockers.
- **Developer-friendly feedback** -- Security tools must integrate into the
  developer workflow (IDE, PR comments, CLI) or they will be ignored.
- **Defense in depth** -- No single tool catches everything. Layer multiple
  scanning types for comprehensive coverage.
- **Continuous compliance** -- Generate audit evidence as a byproduct of the
  pipeline, not as a separate manual process.
