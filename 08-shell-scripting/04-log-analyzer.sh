#!/usr/bin/env bash
# =============================================================================
# Log Analyzer Script
# Parses Apache/Nginx combined-format access logs and generates a summary
# report including top IPs, URLs, status codes, and anomaly detection.
#
# Expected log format (Combined Log Format):
#   192.168.1.1 - frank [10/Oct/2024:13:55:36 -0700] "GET /index.html HTTP/1.1" 200 2326 "http://example.com" "Mozilla/5.0 ..."
# =============================================================================
set -euo pipefail

readonly SCRIPT_NAME="$(basename "$0")"
readonly VERSION="1.0.0"

# Defaults
TOP_N=10
OUTPUT_FORMAT="text"
ERROR_RATE_THRESHOLD=5
LOG_FILE=""

# ---------------------------------------------------------------------------
# Colors (disabled when not a terminal)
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
# Functions
# ---------------------------------------------------------------------------
usage() {
    cat <<EOF
Usage: $SCRIPT_NAME [OPTIONS] <logfile>

Analyze Apache/Nginx access logs.

Arguments:
  logfile               Path to the access log (supports .gz compressed files)

Options:
  -n, --top N           Number of top results to display (default: $TOP_N)
  -f, --format FORMAT   Output format: text or csv (default: $OUTPUT_FORMAT)
  -e, --error-rate PCT  Error rate threshold for anomaly alert (default: $ERROR_RATE_THRESHOLD)
  -h, --help            Show this help
  -V, --version         Show version
EOF
}

die() { printf "${RED}ERROR: %s${RESET}\n" "$*" >&2; exit 1; }

section() { printf "\n${BOLD}${BLUE}--- %s ---${RESET}\n" "$1"; }

# Read log content, transparently handling gzip
read_log() {
    local file="$1"
    if [[ "$file" == *.gz ]]; then
        if command -v zcat &>/dev/null; then
            zcat "$file"
        else
            gzip -dc "$file"
        fi
    else
        cat "$file"
    fi
}

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------
while [[ $# -gt 0 ]]; do
    case "$1" in
        -n|--top)       TOP_N="$2"; shift 2 ;;
        -f|--format)    OUTPUT_FORMAT="$2"; shift 2 ;;
        -e|--error-rate) ERROR_RATE_THRESHOLD="$2"; shift 2 ;;
        -h|--help)      usage; exit 0 ;;
        -V|--version)   echo "$SCRIPT_NAME $VERSION"; exit 0 ;;
        -*)             die "Unknown option: $1" ;;
        *)              LOG_FILE="$1"; shift ;;
    esac
done

[[ -z "$LOG_FILE" ]] && { usage >&2; die "No log file specified"; }
[[ -f "$LOG_FILE" ]] || die "File not found: $LOG_FILE"
[[ -r "$LOG_FILE" ]] || die "File not readable: $LOG_FILE"

# ---------------------------------------------------------------------------
# Parse the log into a temp file for multiple passes
# ---------------------------------------------------------------------------
TMPDIR_WORK=$(mktemp -d)
trap 'rm -rf "$TMPDIR_WORK"' EXIT

log_data="${TMPDIR_WORK}/log_data"
read_log "$LOG_FILE" > "$log_data"

total_lines=$(wc -l < "$log_data")
[[ "$total_lines" -eq 0 ]] && die "Log file is empty"

printf "${BOLD}Log Analysis Report${RESET}\n"
printf "File:         %s\n" "$LOG_FILE"
printf "Total lines:  %s\n" "$total_lines"
printf "Generated:    %s\n" "$(date '+%Y-%m-%d %H:%M:%S')"

# ---------------------------------------------------------------------------
# Top IPs
# ---------------------------------------------------------------------------
section "Top $TOP_N Client IPs"

if [[ "$OUTPUT_FORMAT" == "csv" ]]; then
    printf "rank,ip,count,percent\n"
    awk '{print $1}' "$log_data" \
        | sort | uniq -c | sort -rn | head -"$TOP_N" \
        | awk -v total="$total_lines" '{
            pct = ($1 / total) * 100
            printf "%d,%s,%d,%.2f%%\n", NR, $2, $1, pct
        }'
