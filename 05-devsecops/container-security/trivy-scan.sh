#!/usr/bin/env bash
# =============================================================================
# Trivy Security Scanner
# =============================================================================
#
# Trivy is a comprehensive security scanner that can scan:
#   - Container images (OS packages and application dependencies)
#   - Filesystems (source code and dependencies)
#   - Infrastructure as Code (Terraform, CloudFormation, Kubernetes, Helm)
#   - SBOM generation (Software Bill of Materials)
#
# It detects:
#   - Known vulnerabilities (CVEs) in OS packages and language-specific packages
#   - Misconfigurations in IaC files
#   - Exposed secrets in files and images
#   - License compliance issues
#
# INSTALLATION:
#   # Linux (recommended for CI):
#   curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b /usr/local/bin
#
#   # macOS:
#   brew install trivy
#
#   # Fedora/RHEL:
#   dnf install trivy
#
#   # Docker (no installation required):
#   docker run aquasec/trivy image nginx:latest
#
# USAGE:
#   ./trivy-scan.sh image nginx:1.25      # Scan a container image
#   ./trivy-scan.sh filesystem .           # Scan current directory
#   ./trivy-scan.sh iac ./terraform        # Scan IaC files
#   ./trivy-scan.sh sbom nginx:1.25        # Generate SBOM for an image
#   ./trivy-scan.sh full nginx:1.25        # Run all scan types
#
# EXIT CODES:
#   0 = No vulnerabilities found at or above the severity threshold
#   1 = Vulnerabilities found (used to fail CI pipelines)
#   2 = Script usage error
#
# =============================================================================

set -euo pipefail

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------

# Minimum severity level to report. Options: UNKNOWN, LOW, MEDIUM, HIGH, CRITICAL
# In CI pipelines, typically set to HIGH or CRITICAL to avoid blocking on low-risk
# findings that cannot be fixed immediately.
SEVERITY="${TRIVY_SEVERITY:-HIGH,CRITICAL}"

# Output format. Options: table (human-readable), json, sarif (GitHub/GitLab
# integration), cyclonedx (SBOM standard), spdx (SBOM standard)
FORMAT="${TRIVY_FORMAT:-table}"

# Output file. If empty, results go to stdout.
OUTPUT_FILE="${TRIVY_OUTPUT:-}"

# Exit code when vulnerabilities are found. Set to 0 in non-blocking scans.
EXIT_CODE="${TRIVY_EXIT_CODE:-1}"

# Timeout for the scan. Increase for large images or slow networks.
TIMEOUT="${TRIVY_TIMEOUT:-10m}"

# Ignore unfixed vulnerabilities. In many cases, there is no patch available
# yet, and reporting them adds noise without actionable remediation.
IGNORE_UNFIXED="${TRIVY_IGNORE_UNFIXED:-true}"

# Path to a .trivyignore file listing CVEs to suppress. Each line contains
# one CVE ID. Use this for accepted risks that have been reviewed and documented.
IGNORE_FILE="${TRIVY_IGNORE_FILE:-.trivyignore}"

# -----------------------------------------------------------------------------
# Helper Functions
# -----------------------------------------------------------------------------

usage() {
    cat <<EOF
Usage: $(basename "$0") <scan-type> <target> [options]

Scan Types:
  image <image:tag>       Scan a container image for vulnerabilities
  filesystem <path>       Scan a directory for vulnerabilities in dependencies
  iac <path>              Scan Infrastructure as Code for misconfigurations
  sbom <image:tag>        Generate a Software Bill of Materials
  full <image:tag>        Run image scan + SBOM generation

Options (override via environment variables):
  TRIVY_SEVERITY          Severity filter (default: HIGH,CRITICAL)
  TRIVY_FORMAT            Output format (default: table)
  TRIVY_OUTPUT            Output file path (default: stdout)
  TRIVY_EXIT_CODE         Exit code on findings (default: 1)
  TRIVY_TIMEOUT           Scan timeout (default: 10m)
  TRIVY_IGNORE_UNFIXED    Skip unfixed CVEs (default: true)

Examples:
  $(basename "$0") image nginx:1.25
  $(basename "$0") image nginx:1.25        # Scan a specific image
  TRIVY_SEVERITY=CRITICAL $(basename "$0") image myapp:latest   # Only critical
  TRIVY_FORMAT=json $(basename "$0") image myapp:latest         # JSON output for CI
EOF
    exit 2
}

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >&2
}

check_trivy_installed() {
    if ! command -v trivy &>/dev/null; then
        log "ERROR: trivy is not installed."
        log "Install it with: curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b /usr/local/bin"
        exit 2
    fi
}

