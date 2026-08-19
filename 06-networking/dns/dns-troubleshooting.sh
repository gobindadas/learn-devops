#!/usr/bin/env bash
# =============================================================================
# DNS Troubleshooting Commands
# =============================================================================
#
# This script contains common DNS diagnostic commands with detailed explanations.
# It is designed as a reference guide -- run individual commands as needed rather
# than executing the entire script.
#
# Prerequisites:
#   - bind-utils (RHEL/Fedora: dnf install bind-utils)
#   - dnsutils   (Debian/Ubuntu: apt install dnsutils)
#
# These packages provide: dig, nslookup, host, nsupdate
#
# =============================================================================

set -euo pipefail

DOMAIN="${1:-example.com}"
DNS_SERVER="${2:-8.8.8.8}"

log_section() {
    printf "\n%s\n" "================================================================="
    printf "%s\n" "$1"
    printf "%s\n\n" "================================================================="
}

# =============================================================================
# SECTION 1: FORWARD LOOKUPS (Name -> IP Address)
# =============================================================================
# The most common DNS operation: given a domain name, find its IP address.

log_section "1. Forward Lookups"

# ---- dig (Domain Information Groper) ----------------------------------------
# "dig" is the most powerful and flexible DNS tool. It is the preferred tool
# for DNS troubleshooting because it shows the full DNS response including
# flags, sections, and timing information.

# Basic A record lookup. The ANSWER SECTION shows the IP address(es).
# The "Query time" at the bottom shows how long the lookup took.
echo "--- Basic A record lookup ---"
dig "$DOMAIN" A

# Short output: just the answer, no extra sections. Useful in scripts.
echo "--- Short output (answer only) ---"
dig +short "$DOMAIN" A

# ---- nslookup ---------------------------------------------------------------
# "nslookup" is an older tool that is simpler but less detailed than dig.
# It works on all platforms including Windows, making it useful for cross-
# platform troubleshooting.

echo "--- nslookup forward lookup ---"
nslookup "$DOMAIN"

# ---- host -------------------------------------------------------------------
# "host" provides the most concise output. Good for quick checks.

echo "--- host forward lookup ---"
host "$DOMAIN"

# =============================================================================
# SECTION 2: REVERSE LOOKUPS (IP Address -> Name)
# =============================================================================
# Reverse lookups find the hostname associated with an IP address. They use
# PTR (Pointer) records in a special zone (in-addr.arpa for IPv4).
# Not all IPs have reverse DNS configured.

log_section "2. Reverse Lookups"

echo "--- Reverse lookup with dig ---"
# "-x" tells dig to perform a reverse lookup. It automatically constructs
# the in-addr.arpa query from the IP address.
dig -x 8.8.8.8

echo "--- Reverse lookup with host ---"
host 8.8.8.8

echo "--- Reverse lookup with nslookup ---"
nslookup 8.8.8.8

# =============================================================================
# SECTION 3: QUERYING SPECIFIC RECORD TYPES
# =============================================================================
# DNS stores different types of information in different record types.
# Knowing which type to query is essential for troubleshooting.

log_section "3. Specific Record Types"

# ---- A Record (IPv4 Address) ------------------------------------------------
# Maps a hostname to an IPv4 address. The most common record type.
echo "--- A record (IPv4 address) ---"
dig "$DOMAIN" A +short

# ---- AAAA Record (IPv6 Address) ---------------------------------------------
# Maps a hostname to an IPv6 address. As IPv6 adoption grows, more domains
# have AAAA records. If your application supports IPv6, check these.
echo "--- AAAA record (IPv6 address) ---"
dig "$DOMAIN" AAAA +short

# ---- CNAME Record (Canonical Name / Alias) ----------------------------------
# Points one name to another. Common for "www" subdomains and CDN routing.
# Example: www.example.com CNAME -> example.com
# CNAMEs add an extra DNS lookup, which slightly increases latency.
echo "--- CNAME record (alias) ---"
dig "www.$DOMAIN" CNAME +short

# ---- MX Record (Mail Exchanger) --------------------------------------------
# Specifies the mail servers responsible for receiving email for a domain.
# The number before the hostname is the priority (lower = higher priority).
# Essential for troubleshooting email delivery issues.
echo "--- MX records (mail servers) ---"
dig "$DOMAIN" MX +short

# ---- NS Record (Name Server) -----------------------------------------------
# Lists the authoritative DNS servers for a domain. These are the servers
# that hold the actual DNS records. If NS records are wrong, the entire
# domain stops resolving.
echo "--- NS records (authoritative name servers) ---"
dig "$DOMAIN" NS +short

# ---- TXT Record (Text) -----------------------------------------------------
# Stores arbitrary text data. Common uses:
#   - SPF (email sender verification): "v=spf1 include:_spf.google.com ~all"
#   - DKIM (email signature verification)
#   - Domain verification (Google, AWS, etc.)
#   - DMARC (email authentication policy)
echo "--- TXT records ---"
dig "$DOMAIN" TXT +short