else
    printf "  %-6s %-20s %10s %8s\n" "Rank" "IP Address" "Count" "Percent"
    printf "  %-6s %-20s %10s %8s\n" "----" "----------" "-----" "-------"
    awk '{print $1}' "$log_data" \
        | sort | uniq -c | sort -rn | head -"$TOP_N" \
        | awk -v total="$total_lines" '{
            pct = ($1 / total) * 100
            printf "  %-6d %-20s %10d %7.2f%%\n", NR, $2, $1, pct
        }'
fi

# ---------------------------------------------------------------------------
# Top URLs
# ---------------------------------------------------------------------------
section "Top $TOP_N Requested URLs"

if [[ "$OUTPUT_FORMAT" == "csv" ]]; then
    printf "rank,url,count,percent\n"
    awk -F'"' '{split($2, req, " "); print req[2]}' "$log_data" \
        | sort | uniq -c | sort -rn | head -"$TOP_N" \
        | awk -v total="$total_lines" '{
            pct = ($1 / total) * 100
            printf "%d,%s,%d,%.2f%%\n", NR, $2, $1, pct
        }'
else
    printf "  %-6s %-50s %10s %8s\n" "Rank" "URL" "Count" "Percent"
    printf "  %-6s %-50s %10s %8s\n" "----" "---" "-----" "-------"
    awk -F'"' '{split($2, req, " "); print req[2]}' "$log_data" \
        | sort | uniq -c | sort -rn | head -"$TOP_N" \
        | awk -v total="$total_lines" '{
            pct = ($1 / total) * 100
            printf "  %-6d %-50s %10d %7.2f%%\n", NR, $2, $1, pct
        }'
fi

# ---------------------------------------------------------------------------
# HTTP Methods
# ---------------------------------------------------------------------------
section "HTTP Methods"

awk -F'"' '{split($2, req, " "); print req[1]}' "$log_data" \
    | sort | uniq -c | sort -rn \
    | awk -v total="$total_lines" '{
        pct = ($1 / total) * 100
        printf "  %-10s %10d  (%6.2f%%)\n", $2, $1, pct
    }'

# ---------------------------------------------------------------------------
# Status Code Distribution
# ---------------------------------------------------------------------------
section "Status Code Distribution"

awk '{print $9}' "$log_data" | grep -E '^[0-9]{3}$' \
    | sort | uniq -c | sort -rn \
    | awk -v total="$total_lines" '{
        pct = ($1 / total) * 100
        code = $2

        if (code >= 200 && code < 300)      label = "Success"
        else if (code >= 300 && code < 400)  label = "Redirect"
        else if (code >= 400 && code < 500)  label = "Client Error"
        else if (code >= 500)                label = "Server Error"
        else                                 label = "Other"

        printf "  %-6s %-15s %10d  (%6.2f%%)\n", code, label, $1, pct
    }'

# Category summary
status_counts="${TMPDIR_WORK}/status_counts"
awk '{print $9}' "$log_data" | grep -E '^[0-9]{3}$' > "$status_counts"

count_2xx=$(grep -c '^2' "$status_counts" || true)
count_3xx=$(grep -c '^3' "$status_counts" || true)
count_4xx=$(grep -c '^4' "$status_counts" || true)
count_5xx=$(grep -c '^5' "$status_counts" || true)

printf "\n  Summary: 2xx=%d  3xx=%d  4xx=%d  5xx=%d\n" \
    "$count_2xx" "$count_3xx" "$count_4xx" "$count_5xx"

# ---------------------------------------------------------------------------
# Response Size Statistics
# ---------------------------------------------------------------------------
section "Response Size Statistics"

awk '{if ($10 ~ /^[0-9]+$/) print $10}' "$log_data" \
    | awk '{
        sum += $1; count++
        if (NR == 1 || $1 < min) min = $1
        if (NR == 1 || $1 > max) max = $1
    }
    END {
        if (count > 0) {
            avg = sum / count
            printf "  Total transferred: %.2f MB\n", sum / 1048576
            printf "  Average response:  %.0f bytes\n", avg
            printf "  Min response:      %d bytes\n", min
            printf "  Max response:      %d bytes\n", max
        }
    }'

# ---------------------------------------------------------------------------
# Hourly Traffic Distribution
# ---------------------------------------------------------------------------
section "Hourly Traffic Distribution"

