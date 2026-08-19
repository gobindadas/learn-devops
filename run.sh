#!/usr/bin/env bash
# =============================================================================
# run.sh — Stop any running instance of the application, then start fresh.
#
# Usage:
#   ./run.sh                    # Start the Flask app (default)
#   ./run.sh --stack             # Start the full Docker Compose stack
#   ./run.sh --monitoring        # Start the monitoring stack
#   ./run.sh --all               # Start everything
#   ./run.sh --stop              # Stop everything without restarting
#   ./run.sh --status            # Show status of all services
#   ./run.sh --help              # Show this help message
# =============================================================================
set -euo pipefail

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="${PROJECT_ROOT}/01-docker"
MONITORING_DIR="${PROJECT_ROOT}/04-monitoring"
LOG_DIR="${PROJECT_ROOT}/logs"
PID_FILE="${PROJECT_ROOT}/.app.pid"
APP_PORT="${APP_PORT:-5000}"
LOG_FILE="${LOG_DIR}/app.log"

# ---------------------------------------------------------------------------
# Colors for terminal output
# ---------------------------------------------------------------------------
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------
log_info()  { echo -e "${GREEN}[INFO]${NC}  $(date '+%Y-%m-%d %H:%M:%S') $*"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC}  $(date '+%Y-%m-%d %H:%M:%S') $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') $*"; }
log_step()  { echo -e "${BLUE}[STEP]${NC}  $(date '+%Y-%m-%d %H:%M:%S') $*"; }

# ---------------------------------------------------------------------------
# Cleanup trap — runs on EXIT, INT, TERM to ensure graceful shutdown
# ---------------------------------------------------------------------------
cleanup() {
    local exit_code=$?
    if [[ ${exit_code} -ne 0 ]]; then
        log_error "Script exited with code ${exit_code}"
    fi
    exit "${exit_code}"
}
trap cleanup EXIT INT TERM

# ---------------------------------------------------------------------------
# Preflight checks
# ---------------------------------------------------------------------------
check_dependencies() {
    local missing=()

    for cmd in docker python3 pip3; do
        if ! command -v "${cmd}" &>/dev/null; then
            missing+=("${cmd}")
        fi
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        log_warn "Missing optional dependencies: ${missing[*]}"
        log_warn "Some features may not work. Install them to use all modules."
    fi

    if ! command -v docker &>/dev/null; then
        log_warn "Docker is not installed. Docker-based commands will be skipped."
        return 0
    fi

    if ! docker info &>/dev/null 2>&1; then
        log_warn "Docker daemon is not running. Docker-based commands will be skipped."
    fi
}

# ---------------------------------------------------------------------------
# Stop functions
# ---------------------------------------------------------------------------
stop_flask_app() {
    log_step "Stopping Flask application..."

    # Stop via PID file
    if [[ -f "${PID_FILE}" ]]; then
        local pid
        pid=$(cat "${PID_FILE}")
        if kill -0 "${pid}" 2>/dev/null; then
            log_info "Stopping Flask app (PID: ${pid})..."
            kill "${pid}" 2>/dev/null || true
            # Wait up to 10 seconds for graceful shutdown
            local wait_count=0
            while kill -0 "${pid}" 2>/dev/null && [[ ${wait_count} -lt 10 ]]; do
                sleep 1
                ((wait_count++))
            done
            # Force kill if still running
            if kill -0 "${pid}" 2>/dev/null; then
                log_warn "Graceful shutdown timed out, force killing..."
                kill -9 "${pid}" 2>/dev/null || true
            fi
            log_info "Flask app stopped."
        else
            log_info "PID ${pid} is not running (stale PID file)."
        fi
        rm -f "${PID_FILE}"
    fi

    # Also kill any process on the app port
    local port_pid
    port_pid=$(lsof -ti:"${APP_PORT}" 2>/dev/null || true)
    if [[ -n "${port_pid}" ]]; then
        log_info "Killing process on port ${APP_PORT} (PID: ${port_pid})..."
        kill "${port_pid}" 2>/dev/null || true
        sleep 1
        kill -9 "${port_pid}" 2>/dev/null || true
    fi
}

