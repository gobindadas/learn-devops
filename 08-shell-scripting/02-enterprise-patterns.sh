#!/usr/bin/env bash
# =============================================================================
# 02-enterprise-patterns.sh -- Production-Grade Shell Scripting Patterns
#
# This script demonstrates patterns used in enterprise environments.
# These patterns prevent outages, aid debugging, and make scripts reliable.
#
# Usage: ./02-enterprise-patterns.sh [-v] [-c config_file] [-e environment]
# =============================================================================

# ---------------------------------------------------------------------------
# PATTERN 1: STRICT MODE
# ---------------------------------------------------------------------------
# -e  Exit immediately if any command exits with a non-zero status
# -u  Treat references to unset variables as errors
# -o pipefail  The return value of a pipeline is the status of the last
#              command to exit with a non-zero status, or zero if all
#              commands exit successfully
set -euo pipefail

# IFS controls word splitting. Setting it to newline+tab prevents bugs
# with filenames containing spaces.
IFS=$'\n\t'

# ---------------------------------------------------------------------------
# PATTERN 2: SCRIPT METADATA AND CONSTANTS
# ---------------------------------------------------------------------------
readonly SCRIPT_NAME="$(basename "${0}")"
readonly SCRIPT_DIR="$(cd "$(dirname "${0}")" && pwd)"
readonly SCRIPT_PID="$$"
readonly LOCK_FILE="/tmp/${SCRIPT_NAME}.lock"
readonly LOG_FILE="/tmp/${SCRIPT_NAME}.log"
readonly CONFIG_FILE_DEFAULT="${SCRIPT_DIR}/config.env"

# ---------------------------------------------------------------------------
# PATTERN 3: COLOR OUTPUT
# ---------------------------------------------------------------------------
# Only use colors when outputting to a terminal (not when piped or redirected)
if [[ -t 1 ]]; then
    readonly RED='\033[0;31m'
    readonly GREEN='\033[0;32m'
    readonly YELLOW='\033[1;33m'
    readonly BLUE='\033[0;34m'
    readonly BOLD='\033[1m'
    readonly RESET='\033[0m'
else
    readonly RED=''
    readonly GREEN=''
    readonly YELLOW=''
    readonly BLUE=''
    readonly BOLD=''
    readonly RESET=''
fi

# ---------------------------------------------------------------------------
# PATTERN 4: LOGGING FUNCTIONS
# ---------------------------------------------------------------------------
# Centralized logging with timestamps and severity levels.
# Logs go to both stderr (for terminal visibility) and a log file.
VERBOSE="${VERBOSE:-false}"

log() {
    local level="${1}"
    shift
    local message="${*}"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"

    local color="${RESET}"
    case "${level}" in
        INFO)  color="${GREEN}" ;;
        WARN)  color="${YELLOW}" ;;
        ERROR) color="${RED}" ;;
        DEBUG) color="${BLUE}" ;;
    esac

    # Always write to log file (without color codes)
    echo "[${timestamp}] [${level}] [${SCRIPT_NAME}:${SCRIPT_PID}] ${message}" >> "${LOG_FILE}" 2>/dev/null || true

    # Skip DEBUG messages unless verbose mode is enabled
    if [[ "${level}" == "DEBUG" && "${VERBOSE}" != "true" ]]; then
        return 0
    fi

    # Write to stderr so log messages do not interfere with stdout data
    echo -e "${color}[${timestamp}] [${level}]${RESET} ${message}" >&2
}

log_info()  { log "INFO"  "$@"; }
log_warn()  { log "WARN"  "$@"; }
log_error() { log "ERROR" "$@"; }
log_debug() { log "DEBUG" "$@"; }

# ---------------------------------------------------------------------------
# PATTERN 5: ERROR HANDLING WITH TRAP
# ---------------------------------------------------------------------------
# trap lets you run a function when the script exits, receives a signal, or
# encounters an error. This guarantees cleanup happens even on failure.

cleanup() {
    local exit_code=$?
    log_debug "Running cleanup (exit code: ${exit_code})"

    # Remove lock file if we created it
    if [[ -f "${LOCK_FILE}" ]]; then
        local lock_pid
        lock_pid="$(cat "${LOCK_FILE}" 2>/dev/null || echo "")"
        if [[ "${lock_pid}" == "${SCRIPT_PID}" ]]; then
            rm -f "${LOCK_FILE}"
            log_debug "Removed lock file"
        fi
    fi

    # Remove any temporary files
    if [[ -n "${TEMP_DIR:-}" && -d "${TEMP_DIR}" ]]; then
        rm -rf "${TEMP_DIR}"
        log_debug "Removed temp directory: ${TEMP_DIR}"
    fi

    if [[ ${exit_code} -ne 0 ]]; then
        log_error "Script exited with code ${exit_code}"
    else
        log_info "Script completed successfully"
    fi

    exit "${exit_code}"
}

