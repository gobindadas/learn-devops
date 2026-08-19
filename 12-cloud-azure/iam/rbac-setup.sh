#!/usr/bin/env bash
# =============================================================================
# Azure RBAC & Identity Management Reference
# =============================================================================
#
# TERMINOLOGY UPDATE (Important):
#   In 2023, Microsoft renamed "Azure Active Directory (Azure AD)" to
#   "Microsoft Entra ID." The product is the same — the name changed to
#   unify Microsoft's identity portfolio under the "Entra" brand.
#
#   Old name               ->  New name
#   ─────────────────────────────────────────────────────
#   Azure AD               ->  Microsoft Entra ID
#   Azure AD tenant        ->  Microsoft Entra tenant
#   Azure AD B2C           ->  Microsoft Entra External ID
#   Azure AD Domain Svcs   ->  Microsoft Entra Domain Services
#
#   The az CLI still uses "az ad" subcommands — the tooling hasn't been
#   renamed. Documentation may use either term. This script uses both
#   interchangeably; they refer to the same service.
#
# AZURE RBAC MODEL:
#   Azure RBAC (Role-Based Access Control) controls WHO can do WHAT on
#   WHICH resources. It is built on three concepts:
#
#   1. Security Principal  — WHO (user, group, service principal, managed identity)
#   2. Role Definition     — WHAT (collection of permissions like read, write, delete)
#   3. Scope               — WHERE (management group, subscription, resource group, resource)
#
#   A "role assignment" binds all three: it grants a security principal a
#   role at a specific scope. Permissions are additive — there is no "deny"
#   assignment in standard RBAC (Azure has a separate deny-assignments feature
#   for Blueprints).
#
#   Scope hierarchy (permissions inherit downward):
#
#     Management Group
#       └── Subscription
#             └── Resource Group
#                   └── Resource
#
# =============================================================================
set -euo pipefail

SUBSCRIPTION_ID="00000000-0000-0000-0000-000000000000"
RESOURCE_GROUP="rg-learn-devops"
LOCATION="eastus"

# =============================================================================
# 1. BUILT-IN ROLES
# =============================================================================
# Azure ships ~120+ built-in roles. You should use built-in roles whenever
# possible — custom roles add operational overhead.
#
# BROAD ROLES (apply across all resource types):
# ─────────────────────────────────────────────────────────────────────────────
# Role                        Description
# ─────────────────────────────────────────────────────────────────────────────
# Owner                       Full access to all resources AND can delegate
#                              access to others. Use sparingly.
# Contributor                 Full access to all resources but CANNOT manage
#                              role assignments. The default "admin without
#                              IAM powers" role.
# Reader                      View all resources but cannot modify anything.
# User Access Administrator   No resource access but CAN manage role
#                              assignments. Pair with Reader for IAM admins.
#
# SERVICE-SPECIFIC ROLES (principle of least privilege):
# ─────────────────────────────────────────────────────────────────────────────
# AKS Cluster Admin Role            Full admin access to AKS cluster
# AKS Cluster User Role             List cluster user credentials (kubectl)
# Azure Kubernetes Service RBAC
#   Admin/Writer/Reader              Kubernetes-level RBAC through Azure
# Storage Blob Data Contributor     Read, write, delete blob containers/data
# Storage Blob Data Reader          Read-only access to blob data
# Storage Queue Data Contributor    Read, write, delete queue messages
# Key Vault Secrets Officer         Full CRUD on Key Vault secrets
# Key Vault Secrets User            Read-only access to Key Vault secrets
# Key Vault Crypto Officer          Full CRUD on Key Vault keys
# Key Vault Certificates Officer    Full CRUD on Key Vault certificates
# SQL DB Contributor                Manage SQL databases (not access data)
# Monitoring Contributor            Read monitoring data AND manage settings
# Monitoring Reader                 Read-only monitoring data
# Log Analytics Contributor         Read/write Log Analytics workspaces
# Network Contributor               Manage networking resources
# Virtual Machine Contributor       Manage VMs (not VNets or storage they use)
# Managed Identity Operator         Read and assign user-assigned identities
# Managed Identity Contributor      Create/delete user-assigned identities
#
# DATA PLANE vs CONTROL PLANE:
#   "Storage Blob Data Contributor" grants access to the blob DATA.
#   "Storage Account Contributor" grants control-plane access (create/delete
#   storage accounts) but NOT data access. This is a common gotcha.

