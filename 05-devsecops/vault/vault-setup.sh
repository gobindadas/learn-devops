#!/usr/bin/env bash
# =============================================================================
# HashiCorp Vault Setup and Configuration
# =============================================================================
#
# HashiCorp Vault is a secrets management tool that provides:
#   - Centralized secret storage with fine-grained access control
#   - Dynamic secret generation (database credentials, cloud credentials)
#   - PKI certificate management (internal TLS)
#   - Encryption as a service (transit engine)
#   - Identity-based access across platforms
#
# This script is an EDUCATIONAL REFERENCE demonstrating Vault concepts.
# It is organized into sections that can be run independently. In production,
# Vault is typically deployed via Helm on Kubernetes or as a managed service
# (HCP Vault), not with a shell script.
#
# PREREQUISITES:
#   - vault CLI: https://developer.hashicorp.com/vault/install
#   - jq: for JSON parsing
#   - A running Vault server (see "Starting Vault" below)
#
# STARTING VAULT:
#   # Development mode (in-memory, auto-unsealed, NOT for production):
#   vault server -dev -dev-root-token-id="dev-root-token"
#
#   # Production mode (requires manual init and unseal):
#   vault server -config=vault-config.hcl
#
# =============================================================================

set -euo pipefail

# The Vault server address. In production, this is the load balancer URL
# fronting your Vault cluster, using HTTPS.
export VAULT_ADDR="${VAULT_ADDR:-http://127.0.0.1:8200}"

log() {
    echo "[vault-setup] $*" >&2
}

# =============================================================================
# SECTION 1: Initialization and Unsealing
# =============================================================================
#
# When Vault starts for the first time, it must be initialized. Initialization
# generates the encryption key that protects all data and splits it into
# "key shares" using Shamir's Secret Sharing algorithm.
#
# KEY CONCEPTS:
#   - Master Key: The encryption key that protects all Vault data at rest.
#   - Key Shares: The master key is split into N shares. A threshold of T
#     shares is required to reconstruct it (e.g., 5 shares, 3 threshold).
#   - Unseal: Providing enough key shares to reconstruct the master key.
#     Vault starts in a "sealed" state and cannot serve requests until unsealed.
#   - Root Token: An all-powerful token generated during init. Should be
#     revoked after initial setup and only regenerated for emergencies.
#
# IN PRODUCTION:
#   - Use auto-unseal with a cloud KMS (AWS KMS, Azure Key Vault, GCP Cloud KMS)
#     to avoid manual unsealing after restarts.
#   - Store key shares in separate, secure locations (different people,
#     different physical safes, different password managers).
#   - Revoke the root token after initial setup.

init_vault() {
    log "Initializing Vault..."

    # Check if Vault is already initialized
    if vault status 2>/dev/null | grep -q "Initialized.*true"; then
        log "Vault is already initialized."
        return 0
    fi

    # Initialize with 5 key shares and a threshold of 3.
    # This means any 3 of the 5 keyholders can unseal Vault.
    # Adjust these numbers based on your organization's security requirements.
    vault operator init \
        -key-shares=5 \
        -key-threshold=3 \
        -format=json > vault-init-keys.json

    log "Vault initialized. CRITICAL: Store vault-init-keys.json securely and delete it."
    log "This file contains the unseal keys and root token."
    log "In production, distribute key shares to separate trusted individuals."
}

unseal_vault() {
    log "Unsealing Vault..."

    # Check if already unsealed
    if vault status 2>/dev/null | grep -q "Sealed.*false"; then
        log "Vault is already unsealed."
        return 0
    fi

    # In this example, we read keys from the init output file.
    # IN PRODUCTION: Each keyholder provides their share independently.
    # Never automate unsealing by storing keys alongside Vault -- that
    # defeats the purpose of the seal mechanism.
    for i in 0 1 2; do
        local key
        key=$(jq -r ".unseal_keys_b64[$i]" vault-init-keys.json)
        vault operator unseal "$key"
    done

    log "Vault unsealed successfully."
}

# =============================================================================
# SECTION 2: Secret Engines
# =============================================================================
#
# Secret engines are components that store, generate, or encrypt data.
# Each engine is mounted at a path and provides a different type of secret
# management capability.

# ---- KV (Key-Value) Secrets Engine ----
# The simplest engine: stores arbitrary key-value pairs with versioning.
# Version 2 (kv-v2) adds automatic versioning, soft-delete, and metadata.
#
# Use cases:
#   - Storing API keys, database passwords, configuration values
#   - Any secret that is managed externally and rotated manually

