#!/usr/bin/env bash
###############################################################################
# GCP Security Audit Script
#
# A read-only audit tool that checks a GCP project (and optionally an
# organization) for common security misconfigurations.  Every check is
# non-destructive — it only reads metadata; nothing is modified.
#
# Prerequisites:
#   - gcloud CLI installed and authenticated (gcloud auth login)
#   - Sufficient IAM permissions:
#       roles/viewer                   (project level)
#       roles/iam.securityReviewer     (project level — for IAM checks)
#       roles/orgpolicy.policyViewer   (org level — for org policy checks)
#       roles/cloudasset.viewer        (project level — for asset inventory)
#   - jq installed (sudo apt install jq / brew install jq)
#
# Usage:
#   ./security-audit.sh                          # uses current gcloud project
#   ./security-audit.sh -p my-project-id         # specify project
#   ./security-audit.sh -p my-project -o 123456  # specify project + org
#   ./security-audit.sh -h                       # help
#
# Output:
#   Colored terminal output with PASS / WARN / FAIL verdicts per check.
#   A summary table is printed at the end with total counts.
###############################################################################
set -euo pipefail

# ---------------------------------------------------------------------------
# Color helpers
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

pass()  { echo -e "  ${GREEN}[PASS]${NC} $*"; ((PASS_COUNT++)); }
warn()  { echo -e "  ${YELLOW}[WARN]${NC} $*"; ((WARN_COUNT++)); }
fail()  { echo -e "  ${RED}[FAIL]${NC} $*"; ((FAIL_COUNT++)); }
info()  { echo -e "  ${CYAN}[INFO]${NC} $*"; }
header(){ echo -e "\n${BOLD}═══ $* ═══${NC}"; }

# Counters
PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------
PROJECT_ID=""
ORG_ID=""

usage() {
    echo "Usage: $0 [-p PROJECT_ID] [-o ORG_ID] [-h]"
    echo "  -p  GCP project ID (default: current gcloud config project)"
    echo "  -o  GCP organization ID (numeric, optional — enables org-level checks)"
    echo "  -h  Show this help message"
    exit 0
}

while getopts ":p:o:h" opt; do
    case ${opt} in
        p) PROJECT_ID="${OPTARG}" ;;
        o) ORG_ID="${OPTARG}" ;;
        h) usage ;;
        \?) echo "Invalid option: -${OPTARG}" >&2; usage ;;
        :)  echo "Option -${OPTARG} requires an argument." >&2; usage ;;
    esac
done

# Fall back to the currently configured project
if [[ -z "${PROJECT_ID}" ]]; then
    PROJECT_ID=$(gcloud config get-value project 2>/dev/null || true)
    if [[ -z "${PROJECT_ID}" ]]; then
        echo "ERROR: No project specified and none set in gcloud config." >&2
        echo "Run:  gcloud config set project PROJECT_ID   or pass  -p PROJECT_ID" >&2
        exit 1
    fi
fi

# ---------------------------------------------------------------------------
# Preflight checks
# ---------------------------------------------------------------------------
header "GCP Security Audit"
echo -e "  Project : ${BOLD}${PROJECT_ID}${NC}"
echo -e "  Org     : ${BOLD}${ORG_ID:-not specified (org-level checks will be skipped)}${NC}"
echo -e "  Date    : $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
echo -e "  Account : $(gcloud config get-value account 2>/dev/null)"
echo ""

if ! command -v jq &>/dev/null; then
    echo "ERROR: jq is required but not installed." >&2
    exit 1
fi

# Verify project exists and we have access
if ! gcloud projects describe "${PROJECT_ID}" &>/dev/null; then
    echo "ERROR: Cannot access project '${PROJECT_ID}'. Check permissions." >&2
    exit 1
fi

###############################################################################
# 1. Organization Policy Checks
###############################################################################
header "1. Organization Policies"

