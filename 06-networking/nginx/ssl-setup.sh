#!/usr/bin/env bash
# =============================================================================
# SSL Certificate Setup Script
# =============================================================================
#
# This script generates self-signed certificates for development and provides
# commands for obtaining production certificates via Let's Encrypt.
#
# Usage:
#   chmod +x ssl-setup.sh
#   ./ssl-setup.sh                           # Interactive menu
#   ./ssl-setup.sh self-signed               # Generate self-signed cert
#   ./ssl-setup.sh dhparam                   # Generate DH parameters
#   ./ssl-setup.sh letsencrypt example.com   # Get Let's Encrypt cert
#
# =============================================================================

set -euo pipefail

# ---- Configuration ----------------------------------------------------------

SSL_DIR="/etc/nginx/ssl"
DOMAIN="${2:-app.example.com}"
DAYS_VALID=365
KEY_SIZE=2048
DH_PARAM_SIZE=2048

# ---- Helper Functions -------------------------------------------------------

log_info() {
    printf "[INFO] %s\n" "$1"
}

log_warn() {
    printf "[WARN] %s\n" "$1"
}

log_error() {
    printf "[ERROR] %s\n" "$1" >&2
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root (or with sudo)."
        exit 1
    fi
}

create_ssl_dir() {
    if [[ ! -d "$SSL_DIR" ]]; then
        mkdir -p "$SSL_DIR"
        chmod 700 "$SSL_DIR"
        log_info "Created SSL directory: $SSL_DIR"
    fi
}

# ---- Self-Signed Certificate -----------------------------------------------
# Self-signed certificates are for DEVELOPMENT ONLY. Browsers will show a
# security warning because the certificate is not issued by a trusted CA.
# Never use self-signed certificates in production.

generate_self_signed() {
    check_root
    create_ssl_dir

    log_info "Generating self-signed certificate for: $DOMAIN"

    # Generate a private key and self-signed certificate in one command.
    # Explanation of options:
    #   -x509          Generate a self-signed certificate (not a CSR)
    #   -nodes         Do not encrypt the private key with a passphrase
    #   -days          How long the certificate is valid
    #   -newkey        Generate a new RSA key of the specified size
    #   -keyout        Where to write the private key
    #   -out           Where to write the certificate
    #   -subj          Certificate subject (who the cert belongs to)
    #   -addext        Subject Alternative Name (SAN) -- required by modern
    #                  browsers; without it, Chrome rejects the cert even if
    #                  the Common Name (CN) matches
    openssl req \
        -x509 \
        -nodes \
        -days "$DAYS_VALID" \
        -newkey "rsa:$KEY_SIZE" \
        -keyout "$SSL_DIR/$DOMAIN.key" \
        -out "$SSL_DIR/$DOMAIN.crt" \
        -subj "/C=US/ST=Development/L=Local/O=DevTeam/CN=$DOMAIN" \
        -addext "subjectAltName=DNS:$DOMAIN,DNS:*.$DOMAIN,IP:127.0.0.1"

    # Set restrictive permissions on the private key. The key must be readable
    # only by root and the Nginx process.
    chmod 600 "$SSL_DIR/$DOMAIN.key"
    chmod 644 "$SSL_DIR/$DOMAIN.crt"

    log_info "Certificate generated:"
    log_info "  Certificate: $SSL_DIR/$DOMAIN.crt"
    log_info "  Private Key: $SSL_DIR/$DOMAIN.key"
    log_info ""
    log_warn "This is a self-signed certificate for DEVELOPMENT ONLY."
    log_warn "Browsers will show a security warning."

    # Display certificate details for verification.
    openssl x509 -in "$SSL_DIR/$DOMAIN.crt" -noout -text | \
        grep -A 1 "Subject:\|Validity\|Subject Alternative Name"
}

# ---- Diffie-Hellman Parameters ----------------------------------------------
# DH parameters are used for DHE (Diffie-Hellman Ephemeral) key exchange in
# TLS 1.2. They provide forward secrecy: even if the server's private key is
# compromised in the future, past encrypted sessions remain secure.
#
# TLS 1.3 uses ECDHE exclusively and does not need DH parameters, but you
# should still generate them if you support TLS 1.2 clients.

generate_dhparam() {
    check_root
    create_ssl_dir

    log_info "Generating $DH_PARAM_SIZE-bit DH parameters..."
    log_info "This may take several minutes. Be patient."

    # Generate DH parameters. 2048 bits is the minimum recommended size.
    # 4096 bits is more secure but takes significantly longer to generate
    # and slightly increases TLS handshake time.
    openssl dhparam -out "$SSL_DIR/dhparam.pem" "$DH_PARAM_SIZE"

    chmod 644 "$SSL_DIR/dhparam.pem"

    log_info "DH parameters generated: $SSL_DIR/dhparam.pem"
}

# ---- Let's Encrypt (Production) --------------------------------------------
# Let's Encrypt provides free, trusted SSL certificates. Certbot is the
# official client for requesting and renewing certificates.
#
# Prerequisites:
#   1. Your domain must point to this server's public IP (DNS A record)
#   2. Port 80 must be accessible from the internet (for HTTP-01 challenge)
#   3. Certbot must be installed

