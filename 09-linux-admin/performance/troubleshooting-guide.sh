#!/usr/bin/env bash
# =============================================================================
# Linux Performance Troubleshooting Guide
# =============================================================================
# Structured around the USE Method by Brendan Gregg:
#   U - Utilization: how busy is the resource? (percentage over time)
#   S - Saturation:  how much extra work is queued? (queue lengths, waits)
#   E - Errors:      are there error events? (failed requests, hardware faults)
#
# For every resource (CPU, memory, disk, network), check all three.
# This systematic approach prevents you from overlooking a bottleneck.
#
# Reference: https://www.brendangregg.com/usemethod.html
#
# Usage:
#   ./troubleshooting-guide.sh              # Show menu
#   ./troubleshooting-guide.sh cpu          # Run CPU diagnostics
#   ./troubleshooting-guide.sh memory       # Run memory diagnostics
#   ./troubleshooting-guide.sh disk         # Run disk I/O diagnostics
#   ./troubleshooting-guide.sh network      # Run network diagnostics
#   ./troubleshooting-guide.sh quick        # Quick overall health check
#   ./troubleshooting-guide.sh all          # Run all diagnostics
# =============================================================================

set -euo pipefail

SAMPLES="${SAMPLES:-3}"
INTERVAL="${INTERVAL:-1}"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

section() {
    printf '\n%s\n' "================================================================="
    printf '%s\n' "  $1"
    printf '%s\n\n' "================================================================="
}

subsection() {
    printf '--- %s ---\n\n' "$1"
}

check_command() {
    if ! command -v "$1" &>/dev/null; then
        printf '[SKIP] %s not installed\n\n' "$1"
        return 1
    fi
    return 0
}

# ---------------------------------------------------------------------------
# CPU Diagnostics
# ---------------------------------------------------------------------------

cpu_utilization() {
    subsection "CPU Utilization"

    # uptime: quick look at 1/5/15-minute load averages.
    # Rule of thumb: load average > number of CPU cores = overloaded.
    printf 'Load averages (1, 5, 15 min) and CPU count:\n'
    uptime
    nproc
    printf '\n'

    # mpstat: per-CPU breakdown. Look at %%idle -- low idle means high utilization.
    # %%usr = user-space, %%sys = kernel, %%iowait = waiting on disk.
    if check_command mpstat; then
        printf 'Per-CPU utilization (%s samples at %ss intervals):\n' "$SAMPLES" "$INTERVAL"
        mpstat -P ALL "$INTERVAL" "$SAMPLES"
        printf '\n'
    fi

    # top: snapshot of top CPU-consuming processes.
    printf 'Top 10 CPU-consuming processes:\n'
    ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | head -11
    printf '\n'
}

cpu_saturation() {
    subsection "CPU Saturation"

    # vmstat: the 'r' column shows runnable processes (run queue length).
    # If r > number of CPUs consistently, the CPU is saturated.
    printf 'Run queue length (r column) -- values > CPU count indicate saturation:\n'
    vmstat "$INTERVAL" "$SAMPLES"
    printf '\n'
}

cpu_errors() {
    subsection "CPU Errors"

    # Machine check exceptions (MCE) indicate hardware CPU errors.
    printf 'Checking dmesg for CPU/MCE errors:\n'
    if dmesg 2>/dev/null | grep -i -E 'mce|machine.check|cpu.*error|hardware.error' | tail -10; then
        :
    else
        printf '(No CPU errors found in dmesg)\n'
    fi
    printf '\n'
}

run_cpu() {
    section "CPU DIAGNOSTICS (USE Method)"
    cpu_utilization
    cpu_saturation
    cpu_errors
}

# ---------------------------------------------------------------------------
# Memory Diagnostics
# ---------------------------------------------------------------------------

memory_utilization() {
    subsection "Memory Utilization"

    # free: shows total, used, free, buffers/cache.
    # 'available' is the best indicator of how much memory is actually free
    # for applications (it accounts for reclaimable cache).
    printf 'Memory usage:\n'
    free -h
    printf '\n'

    # vmstat memory columns: swpd = swap used, free = free RAM,
    # buff = buffer cache, cache = page cache.
    printf 'vmstat memory overview:\n'
    vmstat -s | head -10
    printf '\n'

    printf 'Top 10 memory-consuming processes:\n'
    ps -eo pid,user,%mem,rss,comm --sort=-%mem | head -11
    printf '\n'
}

memory_saturation() {
    subsection "Memory Saturation"

    # vmstat: si (swap in) and so (swap out) columns.
    # Non-zero values mean the system is actively swapping -- a sign of
    # memory pressure.
    printf 'Swap activity (si/so columns -- non-zero = memory pressure):\n'
    vmstat "$INTERVAL" "$SAMPLES"
    printf '\n'

    # /proc/meminfo swap details.
    printf 'Swap usage:\n'
    grep -i swap /proc/meminfo
    printf '\n'
}