on_error() {
    local line="${1}"
    local command="${2}"
    local exit_code="${3}"
    log_error "Command '${command}' failed with exit code ${exit_code} on line ${line}"
}

# Register traps
trap cleanup EXIT
trap 'on_error ${LINENO} "${BASH_COMMAND}" $?' ERR
trap 'log_warn "Received SIGINT, shutting down..."; exit 130' INT
trap 'log_warn "Received SIGTERM, shutting down..."; exit 143' TERM

# ---------------------------------------------------------------------------
# PATTERN 6: USAGE AND ARGUMENT PARSING
# ---------------------------------------------------------------------------
usage() {
    cat <<USAGE
Usage: ${SCRIPT_NAME} [OPTIONS]

Enterprise shell scripting patterns demonstration.

Options:
    -c FILE     Path to config file (default: ${CONFIG_FILE_DEFAULT})
    -e ENV      Target environment (dev|staging|production)
    -v          Enable verbose/debug output
    -h          Show this help message

Examples:
    ${SCRIPT_NAME} -e production
    ${SCRIPT_NAME} -v -c /path/to/config.env -e staging

USAGE
    exit 0
}

parse_args() {
    local config_file="${CONFIG_FILE_DEFAULT}"
    local environment=""
    local verbose="false"

    while getopts ":c:e:vh" opt; do
        case "${opt}" in
            c) config_file="${OPTARG}" ;;
            e) environment="${OPTARG}" ;;
            v) verbose="true" ;;
            h) usage ;;
            :)
                log_error "Option -${OPTARG} requires an argument"
                usage
                ;;
            *)
                log_error "Unknown option: -${OPTARG}"
                usage
                ;;
        esac
    done
    shift $((OPTIND - 1))

    # Validate environment if provided
    if [[ -n "${environment}" ]]; then
        case "${environment}" in
            dev|staging|production) ;;
            *)
                log_error "Invalid environment: ${environment}. Must be dev, staging, or production."
                exit 1
                ;;
        esac
    fi

    # Export parsed values as globals
    VERBOSE="${verbose}"
    CONFIG_FILE="${config_file}"
    ENVIRONMENT="${environment:-dev}"
}

# ---------------------------------------------------------------------------
# PATTERN 7: LOCK FILE -- PREVENT CONCURRENT EXECUTION
# ---------------------------------------------------------------------------
# Prevents two instances of the same script from running simultaneously.
# Critical for backup scripts, deployment scripts, etc.

acquire_lock() {
    if [[ -f "${LOCK_FILE}" ]]; then
        local existing_pid
        existing_pid="$(cat "${LOCK_FILE}" 2>/dev/null || echo "")"

        # Check if the process that created the lock is still running
        if [[ -n "${existing_pid}" ]] && kill -0 "${existing_pid}" 2>/dev/null; then
            log_error "Another instance is running (PID: ${existing_pid}). Exiting."
            exit 1
        else
            log_warn "Stale lock file found (PID: ${existing_pid}). Removing."
            rm -f "${LOCK_FILE}"
        fi
    fi

    echo "${SCRIPT_PID}" > "${LOCK_FILE}"
    log_debug "Lock acquired (PID: ${SCRIPT_PID})"
}

release_lock() {
    rm -f "${LOCK_FILE}"
    log_debug "Lock released"
}

# ---------------------------------------------------------------------------
# PATTERN 8: RETRY LOGIC WITH EXPONENTIAL BACKOFF
# ---------------------------------------------------------------------------
# Many operations (API calls, network requests, database connections) can
# experience transient failures. Retrying with increasing delays avoids
# overwhelming the target service.

retry_with_backoff() {
    local max_attempts="${1}"
    local base_delay="${2}"
    shift 2
    local cmd=("$@")

    local attempt=1
    local delay="${base_delay}"

    while [[ ${attempt} -le ${max_attempts} ]]; do
        log_debug "Attempt ${attempt}/${max_attempts}: ${cmd[*]}"

        if "${cmd[@]}"; then
            log_debug "Command succeeded on attempt ${attempt}"
            return 0
        fi

        if [[ ${attempt} -eq ${max_attempts} ]]; then
            log_error "Command failed after ${max_attempts} attempts: ${cmd[*]}"
            return 1
        fi

        log_warn "Attempt ${attempt} failed, retrying in ${delay}s..."
        sleep "${delay}"

        # Exponential backoff with jitter to avoid thundering herd
        delay=$(( delay * 2 + RANDOM % 3 ))
        attempt=$((attempt + 1))
    done
}

