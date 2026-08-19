#!/usr/bin/env bash
# =============================================================================
# Azure CLI (az) Essentials — Comprehensive Reference
# =============================================================================
# A hands-on reference for DevOps engineers learning Azure.
# All commands are COMMENTED OUT for safety — uncomment what you need.
#
# Prerequisites:
#   - Install: https://learn.microsoft.com/en-us/cli/azure/install-azure-cli
#   - Verify:  az version
#
# Tip: Use --output (-o) to control output format:
#   table  — human-readable (great for interactive use)
#   json   — machine-readable (default)
#   tsv    — tab-separated (great for piping to cut/awk)
#   yaml   — YAML format
#   jsonc  — colorized JSON
#
# Tip: Use --query with JMESPath to filter output:
#   az vm list --query "[].{Name:name, RG:resourceGroup}" -o table
# =============================================================================
set -euo pipefail

# Common variables used throughout — change these to match your environment
LOCATION="eastus"
RG="myapp-rg"
SUBSCRIPTION_ID="00000000-0000-0000-0000-000000000000"
TAGS="Environment=dev Team=platform Project=learn-devops"

# =============================================================================
# 1. LOGIN AND ACCOUNT MANAGEMENT
# =============================================================================
# Azure supports multiple authentication methods. Interactive login opens a
# browser; service principal login is used in CI/CD pipelines.

# Interactive login (opens browser)
# az login

# Login to a specific tenant (useful when you have access to multiple tenants)
# az login --tenant "mycompany.onmicrosoft.com"

# Service principal login — used in CI/CD (store credentials in pipeline secrets)
# az login --service-principal \
#   --username "$APP_ID" \
#   --password "$CLIENT_SECRET" \
#   --tenant "$TENANT_ID"

# Service principal login with certificate (more secure than client secret)
# az login --service-principal \
#   --username "$APP_ID" \
#   --password /path/to/cert.pem \
#   --tenant "$TENANT_ID"

# Managed identity login — use inside Azure VMs, AKS pods, Functions, etc.
# az login --identity

# User-assigned managed identity login
# az login --identity --username "$MANAGED_IDENTITY_CLIENT_ID"

# List all subscriptions you have access to
# az account list -o table

# Show current active subscription
# az account show -o table

# Set active subscription (all subsequent commands use this)
# az account set --subscription "$SUBSCRIPTION_ID"
# az account set --subscription "My Subscription Name"

# List available tenants
# az account tenant list -o table

# Get an access token (useful for calling Azure REST APIs directly)
# az account get-access-token --resource https://management.azure.com

# Clear all cached login credentials
# az logout

# =============================================================================
# 2. RESOURCE GROUPS
# =============================================================================
# Resource Groups are the fundamental unit of organization in Azure. Every
# resource belongs to exactly one RG. Deleting an RG deletes everything in it.
# Think of them like Kubernetes namespaces but for all Azure resources.

# Create a resource group
# az group create --name "$RG" --location "$LOCATION" --tags $TAGS

# List all resource groups
# az group list -o table

# List resource groups with a specific tag
# az group list --query "[?tags.Environment=='dev']" -o table

# Show details of a specific resource group
# az group show --name "$RG"

# Update tags on a resource group (merge with existing)
# az group update --name "$RG" --tags $TAGS CostCenter=12345

# Replace all tags on a resource group (overwrites existing)
# az tag create --resource-id "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG" \
#   --tags Environment=staging Team=platform

# Export resource group as ARM template (for infrastructure-as-code migration)
# az group export --name "$RG" > "${RG}-template.json"

# Add a delete lock to prevent accidental deletion
# az lock create --name "no-delete" \
#   --lock-type CanNotDelete \
#   --resource-group "$RG" \
#   --notes "Protected environment — remove lock before deleting"

# Add a read-only lock (prevents modifications too)
# az lock create --name "read-only" \
#   --lock-type ReadOnly \
#   --resource-group "$RG"

# List locks on a resource group
# az lock list --resource-group "$RG" -o table

# Delete a lock (required before you can delete a locked RG)
# az lock delete --name "no-delete" --resource-group "$RG"

# Delete a resource group and everything in it (DESTRUCTIVE — no undo)
# az group delete --name "$RG" --yes --no-wait

# List all resources in a resource group
# az resource list --resource-group "$RG" -o table

# Move resources between resource groups
# az resource move \
#   --destination-group "other-rg" \
#   --ids "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG/providers/Microsoft.Compute/virtualMachines/myvm"

# =============================================================================
# 3. AZURE AD / MICROSOFT ENTRA ID
# =============================================================================
# Microsoft Entra ID (formerly Azure Active Directory / Azure AD) is the
# identity and access management service. It manages users, groups, service
# principals, and app registrations.
#
# Key concepts:
#   - User: A person with a login
#   - Group: A collection of users (like K8s RBAC groups)
#   - Service Principal: An identity for applications/services (like K8s ServiceAccount)
#   - App Registration: The "template" for a service principal
#   - Managed Identity: Azure-managed service principal (no credential rotation needed)

# --- Users ---

# List all users
# az ad user list -o table

# Show a specific user
# az ad user show --id "user@company.com"

# Create a user
# az ad user create \
#   --display-name "Jane Doe" \
#   --user-principal-name "jane@company.onmicrosoft.com" \
#   --password "TempP@ss123!" \
#   --force-change-password-next-sign-in true

# --- Groups ---

# List all groups
# az ad group list -o table

# Create a security group
# az ad group create \
#   --display-name "DevOps Engineers" \
#   --mail-nickname "devops-engineers"

# Add a user to a group
# az ad group member add \
#   --group "DevOps Engineers" \
#   --member-id "$(az ad user show --id 'jane@company.com' --query id -o tsv)"

# List group members
# az ad group member list --group "DevOps Engineers" -o table

# Check if a user is in a group
# az ad group member check \
#   --group "DevOps Engineers" \
#   --member-id "$(az ad user show --id 'jane@company.com' --query id -o tsv)"

# --- Service Principals ---

# Create a service principal with Contributor role on a resource group
# az ad sp create-for-rbac \
#   --name "myapp-cicd-sp" \
#   --role "Contributor" \
#   --scopes "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG"

