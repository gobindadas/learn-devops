#!/usr/bin/env bash
# ==========================================================================
# docker-security-scan.sh -- Scan Docker images for vulnerabilities
# ==========================================================================
# This script uses Trivy (https://trivy.dev) to scan a Docker image for
# known CVEs in OS packages and application dependencies.
#
# Trivy is the most widely adopted open-source scanner; it is also the
# engine behind Amazon ECR scanning and is integrated into Harbor, GitLab,
# and many CI/CD platforms.
#
# --------------------------------------------------------------------------
# Installing Trivy
# --------------------------------------------------------------------------
#
#   Fedora / RHEL / CentOS:
#     sudo dnf install -y trivy          # if the repo is configured
#     # -- or via the official RPM repo:
#     sudo rpm --import https://aquasecurity.github.io/trivy-repo/rpm/public.key
#     cat << 'REPO' | sudo tee /etc/yum.repos.d/trivy.repo
#     [trivy]
#     name=Trivy repository
#     baseurl=https://aquasecurity.github.io/trivy-repo/rpm/releases/$basearch/
#     gpgcheck=1
#     enabled=1
#     gpgkey=https://aquasecurity.github.io/trivy-repo/rpm/public.key
#     REPO
#     sudo dnf install -y trivy
#
#   Ubuntu / Debian:
#     sudo apt-get install -y wget apt-transport-https gnupg
#     wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | \
#         gpg --dearmor | sudo tee /usr/share/keyrings/trivy.gpg > /dev/null
#     echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] \
#         https://aquasecurity.github.io/trivy-repo/deb generic main" | \
#         sudo tee /etc/apt/sources.list.d/trivy.list
#     sudo apt-get update && sudo apt-get install -y trivy
#
#   macOS (Homebrew):
#     brew install trivy
#
#   Docker (no install needed -- runs Trivy itself in a container):
#     docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
#         aquasec/trivy:latest image <IMAGE>
#
# ==========================================================================

set -euo pipefail

# --------------------------------------------------------------------------
# Configuration
# --------------------------------------------------------------------------
IMAGE="${1:-}"
SEVERITY="${TRIVY_SEVERITY:-CRITICAL,HIGH}"
FORMAT="${TRIVY_FORMAT:-table}"
EXIT_CODE="${TRIVY_EXIT_CODE:-1}"

# --------------------------------------------------------------------------
# Usage
# --------------------------------------------------------------------------
usage() {
    cat <<EOF
Usage: $(basename "$0") <image_name:tag>

Scan a Docker image for known vulnerabilities using Trivy.

Examples:
    $(basename "$0") taskmanager:prod
    $(basename "$0") myregistry.io/app:v2.1.0

Environment overrides:
    TRIVY_SEVERITY    Comma-separated severity levels (default: CRITICAL,HIGH)
    TRIVY_FORMAT      Output format: table, json, sarif (default: table)
    TRIVY_EXIT_CODE   Exit code when vulnerabilities found (default: 1)
EOF
    exit 1
}

if [[ -z "$IMAGE" ]]; then
    usage
fi

# --------------------------------------------------------------------------
# Pre-flight: verify Trivy is installed
# --------------------------------------------------------------------------
if ! command -v trivy &>/dev/null; then
    echo "ERROR: Trivy is not installed."
    echo "       See the install instructions at the top of this script."
    echo ""
    echo "Quick option -- run Trivy via Docker (no install required):"
    echo "  docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \\"
    echo "      aquasec/trivy:latest image $IMAGE"
    exit 1
fi

echo "========================================"
echo "  Docker Image Security Scan"
echo "========================================"
echo "Image:      $IMAGE"
echo "Severities: $SEVERITY"
echo "Format:     $FORMAT"
echo "----------------------------------------"
echo ""

# --------------------------------------------------------------------------
# Step 1: Vulnerability scan
# --------------------------------------------------------------------------
# --severity   : only report vulnerabilities at these levels
# --exit-code  : return non-zero if vulnerabilities are found (useful in CI)
# --ignore-unfixed : skip CVEs that have no available patch yet -- you
#                    cannot fix these, so flagging them adds noise
# --------------------------------------------------------------------------
echo "[1/3] Scanning for OS and library vulnerabilities..."
echo ""
trivy image \
    --severity "$SEVERITY" \
    --format "$FORMAT" \
    --exit-code 0 \
    --ignore-unfixed \
    "$IMAGE"

echo ""

# --------------------------------------------------------------------------
# Step 2: Configuration scan (misconfigured Dockerfiles / Compose files)
# --------------------------------------------------------------------------
echo "[2/3] Scanning for Dockerfile misconfigurations..."
echo ""
trivy config \
    --severity "$SEVERITY" \
    --format "$FORMAT" \
    --exit-code 0 \
    .

echo ""

# --------------------------------------------------------------------------
# Step 3: Secret detection
# --------------------------------------------------------------------------
# Trivy can detect accidentally embedded secrets (API keys, passwords,
# private keys) inside the image filesystem.
# --------------------------------------------------------------------------
echo "[3/3] Scanning for embedded secrets..."
echo ""
trivy image \
    --scanners secret \
    --format "$FORMAT" \
    --exit-code 0 \
    "$IMAGE"

echo ""
echo "========================================"
echo "  Scan complete"
echo "========================================"

# --------------------------------------------------------------------------
# Final gate: exit with non-zero if CRITICAL or HIGH CVEs exist.
# In CI pipelines this prevents deploying vulnerable images.
# --------------------------------------------------------------------------
echo ""
echo "Running final gate check (exit code $EXIT_CODE if vulnerabilities found)..."
trivy image \
    --severity "$SEVERITY" \
    --exit-code "$EXIT_CODE" \
    --ignore-unfixed \
    --quiet \
    "$IMAGE"

echo ""
echo "No $SEVERITY vulnerabilities found -- image passed."