# List all built-in roles
# az role definition list --output table

# Show details of a specific role (see its permissions)
# az role definition list --name "Contributor" --output json

# List only custom roles in your subscription
# az role definition list --custom-role-only true --output table

# =============================================================================
# 2. CUSTOM ROLE DEFINITIONS
# =============================================================================
# Create a custom role when no built-in role matches your needs. Custom roles
# are defined as JSON with Actions (control plane) and DataActions (data plane).
#
# Permissions use a provider/resource/action format:
#   Microsoft.Compute/virtualMachines/start/action
#   Microsoft.Storage/storageAccounts/blobServices/containers/blobs/read
#
# Use wildcards carefully:
#   Microsoft.Compute/virtualMachines/*       — all VM actions
#   Microsoft.Compute/*/read                  — read all compute resources
#
# NotActions/NotDataActions SUBTRACT from Actions/DataActions (they are
# exclusions, not deny rules — if another role grants the permission, the
# principal still has it).

cat > /dev/null <<'CUSTOM_ROLE_JSON'
{
  "Name": "DevOps VM Operator",
  "IsCustom": true,
  "Description": "Can start, stop, restart, and read VMs but not create or delete them.",
  "Actions": [
    "Microsoft.Compute/virtualMachines/start/action",
    "Microsoft.Compute/virtualMachines/powerOff/action",
    "Microsoft.Compute/virtualMachines/restart/action",
    "Microsoft.Compute/virtualMachines/deallocate/action",
    "Microsoft.Compute/virtualMachines/read",
    "Microsoft.Compute/virtualMachines/instanceView/read",
    "Microsoft.Network/networkInterfaces/read",
    "Microsoft.Network/publicIPAddresses/read",
    "Microsoft.Resources/subscriptions/resourceGroups/read"
  ],
  "NotActions": [],
  "DataActions": [],
  "NotDataActions": [],
  "AssignableScopes": [
    "/subscriptions/00000000-0000-0000-0000-000000000000"
  ]
}
CUSTOM_ROLE_JSON

# Create the custom role from a JSON file
# az role definition create --role-definition @custom-role-vm-operator.json

# Update an existing custom role (change the JSON, then update)
# az role definition update --role-definition @custom-role-vm-operator.json

# Delete a custom role (must remove all assignments first)
# az role definition delete --name "DevOps VM Operator"

# =============================================================================
# 3. ROLE ASSIGNMENTS AT DIFFERENT SCOPES
# =============================================================================
# A role assignment = WHO + WHAT + WHERE
#
# Scope examples:
#   Management group:  /providers/Microsoft.Management/managementGroups/{mgId}
#   Subscription:      /subscriptions/{subId}
#   Resource group:    /subscriptions/{subId}/resourceGroups/{rgName}
#   Resource:          /subscriptions/{subId}/resourceGroups/{rgName}/providers/{provider}/{type}/{name}
#
# Assignments at a higher scope inherit to all child scopes. A Contributor
# role at the subscription level means Contributor on EVERY resource group
# and resource in that subscription.
#
# Best practice: assign at the narrowest scope possible.

USER_OBJECT_ID="aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
GROUP_OBJECT_ID="11111111-2222-3333-4444-555555555555"
SP_OBJECT_ID="ffffffff-aaaa-bbbb-cccc-dddddddddddd"

# --- Assign at subscription scope ---
# az role assignment create \
#   --assignee "$USER_OBJECT_ID" \
#   --role "Reader" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID"

# --- Assign at resource group scope ---
# az role assignment create \
#   --assignee "$GROUP_OBJECT_ID" \
#   --role "Contributor" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"

