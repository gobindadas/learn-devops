#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# Azure Functions Deployment Script
# Deploys a Python Azure Function App with Application Insights and managed
# identity. Requires: az CLI, Azure Functions Core Tools (func).
# =============================================================================

# ---------------------------------------------------------------------------
# Configuration — edit these before running
# ---------------------------------------------------------------------------
RESOURCE_GROUP="${RESOURCE_GROUP:-learn-devops-func-rg}"
LOCATION="${LOCATION:-eastus}"
STORAGE_ACCOUNT="${STORAGE_ACCOUNT:-learndevopsfuncsa}"
FUNCTION_APP="${FUNCTION_APP:-learn-devops-func-app}"
APP_INSIGHTS="${APP_INSIGHTS:-learn-devops-func-ai}"
RUNTIME="python"
PYTHON_VERSION="3.11"
OS_TYPE="Linux"
FUNCTIONS_VERSION="4"

# Tags applied to every resource
TAGS="Environment=dev Owner=devops-team Project=learn-devops"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
info()  { printf '\033[0;34m[INFO]\033[0m  %s\n' "$*"; }
ok()    { printf '\033[0;32m[OK]\033[0m    %s\n' "$*"; }
warn()  { printf '\033[0;33m[WARN]\033[0m  %s\n' "$*"; }
error() { printf '\033[0;31m[ERROR]\033[0m %s\n' "$*" >&2; }

cleanup() {
    # Call with:  bash deploy.sh cleanup
    warn "Deleting resource group ${RESOURCE_GROUP} and ALL resources inside it"
    az group delete \
        --name "$RESOURCE_GROUP" \
        --yes \
        --no-wait
    ok "Resource group deletion initiated (--no-wait). Check portal for status."
}

if [[ "${1:-}" == "cleanup" ]]; then
    cleanup
    exit 0
fi

# ---------------------------------------------------------------------------
# Pre-flight checks
# ---------------------------------------------------------------------------
info "Verifying az CLI is logged in"
ACCOUNT=$(az account show --query '{sub:name, id:id}' -o tsv 2>/dev/null) \
    || { error "Not logged in. Run: az login"; exit 1; }
info "Active subscription: ${ACCOUNT}"

if ! command -v func &>/dev/null; then
    warn "Azure Functions Core Tools (func) not found — deploy step will be skipped"
    SKIP_DEPLOY=true
else
    SKIP_DEPLOY=false
fi

# ---------------------------------------------------------------------------
# 1. Resource Group
# ---------------------------------------------------------------------------
info "Creating resource group: ${RESOURCE_GROUP}"
az group create \
    --name "$RESOURCE_GROUP" \
    --location "$LOCATION" \
    --tags $TAGS \
    --output none
ok "Resource group ready"

# ---------------------------------------------------------------------------
# 2. Storage Account (required backing store for Functions)
# ---------------------------------------------------------------------------
info "Creating storage account: ${STORAGE_ACCOUNT}"
az storage account create \
    --name "$STORAGE_ACCOUNT" \
    --resource-group "$RESOURCE_GROUP" \
    --location "$LOCATION" \
    --sku Standard_LRS \
    --kind StorageV2 \
    --min-tls-version TLS1_2 \
    --allow-blob-public-access false \
    --tags $TAGS \
    --output none
ok "Storage account ready"

# ---------------------------------------------------------------------------
# 3. Application Insights (monitoring / telemetry)
# ---------------------------------------------------------------------------
info "Creating Application Insights: ${APP_INSIGHTS}"
az monitor app-insights component create \
    --app "$APP_INSIGHTS" \
    --resource-group "$RESOURCE_GROUP" \
    --location "$LOCATION" \
    --kind web \
    --application-type web \
    --tags $TAGS \
    --output none

APP_INSIGHTS_KEY=$(az monitor app-insights component show \
    --app "$APP_INSIGHTS" \
    --resource-group "$RESOURCE_GROUP" \
    --query instrumentationKey -o tsv)

APP_INSIGHTS_CONN=$(az monitor app-insights component show \
    --app "$APP_INSIGHTS" \
    --resource-group "$RESOURCE_GROUP" \
    --query connectionString -o tsv)

ok "Application Insights ready (key: ${APP_INSIGHTS_KEY:0:8}...)"

