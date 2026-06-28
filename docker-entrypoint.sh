#!/usr/bin/env bash
###############################################################################
# docker-entrypoint.sh — Minecraft server entrypoint with Aikar's JVM flags
###############################################################################

set -e

MC_DIR="/opt/minecraft"
SERVER_JAR="server.jar"

# Aikar's optimized JVM flags (industry-standard for Minecraft servers)
# Tuned for G1GC which performs well on ARM Ampere A1
JAVA_FLAGS=(
  -Xms${MIN_RAM:-2G}
  -Xmx${MAX_RAM:-8G}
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

echo "============================================"
echo "  Minecraft Server (PaperMC ${MC_VERSION})"
echo "  Java: $(java -version 2>&1 | head -1)"
echo "  RAM:  ${MIN_RAM:-2G} - ${MAX_RAM:-8G}"
echo "  Time: $(date)"
echo "============================================"
echo ""

cd "${MC_DIR}"

# Exec replaces shell — SIGTERM from docker stop propagates to Java
exec java "${JAVA_FLAGS[@]}" -jar "${SERVER_JAR}" nogui