# --- Assign at resource scope (a specific storage account) ---
# az role assignment create \
#   --assignee "$SP_OBJECT_ID" \
#   --role "Storage Blob Data Contributor" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.Storage/storageAccounts/mystorageacct"

# --- Assign at management group scope ---
# az role assignment create \
#   --assignee "$USER_OBJECT_ID" \
#   --role "Reader" \
#   --scope "/providers/Microsoft.Management/managementGroups/my-mg-id"

# List all role assignments for a user
# az role assignment list --assignee "$USER_OBJECT_ID" --output table

# List all role assignments in a resource group
# az role assignment list --resource-group "$RESOURCE_GROUP" --output table

# Remove a role assignment
# az role assignment delete \
#   --assignee "$USER_OBJECT_ID" \
#   --role "Reader" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID"

# =============================================================================
# 4. SERVICE PRINCIPALS
# =============================================================================
# A service principal is an identity for an application, service, or automation
# tool. Think of it as a "robot user account."
#
# When to use service principals:
#   - CI/CD pipelines (GitHub Actions, Jenkins, GitLab CI) that deploy to Azure
#   - External applications that need Azure API access
#   - On-premises tools that manage Azure resources
#   - Cross-tenant access scenarios
#
# Service principals are created from an App Registration in Entra ID. The
# app registration is the global definition; the service principal is the
# local instance in your tenant.
#
# IMPORTANT: Service principals require you to manage credentials (passwords
# or certificates). These credentials can expire, leak, or be compromised.
# Prefer managed identities (section 5) whenever the workload runs IN Azure.

# --- Create a service principal with a password (client secret) ---
# The output includes appId, password, and tenant — save these securely!
# az ad sp create-for-rbac \
#   --name "sp-cicd-pipeline" \
#   --role "Contributor" \
#   --scopes "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"

# --- Create with a specific expiration (default is 1 year) ---
# az ad sp create-for-rbac \
#   --name "sp-cicd-pipeline" \
#   --role "Contributor" \
#   --scopes "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
#   --years 2

# --- Create a service principal with a certificate (more secure) ---
# Certificates avoid the risk of password leaks in logs or config files
# az ad sp create-for-rbac \
#   --name "sp-cert-auth" \
#   --cert @/path/to/cert.pem \
#   --role "Reader" \
#   --scopes "/subscriptions/$SUBSCRIPTION_ID"

# --- Create a self-signed certificate automatically ---
# az ad sp create-for-rbac \
#   --name "sp-self-signed" \
#   --create-cert \
#   --role "Reader" \
#   --scopes "/subscriptions/$SUBSCRIPTION_ID"

# --- List all service principals you own ---
# az ad sp list --show-mine --output table

# --- Get details of a specific service principal ---
# az ad sp show --id "sp-cicd-pipeline"

# --- Reset credentials (rotate the password) ---
# az ad sp credential reset --id "sp-cicd-pipeline"

# --- Reset with a certificate ---
# az ad sp credential reset --id "sp-cicd-pipeline" --cert @/path/to/new-cert.pem

# --- List credentials and their expiry dates ---
# az ad sp credential list --id "sp-cicd-pipeline" --output table

# --- Delete a credential by key ID (rotate without downtime) ---
# az ad sp credential delete --id "sp-cicd-pipeline" --key-id "key-guid-here"

# --- Assign additional roles to an existing service principal ---
# az role assignment create \
#   --assignee "sp-cicd-pipeline-app-id" \
#   --role "AcrPush" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.ContainerRegistry/registries/myacr"

# --- Login as a service principal (for CI/CD) ---
# az login --service-principal \
#   --username "APP_ID" \
#   --password "CLIENT_SECRET" \
#   --tenant "TENANT_ID"

# --- Login with certificate ---
# az login --service-principal \
#   --username "APP_ID" \
#   --password /path/to/cert.pem \
#   --tenant "TENANT_ID"