stop_docker_stack() {
    log_step "Stopping Docker Compose application stack..."

    if ! command -v docker &>/dev/null || ! docker info &>/dev/null 2>&1; then
        log_warn "Docker not available, skipping Docker stack shutdown."
        return 0
    fi

    if [[ -f "${APP_DIR}/docker-compose.yml" ]]; then
        cd "${APP_DIR}"
        docker compose down --remove-orphans 2>/dev/null || \
            docker-compose down --remove-orphans 2>/dev/null || \
            log_warn "No running Docker Compose stack found in ${APP_DIR}."
        cd "${PROJECT_ROOT}"
    fi
}

stop_monitoring_stack() {
    log_step "Stopping monitoring stack..."

    if ! command -v docker &>/dev/null || ! docker info &>/dev/null 2>&1; then
        log_warn "Docker not available, skipping monitoring stack shutdown."
        return 0
    fi

    if [[ -f "${MONITORING_DIR}/docker-compose.yml" ]]; then
        cd "${MONITORING_DIR}"
        docker compose down --remove-orphans 2>/dev/null || \
            docker-compose down --remove-orphans 2>/dev/null || \
            log_warn "No running monitoring stack found in ${MONITORING_DIR}."
        cd "${PROJECT_ROOT}"
    fi
}

stop_all() {
    log_step "=== Stopping all services ==="
    stop_flask_app
    stop_docker_stack
    stop_monitoring_stack
    log_info "All services stopped."
}

# ---------------------------------------------------------------------------
# Start functions
# ---------------------------------------------------------------------------
start_flask_app() {
    log_step "Starting Flask application..."

    if ! command -v python3 &>/dev/null; then
        log_error "python3 is not installed. Please install Python 3.8+ first."
        log_info "  On Fedora/RHEL: sudo dnf install python3 python3-pip"
        log_info "  On Ubuntu/Debian: sudo apt install python3 python3-pip"
        return 1
    fi

    mkdir -p "${LOG_DIR}"

    # Install dependencies if requirements.txt exists
    if [[ -f "${APP_DIR}/app/requirements.txt" ]]; then
        log_info "Installing Python dependencies..."
        pip3 install -r "${APP_DIR}/app/requirements.txt" --quiet 2>/dev/null || \
            pip3 install -r "${APP_DIR}/app/requirements.txt" --user --quiet
    fi

    # Start the Flask app in the background
    log_info "Starting Flask app on port ${APP_PORT}..."
    cd "${APP_DIR}/app"
    FLASK_APP=server.py FLASK_ENV=development python3 -m flask run \
        --host=0.0.0.0 \
        --port="${APP_PORT}" \
        >> "${LOG_FILE}" 2>&1 &
    local pid=$!
    echo "${pid}" > "${PID_FILE}"
    cd "${PROJECT_ROOT}"

    # Wait for the app to become healthy
    local wait_count=0
    while [[ ${wait_count} -lt 15 ]]; do
        if curl -s "http://localhost:${APP_PORT}/health" &>/dev/null; then
            log_info "Flask app is running on http://localhost:${APP_PORT} (PID: ${pid})"
            log_info "Logs: ${LOG_FILE}"
            return 0
        fi
        sleep 1
        ((wait_count++))
    done

    log_warn "App started but health check not responding yet. Check logs: ${LOG_FILE}"
}

start_docker_stack() {
    log_step "Starting Docker Compose application stack..."

    if ! command -v docker &>/dev/null; then
        log_error "Docker is not installed. Please install Docker first."
        log_info "  See: https://docs.docker.com/engine/install/"
        return 1
    fi

    if ! docker info &>/dev/null 2>&1; then
        log_error "Docker daemon is not running. Start it first."
        log_info "  sudo systemctl start docker"
        return 1
    fi

    if [[ ! -f "${APP_DIR}/docker-compose.yml" ]]; then
        log_error "docker-compose.yml not found in ${APP_DIR}"
        return 1
    fi

    # Create .env from example if it doesn't exist
    if [[ ! -f "${APP_DIR}/.env" ]] && [[ -f "${APP_DIR}/.env.example" ]]; then
        log_info "Creating .env from .env.example..."
        cp "${APP_DIR}/.env.example" "${APP_DIR}/.env"
    fi

    cd "${APP_DIR}"
    log_info "Building and starting containers..."
    docker compose up -d --build 2>/dev/null || docker-compose up -d --build
    cd "${PROJECT_ROOT}"

    log_info "Docker stack is starting. Check status with: docker compose -f ${APP_DIR}/docker-compose.yml ps"
}

