###############################################################################
# Dockerfile — Minecraft Java Edition Server (PaperMC + Plugins)
# Optimized for ARM64 (Oracle Cloud Ampere A1) and x86_64
#
# Build:   docker build -t minecraft-server .
# Run:     docker run -d -p 25565:25565 -v mc-data:/opt/minecraft minecraft-server
###############################################################################

FROM eclipse-temurin:21-jre-alpine AS base

# Metadata
LABEL maintainer="minecraft-server"
LABEL description="PaperMC Minecraft Server with plugins for Oracle Cloud"
LABEL version="1.0"

# Install required tools
RUN apk add --no-cache \
    bash \
    curl \
    wget \
    jq \
    su-exec \
    tini \
    && rm -rf /var/cache/apk/*

# ===========================================================================
# Configuration
# ===========================================================================
ENV MC_DIR=/opt/minecraft \
    MC_VERSION=1.21.4 \
    MC_USER=minecraft \
    MIN_RAM=2G \
    MAX_RAM=8G \
    PAPER_API_BASE=https://api.papermc.io/v2/projects/paper

# Plugin versions
ENV ESSENTIALSX_VERSION=2.22.0 \
    COREPROTECT_VERSION=23.4 \
    VAULT_VERSION=1.7.3 \
    WORLDGUARD_VERSION=7.0.11 \
    WORLDEDIT_VERSION=7.3.4 \
    GRIEFPREVENTION_VERSION=18.1.4

# ===========================================================================
# Create user and directories
# ===========================================================================
RUN addgroup -S minecraft && adduser -S minecraft -G minecraft

RUN mkdir -p ${MC_DIR}/{world,world_nether,world_the_end,plugins,logs,backups,scripts} \
    && chown -R minecraft:minecraft ${MC_DIR}

# ===========================================================================
# Download PaperMC
# ===========================================================================
WORKDIR ${MC_DIR}

RUN set -eux; \
    BUILD_INFO=$(curl -fsSL "${PAPER_API_BASE}/versions/${MC_VERSION}"); \
    LATEST_BUILD=$(echo "$BUILD_INFO" | jq -r '.builds | last'); \
    PAPER_JAR="paper-${MC_VERSION}-${LATEST_BUILD}.jar"; \
    DOWNLOAD_URL="${PAPER_API_BASE}/versions/${MC_VERSION}/builds/${LATEST_BUILD}/downloads/${PAPER_JAR}"; \
    echo "Downloading PaperMC build ${LATEST_BUILD}..."; \
    wget -q -O server.jar "$DOWNLOAD_URL"; \
    chown minecraft:minecraft server.jar

# ===========================================================================
# Accept EULA
# ===========================================================================
RUN echo "eula=true" > ${MC_DIR}/eula.txt && chown minecraft:minecraft ${MC_DIR}/eula.txt

# ===========================================================================
# Download Plugins
# ===========================================================================
RUN set -eux; \
    cd ${MC_DIR}/plugins; \
    \
    echo "Downloading WorldEdit..."; \
    wget -q "https://dev.enginehub.org/job/worldedit/last-stable/buildSuccessful/artifact/bukkit/build/libs/worldedit-bukkit-${WORLDEDIT_VERSION}-dist.jar" \
        -O WorldEdit.jar 2>/dev/null || echo "WARN: WorldEdit download failed"; \
    \
    echo "Downloading WorldGuard..."; \
    wget -q "https://dev.enginehub.org/job/worldguard/last-stable/buildSuccessful/artifact/bukkit/build/libs/worldguard-bukkit-${WORLDGUARD_VERSION}-dist.jar" \
        -O WorldGuard.jar 2>/dev/null || echo "WARN: WorldGuard download failed"; \
    \
    echo "Downloading EssentialsX..."; \
    wget -q "https://github.com/EssentialsX/Essentials/releases/download/${ESSENTIALSX_VERSION}/EssentialsX-${ESSENTIALSX_VERSION}.jar" \
        -O EssentialsX.jar 2>/dev/null || echo "WARN: EssentialsX failed"; \
    wget -q "https://github.com/EssentialsX/Essentials/releases/download/${ESSENTIALSX_VERSION}/EssentialsXChat-${ESSENTIALSX_VERSION}.jar" \
        -O EssentialsXChat.jar 2>/dev/null || echo "WARN: EssentialsXChat failed"; \
    wget -q "https://github.com/EssentialsX/Essentials/releases/download/${ESSENTIALSX_VERSION}/EssentialsXSpawn-${ESSENTIALSX_VERSION}.jar" \
        -O EssentialsXSpawn.jar 2>/dev/null || echo "WARN: EssentialsXSpawn failed"; \
    \
    echo "Downloading Vault..."; \
    wget -q "https://github.com/MilkBowl/Vault/releases/download/${VAULT_VERSION}/Vault.jar" \
        -O Vault.jar 2>/dev/null || echo "WARN: Vault failed"; \
    \
    echo "Downloading CoreProtect..."; \
    wget -q "https://cdn.modrinth.com/data/LuJZ4yYJ/versions/${COREPROTECT_VERSION}/CoreProtect-${COREPROTECT_VERSION}.jar" \
        -O CoreProtect.jar 2>/dev/null || echo "WARN: CoreProtect failed"; \
    \
    echo "Downloading GriefPrevention..."; \
    wget -q "https://github.com/GriefPrevention/GriefPrevention/releases/latest/download/GriefPrevention.jar" \
        -O GriefPrevention.jar 2>/dev/null || echo "WARN: GriefPrevention failed"; \
    \
    chown -R minecraft:minecraft ${MC_DIR}/plugins; \
    echo "Plugins installed:"; \
    ls -la ${MC_DIR}/plugins/*.jar 2>/dev/null || true

# ===========================================================================
# Generate server.properties
# ===========================================================================
RUN cat > ${MC_DIR}/server.properties << 'EOF'
server-port=25565
server-ip=
online-mode=true
enable-status=true
motd=\u00A7aDocker Minecraft Server\u00A7r
difficulty=hard
gamemode=survival
max-players=20
view-distance=10
simulation-distance=8
pvp=true
spawn-protection=0
allow-nether=true
allow-flight=false
network-compression-threshold=256
max-tick-time=60000
sync-chunk-writes=false
use-native-transport=true
enable-jmx-monitoring=false
enforce-whitelist=false
white-list=false
enable-command-block=false
spawn-monsters=true
spawn-animals=true
spawn-npcs=true
enable-rcon=false
enable-query=false
level-name=world
level-type=minecraft\:normal
hardcore=false
max-world-size=29999984
EOF

RUN chown minecraft:minecraft ${MC_DIR}/server.properties

# ===========================================================================
# Copy startup script
# ===========================================================================
COPY --chown=minecraft:minecraft docker-entrypoint.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/docker-entrypoint.sh

# ===========================================================================
# Health check — pings the server every 60s
# ===========================================================================
HEALTHCHECK --interval=60s --timeout=10s --start-period=120s --retries=5 \
    CMD mc-healthcheck.sh || exit 1

# ===========================================================================
# Expose Minecraft port
# ===========================================================================
EXPOSE 25565/tcp

# ===========================================================================
# Volumes for persistent data
# ===========================================================================
VOLUME ["/opt/minecraft/world", "/opt/minecraft/world_nether", "/opt/minecraft/world_the_end", "/opt/minecraft/plugins", "/opt/minecraft/logs"]

# ===========================================================================
# Use tini as init system for proper signal handling
# ===========================================================================
ENTRYPOINT ["/sbin/tini", "--"]
CMD ["docker-entrypoint.sh"]