# ---- SOA Record (Start of Authority) ---------------------------------------
# Contains zone metadata: primary nameserver, admin email, serial number,
# and timing values (refresh, retry, expire, minimum TTL). The serial number
# changes whenever the zone is updated -- useful for verifying that changes
# have propagated.
echo "--- SOA record (zone authority) ---"
dig "$DOMAIN" SOA +short

# ---- SRV Record (Service Locator) ------------------------------------------
# Provides the hostname and port for a specific service. Used heavily in
# Kubernetes, Active Directory, and SIP. Format: priority weight port target.
# Example: _http._tcp.example.com SRV 10 60 80 app.example.com
echo "--- SRV records (service discovery) ---"
dig "_http._tcp.$DOMAIN" SRV +short

# ---- ANY Record (All Records) ----------------------------------------------
# Requests all record types for a domain. Note: many DNS servers now refuse
# ANY queries (returning HINFO instead) to prevent DNS amplification attacks.
echo "--- ANY records (all types, may be refused) ---"
dig "$DOMAIN" ANY +short

# =============================================================================
# SECTION 4: QUERYING SPECIFIC DNS SERVERS
# =============================================================================
# By default, dig uses the DNS servers configured in /etc/resolv.conf.
# You can query a specific server to compare results or test a particular
# resolver.

log_section "4. Querying Specific DNS Servers"

# Query Google's public DNS (8.8.8.8).
echo "--- Query Google DNS ---"
dig "@8.8.8.8" "$DOMAIN" A +short

# Query Cloudflare's DNS (1.1.1.1). Often the fastest public resolver.
echo "--- Query Cloudflare DNS ---"
dig "@1.1.1.1" "$DOMAIN" A +short

# Query the domain's own authoritative nameservers. First get the NS records,
# then query one of them directly. This shows the "ground truth" -- what the
# authoritative server returns, bypassing all caches.
echo "--- Query authoritative nameserver directly ---"
AUTH_NS=$(dig "$DOMAIN" NS +short | head -1)
if [[ -n "$AUTH_NS" ]]; then
    echo "Authoritative NS: $AUTH_NS"
    dig "@$AUTH_NS" "$DOMAIN" A +short
fi

# Query your local resolver (useful for checking what your server actually sees).
echo "--- Query local resolver ---"
dig "@127.0.0.1" "$DOMAIN" A +short 2>/dev/null || echo "No local resolver running"

# With nslookup, specify the server as the second argument.
echo "--- nslookup with specific server ---"
nslookup "$DOMAIN" "$DNS_SERVER"

# =============================================================================
# SECTION 5: CHECKING DNS PROPAGATION
# =============================================================================
# After changing DNS records, the old values may be cached by resolvers
# worldwide. "Propagation" is the process of caches expiring and fetching
# the new values. This depends on the TTL (Time To Live) of the records.

log_section "5. DNS Propagation"

# Check the TTL of a record. The TTL counts down from its configured value.
# A TTL of 300 means resolvers cache this record for 5 minutes. When you see
# a low number, the cache is about to expire and re-query.
echo "--- Check TTL ---"
dig "$DOMAIN" A | grep -A 1 "ANSWER SECTION"

# Compare results across multiple public DNS providers. If they return
# different IPs, propagation is still in progress.
echo "--- Compare across DNS providers ---"
echo "Google (8.8.8.8):"
dig "@8.8.8.8" "$DOMAIN" A +short
echo "Cloudflare (1.1.1.1):"
dig "@1.1.1.1" "$DOMAIN" A +short
echo "Quad9 (9.9.9.9):"
dig "@9.9.9.9" "$DOMAIN" A +short
echo "OpenDNS (208.67.222.222):"
dig "@208.67.222.222" "$DOMAIN" A +short

# Best practice before a DNS migration:
#   1. Lower the TTL to 60-300 seconds days BEFORE the change
#   2. Wait for the old TTL to expire (so all caches fetch the low TTL)
#   3. Make the DNS change
#   4. After propagation is confirmed, raise the TTL back to normal (3600+)

# =============================================================================
# SECTION 6: DNSSEC VALIDATION
# =============================================================================
# DNSSEC (DNS Security Extensions) adds cryptographic signatures to DNS
# responses, allowing resolvers to verify that the response has not been
# tampered with. This prevents DNS spoofing and cache poisoning attacks.

log_section "6. DNSSEC Validation"

# Check if a domain has DNSSEC enabled by looking for RRSIG (signature) records.
echo "--- Check for DNSSEC signatures ---"
dig "$DOMAIN" A +dnssec +short

# Detailed DNSSEC information. Look for the "ad" (Authenticated Data) flag
# in the response header. If present, the resolver validated the DNSSEC chain.
echo "--- DNSSEC validation details ---"
dig "$DOMAIN" A +dnssec | grep -E "flags:|RRSIG"