if [[ -n "${ORG_ID}" ]]; then
    # Key constraints every secure org should enforce
    declare -A ORG_CONSTRAINTS=(
        ["constraints/iam.disableServiceAccountKeyCreation"]="Disable SA key creation"
        ["constraints/compute.requireShieldedVm"]="Require Shielded VMs"
        ["constraints/sql.restrictPublicIp"]="Restrict Cloud SQL public IPs"
        ["constraints/storage.uniformBucketLevelAccess"]="Enforce uniform bucket access"
        ["constraints/iam.allowedPolicyMemberDomains"]="Restrict IAM policy domains"
        ["constraints/compute.vmExternalIpAccess"]="Restrict VM external IPs"
    )

    for constraint in "${!ORG_CONSTRAINTS[@]}"; do
        description="${ORG_CONSTRAINTS[$constraint]}"
        policy_json=$(gcloud org-policies describe "${constraint}" \
            --organization="${ORG_ID}" --format=json 2>/dev/null || echo "{}")

        if echo "${policy_json}" | jq -e '.spec.rules[]?.enforce == true' &>/dev/null; then
            pass "${description} (${constraint}) — enforced"
        elif echo "${policy_json}" | jq -e '.spec.rules' &>/dev/null; then
            warn "${description} (${constraint}) — policy exists but not fully enforced"
        else
            fail "${description} (${constraint}) — not set"
        fi
    done
else
    info "Skipping org-level policy checks (no -o ORG_ID provided)"
fi

###############################################################################
# 2. Public Cloud Storage Buckets
###############################################################################
header "2. Cloud Storage — Public Access"

buckets=$(gsutil ls -p "${PROJECT_ID}" 2>/dev/null || true)

if [[ -z "${buckets}" ]]; then
    info "No Cloud Storage buckets found in project"
else
    public_bucket_found=false
    while IFS= read -r bucket; do
        bucket_name="${bucket%/}"  # strip trailing slash
        iam_json=$(gsutil iam get "${bucket_name}" 2>/dev/null || echo "{}")

        if echo "${iam_json}" | grep -qE '"allUsers"|"allAuthenticatedUsers"'; then
            fail "Bucket ${bucket_name} has public IAM binding"
            # Show which roles are public
            echo "${iam_json}" | jq -r '
                .bindings[]
                | select(.members[] | test("allUsers|allAuthenticatedUsers"))
                | "         role: \(.role)  members: \(.members | join(", "))"
            ' 2>/dev/null || true
            public_bucket_found=true
        fi
    done <<< "${buckets}"

    if [[ "${public_bucket_found}" == false ]]; then
        pass "No buckets with allUsers/allAuthenticatedUsers bindings"
    fi
fi

###############################################################################
# 3. Project IAM Bindings Audit
###############################################################################
header "3. Project IAM Bindings"

iam_policy=$(gcloud projects get-iam-policy "${PROJECT_ID}" --format=json 2>/dev/null)

