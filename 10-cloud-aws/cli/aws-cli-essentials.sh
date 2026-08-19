#!/usr/bin/env bash
# =============================================================================
# AWS CLI Essentials — Comprehensive Reference for DevOps Engineers
# =============================================================================
#
# This script serves as a runnable reference for common AWS CLI operations
# organized by service category. All commands are commented out for safety —
# uncomment and adapt as needed for your environment.
#
# Prerequisites:
#   - AWS CLI v2 installed: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html
#   - Credentials configured: aws configure (or environment variables / instance profile)
#   - jq installed for JSON parsing: sudo yum install -y jq (or brew install jq)
#
# Usage:
#   Source individual sections or uncomment specific commands as needed.
#   This file is NOT intended to be run end-to-end.
#
# Convention:
#   - Variables use UPPER_SNAKE_CASE for user-supplied values
#   - Replace placeholder values (e.g., my-bucket, 123456789012) with actuals
#   - All destructive operations are clearly marked with [DESTRUCTIVE] comments
#
# =============================================================================

set -euo pipefail

# -----------------------------------------------------------------------------
# Global Variables — Customize for your environment
# -----------------------------------------------------------------------------
AWS_REGION="${AWS_REGION:-us-east-1}"
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-123456789012}"
PROJECT_NAME="${PROJECT_NAME:-myproject}"
ENVIRONMENT="${ENVIRONMENT:-dev}"


###############################################################################
# 1. IAM — Identity and Access Management
###############################################################################
# IAM is the foundation of AWS security. Every resource access decision flows
# through IAM. Master this service first — misconfigurations here cascade
# into every other service.

# --- Users ---

# List all IAM users — useful for auditing who has access to the account
# aws iam list-users --output table

# Create a new IAM user — prefer SSO/Identity Center for human users in
# production; use IAM users primarily for service accounts or legacy workflows
# aws iam create-user --user-name "${PROJECT_NAME}-deployer"

# Create programmatic access keys — rotate these every 90 days per CIS benchmarks
# aws iam create-access-key --user-name "${PROJECT_NAME}-deployer"

# List access keys for a user — check for stale keys during security audits
# aws iam list-access-keys --user-name "${PROJECT_NAME}-deployer"

# Delete an access key — [DESTRUCTIVE] immediately revokes access for any
# system using this key; coordinate rotation before deleting
# aws iam delete-access-key --user-name "${PROJECT_NAME}-deployer" --access-key-id AKIAIOSFODNN7EXAMPLE

# --- MFA ---

# List MFA devices — verify all human users have MFA enabled (CIS requirement)
# aws iam list-mfa-devices --user-name "${PROJECT_NAME}-deployer"

# Create a virtual MFA device — generates a QR code seed for authenticator apps
# aws iam create-virtual-mfa-device \
#   --virtual-mfa-device-name "${PROJECT_NAME}-deployer-mfa" \
#   --outfile /tmp/mfa-qrcode.png \
#   --bootstrap-method QRCodePNG

# Enable MFA for a user — requires two consecutive TOTP codes to prove possession
# aws iam enable-mfa-device \
#   --user-name "${PROJECT_NAME}-deployer" \
#   --serial-number "arn:aws:iam::${AWS_ACCOUNT_ID}:mfa/${PROJECT_NAME}-deployer-mfa" \
#   --authentication-code1 123456 \
#   --authentication-code2 789012

# --- Roles ---

# List roles — useful for inventory and understanding what services can assume
# which identities
# aws iam list-roles --output table

# Create a role for EC2 instances — allows EC2 to call AWS services on your behalf
# without embedding credentials in the instance
# aws iam create-role \
#   --role-name "${PROJECT_NAME}-ec2-role" \
#   --assume-role-policy-document '{
#     "Version": "2012-10-17",
#     "Statement": [{
#       "Effect": "Allow",
#       "Principal": {"Service": "ec2.amazonaws.com"},
#       "Action": "sts:AssumeRole"
#     }]
#   }' \
#   --tags Key=Project,Value="${PROJECT_NAME}" Key=Environment,Value="${ENVIRONMENT}"

# Create an instance profile — the bridge between an IAM role and an EC2 instance;
# instances reference profiles, not roles directly
# aws iam create-instance-profile --instance-profile-name "${PROJECT_NAME}-ec2-profile"
# aws iam add-role-to-instance-profile \
#   --instance-profile-name "${PROJECT_NAME}-ec2-profile" \
#   --role-name "${PROJECT_NAME}-ec2-role"

# --- Policies ---

# List attached policies for a user — verify least privilege during access reviews
# aws iam list-attached-user-policies --user-name "${PROJECT_NAME}-deployer"

# Attach a managed policy — prefer managed policies over inline for reusability
# and easier auditing
# aws iam attach-user-policy \
#   --user-name "${PROJECT_NAME}-deployer" \
#   --policy-arn "arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess"

# Create a custom policy — always scope to the narrowest set of resources
# and actions required (principle of least privilege)
# aws iam create-policy \
#   --policy-name "${PROJECT_NAME}-s3-deploy-policy" \
#   --policy-document '{
#     "Version": "2012-10-17",
#     "Statement": [{
#       "Effect": "Allow",
#       "Action": ["s3:PutObject", "s3:GetObject", "s3:ListBucket"],
#       "Resource": [
#         "arn:aws:s3:::'"${PROJECT_NAME}"'-artifacts",
#         "arn:aws:s3:::'"${PROJECT_NAME}"'-artifacts/*"
#       ]
#     }]
#   }'

# Get the current caller identity — essential for debugging "who am I" issues
# when switching between profiles, roles, or accounts
# aws sts get-caller-identity


###############################################################################
# 2. EC2 — Elastic Compute Cloud
###############################################################################
# EC2 provides resizable virtual machines. For DevOps, EC2 is commonly used
# for build agents, bastion hosts, or workloads that don't fit containers.
# Always prefer managed services (ECS, EKS, Lambda) when the workload allows.

# --- Key Pairs ---

# Create a key pair — stores the private key locally; this is the ONLY time
# AWS provides the private key, so save it immediately
# aws ec2 create-key-pair \
#   --key-name "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --key-type ed25519 \
#   --query 'KeyMaterial' \
#   --output text > "${PROJECT_NAME}-${ENVIRONMENT}.pem"
# chmod 400 "${PROJECT_NAME}-${ENVIRONMENT}.pem"

# List key pairs — check which keys exist before creating duplicates
# aws ec2 describe-key-pairs --output table

# --- Security Groups ---

# Create a security group — the stateful firewall for EC2 instances;
# always name descriptively and restrict ingress to known CIDRs
# aws ec2 create-security-group \
#   --group-name "${PROJECT_NAME}-${ENVIRONMENT}-web" \
#   --description "Web tier security group for ${PROJECT_NAME}" \
#   --vpc-id vpc-0123456789abcdef0

# Authorize inbound traffic — restrict SSH to your corporate CIDR, never 0.0.0.0/0
# aws ec2 authorize-security-group-ingress \
#   --group-id sg-0123456789abcdef0 \
#   --protocol tcp \
#   --port 22 \
#   --cidr 10.0.0.0/8

# Allow HTTPS from anywhere — typically only for load balancers in a public subnet
# aws ec2 authorize-security-group-ingress \
#   --group-id sg-0123456789abcdef0 \
#   --protocol tcp \
#   --port 443 \
#   --cidr 0.0.0.0/0

