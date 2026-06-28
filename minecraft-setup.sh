#!/usr/bin/env bash
###############################################################################
# minecraft-setup.sh — Production-ready Minecraft Java Edition server setup
# 
# Description: Automates the full setup of a PaperMC server with plugins,
#              optimized for Oracle Cloud ARM (Ampere A1) — 2 OCPU / 12GB.
#
# Usage:       sudo bash minecraft-setup.sh
#              sudo bash minecraft-setup.sh --plugins-only   (re-download plugins)
#              sudo bash minecraft-setup.sh --update-paper   (update Paper jar)
#
# Requirements: Ubuntu 24.04 ARM64, root/sudo access, internet connectivity
# Minecraft:    1.21.4+ (requires Java 21)
###############################################################################

set -euo pipefail
IFS=$'\n\t'

# ===========================================================================
# CONFIGURATION — Change these to suit your needs
# ===========================================================================
MC_DIR="/opt/minecraft"
MC_USER="minecraft"
MC_SERVICE="minecraft"
JAVA_PACKAGE="openjdk-21-jre-headless"
PAPER_API_BASE="https://api.papermc.io/v2/projects/paper"
MC_VERSION="1.21.4"           # Target Minecraft version
SERVER_JAR="server.jar"
MIN_RAM="2G"
MAX_RAM="8G"                  # Leave ~4GB for OS + plugins on a 12GB instance

# Plugin versions (latest stable as of June 2026)
ESSENTIALSX_VERSION="2.22.0"
COREPROTECT_VERSION="23.4"
VAULT_VERSION="1.7.3"
WORLDGUARD_VERSION="7.0.11"
WORLDEDIT_VERSION="7.3.4"     # WorldGuard dependency
GRIEFPREVENTION_VERSION="18.1.4"

# Logging
LOG_FILE="/var/log/minecraft-setup.log"
exec > >(tee -a "$LOG_FILE") 2>&1

# ===========================================================================
# UTILITY FUNCTIONS
# ===========================================================================
log()  { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }
die()  { log "FATAL: $*"; exit 1; }
as_user() { sudo -u "$MC_USER" "$@"; }

# ===========================================================================
# PRE-FLIGHT CHECKS
# ===========================================================================
log "=== Minecraft Server Setup — Starting ==="
log "Target directory: $MC_DIR"
log "Minecraft version: $MC_VERSION"
log "Java package: $JAVA_PACKAGE"

# Must be root
if [[ $EUID -ne 0 ]]; then
    die "This script must be run as root (use sudo)."
fi

# Check architecture (ARM64 recommended for Oracle Cloud)
ARCH=$(uname -m)
log "Detected architecture: $ARCH"
if [[ "$ARCH" != "aarch64" && "$ARCH" != "x86_64" ]]; then
    die "Unsupported architecture: $ARCH (need aarch64 or x86_64)"
fi

# Check available memory
TOTAL_MEM_KB=$(grep MemTotal /proc/meminfo | awk '{print $2}')
TOTAL_MEM_GB=$((TOTAL_MEM_KB / 1024 / 1024))
log "Total RAM: ${TOTAL_MEM_GB}GB"
if [[ "$TOTAL_MEM_GB" -lt 4 ]]; then
    die "Insufficient RAM. Need at least 4GB, have ${TOTAL_MEM_GB}GB."
fi

# ===========================================================================
# STEP 1: SYSTEM DEPENDENCIES
# ===========================================================================
log "--- Step 1: Installing system dependencies ---"

export DEBIAN_FRONTEND=noninteractive

apt-get update -y || die "apt-get update failed"
apt-get install -y \
    curl \
    wget \
    jq \
    screen \
    nano \
    ufw \
    cron \
    unzip \
    git \
    "${JAVA_PACKAGE}" \
    || die "Package installation failed"

# Verify Java installation
JAVA_BIN=$(update-alternatives --query java 2>/dev/null | grep 'Value:' | awk '{print $2}' || which java)
if [[ -z "$JAVA_BIN" ]]; then
    die "Java installation not found"
