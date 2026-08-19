#!/usr/bin/env bash
# =============================================================================
# Enterprise Backup Script
# Handles PostgreSQL database backups and file backups with rotation,
# S3 upload, failure notifications, and retention policies.
# =============================================================================
set -euo pipefail

readonly SCRIPT_NAME="$(basename "$0")"
readonly SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
readonly VERSION="1.0.0"
readonly TIMESTAMP="$(date '+%Y%m%d_%H%M%S')"
readonly DATE_STAMP="$(date '+%Y-%m-%d')"

# ---------------------------------------------------------------------------
# Default configuration
# ---------------------------------------------------------------------------
CONFIG_FILE="${SCRIPT_DIR}/backup.conf"
LOCK_FILE="/var/run/${SCRIPT_NAME%.sh}.lock"
LOG_FILE="/var/log/backup-${DATE_STAMP}.log"

# Backup settings
BACKUP_DIR="/var/backups"
BACKUP_TYPE="all"
DRY_RUN=false

# PostgreSQL settings
PG_HOST="localhost"
PG_PORT="5432"
PG_USER="postgres"
PG_DATABASE=""
PG_EXTRA_OPTS="--format=custom --compress=6"

# File backup settings
FILE_BACKUP_SOURCES=""
FILE_BACKUP_EXCLUDE=""

# S3 settings
S3_BUCKET=""
S3_PREFIX="backups"
S3_ENABLED=false

# Retention
RETENTION_DAYS=30

# Notification settings
NOTIFY_ON_FAILURE=true
NOTIFY_EMAIL=""
SLACK_WEBHOOK_URL=""

# ---------------------------------------------------------------------------
# Color helpers
# ---------------------------------------------------------------------------
if [[ -t 1 ]]; then
    RED='\033[0;31m'
    YELLOW='\033[0;33m'
    GREEN='\033[0;32m'
    BOLD='\033[1m'
    RESET='\033[0m'
else
    RED='' YELLOW='' GREEN='' BOLD='' RESET=''
fi

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------
log() {
    local level="$1"; shift
    local message="$*"
    local ts
    ts="$(date '+%Y-%m-%d %H:%M:%S')"
    local entry="[${ts}] [${level}] ${message}"

    case "$level" in
        INFO)  printf "${GREEN}%s${RESET}\n" "$entry" ;;
        WARN)  printf "${YELLOW}%s${RESET}\n" "$entry" ;;
        ERROR) printf "${RED}%s${RESET}\n" "$entry" >&2 ;;
        *)     printf "%s\n" "$entry" ;;
    esac

    if [[ -n "$LOG_FILE" ]] && [[ "$DRY_RUN" == false ]]; then
        printf "%s\n" "$entry" >> "$LOG_FILE" 2>/dev/null || true
    fi
}

die() {
    log ERROR "$@"
    send_notification "BACKUP FAILED" "$*"
    exit 1
}

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------
usage() {
    cat <<EOF
Usage: $SCRIPT_NAME [OPTIONS]

Enterprise backup script for PostgreSQL databases and files.

Options:
  -c, --config FILE       Config file path (default: $CONFIG_FILE)
  -t, --type TYPE         Backup type: db, files, or all (default: $BACKUP_TYPE)
  -d, --backup-dir DIR    Backup destination directory (default: $BACKUP_DIR)
  -r, --retention DAYS    Retention period in days (default: $RETENTION_DAYS)
  --pg-host HOST          PostgreSQL host (default: $PG_HOST)
  --pg-port PORT          PostgreSQL port (default: $PG_PORT)
  --pg-user USER          PostgreSQL user (default: $PG_USER)
  --pg-database DB        PostgreSQL database name (required for db backup)
  --sources "DIR ..."     Directories to back up (required for file backup)
  --exclude "PAT ..."     Patterns to exclude from file backup
  --s3-bucket BUCKET      S3 bucket for upload
  --s3-prefix PREFIX      S3 key prefix (default: $S3_PREFIX)
  --notify-email EMAIL    Email address for failure notifications
  --slack-webhook URL     Slack webhook URL for failure notifications
  --dry-run               Show what would be done without doing it
  --lock-file FILE        Lock file path (default: $LOCK_FILE)
  --log-file FILE         Log file path (default: $LOG_FILE)
  -h, --help              Show this help
  -V, --version           Show version

Config File:
  Create a file with KEY=VALUE pairs (one per line). All command-line options
  can be set in the config file using uppercase variable names, e.g.:
    PG_HOST=db.example.com
    PG_DATABASE=myapp
    BACKUP_DIR=/mnt/backups
    S3_BUCKET=my-backup-bucket
    RETENTION_DAYS=14
EOF
}

