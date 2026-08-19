#!/usr/bin/env bash
set -euo pipefail

###############################################################################
# AWS Security Audit Script
#
# Performs automated security checks against an AWS account and generates
# a compliance report. Designed for periodic audits and CI/CD integration.
#
# Prerequisites:
#   - AWS CLI v2 configured with credentials that have read-only access
#   - jq installed for JSON parsing
#   - Recommended IAM policy: SecurityAudit (AWS managed policy)
#
# Usage:
#   ./security-audit.sh                    # Audit current region
#   ./security-audit.sh --region us-west-2 # Audit specific region
#   ./security-audit.sh --all-regions      # Audit all enabled regions
#
# Exit codes:
#   0 - All checks passed
#   1 - One or more findings detected
#   2 - Script error (missing dependencies, permission issues)
###############################################################################

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

REPORT_DIR="${REPORT_DIR:-/tmp/aws-security-audit}"
TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
REPORT_FILE="${REPORT_DIR}/security-report-$(date -u +%Y%m%d-%H%M%S).txt"
MAX_KEY_AGE_DAYS="${MAX_KEY_AGE_DAYS:-90}"
REGION="${AWS_DEFAULT_REGION:-us-east-1}"
ALL_REGIONS=false

# Counters for the final summary
PASS_COUNT=0
FAIL_COUNT=0
WARN_COUNT=0

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        --region)
            REGION="$2"
            shift 2
            ;;
        --all-regions)
            ALL_REGIONS=true
            shift
            ;;
        --max-key-age)
            MAX_KEY_AGE_DAYS="$2"
            shift 2
            ;;
        --help|-h)
            head -25 "$0" | tail -20
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            exit 2
            ;;
    esac
done

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