# --- Delete a service principal ---
# az ad sp delete --id "sp-cicd-pipeline"

# =============================================================================
# 5. MANAGED IDENTITIES
# =============================================================================
# Managed identities eliminate credential management entirely. Azure
# automatically provisions and rotates the identity's credentials — you
# never see a password, certificate, or secret.
#
# There are TWO types:
#
# SYSTEM-ASSIGNED:
#   - Created as part of an Azure resource (VM, App Service, AKS, etc.)
#   - Lifecycle tied to the resource — delete the VM, the identity is deleted
#   - One identity per resource, one resource per identity (1:1)
#   - Best for: single-resource workloads, simple scenarios
#
# USER-ASSIGNED:
#   - Created as a standalone Azure resource
#   - Independent lifecycle — survives resource deletion
#   - Can be shared across multiple resources (many:many)
#   - Best for: workloads that span multiple resources, blue-green deployments,
#     or when you need to pre-configure permissions before creating the resource

# --- System-assigned: Enable on a VM ---
# az vm identity assign \
#   --name "my-vm" \
#   --resource-group "$RESOURCE_GROUP"

# --- System-assigned: Enable on App Service ---
# az webapp identity assign \
#   --name "my-webapp" \
#   --resource-group "$RESOURCE_GROUP"

# --- System-assigned: Enable on an Azure Function ---
# az functionapp identity assign \
#   --name "my-function-app" \
#   --resource-group "$RESOURCE_GROUP"

# --- System-assigned: Enable on AKS ---
# When creating AKS with --enable-managed-identity, the cluster gets a
# system-assigned identity for managing infrastructure (load balancers, disks).
# For workload-level identity, use Workload Identity (see below).
# az aks create \
#   --name "my-aks" \
#   --resource-group "$RESOURCE_GROUP" \
#   --enable-managed-identity

# --- Grant a system-assigned identity access to a resource ---
# First, get the principal ID of the system-assigned identity
# PRINCIPAL_ID=$(az vm identity show \
#   --name "my-vm" \
#   --resource-group "$RESOURCE_GROUP" \
#   --query "principalId" -o tsv)
#
# az role assignment create \
#   --assignee "$PRINCIPAL_ID" \
#   --role "Storage Blob Data Reader" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.Storage/storageAccounts/mystorageacct"

# --- User-assigned: Create a managed identity ---
# az identity create \
#   --name "id-shared-workload" \
#   --resource-group "$RESOURCE_GROUP" \
#   --location "$LOCATION"

# --- Get the resource ID and client ID (you'll need both) ---
# IDENTITY_RESOURCE_ID=$(az identity show \
#   --name "id-shared-workload" \
#   --resource-group "$RESOURCE_GROUP" \
#   --query "id" -o tsv)
#
# IDENTITY_CLIENT_ID=$(az identity show \
#   --name "id-shared-workload" \
#   --resource-group "$RESOURCE_GROUP" \
#   --query "clientId" -o tsv)

# --- Assign the user-assigned identity to a VM ---
# az vm identity assign \
#   --name "my-vm" \
#   --resource-group "$RESOURCE_GROUP" \
#   --identities "$IDENTITY_RESOURCE_ID"

# --- Assign to App Service ---
# az webapp identity assign \
#   --name "my-webapp" \
#   --resource-group "$RESOURCE_GROUP" \
#   --identities "$IDENTITY_RESOURCE_ID"

# --- Assign to multiple VMs (shared identity) ---
# for vm in vm-web-01 vm-web-02 vm-web-03; do
#   az vm identity assign \
#     --name "$vm" \
#     --resource-group "$RESOURCE_GROUP" \
#     --identities "$IDENTITY_RESOURCE_ID"
# done

# --- Grant the user-assigned identity access to resources ---
# IDENTITY_PRINCIPAL_ID=$(az identity show \
#   --name "id-shared-workload" \
#   --resource-group "$RESOURCE_GROUP" \
#   --query "principalId" -o tsv)
#
# az role assignment create \
#   --assignee "$IDENTITY_PRINCIPAL_ID" \
#   --role "Key Vault Secrets User" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.KeyVault/vaults/my-keyvault"