# ---------------------------------------------------------------------------
# Config file parsing
# ---------------------------------------------------------------------------
load_config() {
    local config_file="$1"

    [[ -f "$config_file" ]] || return 0

    log INFO "Loading config from $config_file"

    while IFS='=' read -r key value; do
        # Skip comments and empty lines
        [[ "$key" =~ ^[[:space:]]*# ]] && continue
        [[ -z "$key" ]] && continue

        key=$(echo "$key" | xargs)
        value=$(echo "$value" | xargs | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//")

        case "$key" in
            PG_HOST)              PG_HOST="$value" ;;
            PG_PORT)              PG_PORT="$value" ;;
            PG_USER)              PG_USER="$value" ;;
            PG_DATABASE)          PG_DATABASE="$value" ;;
            PG_EXTRA_OPTS)        PG_EXTRA_OPTS="$value" ;;
            BACKUP_DIR)           BACKUP_DIR="$value" ;;
            BACKUP_TYPE)          BACKUP_TYPE="$value" ;;
            FILE_BACKUP_SOURCES)  FILE_BACKUP_SOURCES="$value" ;;
            FILE_BACKUP_EXCLUDE)  FILE_BACKUP_EXCLUDE="$value" ;;
            S3_BUCKET)            S3_BUCKET="$value" ;;
            S3_PREFIX)            S3_PREFIX="$value" ;;
            RETENTION_DAYS)       RETENTION_DAYS="$value" ;;
            NOTIFY_EMAIL)         NOTIFY_EMAIL="$value" ;;
            SLACK_WEBHOOK_URL)    SLACK_WEBHOOK_URL="$value" ;;
            LOCK_FILE)            LOCK_FILE="$value" ;;
            LOG_FILE)             LOG_FILE="$value" ;;
            *)                    log WARN "Unknown config key: $key" ;;
        esac
    done < "$config_file"
}

# ---------------------------------------------------------------------------
# Lock file management
# ---------------------------------------------------------------------------
acquire_lock() {
    if [[ -f "$LOCK_FILE" ]]; then
        local existing_pid
        existing_pid=$(cat "$LOCK_FILE" 2>/dev/null || echo "")

        if [[ -n "$existing_pid" ]] && kill -0 "$existing_pid" 2>/dev/null; then
            die "Another instance is running (PID: $existing_pid). Lock file: $LOCK_FILE"
        else
            log WARN "Stale lock file found (PID $existing_pid not running). Removing."
            rm -f "$LOCK_FILE"
        fi
    fi

    echo $$ > "$LOCK_FILE"
    log INFO "Acquired lock (PID: $$)"
}

release_lock() {
    rm -f "$LOCK_FILE"
}

# ---------------------------------------------------------------------------
# Cleanup handler
# ---------------------------------------------------------------------------
cleanup() {
    local exit_code=$?
    release_lock

    if [[ $exit_code -ne 0 ]]; then
        log ERROR "Backup failed with exit code $exit_code"
        send_notification "BACKUP FAILED" "Backup on $(hostname) failed with exit code $exit_code"
    fi

    log INFO "Cleanup complete"
}

trap cleanup EXIT

# ---------------------------------------------------------------------------
# Notification
# ---------------------------------------------------------------------------
send_notification() {
    local subject="$1"
    local body="$2"

    [[ "$NOTIFY_ON_FAILURE" == true ]] || return 0
    [[ "$DRY_RUN" == true ]] && return 0

    if [[ -n "$NOTIFY_EMAIL" ]]; then
        if command -v mail &>/dev/null; then
            echo "$body" | mail -s "$subject - $(hostname)" "$NOTIFY_EMAIL" 2>/dev/null || \
                log WARN "Failed to send email notification"
        else
            log WARN "mail command not available, cannot send email notification"
        fi
    fi

    if [[ -n "$SLACK_WEBHOOK_URL" ]]; then
        local payload
        payload=$(printf '{"text":"*%s*\nHost: %s\n%s"}' "$subject" "$(hostname)" "$body")

        if command -v curl &>/dev/null; then
            curl -s -X POST -H 'Content-type: application/json' \
                --data "$payload" "$SLACK_WEBHOOK_URL" &>/dev/null || \
                log WARN "Failed to send Slack notification"
        else
            log WARN "curl not available, cannot send Slack notification"
        fi
    fi
}