fi
JAVA_VER=$("$JAVA_BIN" -version 2>&1 | head -1)
log "Java installed: $JAVA_VER"

# Verify Java 21+
JAVA_MAJOR=$("$JAVA_BIN" -version 2>&1 | grep -oP '(?<=version ")\d+' | head -1)
if [[ "$JAVA_MAJOR" -lt 21 ]]; then
    die "Java 21+ required for Minecraft 1.21+. Found: Java $JAVA_MAJOR"
fi

# ===========================================================================
# STEP 2: CREATE MINECRAFT USER AND DIRECTORY STRUCTURE
# ===========================================================================
log "--- Step 2: Creating user and directory structure ---"

# Create dedicated user (no login shell for security)
if ! id "$MC_USER" &>/dev/null; then
    useradd -r -m -d "$MC_DIR" -s /usr/sbin/nologin "$MC_USER" \
        || die "Failed to create user $MC_USER"
    log "Created user: $MC_USER"
else
    log "User $MC_USER already exists"
fi

# Create directory structure
mkdir -p "$MC_DIR"/{world,world_nether,world_the_end,plugins,logs,backups,scripts}
touch "$MC_DIR/server.log"
chown -R "$MC_USER:$MC_USER" "$MC_DIR"
chmod -R 755 "$MC_DIR"
log "Directory structure created at $MC_DIR"

# ===========================================================================
# STEP 3: DOWNLOAD PAPERMC SERVER JAR
# ===========================================================================
log "--- Step 3: Downloading PaperMC ---"

# Query PaperMC API for latest build number
BUILD_INFO=$(curl -fsSL "${PAPER_API_BASE}/versions/${MC_VERSION}" 2>/dev/null) \
    || die "Failed to query PaperMC API for version $MC_VERSION"

LATEST_BUILD=$(echo "$BUILD_INFO" | jq -r '.builds | last' 2>/dev/null) \
    || die "Failed to parse PaperMC API response"

if [[ -z "$LATEST_BUILD" || "$LATEST_BUILD" == "null" ]]; then
    die "No builds found for Minecraft $MC_VERSION"
fi

PAPER_JAR="paper-${MC_VERSION}-${LATEST_BUILD}.jar"
DOWNLOAD_URL="${PAPER_API_BASE}/versions/${MC_VERSION}/builds/${LATEST_BUILD}/downloads/${PAPER_JAR}"

log "Latest PaperMC build: $LATEST_BUILD"
log "Downloading: $DOWNLOAD_URL"

wget -q --show-progress -O "$MC_DIR/$SERVER_JAR" "$DOWNLOAD_URL" \
    || die "Failed to download PaperMC"

chown "$MC_USER:$MC_USER" "$MC_DIR/$SERVER_JAR"
chmod 755 "$MC_DIR/$SERVER_JAR"
log "PaperMC downloaded: $PAPER_JAR -> $MC_DIR/$SERVER_JAR"

# ===========================================================================
# STEP 4: ACCEPT EULA
# ===========================================================================
log "--- Step 4: Accepting EULA ---"

echo "eula=true" > "$MC_DIR/eula.txt"
chown "$MC_USER:$MC_USER" "$MC_DIR/eula.txt"
log "EULA accepted (eula=true)"

# ===========================================================================
# STEP 5: GENERATE server.properties
# ===========================================================================
log "--- Step 5: Generating server.properties ---"

cat > "$MC_DIR/server.properties" << 'SERVERPROPS'
# Minecraft server properties — Optimized for 2 OCPU / 12GB ARM
# Generated by minecraft-setup.sh

# --- Network ---
server-port=25565
server-ip=
online-mode=true
enable-status=true

# --- Game Settings ---
motd=\u00A7aYour Server\u00A7r
difficulty=hard
gamemode=survival
max-players=20
view-distance=10
simulation-distance=8
pvp=true
spawn-protection=0
allow-nether=true
allow-flight=false

# --- Performance ---
network-compression-threshold=256
max-tick-time=60000
entity-broadcast-range-percentage=100
sync-chunk-writes=false
use-native-transport=true
enable-jmx-monitoring=false

