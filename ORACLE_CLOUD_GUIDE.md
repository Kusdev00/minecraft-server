# Oracle Cloud Always Free — Minecraft Server Deployment Guide
## Complete Step-by-Step (June 2026)

---

## PREREQUISITES

### 1. Oracle Cloud Account
1. Go to https://cloud.oracle.com/free/
2. Click "Sign Up" — you need a credit/debit card for verification (won't be charged for Always Free)
3. Select **Home Region**: 
   - **Frankfurt** (eu-frankfurt-1) — Best for Europe/Estonia
   - **Amsterdam** (eu-amsterdam-1) — Alternative EU
   - **Ashburn** (us-ashburn-1) — US East
   - *Note: Region choice is permanent for free tier resources*

### 2. SSH Key Pair
Generate on your local machine:
```bash
# Linux/Mac/WSL
ssh-keygen -t ed25519 -C "minecraft-server" -f ~/.ssh/minecraft_oracle
# Leave passphrase empty for automation, or set one for security

# Your public key:
cat ~/.ssh/minecraft_oracle.pub
```

### 3. Resource Limits (Always Free Tier — June 2026)
| Resource | Limit |
|----------|-------|
| Ampere A1 (ARM) | **2 OCPU + 12GB RAM** (total, flexible) |
| AMD x86 | 1 OCPU + 1GB RAM (2 instances) |
| Block Storage | 200GB total |
| Outbound Data | 10TB/month |
| Object Storage | 2GB |

> ⚠️ **Important**: As of June 15, 2026, Oracle halved the ARM allocation from 4 OCPU/24GB to 2 OCPU/12GB. Plan accordingly.

---

## DEPLOYMENT STEPS

### Step 1: Create the Compute Instance

1. Log in to Oracle Cloud Console → **Compute** → **Instances**
2. Click **Create Instance**
3. Configure:
   - **Name**: `minecraft-server`
   - **Image**: `Canonical Ubuntu 24.04` (or `Ubuntu 24.04 Minimal`)
   - **Shape**: `VM.Standard.A1.Flex` (Ampere ARM)
     - OCPUs: **2**
     - Memory: **12GB**
   - **Boot Volume**: 100GB (default is 47GB — increase for world backups)
   - **SSH Keys**: Upload or paste your public key (`minecraft_oracle.pub`)
   - **Networking**: Create new VCN with public subnet

4. Click **Create**
5. Wait 1-2 minutes for provisioning
6. Note the **Public IP** address

### Step 2: Configure Security Rules (VCN)

1. Go to **Networking** → **Virtual Cloud Networks** → Your VCN
2. **Security List** → **Add Ingress Rules**:

```
Rule 1 — SSH
  Source: 0.0.0.0/0 (or your IP for security)
  Protocol: TCP
  Port: 22

Rule 2 — Minecraft
  Source: 0.0.0.0/0
  Protocol: TCP
  Port: 25565
```

> 💡 **Security tip**: Restrict SSH (port 22) to your home IP only. Find yours at https://ifconfig.me

### Step 3: SSH Into the Instance

```bash
# From your local machine
ssh -i ~/.ssh/minecraft_oracle ubuntu@<PUBLIC_IP>

# First login — update system
sudo apt update && sudo apt upgrade -y
sudo reboot
```

### Step 4: Install Docker

```bash
# Install Docker on Ubuntu 24.04
sudo apt install -y ca-certificates curl gnupg
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Verify
sudo docker run hello-world

# Add ubuntu user to docker group (avoid sudo for docker)
sudo usermod -aG docker ubuntu
newgrp docker
```

### Step 5: Deploy the Minecraft Server

```bash
# Create directory and download files
mkdir -p ~/minecraft && cd ~/minecraft

# Option A: Copy files from this package
# (Upload minecraft-setup.sh, Dockerfile, docker-compose.yml, etc.)

# Option B: Clone from your git repo
# git clone https://github.com/your-repo/minecraft-oracle.git .

# Build and start with Docker Compose
docker compose build
docker compose up -d

# Check logs
docker compose logs -f minecraft
```

### Step 6: Verify Server is Running

```bash
# Check container status
docker ps

# Check server logs
docker compose logs --tail=50 minecraft

# Test port connectivity (from local machine)
nc -zv <PUBLIC_IP> 25565

# Or use a Minecraft server status checker website
# https://mcsrvstat.us/ — enter your IP:25565
```

### Step 7: Connect from Minecraft Client

1. Open Minecraft Java Edition (version 1.21.4)
2. Multiplayer → Add Server
3. Address: `<PUBLIC_IP>:25565`
4. Join Server

---

## KEEP SERVER ONLINE 24/7

### Oracle's Idle Reclamation Policy
Oracle **may** reclaim Always Free instances after **7 days of detected inactivity**. In practice, a Minecraft server with active connections is rarely reclaimed, but to be safe:

### Anti-Idle Cron Job

```bash
# Install anti-idle cron (runs every 10 minutes)
echo '*/10 * * * * root dd if=/dev/urandom bs=1k count=1 2>/dev/null | md5sum > /dev/null 2>&1' | sudo tee /etc/cron.d/minecraft-antiidle

# Verify
sudo crontab -l
cat /etc/cron.d/minecraft-antiidle
```

### Alternative: Lightweight Activity Script

```bash
# Create a more sophisticated anti-idle script
sudo tee /opt/minecraft/anti-idle.sh << 'EOF'
#!/usr/bin/env bash
# Generates light activity to prevent Oracle reclamation
# Also logs uptime for monitoring
echo "[$(date)] Anti-idle ping" >> /opt/minecraft/logs/anti-idle.log
dd if=/dev/urandom bs=1k count=1 2>/dev/null | md5sum > /dev/null 2>&1
# Touch a file to show activity
touch /opt/minecraft/.last-active
EOF

sudo chmod +x /opt/minecraft/anti-idle.sh
echo '*/10 * * * * root /opt/minecraft/anti-idle.sh' | sudo tee /etc/cron.d/minecraft-antiidle
```

### Docker Auto-Restart
The `docker-compose.yml` already includes `restart: unless-stopped`, so the container auto-restarts after reboots or crashes.

---

## POST-DEPLOYMENT CHECKLIST

- [ ] Server starts without errors (`docker compose logs`)
- [ ] Can connect from Minecraft client
- [ ] Firewall allows port 25565 (test with https://mcsrvstat.us/)
- [ ] Anti-idle cron is installed
- [ ] Backups are configured (see Part 6)
- [ ] Server properties are tuned (see Part 5)
- [ ] Plugin configs are reviewed (see Part 5)
- [ ] SSH restricted to your IP (optional but recommended)