# Create a service principal with a certificate
# az ad sp create-for-rbac \
#   --name "myapp-sp-cert" \
#   --cert @/path/to/cert.pem

# List service principals
# az ad sp list --display-name "myapp" -o table

# Reset service principal credentials (rotate secret)
# az ad sp credential reset --id "$APP_ID"

# List service principal credentials (check expiry dates)
# az ad sp credential list --id "$APP_ID" -o table

# Delete a service principal
# az ad sp delete --id "$APP_ID"

# --- App Registrations ---

# Create an app registration (for external apps that need Azure access)
# az ad app create --display-name "my-external-app"

# List app registrations
# az ad app list --display-name "my-external-app" -o table

# Add a redirect URI to an app registration
# az ad app update --id "$APP_ID" \
#   --web-redirect-uris "https://myapp.com/auth/callback"

# --- Managed Identities ---
# Managed identities let Azure resources authenticate without storing credentials.
# System-assigned: tied to a single resource, deleted when the resource is deleted.
# User-assigned: standalone resource, can be shared across multiple resources.

# Create a user-assigned managed identity
# az identity create \
#   --name "myapp-identity" \
#   --resource-group "$RG"

# List managed identities
# az identity list --resource-group "$RG" -o table

# Assign a role to a managed identity
# IDENTITY_PRINCIPAL_ID=$(az identity show \
#   --name "myapp-identity" \
#   --resource-group "$RG" \
#   --query principalId -o tsv)
# az role assignment create \
#   --assignee "$IDENTITY_PRINCIPAL_ID" \
#   --role "Storage Blob Data Reader" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG"

# =============================================================================
# 4. VIRTUAL MACHINES
# =============================================================================
# Azure VMs are IaaS compute. Key differences from AWS EC2:
#   - VMs belong to a resource group (not just a VPC)
#   - Disks are separate managed resources
#   - "Deallocate" stops billing; "Stop" keeps the allocation (still billed)

# List available VM sizes in a region
# az vm list-sizes --location "$LOCATION" -o table

# List available VM images (publisher/offer/sku)
# az vm image list --all --publisher Canonical --offer 0001-com-ubuntu-server-jammy -o table

# Create a basic Linux VM
# az vm create \
#   --resource-group "$RG" \
#   --name "myvm" \
#   --image "Ubuntu2204" \
#   --size "Standard_B2s" \
#   --admin-username "azureuser" \
#   --generate-ssh-keys \
#   --public-ip-sku Standard \
#   --tags $TAGS

# Create a VM with specific networking
# az vm create \
#   --resource-group "$RG" \
#   --name "myvm-custom" \
#   --image "Ubuntu2204" \
#   --size "Standard_D2s_v5" \
#   --admin-username "azureuser" \
#   --ssh-key-values @~/.ssh/id_rsa.pub \
#   --vnet-name "myapp-vnet" \
#   --subnet "app-subnet" \
#   --nsg "myapp-nsg" \
#   --public-ip-address "" \
#   --os-disk-size-gb 64 \
#   --storage-sku Premium_LRS \
#   --tags $TAGS

# Create a VM with cloud-init
# az vm create \
#   --resource-group "$RG" \
#   --name "myvm-cloudinit" \
#   --image "Ubuntu2204" \
#   --size "Standard_B2s" \
#   --admin-username "azureuser" \
#   --generate-ssh-keys \
#   --custom-data cloud-init.yaml

# Create a VM with a managed identity (system-assigned)
# az vm create \
#   --resource-group "$RG" \
#   --name "myvm-managed" \
#   --image "Ubuntu2204" \
#   --assign-identity '[system]' \
#   --admin-username "azureuser" \
#   --generate-ssh-keys

# List all VMs
# az vm list -o table
# az vm list --resource-group "$RG" -o table

# Show VM details including power state
# az vm get-instance-view --name "myvm" --resource-group "$RG" \
#   --query "{Name:name, State:instanceView.statuses[1].displayStatus}" -o table

# Start / Stop / Restart / Deallocate
# az vm start --name "myvm" --resource-group "$RG"
# az vm stop --name "myvm" --resource-group "$RG"         # still billed for compute
# az vm deallocate --name "myvm" --resource-group "$RG"   # stops billing
# az vm restart --name "myvm" --resource-group "$RG"

# Resize a VM (may require deallocation first)
# az vm resize --name "myvm" --resource-group "$RG" --size "Standard_D4s_v5"

# Install a VM extension (e.g., Azure Monitor Agent)
# az vm extension set \
#   --resource-group "$RG" \
#   --vm-name "myvm" \
#   --name "AzureMonitorLinuxAgent" \
#   --publisher "Microsoft.Azure.Monitor"

# Run a command on a VM (like SSH without SSH)
# az vm run-command invoke \
#   --resource-group "$RG" \
#   --name "myvm" \
#   --command-id RunShellScript \
#   --scripts "hostname && uptime"

# --- Availability Sets ---
# Availability Sets spread VMs across fault domains and update domains within
# a single datacenter. Use Availability Zones for cross-datacenter HA.

# Create an availability set
# az vm availability-set create \
#   --resource-group "$RG" \
#   --name "myapp-avset" \
#   --platform-fault-domain-count 3 \
#   --platform-update-domain-count 5

# --- Virtual Machine Scale Sets (VMSS) ---
# VMSS is like a Kubernetes Deployment for VMs — autoscales a group of
# identical VMs behind a load balancer.

# Create a scale set
# az vmss create \
#   --resource-group "$RG" \
#   --name "myapp-vmss" \
#   --image "Ubuntu2204" \
#   --vm-sku "Standard_B2s" \
#   --instance-count 2 \
#   --admin-username "azureuser" \
#   --generate-ssh-keys \
#   --upgrade-policy-mode Automatic \
#   --load-balancer "myapp-lb" \
#   --tags $TAGS

# Scale a VMSS
# az vmss scale --name "myapp-vmss" --resource-group "$RG" --new-capacity 5

