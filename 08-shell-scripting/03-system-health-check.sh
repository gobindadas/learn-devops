#!/usr/bin/env bash
# =============================================================================
# System Health Check Script
# Performs comprehensive system health checks and outputs a formatted report.
# =============================================================================
set -euo pipefail

# ---------------------------------------------------------------------------
# Defaults and globals
# ---------------------------------------------------------------------------
readonly SCRIPT_NAME="$(basename "$0")"
readonly VERSION="1.0.0"

CPU_WARN=80
CPU_CRIT=95
MEM_WARN=80
MEM_CRIT=95
DISK_WARN=80
DISK_CRIT=95
SSL_WARN_DAYS=30
SSL_CRIT_DAYS=7
PING_HOSTS="8.8.8.8 1.1.1.1"
CHECK_SERVICES="sshd crond"
SSL_HOSTS=""
LOG_LINES=50
OUTPUT_FILE=""

TOTAL_CHECKS=0
OK_COUNT=0
WARN_COUNT=0
CRIT_COUNT=0

# ---------------------------------------------------------------------------
# Color helpers (disabled when stdout is not a terminal)
# ---------------------------------------------------------------------------
if [[ -t 1 ]]; then
    RED='\033[0;31m'
    YELLOW='\033[0;33m'
    GREEN='\033[0;32m'
    BLUE='\033[0;34m'
    BOLD='\033[1m'
    RESET='\033[0m'
else
    RED='' YELLOW='' GREEN='' BLUE='' BOLD='' RESET=''
fi

# ---------------------------------------------------------------------------
# Utility functions
# ---------------------------------------------------------------------------
usage() {
    cat <<EOF
Usage: $SCRIPT_NAME [OPTIONS]

System health check with configurable thresholds.

Options:
  --cpu-warn PCT        CPU warning threshold (default: $CPU_WARN)
  --cpu-crit PCT        CPU critical threshold (default: $CPU_CRIT)
  --mem-warn PCT        Memory warning threshold (default: $MEM_WARN)
  --mem-crit PCT        Memory critical threshold (default: $MEM_CRIT)
  --disk-warn PCT       Disk warning threshold (default: $DISK_WARN)
  --disk-crit PCT       Disk critical threshold (default: $DISK_CRIT)
  --ssl-warn DAYS       SSL cert warning threshold (default: $SSL_WARN_DAYS)
  --ssl-crit DAYS       SSL cert critical threshold (default: $SSL_CRIT_DAYS)
  --ping-hosts "H ..."  Hosts to ping (default: "$PING_HOSTS")
  --services "S ..."    Services to check (default: "$CHECK_SERVICES")
  --ssl-hosts "H ..."   Hosts to check SSL certs (default: none)
  --log-lines N         Number of journal lines to scan (default: $LOG_LINES)
  -o, --output FILE     Also write report to FILE
  -h, --help            Show this help
  -V, --version         Show version
EOF
}

timestamp() { date '+%Y-%m-%d %H:%M:%S'; }

status_label() {
    case "$1" in
        OK)       printf "${GREEN}[  OK  ]${RESET}" ;;
        WARNING)  printf "${YELLOW}[ WARN ]${RESET}" ;;
        CRITICAL) printf "${RED}[ CRIT ]${RESET}" ;;
        *)        printf "[  --  ]" ;;
    esac
}

record_status() {
    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))
    case "$1" in
        OK)       OK_COUNT=$((OK_COUNT + 1)) ;;
        WARNING)  WARN_COUNT=$((WARN_COUNT + 1)) ;;
        CRITICAL) CRIT_COUNT=$((CRIT_COUNT + 1)) ;;
    esac
}

section_header() {
    printf "\n${BOLD}${BLUE}=== %s ===${RESET}\n" "$1"
}

report_line() {
    local status="$1"; shift
    local message="$*"
    record_status "$status"
    printf "  %b  %s\n" "$(status_label "$status")" "$message"
}

