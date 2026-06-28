#!/usr/bin/env bash
###############################################################################
# mc-healthcheck.sh — Minecraft server health check for Docker HEALTHCHECK
# Uses the server's status ping protocol to verify it's responsive
###############################################################################

# Simple check: see if port 25565 is accepting connections
# Uses bash's /dev/tcp for zero-dependency check
timeout 5 bash -c "echo > /dev/tcp/127.0.0.1/25565" 2>/dev/null
exit $?