# Enable autoscale on VMSS
# az monitor autoscale create \
#   --resource-group "$RG" \
#   --resource "myapp-vmss" \
#   --resource-type Microsoft.Compute/virtualMachineScaleSets \
#   --name "myapp-autoscale" \
#   --min-count 2 \
#   --max-count 10 \
#   --count 2
# az monitor autoscale rule create \
#   --resource-group "$RG" \
#   --autoscale-name "myapp-autoscale" \
#   --condition "Percentage CPU > 70 avg 5m" \
#   --scale out 2

# Delete a VM (disk and NIC are separate resources — delete those too)
# az vm delete --name "myvm" --resource-group "$RG" --yes

# =============================================================================
# 5. STORAGE
# =============================================================================
# Azure Storage offers four data services under one account:
#   - Blobs: Object storage (like S3)
#   - Files: SMB/NFS file shares
#   - Queues: Message queuing
#   - Tables: NoSQL key-value (consider Cosmos DB for new projects)
#
# Redundancy options (in order of durability):
#   LRS  — 3 copies in one datacenter
#   ZRS  — 3 copies across availability zones
#   GRS  — 6 copies (3 local + 3 in paired region)
#   GZRS — best of ZRS + GRS

STORAGE_ACCOUNT="myappstorage$(date +%s)"   # must be globally unique, lowercase

# Create a storage account
# az storage account create \
#   --name "$STORAGE_ACCOUNT" \
#   --resource-group "$RG" \
#   --location "$LOCATION" \
#   --sku Standard_ZRS \
#   --kind StorageV2 \
#   --min-tls-version TLS1_2 \
#   --allow-blob-public-access false \
#   --https-only true \
#   --tags $TAGS

# Get storage account keys (needed for some operations)
# STORAGE_KEY=$(az storage account keys list \
#   --account-name "$STORAGE_ACCOUNT" \
#   --resource-group "$RG" \
#   --query "[0].value" -o tsv)

# Get the connection string
# az storage account show-connection-string \
#   --name "$STORAGE_ACCOUNT" \
#   --resource-group "$RG" -o tsv

# --- Blob Storage ---

# Create a blob container
# az storage container create \
#   --name "uploads" \
#   --account-name "$STORAGE_ACCOUNT" \
#   --auth-mode login

# Upload a file
# az storage blob upload \
#   --account-name "$STORAGE_ACCOUNT" \
#   --container-name "uploads" \
#   --name "data/report.csv" \
#   --file ./report.csv \
#   --auth-mode login

# Upload a directory (recursive)
# az storage blob upload-batch \
#   --account-name "$STORAGE_ACCOUNT" \
#   --destination "uploads" \
#   --source ./local-dir \
#   --auth-mode login

# List blobs in a container
# az storage blob list \
#   --account-name "$STORAGE_ACCOUNT" \
#   --container-name "uploads" \
#   --auth-mode login -o table

# Download a blob
# az storage blob download \
#   --account-name "$STORAGE_ACCOUNT" \
#   --container-name "uploads" \
#   --name "data/report.csv" \
#   --file ./downloaded-report.csv \
#   --auth-mode login

# Set blob tier (Hot, Cool, Cold, Archive)
# az storage blob set-tier \
#   --account-name "$STORAGE_ACCOUNT" \
#   --container-name "uploads" \
#   --name "data/report.csv" \
#   --tier Cool

# --- SAS Tokens ---
# Shared Access Signatures grant time-limited, scoped access without sharing keys

# Generate a SAS token for a container (valid 24 hours)
# EXPIRY=$(date -u -d "+24 hours" '+%Y-%m-%dT%H:%MZ')
# az storage container generate-sas \
#   --name "uploads" \
#   --account-name "$STORAGE_ACCOUNT" \
#   --permissions rl \
#   --expiry "$EXPIRY" \
#   --auth-mode login \
#   --as-user

# Generate a SAS token for a specific blob
# az storage blob generate-sas \
#   --account-name "$STORAGE_ACCOUNT" \
#   --container-name "uploads" \
#   --name "data/report.csv" \
#   --permissions r \
#   --expiry "$EXPIRY" \
#   --auth-mode login \
#   --as-user

# --- File Shares (SMB/NFS) ---

# Create a file share
# az storage share-rm create \
#   --resource-group "$RG" \
#   --storage-account "$STORAGE_ACCOUNT" \
#   --name "appdata" \
#   --quota 100

# --- Queues ---

# Create a queue
# az storage queue create \
#   --name "task-queue" \
#   --account-name "$STORAGE_ACCOUNT" \
#   --auth-mode login

# --- Tables ---

# Create a table
# az storage table create \
#   --name "auditlogs" \
#   --account-name "$STORAGE_ACCOUNT"

# --- Lifecycle Management ---
# Automatically transition blobs to cooler tiers or delete old blobs

# Create a lifecycle policy (move to cool after 30 days, archive after 90, delete after 365)
# az storage account management-policy create \
#   --account-name "$STORAGE_ACCOUNT" \
#   --resource-group "$RG" \
#   --policy '{
#     "rules": [{
#       "enabled": true,
#       "name": "auto-tier-and-cleanup",
#       "type": "Lifecycle",
#       "definition": {
#         "actions": {
#           "baseBlob": {
#             "tierToCool": {"daysAfterModificationGreaterThan": 30},
#             "tierToArchive": {"daysAfterModificationGreaterThan": 90},
#             "delete": {"daysAfterModificationGreaterThan": 365}
#           }
#         },
#         "filters": {
#           "blobTypes": ["blockBlob"],
#           "prefixMatch": ["uploads/"]
#         }
#       }
#     }]
#   }'

# --- Static Website Hosting ---

# Enable static website hosting on a storage account
# az storage blob service-properties update \
#   --account-name "$STORAGE_ACCOUNT" \
#   --static-website \
#   --index-document "index.html" \
#   --404-document "404.html"

# Upload website files to the $web container
# az storage blob upload-batch \
#   --account-name "$STORAGE_ACCOUNT" \
#   --destination '$web' \
#   --source ./build

