#!/usr/bin/env bash
###############################################################################
# minecraft-healthcheck.sh — External health check & alert
#
# Checks if the Minecraft server is reachable and responsive.
# Can be run externally (from another machine) to verify uptime.
#
# Usage:
#   # Basic ping:
#   bash minecraft-healthcheck.sh <SERVER_IP>
#
#   # With Discord webhook alert on failure:
#   DISCORD_WEBHOOK="https://discord.com/api/webhooks/..." bash minecraft-healthcheck.sh <SERVER_IP>
#
#   # With email alert (requires mailutils):
#   ALERT_EMAIL="admin@example.com" bash minecraft-healthcheck.sh <SERVER_IP>
###############################################################################

set -euo pipefail

SERVER_IP="${1:-localhost}"
SERVER_PORT="${2:-25565}"
TIMEOUT=10

echo "[$(date)] Health check: ${SERVER_IP}:${SERVER_PORT}"

# --- Check 1: Port reachable ---
if ! timeout "$TIMEOUT" bash -c "echo > /dev/tcp/${SERVER_IP}/${SERVER_PORT}" 2>/dev/null; then
    ERROR_MSG="FAIL: Cannot reach ${SERVER_IP}:${SERVER_PORT} — server may be down"
    echo "$ERROR_MSG"
    
    # Discord alert
    if [[ -n "${DISCORD_WEBHOOK:-}" ]]; then
        curl -s -H "Content-Type: application/json" \
            -d "{\"content\": \"🚨 Minecraft Server DOWN: ${SERVER_IP}:${SERVER_PORT}\nTime: $(date)\nAction needed!\"}" \
            "$DISCORD_WEBHOOK" > /dev/null 2>&1 || true
    fi
    
    # Email alert
    if [[ -n "${ALERT_EMAIL:-}" && -x "$(command -v mail)" ]]; then
        echo "$ERROR_MSG" | mail -s "Minecraft Server DOWN: $SERVER_IP" "$ALERT_EMAIL" 2>/dev/null || true
    fi
    
    exit 1
fi

# --- Check 2: Server status (Minecraft protocol ping) ---
# Check for the server list ping response
if command -v python3 &>/dev/null; then
    python3 << 'PYEOF'
import socket, json, sys, struct

host = "${SERVER_IP}"
port = int("${SERVER_PORT}")

try:
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    sock.settimeout(10)
    sock.connect((host, port))
    
    # Handshake
    data = b"\x00"  # Packet ID
    data += b"\x00"  # Protocol version (varint) - 0 for status
    data += b"\x02" + bytes([len(host)]) + host.encode()  # Server address
    data += struct.pack('>H', port)  # Port
    data += b"\x01"  # Next state: status
    data = bytes([len(data)]) + data
    sock.send(data)
    
    # Status request
    sock.send(b"\x01\x00")
    
    # Read response
    response = b""
    while True:
        chunk = sock.recv(4096)
        if not chunk:
            break
        response += chunk
    
    # Parse JSON from response
    json_start = response.find(b"{")
    if json_start >= 0:
        status = json.loads(response[json_start:])
        desc = status.get("description", {})
        if isinstance(desc, dict):
            desc = desc.get("text", str(desc))
        players = status.get("players", {})
        version = status.get("version", {}).get("name", "unknown")
        online = players.get("online", 0)
        maximum = players.get("max", 0)
        print(f"OK: Server is UP — {desc}")
        print(f"  Version: {version}")
        print(f"  Players: {online}/{maximum}")
        latency = status.get("latency", 0)
        print(f"  Latency: {latency}ms")
    
    sock.close()
    sys.exit(0)
except Exception as e:
    print(f"WARN: Port open but status check failed: {e}")
    sys.exit(0)  # Server is up at least
PYEOF
else
    echo "OK: Port ${SERVER_PORT} is open (install python3 for detailed status)"
fi

echo "[$(date)] Health check passed"
exit 0