# --- AKS Workload Identity (for pods to authenticate as managed identities) ---
# Workload Identity replaces the older AAD Pod Identity. It uses Kubernetes
# service accounts federated with Entra ID managed identities.
#
# 1. Enable workload identity on AKS:
# az aks update \
#   --name "my-aks" \
#   --resource-group "$RESOURCE_GROUP" \
#   --enable-oidc-issuer \
#   --enable-workload-identity
#
# 2. Get the OIDC issuer URL:
# AKS_OIDC_ISSUER=$(az aks show \
#   --name "my-aks" \
#   --resource-group "$RESOURCE_GROUP" \
#   --query "oidcIssuerProfile.issuerUrl" -o tsv)
#
# 3. Create federated credential linking the K8s service account to the MI:
# az identity federated-credential create \
#   --name "fc-my-app" \
#   --identity-name "id-shared-workload" \
#   --resource-group "$RESOURCE_GROUP" \
#   --issuer "$AKS_OIDC_ISSUER" \
#   --subject "system:serviceaccount:my-namespace:my-service-account" \
#   --audience "api://AzureADTokenExchange"

# =============================================================================
# 6. IDENTITY COMPARISON TABLE
# =============================================================================
#
# ┌─────────────────────┬──────────────────────┬──────────────────────┬──────────────────────┐
# │                     │ Service Principal     │ System-Assigned MI   │ User-Assigned MI     │
# ├─────────────────────┼──────────────────────┼──────────────────────┼──────────────────────┤
# │ Lifecycle           │ Independent — you     │ Tied to the parent   │ Independent — you    │
# │                     │ create and delete it  │ resource (auto-      │ create and delete it │
# │                     │ manually              │ deleted with it)     │ manually             │
# ├─────────────────────┼──────────────────────┼──────────────────────┼──────────────────────┤
# │ Credentials         │ YOU manage: passwords │ Azure manages:       │ Azure manages:       │
# │                     │ or certs that expire  │ no secrets exposed   │ no secrets exposed   │
# │                     │ and can leak          │ to you               │ to you               │
# ├─────────────────────┼──────────────────────┼──────────────────────┼──────────────────────┤
# │ Sharing             │ Can be used from      │ 1:1 with its         │ Can be assigned to   │
# │                     │ anywhere (on-prem,    │ resource only        │ multiple Azure       │
# │                     │ other clouds, CI/CD)  │                      │ resources            │
# ├─────────────────────┼──────────────────────┼──────────────────────┼──────────────────────┤
# │ Pre-configuration   │ Yes — create and      │ No — can only set    │ Yes — create, assign │
# │                     │ configure permissions │ up permissions after │ roles, then attach   │
# │                     │ before the workload   │ the resource exists  │ to resources later   │
# │                     │ exists                │                      │                      │
# ├─────────────────────┼──────────────────────┼──────────────────────┼──────────────────────┤
# │ Use cases           │ CI/CD from GitHub/    │ Single VM or App     │ Multi-instance       │
# │                     │ GitLab, on-prem       │ Service that needs   │ workloads, shared    │
# │                     │ tools, cross-tenant   │ to call other Azure  │ identity across VMs, │
# │                     │ access, non-Azure     │ services             │ blue-green deploys   │
# │                     │ workloads             │                      │                      │
# ├─────────────────────┼──────────────────────┼──────────────────────┼──────────────────────┤
# │ Security risk       │ Higher — credentials  │ Lowest — no          │ Low — no credentials │
# │                     │ can be stolen or leak │ credentials to steal │ but shared across    │
# │                     │ in logs/env vars      │                      │ resources (wider     │
# │                     │                       │                      │ blast radius)        │
# └─────────────────────┴──────────────────────┴──────────────────────┴──────────────────────┘
#
# DECISION GUIDE:
#   Workload runs IN Azure, single resource?    -> System-assigned MI
#   Workload runs IN Azure, multiple resources? -> User-assigned MI
#   Workload runs OUTSIDE Azure?                -> Service Principal
#   Need cross-tenant access?                   -> Service Principal
#   CI/CD from GitHub Actions?                  -> Workload Identity Federation
#                                                  (federated credential on a
#                                                  user-assigned MI — no secrets)