# =============================================================================
# 6. NETWORKING
# =============================================================================
# Azure networking mirrors Kubernetes networking concepts:
#   VNet        ≈ Cluster network (an isolated address space)
#   Subnet      ≈ Namespace (logical segment within a VNet)
#   NSG         ≈ NetworkPolicy (allow/deny traffic rules)
#   Load Balancer ≈ Service type LoadBalancer
#   App Gateway  ≈ Ingress Controller

VNET_NAME="myapp-vnet"
VNET_CIDR="10.0.0.0/16"

# --- Virtual Networks ---

# Create a VNet with a default subnet
# az network vnet create \
#   --resource-group "$RG" \
#   --name "$VNET_NAME" \
#   --address-prefixes "$VNET_CIDR" \
#   --subnet-name "default" \
#   --subnet-prefixes "10.0.0.0/24" \
#   --tags $TAGS

# Add additional subnets
# az network vnet subnet create \
#   --resource-group "$RG" \
#   --vnet-name "$VNET_NAME" \
#   --name "app-subnet" \
#   --address-prefixes "10.0.1.0/24"

# az network vnet subnet create \
#   --resource-group "$RG" \
#   --vnet-name "$VNET_NAME" \
#   --name "db-subnet" \
#   --address-prefixes "10.0.2.0/24" \
#   --service-endpoints Microsoft.Sql Microsoft.Storage

# az network vnet subnet create \
#   --resource-group "$RG" \
#   --vnet-name "$VNET_NAME" \
#   --name "AzureBastionSubnet" \
#   --address-prefixes "10.0.255.0/26"

# List VNets
# az network vnet list --resource-group "$RG" -o table

# List subnets in a VNet
# az network vnet subnet list \
#   --resource-group "$RG" \
#   --vnet-name "$VNET_NAME" -o table

# --- Network Security Groups (NSGs) ---

# Create an NSG
# az network nsg create \
#   --resource-group "$RG" \
#   --name "myapp-nsg" \
#   --tags $TAGS

# Allow SSH from a specific IP
# az network nsg rule create \
#   --resource-group "$RG" \
#   --nsg-name "myapp-nsg" \
#   --name "AllowSSH" \
#   --priority 100 \
#   --direction Inbound \
#   --access Allow \
#   --protocol Tcp \
#   --source-address-prefixes "203.0.113.0/24" \
#   --destination-port-ranges 22

# Allow HTTP and HTTPS
# az network nsg rule create \
#   --resource-group "$RG" \
#   --nsg-name "myapp-nsg" \
#   --name "AllowWeb" \
#   --priority 200 \
#   --direction Inbound \
#   --access Allow \
#   --protocol Tcp \
#   --source-address-prefixes "*" \
#   --destination-port-ranges 80 443

# Deny all other inbound traffic (explicit deny — NSGs have an implicit deny at 65500)
# az network nsg rule create \
#   --resource-group "$RG" \
#   --nsg-name "myapp-nsg" \
#   --name "DenyAllInbound" \
#   --priority 4096 \
#   --direction Inbound \
#   --access Deny \
#   --protocol "*" \
#   --source-address-prefixes "*" \
#   --destination-port-ranges "*"

# Associate NSG with a subnet
# az network vnet subnet update \
#   --resource-group "$RG" \
#   --vnet-name "$VNET_NAME" \
#   --name "app-subnet" \
#   --network-security-group "myapp-nsg"

# List NSG rules
# az network nsg rule list --resource-group "$RG" --nsg-name "myapp-nsg" -o table

# --- Load Balancers ---
# Azure Load Balancer operates at Layer 4 (TCP/UDP).
# For Layer 7 (HTTP/HTTPS), use Application Gateway.

# Create a public IP for the load balancer
# az network public-ip create \
#   --resource-group "$RG" \
#   --name "myapp-lb-pip" \
#   --sku Standard \
#   --allocation-method Static

# Create a load balancer
# az network lb create \
#   --resource-group "$RG" \
#   --name "myapp-lb" \
#   --sku Standard \
#   --frontend-ip-name "myapp-lb-frontend" \
#   --public-ip-address "myapp-lb-pip" \
#   --backend-pool-name "myapp-lb-backend"

# Create a health probe
# az network lb probe create \
#   --resource-group "$RG" \
#   --lb-name "myapp-lb" \
#   --name "http-probe" \
#   --protocol Http \
#   --port 80 \
#   --path "/health"

# Create a load balancing rule
# az network lb rule create \
#   --resource-group "$RG" \
#   --lb-name "myapp-lb" \
#   --name "http-rule" \
#   --protocol Tcp \
#   --frontend-port 80 \
#   --backend-port 80 \
#   --frontend-ip-name "myapp-lb-frontend" \
#   --backend-pool-name "myapp-lb-backend" \
#   --probe-name "http-probe" \
#   --idle-timeout 15

# --- Application Gateway (Layer 7 / Ingress) ---

# Create an Application Gateway (simplified — in practice, use Bicep/Terraform)
# az network application-gateway create \
#   --resource-group "$RG" \
#   --name "myapp-appgw" \
#   --sku Standard_v2 \
#   --capacity 2 \
#   --vnet-name "$VNET_NAME" \
#   --subnet "appgw-subnet" \
#   --http-settings-port 80 \
#   --http-settings-protocol Http \
#   --frontend-port 443 \
#   --routing-rule-type Basic

# --- VPN Gateway ---

# Create a VPN gateway (takes 30-45 minutes to provision)
# az network vnet-gateway create \
#   --resource-group "$RG" \
#   --name "myapp-vpn-gw" \
#   --vnet "$VNET_NAME" \
#   --gateway-type Vpn \
#   --vpn-type RouteBased \
#   --sku VpnGw1 \
#   --no-wait

# --- Azure Firewall ---

# Create Azure Firewall
# az network firewall create \
#   --resource-group "$RG" \
#   --name "myapp-firewall" \
#   --location "$LOCATION" \
#   --sku AZFW_VNet \
#   --tier Standard

# Create a firewall network rule collection
# az network firewall network-rule create \
#   --resource-group "$RG" \
#   --firewall-name "myapp-firewall" \
#   --collection-name "allow-dns" \
#   --name "dns" \
#   --protocols UDP \
#   --source-addresses "10.0.0.0/16" \
#   --destination-addresses "168.63.129.16" \
#   --destination-ports 53 \
#   --action Allow \
#   --priority 200

