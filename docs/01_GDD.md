# 01 — Game Design Document: Run for Mist

**Project:** Run for Mist (`roblox-21-boss-rush`)  
**Genre:** Simulator / Movement-Shooter Boss Rush  
**Platform:** Roblox (Rojo + Luau)

---

## 1. High Concept

**Run for Mist** combines incremental treadmill training and 5-tier Base Upgrades with high-mobility, Rivals-style third/first-person gunplay across a 21-zone boss rush. Players train on treadmills to build **Power** (damage multiplier) and earn **Coins**, upgrade their Base (`Lv.1`–`Lv.5`), unlock a 5-tier arsenal of guns and hatch 4 tiers of pet eggs with 3D followers, fast-travel across unlocked zones (`[T]`), and defeat increasingly dangerous zone bosses—culminating in **Level 21: The Invisible Beast**.

---

## 2. Core Gameplay Loop

1. **Train (`TreadmillService`)**: Stand on zone treadmills to gain `Power` and `Coins` every `1.0s` tick (scaled by `BasePowerMultiplier` and `BaseCoinMultiplier`). Higher-tier treadmills require minimum `Power` thresholds.
2. **Gear Up & Upgrade (`BaseUpgradeService`, `GunShopService`, `EggService`)**:
   - Upgrade Base Tiers (`"BaseUpgradePad"` or the top-left `ProgressionCard` `Upgrade Base` button) across 5 levels (`Campfire Starter Base` through `Mythic Astral Fortress`) to permanently multiply training `Power`, `Coins` earned from treadmills and bosses, and `MaxHealth`.
   - Visit `"GunShop"` stations (styled in-world via `WorldDecoratorClient`) or press `[G]` to purchase and equip higher-tier guns across a 5-tier progression using `Coins` and `UnlockedZone` milestones.
   - Interact with `"EggStation"` pedestals across 4 egg tiers (`StarterEgg`, `LavaEgg`, `FrostEgg`, `CosmicEgg`) for passive `PetDamageMultiplier` and `PetSpeedMultiplier` bonuses, accompanied by a live 3D companion via `PetFollowerClient`.
3. **Fight (`MovementController` + `GunClient` + `WeaponService`)**: Engage the current zone's Boss using sprint, slide, slide-jump, and 2-charge directional dashes to dodge melee strikes and telegraphed AoE slam rings while landing headshots.
4. **Unlock & Fast-Travel (`BossController` + `ZoneGateService` + `ZoneTeleporterService`)**: Defeating a boss awards `RewardCoins` (scaled by `BaseCoinMultiplier`) and increments `UnlockedZone` (`zone + 1`) for all players who contributed damage, opening `"ZoneGate"` barriers and unlocking destinations in the `ZONES [T]` fast-travel menu.
5. **Repeat to Zone 21**: Progress through 21 escalating zones, culminating in the Invisible Beast endgame encounter.

---

## 3. Zone Progression

### Confirmed Zones (1–7)

| Zone | Zone Name | Boss Name | Boss HP | Boss Damage | Boss Speed | Reward Coins | Special Notes |
|---:|---|---|---:|---:|---:|---:|---|
| **1** | Backyard | Starter Boss | 120 | 10 | 14 | 50 | Tutorial encounter; `SlamDamage = 35`, `SlamRadius = 14`, `Scale = 1.4` |
| **2** | Wildlife | Wild Beast | 280 | 16 | 16 | 120 | Introduces faster chase pacing (`Scale = 1.5`) |
| **3** | Lava Core | Demon | 600 | 24 | 17 | 260 | Higher melee & AoE pressure (`Scale = 1.6`) |
| **4** | Heavenly Heights | Angel | 1,100 | 32 | 19 | 500 | High-mobility chase check (`Scale = 1.65`) |
| **5** | Beast Ancient | Massive King Kong | 1,800 | 40 | 16 | 850 | Heavy tank boss (`Scale = 2.0`) |
| **6** | Abyssal Depths | Kraken | 2,400 | 45 | 18 | 1,100 | Late-early DPS check (`Scale = 1.85`) |
| **7** | **Frostbite** | **Ice Bigfoot** | **3,200** | **52** | **19** | **1,500** | End of early-game milestone (`Scale = 1.9`) |

*(All Zone 1–21 values are data-driven in `src/shared/Config/ZoneConfig.luau`.)*

### Expansion Zones (8–20)