# ---------------------------------------------------------------------------
# Parse arguments
# ---------------------------------------------------------------------------
while [[ $# -gt 0 ]]; do
    case "$1" in
        --cpu-warn)     CPU_WARN="$2"; shift 2 ;;
        --cpu-crit)     CPU_CRIT="$2"; shift 2 ;;
        --mem-warn)     MEM_WARN="$2"; shift 2 ;;
        --mem-crit)     MEM_CRIT="$2"; shift 2 ;;
        --disk-warn)    DISK_WARN="$2"; shift 2 ;;
        --disk-crit)    DISK_CRIT="$2"; shift 2 ;;
        --ssl-warn)     SSL_WARN_DAYS="$2"; shift 2 ;;
        --ssl-crit)     SSL_CRIT_DAYS="$2"; shift 2 ;;
        --ping-hosts)   PING_HOSTS="$2"; shift 2 ;;
        --services)     CHECK_SERVICES="$2"; shift 2 ;;
        --ssl-hosts)    SSL_HOSTS="$2"; shift 2 ;;
        --log-lines)    LOG_LINES="$2"; shift 2 ;;
        -o|--output)    OUTPUT_FILE="$2"; shift 2 ;;
        -h|--help)      usage; exit 0 ;;
        -V|--version)   echo "$SCRIPT_NAME $VERSION"; exit 0 ;;
        *)              echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
done

# If an output file is requested, tee everything to it
if [[ -n "$OUTPUT_FILE" ]]; then
    exec > >(tee -a "$OUTPUT_FILE") 2>&1
fi

# ---------------------------------------------------------------------------
# Report header
# ---------------------------------------------------------------------------
printf "${BOLD}System Health Report${RESET}\n"
printf "Host:     %s\n" "$(hostname -f 2>/dev/null || hostname)"
printf "Date:     %s\n" "$(timestamp)"
printf "Kernel:   %s\n" "$(uname -r)"
printf "Uptime:  %s\n" "$(uptime -p 2>/dev/null || uptime)"

# ---------------------------------------------------------------------------
# 1. CPU Usage
# ---------------------------------------------------------------------------
section_header "CPU Usage"

if command -v mpstat &>/dev/null; then
    cpu_idle=$(mpstat 1 1 | awk '/^Average/ { print $NF }')
else
    cpu_idle=$(top -bn2 -d0.5 | grep '^%Cpu' | tail -1 | awk '{print $8}')
fi

if [[ -n "$cpu_idle" ]]; then
    cpu_used=$(awk "BEGIN { printf \"%.1f\", 100 - $cpu_idle }")
    cpu_int=${cpu_used%.*}

    if [[ "$cpu_int" -ge "$CPU_CRIT" ]]; then
        report_line CRITICAL "CPU usage: ${cpu_used}% (threshold: ${CPU_CRIT}%)"
    elif [[ "$cpu_int" -ge "$CPU_WARN" ]]; then
        report_line WARNING "CPU usage: ${cpu_used}% (threshold: ${CPU_WARN}%)"
    else
        report_line OK "CPU usage: ${cpu_used}%"
    fi
else
    report_line WARNING "Could not determine CPU usage"
fi

load_avg=$(awk '{print $1, $2, $3}' /proc/loadavg 2>/dev/null || echo "unknown")
num_cpus=$(nproc 2>/dev/null || echo 1)
printf "  Load average: %s  (CPUs: %s)\n" "$load_avg" "$num_cpus"

# ---------------------------------------------------------------------------
# 2. Memory Usage
# ---------------------------------------------------------------------------
section_header "Memory Usage"

read -r mem_total mem_available < <(
    awk '/MemTotal/ {t=$2} /MemAvailable/ {a=$2} END {print t, a}' /proc/meminfo
)

if [[ -n "$mem_total" && -n "$mem_available" && "$mem_total" -gt 0 ]]; then
    mem_used_pct=$(awk "BEGIN { printf \"%.1f\", (1 - $mem_available/$mem_total) * 100 }")
    mem_used_int=${mem_used_pct%.*}
    mem_total_mb=$((mem_total / 1024))
    mem_avail_mb=$((mem_available / 1024))

    if [[ "$mem_used_int" -ge "$MEM_CRIT" ]]; then
        report_line CRITICAL "Memory usage: ${mem_used_pct}% (${mem_avail_mb}MB free of ${mem_total_mb}MB)"
    elif [[ "$mem_used_int" -ge "$MEM_WARN" ]]; then
        report_line WARNING "Memory usage: ${mem_used_pct}% (${mem_avail_mb}MB free of ${mem_total_mb}MB)"
    else
        report_line OK "Memory usage: ${mem_used_pct}% (${mem_avail_mb}MB free of ${mem_total_mb}MB)"
    fi
