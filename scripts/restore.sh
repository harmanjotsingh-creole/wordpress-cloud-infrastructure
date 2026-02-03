#!/bin/bash
# scripts/restore.sh
# ------------------------------------------------------------------
# Purpose: Restore EFS (Database & Media) from the latest S3 backup
# Usage:   ./restore.sh [--efs-mount-point <path>] [--s3-bucket <bucket>]
# ------------------------------------------------------------------

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
LOG_FILE="/var/log/wordpress-demo-restore.log"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text 2>/dev/null || echo "unknown")
REGION="${AWS_REGION:-us-east-1}"
MOUNT_POINT="${EFS_MOUNT_POINT:-/mnt/efs}"
RESTORE_STAGING_DIR="/tmp/restore_staging"

# Get S3 bucket name
if [ -z "${S3_BUCKET:-}" ]; then
    S3_BUCKET="wordpress-demo-wordpress-demo-backups-${ACCOUNT_ID}"
fi

log_info() { echo -e "${GREEN}ℹ️  $1${NC}" && echo "$(date '+%Y-%m-%d %H:%M:%S') INFO: $1" >> "$LOG_FILE" 2>/dev/null || true; }
log_warn() { echo -e "${YELLOW}⚠️  $1${NC}" && echo "$(date '+%Y-%m-%d %H:%M:%S') WARN: $1" >> "$LOG_FILE" 2>/dev/null || true; }
log_error() { echo -e "${RED}❌ $1${NC}" && echo "$(date '+%Y-%m-%d %H:%M:%S') ERROR: $1" >> "$LOG_FILE" 2>/dev/null || true; }

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --efs-mount-point) MOUNT_POINT="$2"; shift 2 ;;
        --s3-bucket) S3_BUCKET="$2"; shift 2 ;;
        *) log_error "Unknown option: $1"; exit 1 ;;
    esac
done

log_info "🚀 Starting Restore Process..."

# Step 1: Find latest backup
log_info "Step 1: Finding latest backup in s3://${S3_BUCKET}/backups/..."
LATEST_BACKUP=$(aws s3 ls "s3://${S3_BUCKET}/backups/" --recursive | sort | tail -n 1 | awk '{print $4}' || echo "")

if [ -z "$LATEST_BACKUP" ]; then
    log_error "No backups found in S3. Restore cancelled."
    exit 1
fi

log_info "   Found latest backup: $LATEST_BACKUP"

# Step 2: Download backup
log_info "Step 2: Downloading backup..."
mkdir -p "$RESTORE_STAGING_DIR"
aws s3 cp "s3://${S3_BUCKET}/${LATEST_BACKUP}" "${RESTORE_STAGING_DIR}/backup.tar.gz"

# Step 3: Extract and Restore
log_info "Step 3: Extracting data to $MOUNT_POINT..."
# Ensure target dirs exist
mkdir -p "${MOUNT_POINT}/database"

# Extract (force overwrite)
tar -xzf "${RESTORE_STAGING_DIR}/backup.tar.gz" -C "$MOUNT_POINT"

log_info "✅ Data extracted successfully"

# Step 4: Cleanup
log_info "Step 4: Cleaning up staging..."
rm -rf "$RESTORE_STAGING_DIR"

log_info "🎉 Restore finished successfully!"