# List security group rules — audit periodically for overly permissive rules
# aws ec2 describe-security-group-rules \
#   --filters Name=group-id,Values=sg-0123456789abcdef0 \
#   --output table

# --- Instances ---

# Find the latest Amazon Linux 2023 AMI — always use the SSM parameter lookup
# rather than hardcoding AMI IDs (they differ per region and change over time)
# aws ssm get-parameters-by-path \
#   --path /aws/service/ami-amazon-linux-latest \
#   --query 'Parameters[?contains(Name, `al2023-ami-kernel-default-x86_64`)].Value' \
#   --output text

# Launch an instance — use instance profiles (not access keys) for AWS API access
# aws ec2 run-instances \
#   --image-id ami-0123456789abcdef0 \
#   --instance-type t3.micro \
#   --key-name "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --security-group-ids sg-0123456789abcdef0 \
#   --subnet-id subnet-0123456789abcdef0 \
#   --iam-instance-profile Name="${PROJECT_NAME}-ec2-profile" \
#   --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=${PROJECT_NAME}-${ENVIRONMENT}},{Key=Environment,Value=${ENVIRONMENT}}]" \
#   --metadata-options "HttpTokens=required,HttpPutResponseHopLimit=1" \
#   --count 1

# Note: --metadata-options enforces IMDSv2, which mitigates SSRF-based credential
# theft attacks. Always set HttpTokens=required in production.

# List running instances with useful columns
# aws ec2 describe-instances \
#   --filters "Name=instance-state-name,Values=running" \
#   --query 'Reservations[].Instances[].[InstanceId,InstanceType,State.Name,PrivateIpAddress,PublicIpAddress,Tags[?Key==`Name`].Value|[0]]' \
#   --output table

# Stop an instance — instance store data is lost; EBS data persists
# aws ec2 stop-instances --instance-ids i-0123456789abcdef0

# Terminate an instance — [DESTRUCTIVE] permanently destroys the instance
# and any instance store volumes
# aws ec2 terminate-instances --instance-ids i-0123456789abcdef0

# --- AMIs ---

# Create an AMI from a running instance — useful for golden image pipelines
# aws ec2 create-image \
#   --instance-id i-0123456789abcdef0 \
#   --name "${PROJECT_NAME}-golden-$(date +%Y%m%d)" \
#   --description "Golden image built on $(date +%Y-%m-%d)" \
#   --no-reboot

# List your custom AMIs
# aws ec2 describe-images \
#   --owners self \
#   --query 'Images | sort_by(@, &CreationDate) | reverse(@)' \
#   --output table

# --- EBS Volumes ---

# Create a volume — use gp3 for general purpose (better price/perf than gp2)
# aws ec2 create-volume \
#   --availability-zone "${AWS_REGION}a" \
#   --size 100 \
#   --volume-type gp3 \
#   --iops 3000 \
#   --throughput 125 \
#   --encrypted \
#   --tag-specifications "ResourceType=volume,Tags=[{Key=Name,Value=${PROJECT_NAME}-data}]"

# Attach a volume to an instance
# aws ec2 attach-volume \
#   --volume-id vol-0123456789abcdef0 \
#   --instance-id i-0123456789abcdef0 \
#   --device /dev/sdf

# Find unattached (orphaned) volumes — common source of wasted spend
# aws ec2 describe-volumes \
#   --filters Name=status,Values=available \
#   --query 'Volumes[].[VolumeId,Size,CreateTime,Tags[?Key==`Name`].Value|[0]]' \
#   --output table

# Create a snapshot — point-in-time backup of an EBS volume
# aws ec2 create-snapshot \
#   --volume-id vol-0123456789abcdef0 \
#   --description "${PROJECT_NAME} backup $(date +%Y-%m-%d)" \
#   --tag-specifications "ResourceType=snapshot,Tags=[{Key=Name,Value=${PROJECT_NAME}-backup}]"


###############################################################################
# 3. S3 — Simple Storage Service
###############################################################################
# S3 is the backbone of AWS storage. Use it for artifacts, logs, backups,
# static assets, and data lake storage. It offers 11 nines of durability.

# --- Buckets ---

# Create a bucket — bucket names are globally unique across all AWS accounts;
# use a naming convention like <org>-<project>-<purpose>-<account-id>
# aws s3api create-bucket \
#   --bucket "${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}" \
#   --region "${AWS_REGION}" \
#   --create-bucket-configuration LocationConstraint="${AWS_REGION}"

# Note: us-east-1 does not require LocationConstraint — omit it for that region.

# Enable versioning — protects against accidental deletes and overwrites;
# required for cross-region replication and many compliance frameworks
# aws s3api put-bucket-versioning \
#   --bucket "${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}" \
#   --versioning-configuration Status=Enabled

# Block all public access — this is the default since April 2023, but verify
# explicitly for defense in depth
# aws s3api put-public-access-block \
#   --bucket "${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}" \
#   --public-access-block-configuration \
#     BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

# Enable default encryption — AES-256 (SSE-S3) is free; use SSE-KMS if you
# need key rotation control or CloudTrail logging of key usage
# aws s3api put-bucket-encryption \
#   --bucket "${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}" \
#   --server-side-encryption-configuration '{
#     "Rules": [{
#       "ApplyServerSideEncryptionByDefault": {
#         "SSEAlgorithm": "aws:kms",
#         "KMSMasterKeyID": "alias/aws/s3"
#       },
#       "BucketKeyEnabled": true
#     }]
#   }'

# --- Objects ---

# Upload a file
# aws s3 cp ./build-artifact.tar.gz "s3://${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}/builds/"

# Upload a directory recursively — great for deploying static sites or syncing logs
# aws s3 sync ./dist/ "s3://${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}/releases/v1.2.3/" \
#   --delete \
#   --exclude "*.tmp"

# Download a file
# aws s3 cp "s3://${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}/builds/build-artifact.tar.gz" ./

# List objects with human-readable sizes
# aws s3 ls "s3://${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}/builds/" --human-readable --summarize

# Generate a presigned URL — grants time-limited access without requiring
# the recipient to have AWS credentials; useful for CI artifact sharing
# aws s3 presign "s3://${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}/builds/build-artifact.tar.gz" \
#   --expires-in 3600

# --- Lifecycle Policies ---

# Set a lifecycle policy — automatically transition objects to cheaper storage
# classes and expire old versions to control costs
# aws s3api put-bucket-lifecycle-configuration \
#   --bucket "${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}" \
#   --lifecycle-configuration '{
#     "Rules": [{
#       "ID": "ArchiveOldBuilds",
#       "Status": "Enabled",
#       "Filter": {"Prefix": "builds/"},
#       "Transitions": [
#         {"Days": 30, "StorageClass": "STANDARD_IA"},
#         {"Days": 90, "StorageClass": "GLACIER"}
#       ],
#       "NoncurrentVersionExpiration": {"NoncurrentDays": 60},
#       "AbortIncompleteMultipartUpload": {"DaysAfterInitiation": 7}
#     }]
#   }'