# =============================================================================
# 7. APP REGISTRATIONS (for external applications)
# =============================================================================
# An App Registration defines your application's identity in Entra ID. It
# configures how users/services authenticate and what APIs the app can call.
#
# Terminology:
#   App Registration    — The global definition of the app (like a class)
#   Service Principal   — The local instance in a tenant (like an object)
#   Enterprise App      — The portal view of the service principal
#
# When you create an app registration, a service principal is automatically
# created in the same tenant. Other tenants get their own service principal
# when they consent to use your app.

# --- Create an app registration ---
# az ad app create \
#   --display-name "my-devops-dashboard" \
#   --sign-in-audience "AzureADMyOrg"
#
# sign-in-audience options:
#   AzureADMyOrg                — single tenant (your org only)
#   AzureADMultipleOrgs         — any Azure AD tenant
#   AzureADandPersonalMicrosoftAccount — any Azure AD + personal accounts
#   PersonalMicrosoftAccount    — personal accounts only

# --- Get the App (client) ID ---
# APP_ID=$(az ad app list \
#   --display-name "my-devops-dashboard" \
#   --query "[0].appId" -o tsv)

# --- Add redirect URIs (for OAuth flows) ---
# az ad app update \
#   --id "$APP_ID" \
#   --web-redirect-uris "https://myapp.example.com/auth/callback" "http://localhost:3000/auth/callback"

# --- Add API permissions ---
# Common Microsoft Graph permissions:
#   00000003-0000-0000-c000-000000000000 = Microsoft Graph
# az ad app permission add \
#   --id "$APP_ID" \
#   --api "00000003-0000-0000-c000-000000000000" \
#   --api-permissions "e1fe6dd8-ba31-4d61-89e7-88639da4683d=Scope"
#   # User.Read (delegated permission)

# --- Grant admin consent (for tenant-wide permissions) ---
# az ad app permission admin-consent --id "$APP_ID"

# --- Create a client secret (credential for the app) ---
# az ad app credential reset \
#   --id "$APP_ID" \
#   --display-name "prod-secret" \
#   --years 1

# --- List current credentials and their expiry ---
# az ad app credential list --id "$APP_ID" --output table

# --- Delete the app registration (also deletes the service principal) ---
# az ad app delete --id "$APP_ID"

# =============================================================================
# 8. CONDITIONAL ACCESS (Overview)
# =============================================================================
# Conditional Access policies are the "if/then" rules of Entra ID security.
# They evaluate signals (who, where, what device, what app) and enforce
# controls (allow, block, require MFA, require compliant device).
#
# Conditional Access is configured in the Azure Portal or via Microsoft Graph
# API — there are no az CLI commands for it. It requires Entra ID P1 or P2.
#
# COMMON POLICIES:
#
# 1. Require MFA for all users:
#    Signal:  All users, all cloud apps
#    Control: Require multi-factor authentication
#    Why:     Blocks 99.9% of account compromise attacks
#
# 2. Block legacy authentication:
#    Signal:  All users, all cloud apps, client apps = "Other clients"
#    Control: Block access
#    Why:     Legacy protocols (IMAP, SMTP, POP3) don't support MFA
#
# 3. Require managed devices for sensitive apps:
#    Signal:  All users, selected apps (Azure portal, Azure CLI, etc.)
#    Control: Require device to be marked as compliant (via Intune)
#    Why:     Prevents access from unmanaged personal devices
#
# 4. Block access by location:
#    Signal:  All users, all apps, exclude trusted named locations
#    Control: Block access
#    Why:     Geo-fencing to block login attempts from unexpected countries
#
# 5. Require MFA for risky sign-ins:
#    Signal:  All users, sign-in risk = Medium or High (Identity Protection)
#    Control: Require MFA + require password change
#    Why:     Responds dynamically to anomalous login patterns
#
# 6. Session controls:
#    Control: Sign-in frequency (re-auth every N hours), persistent browser
#             session, app-enforced restrictions
#    Why:     Limits how long a stolen session token remains valid
#
# BEST PRACTICES:
#   - Always exclude at least one break-glass (emergency access) account
#   - Test policies in "Report-only" mode before enforcing
#   - Use named locations to define trusted IP ranges (office, VPN)
#   - Combine with Identity Protection for risk-based policies
#   - Don't apply both "Block" and "Grant" — the policy evaluator may
#     behave unexpectedly when multiple policies conflict