# ---------------------------------------------------------------------------
# Database backup
# ---------------------------------------------------------------------------
backup_database() {
    log INFO "Starting PostgreSQL backup for database: $PG_DATABASE"

    if ! command -v pg_dump &>/dev/null; then
        die "pg_dump not found. Install PostgreSQL client tools."
    fi

    local db_backup_dir="${BACKUP_DIR}/database"
    local dump_file="${db_backup_dir}/${PG_DATABASE}_${TIMESTAMP}.dump"

    if [[ "$DRY_RUN" == true ]]; then
        log INFO "[DRY RUN] Would run: pg_dump -h $PG_HOST -p $PG_PORT -U $PG_USER $PG_EXTRA_OPTS $PG_DATABASE > $dump_file"
        return 0
    fi

    mkdir -p "$db_backup_dir"

    local start_time
    start_time=$(date +%s)

    pg_dump -h "$PG_HOST" -p "$PG_PORT" -U "$PG_USER" \
        $PG_EXTRA_OPTS "$PG_DATABASE" > "$dump_file" \
        || die "pg_dump failed for database $PG_DATABASE"

    local end_time
    end_time=$(date +%s)
    local duration=$((end_time - start_time))
    local file_size
    file_size=$(du -h "$dump_file" | awk '{print $1}')

    log INFO "Database backup complete: $dump_file ($file_size in ${duration}s)"

    if [[ "$S3_ENABLED" == true ]]; then
        upload_to_s3 "$dump_file" "database/"
    fi
}

# ---------------------------------------------------------------------------
# File backup
# ---------------------------------------------------------------------------
backup_files() {
    log INFO "Starting file backup"

    [[ -n "$FILE_BACKUP_SOURCES" ]] || die "No file backup sources specified"

    local file_backup_dir="${BACKUP_DIR}/files"
    local archive_file="${file_backup_dir}/files_${TIMESTAMP}.tar.gz"

    local exclude_opts=()
    if [[ -n "$FILE_BACKUP_EXCLUDE" ]]; then
        for pattern in $FILE_BACKUP_EXCLUDE; do
            exclude_opts+=("--exclude=$pattern")
        done
    fi

    if [[ "$DRY_RUN" == true ]]; then
        log INFO "[DRY RUN] Would create: $archive_file"
        log INFO "[DRY RUN] Sources: $FILE_BACKUP_SOURCES"
        log INFO "[DRY RUN] Excludes: ${exclude_opts[*]:-none}"
        return 0
    fi

    mkdir -p "$file_backup_dir"

    local start_time
    start_time=$(date +%s)

    # shellcheck disable=SC2086
    tar czf "$archive_file" \
        "${exclude_opts[@]}" \
        $FILE_BACKUP_SOURCES \
        || die "tar backup failed"

    local end_time
    end_time=$(date +%s)
    local duration=$((end_time - start_time))
    local file_size
    file_size=$(du -h "$archive_file" | awk '{print $1}')

    log INFO "File backup complete: $archive_file ($file_size in ${duration}s)"

    if [[ "$S3_ENABLED" == true ]]; then
        upload_to_s3 "$archive_file" "files/"
    fi
}

# ---------------------------------------------------------------------------
# S3 upload
# ---------------------------------------------------------------------------
upload_to_s3() {
    local file="$1"
    local prefix="$2"

    if ! command -v aws &>/dev/null; then
        log WARN "AWS CLI not installed. Skipping S3 upload."
        return 1
    fi

    local s3_path="s3://${S3_BUCKET}/${S3_PREFIX}/${prefix}$(basename "$file")"

    if [[ "$DRY_RUN" == true ]]; then
        log INFO "[DRY RUN] Would upload: $file -> $s3_path"
        return 0
    fi

    log INFO "Uploading to $s3_path"

    aws s3 cp "$file" "$s3_path" --only-show-errors \
        || die "S3 upload failed for $file"

    log INFO "S3 upload complete: $s3_path"
}