# Check bucket size and object count — useful for cost analysis
# aws cloudwatch get-metric-statistics \
#   --namespace AWS/S3 \
#   --metric-name BucketSizeBytes \
#   --dimensions Name=BucketName,Value="${PROJECT_NAME}-artifacts-${AWS_ACCOUNT_ID}" Name=StorageType,Value=StandardStorage \
#   --start-time "$(date -d '1 day ago' -u +%Y-%m-%dT%H:%M:%S)" \
#   --end-time "$(date -u +%Y-%m-%dT%H:%M:%S)" \
#   --period 86400 \
#   --statistics Average \
#   --output text


###############################################################################
# 4. VPC — Virtual Private Cloud
###############################################################################
# VPC is your isolated network in AWS. Think of it as your data center's
# network fabric. Every production workload should live in a properly
# designed VPC with public, private, and isolated subnet tiers.

# --- VPC ---

# Create a VPC — /16 gives you 65,536 IPs; use RFC 1918 ranges and plan
# for non-overlapping CIDRs if you will peer VPCs later
# aws ec2 create-vpc \
#   --cidr-block 10.0.0.0/16 \
#   --tag-specifications "ResourceType=vpc,Tags=[{Key=Name,Value=${PROJECT_NAME}-${ENVIRONMENT}-vpc}]"

# Enable DNS hostnames — required for many AWS services (RDS, EFS, etc.)
# to resolve properly within the VPC
# aws ec2 modify-vpc-attribute --vpc-id vpc-0123456789abcdef0 --enable-dns-hostnames

# --- Subnets ---

# Create public subnets across two AZs — for load balancers, bastion hosts,
# and NAT gateways
# aws ec2 create-subnet \
#   --vpc-id vpc-0123456789abcdef0 \
#   --cidr-block 10.0.1.0/24 \
#   --availability-zone "${AWS_REGION}a" \
#   --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PROJECT_NAME}-public-a},{Key=Tier,Value=public}]"

# aws ec2 create-subnet \
#   --vpc-id vpc-0123456789abcdef0 \
#   --cidr-block 10.0.2.0/24 \
#   --availability-zone "${AWS_REGION}b" \
#   --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PROJECT_NAME}-public-b},{Key=Tier,Value=public}]"

# Create private subnets — for application servers, containers, and databases
# that need outbound internet (via NAT) but no inbound from the internet
# aws ec2 create-subnet \
#   --vpc-id vpc-0123456789abcdef0 \
#   --cidr-block 10.0.10.0/24 \
#   --availability-zone "${AWS_REGION}a" \
#   --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PROJECT_NAME}-private-a},{Key=Tier,Value=private}]"

# aws ec2 create-subnet \
#   --vpc-id vpc-0123456789abcdef0 \
#   --cidr-block 10.0.11.0/24 \
#   --availability-zone "${AWS_REGION}b" \
#   --tag-specifications "ResourceType=subnet,Tags=[{Key=Name,Value=${PROJECT_NAME}-private-b},{Key=Tier,Value=private}]"

# --- Internet Gateway ---

# Create and attach an internet gateway — required for any subnet to have
# direct internet access (public subnets)
# aws ec2 create-internet-gateway \
#   --tag-specifications "ResourceType=internet-gateway,Tags=[{Key=Name,Value=${PROJECT_NAME}-igw}]"
# aws ec2 attach-internet-gateway \
#   --internet-gateway-id igw-0123456789abcdef0 \
#   --vpc-id vpc-0123456789abcdef0

# --- NAT Gateway ---

# Allocate an Elastic IP for the NAT Gateway
# aws ec2 allocate-address --domain vpc

# Create a NAT Gateway in a public subnet — enables private subnet instances
# to reach the internet (for updates, API calls) without being reachable
# from the internet. Costs ~$0.045/hour per gateway.
# aws ec2 create-nat-gateway \
#   --subnet-id subnet-0123456789abcdef0 \
#   --allocation-id eipalloc-0123456789abcdef0 \
#   --tag-specifications "ResourceType=natgateway,Tags=[{Key=Name,Value=${PROJECT_NAME}-nat-a}]"

# --- Route Tables ---

# Create a public route table with a default route to the internet gateway
# aws ec2 create-route-table \
#   --vpc-id vpc-0123456789abcdef0 \
#   --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=${PROJECT_NAME}-public-rt}]"
# aws ec2 create-route \
#   --route-table-id rtb-0123456789abcdef0 \
#   --destination-cidr-block 0.0.0.0/0 \
#   --gateway-id igw-0123456789abcdef0

# Create a private route table with a default route through NAT Gateway
# aws ec2 create-route-table \
#   --vpc-id vpc-0123456789abcdef0 \
#   --tag-specifications "ResourceType=route-table,Tags=[{Key=Name,Value=${PROJECT_NAME}-private-rt}]"
# aws ec2 create-route \
#   --route-table-id rtb-0987654321fedcba0 \
#   --destination-cidr-block 0.0.0.0/0 \
#   --nat-gateway-id nat-0123456789abcdef0

# Associate subnets with route tables
# aws ec2 associate-route-table --route-table-id rtb-0123456789abcdef0 --subnet-id subnet-0123456789abcdef0
# aws ec2 associate-route-table --route-table-id rtb-0987654321fedcba0 --subnet-id subnet-0987654321fedcba0

# --- NACLs ---

# Network ACLs are stateless, subnet-level firewalls. They complement security
# groups for defense in depth. Evaluate rules by number (lowest first).

# Create a NACL for private subnets
# aws ec2 create-network-acl \
#   --vpc-id vpc-0123456789abcdef0 \
#   --tag-specifications "ResourceType=network-acl,Tags=[{Key=Name,Value=${PROJECT_NAME}-private-nacl}]"

# Allow inbound HTTPS from the VPC CIDR (rule 100 = first evaluated)
# aws ec2 create-network-acl-entry \
#   --network-acl-id acl-0123456789abcdef0 \
#   --rule-number 100 \
#   --protocol tcp \
#   --port-range From=443,To=443 \
#   --cidr-block 10.0.0.0/16 \
#   --rule-action allow \
#   --ingress

# Allow outbound ephemeral ports — required for return traffic from NACLs
# since they are stateless (unlike security groups)
# aws ec2 create-network-acl-entry \
#   --network-acl-id acl-0123456789abcdef0 \
#   --rule-number 100 \
#   --protocol tcp \
#   --port-range From=1024,To=65535 \
#   --cidr-block 0.0.0.0/0 \
#   --rule-action allow \
#   --egress

# --- VPC Endpoints ---

# Create a gateway endpoint for S3 — free, avoids NAT Gateway data processing
# charges for S3 traffic, and keeps traffic on the AWS backbone
# aws ec2 create-vpc-endpoint \
#   --vpc-id vpc-0123456789abcdef0 \
#   --service-name "com.amazonaws.${AWS_REGION}.s3" \
#   --route-table-ids rtb-0123456789abcdef0 rtb-0987654321fedcba0 \
#   --vpc-endpoint-type Gateway

# Create an interface endpoint for Secrets Manager — costs ~$0.01/hour
# but keeps traffic private (no internet traversal)
# aws ec2 create-vpc-endpoint \
#   --vpc-id vpc-0123456789abcdef0 \
#   --service-name "com.amazonaws.${AWS_REGION}.secretsmanager" \
#   --vpc-endpoint-type Interface \
#   --subnet-ids subnet-0987654321fedcba0 \
#   --security-group-ids sg-0123456789abcdef0