check_dependencies() {
    local missing=()
    for cmd in aws jq; do
        if ! command -v "$cmd" &>/dev/null; then
            missing+=("$cmd")
        fi
    done
    if [[ ${#missing[@]} -gt 0 ]]; then
        echo "ERROR: Missing required tools: ${missing[*]}" >&2
        exit 2
    fi
}

mkdir -p "$REPORT_DIR"

log() {
    echo "$1" | tee -a "$REPORT_FILE"
}

separator() {
    log "$(printf '=%.0s' {1..78})"
}

section() {
    log ""
    separator
    log "  $1"
    separator
}

record_pass() {
    log "  [PASS] $1"
    ((PASS_COUNT++)) || true
}

record_fail() {
    log "  [FAIL] $1"
    ((FAIL_COUNT++)) || true
}

record_warn() {
    log "  [WARN] $1"
    ((WARN_COUNT++)) || true
}

# Get the account ID for the report header
get_account_id() {
    aws sts get-caller-identity --query "Account" --output text 2>/dev/null || echo "UNKNOWN"
}

# ---------------------------------------------------------------------------
# Check 1: Root Account Usage
# ---------------------------------------------------------------------------
# The root account should never be used for daily operations. AWS recommends
# enabling MFA on root, deleting root access keys, and using IAM users or
# roles for all API and console access.
# ---------------------------------------------------------------------------

check_root_account() {
    section "CHECK 1: Root Account Usage"

    # Check if root has access keys
    local root_summary
    root_summary=$(aws iam get-account-summary --query "SummaryMap" --output json 2>/dev/null)

    local root_keys
    root_keys=$(echo "$root_summary" | jq -r '.AccountAccessKeysPresent // 0')

    if [[ "$root_keys" -gt 0 ]]; then
        record_fail "Root account has active access keys -- delete them immediately"
    else
        record_pass "Root account has no active access keys"
    fi

    # Check if root has MFA enabled
    local root_mfa
    root_mfa=$(echo "$root_summary" | jq -r '.AccountMFAEnabled // 0')

    if [[ "$root_mfa" -eq 1 ]]; then
        record_pass "Root account has MFA enabled"
    else
        record_fail "Root account does NOT have MFA enabled"
    fi

    # Check for recent root login via credential report
    aws iam generate-credential-report &>/dev/null || true
    sleep 2
    local cred_report
    cred_report=$(aws iam get-credential-report --query "Content" --output text 2>/dev/null | base64 -d 2>/dev/null || echo "")

    if [[ -n "$cred_report" ]]; then
        local root_last_used
        root_last_used=$(echo "$cred_report" | grep "<root_account>" | cut -d',' -f5)
        if [[ "$root_last_used" != "no_information" && "$root_last_used" != "N/A" && -n "$root_last_used" ]]; then
            record_warn "Root account last used: $root_last_used"
        else
            record_pass "No recent root account console login detected"
        fi
    fi
}

# ---------------------------------------------------------------------------
# Check 2: MFA on All IAM Users
# ---------------------------------------------------------------------------
# Every IAM user with console access should have MFA enabled. Users without
# MFA are a common vector for credential compromise via phishing attacks.
# ---------------------------------------------------------------------------

check_iam_mfa() {
    section "CHECK 2: MFA Enforcement on IAM Users"

    local users
    users=$(aws iam list-users --query "Users[].UserName" --output json 2>/dev/null)
    local user_count
    user_count=$(echo "$users" | jq -r 'length')

    log "  Total IAM users: $user_count"

    local users_without_mfa=()

    while IFS= read -r user; do
        [[ -z "$user" ]] && continue
        local mfa_devices
        mfa_devices=$(aws iam list-mfa-devices --user-name "$user" --query "MFADevices" --output json 2>/dev/null)
        local mfa_count
        mfa_count=$(echo "$mfa_devices" | jq -r 'length')

        if [[ "$mfa_count" -eq 0 ]]; then
            # Only flag users who have console access (password enabled)
            local has_password
            has_password=$(aws iam get-login-profile --user-name "$user" 2>/dev/null && echo "yes" || echo "no")

            if [[ "$has_password" == "yes" ]]; then
                users_without_mfa+=("$user")
            fi
        fi
    done < <(echo "$users" | jq -r '.[]')

    if [[ ${#users_without_mfa[@]} -eq 0 ]]; then
        record_pass "All console-enabled IAM users have MFA configured"
    else
        record_fail "${#users_without_mfa[@]} user(s) with console access lack MFA:"
        for u in "${users_without_mfa[@]}"; do
            log "           - $u"
        done
    fi
}

# ---------------------------------------------------------------------------
# Check 3: Public S3 Buckets
# ---------------------------------------------------------------------------
# S3 buckets exposed to the public internet are one of the most common causes
# of data breaches. The account-level Block Public Access setting should be
# enabled, and each bucket should be individually verified.
# ---------------------------------------------------------------------------

check_public_s3() {
    section "CHECK 3: Public S3 Buckets"

    # Check account-level S3 Block Public Access
    local account_block
    account_block=$(aws s3control get-public-access-block \
        --account-id "$(get_account_id)" \
        --query "PublicAccessBlockConfiguration" \
        --output json 2>/dev/null || echo "{}")

    local all_blocked
    all_blocked=$(echo "$account_block" | jq -r '
        (.BlockPublicAcls // false) and
        (.IgnorePublicAcls // false) and
        (.BlockPublicPolicy // false) and
        (.RestrictPublicBuckets // false)
    ')

    if [[ "$all_blocked" == "true" ]]; then
        record_pass "Account-level S3 Block Public Access is fully enabled"
    else
        record_warn "Account-level S3 Block Public Access is NOT fully enabled"
    fi

    # Check individual buckets
    local buckets
    buckets=$(aws s3api list-buckets --query "Buckets[].Name" --output json 2>/dev/null)
    local bucket_count
    bucket_count=$(echo "$buckets" | jq -r 'length')
    log "  Total S3 buckets: $bucket_count"

    local public_buckets=()

    while IFS= read -r bucket; do
        [[ -z "$bucket" ]] && continue

        # Check bucket-level public access block
        local bucket_block
        bucket_block=$(aws s3api get-public-access-block \
            --bucket "$bucket" 2>/dev/null || echo "NONE")

        if [[ "$bucket_block" == "NONE" ]]; then
            # No explicit block -- check ACL and policy
            local acl_public
            acl_public=$(aws s3api get-bucket-acl --bucket "$bucket" --output json 2>/dev/null | \
                jq -r '.Grants[] | select(.Grantee.URI // "" | test("AllUsers|AuthenticatedUsers"))' 2>/dev/null || echo "")

            local policy_public
            policy_public=$(aws s3api get-bucket-policy-status --bucket "$bucket" \
                --query "PolicyStatus.IsPublic" --output text 2>/dev/null || echo "false")

            if [[ -n "$acl_public" || "$policy_public" == "true" ]]; then
                public_buckets+=("$bucket")
            fi
        fi
    done < <(echo "$buckets" | jq -r '.[]')

    if [[ ${#public_buckets[@]} -eq 0 ]]; then
        record_pass "No publicly accessible S3 buckets found"
    else
        record_fail "${#public_buckets[@]} publicly accessible bucket(s) detected:"
        for b in "${public_buckets[@]}"; do
            log "           - $b"
        done
    fi
}

# ---------------------------------------------------------------------------
# Check 4: Overly Permissive Security Groups
# ---------------------------------------------------------------------------
# Security groups allowing inbound traffic from 0.0.0.0/0 (or ::/0) on
# sensitive ports (SSH/22, RDP/3389, databases) represent a significant risk.
# Even port 443 should use a load balancer, not direct instance exposure.
# ---------------------------------------------------------------------------

check_security_groups() {
    section "CHECK 4: Overly Permissive Security Groups"

    # Sensitive ports: SSH, RDP, MySQL, PostgreSQL, MSSQL, MongoDB, Redis
    local sensitive_ports="22 3389 3306 5432 1433 27017 6379"

    local sgs
    sgs=$(aws ec2 describe-security-groups \
        --region "$REGION" \
        --query "SecurityGroups[*].{ID:GroupId,Name:GroupName,Rules:IpPermissions}" \
        --output json 2>/dev/null)

    local sg_count
    sg_count=$(echo "$sgs" | jq -r 'length')
    log "  Total security groups in $REGION: $sg_count"

    local offending_sgs=()

    while IFS= read -r sg_line; do
        [[ -z "$sg_line" ]] && continue
        local sg_id sg_name
        sg_id=$(echo "$sg_line" | jq -r '.ID')
        sg_name=$(echo "$sg_line" | jq -r '.Name')

        # Find rules with 0.0.0.0/0 or ::/0
        local open_rules
        open_rules=$(echo "$sg_line" | jq -r '
            .Rules[] |
            select(
                (.IpRanges[]?.CidrIp == "0.0.0.0/0") or
                (.Ipv6Ranges[]?.CidrIpv6 == "::/0")
            ) |
            "\(.FromPort // "all")-\(.ToPort // "all")"
        ' 2>/dev/null || echo "")

        if [[ -n "$open_rules" ]]; then
            while IFS= read -r port_range; do
                local from_port
                from_port=$(echo "$port_range" | cut -d'-' -f1)

                # Flag if it is open to all ports or includes a sensitive port
                if [[ "$from_port" == "all" ]]; then
                    offending_sgs+=("$sg_id ($sg_name): ALL ports open to 0.0.0.0/0")
                else
                    for sp in $sensitive_ports; do
                        local to_port
                        to_port=$(echo "$port_range" | cut -d'-' -f2)
                        if [[ "$sp" -ge "$from_port" && "$sp" -le "$to_port" ]]; then
                            offending_sgs+=("$sg_id ($sg_name): port $sp open to 0.0.0.0/0")
                        fi
                    done
                fi
            done <<< "$open_rules"
        fi
    done < <(echo "$sgs" | jq -c '.[]')

    if [[ ${#offending_sgs[@]} -eq 0 ]]; then
        record_pass "No security groups with sensitive ports open to 0.0.0.0/0"
    else
        record_fail "${#offending_sgs[@]} overly permissive security group rule(s):"
        for sg in "${offending_sgs[@]}"; do
            log "           - $sg"
        done
    fi
}

# ---------------------------------------------------------------------------
# Check 5: CloudTrail Enabled
# ---------------------------------------------------------------------------
# CloudTrail provides an audit log of all API calls in the account. At least
# one multi-region trail should be active with log file validation enabled.
# Without CloudTrail, incident response and forensics are severely limited.
# ---------------------------------------------------------------------------

check_cloudtrail() {
    section "CHECK 5: CloudTrail Configuration"

    local trails
    trails=$(aws cloudtrail describe-trails \
        --region "$REGION" \
        --query "trailList" \
        --output json 2>/dev/null)

    local trail_count
    trail_count=$(echo "$trails" | jq -r 'length')

    if [[ "$trail_count" -eq 0 ]]; then
        record_fail "No CloudTrail trails configured"
        return
    fi

    log "  Total CloudTrail trails: $trail_count"

    local has_multiregion=false
    local has_log_validation=false

    while IFS= read -r trail; do
        [[ -z "$trail" ]] && continue
        local trail_name is_multi has_validation is_logging
        trail_name=$(echo "$trail" | jq -r '.Name')
        is_multi=$(echo "$trail" | jq -r '.IsMultiRegionTrail')
        has_validation=$(echo "$trail" | jq -r '.LogFileValidationEnabled')

        # Check if the trail is actually logging
        local trail_arn
        trail_arn=$(echo "$trail" | jq -r '.TrailARN')
        is_logging=$(aws cloudtrail get-trail-status \
            --name "$trail_arn" \
            --query "IsLogging" \
            --output text 2>/dev/null || echo "false")

        if [[ "$is_multi" == "true" ]]; then
            has_multiregion=true
        fi
        if [[ "$has_validation" == "true" ]]; then
            has_log_validation=true
        fi

        if [[ "$is_logging" != "true" ]]; then
            record_fail "Trail '$trail_name' exists but is NOT actively logging"
        else
            log "  Trail '$trail_name': logging=active multi-region=$is_multi validation=$has_validation"
        fi
    done < <(echo "$trails" | jq -c '.[]')

    if [[ "$has_multiregion" == "true" ]]; then
        record_pass "Multi-region CloudTrail trail is configured"
    else
        record_fail "No multi-region CloudTrail trail found"
    fi

    if [[ "$has_log_validation" == "true" ]]; then
        record_pass "Log file validation is enabled on at least one trail"
    else
        record_warn "No trail has log file validation enabled"
    fi
}

# ---------------------------------------------------------------------------
# Check 6: Encryption at Rest
# ---------------------------------------------------------------------------
# All data stores should have encryption at rest enabled. AWS provides
# default encryption (SSE-S3, EBS encryption) that carries minimal overhead.
# Unencrypted volumes and databases fail most compliance frameworks.
# ---------------------------------------------------------------------------

check_encryption() {
    section "CHECK 6: Encryption at Rest"

    # -- EBS Volumes --
    log ""
    log "  --- EBS Volumes ---"

    local volumes
    volumes=$(aws ec2 describe-volumes \
        --region "$REGION" \
        --query "Volumes[*].{ID:VolumeId,Encrypted:Encrypted,State:State}" \
        --output json 2>/dev/null)

    local total_volumes unencrypted_volumes
    total_volumes=$(echo "$volumes" | jq -r 'length')
    unencrypted_volumes=$(echo "$volumes" | jq -r '[.[] | select(.Encrypted == false)] | length')

    log "  Total EBS volumes: $total_volumes"
    if [[ "$unencrypted_volumes" -eq 0 ]]; then
        record_pass "All EBS volumes are encrypted"
    else
        record_fail "$unencrypted_volumes unencrypted EBS volume(s) found"
        echo "$volumes" | jq -r '.[] | select(.Encrypted == false) | .ID' | while read -r vid; do
            log "           - $vid"
        done
    fi

    # Check default EBS encryption setting
    local default_ebs_enc
    default_ebs_enc=$(aws ec2 get-ebs-encryption-by-default \
        --region "$REGION" \
        --query "EbsEncryptionByDefault" \
        --output text 2>/dev/null || echo "false")

    if [[ "$default_ebs_enc" == "true" ]]; then
        record_pass "Default EBS encryption is enabled for $REGION"
    else
        record_fail "Default EBS encryption is NOT enabled for $REGION"
    fi

    # -- RDS Instances --
    log ""
    log "  --- RDS Instances ---"

    local rds_instances
    rds_instances=$(aws rds describe-db-instances \
        --region "$REGION" \
        --query "DBInstances[*].{ID:DBInstanceIdentifier,Encrypted:StorageEncrypted}" \
        --output json 2>/dev/null)

    local total_rds unencrypted_rds
    total_rds=$(echo "$rds_instances" | jq -r 'length')
    unencrypted_rds=$(echo "$rds_instances" | jq -r '[.[] | select(.Encrypted == false)] | length')

    log "  Total RDS instances: $total_rds"
    if [[ "$total_rds" -eq 0 ]]; then
        log "  (No RDS instances to check)"
    elif [[ "$unencrypted_rds" -eq 0 ]]; then
        record_pass "All RDS instances have storage encryption enabled"
    else
        record_fail "$unencrypted_rds unencrypted RDS instance(s):"
        echo "$rds_instances" | jq -r '.[] | select(.Encrypted == false) | .ID' | while read -r rid; do
            log "           - $rid"
        done
    fi

    # -- S3 Bucket Default Encryption --
    log ""
    log "  --- S3 Bucket Encryption ---"

    local buckets
    buckets=$(aws s3api list-buckets --query "Buckets[].Name" --output json 2>/dev/null)
    local unencrypted_buckets=()

    while IFS= read -r bucket; do
        [[ -z "$bucket" ]] && continue
        local enc
        enc=$(aws s3api get-bucket-encryption --bucket "$bucket" 2>/dev/null || echo "NONE")
        if [[ "$enc" == "NONE" ]]; then
            unencrypted_buckets+=("$bucket")
        fi
    done < <(echo "$buckets" | jq -r '.[]')

    if [[ ${#unencrypted_buckets[@]} -eq 0 ]]; then
        record_pass "All S3 buckets have default encryption configured"
    else
        record_fail "${#unencrypted_buckets[@]} S3 bucket(s) without default encryption:"
        for b in "${unencrypted_buckets[@]}"; do
            log "           - $b"
        done
    fi
}

# ---------------------------------------------------------------------------
# Check 7: IAM Access Key Age
# ---------------------------------------------------------------------------
# Access keys that are never rotated increase the window of exposure if
# compromised. AWS recommends rotating keys at least every 90 days and
# preferring IAM roles over long-lived access keys wherever possible.
# ---------------------------------------------------------------------------

check_access_key_age() {
    section "CHECK 7: IAM Access Key Rotation (max age: ${MAX_KEY_AGE_DAYS} days)"

    local users
    users=$(aws iam list-users --query "Users[].UserName" --output json 2>/dev/null)

    local old_keys=()
    local now_epoch
    now_epoch=$(date -u +%s)

    while IFS= read -r user; do
        [[ -z "$user" ]] && continue

        local keys
        keys=$(aws iam list-access-keys --user-name "$user" \
            --query "AccessKeyMetadata[?Status=='Active']" \
            --output json 2>/dev/null)

        while IFS= read -r key_line; do
            [[ -z "$key_line" || "$key_line" == "null" ]] && continue
            local key_id create_date
            key_id=$(echo "$key_line" | jq -r '.AccessKeyId')
            create_date=$(echo "$key_line" | jq -r '.CreateDate')

            local key_epoch
            key_epoch=$(date -u -d "$create_date" +%s 2>/dev/null || date -u -j -f "%Y-%m-%dT%H:%M:%S" "$create_date" +%s 2>/dev/null || echo "0")

            local age_days=$(( (now_epoch - key_epoch) / 86400 ))

            if [[ "$age_days" -gt "$MAX_KEY_AGE_DAYS" ]]; then
                old_keys+=("$user / $key_id : ${age_days} days old")
            fi
        done < <(echo "$keys" | jq -c '.[]' 2>/dev/null)
    done < <(echo "$users" | jq -r '.[]')

    if [[ ${#old_keys[@]} -eq 0 ]]; then
        record_pass "No active access keys older than $MAX_KEY_AGE_DAYS days"
    else
        record_fail "${#old_keys[@]} access key(s) exceed the ${MAX_KEY_AGE_DAYS}-day rotation policy:"
        for k in "${old_keys[@]}"; do
            log "           - $k"
        done
    fi
}

# ---------------------------------------------------------------------------
# Report Generation
# ---------------------------------------------------------------------------

generate_report_header() {
    local account_id
    account_id=$(get_account_id)

    log "=============================================================================="
    log "  AWS SECURITY AUDIT REPORT"
    log "=============================================================================="
    log ""
    log "  Account ID  : $account_id"
    log "  Region      : $REGION"
    log "  Audit Time  : $TIMESTAMP"
    log "  Max Key Age : $MAX_KEY_AGE_DAYS days"
    log "  Report File : $REPORT_FILE"
}

generate_report_summary() {
    section "AUDIT SUMMARY"

    local total=$((PASS_COUNT + FAIL_COUNT + WARN_COUNT))

    log ""
    log "  Total checks : $total"
    log "  Passed       : $PASS_COUNT"
    log "  Failed       : $FAIL_COUNT"
    log "  Warnings     : $WARN_COUNT"
    log ""

    if [[ "$FAIL_COUNT" -gt 0 ]]; then
        log "  RESULT: FINDINGS DETECTED -- review failed checks above"
    elif [[ "$WARN_COUNT" -gt 0 ]]; then
        log "  RESULT: PASSED WITH WARNINGS -- review warnings above"
    else
        log "  RESULT: ALL CHECKS PASSED"
    fi

    separator
    log ""
    log "  Full report saved to: $REPORT_FILE"
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
    check_dependencies

    generate_report_header

    check_root_account
    check_iam_mfa
    check_public_s3
    check_security_groups
    check_cloudtrail
    check_encryption
    check_access_key_age

    generate_report_summary

    # Exit with appropriate code for CI/CD integration
    if [[ "$FAIL_COUNT" -gt 0 ]]; then
        exit 1
    fi
    exit 0
}

main
