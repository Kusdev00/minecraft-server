# Plugin Reference & Installation Guide
## Minecraft Server Plugins — June 2026 Versions

---

## 1. WorldGuard — Region Protection
**Version**: 7.0.11  
**Download**: https://modrinth.com/plugin/worldguard  
**Source**: https://github.com/EngineHub/WorldGuard  
**Dependency**: WorldEdit (must be installed first)

### What it does
- Define protected regions where only specified players can build
- Set flags per region (PvP on/off, mob spawning, entry messages, etc.)
- Prevent fire spread, creeper explosions, and other damage globally

### Essential Commands
```
/rg define <name>          # Create a region (after selecting with WorldEdit)
/rg addmember <name> <player>   # Add player to region
/rg flag <name> pvp deny         # Disable PvP in region
/rg flag <name> greeting Welcome # Entry message
/rg info                      # Show region info at current location
```

### Key Config Settings
- `regions.enable: true` — Enable region protection
- `player-damage.invincibility-removes-mobs: false` — Keep mobs away from god-mode players
- Set protection flags in `worlds/world/config.yml` for per-world defaults

---

## 2. GriefPrevention — Land Claiming
**Version**: 18.1.4 (fork — original is unmaintained)  
**Download**: https://www.spigotmc.org/resources/griefprevention3d.127137/  
**Source**: https://github.com/GriefPrevention/GriefPrevention  

### What it does
- Players claim land by placing a golden shovel
- Auto-trusts claim owner; others can't build/break in claims
- Prevents grief without admin intervention
- Supports claim blocks earned through playtime

### Essential Commands
```
/claim                    # Create a claim at current position (golden shovel)
/claimlist                # List your claims
/trust <player>           # Allow player to build in your claim
/untrust <player>         # Remove build permission
/accesstrust <player>     # Allow using buttons/chests
/containertrust <player>  # Allow full container access
/abandonclaim             # Delete current claim
/claimblocks              # Check claim block balance
```

### Key Config Settings
- `Claims.Mode: Survival` — Enable claiming in survival
- `Claims.InitialBlocks: 100` — Starting claim blocks
- `Claims.BlocksAccruedPerHour: 100` — Blocks earned per hour played
- `Claims.MaxAccruedBlocks: 80000` — Cap on earned blocks
- `Claims.MinimumWidth: 5` — Minimum claim width
- `Claims.AutomaticNewPlayerClaimsRadius: 4` — Auto-protect new players

---

## 3. EssentialsX — Core Utilities
**Version**: 2.22.0  
**Download**: https://github.com/EssentialsX/Essentials/releases  
**Source**: https://github.com/EssentialsX/Essentials  

### What it does
- **Teleportation**: /tpa, /tpaccept, /tpdeny, /spawn, /back
- **Homes**: /sethome, /home, /delhome
- **Economy**: /pay, /balance, /sell (requires Vault)
- **Chat**: /msg, /nick, /mute
- **Utility**: /heal, /feed, /fly, /god, /workbench, /enderchest

### Installation
EssentialsX comes as multiple jars — install ALL of these:
- `EssentialsX.jar` — Core plugin
- `EssentialsXChat.jar` — Chat formatting (required for chat features)
- `EssentialsXSpawn.jar` — /spawn command

### Essential Commands
```
/sethome [name]           # Set a home location
/home [name]              # Teleport to home
/delhome [name]           # Delete a home
/tpa <player>             # Request to teleport to player
/tpaccept                 # Accept teleport request
/tpdeny                   # Deny teleport request
/spawn                    # Go to world spawn
/back                     # Return to previous location
/pay <player> <amount>    # Send money
/balance                  # Check balance
/msg <player> <message>   # Private message
/nick <nickname>          # Set display name
```

### Key Config Settings
- `homes.default: 3` — Number of homes per player
- `teleport.delay: 3` — Seconds before teleport (anti-combat-log)
- `teleport.cooldown: 5` — Cooldown between teleports
- `teleportrequest.timeout: 60` — TPA request expiry
- `economy.starting-balance: 1000` — Starting money
- `auto-afk: 10` — Auto-AFK after 10 minutes idle

---

## 4. CoreProtect — Block Logging & Rollback
**Version**: 23.4  
**Download**: https://hangar.papermc.io/mrap/CoreProtect  
**Source**: https://github.com/PlayPro/CoreProtect  

### What it does
- Logs every block placement, break, and container transaction
- Allows rollback of grief (even days later)
- Lookup who placed/broke any block
- Minimal performance impact (async logging)

### Essential Commands
```
/co inspect              # Toggle inspection mode (left/click blocks)
/co lookup u:<player> t:1h    # See player's actions in last hour
/co rollback u:<player> t:1h  # Roll back player's actions
/co restore u:<player> t:1h  # Undo a rollback
/co purge t:30d          # Delete data older than 30 days
/co reload               # Reload config
/co status               # Show plugin status
```

### Key Config Settings
- `logging.block: true` — Log block changes
- `logging.containers: true` — Log chest/container transactions
- `logging.entity-kills: true` — Log mob kills
- `logging.sign-text: true` — Log sign text
- `purge.enabled: true` — Auto-cleanup old data
- `purge.days: 30` — Keep 30 days of history
- `database.type: sqlite` — Use SQLite (no MySQL needed for small servers)

---

## 5. Vault — Permissions & Economy API
**Version**: 1.7.3  
**Download**: https://www.spigotmc.org/resources/vault.34315/  
**Source**: https://github.com/MilkBowl/Vault  

### What it does
- **Not a standalone plugin** — it's an API framework
- Required by EssentialsX (economy), any permissions plugin, and most economy plugins
- Provides unified interface for permissions, chat, and economy

### Installation
Just drop `Vault.jar` in the plugins folder. No configuration needed.

### Dependencies it enables
- **LuckPerms** — Permissions management (recommended)
- **EssentialsX Economy** — In-game currency
- **Any economy shop plugin** — ChestShop, ShopGUI+, etc.

### Key Config Settings
Vault has minimal config — it just needs to be present. The config auto-generates.

---

## INSTALLATION ORDER

Install plugins in this order (dependencies first):

1. **WorldEdit** (required by WorldGuard)
2. **WorldGuard** (region protection)
3. **Vault** (API framework)
4. **EssentialsX** + EssentialsXChat + EssentialsXSpawn
5. **CoreProtect** (block logging)
6. **GriefPrevention** (land claiming)

---

## DOWNLOAD LINKS SUMMARY

| Plugin | URL |
|--------|-----|
| PaperMC | https://papermc.io/downloads/paper |
| WorldEdit | https://modrinth.com/plugin/worldedit |
| WorldGuard | https://modrinth.com/plugin/worldguard |
| EssentialsX | https://github.com/EssentialsX/Essentials/releases |
| Vault | https://www.spigotmc.org/resources/vault.34315/ |
| CoreProtect | https://hangar.papermc.io/mrap/CoreProtect |
| GriefPrevention | https://www.spigotmc.org/resources/griefprevention3d.127137/ |
