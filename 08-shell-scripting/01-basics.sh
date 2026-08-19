#!/usr/bin/env bash
# =============================================================================
# 01-basics.sh -- Shell Scripting Fundamentals for DevOps
#
# Run this script to see each concept demonstrated with output.
# Read the comments alongside the code to understand each section.
# =============================================================================
set -euo pipefail

echo "============================================="
echo "  Shell Scripting Fundamentals"
echo "============================================="
echo ""

# =============================================================================
# SECTION 1: VARIABLES
# =============================================================================
echo "--- Section 1: Variables ---"

# Simple variable assignment (no spaces around '=')
name="DevOps Engineer"
environment="production"
port=8080

echo "Name: ${name}"
echo "Environment: ${environment}"
echo "Port: ${port}"

# Readonly variables -- cannot be changed once set
readonly APP_VERSION="2.1.0"
echo "App version (readonly): ${APP_VERSION}"

# Environment variables -- exported to child processes
export DATABASE_HOST="db.example.com"
echo "Database host (exported): ${DATABASE_HOST}"

# Default values -- use a default if the variable is unset
# ${var:-default} returns default but does not assign it
# ${var:=default} returns default AND assigns it
unset optional_var 2>/dev/null || true
echo "Optional with default: ${optional_var:-fallback_value}"

echo ""

# =============================================================================
# SECTION 2: ARRAYS
# =============================================================================
echo "--- Section 2: Arrays ---"

# Indexed arrays
servers=("web-01" "web-02" "web-03" "db-01")

echo "First server: ${servers[0]}"
echo "All servers: ${servers[*]}"
echo "Number of servers: ${#servers[@]}"

# Add an element
servers+=("cache-01")
echo "After adding cache-01: ${servers[*]}"

# Iterate over an array
echo "Server list:"
for server in "${servers[@]}"; do
    echo "  - ${server}"
done

# Array slicing: ${array[@]:start:count}
echo "First two servers: ${servers[*]:0:2}"

echo ""

# Associative arrays (requires Bash 4+)
echo "--- Section 2b: Associative Arrays ---"

declare -A service_ports
service_ports["nginx"]=80
service_ports["app"]=8080
service_ports["postgres"]=5432
service_ports["redis"]=6379

echo "Nginx port: ${service_ports["nginx"]}"
echo "All services: ${!service_ports[*]}"
echo "All ports: ${service_ports[*]}"

# Iterate over associative array
echo "Service port mapping:"
for service in "${!service_ports[@]}"; do
    echo "  ${service} -> ${service_ports[${service}]}"
done

echo ""

# =============================================================================
# SECTION 3: CONDITIONALS
# =============================================================================
echo "--- Section 3: Conditionals ---"

# if / elif / else
# Use [[ ]] for conditionals -- it handles empty strings and special characters safely
disk_usage=75

if [[ ${disk_usage} -gt 90 ]]; then
    echo "CRITICAL: Disk usage is ${disk_usage}%"
elif [[ ${disk_usage} -gt 70 ]]; then
    echo "WARNING: Disk usage is ${disk_usage}%"
else
    echo "OK: Disk usage is ${disk_usage}%"
fi

# String comparisons
current_env="staging"

if [[ "${current_env}" == "production" ]]; then
    echo "Running in production -- be careful!"
elif [[ "${current_env}" == "staging" ]]; then
    echo "Running in staging -- safe to experiment"
else
    echo "Running in ${current_env}"
fi

# File test operators (very common in DevOps scripts)
test_file="/etc/hostname"
if [[ -f "${test_file}" ]]; then
    echo "${test_file} exists and is a regular file"
fi

if [[ -d "/tmp" ]]; then
    echo "/tmp exists and is a directory"
fi

if [[ -r "${test_file}" ]]; then
    echo "${test_file} is readable"
fi

# Logical operators: && (and), || (or), ! (not)
if [[ -f "${test_file}" && -r "${test_file}" ]]; then
    echo "${test_file} exists and is readable"
fi

