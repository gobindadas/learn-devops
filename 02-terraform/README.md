# Terraform -- Infrastructure as Code

## What is Terraform?

Terraform is HashiCorp's open-source Infrastructure as Code (IaC) tool. You
describe the **desired state** of your infrastructure in declarative `.tf` files
and Terraform figures out how to get there -- creating, updating, or destroying
resources as needed.

### Why Terraform matters in enterprise DevOps

| Concern | How Terraform addresses it |
|---|---|
| Reproducibility | The same code deploys the same infrastructure every time |
| Audit trail | Infrastructure changes go through code review (PR-based workflow) |
| Drift detection | `terraform plan` shows what changed outside of code |
| Blast-radius control | Workspaces and state isolation limit what one apply can touch |
| Collaboration | Remote state + locking prevents two engineers from colliding |

## Module structure

```
02-terraform/
  01-basics/          # Run this first -- no cloud account needed
  02-aws-enterprise/  # Reference architecture for production AWS
  03-modules/         # Reusable module pattern
```

### 01-basics (hands-on)

Uses the **local** provider so you can `terraform apply` on your laptop with
zero cloud credentials. Covers:

- Provider configuration
- Resource lifecycle (create / update / destroy)
- Variables, types, validation, and defaults
- Outputs
- State file basics

### 02-aws-enterprise (read and study)

A heavily commented reference showing how a real enterprise structures AWS
infrastructure:

- VPC with public/private subnets across availability zones
- Security groups with least-privilege rules
- EC2 instances in private subnets
- RDS with encryption at rest and Multi-AZ
- S3 with versioning, encryption, and public access blocks
- Remote state in S3 with DynamoDB locking
- Consistent tagging strategy

You need an AWS account to apply this, but reading the code teaches the
patterns.

### 03-modules (read and study)

Shows how to extract a reusable VPC module and call it from a root module.
Modules are Terraform's primary abstraction for code reuse across teams and
environments.

## Key commands

```bash
terraform init      # Download providers, initialize backend
terraform fmt       # Auto-format .tf files
terraform validate  # Syntax and type check
terraform plan      # Preview changes (dry run)
terraform apply     # Apply changes
terraform destroy   # Tear everything down
terraform state list  # List resources in state
```

## Prerequisites

- Terraform >= 1.5 (`brew install terraform` or `dnf install terraform`)
- For 01-basics: nothing else
- For 02/03: an AWS account and credentials configured (`aws configure`)

## Recommended learning path

1. Read through 01-basics, then actually run `terraform init` and
   `terraform apply` in that directory.
2. Read 02-aws-enterprise top to bottom -- focus on the comments.
3. Read 03-modules to understand how enterprises share infrastructure code.
4. Try modifying 01-basics (add a second file, change content, destroy).
5. Look at real-world modules on the
   [Terraform Registry](https://registry.terraform.io/).