# --- DNS Zones ---

# Create a public DNS zone
# az network dns zone create \
#   --resource-group "$RG" \
#   --name "example.com"

# Create an A record
# az network dns record-set a add-record \
#   --resource-group "$RG" \
#   --zone-name "example.com" \
#   --record-set-name "www" \
#   --ipv4-address "1.2.3.4"

# Create a CNAME record
# az network dns record-set cname set-record \
#   --resource-group "$RG" \
#   --zone-name "example.com" \
#   --record-set-name "app" \
#   --cname "myapp.azurewebsites.net"

# Create a private DNS zone (for internal name resolution within VNets)
# az network private-dns zone create \
#   --resource-group "$RG" \
#   --name "internal.example.com"

# Link private DNS zone to a VNet
# az network private-dns link vnet create \
#   --resource-group "$RG" \
#   --zone-name "internal.example.com" \
#   --name "myapp-vnet-link" \
#   --virtual-network "$VNET_NAME" \
#   --registration-enabled true

# --- VNet Peering ---
# Connects two VNets so resources can communicate via private IPs.
# Peering is non-transitive — if A↔B and B↔C, A cannot reach C without A↔C peering.

# Create peering (must be done from both sides)
# az network vnet peering create \
#   --resource-group "$RG" \
#   --name "hub-to-spoke" \
#   --vnet-name "hub-vnet" \
#   --remote-vnet "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/spoke-rg/providers/Microsoft.Network/virtualNetworks/spoke-vnet" \
#   --allow-vnet-access \
#   --allow-forwarded-traffic

# =============================================================================
# 7. AZURE SQL
# =============================================================================
# Azure SQL is the managed relational database service. Closest equivalent:
#   AWS RDS for SQL Server / Aurora PostgreSQL → Azure SQL / Azure Database for PostgreSQL
#
# Azure SQL tiers:
#   - Azure SQL Database: Single database or elastic pool (serverless option available)
#   - Azure SQL Managed Instance: Full SQL Server compatibility in a VNet

SQL_SERVER="myapp-sqlserver-$(date +%s)"
SQL_DB="myappdb"
SQL_ADMIN="sqladminuser"

# Create a SQL server (logical server — not a VM)
# az sql server create \
#   --resource-group "$RG" \
#   --name "$SQL_SERVER" \
#   --location "$LOCATION" \
#   --admin-user "$SQL_ADMIN" \
#   --admin-password "$(openssl rand -base64 24)"

# Create a database
# az sql db create \
#   --resource-group "$RG" \
#   --server "$SQL_SERVER" \
#   --name "$SQL_DB" \
#   --edition GeneralPurpose \
#   --compute-model Serverless \
#   --family Gen5 \
#   --capacity 2 \
#   --max-size 32GB \
#   --auto-pause-delay 60 \
#   --tags $TAGS

# Configure firewall rules (allow Azure services)
# az sql server firewall-rule create \
#   --resource-group "$RG" \
#   --server "$SQL_SERVER" \
#   --name "AllowAzureServices" \
#   --start-ip-address 0.0.0.0 \
#   --end-ip-address 0.0.0.0

# Allow a specific IP (e.g., your office)
# az sql server firewall-rule create \
#   --resource-group "$RG" \
#   --server "$SQL_SERVER" \
#   --name "AllowOffice" \
#   --start-ip-address "203.0.113.10" \
#   --end-ip-address "203.0.113.10"

# Create an elastic pool (share resources across multiple databases)
# az sql elastic-pool create \
#   --resource-group "$RG" \
#   --server "$SQL_SERVER" \
#   --name "myapp-pool" \
#   --edition GeneralPurpose \
#   --family Gen5 \
#   --capacity 4 \
#   --max-size 128GB

# Move a database into an elastic pool
# az sql db update \
#   --resource-group "$RG" \
#   --server "$SQL_SERVER" \
#   --name "$SQL_DB" \
#   --elastic-pool "myapp-pool"

# Create a failover group (for high availability across regions)
# az sql failover-group create \
#   --resource-group "$RG" \
#   --server "$SQL_SERVER" \
#   --name "myapp-fog" \
#   --partner-server "myapp-sqlserver-secondary" \
#   --partner-resource-group "myapp-secondary-rg" \
#   --failover-policy Automatic \
#   --grace-period 1 \
#   --add-db "$SQL_DB"

# Configure long-term backup retention
# az sql db ltr-policy set \
#   --resource-group "$RG" \
#   --server "$SQL_SERVER" \
#   --name "$SQL_DB" \
#   --weekly-retention "P4W" \
#   --monthly-retention "P12M" \
#   --yearly-retention "P5Y" \
#   --week-of-year 1

# Enable Azure AD authentication
# az sql server ad-admin create \
#   --resource-group "$RG" \
#   --server "$SQL_SERVER" \
#   --display-name "DBA Group" \
#   --object-id "$(az ad group show --group 'DBA Group' --query id -o tsv)"

# =============================================================================
# 8. AKS (Azure Kubernetes Service)
# =============================================================================
# AKS is Azure's managed Kubernetes. If you know K8s, AKS adds:
#   - Managed control plane (free tier available)
#   - Integrated Azure AD/Entra ID RBAC
#   - Azure CNI for native VNet pod networking
#   - Virtual nodes (serverless pods via ACI)

AKS_CLUSTER="myapp-aks"

# Create an AKS cluster with recommended settings
# az aks create \
#   --resource-group "$RG" \
#   --name "$AKS_CLUSTER" \
#   --location "$LOCATION" \
#   --node-count 3 \
#   --node-vm-size "Standard_D4s_v5" \
#   --network-plugin azure \
#   --network-policy calico \
#   --vnet-subnet-id "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG/providers/Microsoft.Network/virtualNetworks/$VNET_NAME/subnets/aks-subnet" \
#   --service-cidr "10.1.0.0/16" \
#   --dns-service-ip "10.1.0.10" \
#   --enable-managed-identity \
#   --enable-aad \
#   --enable-azure-rbac \
#   --enable-addons monitoring \
#   --generate-ssh-keys \
#   --kubernetes-version 1.29 \
#   --os-sku AzureLinux \
#   --tier standard \
#   --tags $TAGS