# --- VPC Flow Logs ---

# Enable flow logs — capture network traffic metadata for troubleshooting
# and security forensics; send to CloudWatch or S3
# aws ec2 create-flow-log \
#   --resource-type VPC \
#   --resource-ids vpc-0123456789abcdef0 \
#   --traffic-type ALL \
#   --log-destination-type cloud-watch-logs \
#   --log-group-name "/vpc/flow-logs/${PROJECT_NAME}" \
#   --deliver-logs-permission-arn "arn:aws:iam::${AWS_ACCOUNT_ID}:role/vpc-flow-log-role"


###############################################################################
# 5. RDS — Relational Database Service
###############################################################################
# RDS manages relational databases so you don't have to handle patching,
# backups, or replication. Always deploy Multi-AZ for production workloads.

# --- Subnet Groups ---

# Create a DB subnet group — RDS requires subnets in at least 2 AZs
# aws rds create-db-subnet-group \
#   --db-subnet-group-name "${PROJECT_NAME}-db-subnets" \
#   --db-subnet-group-description "Private subnets for ${PROJECT_NAME} databases" \
#   --subnet-ids subnet-0123456789abcdef0 subnet-0987654321fedcba0

# --- Parameter Groups ---

# Create a custom parameter group — never modify the default group; custom
# groups let you tune settings and track changes via version control
# aws rds create-db-parameter-group \
#   --db-parameter-group-name "${PROJECT_NAME}-postgres16" \
#   --db-parameter-group-family postgres16 \
#   --description "Custom parameters for ${PROJECT_NAME}"

# Set specific parameters — e.g., enable slow query logging
# aws rds modify-db-parameter-group \
#   --db-parameter-group-name "${PROJECT_NAME}-postgres16" \
#   --parameters "ParameterName=log_min_duration_statement,ParameterValue=1000,ApplyMethod=immediate"

# --- Instances ---

# Create a PostgreSQL instance — Multi-AZ provides an automatic failover
# replica in a different AZ for high availability
# aws rds create-db-instance \
#   --db-instance-identifier "${PROJECT_NAME}-${ENVIRONMENT}-postgres" \
#   --db-instance-class db.t3.medium \
#   --engine postgres \
#   --engine-version 16.4 \
#   --master-username dbadmin \
#   --master-user-password "USE_SECRETS_MANAGER_INSTEAD" \
#   --allocated-storage 100 \
#   --storage-type gp3 \
#   --storage-encrypted \
#   --multi-az \
#   --db-subnet-group-name "${PROJECT_NAME}-db-subnets" \
#   --vpc-security-group-ids sg-0123456789abcdef0 \
#   --db-parameter-group-name "${PROJECT_NAME}-postgres16" \
#   --backup-retention-period 14 \
#   --preferred-backup-window "03:00-04:00" \
#   --preferred-maintenance-window "sun:04:00-sun:05:00" \
#   --deletion-protection \
#   --tags Key=Project,Value="${PROJECT_NAME}" Key=Environment,Value="${ENVIRONMENT}"

# Note: In production, use --manage-master-user-password to have RDS
# automatically generate and rotate the password via Secrets Manager.

# List RDS instances
# aws rds describe-db-instances \
#   --query 'DBInstances[].[DBInstanceIdentifier,Engine,DBInstanceClass,DBInstanceStatus,MultiAZ]' \
#   --output table

# --- Snapshots ---

# Create a manual snapshot — do this before major changes (schema migrations, upgrades)
# aws rds create-db-snapshot \
#   --db-instance-identifier "${PROJECT_NAME}-${ENVIRONMENT}-postgres" \
#   --db-snapshot-identifier "${PROJECT_NAME}-pre-migration-$(date +%Y%m%d)"

# List snapshots ordered by creation time
# aws rds describe-db-snapshots \
#   --db-instance-identifier "${PROJECT_NAME}-${ENVIRONMENT}-postgres" \
#   --query 'sort_by(DBSnapshots, &SnapshotCreateTime)[].[DBSnapshotIdentifier,SnapshotCreateTime,Status]' \
#   --output table

# --- Read Replicas ---

# Create a read replica — offload read traffic from the primary; useful for
# reporting queries, analytics, or geographic read distribution
# aws rds create-db-instance-read-replica \
#   --db-instance-identifier "${PROJECT_NAME}-${ENVIRONMENT}-postgres-read" \
#   --source-db-instance-identifier "${PROJECT_NAME}-${ENVIRONMENT}-postgres" \
#   --db-instance-class db.t3.medium \
#   --availability-zone "${AWS_REGION}b"


###############################################################################
# 6. ECS / ECR — Elastic Container Service / Registry
###############################################################################
# ECS is AWS's managed container orchestration service. If you already know
# Kubernetes, think of ECS as a simpler alternative when you don't need
# the full Kubernetes API surface. ECR is Docker Hub, but private and
# integrated with IAM.

# --- ECR ---

# Create a private repository — one per microservice/image
# aws ecr create-repository \
#   --repository-name "${PROJECT_NAME}/api" \
#   --image-scanning-configuration scanOnPush=true \
#   --encryption-configuration encryptionType=AES256 \
#   --image-tag-mutability IMMUTABLE

# Note: IMMUTABLE tags prevent overwriting a tag (e.g., "v1.0.0") with a
# different image. This is a best practice for production — it ensures that
# a given tag always refers to the same artifact.

# Authenticate Docker to ECR — token is valid for 12 hours
# aws ecr get-login-password --region "${AWS_REGION}" | \
#   docker login --username AWS --password-stdin "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

# Build, tag, and push an image
# docker build -t "${PROJECT_NAME}/api:v1.0.0" .
# docker tag "${PROJECT_NAME}/api:v1.0.0" \
#   "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${PROJECT_NAME}/api:v1.0.0"
# docker push "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/${PROJECT_NAME}/api:v1.0.0"

# Set a lifecycle policy — automatically expire old untagged images to save
# storage costs
# aws ecr put-lifecycle-policy \
#   --repository-name "${PROJECT_NAME}/api" \
#   --lifecycle-policy-text '{
#     "rules": [{
#       "rulePriority": 1,
#       "description": "Expire untagged images older than 14 days",
#       "selection": {
#         "tagStatus": "untagged",
#         "countType": "sinceImagePushed",
#         "countUnit": "days",
#         "countNumber": 14
#       },
#       "action": {"type": "expire"}
#     }]
#   }'

# List images in a repository
# aws ecr describe-images \
#   --repository-name "${PROJECT_NAME}/api" \
#   --query 'sort_by(imageDetails, &imagePushedAt)[].[imageTags[0],imagePushedAt,imageSizeInBytes]' \
#   --output table

# --- ECS ---

# Create an ECS cluster — Fargate launch type means no EC2 instances to manage
# aws ecs create-cluster \
#   --cluster-name "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --capacity-providers FARGATE FARGATE_SPOT \
#   --default-capacity-provider-strategy capacityProvider=FARGATE,weight=1 capacityProvider=FARGATE_SPOT,weight=3 \
#   --setting name=containerInsights,value=enabled

# Note: FARGATE_SPOT saves up to 70% but tasks can be interrupted with a
# 2-minute warning. Good for batch jobs and non-critical workloads.