start_monitoring_stack() {
    log_step "Starting monitoring stack..."

    if ! command -v docker &>/dev/null || ! docker info &>/dev/null 2>&1; then
        log_error "Docker is not available. Cannot start monitoring stack."
        return 1
    fi

    if [[ ! -f "${MONITORING_DIR}/docker-compose.yml" ]]; then
        log_error "docker-compose.yml not found in ${MONITORING_DIR}"
        return 1
    fi

    cd "${MONITORING_DIR}"
    log_info "Starting monitoring containers..."
    docker compose up -d 2>/dev/null || docker-compose up -d
    cd "${PROJECT_ROOT}"

    log_info "Monitoring stack is starting."
    log_info "  Prometheus:   http://localhost:9090"
    log_info "  Grafana:      http://localhost:3000 (admin/admin)"
    log_info "  Alertmanager: http://localhost:9093"
}

# ---------------------------------------------------------------------------
# Status
# ---------------------------------------------------------------------------
show_status() {
    echo ""
    echo "============================="
    echo "  Service Status Overview"
    echo "============================="
    echo ""

    # Flask app
    if [[ -f "${PID_FILE}" ]] && kill -0 "$(cat "${PID_FILE}")" 2>/dev/null; then
        log_info "Flask App:      RUNNING (PID: $(cat "${PID_FILE}"), Port: ${APP_PORT})"
    else
        log_warn "Flask App:      STOPPED"
    fi

    # Docker stacks
    if command -v docker &>/dev/null && docker info &>/dev/null 2>&1; then
        echo ""
        log_info "Docker containers:"
        docker ps --format "  {{.Names}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null || true
    else
        log_warn "Docker:         NOT AVAILABLE"
    fi

    echo ""
}

# ---------------------------------------------------------------------------
# Help
# ---------------------------------------------------------------------------
show_help() {
    cat <<'HELP'

  learn-devops / run.sh
  =====================

  A single entry-point to manage the tutorial application and its
  supporting services. The script always stops existing instances
  before starting new ones, so you get a clean slate every time.

  USAGE
    ./run.sh [OPTION]

  OPTIONS
    (none)           Start the Flask app directly (no Docker)
    --stack          Start the full Docker Compose app stack
                     (Flask + Redis + PostgreSQL)
    --monitoring     Start the monitoring stack
                     (Prometheus + Grafana + Alertmanager + Loki)
    --all            Start everything (app stack + monitoring)
    --stop           Stop all services without restarting
    --status         Show the status of all services
    --help           Show this help message

  ENVIRONMENT VARIABLES
    APP_PORT         Port for the Flask app (default: 5000)

  EXAMPLES
    ./run.sh                     # Quick start for local development
    ./run.sh --stack             # Full containerized stack
    APP_PORT=8080 ./run.sh       # Run on a different port
    ./run.sh --all               # Everything, including monitoring
    ./run.sh --stop              # Clean shutdown of all services

HELP
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
    echo ""
    echo "============================================"
    echo "  learn-devops — Application Runner"
    echo "============================================"
    echo ""

    check_dependencies

    case "${1:-}" in
        --stack)
            stop_docker_stack
            stop_flask_app
            start_docker_stack
            ;;
        --monitoring)
            stop_monitoring_stack
            start_monitoring_stack
            ;;
        --all)
            stop_all
            start_docker_stack
            start_monitoring_stack
            ;;
        --stop)
            stop_all
            ;;
        --status)
            show_status
            ;;
        --help|-h)
            show_help
            ;;
        "")
            stop_flask_app
            start_flask_app
            ;;
        *)
            log_error "Unknown option: ${1}"
            show_help
            exit 1
            ;;
    esac

    echo ""
    log_info "Done. Run './run.sh --status' to check service status."
    echo ""
}

main "$@"