setup_kv_engine() {
    log "Setting up KV v2 secrets engine..."

    # Enable the KV v2 engine at the path "secret/"
    # If already enabled, this command will fail gracefully.
    vault secrets enable -path=secret -version=2 kv 2>/dev/null || true

    # Store a secret. The -mount flag specifies which engine to use.
    vault kv put -mount=secret myapp/database \
        username="app_user" \
        password="REPLACE_WITH_ACTUAL_PASSWORD" \
        host="db.internal.example.com" \
        port="5432"

    # Read it back
    vault kv get -mount=secret myapp/database

    # KV v2 keeps version history. Update the secret:
    vault kv put -mount=secret myapp/database \
        username="app_user" \
        password="REPLACE_WITH_NEW_PASSWORD" \
        host="db.internal.example.com" \
        port="5432"

    # Read a specific version (version 1, the original):
    vault kv get -mount=secret -version=1 myapp/database

    # Soft-delete a version (can be recovered with "undelete"):
    vault kv delete -mount=secret -versions=1 myapp/database

    log "KV engine configured with sample secrets."
}

# ---- Database Secrets Engine ----
# Generates short-lived database credentials on demand. Instead of sharing
# a single long-lived password, each application instance gets unique
# credentials that automatically expire.
#
# Benefits:
#   - No shared credentials (each instance has unique creds)
#   - Automatic rotation (credentials expire after the TTL)
#   - Auditability (Vault logs which identity requested credentials)
#   - Revocation (revoke a specific lease or all leases instantly)

setup_database_engine() {
    log "Setting up database secrets engine..."

    vault secrets enable -path=database database 2>/dev/null || true

    # Configure a PostgreSQL connection. Vault uses this connection to
    # create/revoke database users on demand.
    vault write database/config/myapp-postgres \
        plugin_name=postgresql-database-plugin \
        allowed_roles="myapp-readonly,myapp-readwrite" \
        connection_url="postgresql://{{username}}:{{password}}@db.internal.example.com:5432/myapp?sslmode=require" \
        username="vault_admin" \
        password="REPLACE_WITH_VAULT_ADMIN_PASSWORD"

    # Define a role that creates read-only database users.
    # The creation_statements SQL template runs when credentials are requested.
    # The revocation_statements SQL runs when the lease expires.
    vault write database/roles/myapp-readonly \
        db_name=myapp-postgres \
        creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; \
            GRANT SELECT ON ALL TABLES IN SCHEMA public TO \"{{name}}\";" \
        revocation_statements="REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM \"{{name}}\"; \
            DROP ROLE IF EXISTS \"{{name}}\";" \
        default_ttl="1h" \
        max_ttl="24h"

    # Define a read-write role with broader permissions
    vault write database/roles/myapp-readwrite \
        db_name=myapp-postgres \
        creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; \
            GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO \"{{name}}\";" \
        revocation_statements="REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM \"{{name}}\"; \
            DROP ROLE IF EXISTS \"{{name}}\";" \
        default_ttl="1h" \
        max_ttl="8h"

    # Request credentials (applications call this endpoint):
    # vault read database/creds/myapp-readonly
    # Returns: { "username": "v-token-myapp-read-abc123", "password": "A1b2C3..." }

    log "Database engine configured with readonly and readwrite roles."
}

# ---- PKI Secrets Engine ----
# Acts as an internal Certificate Authority (CA) for issuing TLS certificates.
# Automates certificate lifecycle management for service-to-service mTLS.
#
# Architecture:
#   Root CA (offline, long-lived) -> Intermediate CA (online, medium-lived) -> Leaf certs (short-lived)
#
# Benefits:
#   - Automated certificate issuance (no manual CSR workflows)
#   - Short-lived certificates (hours/days instead of years)
#   - No need to manage CRLs if cert lifetimes are short enough
#   - Enables zero-trust networking with mutual TLS (mTLS)

