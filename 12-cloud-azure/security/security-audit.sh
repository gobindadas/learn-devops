#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Azure Security Audit Script
#
# Scans the current subscription for common security misconfigurations:
#   - Defender for Cloud coverage
#   - Overly permissive NSG rules
#   - Public storage accounts
#   - Key Vault access model
#   - Unencrypted / unattached disks
#   - VMs without managed identity
#   - Missing diagnostic settings
#   - Policy compliance
#   - Expiring service principal credentials
#
# Usage:
#   bash security-audit.sh                  # audit current subscription
#   bash security-audit.sh -s <SUB_ID>      # audit a specific subscription
# =============================================================================

# ---------------------------------------------------------------------------
# Colour helpers
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

pass()  { printf "${GREEN}[PASS]${NC}  %s\n" "$*"; ((PASSES++)); }
fail()  { printf "${RED}[FAIL]${NC}  %s\n" "$*"; ((FAILURES++)); }
warn()  { printf "${YELLOW}[WARN]${NC}  %s\n" "$*"; ((WARNINGS++)); }
info()  { printf "${CYAN}[INFO]${NC}  %s\n" "$*"; }
header(){ printf "\n${BOLD}=== %s ===${NC}\n" "$*"; }

PASSES=0
FAILURES=0
WARNINGS=0

# ---------------------------------------------------------------------------
# Parse args
# ---------------------------------------------------------------------------
while getopts "s:" opt; do
    case $opt in
        s) az account set --subscription "$OPTARG" ;;
        *) echo "Usage: $0 [-s subscription_id]"; exit 1 ;;
    esac
done

SUB_NAME=$(az account show --query name -o tsv)
SUB_ID=$(az account show --query id -o tsv)
info "Auditing subscription: ${SUB_NAME} (${SUB_ID})"
echo ""

# ==========================================================================
# 1. Defender for Cloud (Security Center) status
# ==========================================================================
header "Defender for Cloud Coverage"

PRICING_JSON=$(az security pricing list --query "value[].{name:name, tier:pricingTier}" -o json 2>/dev/null || echo "[]")

if [[ "$PRICING_JSON" == "[]" ]]; then
    warn "Could not retrieve Defender for Cloud pricing — security provider may not be registered"
else
    FREE_COUNT=$(echo "$PRICING_JSON" | jq '[.[] | select(.tier=="Free")] | length')
    STANDARD_COUNT=$(echo "$PRICING_JSON" | jq '[.[] | select(.tier=="Standard")] | length')

    if [[ "$FREE_COUNT" -gt 0 ]]; then
        fail "${FREE_COUNT} resource type(s) on Free tier (no Defender coverage):"
        echo "$PRICING_JSON" | jq -r '.[] | select(.tier=="Free") | "        - \(.name)"'
    fi
    if [[ "$STANDARD_COUNT" -gt 0 ]]; then
        pass "${STANDARD_COUNT} resource type(s) covered by Defender (Standard tier)"
    fi
fi

# ==========================================================================
# 2. NSGs with 0.0.0.0/0 inbound allow rules
# ==========================================================================
header "Network Security Groups — Overly Permissive Inbound Rules"

NSG_IDS=$(az network nsg list --query "[].id" -o tsv 2>/dev/null || true)
OPEN_NSG_COUNT=0

if [[ -z "$NSG_IDS" ]]; then
    info "No NSGs found in subscription"
else
    while IFS= read -r nsg_id; do
        NSG_NAME=$(basename "$nsg_id")
        RG_NAME=$(echo "$nsg_id" | grep -oP 'resourceGroups/\K[^/]+')

        OPEN_RULES=$(az network nsg rule list \
            --nsg-name "$NSG_NAME" \
            --resource-group "$RG_NAME" \
            --query "[?direction=='Inbound' && access=='Allow' && (sourceAddressPrefix=='*' || sourceAddressPrefix=='0.0.0.0/0' || sourceAddressPrefix=='Internet')].{name:name, port:destinationPortRange, priority:priority}" \
            -o json 2>/dev/null || echo "[]")

        RULE_COUNT=$(echo "$OPEN_RULES" | jq 'length')
        if [[ "$RULE_COUNT" -gt 0 ]]; then
            fail "NSG ${NSG_NAME} (${RG_NAME}): ${RULE_COUNT} rule(s) allow inbound from 0.0.0.0/0"
            echo "$OPEN_RULES" | jq -r '.[] | "        - \(.name) port=\(.port) priority=\(.priority)"'
            ((OPEN_NSG_COUNT++))
        fi
    done <<< "$NSG_IDS"

    if [[ "$OPEN_NSG_COUNT" -eq 0 ]]; then
        pass "No NSGs with unrestricted inbound rules"
    fi
fi

