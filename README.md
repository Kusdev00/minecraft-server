# Minecraft Server — Oracle Cloud Always Free Deployment

> **Complete automation** for running a production-ready Minecraft Java Edition server 24/7 on Oracle Cloud's Always Free tier (ARM Ampere A1).

## Quick Start

### Option A: Direct Setup (Bare Metal on Oracle Cloud)
```bash
# On your Oracle Cloud instance (Ubuntu 24.04 ARM64):
sudo bash minecraft-setup.sh
sudo systemctl start minecraft
```

### Option B: Docker (Recommended)
```bash
# Build and run:
docker compose up -d --build

# View logs:
docker compose logs -f minecraft
```

## What's Included

| File | Purpose |
|------|---------|
| `minecraft-setup.sh` | Full automation: Java 21, PaperMC, plugins, firewall, systemd service |
| `Dockerfile` |Containerized server with all plugins auto-downloaded |
| `docker-compose.yml` | Easy local testing with persistent volumes |
| `docker-entrypoint.sh` | Startup with optimized JVM flags (Aikar's flags) |
| `mc-healthcheck.sh` | Docker health check script |
| `ORACLE_CLOUD_GUIDE.md` | Step-by-step Oracle Cloud deployment |
| `PLUGINS.md` | Plugin reference — downloads, configs, commands |
| `TROUBLESHOOTING.md` | Common issues and quick reference |
| `configs/` | Ready-to-use YAML templates for all plugins |
| `scripts/minecraft-monitor.sh` | Auto-restart if server crashes |
| `scripts/minecraft-backup.sh` | Automated daily backups with rotation |
| `scripts/minecraft-healthcheck.sh` | External health check + Discord/email alerts |

## Architecture

```
┌─────────────────────────────────────────┐
│  Oracle Cloud (Always Free)             │
│  ┌─────────────────────────────────┐    │
│  │  Ubuntu 24.04 ARM64             │    │
│  │  2 OCPU / 12GB RAM              │    │
│  │  ┌───────────────────────────┐  │    │
│  │  │  Docker Container         │  │    │
│  │  │  ┌─────────────────────┐  │  │    │
│  │  │  │  PaperMC Server     │  │  │    │
│  │  │  │  Java 21 (ARM)      │  │  │    │
│  │  │  │                     │  │  │    │
│  │  │  │  Plugins:           │  │  │    │
│  │  │  │  - WorldGuard       │  │  │    │
│  │  │  │  - GriefPrevention  │  │  │    │
│  │  │  │  - EssentialsX      │  │  │    │
│  │  │  │  - CoreProtect      │  │  │    │
│  │  │  │  - Vault            │  │  │    │
│  │  │  └─────────────────────┘  │  │    │
│  │  │  Port: 25565 → 25565      │  │    │
│  │  │  Volumes: world, plugins  │  │    │
│  │  └───────────────────────────┘  │    │
│  │  Anti-idle cron (every 10m)    │    │
│  │  Daily backups (3 AM)          │    │
│  │  Monitor (every 5m)            │    │
│  └─────────────────────────────────┘    │
└─────────────────────────────────────────┘
```

## Minecraft Version
- **1.21.4** (requires Java 21)
- PaperMC (latest auto-detected build)
- All plugins at latest stable versions as of June 2026

## Oracle Cloud Resource Usage

| Resource | Used | Free Tier Limit |
|----------|------|-----------------|
| OCPU | 2 | 2 ✓ |
| RAM | 8-10GB allocated to MC | 12GB (leaves 2-4GB for OS) |
| Storage | ~50GB (world + backups) | 200GB ✓ |
| Bandwidth | <1TB/month (small server) | 10TB ✓ |

## Performance Expectations
- **10-15 players** simultaneously on 2 OCPU/12GB
- View distance: 8 chunks (tunable to 6 if needed)
- Aikar's JVM flags for optimal G1GC on ARM
- ~50-70% RAM utilization at peak

## Security
- Runs as unprivileged `minecraft` user (no login shell)
- UFW firewall (only ports 22 + 25565)
- Systemd service hardening (PrivateTmp, NoNewPrivileges, ProtectSystem)
- Docker container isolation
- Optional: restrict SSH to your IP only

## License

MIT — Use freely for personal or commercial servers.

---

## File Structure After Deployment

```
/opt/minecraft/
├── minecraft-setup.sh       # Main setup script
├── start.sh                 # Server start script
├── server.jar               # PaperMC jar
├── server.properties        # Server config
├── eula.txt                 # eula=true
├── Dockerfile
├── docker-compose.yml
├── docker-entrypoint.sh
├── mc-healthcheck.sh
├── ORACLE_CLOUD_GUIDE.md
├── PLUGINS.md
├── TROUBLESHOOTING.md
├── world/                   # Overworld
├── world_nether/            # Nether
├── world_the_end/           # The End
├── plugins/
│   ├── WorldEdit.jar
│   ├── WorldGuard.jar
│   ├── EssentialsX.jar
│   ├── EssentialsXChat.jar
│   ├── EssentialsXSpawn.jar
│   ├── Vault.jar
│   ├── CoreProtect.jar
│   ├── GriefPrevention.jar
│   ├── Essentials/          # Generated configs
│   ├── WorldGuard/
│   ├── GriefPrevention/
│   └── CoreProtect/
├── logs/
│   ├── latest.log
│   ├── systemd.log
│   └── monitor.log
├── backups/
│   └── minecraft-backup-2026-06-28_03-00-00.tar.gz
├── scripts/
│   ├── minecraft-monitor.sh
│   ├── minecraft-backup.sh
│   └── minecraft-healthcheck.sh
└── configs/
    ├── EssentialsX-config.yml
    ├── WorldGuard-config.yml
    ├── GriefPrevention-config.yml
    └── CoreProtect-config.yml
```