# =============================================================================
# 9. PRIVILEGED IDENTITY MANAGEMENT (PIM)
# =============================================================================
# PIM provides just-in-time (JIT) privileged access to reduce the attack
# surface of standing admin permissions. It requires Entra ID P2 licensing.
#
# Without PIM: A user is permanently assigned the Owner role. If their
# account is compromised, the attacker has full access 24/7.
#
# With PIM: A user is "eligible" for the Owner role but doesn't have it
# active. They must explicitly activate it, optionally with:
#   - MFA verification
#   - Justification (reason for needing access)
#   - Approval from a designated approver
#   - Time limit (e.g., 4 hours max)
#
# KEY CONCEPTS:
#
# Eligible vs Active:
#   - Eligible:  The user CAN activate the role but doesn't have it now.
#                Zero standing access. Must go through an activation workflow.
#   - Active:    The user HAS the role right now (either permanent or
#                time-limited via PIM activation).
#
# PIM Activation Workflow:
#   1. User requests activation in the portal (or via Graph API)
#   2. User provides justification and/or completes MFA
#   3. If approval is required, the request goes to designated approvers
#   4. Once approved, the role is activated for a limited time window
#   5. After the time window expires, the role is automatically deactivated
#   6. All activations are logged in the audit trail
#
# PIM Settings (configurable per role):
#   - Maximum activation duration (e.g., 8 hours)
#   - Require MFA on activation
#   - Require justification
#   - Require approval (and who can approve)
#   - Require ticket number (integration with ITSM)
#   - Send notification on activation
#   - Allow permanent eligible assignment (or force expiry)
#   - Allow permanent active assignment (avoid this)
#
# ACCESS REVIEWS:
#   PIM integrates with Access Reviews to periodically verify that
#   role assignments are still needed. Reviewers (managers, resource
#   owners, or self-review) approve or deny continued access.
#   Unreviewed assignments can be auto-removed.
#
# PIM FOR GROUPS:
#   Instead of managing PIM for individual Azure roles, you can put
#   the roles on a group and use PIM to control group membership.
#   This simplifies management when users need multiple roles activated
#   together (e.g., "Incident Responder" group with Network Contributor +
#   VM Contributor + Log Analytics Reader).
#
# CLI NOTES:
#   PIM does not have az CLI support. Management is done through:
#   - Azure Portal (portal.azure.com > Entra ID > PIM)
#   - Microsoft Graph API (programmatic activation and management)
#   - PowerShell (Az.Resources module, limited support)
#
#   To activate a PIM role via Graph API (for automation):
#   POST https://graph.microsoft.com/v1.0/roleManagement/directory/roleAssignmentScheduleRequests
#   {
#     "action": "selfActivate",
#     "principalId": "<user-object-id>",
#     "roleDefinitionId": "<role-definition-id>",
#     "directoryScopeId": "/",
#     "justification": "Deploying hotfix to production",
#     "scheduleInfo": {
#       "startDateTime": "2026-08-19T10:00:00Z",
#       "expiration": {
#         "type": "afterDuration",
#         "duration": "PT4H"
#       }
#     }
#   }

echo "Azure RBAC reference script loaded. All commands are commented out for safety."
echo "Review each section and uncomment commands as needed."