else
    report_line WARNING "Could not determine memory usage"
fi

# Swap
read -r swap_total swap_free < <(
    awk '/SwapTotal/ {t=$2} /SwapFree/ {f=$2} END {print t, f}' /proc/meminfo
)
if [[ "$swap_total" -gt 0 ]]; then
    swap_used_pct=$(awk "BEGIN { printf \"%.1f\", (1 - $swap_free/$swap_total) * 100 }")
    printf "  Swap usage: %s%% (%sMB total)\n" "$swap_used_pct" "$((swap_total / 1024))"
else
    printf "  Swap: not configured\n"
fi

# ---------------------------------------------------------------------------
# 3. Disk Usage
# ---------------------------------------------------------------------------
section_header "Disk Usage"

while IFS= read -r line; do
    filesystem=$(echo "$line" | awk '{print $1}')
    mount=$(echo "$line" | awk '{print $6}')
    usage_pct=$(echo "$line" | awk '{print $5}' | tr -d '%')
    size=$(echo "$line" | awk '{print $2}')

    if [[ "$usage_pct" -ge "$DISK_CRIT" ]]; then
        report_line CRITICAL "Disk ${mount} (${filesystem}): ${usage_pct}% used of ${size}"
    elif [[ "$usage_pct" -ge "$DISK_WARN" ]]; then
        report_line WARNING "Disk ${mount} (${filesystem}): ${usage_pct}% used of ${size}"
    else
        report_line OK "Disk ${mount} (${filesystem}): ${usage_pct}% used of ${size}"
    fi
done < <(df -h --output=source,size,used,avail,pcent,target -x tmpfs -x devtmpfs 2>/dev/null | tail -n +2)

# Inode check
while IFS= read -r line; do
    mount=$(echo "$line" | awk '{print $6}')
    inode_pct=$(echo "$line" | awk '{print $5}' | tr -d '%')

    if [[ -n "$inode_pct" && "$inode_pct" =~ ^[0-9]+$ && "$inode_pct" -ge "$DISK_WARN" ]]; then
        report_line WARNING "Inode usage on ${mount}: ${inode_pct}%"
    fi
done < <(df -i --output=source,itotal,iused,iavail,ipcent,target -x tmpfs -x devtmpfs 2>/dev/null | tail -n +2)

# ---------------------------------------------------------------------------
# 4. Network Connectivity
# ---------------------------------------------------------------------------
section_header "Network Connectivity"

for host in $PING_HOSTS; do
    if ping -c 1 -W 3 "$host" &>/dev/null; then
        latency=$(ping -c 1 -W 3 "$host" 2>/dev/null | awk -F'/' '/rtt/ {print $5}')
        report_line OK "Ping $host: ${latency}ms"
    else
        report_line CRITICAL "Ping $host: unreachable"
    fi
done

# DNS resolution
if host google.com &>/dev/null 2>&1 || nslookup google.com &>/dev/null 2>&1; then
    report_line OK "DNS resolution: working"
else
    report_line CRITICAL "DNS resolution: failed"
fi

# ---------------------------------------------------------------------------
# 5. Running Services
# ---------------------------------------------------------------------------
section_header "Services"

for service in $CHECK_SERVICES; do
    if systemctl is-active --quiet "$service" 2>/dev/null; then
        report_line OK "Service $service: active"
    elif systemctl list-unit-files "${service}.service" &>/dev/null 2>&1; then
        report_line CRITICAL "Service $service: inactive or failed"
    else
        report_line WARNING "Service $service: not found"
    fi
done

# Check for any failed units
failed_units=$(systemctl --failed --no-legend 2>/dev/null | wc -l)
if [[ "$failed_units" -gt 0 ]]; then
    report_line WARNING "$failed_units failed systemd unit(s) detected"
    systemctl --failed --no-legend 2>/dev/null | while IFS= read -r line; do
        printf "    %s\n" "$line"
    done
else
    report_line OK "No failed systemd units"
fi

# ---------------------------------------------------------------------------
# 6. Open Ports
# ---------------------------------------------------------------------------
section_header "Open Ports"

if command -v ss &>/dev/null; then
    listening=$(ss -tlnp 2>/dev/null | tail -n +2)