memory_errors() {
    subsection "Memory Errors"

    # OOM killer events in dmesg or journal.
    printf 'Checking for OOM killer events:\n'
    if dmesg 2>/dev/null | grep -i -E 'oom|out.of.memory|killed.process' | tail -10; then
        :
    else
        printf '(No OOM events found in dmesg)\n'
    fi
    printf '\n'

    # EDAC (Error Detection and Correction) for ECC memory errors.
    printf 'Checking for memory hardware errors (EDAC):\n'
    if dmesg 2>/dev/null | grep -i -E 'edac|memory.error|corrected.error' | tail -5; then
        :
    else
        printf '(No EDAC errors found)\n'
    fi
    printf '\n'
}

run_memory() {
    section "MEMORY DIAGNOSTICS (USE Method)"
    memory_utilization
    memory_saturation
    memory_errors
}

# ---------------------------------------------------------------------------
# Disk I/O Diagnostics
# ---------------------------------------------------------------------------

disk_utilization() {
    subsection "Disk I/O Utilization"

    # df: file system space utilization.
    printf 'File system space usage:\n'
    df -h
    printf '\n'

    printf 'Inode usage (can exhaust even with free space):\n'
    df -i | awk 'NR==1 || /[0-9]/' | head -20
    printf '\n'

    # iostat: %%util shows how busy each device is.
    # 100%% utilization means the device is at capacity.
    if check_command iostat; then
        printf 'Device I/O utilization (%s samples at %ss intervals):\n' "$SAMPLES" "$INTERVAL"
        iostat -xz "$INTERVAL" "$SAMPLES"
        printf '\n'
    fi
}

disk_saturation() {
    subsection "Disk I/O Saturation"

    # iostat avgqu-sz: average queue length. High values mean requests are
    # waiting in the queue -- the disk is saturated.
    # await: average time (ms) for I/O requests. High await = slow disk.
    if check_command iostat; then
        printf 'I/O queue depth and wait times (avgqu-sz, await columns):\n'
        iostat -xz "$INTERVAL" "$SAMPLES" | awk 'NR<=3 || /Device|[0-9]/'
        printf '\n'
    fi
}

disk_errors() {
    subsection "Disk I/O Errors"

    # dmesg for disk errors (I/O errors, bad sectors, timeouts).
    printf 'Checking dmesg for disk errors:\n'
    if dmesg 2>/dev/null | grep -i -E 'i/o.error|sector|ata.*error|failed.*command|medium.error|blk_update' | tail -10; then
        :
    else
        printf '(No disk errors found in dmesg)\n'
    fi
    printf '\n'

    # SMART health (requires smartmontools).
    if check_command smartctl; then
        printf 'SMART health status for primary disk:\n'
        # Find the first block device (skip loop and ram devices).
        local disk
        disk=$(lsblk -dno NAME,TYPE | awk '$2=="disk"{print "/dev/"$1; exit}')
        if [[ -n "${disk:-}" ]]; then
            smartctl -H "$disk" 2>/dev/null || printf '(Unable to query SMART for %s)\n' "$disk"
        fi
        printf '\n'
    fi
}

run_disk() {
    section "DISK I/O DIAGNOSTICS (USE Method)"
    disk_utilization
    disk_saturation
    disk_errors
}

# ---------------------------------------------------------------------------
# Network Diagnostics
# ---------------------------------------------------------------------------

network_utilization() {
    subsection "Network Utilization"

    # ip -s link: per-interface byte and packet counters.
    printf 'Interface statistics (bytes, packets, errors, drops):\n'
    ip -s link
    printf '\n'

    # sar -n DEV: historical network throughput.
    if check_command sar; then
        printf 'Network throughput (%s samples at %ss intervals):\n' "$SAMPLES" "$INTERVAL"
        sar -n DEV "$INTERVAL" "$SAMPLES"
        printf '\n'
    fi
}

network_saturation() {
    subsection "Network Saturation"

    # Socket buffer overflows indicate the network stack is saturated.
    printf 'TCP listen queue overflows and SYN drops:\n'
    if check_command ss; then
        printf 'Listening socket backlogs:\n'
        ss -tuln
        printf '\n'
    fi

    # netstat statistics for overflows.
    printf 'TCP overflow counters:\n'
    if [[ -f /proc/net/netstat ]]; then
        awk '
            /TcpExt:/ && NR==1 { split($0, headers); next }
            /TcpExt:/ {
                for(i=1; i<=NF; i++) {
                    if(headers[i] ~ /Overflow|Drop|Prune/)
                        printf "  %-30s %s\n", headers[i], $i
                }
            }
        ' /proc/net/netstat 2>/dev/null || printf '(Unable to read /proc/net/netstat)\n'
    fi
    printf '\n'
}