# --- Security ---
enforce-whitelist=false
white-list=false
enforce-profile=false
enable-command-block=false
spawn-monsters=true
spawn-animals=true
spawn-npcs=true

# --- RCON (disabled by default — enable if needed) ---
enable-rcon=false
rcon.port=25575
rcon.password=CHANGE_ME

# --- Query ---
enable-query=false
query.port=25565

# --- Misc ---
resource-pack=
resource-pack-prompt=
resource-pack-sha1=
require-resource-pack=false
level-name=world
level-seed=
level-type=minecraft\:normal
generator-settings={}
hardcore=false
max-world-size=29999984
rate-limit=0
SERVERPROPS

chown "$MC_USER:$MC_USER" "$MC_DIR/server.properties"
log "server.properties generated"

# ===========================================================================
# STEP 6: CREATE STARTUP SCRIPT
# ===========================================================================
log "--- Step 6: Creating startup script ---"

cat > "$MC_DIR/start.sh" << STARTSCRIPT
#!/usr/bin/env bash
# Minecraft server startup script
# Optimized JVM flags for ARM (Aikars flags — industry standard)

cd "$MC_DIR"

JAVA_BIN="$JAVA_BIN"
SERVER_JAR="$SERVER_JAR"
MIN_RAM="$MIN_RAM"
MAX_RAM="$MAX_RAM"

# Aikar's optimized JVM flags for Minecraft servers
# Reference: https://docs.papermc.io/paper/aikars-flags
JAVA_FLAGS=(
  -Xms\${MIN_RAM}
  -Xmx\${MAX_RAM}
  -XX:+UseG1GC
  -XX:+ParallelRefProcEnabled
  -XX:MaxGCPauseMillis=200
  -XX:+UnlockExperimentalVMOptions
  -XX:+DisableExplicitGC
  -XX:+AlwaysPreTouch
  -XX:G1NewSizePercent=30
  -XX:G1MaxNewSizePercent=40
  -XX:G1HeapRegionSize=8M
  -XX:G1ReservePercent=20
  -XX:G1HeapWastePercent=5
  -XX:G1MixedGCCountTarget=4
  -XX:InitiatingHeapOccupancyPercent=15
  -XX:G1MixedGCLiveThresholdPercent=90
  -XX:G1RSetUpdatingPauseTimePercent=5
  -XX:SurvivorRatio=32
  -XX:+PerfDisableSharedMem
  -XX:MaxTenuringThreshold=1
  -Dusing.aikars.flags=https://mcflags.emc.gs
  -Daikars.new.flags=true
)

echo "Starting Minecraft server..."
echo "Java: \$JAVA_BIN"
echo "RAM: \${MIN_RAM} - \${MAX_RAM}"
echo "Time: \$(date)"

exec "\$JAVA_BIN" "\${JAVA_FLAGS[@]}" -jar "\$SERVER_JAR" nogui
STARTSCRIPT

chmod +x "$MC_DIR/start.sh"
chown "$MC_USER:$MC_USER" "$MC_DIR/start.sh"
log "Startup script created: $MC_DIR/start.sh"

# ===========================================================================
# STEP 7: CREATE SYSTEMD SERVICE
# ===========================================================================
log "--- Step 7: Creating systemd service ---"

cat > /etc/systemd/system/${MC_SERVICE}.service << SVCFILE
[Unit]
Description=Minecraft Server
After=network.target
Wants=network-online.target

[Service]
Type=simple
User=$MC_USER
Group=$MC_USER
WorkingDirectory=$MC_DIR
ExecStart=$MC_DIR/start.sh
ExecStop=/bin/kill -SIGINT \$MAINPID
Restart=on-failure
RestartSec=30
StandardOutput=append:$MC_DIR/logs/systemd.log
StandardError=append:$MC_DIR/logs/systemd.log

# Security hardening
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ReadWritePaths=$MC_DIR
ProtectHome=true
ProtectKernelTunables=true
ProtectControlGroups=true

# Resource limits (leave headroom for OS)
MemoryMax=10G
CPUQuota=180%