# case statement -- great for parsing commands or options
action="deploy"
case "${action}" in
    deploy)
        echo "Action: Deploying application..."
        ;;
    rollback)
        echo "Action: Rolling back to previous version..."
        ;;
    restart)
        echo "Action: Restarting services..."
        ;;
    *)
        echo "Unknown action: ${action}"
        ;;
esac

echo ""

# =============================================================================
# SECTION 4: LOOPS
# =============================================================================
echo "--- Section 4: Loops ---"

# for loop -- iterate over a list
echo "Checking servers:"
for server in web-01 web-02 web-03; do
    echo "  Checking ${server}... OK"
done

# C-style for loop
echo "Countdown:"
for ((i = 5; i >= 1; i--)); do
    echo "  ${i}..."
done
echo "  Go!"

# for loop with range (brace expansion)
echo "Deploy to environments:"
for env in {dev,staging,production}; do
    echo "  Deploying to ${env}"
done

# while loop
echo "While loop -- reading lines:"
count=0
while [[ ${count} -lt 3 ]]; do
    echo "  Iteration ${count}"
    count=$((count + 1))
done

# while loop reading lines from a string (simulating file reading)
echo "Processing config entries:"
config_data="key1=value1
key2=value2
key3=value3"

while IFS='=' read -r key value; do
    echo "  ${key} -> ${value}"
done <<< "${config_data}"

# until loop -- runs until the condition becomes true (opposite of while)
echo "Until loop:"
attempt=1
until [[ ${attempt} -gt 3 ]]; do
    echo "  Attempt ${attempt}"
    attempt=$((attempt + 1))
done

# break and continue
echo "Break and continue:"
for i in {1..10}; do
    if [[ ${i} -eq 3 ]]; then
        echo "  Skipping ${i}"
        continue
    fi
    if [[ ${i} -eq 6 ]]; then
        echo "  Stopping at ${i}"
        break
    fi
    echo "  Processing ${i}"
done

echo ""

# =============================================================================
# SECTION 5: FUNCTIONS
# =============================================================================
echo "--- Section 5: Functions ---"

# Basic function
greet() {
    local name="${1}"
    echo "Hello, ${name}! Welcome to DevOps."
}

greet "Engineer"

# Function with return value (exit code: 0 = success, non-zero = failure)
is_port_valid() {
    local port="${1}"
    if [[ ${port} -ge 1 && ${port} -le 65535 ]]; then
        return 0
    else
        return 1
    fi
}

if is_port_valid 8080; then
    echo "Port 8080 is valid"
fi

if ! is_port_valid 99999; then
    echo "Port 99999 is invalid"
fi

# Function that outputs a value (capture with command substitution)
get_timestamp() {
    date "+%Y-%m-%d %H:%M:%S"
}

current_time=$(get_timestamp)
echo "Current time: ${current_time}"

# Function with multiple parameters and local variables
calculate_resources() {
    local instances="${1}"
    local cpu_per_instance="${2}"
    local memory_per_instance="${3}"

    local total_cpu=$((instances * cpu_per_instance))
    local total_memory=$((instances * memory_per_instance))

    echo "Instances: ${instances}, Total CPU: ${total_cpu} cores, Total Memory: ${total_memory}MB"
}

calculate_resources 5 2 4096

# Function demonstrating variable scope
outer_var="I am global"

scope_demo() {
    local inner_var="I am local"
    echo "  Inside function: outer_var='${outer_var}', inner_var='${inner_var}'"
}

scope_demo
echo "  Outside function: outer_var='${outer_var}'"
# Accessing inner_var here would cause an error with set -u because it is not defined

echo ""

# =============================================================================
# SECTION 6: STRING MANIPULATION
# =============================================================================
echo "--- Section 6: String Manipulation ---"

filepath="/var/log/nginx/access.log"

# String length
echo "String: '${filepath}'"
echo "Length: ${#filepath}"

# Substring extraction: ${string:position:length}
echo "First 8 chars: ${filepath:0:8}"

# Remove shortest match from front: ${string#pattern}
echo "Remove /var/: ${filepath#/var/}"