# ==========================================================================
# 3. Storage accounts with public blob access
# ==========================================================================
header "Storage Accounts — Public Access"

STORAGE_JSON=$(az storage account list \
    --query "[].{name:name, rg:resourceGroup, publicAccess:allowBlobPublicAccess}" \
    -o json 2>/dev/null || echo "[]")

PUBLIC_STORAGE=$(echo "$STORAGE_JSON" | jq '[.[] | select(.publicAccess==true or .publicAccess==null)]')
PUBLIC_COUNT=$(echo "$PUBLIC_STORAGE" | jq 'length')

if [[ "$PUBLIC_COUNT" -gt 0 ]]; then
    fail "${PUBLIC_COUNT} storage account(s) allow public blob access:"
    echo "$PUBLIC_STORAGE" | jq -r '.[] | "        - \(.name) (rg: \(.rg))"'
else
    pass "All storage accounts have public blob access disabled"
fi

# ==========================================================================
# 4. Key Vault access model (policies vs RBAC)
# ==========================================================================
header "Key Vault — Access Model"

VAULTS=$(az keyvault list --query "[].{name:name, rg:resourceGroup}" -o json 2>/dev/null || echo "[]")
VAULT_COUNT=$(echo "$VAULTS" | jq 'length')

if [[ "$VAULT_COUNT" -eq 0 ]]; then
    info "No Key Vaults found in subscription"
else
    echo "$VAULTS" | jq -r '.[] | "\(.name) \(.rg)"' | while read -r vault_name vault_rg; do
        RBAC_ENABLED=$(az keyvault show \
            --name "$vault_name" \
            --resource-group "$vault_rg" \
            --query "properties.enableRbacAuthorization" -o tsv 2>/dev/null || echo "false")

        if [[ "$RBAC_ENABLED" == "true" ]]; then
            pass "Key Vault ${vault_name}: using RBAC authorization (recommended)"
        else
            warn "Key Vault ${vault_name}: using access policies — consider migrating to RBAC"
        fi
    done
fi

# ==========================================================================
# 5. Unattached or unencrypted disks
# ==========================================================================
header "Managed Disks — Unattached and Encryption"

UNATTACHED=$(az disk list \
    --query "[?diskState=='Unattached'].{name:name, rg:resourceGroup, sizeGb:diskSizeGb, encryption:encryption.type}" \
    -o json 2>/dev/null || echo "[]")

UNATTACHED_COUNT=$(echo "$UNATTACHED" | jq 'length')

if [[ "$UNATTACHED_COUNT" -gt 0 ]]; then
    warn "${UNATTACHED_COUNT} unattached disk(s) found (review for cost and security):"
    echo "$UNATTACHED" | jq -r '.[] | "        - \(.name) (\(.sizeGb) GB, encryption: \(.encryption // "none"), rg: \(.rg))"'
else
    pass "No unattached disks found"
fi

UNENCRYPTED=$(az disk list \
    --query "[?encryption.type!='EncryptionAtRestWithPlatformKey' && encryption.type!='EncryptionAtRestWithCustomerKey' && encryption.type!='EncryptionAtRestWithPlatformAndCustomerKeys'].{name:name, rg:resourceGroup}" \
    -o json 2>/dev/null || echo "[]")

UNENCRYPTED_COUNT=$(echo "$UNENCRYPTED" | jq 'length')

if [[ "$UNENCRYPTED_COUNT" -gt 0 ]]; then
    fail "${UNENCRYPTED_COUNT} disk(s) without recognized encryption:"
    echo "$UNENCRYPTED" | jq -r '.[] | "        - \(.name) (rg: \(.rg))"'
else
    pass "All managed disks have encryption enabled"
fi

# ==========================================================================
# 6. VMs without managed identity
# ==========================================================================
header "Virtual Machines — Managed Identity"

VMS_NO_IDENTITY=$(az vm list \
    --query "[?identity==null].{name:name, rg:resourceGroup}" \
    -o json 2>/dev/null || echo "[]")

NO_ID_COUNT=$(echo "$VMS_NO_IDENTITY" | jq 'length')

if [[ "$NO_ID_COUNT" -gt 0 ]]; then
    fail "${NO_ID_COUNT} VM(s) without managed identity:"
    echo "$VMS_NO_IDENTITY" | jq -r '.[] | "        - \(.name) (rg: \(.rg))"'
else
    pass "All VMs have managed identity enabled"
fi

# ==========================================================================
# 7. Diagnostic settings on critical resources
# ==========================================================================
header "Diagnostic Settings — Critical Resources"

check_diagnostics() {
    local resource_type="$1"
    local resource_id="$2"
    local resource_name="$3"

    DIAG=$(az monitor diagnostic-settings list \
        --resource "$resource_id" \
        --query "value[0].id" -o tsv 2>/dev/null || echo "")

    if [[ -z "$DIAG" ]]; then
        fail "${resource_type} '${resource_name}': no diagnostic settings configured"
    else
        pass "${resource_type} '${resource_name}': diagnostic settings present"
    fi
}