Zones 8–20 bridge the mid-to-late game progression from **Zone 8 (`Sandstorm Canyon`)** through **Zone 20 (`Galaxy Core`)** using the exact same `ZoneData` schema:
- **HP Scaling**: Exponential curve from Zone 7 (`3,200` HP) across rebalanced endgame Zones 15–20 (`28,000`–`130,000` HP) toward Zone 21 (`220,000` HP).
- **Damage & Speed Scaling**: Boss speed scales from `19` toward `24`, forcing players to master Slide-Jump, 2-charge Dash (`Q`), pet speed buffs, and higher-tier weapons.
- **Zero-Code Expansion**: Each zone is configured in `ZoneConfig.luau` and paired with Studio `"BossSpawn"` (`ZoneNumber` / `Zone`) and `"ZoneGate"` (`ZoneNumber`) parts—no `BossController` rewrites required.

---

## 4. Endgame: Level 21 — The Unseen Realm

| Field | Value |
|---|---|
| **Zone** | `21` |
| **Zone Name** | The Unseen Realm |
| **Boss Name** | The Invisible Beast |
| **Boss HP** | `220,000` |
| **Boss Damage** | `120` |
| **Boss Speed** | `24` |
| **Reward Coins** | `25,000` |
| **IsInvisible** | `true` |
| **RevealCostRobux** | `123` |

### The 123 Robux Reveal Column Mechanic
- **Default State**: The Invisible Beast spawns with all body parts fully transparent (`Transparency = 1`) and **no** overhead HP `BillboardGui`, making it invisible to players. Players can only infer its position from movement/slam telegraphs or blind fire.
- **Reveal Column (`"RevealColumn"`)**: A dedicated interactive **Reveal Column** in Zone 21 (enhanced in 3D via `WorldDecoratorClient`) offers a **123 Robux** Developer Product purchase (`RevealCostRobux = 123`).
- **Per-Player Reveal**: Upon purchase confirmation (`RevealColumnService`), **only the purchasing player's client** (`Milestone3Client`) reveals the Invisible Beast locally via `LocalTransparencyModifier = -1` (making its parts visible to that player without revealing it to other players in the server).

---

## 5. Base Upgrades, Weapons, Eggs & World Systems

### 5-Tier Base Upgrade Progression (`BaseUpgradeConfig.luau` + `BaseUpgradeService`)
Players invest `Coins` via `"BaseUpgradePad"` prompts or the HUD `Upgrade Base` button (`Phase5Client`) to advance through 5 Base tiers:
1. **`Lv.1` — `Campfire Starter Base`**: `0` Coins, `1.00x` Power, `1.00x` Coins, `+0` MaxHP.
2. **`Lv.2` — `Reinforced Timber Base`**: `250` Coins, `1.35x` Power, `1.25x` Coins, `+25` MaxHP.
3. **`Lv.3` — `Iron Bastion Base`**: `1,200` Coins, `1.85x` Power, `1.60x` Coins, `+60` MaxHP.
4. **`Lv.4` — `Frost Citadel Base`**: `4,500` Coins, `2.60x` Power, `2.15x` Coins, `+110` MaxHP.
5. **`Lv.5` — `Mythic Astral Fortress`**: `15,000` Coins, `4.00x` Power, `3.00x` Coins, `+200` MaxHP.

### 5-Tier Gun Progression (`GunConfig.luau` + `GunShopService`)
Players unlock and equip progressively stronger weapons sorted by `Order` (`1` to `5`) as they earn `Coins` and clear `RequiredZone` gates:
1. **`StarterPistol`** (`Backyard Blaster`) — Tier 1 starter sidearm (`Order = 1`, `RequiredZone = 1`, `CostCoins = 0`).
2. **`JungleSMG`** (`Wilderness SMG`) — Tier 2 rapid-fire automatic SMG (`Order = 2`, `RequiredZone = 2`, `CostCoins = 150`).
3. **`MagmaCarbine`** (`Lava Carbine`) — Tier 3 mid-game automatic rifle (`Order = 3`, `RequiredZone = 4`, `CostCoins = 750`).
4. **`FrostRailgun`** (`Frostbite Railgun`) — Tier 4 high-impact precision weapon (`Order = 4`, `RequiredZone = 7`, `CostCoins = 2,500`).
5. **`CosmicNova`** (`Galaxy Nova Rifle`) — Tier 5 endgame weapon (`Order = 5`, `RequiredZone = 14`, `CostCoins = 12,000`).