# Query DNSKEY records (the public keys used to sign DNS records).
echo "--- DNSKEY records ---"
dig "$DOMAIN" DNSKEY +short

# Query DS records (Delegation Signer). These are stored in the parent zone
# and link the parent's trust to the child zone's DNSKEY.
echo "--- DS records (delegation signer) ---"
dig "$DOMAIN" DS +short

# =============================================================================
# SECTION 7: TRACE MODE (Full Resolution Path)
# =============================================================================
# "+trace" makes dig follow the entire DNS resolution chain from the root
# servers down to the authoritative server. This shows exactly how the name
# is resolved and is invaluable for debugging delegation issues.

log_section "7. DNS Trace"

# Trace the full resolution path. The output shows:
#   1. Root servers (.) responding with TLD (.com) nameservers
#   2. TLD servers responding with the domain's authoritative nameservers
#   3. Authoritative servers responding with the final answer
echo "--- Full DNS trace ---"
dig "$DOMAIN" A +trace

# =============================================================================
# SECTION 8: COMMON DNS ISSUES AND DIAGNOSTICS
# =============================================================================

log_section "8. Common Issues and Diagnostics"

# ---- Issue: NXDOMAIN (Name does not exist) ----------------------------------
# If you get NXDOMAIN, the domain or subdomain is not configured in DNS.
# Common causes: typo in the name, record was deleted, wrong zone file.
echo "--- Test for NXDOMAIN ---"
dig "this-does-not-exist.$DOMAIN" A | grep -E "status:|ANSWER"

# ---- Issue: SERVFAIL (Server failure) --------------------------------------
# SERVFAIL means the recursive resolver could not get an answer from the
# authoritative server. Causes: authoritative server is down, DNSSEC
# validation failure, misconfigured zone.
echo "--- Check for SERVFAIL ---"
dig "$DOMAIN" A | grep "status:"

# ---- Issue: Mismatched NS records -------------------------------------------
# The NS records at the registrar must match the NS records in the zone.
# A mismatch causes intermittent resolution failures.
echo "--- Compare NS records: parent zone vs authoritative ---"
echo "Parent zone NS:"
dig "$DOMAIN" NS +trace | grep -A 5 "Received" | tail -5
echo "Authoritative NS:"
dig "$DOMAIN" NS +short

# ---- Issue: Missing PTR record (reverse DNS) --------------------------------
# Many mail servers reject email from IPs without valid reverse DNS.
# If your server sends email, ensure a PTR record exists for its IP.
echo "--- Check PTR for a given IP ---"
dig -x "$(dig "$DOMAIN" A +short | head -1)" +short 2>/dev/null || echo "No PTR record found"

# ---- Check /etc/resolv.conf -------------------------------------------------
# This file configures which DNS servers your system uses. If DNS is not
# working at all, start here.
echo "--- Current DNS resolver configuration ---"
cat /etc/resolv.conf 2>/dev/null || echo "Could not read /etc/resolv.conf"

# ---- Check /etc/hosts -------------------------------------------------------
# Entries in /etc/hosts override DNS. If a name resolves to an unexpected IP,
# check this file first.
echo "--- Local hosts file overrides ---"
grep -v "^#" /etc/hosts 2>/dev/null | grep -v "^$" || echo "No custom entries"

# ---- Check nsswitch.conf ----------------------------------------------------
# This file controls the order of name resolution sources. "files dns" means
# /etc/hosts is checked before DNS. If "dns" is missing, DNS is not used.
echo "--- Name resolution order ---"
grep "^hosts:" /etc/nsswitch.conf 2>/dev/null || echo "Could not read nsswitch.conf"

# =============================================================================
# QUICK REFERENCE
# =============================================================================
#
# Command                              Purpose
# ------------------------------------  ----------------------------------------
# dig example.com A                     Look up IPv4 address
# dig example.com AAAA                  Look up IPv6 address
# dig example.com MX                    Look up mail servers
# dig example.com NS                    Look up nameservers
# dig example.com TXT                   Look up TXT records (SPF, DKIM)
# dig example.com SOA                   Look up zone authority info
# dig example.com ANY                   Look up all record types
# dig +short example.com               Concise output (answer only)
# dig @8.8.8.8 example.com             Query a specific DNS server
# dig +trace example.com               Trace full resolution path
# dig -x 1.2.3.4                       Reverse lookup (IP to name)
# dig example.com +dnssec              Check DNSSEC signatures
# nslookup example.com                 Simple lookup (cross-platform)
# nslookup example.com 8.8.8.8         Simple lookup via specific server
# host example.com                     Concise forward lookup
# host 1.2.3.4                         Concise reverse lookup
#
# =============================================================================

echo ""
echo "DNS troubleshooting complete for: $DOMAIN"