# ---------------------------------------------------------------------------
# 4. Function App (Consumption plan, Python on Linux)
# ---------------------------------------------------------------------------
info "Creating function app: ${FUNCTION_APP}"
az functionapp create \
    --name "$FUNCTION_APP" \
    --resource-group "$RESOURCE_GROUP" \
    --storage-account "$STORAGE_ACCOUNT" \
    --consumption-plan-location "$LOCATION" \
    --runtime "$RUNTIME" \
    --runtime-version "$PYTHON_VERSION" \
    --os-type "$OS_TYPE" \
    --functions-version "$FUNCTIONS_VERSION" \
    --app-insights "$APP_INSIGHTS" \
    --app-insights-key "$APP_INSIGHTS_KEY" \
    --tags $TAGS \
    --output none
ok "Function app created"

# Wait until the app is in a running state
info "Waiting for function app to become available..."
for i in $(seq 1 30); do
    STATE=$(az functionapp show \
        --name "$FUNCTION_APP" \
        --resource-group "$RESOURCE_GROUP" \
        --query state -o tsv 2>/dev/null || echo "NotFound")
    if [[ "$STATE" == "Running" ]]; then
        break
    fi
    sleep 5
done

if [[ "$STATE" != "Running" ]]; then
    error "Function app did not reach Running state (current: ${STATE})"
    exit 1
fi
ok "Function app is running"

# ---------------------------------------------------------------------------
# 5. Configure App Settings
# ---------------------------------------------------------------------------
info "Applying custom app settings"
az functionapp config appsettings set \
    --name "$FUNCTION_APP" \
    --resource-group "$RESOURCE_GROUP" \
    --settings \
        "APPLICATIONINSIGHTS_CONNECTION_STRING=${APP_INSIGHTS_CONN}" \
        "CUSTOM_SETTING=my-value" \
        "LOG_LEVEL=INFO" \
    --output none
ok "App settings applied"

# ---------------------------------------------------------------------------
# 6. Enable System-Assigned Managed Identity
# ---------------------------------------------------------------------------
info "Enabling system-assigned managed identity"
PRINCIPAL_ID=$(az functionapp identity assign \
    --name "$FUNCTION_APP" \
    --resource-group "$RESOURCE_GROUP" \
    --query principalId -o tsv)
ok "Managed identity enabled (principal: ${PRINCIPAL_ID:0:8}...)"

# ---------------------------------------------------------------------------
# 7. Grant RBAC — Storage Blob Data Contributor on the storage account
# ---------------------------------------------------------------------------
info "Assigning Storage Blob Data Contributor role to managed identity"
STORAGE_ID=$(az storage account show \
    --name "$STORAGE_ACCOUNT" \
    --resource-group "$RESOURCE_GROUP" \
    --query id -o tsv)

# Brief pause for AAD replication before role assignment
sleep 10

az role assignment create \
    --assignee-object-id "$PRINCIPAL_ID" \
    --assignee-principal-type ServicePrincipal \
    --role "Storage Blob Data Contributor" \
    --scope "$STORAGE_ID" \
    --output none
ok "RBAC role assigned"

# ---------------------------------------------------------------------------
# 8. Deploy Code (requires Azure Functions Core Tools)
# ---------------------------------------------------------------------------
if [[ "$SKIP_DEPLOY" == "true" ]]; then
    warn "Skipping deploy — install Azure Functions Core Tools:"
    warn "  npm install -g azure-functions-core-tools@4 --unsafe-perm true"
else
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    info "Publishing function app from ${SCRIPT_DIR}"
    (cd "$SCRIPT_DIR" && func azure functionapp publish "$FUNCTION_APP" --python)
    ok "Code deployed"
fi

# ---------------------------------------------------------------------------
# 9. Output Function URL
# ---------------------------------------------------------------------------
info "Retrieving function app hostname"
HOSTNAME=$(az functionapp show \
    --name "$FUNCTION_APP" \
    --resource-group "$RESOURCE_GROUP" \
    --query defaultHostName -o tsv)

echo ""
ok "Deployment complete!"
echo "  Function App URL : https://${HOSTNAME}"
echo "  Resource Group   : ${RESOURCE_GROUP}"
echo "  Storage Account  : ${STORAGE_ACCOUNT}"
echo "  App Insights     : ${APP_INSIGHTS}"
echo ""
info "To tear down all resources:  bash $0 cleanup"