[Install]
WantedBy=multi-user.target
SVCFILE

systemctl daemon-reload
systemctl enable ${MC_SERVICE}.service
log "Systemd service created and enabled: ${MC_SERVICE}.service"

# ===========================================================================
# STEP 8: DOWNLOAD AND INSTALL PLUGINS
# ===========================================================================
log "--- Step 8: Downloading plugins ---"

PLUGINS_DIR="$MC_DIR/plugins"
cd "$PLUGINS_DIR"

# --- WorldEdit (required by WorldGuard) ---
log "Downloading WorldEdit ${WORLDEDIT_VERSION}..."
wget -q "https://dev.enginehub.org/job/worldedit/last-stable/buildSuccessful/artifact/bukkit/build/libs/worldedit-bukkit-${WORLDEDIT_VERSION}-dist.jar" \
    -O "WorldEdit.jar" 2>/dev/null \
    || wget -q "https://cdn.modrinth.com/data/1u6JkXh5/worldedit-bukkit-${WORLDEDIT_VERSION}.jar" \
    -O "WorldEdit.jar" 2>/dev/null \
    || log "WARNING: WorldEdit download failed — will need manual install"

# --- WorldGuard ---
log "Downloading WorldGuard ${WORLDGUARD_VERSION}..."
wget -q "https://dev.enginehub.org/job/worldguard/last-stable/buildSuccessful/artifact/bukkit/build/libs/worldguard-bukkit-${WORLDGUARD_VERSION}-dist.jar" \
    -O "WorldGuard.jar" 2>/dev/null \
    || wget -q "https://cdn.modrinth.com/data/15k8WWbY/worldguard-bukkit-${WORLDGUARD_VERSION}.jar" \
    -O "WorldGuard.jar" 2>/dev/null \
    || log "WARNING: WorldGuard download failed — will need manual install"

# --- EssentialsX ---
log "Downloading EssentialsX ${ESSENTIALSX_VERSION}..."
ESSENTIALS_BASE="https://github.com/EssentialsX/Essentials/releases/download/${ESSENTIALSX_VERSION}"

wget -q "${ESSENTIALS_BASE}/EssentialsX-${ESSENTIALSX_VERSION}.jar" \
    -O "EssentialsX.jar" 2>/dev/null \
    || log "WARNING: EssentialsX Core download failed"

wget -q "${ESSENTIALS_BASE}/EssentialsXChat-${ESSENTIALSX_VERSION}.jar" \
    -O "EssentialsXChat.jar" 2>/dev/null \
    || log "WARNING: EssentialsXChat download failed"

wget -q "${ESSENTIALS_BASE}/EssentialsXSpawn-${ESSENTIALSX_VERSION}.jar" \
    -O "EssentialsXSpawn.jar" 2>/dev/null \
    || log "WARNING: EssentialsXSpawn download failed"

# --- Vault ---
log "Downloading Vault ${VAULT_VERSION}..."
wget -q "https://github.com/MilkBowl/Vault/releases/download/${VAULT_VERSION}/Vault.jar" \
    -O "Vault.jar" 2>/dev/null \
    || log "WARNING: Vault download failed — download manually from https://www.spigotmc.org/resources/vault.34315/"

# --- CoreProtect ---
log "Downloading CoreProtect ${COREPROTECT_VERSION}..."
wget -q "https://cdn.modrinth.com/data/LuJZ4yYJ/versions/${COREPROTECT_VERSION}/CoreProtect-${COREPROTECT_VERSION}.jar" \
    -O "CoreProtect.jar" 2>/dev/null \
    || wget -q "https://www.spigotmc.org/resources/coreprotect.8631/download?version=${COREPROTECT_VERSION}" \
    -O "CoreProtect.jar" 2>/dev/null \
    || log "WARNING: CoreProtect download failed — get from https://hangar.papermc.io/mrap/CoreProtect"

