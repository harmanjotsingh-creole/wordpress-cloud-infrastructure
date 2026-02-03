#!/bin/bash
# scripts/backup.sh
# ------------------------------------------------------------------
# Purpose: Backup EFS (Database & Media) to S3 with Atomic SQLite Support
# Note:    Intended to run via Cron on an EC2 instance
# Usage:   ./backup.sh [--efs-mount-point <path>] [--s3-bucket <bucket>]
# ------------------------------------------------------------------

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
TIMESTAMP=$(date +%Y-%m-%d_%H-%M-%S)
LOG_FILE="/var/log/wordpress-demo-backup.log"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text 2>/dev/null || echo "unknown")
REGION="${AWS_REGION:-us-east-1}"
MOUNT_POINT="${EFS_MOUNT_POINT:-/mnt/efs}"
BACKUP_DIR="${BACKUP_STAGING_DIR:-/tmp/backup_staging}"
ARCHIVE_NAME="wordpress-demo-backup-${TIMESTAMP}.tar.gz"
DB_FILE="database/.ht.sqlite"

# Get S3 bucket name
if [ -z "${S3_BUCKET:-}" ]; then
    S3_BUCKET="wordpress-demo-wordpress-demo-backups-${ACCOUNT_ID}"
fi

# Functions
log_info() {
    local MSG="ℹ️  $1"
    echo -e "${GREEN}${MSG}${NC}"
    echo "$(date '+%Y-%m-%d %H:%M:%S') INFO: $1" >> "$LOG_FILE" 2>/dev/null || true
}

log_warn() {
    local MSG="⚠️  $1"
    echo -e "${YELLOW}${MSG}${NC}"
    echo "$(date '+%Y-%m-%d %H:%M:%S') WARN: $1" >> "$LOG_FILE" 2>/dev/null || true
}

log_error() {
    local MSG="❌ $1"
    echo -e "${RED}${MSG}${NC}"
    echo "$(date '+%Y-%m-%d %H:%M:%S') ERROR: $1" >> "$LOG_FILE" 2>/dev/null || true
}

# Ensure log file exists and is writable
touch "$LOG_FILE" 2>/dev/null || log_warn "Cannot write to $LOG_FILE. Logging to console only."

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --efs-mount-point)
            MOUNT_POINT="$2"
            shift 2
            ;;
        --s3-bucket)
            S3_BUCKET="$2"
            shift 2
            ;;
        *)
            log_error "Unknown option: $1"
            exit 1
            ;;
    esac
done

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "💾 Backup Process: ${TIMESTAMP}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Step 1: Pre-flight checks
log_info "Step 1: Running pre-flight checks..."
if [ ! -d "$MOUNT_POINT" ]; then
    log_error "EFS mount point not found: $MOUNT_POINT"
    exit 1
fi

if ! mountpoint -q "$MOUNT_POINT" 2>/dev/null; then
    log_warn "Mount point exists but may not be a network mount: $MOUNT_POINT"
fi

mkdir -p "$BACKUP_DIR"
log_info "✅ Pre-flight checks passed"

# Step 2: Atomic SQLite Backup (Internal consistency)
log_info "Step 2: Performing atomic SQLite backup..."
STAGED_DB_DIR="${BACKUP_DIR}/sqlite_atomic"
mkdir -p "$STAGED_DB_DIR"

if [ -f "${MOUNT_POINT}/${DB_FILE}" ]; then
    if command -v sqlite3 >/dev/null; then
        log_info "   Using sqlite3 to create a consistent backup of ${DB_FILE}..."
        sqlite3 "${MOUNT_POINT}/${DB_FILE}" ".backup '${STAGED_DB_DIR}/.ht.sqlite'"
        log_info "   ✅ Atomic DB backup created"
    else
        log_warn "   sqlite3 not found. Falling back to simple copy (risk of partial writes)"
        cp "${MOUNT_POINT}/${DB_FILE}" "${STAGED_DB_DIR}/.ht.sqlite"
    fi
else
    log_warn "   Database file not found at ${MOUNT_POINT}/${DB_FILE}. Skipping atomic backup."
fi

# Step 3: Create Archive
log_info "Step 3: Creating compressed archive..."
STAGED_CONTENT_DIR="${BACKUP_DIR}/content"
mkdir -p "$STAGED_CONTENT_DIR"

# Link/Copy files to staging area for a single tar operation
# This is safer than tar append with compression
log_info "   Staging files for archival..."
cp -r "${MOUNT_POINT}"/* "$STAGED_CONTENT_DIR/"

# Replace the live DB in staging with our atomic backup if it exists
if [ -f "${STAGED_DB_DIR}/.ht.sqlite" ]; then
    mkdir -p "${STAGED_CONTENT_DIR}/database"
    cp "${STAGED_DB_DIR}/.ht.sqlite" "${STAGED_CONTENT_DIR}/database/.ht.sqlite"
fi

tar -czf "${BACKUP_DIR}/${ARCHIVE_NAME}" \
    -C "$STAGED_CONTENT_DIR" \
    --exclude='lost+found' \
    --exclude='*.tmp' \
    --exclude='*.log' \
    . 

log_info "✅ Archive created: ${ARCHIVE_NAME}"

# Step 4: Upload to S3
log_info "Step 4: Uploading to S3..."
aws s3 cp "${BACKUP_DIR}/${ARCHIVE_NAME}" "s3://${S3_BUCKET}/backups/${ARCHIVE_NAME}" \
    --storage-class STANDARD_IA \
    --region "$REGION"

log_info "✅ Upload complete"

# Step 5: Retention Logic (7 Days)
log_info "Step 5: Applying 7-day retention policy..."
# Use AWS CLI to list and identify old backups
OLD_OBJECTS=$(aws s3api list-objects-v2 --bucket "$S3_BUCKET" --prefix "backups/" --query "Contents[?LastModified<='$(date -u -d '7 days ago' +%Y-%m-%dT%H:%M:%SZ')"].Key" --output text)

if [ "$OLD_OBJECTS" != "None" ] && [ -n "$OLD_OBJECTS" ]; then
    for OBJ in $OLD_OBJECTS; do
        log_info "   Deleting expired backup: $OBJ"
        aws s3 rm "s3://${S3_BUCKET}/$OBJ"
    done
fi

# Step 6: Cleanup Staging
log_info "Step 6: Cleaning up staging area..."
rm -rf "$BACKUP_DIR"
log_info "✅ Cleanup complete"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
log_info "🎉 Backup Process Finished Successfully"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