network_errors() {
    subsection "Network Errors"

    # Interface-level errors (CRC, frame, carrier errors).
    printf 'Interface errors and drops:\n'
    ip -s link | awk '/^[0-9]+:/ { iface=$2 } /errors/ { print iface, $0 }'
    printf '\n'

    # ethtool for NIC-level statistics (requires root).
    if check_command ethtool; then
        local iface
        iface=$(ip route show default 2>/dev/null | awk '{print $5; exit}')
        if [[ -n "${iface:-}" ]]; then
            printf 'NIC statistics for %s (error-related):\n' "$iface"
            ethtool -S "$iface" 2>/dev/null | grep -i -E 'error|drop|miss|crc|fifo' | head -20 \
                || printf '(Unable to query ethtool for %s)\n' "$iface"
        fi
        printf '\n'
    fi

    # Retransmits indicate packet loss.
    printf 'TCP retransmit statistics:\n'
    if [[ -f /proc/net/snmp ]]; then
        awk '/^Tcp:/ && NR>1 { printf "  RetransSegs: %s\n", $13 }' /proc/net/snmp 2>/dev/null \
            || printf '(Unable to read /proc/net/snmp)\n'
    fi
    printf '\n'
}

run_network() {
    section "NETWORK DIAGNOSTICS (USE Method)"
    network_utilization
    network_saturation
    network_errors
}

# ---------------------------------------------------------------------------
# Quick Health Check
# ---------------------------------------------------------------------------

run_quick() {
    section "QUICK SYSTEM HEALTH CHECK"

    printf 'Hostname:        %s\n' "$(hostname)"
    printf 'Kernel:          %s\n' "$(uname -r)"
    printf 'Uptime:          %s\n' "$(uptime -p 2>/dev/null || uptime)"
    printf '\n'

    printf 'Load averages:   '
    uptime | awk -F'load average:' '{print $2}'

    printf 'CPU cores:       %s\n' "$(nproc)"
    printf '\n'

    printf 'Memory:\n'
    free -h | head -2
    printf '\n'

    printf 'Disk space (filesystems over 80%% used):\n'
    df -h | awk 'NR==1 || int($5)>80'
    printf '\n'

    printf 'Swap activity (si/so -- non-zero is bad):\n'
    vmstat 1 1 | tail -1 | awk '{printf "  swap in: %s, swap out: %s\n", $7, $8}'
    printf '\n'

    printf 'Top 5 CPU consumers:\n'
    ps -eo pid,%cpu,comm --sort=-%cpu | head -6
    printf '\n'

    printf 'Top 5 memory consumers:\n'
    ps -eo pid,%mem,rss,comm --sort=-%mem | head -6
    printf '\n'
}

# ---------------------------------------------------------------------------
# Run all diagnostics
# ---------------------------------------------------------------------------

run_all() {
    run_quick
    run_cpu
    run_memory
    run_disk
    run_network
}

# ---------------------------------------------------------------------------
# Menu
# ---------------------------------------------------------------------------

show_help() {
    cat <<'HELP'
Linux Performance Troubleshooting Guide (USE Method)

Usage: ./troubleshooting-guide.sh [command]

Commands:
  cpu       CPU diagnostics (utilization, saturation, errors)
  memory    Memory diagnostics
  disk      Disk I/O diagnostics
  network   Network diagnostics
  quick     Quick overall health check
  all       Run all diagnostics
  help      Show this help message

Environment variables:
  SAMPLES   Number of samples for monitoring tools (default: 3)
  INTERVAL  Seconds between samples (default: 1)

Examples:
  ./troubleshooting-guide.sh quick
  SAMPLES=10 INTERVAL=2 ./troubleshooting-guide.sh cpu
  ./troubleshooting-guide.sh all 2>&1 | tee /tmp/perf-report.txt

Note: Some commands require root privileges or specific tools (sysstat,
smartmontools, ethtool). Commands that are unavailable will be skipped.
HELP
}

main() {
    local command="${1:-help}"

    case "$command" in
        cpu)     run_cpu ;;
        memory)  run_memory ;;
        disk)    run_disk ;;
        network) run_network ;;
        quick)   run_quick ;;
        all)     run_all ;;
        help|-h|--help) show_help ;;
        *)
            printf 'Unknown command: %s\n\n' "$command" >&2
            show_help >&2
            exit 1
            ;;
    esac
}

main "$@"