### 4-Tier Pet Eggs & 3D Followers (`EggConfig.luau` + `EggService` + `PetFollowerClient`)
- **`StarterEgg` (`Backyard Egg`, `100` Coins)**: `Backyard Pup` (Common, `1.15x` DMG), `Forest Fox` (Rare, `1.35x` DMG), `Wild Wolf` (Epic, `1.75x` DMG), `Alpha Bear` (Mythic, `2.50x` DMG).
- **`LavaEgg` (`Lava Egg`, `800` Coins)**: `Ember Imp` (Common, `2.00x` DMG), `Magma Hound` (Rare, `2.60x` DMG), `Sky Seraph` (Epic, `3.40x` DMG), `Ancient Kong` (Mythic, `4.75x` DMG).
- **`FrostEgg` (`Frost Egg`, `3,500` Coins)**: `Abyssal Squid` (Common, `3.50x` DMG), `Yeti Cub` (Rare, `4.50x` DMG), `Crystal Golem` (Epic, `6.00x` DMG), `Frost Monarch` (Mythic, `8.50x` DMG).
- **`CosmicEgg` (`Cosmic Egg`, `14,000` Coins)**: `Cyber Drone` (Common, `6.50x` DMG), `Void Wyvern` (Rare, `8.50x` DMG), `Chrono Phoenix` (Epic, `11.50x` DMG), `Unseen Oracle` (Mythic, `16.00x` DMG).
- **Passive Buffs & Followers**: Equipped pets apply `PetDamageMultiplier` and `PetSpeedMultiplier` attributes and spawn a procedural 3D pet companion (`PetFollowerClient`) that orbits beside the player.

### Zone Fast-Travel & World Bootstrap (`ZoneTeleporterService` + `Phase5Client` + `WorldBootstrapService`)
- **Zone Fast-Travel (`[T]`)**: Pressing `[T]` or clicking `ZONES [T]` opens `ZoneTeleportPanel` (`Zone 0 — Starter Base` through `Zone 21 — The Unseen Realm`), allowing instant teleportation (`1.5s` cooldown) to the Starter Base or any unlocked zone.
- **Procedural World Bootstrap (`WorldBootstrapService`)**: Automatically generates missing Starter Base stations (`SpawnLocation`, 3 `Treadmill`s, 4 `EggStation`s, `GunShopBooth`, `BaseUpgradePad`) and Zones `1..21` (`ZoneGate` `2..21`, `BossSpawn` `1..21`, Zone 21 `RevealColumn`) under `Workspace.GeneratedWorld` when those tags are absent in Studio.
- **3D Station Visuals (`WorldDecoratorClient`)**: Procedurally decorates `"Treadmill"`, `"EggStation"` (with egg-specific neon accent colors and live `DisplayName`/`CostCoins` billboards), `"ZoneGate"`, `"RevealColumn"`, `"GunShop"`, and `"BaseUpgradePad"` instances on the client without extra Studio mesh dependencies.

---

## 6. Combat & Movement Pillars

- **Movement (`MovementController`)**:
  - **Sprint (`LeftShift`)**: Increases WalkSpeed (`16 -> 26`, scaled by `PetSpeedMultiplier`) with smooth FOV tween (`70 -> 80`).
  - **Slide (`C` / `LeftControl` while moving)**: Burst from `46 -> 22` studs/s over `0.65s`, lowers camera offset to `(0, -1.5, 0)` with subtle roll. Jumping mid-slide executes a **Slide-Jump** preserving horizontal momentum.
  - **Directional Dash (`Q`)**: `2` charges (`1.8s` recharge each), `0.18s` `LinearVelocity` impulse at `68` studs/s in WASD direction (or camera lookVector if stationary).
- **Gunplay (`GunClient` + `WeaponService`)**:
  - Supports semi-auto and `Automatic` fire modes, per-gun `GunColor` visuals, `TracerColor`, spread, and reload timing.
  - **Power & Pet Scaling**: Player `Power` (sub-linear `CombatMath.getPowerMultiplier`) and clamped `PetDamageMultiplier` (`1.0..15.0`) amplify gun damage (`CombatMath.calculateGunDamage`):
    $$\text{Damage} = \max\Big(1,\ \left\lfloor \max(1, \text{BaseDamage}) \times \left(1 + \max(0, \text{Power})^{0.45} \times 0.12\right) \times \operatorname{clamp}(\text{PetDamageMult}, 1.0, 15.0) \times \text{HeadshotMult} + 0.5 \right\rfloor\Big)$$
