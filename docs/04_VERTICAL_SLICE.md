# 04 — Vertical Slice Roadmap: Run for Mist

## Milestone 1: Core Infrastructure, DataManager & Treadmills
- [x] `default.project.json` Rojo tree (`Shared`, `Server`, `Client`)
- [x] `src/shared/Config/TreadmillConfig.luau` (`--!strict`, Tiers 1–3, `TickInterval = 1.0`)
- [x] `src/server/DataManager.luau` (`PlayerData_v1`, `leaderstats`, `DataLoaded` sync, `Coins`/`Power`/`UnlockedZone`/`HasRevealPass`/`EquippedPet`/`OwnedGuns`/`EquippedGunId` APIs)
- [x] `src/server/TreadmillService.luau` (`CollectionService` `"Treadmill"`, `GetPartBoundsInBox`, `RequiredPower` check)
- [x] `src/server/Main.server.luau` (ModuleScript `.Init()` bootstrap)
- **Verify**: Place a `"Treadmill"` tagged `BasePart` (`Tier = 1`) in Studio; standing on it increments `Power` (+5) and `Coins` (+2) every second.

---

## Milestone 2: Data-Driven Bosses & Zones 1–7
- [x] `src/shared/Config/ZoneConfig.luau` (`ZoneData` type with optional AI fields, Zones 1–7 synced: Backyard `120` HP through Frostbite `3200` HP)
- [x] `src/server/BossController.luau`:
  - [x] Procedural R6-style rig spawned at `"BossSpawn"` `BasePart`s (`ZoneNumber`/`Zone` attribute)
  - [x] `"Boss"` `CollectionService` tag + overhead `BillboardGui` HP bar
  - [x] AI loop: Patrol -> Chase -> Melee & Telegraphed AoE Slam (growing red `Cylinder` warning ring)
  - [x] `BossController.RecordDamage(bossModel, player, amount)` attribution
  - [x] Death awards `RewardCoins` and `UnlockZone(player, zone + 1)` to contributors, then respawns after `RespawnTime`
- [x] `Main.server.luau` initializes `BossController.Init()`
- **Verify**: Place `"BossSpawn"` parts (`Zone = 1` and `Zone = 7`), damage and defeat Zone 1 boss, confirm `Coins += 50` and `UnlockedZone == 2`.

---

## Milestone 3: Rivals-Style Movement, Gunplay, Shops & HUD
- [x] `src/shared/Remotes.luau` (`GunFire`, `GunReload`, `GunVfx`, `HitConfirm`, `GunState`, `HatchEgg`, `EggHatched`, `RevealBoss`, `ZoneNotice`, `BuyOrEquipGun`, `GunInventorySync`, `OpenGunShop`)
- [x] `src/shared/CombatMath.luau` (`calculateGunDamage`)
- [x] `src/shared/Config/GunConfig.luau` (5-tier gun progression: `StarterPistol`, `JungleSMG`, `MagmaCarbine`, `FrostRailgun`, `CosmicNova` with `Order`, `Automatic`, `GunColor`)
- [x] `src/server/WeaponService.luau` (loadout grant for `EquippedGunId`, server raycast/ammo/cooldown validation, `CombatMath` damage, `BossController.RecordDamage`, `GunVfx`/`HitConfirm`/`GunState`, `PlayerRemoving` cleanup)
- [x] `src/server/GunShopService.luau` (`"GunShop"` `ProximityPrompt`, `OpenGunShop`, `BuyOrEquipGun`, `GunInventorySync`)
- [x] `src/client/MovementController.client.luau` (Sprint `LeftShift`, Slide `C`/`LeftControl` + Slide-Jump, 2-charge Dash `Q`, player attribute sync)
- [x] `src/client/GunClient.client.luau` (camera raycast, automatic/semi-auto fire, local tracer + muzzle flash, reload `R`, attribute sync)
- [x] `src/client/HudController.client.luau` (Dash pips, Sprint/Slide state, Gun/Ammo/Reloading, crosshair + hitmarker)
- [x] `src/client/GunShopClient.client.luau` (5-tier Gun Shop UI, `OwnedGunsCsv`/`EquippedGun` sync, buy/equip actions)
- [x] `src/client/Milestone3Client.client.luau` (`Milestone3Hud` banner for `ZoneNotice` & `EggHatched`, client-only Zone 21 reveal)
- [x] `Main.server.luau` initializes `WeaponService.Init()` and `GunShopService.Init()`
- **Verify**: Playtest with 2 clients; confirm Sprint/Slide/Dash responsiveness, 5-tier gun purchasing/equipping, headshot vs bodyshot `HitConfirm` colors, Power scaling on damage, and replicated `GunVfx` tracers.

---

## Milestone 4: Pet Eggs, Zone Expansion (8–20), 3D Visuals & Level 21 Invisible Beast
- [x] `src/shared/Config/EggConfig.luau` (`PetReward`, `EggData`, `StarterEgg` `CostCoins = 100` with 4-rarity weighted pool)
- [x] `src/server/ZoneGateService.luau` (`"ZoneGate"` barrier enforcement via `UnlockedZone` + `ZoneNotice`)
- [x] `src/server/EggService.luau` (`"EggStation"` prompt + `HatchEgg`/`EggHatched` weighted pet roll + equip)
- [x] `src/client/WorldDecoratorClient.client.luau` (procedural 3D station visuals & signage for `"EggStation"`, `"RevealColumn"`, `"GunShop"`)
- [x] `src/client/PetFollowerClient.client.luau` (procedural 3D pet companion following equipped player)
- [x] Expand `ZoneConfig.luau` with Zones 8–20 (`Sandstorm Canyon` through `Galaxy Core`) and Zone 21 (`The Unseen Realm` / `The Invisible Beast`, `IsInvisible = true`, `RevealCostRobux = 123`)
- [x] `src/server/RevealColumnService.luau` (`"RevealColumn"` prompt, `MarketplaceService.ProcessReceipt` structure, client-only `RevealBoss` sync, and Studio free test mode)
- [x] `Main.server.luau` boots all 8 Phase 4 services (`DataManager` -> `GunShopService`)