# Key Vaults
if [[ "$VAULT_COUNT" -gt 0 ]]; then
    echo "$VAULTS" | jq -r '.[] | .name' | while read -r vault_name; do
        VAULT_ID=$(az keyvault show --name "$vault_name" --query id -o tsv 2>/dev/null || echo "")
        if [[ -n "$VAULT_ID" ]]; then
            check_diagnostics "KeyVault" "$VAULT_ID" "$vault_name"
        fi
    done
fi

# SQL Servers
SQL_SERVERS=$(az sql server list --query "[].{name:name, id:id}" -o json 2>/dev/null || echo "[]")
SQL_COUNT=$(echo "$SQL_SERVERS" | jq 'length')

if [[ "$SQL_COUNT" -gt 0 ]]; then
    echo "$SQL_SERVERS" | jq -r '.[] | "\(.id) \(.name)"' | while read -r srv_id srv_name; do
        check_diagnostics "SQLServer" "$srv_id" "$srv_name"
    done
else
    info "No SQL Servers found"
fi

# ==========================================================================
# 8. Azure Policy compliance
# ==========================================================================
header "Azure Policy Compliance"

POLICY_STATES=$(az policy state summarize \
    --query "value[0].results" \
    -o json 2>/dev/null || echo "{}")

if [[ "$POLICY_STATES" != "{}" ]]; then
    NON_COMPLIANT=$(echo "$POLICY_STATES" | jq '.nonCompliantResources // 0')
    COMPLIANT=$(echo "$POLICY_STATES" | jq '.resourceDetails[] | select(.complianceState=="compliant") | .count // 0' 2>/dev/null || echo "0")

    if [[ "$NON_COMPLIANT" -gt 0 ]]; then
        fail "${NON_COMPLIANT} non-compliant resource(s) found"
        info "Run 'az policy state list --filter \"complianceState eq 'NonCompliant'\"' for details"
    else
        pass "All resources compliant with assigned policies"
    fi
else
    info "Could not retrieve policy compliance state"
fi

# ==========================================================================
# 9. Service principal credentials expiring within 30 days
# ==========================================================================
header "Service Principal Credentials — Expiring Soon"

THRESHOLD_DATE=$(date -u -d "+30 days" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
    || date -u -v+30d +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
    || echo "")

if [[ -z "$THRESHOLD_DATE" ]]; then
    warn "Could not compute threshold date — skipping credential expiry check"
else
    SP_LIST=$(az ad sp list --all --query "[].{appId:appId, displayName:displayName}" -o json 2>/dev/null || echo "[]")
    SP_COUNT=$(echo "$SP_LIST" | jq 'length')
    EXPIRING_COUNT=0

    if [[ "$SP_COUNT" -gt 0 ]]; then
        info "Checking ${SP_COUNT} service principals (this may take a moment)..."

        echo "$SP_LIST" | jq -r '.[] | "\(.appId)\t\(.displayName)"' | while IFS=$'\t' read -r app_id display_name; do
            CREDS=$(az ad app credential list --id "$app_id" \
                --query "[?endDateTime<='${THRESHOLD_DATE}'].{keyId:keyId, end:endDateTime}" \
                -o json 2>/dev/null || echo "[]")

            CRED_COUNT=$(echo "$CREDS" | jq 'length')
            if [[ "$CRED_COUNT" -gt 0 ]]; then
                warn "SP '${display_name}' (${app_id}): ${CRED_COUNT} credential(s) expiring within 30 days"
                echo "$CREDS" | jq -r '.[] | "        - keyId=\(.keyId) expires=\(.end)"'
                ((EXPIRING_COUNT++))
            fi
        done

        if [[ "$EXPIRING_COUNT" -eq 0 ]]; then
            pass "No service principal credentials expiring within 30 days"
        fi
    else
        info "No service principals found (or insufficient permissions to list)"
    fi
fi

# ==========================================================================
# Summary
# ==========================================================================
header "Audit Summary"
echo ""
printf "  ${GREEN}Passed${NC}  : %d\n" "$PASSES"
printf "  ${RED}Failed${NC}  : %d\n" "$FAILURES"
printf "  ${YELLOW}Warnings${NC}: %d\n" "$WARNINGS"
echo ""

if [[ "$FAILURES" -gt 0 ]]; then
    printf "${RED}${BOLD}RESULT: %d failure(s) require attention${NC}\n" "$FAILURES"
    exit 1
else
    printf "${GREEN}${BOLD}RESULT: No critical failures detected${NC}\n"
    exit 0
fi