else
    listening=$(netstat -tlnp 2>/dev/null | tail -n +2)
fi

port_count=$(echo "$listening" | grep -c . || true)
report_line OK "$port_count listening TCP port(s)"

echo "$listening" | head -20 | while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    printf "    %s\n" "$line"
done

if [[ "$port_count" -gt 20 ]]; then
    printf "    ... and %d more\n" "$((port_count - 20))"
fi

# ---------------------------------------------------------------------------
# 7. Recent System Errors
# ---------------------------------------------------------------------------
section_header "Recent System Errors"

if command -v journalctl &>/dev/null; then
    error_count=$(journalctl -p err --since "1 hour ago" --no-pager -q 2>/dev/null | wc -l)

    if [[ "$error_count" -gt 50 ]]; then
        report_line CRITICAL "$error_count errors in the last hour"
    elif [[ "$error_count" -gt 10 ]]; then
        report_line WARNING "$error_count errors in the last hour"
    elif [[ "$error_count" -gt 0 ]]; then
        report_line OK "$error_count error(s) in the last hour"
    else
        report_line OK "No errors in the last hour"
    fi

    if [[ "$error_count" -gt 0 ]]; then
        printf "  Recent errors:\n"
        journalctl -p err --since "1 hour ago" --no-pager -q 2>/dev/null | tail -"$LOG_LINES" | while IFS= read -r line; do
            printf "    %s\n" "$line"
        done
    fi
else
    report_line WARNING "journalctl not available, checking /var/log/messages"
    if [[ -r /var/log/messages ]]; then
        error_count=$(grep -ic 'error\|critical\|emergency' /var/log/messages | tail -100 || echo 0)
        report_line OK "Found $error_count error entries in /var/log/messages (last 100 lines checked)"
    fi
fi

# OOM killer check
if dmesg 2>/dev/null | grep -qi "out of memory"; then
    report_line WARNING "OOM killer has been invoked (check dmesg)"
else
    report_line OK "No OOM events detected"
fi

# ---------------------------------------------------------------------------
# 8. SSL Certificate Expiry
# ---------------------------------------------------------------------------
if [[ -n "$SSL_HOSTS" ]]; then
    section_header "SSL Certificate Expiry"

    for host in $SSL_HOSTS; do
        port=443
        if [[ "$host" == *:* ]]; then
            port="${host##*:}"
            host="${host%%:*}"
        fi

        expiry_date=$(echo | openssl s_client -servername "$host" -connect "${host}:${port}" 2>/dev/null \
            | openssl x509 -noout -enddate 2>/dev/null \
            | cut -d= -f2)

        if [[ -n "$expiry_date" ]]; then
            expiry_epoch=$(date -d "$expiry_date" +%s 2>/dev/null)
            now_epoch=$(date +%s)
            days_left=$(( (expiry_epoch - now_epoch) / 86400 ))

            if [[ "$days_left" -le "$SSL_CRIT_DAYS" ]]; then
                report_line CRITICAL "SSL $host: expires in ${days_left} days ($expiry_date)"
            elif [[ "$days_left" -le "$SSL_WARN_DAYS" ]]; then
                report_line WARNING "SSL $host: expires in ${days_left} days ($expiry_date)"
            else
                report_line OK "SSL $host: expires in ${days_left} days"
            fi
        else
            report_line CRITICAL "SSL $host: could not retrieve certificate"
        fi
    done
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
printf "\n${BOLD}${BLUE}=== Summary ===${RESET}\n"
printf "  Total checks: %d\n" "$TOTAL_CHECKS"
printf "  ${GREEN}OK:       %d${RESET}\n" "$OK_COUNT"
printf "  ${YELLOW}Warning:  %d${RESET}\n" "$WARN_COUNT"
printf "  ${RED}Critical: %d${RESET}\n" "$CRIT_COUNT"

if [[ "$CRIT_COUNT" -gt 0 ]]; then
    printf "\n${RED}${BOLD}OVERALL STATUS: CRITICAL${RESET}\n"
    exit 2
elif [[ "$WARN_COUNT" -gt 0 ]]; then
    printf "\n${YELLOW}${BOLD}OVERALL STATUS: WARNING${RESET}\n"
    exit 1
else
    printf "\n${GREEN}${BOLD}OVERALL STATUS: HEALTHY${RESET}\n"
    exit 0
fi