# Register a task definition — the blueprint for your containers (analogous
# to a Kubernetes Pod spec)
# aws ecs register-task-definition \
#   --family "${PROJECT_NAME}-api" \
#   --network-mode awsvpc \
#   --requires-compatibilities FARGATE \
#   --cpu "256" \
#   --memory "512" \
#   --execution-role-arn "arn:aws:iam::${AWS_ACCOUNT_ID}:role/ecsTaskExecutionRole" \
#   --task-role-arn "arn:aws:iam::${AWS_ACCOUNT_ID}:role/${PROJECT_NAME}-task-role" \
#   --container-definitions '[{
#     "name": "api",
#     "image": "'"${AWS_ACCOUNT_ID}"'.dkr.ecr.'"${AWS_REGION}"'.amazonaws.com/'"${PROJECT_NAME}"'/api:v1.0.0",
#     "portMappings": [{"containerPort": 8080, "protocol": "tcp"}],
#     "logConfiguration": {
#       "logDriver": "awslogs",
#       "options": {
#         "awslogs-group": "/ecs/'"${PROJECT_NAME}"'-api",
#         "awslogs-region": "'"${AWS_REGION}"'",
#         "awslogs-stream-prefix": "api"
#       }
#     },
#     "healthCheck": {
#       "command": ["CMD-SHELL", "curl -f http://localhost:8080/health || exit 1"],
#       "interval": 30,
#       "timeout": 5,
#       "retries": 3,
#       "startPeriod": 60
#     },
#     "essential": true
#   }]'

# Create a service — maintains desired count of tasks, integrates with ALB,
# handles rolling deploys and health checks
# aws ecs create-service \
#   --cluster "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --service-name "${PROJECT_NAME}-api" \
#   --task-definition "${PROJECT_NAME}-api" \
#   --desired-count 2 \
#   --launch-type FARGATE \
#   --network-configuration '{
#     "awsvpcConfiguration": {
#       "subnets": ["subnet-0123456789abcdef0", "subnet-0987654321fedcba0"],
#       "securityGroups": ["sg-0123456789abcdef0"],
#       "assignPublicIp": "DISABLED"
#     }
#   }' \
#   --deployment-configuration '{
#     "maximumPercent": 200,
#     "minimumHealthyPercent": 100,
#     "deploymentCircuitBreaker": {"enable": true, "rollback": true}
#   }'

# Force a new deployment — pulls the latest image for the current tag;
# useful for mutable tags like "latest" (though immutable tags are preferred)
# aws ecs update-service \
#   --cluster "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --service "${PROJECT_NAME}-api" \
#   --force-new-deployment

# View running tasks and their status
# aws ecs list-tasks \
#   --cluster "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --service-name "${PROJECT_NAME}-api"


###############################################################################
# 7. EKS — Elastic Kubernetes Service
###############################################################################
# EKS runs managed Kubernetes control planes. If you already know Kubernetes,
# EKS lets you use the same manifests, Helm charts, and kubectl workflows.
# The AWS-specific parts are IAM integration and networking.

# Create an EKS cluster — the control plane is managed by AWS; you manage
# the worker nodes (or use Fargate for serverless pods)
# aws eks create-cluster \
#   --name "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --role-arn "arn:aws:iam::${AWS_ACCOUNT_ID}:role/${PROJECT_NAME}-eks-cluster-role" \
#   --resources-vpc-config subnetIds=subnet-0123456789abcdef0,subnet-0987654321fedcba0,securityGroupIds=sg-0123456789abcdef0 \
#   --kubernetes-version 1.30 \
#   --logging '{"clusterLogging":[{"types":["api","audit","authenticator","controllerManager","scheduler"],"enabled":true}]}'

# Wait for the cluster to become active (takes 10-15 minutes)
# aws eks wait cluster-active --name "${PROJECT_NAME}-${ENVIRONMENT}"

# Update kubeconfig — configures kubectl to authenticate via the AWS CLI;
# uses IAM identity, not static tokens
# aws eks update-kubeconfig \
#   --name "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --region "${AWS_REGION}" \
#   --alias "${PROJECT_NAME}-${ENVIRONMENT}"

# Create a managed node group — AWS handles node provisioning, AMI updates,
# and draining during upgrades
# aws eks create-nodegroup \
#   --cluster-name "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --nodegroup-name "${PROJECT_NAME}-workers" \
#   --node-role "arn:aws:iam::${AWS_ACCOUNT_ID}:role/${PROJECT_NAME}-eks-node-role" \
#   --subnets subnet-0123456789abcdef0 subnet-0987654321fedcba0 \
#   --instance-types t3.medium t3.large \
#   --scaling-config minSize=2,maxSize=10,desiredSize=3 \
#   --ami-type AL2023_x86_64_STANDARD \
#   --capacity-type ON_DEMAND \
#   --labels Environment="${ENVIRONMENT}",Project="${PROJECT_NAME}"

# List node groups
# aws eks list-nodegroups --cluster-name "${PROJECT_NAME}-${ENVIRONMENT}"

# Install the AWS Load Balancer Controller — maps Kubernetes Ingress and
# Service (type: LoadBalancer) to AWS ALBs and NLBs
# eksctl create iamserviceaccount \
#   --cluster="${PROJECT_NAME}-${ENVIRONMENT}" \
#   --namespace=kube-system \
#   --name=aws-load-balancer-controller \
#   --attach-policy-arn=arn:aws:iam::${AWS_ACCOUNT_ID}:policy/AWSLoadBalancerControllerIAMPolicy \
#   --approve

# Create a Fargate profile — runs pods without managing nodes; best for
# batch jobs or low-traffic services where per-pod billing is cheaper
# aws eks create-fargate-profile \
#   --cluster-name "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --fargate-profile-name "${PROJECT_NAME}-fargate" \
#   --pod-execution-role-arn "arn:aws:iam::${AWS_ACCOUNT_ID}:role/${PROJECT_NAME}-fargate-role" \
#   --subnets subnet-0123456789abcdef0 subnet-0987654321fedcba0 \
#   --selectors namespace="${PROJECT_NAME}"


###############################################################################
# 8. Lambda — Serverless Functions
###############################################################################
# Lambda runs code without provisioning servers. You pay only for execution
# time (billed per 1ms). Best for event-driven workloads, APIs behind
# API Gateway, and glue logic between AWS services.

# Create a function from a ZIP — package your code and dependencies into a
# deployment package
# aws lambda create-function \
#   --function-name "${PROJECT_NAME}-process-events" \
#   --runtime python3.12 \
#   --handler handler.lambda_handler \
#   --role "arn:aws:iam::${AWS_ACCOUNT_ID}:role/${PROJECT_NAME}-lambda-role" \
#   --zip-file fileb://function.zip \
#   --memory-size 256 \
#   --timeout 30 \
#   --environment "Variables={ENVIRONMENT=${ENVIRONMENT},TABLE_NAME=${PROJECT_NAME}-events}" \
#   --tracing-config Mode=Active \
#   --tags Project="${PROJECT_NAME}",Environment="${ENVIRONMENT}"

# Note: --tracing-config Mode=Active enables X-Ray tracing, which visualizes
# the request path through Lambda, DynamoDB, S3, and other services.

# Invoke a function synchronously — useful for testing
# aws lambda invoke \
#   --function-name "${PROJECT_NAME}-process-events" \
#   --payload '{"key": "value"}' \
#   --cli-binary-format raw-in-base64-out \
#   output.json