setup_letsencrypt() {
    check_root

    # Check if certbot is installed.
    if ! command -v certbot &>/dev/null; then
        log_info "Installing certbot..."

        # Install certbot. The installation method depends on your OS.
        # RHEL/Fedora:
        if command -v dnf &>/dev/null; then
            dnf install -y certbot python3-certbot-nginx
        # Debian/Ubuntu:
        elif command -v apt-get &>/dev/null; then
            apt-get update
            apt-get install -y certbot python3-certbot-nginx
        else
            log_error "Unsupported package manager. Install certbot manually."
            exit 1
        fi
    fi

    log_info "Requesting Let's Encrypt certificate for: $DOMAIN"

    # Request a certificate using the Nginx plugin. Certbot will:
    #   1. Temporarily modify your Nginx config to serve the ACME challenge
    #   2. Prove to Let's Encrypt that you control the domain
    #   3. Download the signed certificate
    #   4. Update your Nginx config with the certificate paths
    #   5. Reload Nginx
    #
    # Options:
    #   --nginx          Use the Nginx plugin for authentication and installation
    #   --non-interactive  Do not prompt for input
    #   --agree-tos      Accept the Let's Encrypt terms of service
    #   --redirect       Automatically redirect HTTP to HTTPS
    #   --staple-ocsp    Enable OCSP stapling
    #   -d               Domain name(s) to include in the certificate
    #   --email          Email for renewal notifications and account recovery
    certbot \
        --nginx \
        --non-interactive \
        --agree-tos \
        --redirect \
        --staple-ocsp \
        -d "$DOMAIN" \
        --email "admin@$DOMAIN"

    log_info "Certificate installed. Files are at:"
    log_info "  Certificate:  /etc/letsencrypt/live/$DOMAIN/fullchain.pem"
    log_info "  Private Key:  /etc/letsencrypt/live/$DOMAIN/privkey.pem"
}

# ---- Certificate Renewal ---------------------------------------------------
# Let's Encrypt certificates are valid for 90 days. You must automate renewal.

setup_renewal() {
    check_root

    log_info "Setting up automatic certificate renewal..."

    # Certbot installs a systemd timer or cron job automatically on most
    # systems. Verify it is active:
    if systemctl is-active --quiet certbot-renew.timer 2>/dev/null || \
       systemctl is-active --quiet certbot.timer 2>/dev/null; then
        log_info "Certbot renewal timer is already active."
    else
        # If the timer is not active, create a cron job as a fallback.
        # This runs twice daily, which is the recommended frequency.
        # Certbot only renews certificates that expire within 30 days,
        # so running it frequently is safe and ensures timely renewal.
        local cron_job="0 0,12 * * * root certbot renew --quiet --deploy-hook 'systemctl reload nginx'"

        if ! grep -q "certbot renew" /etc/crontab 2>/dev/null; then
            echo "$cron_job" >> /etc/crontab
            log_info "Added renewal cron job to /etc/crontab"
        else
            log_info "Renewal cron job already exists."
        fi
    fi

    # Test the renewal process without actually renewing. This verifies that
    # certbot can reach Let's Encrypt and your Nginx config is correct.
    log_info "Testing renewal process (dry run)..."
    certbot renew --dry-run

    log_info "Renewal setup complete."
}

# ---- Verify Certificate ----------------------------------------------------
# Useful for troubleshooting SSL issues.

verify_certificate() {
    local target="${2:-$DOMAIN}"

    log_info "Verifying certificate for: $target"

    # Check the certificate served by the running server.
    # This connects to the server and displays certificate details.
    echo | openssl s_client \
        -connect "$target:443" \
        -servername "$target" \
        2>/dev/null | openssl x509 -noout \
        -subject -issuer -dates -fingerprint

    log_info ""

    # Check the full certificate chain. A missing intermediate certificate
    # is the most common SSL configuration error. The output should show
    # your server certificate (depth=0) and any intermediates (depth=1, 2).
    log_info "Certificate chain:"
    echo | openssl s_client \
        -connect "$target:443" \
        -servername "$target" \
        -showcerts \
        2>/dev/null | grep -E "depth=|subject=|issuer="
}

# ---- Main -------------------------------------------------------------------

show_usage() {
    cat <<'USAGE'
SSL Certificate Setup Script

Commands:
  self-signed              Generate a self-signed certificate (development only)
  dhparam                  Generate Diffie-Hellman parameters
  letsencrypt <domain>     Obtain a Let's Encrypt certificate (production)
  renew                    Set up automatic certificate renewal
  verify <domain>          Verify the certificate served by a host

Examples:
  ./ssl-setup.sh self-signed
  ./ssl-setup.sh dhparam
  ./ssl-setup.sh letsencrypt app.example.com
  ./ssl-setup.sh renew
  ./ssl-setup.sh verify app.example.com
USAGE
}

case "${1:-}" in
    self-signed)
        generate_self_signed
        ;;
    dhparam)
        generate_dhparam
        ;;
    letsencrypt)
        setup_letsencrypt
        ;;
    renew)
        setup_renewal
        ;;
    verify)
        verify_certificate "$@"
        ;;
    *)
        show_usage
        ;;
esac