setup_pki_engine() {
    log "Setting up PKI secrets engine..."

    # --- Root CA ---
    # In production, the root CA should be created offline and stored securely.
    # Here we create it in Vault for demonstration purposes.
    vault secrets enable -path=pki pki 2>/dev/null || true
    vault secrets tune -max-lease-ttl=87600h pki    # 10 years

    # Generate the root certificate
    vault write -format=json pki/root/generate/internal \
        common_name="Example Inc Root CA" \
        issuer_name="root-ca" \
        ttl=87600h > /dev/null

    # Configure the CA and CRL URLs
    vault write pki/config/urls \
        issuing_certificates="${VAULT_ADDR}/v1/pki/ca" \
        crl_distribution_points="${VAULT_ADDR}/v1/pki/crl"

    # --- Intermediate CA ---
    # The intermediate CA is what actually issues certificates to services.
    # If compromised, it can be revoked without replacing the root.
    vault secrets enable -path=pki_int pki 2>/dev/null || true
    vault secrets tune -max-lease-ttl=43800h pki_int    # 5 years

    # Generate an intermediate CSR
    vault write -format=json pki_int/intermediate/generate/internal \
        common_name="Example Inc Intermediate CA" \
        issuer_name="intermediate-ca" \
        | jq -r '.data.csr' > pki_intermediate.csr

    # Sign the intermediate CSR with the root CA
    vault write -format=json pki/root/sign-intermediate \
        csr=@pki_intermediate.csr \
        format=pem_bundle \
        ttl=43800h \
        | jq -r '.data.certificate' > intermediate_cert.pem

    # Import the signed intermediate certificate
    vault write pki_int/intermediate/set-signed \
        certificate=@intermediate_cert.pem

    # --- Certificate Role ---
    # Roles define what certificates can be issued (domains, TTLs, key types).
    vault write pki_int/roles/internal-services \
        allowed_domains="internal.example.com,svc.cluster.local" \
        allow_subdomains=true \
        max_ttl=720h \
        key_type="ec" \
        key_bits=256

    # Issue a certificate (services call this endpoint):
    # vault write pki_int/issue/internal-services \
    #     common_name="myapp.internal.example.com" \
    #     ttl=24h

    # Clean up temporary files
    rm -f pki_intermediate.csr intermediate_cert.pem

    log "PKI engine configured with root CA, intermediate CA, and certificate role."
}

# =============================================================================
# SECTION 3: Authentication Methods
# =============================================================================
#
# Auth methods verify the identity of clients requesting secrets. Each method
# is suited to a different type of client (human, application, Kubernetes pod).

# ---- AppRole Auth ----
# Designed for machine-to-machine authentication. An application authenticates
# with a Role ID (like a username, not secret) and a Secret ID (like a
# password, secret and short-lived).
#
# The two-piece credential model enables secure delivery:
#   - Role ID is baked into the application config or image (not secret)
#   - Secret ID is delivered at runtime through a secure channel (CI/CD, init container)
#   - Even if an attacker gets one piece, they cannot authenticate without both

setup_approle_auth() {
    log "Setting up AppRole authentication..."

    vault auth enable approle 2>/dev/null || true

    # Create a role for an application. The role defines:
    #   - Which policies (permissions) the application gets
    #   - How long tokens last
    #   - How Secret IDs behave
    vault write auth/approle/role/myapp \
        token_policies="myapp-readonly" \
        token_ttl=1h \
        token_max_ttl=4h \
        secret_id_ttl=10m \
        secret_id_num_uses=1

    # Retrieve the Role ID (not secret -- can be stored in config)
    vault read auth/approle/role/myapp/role-id

    # Generate a Secret ID (secret -- deliver securely, use once)
    # vault write -f auth/approle/role/myapp/secret-id

    # Application authenticates with both pieces:
    # vault write auth/approle/login \
    #     role_id="<role-id>" \
    #     secret_id="<secret-id>"
    # Returns a Vault token with the policies attached to the role.

    log "AppRole auth configured for 'myapp'."
}

# ---- Kubernetes Auth ----
# Allows Kubernetes pods to authenticate with Vault using their ServiceAccount
# token. Vault verifies the token with the Kubernetes API server.
#
# This is the standard method for Kubernetes workloads because:
#   - No secrets need to be distributed to pods
#   - Authentication is tied to the pod's identity (namespace + service account)
#   - Vault can grant different permissions per namespace/service account

setup_kubernetes_auth() {
    log "Setting up Kubernetes authentication..."

    vault auth enable kubernetes 2>/dev/null || true

    # Configure Vault to communicate with the Kubernetes API server.
    # In a Kubernetes-deployed Vault, the host and CA are auto-detected.
    vault write auth/kubernetes/config \
        kubernetes_host="https://kubernetes.default.svc:443"

    # Create a role that maps a Kubernetes service account to Vault policies.
    # A pod running as "myapp" service account in the "production" namespace
    # will receive the "myapp-readonly" Vault policy.
    vault write auth/kubernetes/role/myapp \
        bound_service_account_names="myapp" \
        bound_service_account_namespaces="production,staging" \
        policies="myapp-readonly" \
        ttl=1h

    # In the pod, authenticate with:
    # JWT=$(cat /var/run/secrets/kubernetes.io/serviceaccount/token)
    # vault write auth/kubernetes/login role=myapp jwt=$JWT

    log "Kubernetes auth configured for 'myapp' service account."
}

# =============================================================================
# SECTION 4: Policies
# =============================================================================
#
# Policies define what a token can access. They follow deny-by-default:
# a token can only access paths explicitly granted by its policies.
#
# Policy syntax:
#   path "secret/data/myapp/*" {
#     capabilities = ["read", "list"]    # What operations are allowed
#   }
#
# Capabilities:
#   create  - Create new data at a path
#   read    - Read data at a path
#   update  - Modify existing data at a path
#   delete  - Delete data at a path
#   list    - List available paths (like ls)
#   deny    - Explicitly deny access (overrides all other capabilities)