# Update function code — deploy a new version
# aws lambda update-function-code \
#   --function-name "${PROJECT_NAME}-process-events" \
#   --zip-file fileb://function.zip

# Publish a version — immutable snapshot; required for aliases and
# weighted traffic shifting (canary deployments)
# aws lambda publish-version \
#   --function-name "${PROJECT_NAME}-process-events" \
#   --description "Release v1.2.0"

# Create an alias pointing to the latest version — route traffic through
# the alias, not $LATEST, for production stability
# aws lambda create-alias \
#   --function-name "${PROJECT_NAME}-process-events" \
#   --name "live" \
#   --function-version 1

# Update alias with weighted traffic shifting — send 10% to new version
# for canary testing
# aws lambda update-alias \
#   --function-name "${PROJECT_NAME}-process-events" \
#   --name "live" \
#   --function-version 2 \
#   --routing-config AdditionalVersionWeights={"1"=0.9}

# --- Layers ---

# Create a layer — reusable package of libraries shared across functions;
# keeps deployment packages small and standardizes dependencies
# aws lambda publish-layer-version \
#   --layer-name "${PROJECT_NAME}-common-libs" \
#   --description "Shared Python libraries" \
#   --zip-file fileb://layer.zip \
#   --compatible-runtimes python3.12 python3.11

# Add the layer to a function
# aws lambda update-function-configuration \
#   --function-name "${PROJECT_NAME}-process-events" \
#   --layers "arn:aws:lambda:${AWS_REGION}:${AWS_ACCOUNT_ID}:layer:${PROJECT_NAME}-common-libs:1"

# --- Event Source Mappings ---

# Add an SQS trigger — Lambda polls the queue and invokes your function
# with batches of messages
# aws lambda create-event-source-mapping \
#   --function-name "${PROJECT_NAME}-process-events" \
#   --event-source-arn "arn:aws:sqs:${AWS_REGION}:${AWS_ACCOUNT_ID}:${PROJECT_NAME}-events" \
#   --batch-size 10 \
#   --maximum-batching-window-in-seconds 5 \
#   --function-response-types ReportBatchItemFailures

# Add an S3 trigger — invokes the function when objects are created
# Note: S3 event notifications are configured on the bucket, not via
# event source mappings. Use the s3api put-bucket-notification-configuration
# command or a SAM/CloudFormation template.
# aws s3api put-bucket-notification-configuration \
#   --bucket "${PROJECT_NAME}-uploads" \
#   --notification-configuration '{
#     "LambdaFunctionConfigurations": [{
#       "LambdaFunctionArn": "arn:aws:lambda:'"${AWS_REGION}"':'"${AWS_ACCOUNT_ID}"':function:'"${PROJECT_NAME}"'-process-events",
#       "Events": ["s3:ObjectCreated:*"],
#       "Filter": {
#         "Key": {"FilterRules": [{"Name": "prefix", "Value": "uploads/"}]}
#       }
#     }]
#   }'


###############################################################################
# 9. CloudWatch — Monitoring and Observability
###############################################################################
# CloudWatch is the central monitoring service. It collects metrics, logs,
# and traces from nearly every AWS service. For DevOps, it is the first
# place to look when diagnosing issues.

# --- Metrics ---

# List available metrics for a service — useful for discovering what you can
# monitor before creating alarms
# aws cloudwatch list-metrics \
#   --namespace AWS/EC2 \
#   --metric-name CPUUtilization

# Get metric statistics — query the last hour of CPU utilization
# aws cloudwatch get-metric-statistics \
#   --namespace AWS/EC2 \
#   --metric-name CPUUtilization \
#   --dimensions Name=InstanceId,Value=i-0123456789abcdef0 \
#   --start-time "$(date -d '1 hour ago' -u +%Y-%m-%dT%H:%M:%S)" \
#   --end-time "$(date -u +%Y-%m-%dT%H:%M:%S)" \
#   --period 300 \
#   --statistics Average Maximum \
#   --output table

# Put a custom metric — publish application-level metrics from your code
# or scripts (e.g., queue depth, processing latency)
# aws cloudwatch put-metric-data \
#   --namespace "${PROJECT_NAME}/Application" \
#   --metric-name RequestLatency \
#   --value 42.5 \
#   --unit Milliseconds \
#   --dimensions Environment="${ENVIRONMENT}"

# --- Alarms ---

# Create a CPU alarm — triggers when average CPU exceeds 80% for 5 minutes
# across 3 consecutive evaluation periods
# aws cloudwatch put-metric-alarm \
#   --alarm-name "${PROJECT_NAME}-${ENVIRONMENT}-high-cpu" \
#   --alarm-description "CPU utilization exceeds 80% for 15 minutes" \
#   --namespace AWS/EC2 \
#   --metric-name CPUUtilization \
#   --dimensions Name=InstanceId,Value=i-0123456789abcdef0 \
#   --statistic Average \
#   --period 300 \
#   --evaluation-periods 3 \
#   --threshold 80 \
#   --comparison-operator GreaterThanThreshold \
#   --alarm-actions "arn:aws:sns:${AWS_REGION}:${AWS_ACCOUNT_ID}:${PROJECT_NAME}-alerts" \
#   --ok-actions "arn:aws:sns:${AWS_REGION}:${AWS_ACCOUNT_ID}:${PROJECT_NAME}-alerts" \
#   --treat-missing-data notBreaching \
#   --tags Key=Project,Value="${PROJECT_NAME}"

# List alarms — check which alarms are in ALARM state
# aws cloudwatch describe-alarms \
#   --state-value ALARM \
#   --query 'MetricAlarms[].[AlarmName,StateValue,StateReason]' \
#   --output table

# --- Log Groups ---

# Create a log group with retention — always set retention to avoid
# unbounded cost growth; 90 days is a common production default
# aws logs create-log-group --log-group-name "/app/${PROJECT_NAME}/${ENVIRONMENT}"
# aws logs put-retention-policy \
#   --log-group-name "/app/${PROJECT_NAME}/${ENVIRONMENT}" \
#   --retention-in-days 90

# Tail logs in real time — equivalent to "kubectl logs -f" but for
# CloudWatch Logs
# aws logs tail "/app/${PROJECT_NAME}/${ENVIRONMENT}" --follow --since 1h

# Search logs with filter patterns — find ERROR entries in the last hour
# aws logs filter-log-events \
#   --log-group-name "/app/${PROJECT_NAME}/${ENVIRONMENT}" \
#   --filter-pattern "ERROR" \
#   --start-time "$(date -d '1 hour ago' +%s)000" \
#   --query 'events[].[timestamp,message]' \
#   --output table

# Create a metric filter — turns log patterns into CloudWatch metrics,
# so you can alarm on application-level errors
# aws logs put-metric-filter \
#   --log-group-name "/app/${PROJECT_NAME}/${ENVIRONMENT}" \
#   --filter-name "${PROJECT_NAME}-error-count" \
#   --filter-pattern "ERROR" \
#   --metric-transformations \
#     metricName=ErrorCount,metricNamespace="${PROJECT_NAME}/Logs",metricValue=1,defaultValue=0

# --- Dashboards ---