# Get kubeconfig credentials
# az aks get-credentials \
#   --resource-group "$RG" \
#   --name "$AKS_CLUSTER" \
#   --overwrite-existing

# Get credentials for admin (bypasses Azure RBAC — use only for break-glass)
# az aks get-credentials \
#   --resource-group "$RG" \
#   --name "$AKS_CLUSTER" \
#   --admin

# Add a user node pool (e.g., for specific workloads)
# az aks nodepool add \
#   --resource-group "$RG" \
#   --cluster-name "$AKS_CLUSTER" \
#   --name "gpupool" \
#   --node-count 1 \
#   --node-vm-size "Standard_NC6s_v3" \
#   --labels workload=gpu \
#   --node-taints "nvidia.com/gpu=present:NoSchedule" \
#   --mode User

# Scale a node pool
# az aks nodepool scale \
#   --resource-group "$RG" \
#   --cluster-name "$AKS_CLUSTER" \
#   --name "nodepool1" \
#   --node-count 5

# Enable cluster autoscaler on a node pool
# az aks nodepool update \
#   --resource-group "$RG" \
#   --cluster-name "$AKS_CLUSTER" \
#   --name "nodepool1" \
#   --enable-cluster-autoscaler \
#   --min-count 2 \
#   --max-count 10

# Enable addons
# az aks enable-addons \
#   --resource-group "$RG" \
#   --name "$AKS_CLUSTER" \
#   --addons azure-policy,azure-keyvault-secrets-provider

# Upgrade cluster version
# az aks get-upgrades --resource-group "$RG" --name "$AKS_CLUSTER" -o table
# az aks upgrade \
#   --resource-group "$RG" \
#   --name "$AKS_CLUSTER" \
#   --kubernetes-version 1.30 \
#   --yes

# Stop cluster (saves compute cost during off-hours)
# az aks stop --resource-group "$RG" --name "$AKS_CLUSTER"
# az aks start --resource-group "$RG" --name "$AKS_CLUSTER"

# Show cluster details
# az aks show --resource-group "$RG" --name "$AKS_CLUSTER" -o table

# Attach an ACR to AKS (allows AKS to pull images without imagePullSecrets)
# az aks update \
#   --resource-group "$RG" \
#   --name "$AKS_CLUSTER" \
#   --attach-acr "myappacr"

# =============================================================================
# 9. AZURE CONTAINER REGISTRY (ACR)
# =============================================================================
# ACR is Azure's managed container registry (like Docker Hub or ECR).
# SKUs: Basic (dev/test), Standard (production), Premium (geo-replication, private link)

ACR_NAME="myappacr"

# Create a container registry
# az acr create \
#   --resource-group "$RG" \
#   --name "$ACR_NAME" \
#   --sku Premium \
#   --admin-enabled false \
#   --tags $TAGS

# Login to ACR (configures Docker credential helper)
# az acr login --name "$ACR_NAME"

# Build an image directly in ACR (no local Docker required — ACR Tasks)
# az acr build \
#   --registry "$ACR_NAME" \
#   --image "myapp:v1.0.0" \
#   --file Dockerfile \
#   .

# Push a local image to ACR
# docker tag myapp:latest "${ACR_NAME}.azurecr.io/myapp:v1.0.0"
# docker push "${ACR_NAME}.azurecr.io/myapp:v1.0.0"

# List repositories in ACR
# az acr repository list --name "$ACR_NAME" -o table

# List tags for a repository
# az acr repository show-tags --name "$ACR_NAME" --repository "myapp" -o table

# Import an image from Docker Hub or another registry
# az acr import \
#   --name "$ACR_NAME" \
#   --source "docker.io/library/nginx:1.25" \
#   --image "nginx:1.25"

# Create an ACR Task (automated builds on git push — like a mini CI/CD)
# az acr task create \
#   --registry "$ACR_NAME" \
#   --name "build-on-push" \
#   --image "myapp:{{.Run.ID}}" \
#   --context "https://github.com/myorg/myapp.git" \
#   --file Dockerfile \
#   --git-access-token "$GITHUB_PAT"

# Enable geo-replication (Premium SKU only — replicate images closer to clusters)
# az acr replication create \
#   --registry "$ACR_NAME" \
#   --location "westeurope"

# Purge old/untagged images (keep last 10 tags)
# az acr run \
#   --registry "$ACR_NAME" \
#   --cmd "acr purge --filter 'myapp:.*' --untagged --ago 30d --keep 10" \
#   /dev/null

# =============================================================================
# 10. AZURE FUNCTIONS
# =============================================================================
# Azure Functions is the serverless compute service (like AWS Lambda).
# Supports: C#, Java, JavaScript/TypeScript, Python, PowerShell, Go, Rust (custom handler)
#
# Hosting plans:
#   Consumption — pay per execution, auto-scale to zero (cold starts possible)
#   Premium     — pre-warmed instances, VNet integration, no cold starts
#   Dedicated   — runs on App Service plan (always-on)

FUNC_APP="myapp-func"
FUNC_STORAGE="myappfuncstorage"

# Create a storage account (required for Functions runtime)
# az storage account create \
#   --name "$FUNC_STORAGE" \
#   --resource-group "$RG" \
#   --location "$LOCATION" \
#   --sku Standard_LRS

# Create a function app (Python, Consumption plan)
# az functionapp create \
#   --resource-group "$RG" \
#   --name "$FUNC_APP" \
#   --storage-account "$FUNC_STORAGE" \
#   --consumption-plan-location "$LOCATION" \
#   --runtime python \
#   --runtime-version 3.11 \
#   --functions-version 4 \
#   --os-type Linux \
#   --tags $TAGS

# Create a function app on Premium plan (no cold starts, VNet integration)
# az functionapp plan create \
#   --resource-group "$RG" \
#   --name "myapp-func-plan" \
#   --location "$LOCATION" \
#   --sku EP1 \
#   --is-linux
# az functionapp create \
#   --resource-group "$RG" \
#   --name "${FUNC_APP}-premium" \
#   --storage-account "$FUNC_STORAGE" \
#   --plan "myapp-func-plan" \
#   --runtime python \
#   --runtime-version 3.11 \
#   --functions-version 4

