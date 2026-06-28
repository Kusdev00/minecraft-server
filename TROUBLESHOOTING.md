# Minecraft Server — Troubleshooting & Quick Reference

## COMMON ISSUES

### Server Won't Start
| Symptom | Cause | Fix |
|---------|-------|-----|
| `Unsupported class file major version 65` | Wrong Java version | Install Java 21: `sudo apt install openjdk-21-jre-headless` |
| `OutOfMemoryError` | Too little RAM allocated | Reduce `-Xmx` or close other services |
| `BindException: Address already in use` | Port 25565 in use | `sudo lsof -i :25565` then kill the process |
| `eula.txt not found` or `You need to agree to the EULA` | EULA not accepted | `echo "eula=true" > /opt/minecraft/eula.txt` |
| `Permission denied` on start | Wrong file ownership | `chown -R minecraft:minecraft /opt/minecraft` |

### Can't Connect from Client
| Symptom | Cause | Fix |
|---------|-------|-----|
| "Connection timed out" | Firewall blocking port | Check UFW: `sudo ufw status` — ensure 25565/tcp allowed |
| "Connection timed out" | Oracle VCN security list | Add ingress rule for port 25565 in OCI Console |
| "Connection refused" | Server not running | `systemctl status minecraft` or `docker ps` |
| "Invalid session" / "Failed to verify username" | `online-mode=true` with cracked client | Set `online-mode=false` in server.properties (less secure) |
| "Outdated client" | Version mismatch | Match client version to server (1.21.4) |

### Plugin Issues
| Symptom | Cause | Fix |
|---------|-------|-----|
| Plugin not loading | Wrong version for MC 1.21.4 | Download correct version from SpigotMC/Modrinth |
| `NoClassDefFoundError` for Vault | Vault missing | Install Vault.jar in plugins folder |
| WorldGuard regions not working | WorldEdit missing | Install WorldEdit (required dependency) |
| EssentialsX commands not working | Missing permissions | Use LuckPerms or set `ops-permission-level=4` |
| CoreProtect not logging | SQLite locked | Restart server; check `plugins/CoreProtect/database.db` |

### Performance Issues
| Symptom | Cause | Fix |
|---------|-------|-----|
| TPS below 20 | Too many entities | `/kill @e[type=!player]` or reduce `spawn-monsters` |
| High RAM usage | View distance too high | Reduce `view-distance` to 8 in server.properties |
| Lag spikes on ARM | G1GC tuning needed | Already using Aikar's flags — reduce `-Xmx` if swapping |
| World save lag | `sync-chunk-writes=true` | Set `sync-chunk-writes=false` in server.properties |

---

## QUICK COMMANDS

### SSH into Oracle Instance
```bash
ssh -i ~/.ssh/minecraft_oracle ubuntu@<PUBLIC_IP>
```

### View Live Logs
```bash
# Systemd
journalctl -u minecraft -f

# Docker
docker compose logs -f minecraft

# Direct log file
tail -f /opt/minecraft/logs/latest.log
```

### Restart the Server
```bash
# Systemd
sudo systemctl restart minecraft

# Docker
docker compose restart minecraft

# Graceful stop (saves world)
sudo systemctl stop minecraft
# or
docker compose stop
```

### Start the Server
```bash
sudo systemctl start minecraft
# or
docker compose up -d
```

### Whitelist Management
```bash
# Enable whitelist
# In server.properties: white-list=true, enforce-whitelist=true
# Or in console:
whitelist on
whitelist add PlayerName
whitelist remove PlayerName
whitelist list
whitelist reload
```

### OP a Player
```bash
# In server console or as op in-game:
op PlayerName
deop PlayerName
```

### Run Server Console Commands
```bash
# Via RCON (if enabled)
rcon-cli <command>

# Via Docker
docker exec minecraft rcon-cli <command>

# Via screen (if running in screen)
screen -r minecraft
# Then type commands directly
```

---

## HOW TO UPDATE PLUGINS (Without Losing Data)

1. **Stop the server** (always stop before changing plugins):
   ```bash
   sudo systemctl stop minecraft
   # or
   docker compose stop
   ```

2. **Backup current plugins**:
   ```bash
   cp -r /opt/minecraft/plugins /opt/minecraft/plugins.backup
   ```

3. **Download new plugin version**:
   ```bash
   cd /opt/minecraft/plugins
   # Remove old version
   rm EssentialsX.jar
   # Download new version
   wget "https://github.com/EssentialsX/Essentials/releases/download/NEW_VERSION/EssentialsX-NEW_VERSION.jar"
   ```

4. **Start the server**:
   ```bash
   sudo systemctl start minecraft
   ```

5. **Verify in logs**:
   ```bash
   journalctl -u minecraft --since "1 min ago" | grep -i "error\|disable\|enable"
   ```

> ⚠️ **Never** update PaperMC and plugins at the same time. Update one at a time and verify.

---

## HOW TO UPDATE PAPERMC

```bash
# 1. Stop server
sudo systemctl stop minecraft

# 2. Backup
cp /opt/minecraft/server.jar /opt/minecraft/server.jar.backup

# 3. Download latest build
cd /opt/minecraft
LATEST_BUILD=$(curl -s "https://api.papermc.io/v2/projects/paper/versions/1.21.4" | jq -r '.builds | last')
wget "https://api.papermc.io/v2/projects/paper/versions/1.21.4/builds/${LATEST_BUILD}/downloads/paper-1.21.4-${LATEST_BUILD}.jar" -O server.jar
chown minecraft:minecraft server.jar

# 4. Start
sudo systemctl start minecraft
```

---

## PERFORMANCE TUNING FOR 2 OCPU / 12GB ARM

### server.properties
```properties
view-distance=8          # Default 10 — reduce to 8 for ARM
simulation-distance=6    # Default 8 — reduce to 6
max-players=15           # Limit concurrent players
network-compression-threshold=256
sync-chunk-writes=false
```

### JVM Flags (already in start.sh)
- Aikar's flags are pre-configured — they're the gold standard
- `-Xmx8G` leaves 4GB for OS + Docker overhead
- G1GC is optimal for Minecraft's allocation pattern

### Paper-Specific (paper-global.yml)
```yaml
chunk-loading:
  max-concurrent-sends: 2
  target-player-chunk-send-rate: 100.0
```

### System-Level Tuning
```bash
# Increase file descriptor limits
echo "minecraft soft nofile 65536" >> /etc/security/limits.conf
echo "minecraft hard nofile 65536" >> /etc/security/limits.conf

# Disable swap (ARM SSDs are fast enough)
sudo swapoff -a

# Set CPU governor to performance
echo performance | sudo tee /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor
```

---

## USEFUL ALIASES

Add to `~/.bashrc` on the server:
```bash
alias mc-logs='journalctl -u minecraft -f'
alias mc-restart='sudo systemctl restart minecraft'
alias mc-status='systemctl status minecraft --no-pager'
alias mc-stop='sudo systemctl stop minecraft'
alias mc-start='sudo systemctl start minecraft'
alias mc-backup='sudo bash /opt/minecraft/scripts/minecraft-backup.sh'
alias mc-console='docker exec -it minecraft bash'  # Docker only
```