# Create a dashboard — JSON-based layout; version-control the JSON and
# deploy via CLI or CloudFormation
# aws cloudwatch put-dashboard \
#   --dashboard-name "${PROJECT_NAME}-${ENVIRONMENT}" \
#   --dashboard-body '{
#     "widgets": [
#       {
#         "type": "metric",
#         "x": 0, "y": 0, "width": 12, "height": 6,
#         "properties": {
#           "metrics": [
#             ["AWS/EC2", "CPUUtilization", "InstanceId", "i-0123456789abcdef0"]
#           ],
#           "period": 300,
#           "stat": "Average",
#           "region": "'"${AWS_REGION}"'",
#           "title": "EC2 CPU Utilization"
#         }
#       },
#       {
#         "type": "log",
#         "x": 0, "y": 6, "width": 24, "height": 6,
#         "properties": {
#           "query": "SOURCE '\''/app/'"${PROJECT_NAME}"'/'"${ENVIRONMENT}"''\'' | fields @timestamp, @message | filter @message like /ERROR/ | sort @timestamp desc | limit 50",
#           "region": "'"${AWS_REGION}"'",
#           "title": "Recent Errors"
#         }
#       }
#     ]
#   }'


###############################################################################
# 10. Route 53 — DNS
###############################################################################
# Route 53 is AWS's DNS service. It provides domain registration, DNS routing,
# and health checking. Use alias records (free, no TTL limitations) to point
# to AWS resources like ALBs and CloudFront distributions.

# Create a hosted zone — this registers the domain's DNS with Route 53;
# you then point your registrar's nameservers to the NS records Route 53 provides
# aws route53 create-hosted-zone \
#   --name "example.com" \
#   --caller-reference "$(date +%s)" \
#   --hosted-zone-config Comment="${PROJECT_NAME} production zone"

# List hosted zones
# aws route53 list-hosted-zones --output table

# Create an A record — use UPSERT to create or update idempotently
# aws route53 change-resource-record-sets \
#   --hosted-zone-id Z0123456789ABCDEFGHIJ \
#   --change-batch '{
#     "Changes": [{
#       "Action": "UPSERT",
#       "ResourceRecordSet": {
#         "Name": "api.example.com",
#         "Type": "A",
#         "AliasTarget": {
#           "HostedZoneId": "Z35SXDOTRQ7X7K",
#           "DNSName": "my-alb-1234567890.us-east-1.elb.amazonaws.com",
#           "EvaluateTargetHealth": true
#         }
#       }
#     }]
#   }'

# Create a CNAME record with TTL
# aws route53 change-resource-record-sets \
#   --hosted-zone-id Z0123456789ABCDEFGHIJ \
#   --change-batch '{
#     "Changes": [{
#       "Action": "UPSERT",
#       "ResourceRecordSet": {
#         "Name": "docs.example.com",
#         "Type": "CNAME",
#         "TTL": 300,
#         "ResourceRecords": [{"Value": "d111111abcdef8.cloudfront.net"}]
#       }
#     }]
#   }'

# List records in a hosted zone
# aws route53 list-resource-record-sets \
#   --hosted-zone-id Z0123456789ABCDEFGHIJ \
#   --output table

# Create a health check — Route 53 monitors endpoint availability and
# can automatically failover DNS to a backup
# aws route53 create-health-check \
#   --caller-reference "$(date +%s)" \
#   --health-check-config '{
#     "IPAddress": "203.0.113.10",
#     "Port": 443,
#     "Type": "HTTPS",
#     "ResourcePath": "/health",
#     "FullyQualifiedDomainName": "api.example.com",
#     "RequestInterval": 30,
#     "FailureThreshold": 3
#   }'


###############################################################################
# 11. Secrets Manager and SSM Parameter Store
###############################################################################
# Use Secrets Manager for credentials that need automatic rotation (DB
# passwords, API keys). Use SSM Parameter Store for configuration values
# that don't need rotation (feature flags, endpoint URLs). Parameter Store
# is free for standard parameters; Secrets Manager costs $0.40/secret/month.

# --- Secrets Manager ---

# Create a secret — store as JSON for structured data
# aws secretsmanager create-secret \
#   --name "${PROJECT_NAME}/${ENVIRONMENT}/database" \
#   --description "Database credentials for ${PROJECT_NAME} ${ENVIRONMENT}" \
#   --secret-string '{"username":"dbadmin","password":"CHANGE_ME","host":"mydb.cluster-abc123.us-east-1.rds.amazonaws.com","port":"5432","dbname":"appdb"}' \
#   --tags Key=Project,Value="${PROJECT_NAME}" Key=Environment,Value="${ENVIRONMENT}"

# Retrieve a secret value — use --query to extract the string, then jq to
# parse the JSON
# aws secretsmanager get-secret-value \
#   --secret-id "${PROJECT_NAME}/${ENVIRONMENT}/database" \
#   --query 'SecretString' \
#   --output text | jq .

# Rotate a secret — requires a Lambda function that knows how to update the
# credential in the target system (RDS has built-in rotation support)
# aws secretsmanager rotate-secret \
#   --secret-id "${PROJECT_NAME}/${ENVIRONMENT}/database" \
#   --rotation-lambda-arn "arn:aws:lambda:${AWS_REGION}:${AWS_ACCOUNT_ID}:function:${PROJECT_NAME}-rotate-db-creds" \
#   --rotation-rules AutomaticallyAfterDays=30

# List all secrets — audit what secrets exist and when they were last rotated
# aws secretsmanager list-secrets \
#   --query 'SecretList[].[Name,LastRotatedDate,LastAccessedDate]' \
#   --output table

# --- SSM Parameter Store ---

# Create a standard parameter — free, up to 10,000 parameters per account
# aws ssm put-parameter \
#   --name "/${PROJECT_NAME}/${ENVIRONMENT}/api/endpoint" \
#   --value "https://api.example.com/v1" \
#   --type String \
#   --tags Key=Project,Value="${PROJECT_NAME}" Key=Environment,Value="${ENVIRONMENT}"

# Create a SecureString parameter — encrypted with KMS; use for semi-sensitive
# values that don't need rotation (Secrets Manager is better for rotation)
# aws ssm put-parameter \
#   --name "/${PROJECT_NAME}/${ENVIRONMENT}/api/key" \
#   --value "sk-abc123def456" \
#   --type SecureString \
#   --key-id alias/aws/ssm

# Get a parameter value — --with-decryption is required for SecureString
# aws ssm get-parameter \
#   --name "/${PROJECT_NAME}/${ENVIRONMENT}/api/endpoint" \
#   --with-decryption \
#   --query 'Parameter.Value' \
#   --output text

# Get multiple parameters by path — retrieves all parameters under a prefix;
# great for loading entire environment configs at once
# aws ssm get-parameters-by-path \
#   --path "/${PROJECT_NAME}/${ENVIRONMENT}/" \
#   --recursive \
#   --with-decryption \
#   --query 'Parameters[].[Name,Value]' \
#   --output table

# Delete a parameter — [DESTRUCTIVE] unrecoverable
# aws ssm delete-parameter --name "/${PROJECT_NAME}/${ENVIRONMENT}/api/endpoint"


###############################################################################
# 12. SQS / SNS — Messaging Services
###############################################################################
# SQS (Simple Queue Service) is a fully managed message queue — use it to
# decouple microservices and smooth out traffic spikes. SNS (Simple
# Notification Service) is pub/sub — use it to fan out events to multiple
# subscribers (SQS queues, Lambda, email, HTTP).