# Deploy function code from a local project
# cd my-function-project
# func azure functionapp publish "$FUNC_APP"

# Deploy using a zip package
# az functionapp deployment source config-zip \
#   --resource-group "$RG" \
#   --name "$FUNC_APP" \
#   --src ./function-app.zip

# Configure app settings (environment variables)
# az functionapp config appsettings set \
#   --resource-group "$RG" \
#   --name "$FUNC_APP" \
#   --settings \
#     "DATABASE_URL=Server=myserver.database.windows.net;Database=mydb;" \
#     "FEATURE_FLAG_ENABLED=true"

# List app settings
# az functionapp config appsettings list \
#   --resource-group "$RG" \
#   --name "$FUNC_APP" -o table

# Show function app details
# az functionapp show --resource-group "$RG" --name "$FUNC_APP" -o table

# View function app logs
# az functionapp log tail --resource-group "$RG" --name "$FUNC_APP"

# =============================================================================
# 11. KEY VAULT
# =============================================================================
# Azure Key Vault stores secrets, encryption keys, and certificates.
# Like HashiCorp Vault but fully managed. Integrates with all Azure services.
#
# Access control models:
#   Vault access policies (legacy) — per-vault, user/SP gets blanket permissions
#   Azure RBAC (recommended)       — granular, consistent with rest of Azure

KV_NAME="myapp-kv-$(date +%s)"

# Create a Key Vault with RBAC authorization (recommended)
# az keyvault create \
#   --resource-group "$RG" \
#   --name "$KV_NAME" \
#   --location "$LOCATION" \
#   --enable-rbac-authorization true \
#   --enable-soft-delete true \
#   --soft-delete-retention-days 90 \
#   --enable-purge-protection true \
#   --tags $TAGS

# --- Secrets ---

# Set a secret
# az keyvault secret set \
#   --vault-name "$KV_NAME" \
#   --name "database-password" \
#   --value "SuperSecret123!"

# Get a secret value
# az keyvault secret show \
#   --vault-name "$KV_NAME" \
#   --name "database-password" \
#   --query value -o tsv

# List all secrets (names only, not values)
# az keyvault secret list --vault-name "$KV_NAME" -o table

# Set a secret with an expiration date
# az keyvault secret set \
#   --vault-name "$KV_NAME" \
#   --name "api-key" \
#   --value "sk_live_abc123" \
#   --expires "2025-12-31T23:59:59Z"

# Delete a secret (soft-delete — recoverable during retention period)
# az keyvault secret delete --vault-name "$KV_NAME" --name "old-secret"

# Recover a deleted secret
# az keyvault secret recover --vault-name "$KV_NAME" --name "old-secret"

# --- Keys ---

# Create an RSA key for encryption
# az keyvault key create \
#   --vault-name "$KV_NAME" \
#   --name "data-encryption-key" \
#   --kty RSA \
#   --size 2048 \
#   --ops encrypt decrypt

# --- Certificates ---

# Create a self-signed certificate
# az keyvault certificate create \
#   --vault-name "$KV_NAME" \
#   --name "myapp-cert" \
#   --policy "$(az keyvault certificate get-default-policy)"

# Import a PFX certificate
# az keyvault certificate import \
#   --vault-name "$KV_NAME" \
#   --name "imported-cert" \
#   --file /path/to/cert.pfx \
#   --password "pfx-password"

# --- Access Policies (legacy model) ---
# Use these only if the vault was created without --enable-rbac-authorization

# Grant a user access to secrets
# az keyvault set-policy \
#   --name "$KV_NAME" \
#   --upn "user@company.com" \
#   --secret-permissions get list set delete

# Grant a service principal access to secrets and keys
# az keyvault set-policy \
#   --name "$KV_NAME" \
#   --spn "$APP_ID" \
#   --secret-permissions get list \
#   --key-permissions get list encrypt decrypt

# --- RBAC model (recommended) ---

# Grant "Key Vault Secrets User" role (read secrets)
# az role assignment create \
#   --assignee "user@company.com" \
#   --role "Key Vault Secrets User" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG/providers/Microsoft.KeyVault/vaults/$KV_NAME"

# Grant "Key Vault Administrator" role (full access)
# az role assignment create \
#   --assignee "$APP_ID" \
#   --role "Key Vault Administrator" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG/providers/Microsoft.KeyVault/vaults/$KV_NAME"

# =============================================================================
# 12. MONITOR (OBSERVABILITY)
# =============================================================================
# Azure Monitor is the unified observability platform. Components:
#   Metrics     — numeric time-series data (CPU %, request count)
#   Logs        — structured log data stored in Log Analytics (KQL queries)
#   Alerts      — notifications based on metrics or log queries
#   App Insights — APM for web apps (traces, dependencies, exceptions)
#   Workbooks   — interactive dashboards

LOG_ANALYTICS_WS="myapp-logs"

# Create a Log Analytics workspace (central log repository)
# az monitor log-analytics workspace create \
#   --resource-group "$RG" \
#   --workspace-name "$LOG_ANALYTICS_WS" \
#   --location "$LOCATION" \
#   --retention-time 90 \
#   --tags $TAGS

# Get workspace ID (needed for diagnostic settings)
# WORKSPACE_ID=$(az monitor log-analytics workspace show \
#   --resource-group "$RG" \
#   --workspace-name "$LOG_ANALYTICS_WS" \
#   --query id -o tsv)

# Create an Application Insights resource (APM)
# az monitor app-insights component create \
#   --resource-group "$RG" \
#   --app "myapp-insights" \
#   --location "$LOCATION" \
#   --kind web \
#   --workspace "$WORKSPACE_ID" \
#   --tags $TAGS

# --- Diagnostic Settings ---
# Route platform logs from a resource to Log Analytics, Storage, or Event Hub

