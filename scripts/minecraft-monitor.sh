#!/usr/bin/env bash
###############################################################################
# minecraft-monitor.sh — Auto-restart Minecraft if it goes down
#
# Run via cron every 5 minutes:
#   */5 * * * * /opt/minecraft/scripts/minecraft-monitor.sh
###############################################################################

MC_USER="minecraft"
MC_DIR="/opt/minecraft"
LOG_FILE="/opt/minecraft/logs/monitor.log"
MAX_LOG_SIZE=1048576  # 1MB

# Truncate log if too large
if [[ -f "$LOG_FILE" && $(stat -f%z "$LOG_FILE" 2>/dev/null || stat -c%s "$LOG_FILE" 2>/dev/null) -gt $MAX_LOG_SIZE ]]; then
    > "$LOG_FILE"
fi

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOG_FILE"; }

# Check if running via systemd
if systemctl is-active --quiet minecraft 2>/dev/null; then
    exit 0
fi

# Check if running via Docker
if docker ps --format '{{.Names}}' 2>/dev/null | grep -q 'minecraft'; then
    exit 0
fi

# Server is down — attempt restart
log "ALERT: Minecraft server is not running. Attempting restart..."

# Try systemd first
if systemctl list-unit-files | grep -q minecraft.service; then
    systemctl start minecraft
    sleep 10
    if systemctl is-active --quiet minecraft; then
        log "SUCCESS: Server restarted via systemd"
        exit 0
    fi
fi

# Try Docker Compose
if [[ -f "$MC_DIR/../docker-compose.yml" ]]; then
    "$(dirname "$MC_DIR")/docker-compose.yml"
    cd "$(dirname "$MC_DIR")"
    docker compose up -d
    sleep 15
    if docker ps | grep -q minecraft; then
        log "SUCCESS: Server restarted via Docker Compose"
        exit 0
    fi
fi

# Fallback: direct start
cd "$MC_DIR"
sudo -u "$MC_USER" bash start.sh &
sleep 15
if pgrep -f "server.jar" > /dev/null; then
    log "SUCCESS: Server restarted directly"
else
    log "FATAL: All restart attempts failed!"
fi