# --- SQS ---

# Create a standard queue — messages are delivered at least once; order is
# best-effort. Use FIFO queues when ordering matters.
# aws sqs create-queue \
#   --queue-name "${PROJECT_NAME}-${ENVIRONMENT}-events" \
#   --attributes '{
#     "VisibilityTimeout": "300",
#     "MessageRetentionPeriod": "1209600",
#     "ReceiveMessageWaitTimeSeconds": "20"
#   }' \
#   --tags Project="${PROJECT_NAME}",Environment="${ENVIRONMENT}"

# Note: ReceiveMessageWaitTimeSeconds=20 enables long polling, which reduces
# empty responses and API costs compared to short polling (0 seconds).

# Create a dead-letter queue — messages that fail processing N times are moved
# here instead of being retried forever; monitor this queue for failures
# aws sqs create-queue --queue-name "${PROJECT_NAME}-${ENVIRONMENT}-events-dlq"
# aws sqs set-queue-attributes \
#   --queue-url "https://sqs.${AWS_REGION}.amazonaws.com/${AWS_ACCOUNT_ID}/${PROJECT_NAME}-${ENVIRONMENT}-events" \
#   --attributes '{
#     "RedrivePolicy": "{\"deadLetterTargetArn\":\"arn:aws:sqs:'"${AWS_REGION}"':'"${AWS_ACCOUNT_ID}"':'"${PROJECT_NAME}"'-'"${ENVIRONMENT}"'-events-dlq\",\"maxReceiveCount\":\"3\"}"
#   }'

# Create a FIFO queue — guarantees exactly-once processing and strict ordering
# within a message group. Queue name must end in .fifo.
# aws sqs create-queue \
#   --queue-name "${PROJECT_NAME}-${ENVIRONMENT}-orders.fifo" \
#   --attributes '{
#     "FifoQueue": "true",
#     "ContentBasedDeduplication": "true",
#     "DeduplicationScope": "messageGroup",
#     "FifoThroughputLimit": "perMessageGroupId"
#   }'

# Send a message
# aws sqs send-message \
#   --queue-url "https://sqs.${AWS_REGION}.amazonaws.com/${AWS_ACCOUNT_ID}/${PROJECT_NAME}-${ENVIRONMENT}-events" \
#   --message-body '{"orderId": "12345", "action": "process"}' \
#   --message-attributes '{"Source":{"DataType":"String","StringValue":"cli-test"}}'

# Receive messages — processes up to 10 messages per call
# aws sqs receive-message \
#   --queue-url "https://sqs.${AWS_REGION}.amazonaws.com/${AWS_ACCOUNT_ID}/${PROJECT_NAME}-${ENVIRONMENT}-events" \
#   --max-number-of-messages 10 \
#   --wait-time-seconds 20

# Delete a message after processing — use the ReceiptHandle from receive
# aws sqs delete-message \
#   --queue-url "https://sqs.${AWS_REGION}.amazonaws.com/${AWS_ACCOUNT_ID}/${PROJECT_NAME}-${ENVIRONMENT}-events" \
#   --receipt-handle "AQEBwJnKyrHigUMZj6rYigCgxlaS..."

# Get queue depth — "ApproximateNumberOfMessages" shows backlog size
# aws sqs get-queue-attributes \
#   --queue-url "https://sqs.${AWS_REGION}.amazonaws.com/${AWS_ACCOUNT_ID}/${PROJECT_NAME}-${ENVIRONMENT}-events" \
#   --attribute-names ApproximateNumberOfMessages ApproximateNumberOfMessagesNotVisible

# --- SNS ---

# Create a topic — the broadcast channel that fans messages to subscribers
# aws sns create-topic \
#   --name "${PROJECT_NAME}-${ENVIRONMENT}-alerts" \
#   --tags Key=Project,Value="${PROJECT_NAME}" Key=Environment,Value="${ENVIRONMENT}"

# Subscribe an email endpoint — useful for operational alerts; the email
# address must confirm the subscription before receiving messages
# aws sns subscribe \
#   --topic-arn "arn:aws:sns:${AWS_REGION}:${AWS_ACCOUNT_ID}:${PROJECT_NAME}-${ENVIRONMENT}-alerts" \
#   --protocol email \
#   --notification-endpoint "devops-team@example.com"

# Subscribe an SQS queue to an SNS topic — fan-out pattern: one event
# triggers multiple independent processors
# aws sns subscribe \
#   --topic-arn "arn:aws:sns:${AWS_REGION}:${AWS_ACCOUNT_ID}:${PROJECT_NAME}-${ENVIRONMENT}-alerts" \
#   --protocol sqs \
#   --notification-endpoint "arn:aws:sqs:${AWS_REGION}:${AWS_ACCOUNT_ID}:${PROJECT_NAME}-${ENVIRONMENT}-events"

# Subscribe a Lambda function — triggers the function for each message
# published to the topic
# aws sns subscribe \
#   --topic-arn "arn:aws:sns:${AWS_REGION}:${AWS_ACCOUNT_ID}:${PROJECT_NAME}-${ENVIRONMENT}-alerts" \
#   --protocol lambda \
#   --notification-endpoint "arn:aws:lambda:${AWS_REGION}:${AWS_ACCOUNT_ID}:function:${PROJECT_NAME}-process-events"

# Publish a message to a topic — delivered to all subscribers
# aws sns publish \
#   --topic-arn "arn:aws:sns:${AWS_REGION}:${AWS_ACCOUNT_ID}:${PROJECT_NAME}-${ENVIRONMENT}-alerts" \
#   --subject "Deployment Complete" \
#   --message "Version v1.2.0 deployed to ${ENVIRONMENT} at $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# List subscriptions for a topic
# aws sns list-subscriptions-by-topic \
#   --topic-arn "arn:aws:sns:${AWS_REGION}:${AWS_ACCOUNT_ID}:${PROJECT_NAME}-${ENVIRONMENT}-alerts" \
#   --output table


###############################################################################
# Quick Reference — Common Patterns
###############################################################################

# --- Assume a role (cross-account or privilege escalation) ---
# eval "$(aws sts assume-role \
#   --role-arn "arn:aws:iam::987654321098:role/cross-account-deploy" \
#   --role-session-name "deploy-$(date +%s)" \
#   --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' \
#   --output text | awk '{print "export AWS_ACCESS_KEY_ID="$1" AWS_SECRET_ACCESS_KEY="$2" AWS_SESSION_TOKEN="$3}')"

# --- Tag all resources consistently ---
# Tagging is the foundation of cost allocation, access control, and automation.
# Enforce a minimum tag set: Project, Environment, Owner, CostCenter.

# --- List all resources with a specific tag ---
# aws resourcegroupstaggingapi get-resources \
#   --tag-filters Key=Project,Values="${PROJECT_NAME}" \
#   --query 'ResourceTagMappingList[].[ResourceARN]' \
#   --output table

# --- Check service quotas --- good to verify before a big deployment
# aws service-quotas list-service-quotas \
#   --service-code ec2 \
#   --query 'Quotas[].[QuotaName,Value]' \
#   --output table

echo "AWS CLI Essentials reference loaded. Uncomment commands as needed."