build_common_args() {
    local args=()
    args+=(--severity "$SEVERITY")
    args+=(--format "$FORMAT")
    args+=(--timeout "$TIMEOUT")
    args+=(--exit-code "$EXIT_CODE")

    if [[ "$IGNORE_UNFIXED" == "true" ]]; then
        args+=(--ignore-unfixed)
    fi

    if [[ -n "$OUTPUT_FILE" ]]; then
        args+=(--output "$OUTPUT_FILE")
    fi

    if [[ -f "$IGNORE_FILE" ]]; then
        args+=(--ignorefile "$IGNORE_FILE")
        log "Using ignore file: $IGNORE_FILE"
    fi

    echo "${args[@]}"
}

# -----------------------------------------------------------------------------
# Scan Functions
# -----------------------------------------------------------------------------

# Scan a container image for known vulnerabilities in OS packages (apt, yum,
# apk) and language-specific packages (pip, npm, gem, go modules, etc.).
#
# The scanner pulls the image (or uses a local copy), extracts its layers,
# and compares installed packages against vulnerability databases (NVD,
# Red Hat, Debian, Alpine, etc.).
scan_image() {
    local target="$1"
    log "Scanning container image: $target"
    log "Severity filter: $SEVERITY"

    local common_args
    read -ra common_args <<< "$(build_common_args)"

    # --scanners vuln: scan for vulnerabilities only (not secrets or misconfigs)
    # Add "secret" to also scan for hardcoded secrets in the image layers
    # Add "misconfig" to scan embedded config files (e.g., nginx.conf in the image)
    trivy image \
        "${common_args[@]}" \
        --scanners vuln,secret \
        "$target"
}

# Scan a directory for vulnerabilities in application dependencies.
# This is useful in CI before building the container image -- catch
# vulnerable dependencies at the source code level.
#
# Supported lock files: package-lock.json, yarn.lock, Pipfile.lock,
# poetry.lock, go.sum, Gemfile.lock, pom.xml, build.gradle, and more.
scan_filesystem() {
    local target="$1"
    log "Scanning filesystem: $target"

    local common_args
    read -ra common_args <<< "$(build_common_args)"

    trivy filesystem \
        "${common_args[@]}" \
        --scanners vuln,secret,misconfig \
        "$target"
}

# Scan Infrastructure as Code files for misconfigurations.
# Trivy checks against built-in policies derived from CIS benchmarks,
# cloud provider best practices, and Kubernetes security standards.
#
# Supported formats: Terraform (HCL and plan JSON), CloudFormation,
# Kubernetes manifests, Helm charts, Dockerfiles.
#
# Misconfiguration examples it catches:
#   - S3 buckets without encryption
#   - Security groups allowing 0.0.0.0/0 ingress
#   - Kubernetes pods running as root
#   - Missing resource limits in Kubernetes
scan_iac() {
    local target="$1"
    log "Scanning IaC files: $target"

    # IaC scanning uses misconfig scanner, not vuln scanner.
    # Severity filtering still applies -- LOW catches style issues,
    # HIGH and CRITICAL catch security risks.
    trivy config \
        --severity "$SEVERITY" \
        --format "$FORMAT" \
        --exit-code "$EXIT_CODE" \
        --timeout "$TIMEOUT" \
        ${OUTPUT_FILE:+--output "$OUTPUT_FILE"} \
        "$target"
}

# Generate a Software Bill of Materials (SBOM) for a container image.
# An SBOM is a complete inventory of all software components in the image.
#
# SBOMs are increasingly required for:
#   - Government contracts (US Executive Order 14028)
#   - Supply chain security audits
#   - License compliance
#   - Vulnerability tracking over time (scan the SBOM later against new CVEs)
#
# Output formats:
#   - CycloneDX (OWASP standard, widely supported)
#   - SPDX (Linux Foundation standard, ISO/IEC 5962:2021)
generate_sbom() {
    local target="$1"
    local sbom_file="sbom-$(echo "$target" | tr ':/' '-').cdx.json"

    log "Generating SBOM for: $target"
    log "Output: $sbom_file"

    trivy image \
        --format cyclonedx \
        --output "$sbom_file" \
        --timeout "$TIMEOUT" \
        "$target"

    log "SBOM generated: $sbom_file"
    log "To scan this SBOM later: trivy sbom $sbom_file"
}

# Run a comprehensive scan: image vulnerabilities + SBOM generation.
# Use this in release pipelines where you need both vulnerability data
# and a software inventory.
scan_full() {
    local target="$1"
    log "Running full scan for: $target"

    scan_image "$target"
    local scan_exit=$?

    generate_sbom "$target"

    log "Full scan complete."
    return $scan_exit
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------

check_trivy_installed

if [[ $# -lt 2 ]]; then
    usage
fi

SCAN_TYPE="$1"
TARGET="$2"
shift 2

case "$SCAN_TYPE" in
    image)      scan_image "$TARGET" ;;
    filesystem) scan_filesystem "$TARGET" ;;
    iac)        scan_iac "$TARGET" ;;
    sbom)       generate_sbom "$TARGET" ;;
    full)       scan_full "$TARGET" ;;
    *)          usage ;;
esac