awk -F'[\\[:]' '{print $3}' "$log_data" \
    | sort | uniq -c | sort -k2 -n \
    | awk -v total="$total_lines" '{
        pct = ($1 / total) * 100
        bar_len = int(pct * 2)
        bar = ""
        for (i = 0; i < bar_len; i++) bar = bar "#"
        printf "  Hour %02d: %8d (%5.1f%%) %s\n", $2, $1, pct, bar
    }'

# ---------------------------------------------------------------------------
# Anomaly Detection
# ---------------------------------------------------------------------------
section "Anomaly Detection"

anomaly_found=0

# High error rate
total_status=$(wc -l < "$status_counts")
if [[ "$total_status" -gt 0 ]]; then
    error_total=$((count_4xx + count_5xx))
    error_rate=$(awk "BEGIN { printf \"%.2f\", ($error_total / $total_status) * 100 }")
    error_rate_int=${error_rate%.*}

    if [[ "$error_rate_int" -ge "$ERROR_RATE_THRESHOLD" ]]; then
        printf "  ${RED}[ALERT]${RESET} High error rate: %s%% (%d errors out of %d requests)\n" \
            "$error_rate" "$error_total" "$total_status"
        anomaly_found=1

        if [[ "$count_5xx" -gt 0 ]]; then
            printf "  ${YELLOW}  Server errors (5xx): %d${RESET}\n" "$count_5xx"
        fi
    fi
fi

# SQL injection attempts
sqli_patterns='(\bunion\b.*\bselect\b|%27|'\''.*\bor\b.*=|%2527|benchmark\(|sleep\(|%00)'
sqli_count=$(grep -icE "$sqli_patterns" "$log_data" || true)
if [[ "$sqli_count" -gt 0 ]]; then
    printf "  ${RED}[ALERT]${RESET} Possible SQL injection attempts: %d\n" "$sqli_count"
    grep -iE "$sqli_patterns" "$log_data" | head -5 | while IFS= read -r line; do
        printf "    %s\n" "$line"
    done
    anomaly_found=1
fi

# Directory traversal attempts
traversal_count=$(grep -cE '(\.\./|\.\.\\|%2e%2e)' "$log_data" || true)
if [[ "$traversal_count" -gt 0 ]]; then
    printf "  ${RED}[ALERT]${RESET} Directory traversal attempts: %d\n" "$traversal_count"
    grep -E '(\.\./|\.\.\\|%2e%2e)' "$log_data" | head -5 | while IFS= read -r line; do
        printf "    %s\n" "$line"
    done
    anomaly_found=1
fi

# Shellshock attempts
shellshock_count=$(grep -cE '\(\)\s*\{' "$log_data" || true)
if [[ "$shellshock_count" -gt 0 ]]; then
    printf "  ${RED}[ALERT]${RESET} Possible Shellshock attempts: %d\n" "$shellshock_count"
    anomaly_found=1
fi

# Unusually high request rate from single IP (more than 10% of traffic)
awk '{print $1}' "$log_data" | sort | uniq -c | sort -rn | head -5 \
    | while IFS= read -r line; do
        count=$(echo "$line" | awk '{print $1}')
        ip=$(echo "$line" | awk '{print $2}')
        pct=$(awk "BEGIN { printf \"%.1f\", ($count / $total_lines) * 100 }")
        pct_int=${pct%.*}
        if [[ "$pct_int" -ge 10 ]]; then
            printf "  ${YELLOW}[WARN]${RESET} IP %s generated %s%% of traffic (%d requests)\n" \
                "$ip" "$pct" "$count"
            anomaly_found=1
        fi
    done

if [[ "$anomaly_found" -eq 0 ]]; then
    printf "  ${GREEN}No anomalies detected.${RESET}\n"
fi

# ---------------------------------------------------------------------------
# Final summary
# ---------------------------------------------------------------------------
section "Summary"
printf "  Total requests:    %d\n" "$total_lines"
printf "  Unique IPs:        %d\n" "$(awk '{print $1}' "$log_data" | sort -u | wc -l)"
printf "  Unique URLs:       %d\n" "$(awk -F'"' '{split($2,r," "); print r[2]}' "$log_data" | sort -u | wc -l)"
printf "  Success rate:      %.2f%%\n" "$(awk "BEGIN { printf \"%.2f\", ($count_2xx / $total_lines) * 100 }")"
printf "  Error rate:        %.2f%%\n" "$(awk "BEGIN { printf \"%.2f\", (($count_4xx + $count_5xx) / $total_lines) * 100 }")"