# ---------------------------------------------------------------------------
# PATTERN 9: CONFIG FILE PARSING
# ---------------------------------------------------------------------------
# Parse a simple key=value config file, skipping comments and blank lines.

parse_config() {
    local config_file="${1}"

    if [[ ! -f "${config_file}" ]]; then
        log_warn "Config file not found: ${config_file}"
        return 0
    fi

    log_info "Loading config from: ${config_file}"

    while IFS='=' read -r key value; do
        # Skip empty lines and comments
        [[ -z "${key}" || "${key}" =~ ^[[:space:]]*# ]] && continue

        # Trim whitespace
        key="$(echo "${key}" | xargs)"
        value="$(echo "${value}" | xargs)"

        # Remove surrounding quotes from value
        value="${value%\"}"
        value="${value#\"}"
        value="${value%\'}"
        value="${value#\'}"

        # Export as environment variable
        export "${key}=${value}"
        log_debug "Config: ${key}=${value}"

    done < "${config_file}"
}

# ---------------------------------------------------------------------------
# PATTERN 10: TEMPORARY DIRECTORY HANDLING
# ---------------------------------------------------------------------------
create_temp_dir() {
    TEMP_DIR="$(mktemp -d "/tmp/${SCRIPT_NAME}.XXXXXX")"
    log_debug "Created temp directory: ${TEMP_DIR}"
    echo "${TEMP_DIR}"
}

# ---------------------------------------------------------------------------
# PATTERN 11: PREREQUISITE CHECKS
# ---------------------------------------------------------------------------
# Verify that required commands are available before the script does real work.

check_prerequisites() {
    local required_commands=("curl" "jq" "awk" "sed")
    local missing=()

    for cmd in "${required_commands[@]}"; do
        if ! command -v "${cmd}" &>/dev/null; then
            missing+=("${cmd}")
        fi
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        log_error "Missing required commands: ${missing[*]}"
        log_error "Install them and try again."
        exit 1
    fi

    log_debug "All prerequisites satisfied"
}

# ---------------------------------------------------------------------------
# PATTERN 12: CONFIRMATION PROMPT
# ---------------------------------------------------------------------------
confirm() {
    local message="${1:-Are you sure?}"

    # Skip confirmation in non-interactive mode
    if [[ ! -t 0 ]]; then
        log_debug "Non-interactive mode, skipping confirmation"
        return 0
    fi

    echo -en "${BOLD}${message} [y/N]: ${RESET}" >&2
    local response
    read -r response
    case "${response}" in
        [yY]|[yY][eE][sS]) return 0 ;;
        *) return 1 ;;
    esac
}

# ---------------------------------------------------------------------------
# MAIN FUNCTION
# ---------------------------------------------------------------------------
# Wrapping logic in main() keeps global scope clean and makes the script
# easier to test (you can source the file for its functions without running).

main() {
    parse_args "$@"
    log_info "Starting ${SCRIPT_NAME} (environment: ${ENVIRONMENT})"

    # Acquire lock to prevent concurrent runs
    acquire_lock

    # Check prerequisites
    check_prerequisites

    # Parse config file
    parse_config "${CONFIG_FILE}"

    # Create a temporary working directory
    local temp_dir
    temp_dir="$(create_temp_dir)"
    log_info "Working directory: ${temp_dir}"

    # Demonstrate retry logic
    log_info "Demonstrating retry with backoff (pinging localhost)..."
    if retry_with_backoff 3 1 ping -c 1 -W 1 127.0.0.1; then
        log_info "Connectivity check passed"
    else
        log_warn "Connectivity check failed"
    fi

    # Demonstrate confirmation prompt
    if [[ -t 0 ]]; then
        if confirm "Continue with deployment to ${ENVIRONMENT}?"; then
            log_info "Deployment confirmed"
        else
            log_info "Deployment cancelled by user"
        fi
    else
        log_info "Running in non-interactive mode, skipping confirmation demo"
    fi

    log_info "All patterns demonstrated successfully"
}

# ---------------------------------------------------------------------------
# ENTRY POINT
# ---------------------------------------------------------------------------
# This pattern allows the script to be sourced for testing individual
# functions without executing main().
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