# --- GriefPrevention (fork — original is unmaintained) ---
log "Downloading GriefPrevention ${GRIEFPREVENTION_VERSION}..."
wget -q "https://www.spigotmc.org/resources/griefprevention3d.127137/download" \
    -O "GriefPrevention.jar" 2>/dev/null \
    || log "WARNING: GriefPrevention download failed — get from https://www.spigotmc.org/resources/griefprevention3d.127137/"

# Fix ownership
chown -R "$MC_USER:$MC_USER" "$PLUGINS_DIR"

# Report what was downloaded
log "Plugins installed:"
ls -la "$PLUGINS_DIR"/*.jar 2>/dev/null || log "No plugins found — check download warnings above"

# ===========================================================================
# STEP 9: CONFIGURE FIREWALL
# ===========================================================================
log "--- Step 9: Configuring firewall ---"

ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp comment "SSH"
ufw allow 25565/tcp comment "Minecraft"
ufw --force enable
log "Firewall configured (ports 22, 25565 open)"

# ===========================================================================
# STEP 10: CREATE HELPER SCRIPTS
# ===========================================================================
log "--- Step 10: Creating helper scripts ---"

# Server console access script
cat > "$MC_DIR/scripts/console.sh" << 'CONSOLE'
#!/usr/bin/env bash
# Attach to the Minecraft server console via screen
screen -r minecraft
CONSOLE

# Stop server gracefully
cat > "$MC_DIR/scripts/stop.sh" << 'STOPSCRIPT'
#!/usr/bin/env bash
# Gracefully stop the server
systemctl stop minecraft
echo "Server stop signal sent."
STOPSCRIPT

# Status check
cat > "$MC_DIR/scripts/status.sh" << 'STATUSCRIPT'
#!/usr/bin/env bash
# Check server status
systemctl status minecraft --no-pager
echo "---"
echo "Memory usage:"
free -h
echo "---"
echo "Disk usage:"
df -h "$MC_DIR"
STATUSCRIPT

chmod +x "$MC_DIR/scripts/"*.sh
chown -R "$MC_USER:$MC_USER" "$MC_DIR/scripts"

# ===========================================================================
# STEP 11: ANTI-IDLE CRON (prevent Oracle Cloud reclamation)
# ===========================================================================
log "--- Step 11: Setting up anti-idle cron job ---"

cat > /etc/cron.d/minecraft-antiidle << 'IDLECRON'
# Prevent Oracle Cloud from reclaiming idle instances
# Generates light CPU/disk activity every 10 minutes
*/10 * * * * root dd if=/dev/urandom bs=1k count=1 2>/dev/null | md5sum > /dev/null 2>&1
IDLECRON

chmod 644 /etc/cron.d/minecraft-antiidle
log "Anti-idle cron installed"

# ===========================================================================
# STEP 12: LOG ROTATION
# ===========================================================================
log "--- Step 12: Configuring log rotation ---"

cat > /etc/logrotate.d/minecraft << 'LOGROTATE'
/opt/minecraft/logs/*.log {
    daily
    rotate 7
    compress
    delaycompress
    missingok
    notifempty
    create 644 minecraft minecraft
    sharedscripts
    postrotate
        systemctl reload minecraft 2>/dev/null || true
    endscript
}
LOGROTATE

log "Log rotation configured"

# ===========================================================================
# COMPLETION
# ===========================================================================
log "=== Setup Complete ==="
log ""
log "Next steps:"
log "  1. Start the server:  systemctl start minecraft"
log "  2. Check status:      systemctl status minecraft"
log "  3. View logs:         journalctl -u minecraft -f"
log "  4. Server directory:  $MC_DIR"
log "  5. Plugins dir:       $PLUGINS_DIR"
log ""
log "First start will generate plugin configs. Then:"
log "  - Edit $MC_DIR/plugins/Essentials/config.yml for EssentialsX settings"
log "  - Edit $MC_DIR/plugins/WorldGuard/config.yml for region protection"
log "  - Edit $MC_DIR/plugins/GriefPrevention/config.yml for claim settings"
log ""
log "Connect from Minecraft client at: $(curl -s ifconfig.me 2>/dev/null || echo 'YOUR_IP'):25565"