# ---------------------------------------------------------------------------
# Retention policy
# ---------------------------------------------------------------------------
apply_retention() {
    log INFO "Applying retention policy: removing backups older than $RETENTION_DAYS days"

    if [[ "$DRY_RUN" == true ]]; then
        log INFO "[DRY RUN] Would remove files older than $RETENTION_DAYS days from $BACKUP_DIR"
        find "$BACKUP_DIR" -type f \( -name "*.dump" -o -name "*.tar.gz" \) \
            -mtime +"$RETENTION_DAYS" -print | while IFS= read -r file; do
            log INFO "[DRY RUN] Would delete: $file"
        done
        return 0
    fi

    local deleted=0
    while IFS= read -r file; do
        log INFO "Deleting expired backup: $file"
        rm -f "$file"
        deleted=$((deleted + 1))
    done < <(find "$BACKUP_DIR" -type f \( -name "*.dump" -o -name "*.tar.gz" \) \
        -mtime +"$RETENTION_DAYS" -print)

    log INFO "Retention cleanup: removed $deleted expired backup(s)"

    # S3 retention
    if [[ "$S3_ENABLED" == true ]] && command -v aws &>/dev/null; then
        local cutoff_date
        cutoff_date=$(date -d "-${RETENTION_DAYS} days" '+%Y-%m-%d' 2>/dev/null || \
                      date -v-"${RETENTION_DAYS}"d '+%Y-%m-%d' 2>/dev/null || echo "")

        if [[ -n "$cutoff_date" ]]; then
            log INFO "Cleaning S3 backups older than $cutoff_date"
            aws s3 ls "s3://${S3_BUCKET}/${S3_PREFIX}/" --recursive 2>/dev/null \
                | awk -v cutoff="$cutoff_date" '$1 < cutoff {print $4}' \
                | while IFS= read -r key; do
                    [[ -z "$key" ]] && continue
                    log INFO "Deleting from S3: $key"
                    aws s3 rm "s3://${S3_BUCKET}/${key}" --only-show-errors
                done
        fi
    fi
}

# ---------------------------------------------------------------------------
# Parse arguments (CLI overrides config file)
# ---------------------------------------------------------------------------

# Load config first (if it exists), then CLI args override
if [[ -f "$CONFIG_FILE" ]]; then
    load_config "$CONFIG_FILE"
fi

while [[ $# -gt 0 ]]; do
    case "$1" in
        -c|--config)        load_config "$2"; shift 2 ;;
        -t|--type)          BACKUP_TYPE="$2"; shift 2 ;;
        -d|--backup-dir)    BACKUP_DIR="$2"; shift 2 ;;
        -r|--retention)     RETENTION_DAYS="$2"; shift 2 ;;
        --pg-host)          PG_HOST="$2"; shift 2 ;;
        --pg-port)          PG_PORT="$2"; shift 2 ;;
        --pg-user)          PG_USER="$2"; shift 2 ;;
        --pg-database)      PG_DATABASE="$2"; shift 2 ;;
        --sources)          FILE_BACKUP_SOURCES="$2"; shift 2 ;;
        --exclude)          FILE_BACKUP_EXCLUDE="$2"; shift 2 ;;
        --s3-bucket)        S3_BUCKET="$2"; S3_ENABLED=true; shift 2 ;;
        --s3-prefix)        S3_PREFIX="$2"; shift 2 ;;
        --notify-email)     NOTIFY_EMAIL="$2"; shift 2 ;;
        --slack-webhook)    SLACK_WEBHOOK_URL="$2"; shift 2 ;;
        --dry-run)          DRY_RUN=true; shift ;;
        --lock-file)        LOCK_FILE="$2"; shift 2 ;;
        --log-file)         LOG_FILE="$2"; shift 2 ;;
        -h|--help)          usage; exit 0 ;;
        -V|--version)       echo "$SCRIPT_NAME $VERSION"; exit 0 ;;
        *)                  echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
done

# Enable S3 if bucket was set via config
[[ -n "$S3_BUCKET" ]] && S3_ENABLED=true

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
    log INFO "========================================="
    log INFO "Backup started on $(hostname)"
    log INFO "Backup type: $BACKUP_TYPE"
    log INFO "Backup dir:  $BACKUP_DIR"
    log INFO "Retention:   $RETENTION_DAYS days"
    [[ "$DRY_RUN" == true ]] && log WARN "DRY RUN MODE - no changes will be made"
    log INFO "========================================="

    acquire_lock

    if [[ "$DRY_RUN" == false ]]; then
        mkdir -p "$BACKUP_DIR"
    fi

    local overall_start
    overall_start=$(date +%s)

    case "$BACKUP_TYPE" in
        db)
            [[ -n "$PG_DATABASE" ]] || die "No database specified. Use --pg-database."
            backup_database
            ;;
        files)
            [[ -n "$FILE_BACKUP_SOURCES" ]] || die "No backup sources specified. Use --sources."
            backup_files
            ;;
        all)
            if [[ -n "$PG_DATABASE" ]]; then
                backup_database
            else
                log WARN "No database specified, skipping database backup"
            fi
            if [[ -n "$FILE_BACKUP_SOURCES" ]]; then
                backup_files
            else
                log WARN "No file sources specified, skipping file backup"
            fi
            ;;
        *)
            die "Unknown backup type: $BACKUP_TYPE (expected: db, files, or all)"
            ;;
    esac

    apply_retention

    local overall_end
    overall_end=$(date +%s)
    local total_duration=$((overall_end - overall_start))

    log INFO "========================================="
    log INFO "Backup completed successfully in ${total_duration}s"
    log INFO "========================================="
}

main
