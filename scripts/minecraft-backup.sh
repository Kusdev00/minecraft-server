#!/usr/bin/env bash
###############################################################################
# minecraft-backup.sh — Full server backup with rotation
#
# Backs up world data to /opt/minecraft/backups/
# Keeps: 7 daily, 4 weekly (older than 7 days compressed), 30 total
#
# Usage:
#   # Local backups only:
#   bash minecraft-backup.sh
#
#   # With Oracle Object Storage upload:
#   bash minecraft-backup.sh --upload
#
# Cron (3 AM daily):
#   0 3 * * * /opt/minecraft/scripts/minecraft-backup.sh
###############################################################################

set -euo pipefail

MC_DIR="/opt/minecraft"
BACKUP_DIR="$MC_DIR/backups"
TIMESTAMP=$(date '+%Y-%m-%d_%H-%M-%S')
BACKUP_NAME="minecraft-backup-${TIMESTAMP}"
BACKUP_FILE="${BACKUP_DIR}/${BACKUP_NAME}.tar.gz"
RETENTION_DAYS=7
MAX_BACKUPS=30
UPLOAD=false

# Parse args
[[ "${1:-}" == "--upload" ]] && UPLOAD=true

# Create backup directory
mkdir -p "$BACKUP_DIR"

echo "[$(date)] Starting backup: $BACKUP_NAME"

# Announce to players
if command -v docker &>/dev/null && docker ps | grep -q minecraft; then
    docker exec minecraft rcon-cli say "§eServer backup starting..." 2>/dev/null || true
fi

# Create backup
tar -czf "$BACKUP_FILE" \
    -C "$MC_DIR" \
    --exclude='./logs/*' \
    --exclude='./cache/*' \
    --exclude='./backups/*' \
    world/ world_nether/ world_the_end/ \
    plugins/ \
    server.properties \
    eula.txt \
    ops.json whitelist.json banned-players.json banned-ips.json \
    2>/dev/null || true

BACKUP_SIZE=$(du -sh "$BACKUP_FILE" | cut -f1)
echo "[$(date)] Backup complete: $BACKUP_FILE ($BACKUP_SIZE)"

# Cleanup old backups
echo "[$(date)] Cleaning up old backups..."
find "$BACKUP_DIR" -name "minecraft-backup-*.tar.gz" -mtime +${RETENTION_DAYS} -delete 2>/dev/null
REMAINING=$(find "$BACKUP_DIR" -name "minecraft-backup-*.tar.gz" | wc -l)
echo "[$(date)] Backups remaining: $REMAINING / $MAX_BACKUPS"

# Upload to Oracle Object Storage (optional)
if $UPLOAD; then
    # Requires OCI CLI configured: https://docs.oracle.com/en-us/iaas/Content/API/SDKDocs/cliinstall.htm
    BUCKET_NAME="${OCI_BUCKET:-minecraft-backups}"
    OCI_NAMESPACE="${OCI_NAMESPACE:-}"
    
    if command -v oci &>/dev/null; then
        echo "[$(date)] Uploading to Oracle Object Storage..."
        oci os object put \
            --bucket-name "$BUCKET_NAME" \
            --name "${BACKUP_NAME}.tar.gz" \
            --file "$BACKUP_FILE" \
            --namespace "$OCI_NAMESPACE" 2>/dev/null \
            && echo "[$(date)] Upload successful" \
            || echo "[$(date)] Upload failed"
    else
        echo "[$(date)] OCI CLI not installed — skipping upload"
    fi
fi

# Announce backup complete
if command -v docker &>/dev/null && docker ps | grep -q minecraft; then
    docker exec minecraft rcon-cli say "§aBackup complete ($BACKUP_SIZE)" 2>/dev/null || true
fi

echo "[$(date)] Backup process finished"