# Remove longest match from front: ${string##pattern}
echo "Filename only: ${filepath##*/}"

# Remove shortest match from back: ${string%pattern}
echo "Remove .log: ${filepath%.log}"

# Remove longest match from back: ${string%%pattern}
echo "First path component: /${filepath%%/*}"

# String replacement: ${string/pattern/replacement}
echo "Replace log with data: ${filepath/log/data}"

# Replace all occurrences: ${string//pattern/replacement}
version="1.2.3"
echo "Version dots to dashes: ${version//./-}"

# Uppercase and lowercase (Bash 4+)
service_name="my-web-app"
echo "Uppercase: ${service_name^^}"
echo "First char uppercase: ${service_name^}"

upper_name="MY-WEB-APP"
echo "Lowercase: ${upper_name,,}"

# Check if string contains a substring
log_line="ERROR: Connection refused to database"
if [[ "${log_line}" == *"ERROR"* ]]; then
    echo "Log line contains ERROR"
fi

# String comparison with regex
email="admin@example.com"
if [[ "${email}" =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
    echo "'${email}' is a valid email format"
fi

echo ""

# =============================================================================
# SECTION 7: ARITHMETIC OPERATIONS
# =============================================================================
echo "--- Section 7: Arithmetic Operations ---"

# Using $(( )) for arithmetic
a=15
b=4

echo "${a} + ${b} = $((a + b))"
echo "${a} - ${b} = $((a - b))"
echo "${a} * ${b} = $((a * b))"
echo "${a} / ${b} = $((a / b))  (integer division)"
echo "${a} % ${b} = $((a % b))  (modulo/remainder)"
echo "${a} ** 2 = $((a ** 2))  (exponentiation)"

# Increment and decrement
counter=10
echo "Counter: ${counter}"
counter=$((counter + 1))
echo "After increment: ${counter}"
counter=$((counter - 1))
echo "After decrement: ${counter}"

# Compound assignment
counter=$((counter += 5))
echo "After += 5: ${counter}"

# Comparison in arithmetic context (returns 0 for false, 1 for true)
echo "Is 10 > 5? $(( 10 > 5 ))"
echo "Is 3 == 3? $(( 3 == 3 ))"

# Practical example: calculate percentage
total_memory=16384
used_memory=12288
percentage=$(( (used_memory * 100) / total_memory ))
echo "Memory usage: ${used_memory}/${total_memory} MB (${percentage}%)"

# For floating point math, use bc or awk
echo "Floating point with bc: $(echo "scale=2; 22/7" | bc)"
echo "Floating point with awk: $(awk 'BEGIN {printf "%.4f\n", 22/7}')"

echo ""

# =============================================================================
# SECTION 8: COMMAND SUBSTITUTION
# =============================================================================
echo "--- Section 8: Command Substitution ---"

# Use $(command) to capture command output
current_user=$(whoami)
echo "Current user: ${current_user}"

hostname_short=$(hostname -s 2>/dev/null || hostname)
echo "Hostname: ${hostname_short}"

# Nested command substitution
echo "Home directory size: $(du -sh "$(eval echo ~"${current_user}")" 2>/dev/null | cut -f1 || echo "unknown")"

# Using command substitution in conditionals
if [[ $(id -u) -eq 0 ]]; then
    echo "Running as root"
else
    echo "Running as non-root user (UID: $(id -u))"
fi

# Process substitution -- treat command output as a file
# Useful for comparing outputs or feeding into commands that expect files
echo "Process substitution -- comparing sorted lists:"
comm -3 <(echo -e "apple\nbanana\ncherry" | sort) <(echo -e "banana\ncherry\ndate" | sort) 2>/dev/null || true

# Capturing exit codes
if ping -c 1 -W 1 127.0.0.1 &>/dev/null; then
    echo "Localhost is reachable"
else
    echo "Localhost is not reachable"
fi

echo ""
echo "============================================="
echo "  Basics complete! Review the source code"
echo "  for detailed comments on each concept."
echo "============================================="