---

## Milestone 5: World Bootstrap, Base Upgrades, 4-Tier Eggs & Zone Fast-Travel
- [x] `src/shared/Config/BaseUpgradeConfig.luau` (`BaseUpgradeTier` type + 5 tiers: `Campfire Starter Base` through `Mythic Astral Fortress`)
- [x] `src/shared/Config/EggConfig.luau` expanded to 4 tiers (`StarterEgg` 100, `LavaEgg` 800, `FrostEgg` 3500, `CosmicEgg` 14000; 16 pets total)
- [x] `src/shared/Remotes.luau` updated with `RequestBaseUpgrade` and `TeleportToZone` (14 `RemoteEvent`s total)
- [x] `src/server/DataManager.luau` updated with `BaseLevel` persistence/validation, `GetBaseLevel`/`SetBaseLevel`, and `BaseLevel`/`BasePowerMultiplier`/`BaseCoinMultiplier`/`BaseMaxHealthBonus` attributes
- [x] `src/server/WorldBootstrapService.luau` (tag-guarded procedural `Workspace.GeneratedWorld` StarterBase + Zones `1..21` fallback generation)
- [x] `src/server/BaseUpgradeService.luau` (`"BaseUpgradePad"` prompt + `RequestBaseUpgrade`, `100 + BaseMaxHealthBonus` HP scaling with `DataLoaded` wait, `PlayerRemoving` cleanup)
- [x] `src/server/ZoneTeleporterService.luau` (`TeleportToZone` `0..21` with `1.5s` cooldown, `UnlockedZone` validation, `ZoneGate`/`BossSpawn` lookup, `PlayerRemoving` cleanup)
- [x] `src/server/TreadmillService.luau` & `src/server/BossController.luau` updated with `math.floor` `BasePowerMultiplier`/`BaseCoinMultiplier` scaling
- [x] `src/server/Main.server.luau` updated to 11-service boot order (`WorldBootstrapService` -> `DataManager` -> ... -> `BaseUpgradeService` -> `ZoneTeleporterService`)
- [x] `src/client/Phase5Client.client.luau` (`Phase5Hud` top-left `ProgressionCard`, bottom-left `ZONES [T]` toggle beside `GUN SHOP [G]`, `ZoneTeleportPanel` `0..21`)
- [x] `src/client/WorldDecoratorClient.client.luau` updated with `"BaseUpgradePad"` decor and 4-tier `EggConfig` station colors/labels
- [x] `src/client/PetFollowerClient.client.luau` updated with `PET_COLORS` for all 14 new Phase 5 pets
- **Verify**: Run `rojo build` / `rojo sourcemap`; in Studio playtest (even on an empty Baseplate), confirm `Workspace.GeneratedWorld` spawns StarterBase + Zones 1–21, Base Upgrades scale treadmill/boss yields & MaxHealth, 4 EggStations hatch tier pets with 3D followers, and `[T]` teleports to Starter Base (`0`) and unlocked zones (`1..21`).

---

## Milestone 6: Balance Rebalance, Modal Coordination & Stud-Scaled Billboards
- [x] `src/shared/CombatMath.luau` (`CombatMath.getPowerMultiplier` sub-linear scaling `1 + max(0, power)^0.45 * 0.12`; `calculateGunDamage` clamping `petDamageMult` to `1.0..15.0`)
- [x] `src/shared/Config/ZoneConfig.luau` (rebalanced Zones `15..21` `BossHP`: `[15]=28000`, `[16]=38000`, `[17]=52000`, `[18]=72000`, `[19]=98000`, `[20]=130000`, `[21]=220000`)
- [x] `src/client/UiModalManager.luau` (shared modal registry with `Register`, `Open`, `Toggle`, `CloseAll`, `IsOpen`, mutual exclusion across modals, and `Escape` dismissal)
- [x] `src/client/GunShopClient.client.luau` & `src/client/Phase5Client.client.luau` (`[G]`/`[T]` routed through `UiModalManager`, plus `Phase5Client` coin-shortage `Active`/`AutoButtonColor` disable and `"Need +X Coins"` feedback)
- [x] `src/client/WorldDecoratorClient.client.luau` (stud-scaled `DecorBillboard`s with `MaxDistance = 85`, `LightInfluence = 0`, `TextScaled` + `UITextSizeConstraint(MaxTextSize = 26)`, per-station stud widths `6.5`–`9.0`)
- **Verify**: Confirm `rojo build` / `rojo sourcemap` pass; in playtest verify `[G]` and `[T]` close each other, `Esc` dismisses the active modal, `ProgressionCard` disables `Upgrade Base` with `"Need +X Coins"` when short on coins, and world signs scale cleanly without overlapping neighboring pads.
- [ ] Optional: Author custom Studio map geometry tagged with `"BossSpawn"`, `"ZoneGate"`, `"Treadmill"`, `"EggStation"`, `"GunShop"`, `"BaseUpgradePad"`, and `"RevealColumn"` to override `WorldBootstrapService` fallback parts
- [ ] Assign live 123 Robux Developer Product ID to `REVEAL_PRODUCT_ID` in `RevealColumnService.luau` and verify live Robux receipt + client-only Zone 21 reveal in published playtest