# Enable diagnostic settings on a Key Vault
# az monitor diagnostic-settings create \
#   --name "kv-diagnostics" \
#   --resource "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG/providers/Microsoft.KeyVault/vaults/$KV_NAME" \
#   --workspace "$WORKSPACE_ID" \
#   --logs '[{"categoryGroup": "allLogs", "enabled": true}]' \
#   --metrics '[{"category": "AllMetrics", "enabled": true}]'

# --- Action Groups ---
# Define who gets notified and how (email, SMS, webhook, Logic App, etc.)

# Create an action group
# az monitor action-group create \
#   --resource-group "$RG" \
#   --name "devops-alerts" \
#   --short-name "devops" \
#   --action email devops-team devops@company.com \
#   --action webhook pagerduty "https://events.pagerduty.com/integration/XXXX/enqueue"

# --- Metric Alerts ---

# Alert when VM CPU exceeds 85% for 5 minutes
# az monitor metrics alert create \
#   --resource-group "$RG" \
#   --name "high-cpu-alert" \
#   --scopes "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG/providers/Microsoft.Compute/virtualMachines/myvm" \
#   --condition "avg Percentage CPU > 85" \
#   --window-size 5m \
#   --evaluation-frequency 1m \
#   --severity 2 \
#   --action "devops-alerts" \
#   --description "VM CPU is above 85% for 5 minutes"

# --- Log Alerts (KQL-based) ---

# Alert on more than 50 errors in the last 15 minutes
# az monitor scheduled-query create \
#   --resource-group "$RG" \
#   --name "high-error-rate" \
#   --scopes "$WORKSPACE_ID" \
#   --condition "count 'Heartbeat | where TimeGenerated > ago(15m)' > 50" \
#   --action-groups "devops-alerts" \
#   --severity 2

# --- Query Logs ---
# Use KQL (Kusto Query Language) to query Log Analytics

# Query recent container logs
# az monitor log-analytics query \
#   --workspace "$WORKSPACE_ID" \
#   --analytics-query "ContainerLog | where TimeGenerated > ago(1h) | take 50" \
#   -o table

# List available metrics for a resource
# az monitor metrics list-definitions \
#   --resource "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG/providers/Microsoft.Compute/virtualMachines/myvm" \
#   -o table

# =============================================================================
# 13. AZURE POLICY
# =============================================================================
# Azure Policy enforces organizational standards across your resources.
# Like OPA/Gatekeeper for Kubernetes, but for all Azure resources.
#
# Effects:
#   Deny           — block non-compliant resource creation
#   Audit          — flag non-compliant resources (no blocking)
#   Append         — add fields to a resource during creation
#   Modify         — add/update/remove tags or properties
#   DeployIfNotExists — deploy a related resource if it doesn't exist
#   AuditIfNotExists  — audit if a related resource doesn't exist

# List built-in policy definitions
# az policy definition list --query "[?policyType=='BuiltIn'].{Name:displayName, ID:name}" -o table

# Search for specific policies
# az policy definition list \
#   --query "[?contains(displayName, 'tag')]" \
#   -o table

# Assign a built-in policy to a resource group (require a specific tag)
# az policy assignment create \
#   --name "require-cost-center-tag" \
#   --display-name "Require CostCenter tag on resources" \
#   --policy "/providers/Microsoft.Authorization/policyDefinitions/871b6d14-10aa-478d-b590-94f262ecfa99" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG" \
#   --params '{"tagName": {"value": "CostCenter"}}'

# Assign a policy at the subscription level
# az policy assignment create \
#   --name "allowed-locations" \
#   --display-name "Allowed resource locations" \
#   --policy "/providers/Microsoft.Authorization/policyDefinitions/e56962a6-4747-49cd-b67b-bf8b01975c4c" \
#   --scope "/subscriptions/$SUBSCRIPTION_ID" \
#   --params '{"listOfAllowedLocations": {"value": ["eastus", "eastus2", "westus2", "westeurope"]}}'

# Check compliance state for a policy assignment
# az policy state list \
#   --resource-group "$RG" \
#   --policy-assignment "require-cost-center-tag" \
#   --query "[].{Resource:resourceId, Compliance:complianceState}" \
#   -o table

# Trigger a policy compliance evaluation scan
# az policy state trigger-scan --resource-group "$RG" --no-wait

# List non-compliant resources
# az policy state list \
#   --filter "complianceState eq 'NonCompliant'" \
#   --query "[].{Resource:resourceId, Policy:policyAssignmentName}" \
#   -o table

# Create a remediation task (for policies with DeployIfNotExists or Modify effect)
# az policy remediation create \
#   --name "remediate-tags" \
#   --policy-assignment "require-cost-center-tag" \
#   --resource-group "$RG"

# Create a custom policy definition (JSON file)
# az policy definition create \
#   --name "deny-public-ip" \
#   --display-name "Deny Public IP Addresses" \
#   --description "Prevents creation of public IP address resources" \
#   --rules '{
#     "if": {
#       "field": "type",
#       "equals": "Microsoft.Network/publicIPAddresses"
#     },
#     "then": {
#       "effect": "deny"
#     }
#   }' \
#   --mode All

# Create a policy initiative (group of policies)
# az policy set-definition create \
#   --name "security-baseline" \
#   --display-name "Security Baseline" \
#   --definitions '[
#     {"policyDefinitionId": "/providers/Microsoft.Authorization/policyDefinitions/..."},
#     {"policyDefinitionId": "/providers/Microsoft.Authorization/policyDefinitions/..."}
#   ]'

# =============================================================================
# TIPS AND BEST PRACTICES
# =============================================================================
# 1. Use --no-wait for long-running operations (VPN gateways, large deployments)
# 2. Use --query with JMESPath to filter output and reduce noise
# 3. Set defaults to avoid repeating common args:
#      az configure --defaults location=eastus group=myapp-rg
# 4. Use az interactive for an enhanced shell with autocomplete:
#      az interactive
# 5. Use az find to discover commands:
#      az find "create virtual machine"
# 6. Export to ARM/Bicep templates for repeatable deployments:
#      az group export --name "$RG" > template.json
# 7. Use --debug flag for troubleshooting API calls
# 8. In CI/CD, always pin az CLI version and use --only-show-errors
# =============================================================================