# 3a. Check for allUsers / allAuthenticatedUsers at the project level
public_bindings=$(echo "${iam_policy}" | jq -r '
    .bindings[]?
    | select(.members[]? | test("allUsers|allAuthenticatedUsers"))
    | "\(.role) -> \(.members | map(select(test("allUsers|allAuthenticatedUsers"))) | join(", "))"
' 2>/dev/null || true)

if [[ -n "${public_bindings}" ]]; then
    fail "Project has public IAM bindings (allUsers/allAuthenticatedUsers):"
    while IFS= read -r binding; do
        echo -e "         ${RED}${binding}${NC}"
    done <<< "${public_bindings}"
else
    pass "No allUsers/allAuthenticatedUsers bindings at project level"
fi

# 3b. Check for overly broad roles (Owner/Editor) on service accounts
broad_roles=$(echo "${iam_policy}" | jq -r '
    .bindings[]?
    | select(.role | test("roles/(owner|editor)"))
    | .members[]?
    | select(test("serviceAccount:"))
' 2>/dev/null || true)

if [[ -n "${broad_roles}" ]]; then
    fail "Service accounts with Owner/Editor role (violates least privilege):"
    while IFS= read -r sa; do
        echo -e "         ${RED}${sa}${NC}"
    done <<< "${broad_roles}"
else
    pass "No service accounts with Owner/Editor project-level roles"
fi

# 3c. Count total unique members and roles for visibility
total_bindings=$(echo "${iam_policy}" | jq '[.bindings[]?.members[]?] | length' 2>/dev/null || echo 0)
total_roles=$(echo "${iam_policy}" | jq '[.bindings[]?.role] | unique | length' 2>/dev/null || echo 0)
info "Project has ${total_bindings} total IAM member bindings across ${total_roles} roles"

###############################################################################
# 4. Firewall Rules — Overly Permissive Ingress
###############################################################################
header "4. VPC Firewall Rules"

firewall_rules=$(gcloud compute firewall-rules list \
    --project="${PROJECT_ID}" \
    --format=json 2>/dev/null || echo "[]")

open_rules=$(echo "${firewall_rules}" | jq -r '
    .[]
    | select(.direction == "INGRESS")
    | select(.sourceRanges[]? == "0.0.0.0/0")
    | select(.allowed != null)
    | "\(.name) | network: \(.network | split("/") | last) | allows: \([.allowed[]? | "\(.IPProtocol):\(.ports // ["all"] | join(","))"] | join("; "))"
' 2>/dev/null || true)

if [[ -n "${open_rules}" ]]; then
    warn "Firewall rules allowing ingress from 0.0.0.0/0 (internet):"
    while IFS= read -r rule; do
        rule_name=$(echo "${rule}" | cut -d'|' -f1 | xargs)
        # SSH/RDP from 0.0.0.0/0 is a FAIL, HTTP(S) is a WARN
        if echo "${rule}" | grep -qiE 'tcp:(22|3389)'; then
            fail "  ${rule} — SSH/RDP open to internet!"
        else
            warn "  ${rule}"
        fi
    done <<< "${open_rules}"
else
    pass "No firewall rules with 0.0.0.0/0 source ranges"
fi

# Count disabled firewall rules (potential shadow rules)
disabled_count=$(echo "${firewall_rules}" | jq '[.[] | select(.disabled == true)] | length' 2>/dev/null || echo 0)
if [[ "${disabled_count}" -gt 0 ]]; then
    info "${disabled_count} disabled firewall rule(s) found — review for cleanup"
fi

###############################################################################
# 5. Audit Logging Configuration
###############################################################################
header "5. Audit Logging"

audit_policy=$(gcloud projects get-iam-policy "${PROJECT_ID}" \
    --format=json 2>/dev/null)

# Check for Data Access audit log configuration
audit_configs=$(echo "${audit_policy}" | jq '.auditConfigs // []' 2>/dev/null)
audit_config_count=$(echo "${audit_configs}" | jq 'length' 2>/dev/null || echo 0)

if [[ "${audit_config_count}" -gt 0 ]]; then
    # Check if there's a catch-all config for allServices
    all_services=$(echo "${audit_configs}" | jq -r '
        .[] | select(.service == "allServices")
        | .auditLogConfigs[]?.logType
    ' 2>/dev/null || true)

    if [[ -n "${all_services}" ]]; then
        pass "Data Access audit logs configured for allServices"
        info "Log types enabled: $(echo "${all_services}" | tr '\n' ', ' | sed 's/,$//')"
    else
        warn "Audit logging configured for specific services only (not allServices)"
        echo "${audit_configs}" | jq -r '.[] | "         service: \(.service)"' 2>/dev/null || true
    fi
else
    fail "No Data Access audit logs configured — admin activity is logged by default but data access is not"
fi

###############################################################################
# 6. Service Account Key Audit
###############################################################################
header "6. Service Account Keys"

service_accounts=$(gcloud iam service-accounts list \
    --project="${PROJECT_ID}" \
    --format="value(email)" 2>/dev/null || true)

if [[ -z "${service_accounts}" ]]; then
    info "No service accounts found in project"
else
    sa_with_keys=0
    old_keys=0

    while IFS= read -r sa_email; do
        # Skip Google-managed service accounts
        if [[ "${sa_email}" == *"gserviceaccount.com" ]] && \
           [[ "${sa_email}" == *"@"* ]]; then

            keys_json=$(gcloud iam service-accounts keys list \
                --iam-account="${sa_email}" \
                --managed-by=user \
                --format=json 2>/dev/null || echo "[]")

            key_count=$(echo "${keys_json}" | jq 'length' 2>/dev/null || echo 0)

            if [[ "${key_count}" -gt 0 ]]; then
                ((sa_with_keys++))
                fail "Service account ${sa_email} has ${key_count} user-managed key(s)"

                # Check key age — keys older than 90 days are a risk
                echo "${keys_json}" | jq -r '
                    .[] | "\(.keyId) created: \(.validAfterTime)"
                ' 2>/dev/null | while IFS= read -r key_info; do
                    key_date=$(echo "${key_info}" | grep -oP '\d{4}-\d{2}-\d{2}' | head -1)
                    if [[ -n "${key_date}" ]]; then
                        key_epoch=$(date -d "${key_date}" +%s 2>/dev/null || echo 0)
                        now_epoch=$(date +%s)
                        age_days=$(( (now_epoch - key_epoch) / 86400 ))
                        if [[ ${age_days} -gt 90 ]]; then
                            echo -e "         ${RED}Key ${key_info} — ${age_days} days old (>90 days)${NC}"
                            # Note: can't increment old_keys here due to subshell
                        else
                            echo -e "         ${YELLOW}Key ${key_info} — ${age_days} days old${NC}"
                        fi
                    fi
                done
            fi
        fi
    done <<< "${service_accounts}"

    if [[ "${sa_with_keys}" -eq 0 ]]; then
        pass "No user-managed service account keys found (use Workload Identity instead)"
    else
        warn "Found ${sa_with_keys} service account(s) with user-managed keys"
        info "Best practice: use Workload Identity Federation instead of downloaded keys"
    fi
fi

###############################################################################
# 7. VPC Flow Logs
###############################################################################
header "7. VPC Subnet Flow Logs"

subnets=$(gcloud compute networks subnets list \
    --project="${PROJECT_ID}" \
    --format=json 2>/dev/null || echo "[]")

subnet_count=$(echo "${subnets}" | jq 'length' 2>/dev/null || echo 0)

if [[ "${subnet_count}" -eq 0 ]]; then
    info "No VPC subnets found in project"
else
    no_flow_logs=0

    echo "${subnets}" | jq -r '
        .[] | "\(.name)|\(.region | split("/") | last)|\(.logConfig.enable // false)"
    ' 2>/dev/null | while IFS='|' read -r name region flow_enabled; do
        if [[ "${flow_enabled}" == "true" ]]; then
            pass "Subnet ${name} (${region}) — flow logs enabled"
        else
            fail "Subnet ${name} (${region}) — flow logs DISABLED"
        fi
    done

    disabled_flow_count=$(echo "${subnets}" | jq '[.[] | select(.logConfig.enable != true)] | length' 2>/dev/null || echo 0)
    if [[ "${disabled_flow_count}" -gt 0 ]]; then
        warn "${disabled_flow_count}/${subnet_count} subnet(s) have flow logs disabled"
        info "Enable with: gcloud compute networks subnets update SUBNET --region=REGION --enable-flow-logs"
    else
        pass "All subnets have VPC flow logs enabled"
    fi
fi

###############################################################################
# 8. Cloud Asset Inventory
###############################################################################
header "8. Cloud Asset Inventory"

# List resource types — gives a high-level view of what exists in the project
info "Querying Cloud Asset Inventory for resource summary..."

asset_types=$(gcloud asset search-all-resources \
    --scope="projects/${PROJECT_ID}" \
    --format=json 2>/dev/null || echo "[]")

if [[ "${asset_types}" != "[]" ]]; then
    # Summarize by resource type
    type_summary=$(echo "${asset_types}" | jq -r '
        [.[] | .assetType] | group_by(.) | map({type: .[0], count: length})
        | sort_by(-.count) | .[:15][]
        | "         \(.count)\t\(.type)"
    ' 2>/dev/null || true)

    if [[ -n "${type_summary}" ]]; then
        info "Top resource types in project:"
        echo "${type_summary}"
    fi

    total_assets=$(echo "${asset_types}" | jq 'length' 2>/dev/null || echo 0)
    info "Total resources discovered: ${total_assets}"
else
    warn "Cloud Asset Inventory returned no results (API may not be enabled)"
    info "Enable with: gcloud services enable cloudasset.googleapis.com"
fi

###############################################################################
# 9. Cloud SQL — Public IP Check
###############################################################################
header "9. Cloud SQL Instances"

sql_instances=$(gcloud sql instances list \
    --project="${PROJECT_ID}" \
    --format=json 2>/dev/null || echo "[]")

sql_count=$(echo "${sql_instances}" | jq 'length' 2>/dev/null || echo 0)

if [[ "${sql_count}" -eq 0 ]]; then
    info "No Cloud SQL instances found in project"
else
    echo "${sql_instances}" | jq -c '.[]' 2>/dev/null | while IFS= read -r instance; do
        name=$(echo "${instance}" | jq -r '.name')
        db_version=$(echo "${instance}" | jq -r '.databaseVersion')
        state=$(echo "${instance}" | jq -r '.state')

        # Check for public IP
        has_public_ip=$(echo "${instance}" | jq -r '
            .ipAddresses[]? | select(.type == "PRIMARY") | .ipAddress
        ' 2>/dev/null || true)

        # Check requireSsl
        require_ssl=$(echo "${instance}" | jq -r '.settings.ipConfiguration.requireSsl // false' 2>/dev/null)

        # Check authorized networks (who can connect)
        auth_networks=$(echo "${instance}" | jq -r '
            [.settings.ipConfiguration.authorizedNetworks[]?.value] | join(", ")
        ' 2>/dev/null || true)

        if [[ -n "${has_public_ip}" ]]; then
            fail "SQL instance '${name}' (${db_version}) has public IP: ${has_public_ip}"

            if [[ "${require_ssl}" != "true" ]]; then
                fail "  SSL/TLS is NOT required for connections to '${name}'"
            else
                pass "  SSL/TLS is required for '${name}'"
            fi

            if echo "${auth_networks}" | grep -q "0.0.0.0/0"; then
                fail "  Authorized network 0.0.0.0/0 — open to entire internet!"
            elif [[ -n "${auth_networks}" ]]; then
                warn "  Authorized networks: ${auth_networks}"
            fi
        else
            pass "SQL instance '${name}' (${db_version}) — no public IP (private only)"
        fi

        # Check automated backups
        backup_enabled=$(echo "${instance}" | jq -r '.settings.backupConfiguration.enabled // false' 2>/dev/null)
        if [[ "${backup_enabled}" != "true" ]]; then
            warn "SQL instance '${name}' — automated backups DISABLED"
        else
            pass "SQL instance '${name}' — automated backups enabled"
        fi
    done
fi

###############################################################################
# 10. GKE Cluster Security
###############################################################################
header "10. GKE Cluster Security"

gke_clusters=$(gcloud container clusters list \
    --project="${PROJECT_ID}" \
    --format=json 2>/dev/null || echo "[]")

gke_count=$(echo "${gke_clusters}" | jq 'length' 2>/dev/null || echo 0)

if [[ "${gke_count}" -eq 0 ]]; then
    info "No GKE clusters found in project"
else
    echo "${gke_clusters}" | jq -c '.[]' 2>/dev/null | while IFS= read -r cluster; do
        name=$(echo "${cluster}" | jq -r '.name')
        location=$(echo "${cluster}" | jq -r '.location')
        echo -e "\n  ${BOLD}Cluster: ${name} (${location})${NC}"

        # Legacy ABAC (should be disabled — Kubernetes RBAC is the standard)
        legacy_abac=$(echo "${cluster}" | jq -r '.legacyAbac.enabled // false' 2>/dev/null)
        if [[ "${legacy_abac}" == "true" ]]; then
            fail "Legacy ABAC is enabled — use Kubernetes RBAC instead"
        else
            pass "Legacy ABAC is disabled (RBAC is active)"
        fi

        # Network policy
        network_policy=$(echo "${cluster}" | jq -r '.networkPolicy.enabled // false' 2>/dev/null)
        if [[ "${network_policy}" == "true" ]]; then
            pass "Network policy enforcement is enabled"
        else
            warn "Network policy is not enabled — pods can communicate freely"
        fi

        # Shielded nodes
        shielded=$(echo "${cluster}" | jq -r '.shieldedNodes.enabled // false' 2>/dev/null)
        if [[ "${shielded}" == "true" ]]; then
            pass "Shielded GKE Nodes enabled"
        else
            warn "Shielded GKE Nodes not enabled"
        fi

        # Workload Identity
        workload_id=$(echo "${cluster}" | jq -r '.workloadIdentityConfig.workloadPool // empty' 2>/dev/null || true)
        if [[ -n "${workload_id}" ]]; then
            pass "Workload Identity enabled (pool: ${workload_id})"
        else
            fail "Workload Identity NOT enabled — pods may use node SA"
        fi

        # Private cluster
        private_endpoint=$(echo "${cluster}" | jq -r '.privateClusterConfig.enablePrivateNodes // false' 2>/dev/null)
        if [[ "${private_endpoint}" == "true" ]]; then
            pass "Private cluster — nodes have no public IPs"
        else
            warn "Not a private cluster — nodes have public IPs"
        fi

        # Master authorized networks
        master_auth=$(echo "${cluster}" | jq -r '.masterAuthorizedNetworksConfig.enabled // false' 2>/dev/null)
        if [[ "${master_auth}" == "true" ]]; then
            pass "Master authorized networks configured"
        else
            warn "Master authorized networks not enabled — API server is broadly accessible"
        fi

        # Binary Authorization
        binary_auth=$(echo "${cluster}" | jq -r '.binaryAuthorization.evaluationMode // "DISABLED"' 2>/dev/null)
        if [[ "${binary_auth}" != "DISABLED" ]]; then
            pass "Binary Authorization: ${binary_auth}"
        else
            info "Binary Authorization is not enabled"
        fi
    done
fi

###############################################################################
# 11. Additional Checks
###############################################################################
header "11. Additional Security Checks"

# Check if Security Command Center is available
info "Checking enabled security-relevant APIs..."

declare -a SECURITY_APIS=(
    "securitycenter.googleapis.com:Security Command Center"
    "cloudasset.googleapis.com:Cloud Asset Inventory"
    "cloudkms.googleapis.com:Cloud KMS"
    "secretmanager.googleapis.com:Secret Manager"
    "accesscontextmanager.googleapis.com:Access Context Manager"
    "containeranalysis.googleapis.com:Container Analysis (vulnerability scanning)"
)

enabled_apis=$(gcloud services list --project="${PROJECT_ID}" --format="value(config.name)" 2>/dev/null || true)

for api_entry in "${SECURITY_APIS[@]}"; do
    api_name="${api_entry%%:*}"
    api_desc="${api_entry##*:}"
    if echo "${enabled_apis}" | grep -q "^${api_name}$"; then
        pass "${api_desc} API is enabled"
    else
        warn "${api_desc} API is NOT enabled (${api_name})"
    fi
done

# Check for default compute service account usage in IAM policy
default_sa="${PROJECT_ID}@appspot.gserviceaccount.com"
compute_sa=$(gcloud projects describe "${PROJECT_ID}" --format="value(projectNumber)" 2>/dev/null || true)
if [[ -n "${compute_sa}" ]]; then
    default_compute_sa="${compute_sa}-compute@developer.gserviceaccount.com"

    if echo "${iam_policy}" | grep -q "${default_compute_sa}"; then
        warn "Default Compute Engine SA (${default_compute_sa}) has project-level IAM bindings"
        info "Best practice: create dedicated service accounts per workload"
    else
        pass "Default Compute SA does not have extra project-level bindings"
    fi
fi

###############################################################################
# Summary Report
###############################################################################
header "AUDIT SUMMARY"

echo ""
echo -e "  ${GREEN}PASS : ${PASS_COUNT}${NC}"
echo -e "  ${YELLOW}WARN : ${WARN_COUNT}${NC}"
echo -e "  ${RED}FAIL : ${FAIL_COUNT}${NC}"
echo -e "  ─────────────"
TOTAL=$((PASS_COUNT + WARN_COUNT + FAIL_COUNT))
echo -e "  TOTAL: ${TOTAL}"
echo ""

if [[ "${FAIL_COUNT}" -gt 0 ]]; then
    echo -e "  ${RED}${BOLD}Action required:${NC} ${FAIL_COUNT} finding(s) need immediate attention."
elif [[ "${WARN_COUNT}" -gt 0 ]]; then
    echo -e "  ${YELLOW}${BOLD}Review recommended:${NC} ${WARN_COUNT} warning(s) should be evaluated."
else
    echo -e "  ${GREEN}${BOLD}All checks passed.${NC}"
fi

echo ""
echo -e "  Report generated: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
echo -e "  Project: ${PROJECT_ID}"
echo ""

# Exit with non-zero if any FAILs were found (useful for CI pipelines)
if [[ "${FAIL_COUNT}" -gt 0 ]]; then
    exit 1
fi