setup_policies() {
    log "Setting up Vault policies..."

    # Read-only policy for applications that only need to consume secrets.
    vault policy write myapp-readonly - <<'POLICY'
# Allow reading application secrets from KV v2
path "secret/data/myapp/*" {
  capabilities = ["read"]
}

# Allow listing available secrets (to discover what is available)
path "secret/metadata/myapp/*" {
  capabilities = ["read", "list"]
}

# Allow requesting dynamic database credentials (read-only role)
path "database/creds/myapp-readonly" {
  capabilities = ["read"]
}

# Allow requesting TLS certificates
path "pki_int/issue/internal-services" {
  capabilities = ["create", "update"]
}

# Allow the token to look up its own properties (standard practice)
path "auth/token/lookup-self" {
  capabilities = ["read"]
}

# Allow the token to renew itself (extend its TTL before expiry)
path "auth/token/renew-self" {
  capabilities = ["update"]
}
POLICY

    # Admin policy for the platform team managing Vault itself.
    # Even admin policies should be scoped -- avoid granting access to
    # "sys/*" unless absolutely necessary.
    vault policy write platform-admin - <<'POLICY'
# Manage KV secrets engine
path "secret/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

# Manage database secrets engine configuration
path "database/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

# Manage PKI engine
path "pki/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}
path "pki_int/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

# Manage auth methods and policies
path "auth/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}
path "sys/policies/acl/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

# View audit logs
path "sys/audit" {
  capabilities = ["read", "list"]
}

# Explicit deny on root-level operations. Even admins should not have
# these capabilities during normal operations.
path "sys/seal" {
  capabilities = ["deny"]
}
path "sys/raw/*" {
  capabilities = ["deny"]
}
POLICY

    log "Policies 'myapp-readonly' and 'platform-admin' created."
}

# =============================================================================
# SECTION 5: Audit Logging
# =============================================================================
#
# Audit logging records every request and response to Vault. This is critical
# for security compliance and incident investigation.
#
# IMPORTANT: Vault will not process requests if all audit devices fail.
# This is a security feature -- it prevents unlogged access to secrets.
# Always configure at least two audit backends for redundancy.
#
# Sensitive values (secrets, tokens) are HMAC'd in audit logs using a salt.
# The original values cannot be recovered from the logs, but you can verify
# whether a specific value matches a log entry using "vault audit hash".

setup_audit() {
    log "Setting up audit logging..."

    # File-based audit log. In production, ship these logs to a SIEM
    # (Splunk, Elastic, etc.) for centralized analysis and alerting.
    vault audit enable file \
        file_path=/var/log/vault/audit.log \
        2>/dev/null || true

    # Syslog audit backend (sends to the system's syslog daemon).
    # Useful when you already have syslog forwarding infrastructure.
    vault audit enable -path=syslog syslog \
        tag="vault" \
        facility="AUTH" \
        2>/dev/null || true

    # List enabled audit devices
    vault audit list

    log "Audit logging enabled (file + syslog)."
}

# =============================================================================
# Main
# =============================================================================
#
# Each section can be run independently by calling the function directly.
# To set up everything: ./vault-setup.sh all
#
# In production, these steps would be performed by a configuration management
# tool (Terraform, Ansible) or the Vault Helm chart's post-install hooks,
# not a shell script.

usage() {
    cat <<EOF
Usage: $(basename "$0") <command>

Commands:
  init          Initialize and unseal Vault
  kv            Set up KV v2 secrets engine
  database      Set up database secrets engine
  pki           Set up PKI secrets engine
  approle       Set up AppRole authentication
  kubernetes    Set up Kubernetes authentication
  policies      Create Vault policies
  audit         Enable audit logging
  all           Run all setup steps

Environment:
  VAULT_ADDR    Vault server address (default: http://127.0.0.1:8200)
  VAULT_TOKEN   Authentication token (set after init or login)
EOF
    exit 1
}

if [[ $# -lt 1 ]]; then
    usage
fi

case "$1" in
    init)       init_vault; unseal_vault ;;
    kv)         setup_kv_engine ;;
    database)   setup_database_engine ;;
    pki)        setup_pki_engine ;;
    approle)    setup_approle_auth ;;
    kubernetes) setup_kubernetes_auth ;;
    policies)   setup_policies ;;
    audit)      setup_audit ;;
    all)
        init_vault
        unseal_vault
        setup_policies
        setup_kv_engine
        setup_database_engine
        setup_pki_engine
        setup_approle_auth
        setup_kubernetes_auth
        setup_audit
        log "All setup steps complete."
        ;;
    *)          usage ;;
esac
