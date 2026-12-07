# 02 — Technical Design Document: Run for Mist

## 1. Architecture Overview

**Run for Mist** uses a strict **Server-Authoritative** architecture structured for Rojo (`default.project.json`):

```text
ReplicatedStorage.Shared      <- src/shared/ (Config/, Remotes.luau, CombatMath.luau)
ServerScriptService.Server    <- src/server/ (Main.server.luau + 11 Service ModuleScripts)
StarterPlayerScripts.Client   <- src/client/ (MovementController, GunClient, HudController,
                                              Milestone3Client, GunShopClient,
                                              WorldDecoratorClient, PetFollowerClient,
                                              Phase5Client, UiModalManager)
```

All `.luau` files use `--!strict`.

---

## 2. Server Initialization Pattern (`Main.server.luau`)

Server logic is encapsulated in `ModuleScript`s exposing `.Init()`. `src/server/Main.server.luau` is the single entry point and boots all 11 services in deterministic order:

1. `WorldBootstrapService.Init()` — Populates fallback `Workspace.GeneratedWorld` geometry (`StarterBase` + Zones `1..21`) for any missing gameplay tags (`Treadmill`, `EggStation`, `GunShop`, `BaseUpgradePad`, `BossSpawn`, `ZoneGate`, `RevealColumn`).
2. `DataManager.Init()` — Hooks `PlayerAdded`, `PlayerRemoving`, `BindToClose`, loads `PlayerData_v1`, initializes `leaderstats`, syncs player attributes, and sets `DataLoaded = true`.
3. `TreadmillService.Init()` — Starts the `1.0s` treadmill polling loop.
4. `BossController.Init()` — Spawns bosses at all `"BossSpawn"` tagged parts and runs their AI loops.
5. `WeaponService.Init()` — Grants the player's `EquippedGunId` `Tool` on `CharacterAdded` / `DataLoaded` and binds `GunFire` / `GunReload` remotes.
6. `ZoneGateService.Init()` — Enforces `UnlockedZone` progression barriers on `"ZoneGate"` tagged parts.
7. `EggService.Init()` — Binds `"EggStation"` prompts and `Remotes.HatchEgg` for weighted pet hatching.
8. `RevealColumnService.Init()` — Binds `"RevealColumn"` prompts, `MarketplaceService.ProcessReceipt`, and `Remotes.RevealBoss` synchronization.
9. `GunShopService.Init()` — Binds `"GunShop"` prompts (`Remotes.OpenGunShop`) and `Remotes.BuyOrEquipGun` / `Remotes.GunInventorySync`.
10. `BaseUpgradeService.Init()` — Binds `"BaseUpgradePad"` prompts, `Remotes.RequestBaseUpgrade`, and `Humanoid.MaxHealth` scaling (`100 + BaseMaxHealthBonus`).
11. `ZoneTeleporterService.Init()` — Binds `Remotes.TeleportToZone` for unlocked Zone `0..21` fast-travel with `1.5s` cooldown and `PlayerRemoving` cleanup.

---

## 3. Server Modules

### 3.1 `DataManager.luau`
- **DataStore**: `PlayerData_v1` (`Coins`, `Power`, `UnlockedZone`, `BaseLevel`, `HasRevealPass`, `EquippedPet`, `OwnedGuns`, `EquippedGunId`).
- **Session Cache & `DataLoaded` Sync**:
  - `sessionData[player.UserId]` stores loaded `PlayerSaveData` and mirrors `leaderstats` (`IntValue`s: `Coins`, `Power`, `UnlockedZone`).
  - Validates `BaseLevel` on load (`>= 1` finite integer with `BaseUpgradeConfig[level] ~= nil`, defaulting to `1`).
  - During `PlayerAdded` (and Studio pre-existing player catch-up), `loadPlayerData` initializes `leaderstats`, syncs attributes (`BaseLevel`, `BasePowerMultiplier`, `BaseCoinMultiplier`, `BaseMaxHealthBonus`, `HasRevealPass`, `PetDamageMultiplier`, `PetSpeedMultiplier`, `EquippedPetName`, `EquippedGun`, `OwnedGunsCsv`), and sets `player:SetAttribute("DataLoaded", true)` once ready so downstream services (`WeaponService`, `RevealColumnService`, `GunShopService`, `BaseUpgradeService`, `ZoneTeleporterService`) and clients do not read uninitialized defaults.
- **API**:
  - `DataManager.AddCoins(player, amount)` / `DataManager.SpendCoins(player, amount): boolean`
  - `DataManager.AddPower(player, amount)` / `DataManager.GetPower(player): number`
  - `DataManager.GetUnlockedZone(player): number` / `DataManager.UnlockZone(player, zone)`
  - `DataManager.GetBaseLevel(player): number` / `DataManager.SetBaseLevel(player, level): boolean`
  - `DataManager.SetEquippedPet(player, pet): boolean`
  - `DataManager.HasRevealPass(player): boolean` / `DataManager.SetRevealPass(player, unlocked)`
  - `DataManager.GetOwnedGuns(player)` / `DataManager.HasGun(player, gunId)` / `DataManager.UnlockGun(player, gunId)` / `DataManager.GetEquippedGun(player)` / `DataManager.SetEquippedGun(player, gunId)`

### 3.2 `TreadmillService.luau`
- Polls `CollectionService:GetTagged("Treadmill")` every `TreadmillConfig.TickInterval` (`1.0s`).
- Reads `pad:GetAttribute("Tier")` (defaults to `1`).
- Checks `workspace:GetPartBoundsInBox` in a `6`-stud tall volume directly above the pad, deduplicating players per tick.
- If `DataManager.GetPower(player) >= tierData.RequiredPower`, multiplies `PowerPerTick` by `BasePowerMultiplier` and `CoinsPerTick` by `BaseCoinMultiplier` using `math.floor` before awarding via `DataManager.AddPower` / `DataManager.AddCoins`.

### 3.3 `BossController.luau` (Data-Driven)
- **Spawning**: Iterates `CollectionService:GetTagged("BossSpawn")`. Reads `ZoneNumber` (or `Zone`) attribute (default `1`) and looks up `ZoneConfig[zone]`.
- **Procedural R6-Style Rig**: Constructs `Model` with `Humanoid`, `HumanoidRootPart`, `Head`, `Torso`, limbs, `BodyColor`, and `Scale`. Tags the model with `"Boss"` and sets `Zone`, `ZoneNumber`, and `IsInvisible` attributes.
- **Visibility & UI**:
  - If `zoneData.IsInvisible == true`, sets `Transparency = 1` on all `BasePart`s and **does not** attach an overhead `BillboardGui`.
  - Otherwise, attaches an overhead `BillboardGui` HP bar showing boss name and health.
- **AI State Machine**:
  - **Patrol**: Idles/wanders near spawn while no player is within `AggroRange`.
  - **Chase**: Moves toward nearest alive player within `AggroRange`.
  - **Melee**: Deals `BossDamage` when within `AttackRange` and `AttackCooldown` elapsed.
  - **Telegraphed AoE Slam**: Every `SlamCooldown`, spawns a growing red `Cylinder` warning ring (`SlamRadius`, `SlamTelegraphTime`), then deals `SlamDamage` to players inside `SlamRadius` upon impact.
- **Damage Attribution & Death**:
  - Exposes `BossController.RecordDamage(bossModel, player, amount)` to track per-player damage contributions.
  - On `Humanoid.Died`: awards `math.floor(rewardCoins * BaseCoinMultiplier)` via `DataManager.AddCoins` and calls `DataManager.UnlockZone(player, zone + 1)` for all damage contributors, then respawns after `RespawnTime`.

### 3.4 `WeaponService.luau`
- **Loadout**: Grants the player's saved `EquippedGunId` `Tool` (default `"StarterPistol"`, styled with `GunConfig[gunId].GunColor` and `GunId` attribute) on `CharacterAdded` (waiting for `DataLoaded` if needed) and when swapped via `GunShopService`.
- **State Tracking**: Tracks per-player `ammo`, `isReloading`, and `lastFireTime`. Syncs state via `Remotes.GunState:FireClient(player, gunId, ammo, maxAmmo, isReloading)`.
- **Fire Validation (`Remotes.GunFire`)**:
  1. Verify equipped tool matches `GunId`, `ammo > 0`, `not isReloading`, and `FireRate` cooldown elapsed.
  2. Verify `origin` is within a reasonable distance of the character's `Head` (anti-spoof).
  3. Perform server-side raycast/validation and check if `hitPart` belongs to a `"Boss"`-tagged `Model` with alive `Humanoid`.
  4. Compute damage via `CombatMath.calculateGunDamage(gunData.Damage, DataManager.GetPower(player), isHeadshot, gunData.HeadshotMultiplier, petDamageMult)` (sub-linear `Power` scaling `1 + max(0, Power)^0.45 * 0.12` and `petDamageMult` clamped to `1.0..15.0`).
  5. Apply `humanoid:TakeDamage(dmg)`, call `BossController.RecordDamage(bossModel, player, dmg)`, and notify shooter via `Remotes.HitConfirm:FireClient(player, dmg, isHeadshot, humanoid.Health <= 0)`.
  6. Broadcast `Remotes.GunVfx:FireAllClients(player, origin, endPos, isHeadshot, gunId)`.
- **Cleanup**: Clears per-player weapon state on `PlayerRemoving`.

### 3.5 `ZoneGateService.luau`
- Watches `CollectionService:GetTagged("ZoneGate")` and `GetInstanceAddedSignal("ZoneGate")`.
- Reads `ZoneNumber` attribute on each gate `BasePart` (defaults to `2`).
- On `Touched`: checks `DataManager.GetUnlockedZone(player) < requiredZone`. Unauthorized players are pushed back relative to the gate's `CFrame` and notified via `Remotes.ZoneNotice:FireClient(...)` with a `1.5s` per-player cooldown.
- Cleans up cooldown state on `PlayerRemoving`.

### 3.6 `EggService.luau`
- Watches `CollectionService:GetTagged("EggStation")` and `GetInstanceAddedSignal("EggStation")`.
- Reads `EggId` attribute (defaults to `"StarterEgg"`), attaches/updates a `ProximityPrompt` (`HoldDuration = 0.25`, `MaxActivationDistance = 10`), and also accepts `Remotes.HatchEgg.OnServerEvent`.
- Deducts `eggData.CostCoins` via `DataManager.SpendCoins` (firing `Remotes.ZoneNotice` if insufficient Coins), rolls weighted `EggConfig[eggId].Pool`, calls `DataManager.SetEquippedPet`, and fires `Remotes.EggHatched:FireClient(player, wonPet.PetName, wonPet.Rarity, wonPet.DamageMultiplier)`.

### 3.7 `RevealColumnService.luau`
- Watches `CollectionService:GetTagged("RevealColumn")` and `GetInstanceAddedSignal("RevealColumn")`.
- Attaches a `ProximityPrompt` to each Reveal Column.
- Supports `REVEAL_PRODUCT_ID == 0` (Studio free test mode) or live **123 Robux** Developer Product purchase via `MarketplaceService:PromptProductPurchase` + `MarketplaceService.ProcessReceipt`.
- Grants `DataManager.SetRevealPass(player, true)`, fires `Remotes.RevealBoss:FireClient(player, true)`, and fires `Remotes.ZoneNotice`.
- Syncs existing reveal pass holders on `PlayerAdded` (after `DataLoaded` / `HasRevealPass` attribute sync).

### 3.8 `GunShopService.luau`
- Watches `CollectionService:GetTagged("GunShop")` and `GetInstanceAddedSignal("GunShop")`, attaching a `ProximityPrompt` that opens the shop UI via `Remotes.OpenGunShop:FireClient(player)`.
- Handles `Remotes.BuyOrEquipGun.OnServerEvent(player, gunId)`:
  - Validates `GunConfig[gunId]`.
  - If already owned (`DataManager.HasGun`): equips `gunId` via `DataManager.SetEquippedGun` and refreshes the player's equipped `Tool` in `WeaponService`.
  - If not owned: verifies `DataManager.GetUnlockedZone(player) >= gunData.RequiredZone` and deducts `gunData.CostCoins` via `DataManager.SpendCoins`, unlocks + equips `gunId`, and refreshes the `Tool`.
- Syncs inventory state on `DataLoaded` and after purchases/equips via `Remotes.GunInventorySync:FireClient(player, ownedGuns, equippedGunId)` and player attributes (`EquippedGun`, `OwnedGunsCsv`).

### 3.9 `WorldBootstrapService.luau`
- Idempotent bootstrap (`hasBootstrapped` guard) running first in `Main.server.luau`, creating `Workspace.GeneratedWorld` (`StarterBase` and `Zones` `Zone_01_Backyard`..`Zone_21_The Unseen Realm`).
- Detects existing `StarterBaseFloor`, `Baseplate`, or downward raycast floor to set `groundTopY` (`1.0` if `StarterBaseFloor` is created, or detected top Y if existing floor is present).
- Per-category tag guards ensure existing Studio parts are never duplicated:
  - Creates `StarterSpawnLocation` if no `SpawnLocation` exists in `workspace`.
  - Creates 3 `Treadmill` pads (`Tier` `1..3`) when `#CollectionService:GetTagged("Treadmill") == 0`.
  - Creates 4 `EggStation` pedestals (`StarterEgg`, `LavaEgg`, `FrostEgg`, `CosmicEgg`) when `#CollectionService:GetTagged("EggStation") == 0`.
  - Creates `GunShopBooth` (`"GunShop"`) when `#CollectionService:GetTagged("GunShop") == 0`.
  - Creates `BaseUpgradePad` (`"BaseUpgradePad"`) when `#CollectionService:GetTagged("BaseUpgradePad") == 0`.
  - Creates Zones `1..21` (arena floors, side walls, Zone 21 back wall, `"ZoneGate"` `2..21`, `CanCollide = false` `"BossSpawn"` `1..21` with `ZoneNumber` and `Zone` attributes) when `#CollectionService:GetTagged("BossSpawn") == 0`, plus Zone 21 `"RevealColumn"` when `#CollectionService:GetTagged("RevealColumn") == 0`.

### 3.10 `BaseUpgradeService.luau`
- Waits up to `5s` (`DATA_WAIT_TIMEOUT`) for `player:GetAttribute("DataLoaded") == true` before binding `CharacterAdded` (for both `PlayerAdded` and pre-existing `Players:GetPlayers()`) and `BaseMaxHealthBonus` change signals.
- Sets `Humanoid.MaxHealth = 100 + BaseMaxHealthBonus` (full heal on spawn, proportional delta heal when upgraded while alive).
- Cleans up per-player connections and `setupStarted` tracking on `PlayerRemoving`.
- Binds `"BaseUpgradePad"` `ProximityPrompt`s (`ActionText = "Upgrade Base"`, `ObjectText = "Base Upgrade Pad"`, `HoldDuration = 0.25`) and `Remotes.RequestBaseUpgrade.OnServerEvent`.
- Validates `DataLoaded == true`, checks `BaseUpgradeConfig[currentLevel + 1]`, deducts `CostCoins` via `DataManager.SpendCoins`, calls `DataManager.SetBaseLevel` (refunding on failure), and notifies via `Remotes.ZoneNotice`.

### 3.11 `ZoneTeleporterService.luau`
- Handles `Remotes.TeleportToZone.OnServerEvent(player, rawZone)` for integer zones `0..21`.
- Enforces `DataLoaded == true`, `1.5s` per-player cooldown (`TELEPORT_COOLDOWN = 1.5`), and `DataManager.GetUnlockedZone(player) >= targetZone` for `targetZone >= 1`.
- Resolves Zone `0` via `SpawnLocation` (or fallback `"BaseUpgradePad"` / `"GunShop"` / `"Treadmill"` / `CFrame.new(0, 6, 0)`), and Zones `1..21` via `"ZoneGate"` or `"BossSpawn"` matching either `ZoneNumber` or `Zone` attributes.
- Clears `humanoid.Sit = false` and `root.AssemblyLinearVelocity = Vector3.zero` before moving `root.CFrame`; cleans up `lastTeleportTime[player.UserId]` on `PlayerRemoving`.

---

## 4. Client Controllers

### 4.1 `MovementController.client.luau`
- Uses `UserInputService`, `RunService.RenderStepped`, `TweenService`, and `LinearVelocity`.
- **Sprint (`LeftShift`)**: `WalkSpeed` `16 -> 26` (incorporating `PetSpeedMultiplier`), Camera FOV tween `70 -> 80`.
- **Slide (`C` / `LeftControl` while moving)**: Decaying forward velocity `46 -> 22` studs/s over `0.65s`, `Humanoid.CameraOffset = Vector3.new(0, -1.5, 0)` with subtle roll; jumping during slide preserves horizontal momentum (Slide-Jump).
- **Dash (`Q`)**: `2` charges, `1.8s` recharge per charge, `0.18s` `LinearVelocity` impulse at `68` studs/s along WASD input (or camera `LookVector` if stationary).
- **Attribute Sync**: Updates `DashCharges`, `MaxDashCharges` (`2`), `IsSprinting`, `IsSliding` on `LocalPlayer`.
- **Cleanup**: Disconnects character connections on `CharacterRemoving`.

### 4.2 `GunClient.client.luau`
- Hooks equipped `Tool`s with a `GunId` attribute.
- Supports both semi-auto and `Automatic` guns (`GunConfig[gunId].Automatic`), `FireRate`, `MagazineSize`, `SpreadDegrees`, and `R` / empty-mag reload (`Remotes.GunReload:FireServer()`).
- Casts local raycast from camera, renders local fading tracer `Part` + muzzle flash light, and invokes `Remotes.GunFire:FireServer(origin, direction, hitPart, hitPos)`.
- Listens to `Remotes.GunVfx` for other players' tracers, `Remotes.GunState` to sync `EquippedGunId`, `GunAmmo`, `GunMaxAmmo`, `GunReloading` attributes, and `Remotes.HitConfirm` to trigger hitmarker feedback.

### 4.3 `HudController.client.luau`
- Programmatically builds a `ScreenGui` in `PlayerGui`:
  - **Bottom-Left**: Dash charge pips (`Q [● ●]`) + Sprint/Slide state label from `LocalPlayer` attributes.
  - **Bottom-Right**: Equipped gun name, `Ammo / MaxAmmo`, and `RELOADING...` indicator from `LocalPlayer` attributes.
  - **Center**: Minimal crosshair + hitmarker flash on `Remotes.HitConfirm` (white for body, gold/red for headshot).

### 4.4 `Milestone3Client.client.luau`
- Builds `Milestone3Hud` (`NoticeBanner`) in `PlayerGui` to display `Remotes.ZoneNotice` and `Remotes.EggHatched` toast banners.
- Handles client-only Zone 21 Boss reveal: listens to `Remotes.RevealBoss`, `HasRevealPass` attribute changes, and `workspace.DescendantAdded`, locally applying `part.LocalTransparencyModifier = -1` to non-`HumanoidRootPart` `BasePart`s inside Zone 21 (`ZoneNumber == 21`) models.

### 4.5 `GunShopClient.client.luau`
- Builds the Gun Shop `ScreenGui` (`GunShopPanel`), sorted by `GunData.Order` (`1..5`), showing gun stats, `RequiredZone`, `CostCoins`, and `Buy` / `Equip` / `Equipped` state.
- Registers `"GunShop"` with `UiModalManager` so opening via `[G]`, toggle button, or `Remotes.OpenGunShop` closes any other open modal (`ZoneTeleportPanel`), and `Escape` / `CLOSE` invokes `UiModalManager.CloseAll()`.
- Synchronizes via `Remotes.GunInventorySync` and `OwnedGunsCsv` / `EquippedGun` / `DataLoaded` attributes, and sends `Remotes.BuyOrEquipGun:FireServer(gunId)`.

### 4.6 `WorldDecoratorClient.client.luau`
- Procedurally decorates `"Treadmill"`, `"EggStation"`, `"ZoneGate"`, `"RevealColumn"`, `"GunShop"`, and `"BaseUpgradePad"` tagged instances on the client with 3D plinths, animated belt stripes/floating orbs, neon trims, and stud-scaled `BillboardGui` signs (`UDim2.new(widthStuds or 7.2, 0, 2.3 | 1.65, 0)`, `MaxDistance = 85`, `AlwaysOnTop = false`, `LightInfluence = 0`, `TextScaled = true` with `UITextSizeConstraint(MaxTextSize = 26)` and `UIPadding`; widths `6.5` for `Treadmill` at `topY + 3.6`, `7.0` for `EggStation`, `8.0` for `ZoneGate`/`GunShop`/`BaseUpgradePad`, `9.0` for `RevealColumn`).
- `"EggStation"` decoration requires `Shared/Config/EggConfig` to display live `eggData.DisplayName` and `CostCoins`, applies egg-specific neon accent colors (`StarterEgg` mint, `LavaEgg` orange, `FrostEgg` ice blue, `CosmicEgg` purple), and rebuilds visuals on `EggId` attribute changes.
- `"BaseUpgradePad"` decoration builds neon cyan/mint perimeter trims, an inner ring, corner posts/caps, and a `"BASE UPGRADE"` billboard.
- All decor parts are built with `Anchored = true`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, and `CastShadow = false`.

### 4.7 `PetFollowerClient.client.luau`
- Listens to `LocalPlayer:GetAttributeChangedSignal("EquippedPetName")`, `CharacterAdded`, `CharacterRemoving`, and `PlayerRemoving` (plus existing players).
- Spawns a procedural 3D pet model using `PET_COLORS` across all 4 egg tiers (`Backyard Pup`, `Forest Fox`, `Wild Wolf`, `Alpha Bear`, `Ember Imp`, `Magma Hound`, `Sky Seraph`, `Ancient Kong`, `Abyssal Squid`, `Yeti Cub`, `Crystal Golem`, `Frost Monarch`, `Cyber Drone`, `Void Wyvern`, `Chrono Phoenix`, `Unseen Oracle`, plus legacy `Frost Cub` / `Shadow Stalker`) and smoothly lerps/bobs it beside the character each `RenderStepped`.

### 4.8 `Phase5Client.client.luau`
- Builds `Phase5Hud` (`ResetOnSpawn = false`, `IgnoreGuiInset = true`) in `PlayerGui`:
  - **`ProgressionCard`** at `UDim2.new(0, 16, 0, 62)` (`260x96`, below the Roblox CoreGui topbar): displays `Base Lv.<n> — <Title>`, `Power <x> | Coins <x> | +<hp> HP`, equipped pet (`"None"` when empty/nil) + `PetDamageMultiplier`, next tier cost (`"Next: %d Coins"`, `"Need +" .. (cost - coins) .. " Coins"` when unaffordable, or `"MAX LEVEL"`), and an `Upgrade Base` button (`Active`/`AutoButtonColor` bound to `canAfford`, click-guarded on `Active`) invoking `Remotes.RequestBaseUpgrade:FireServer()`.
  - **`ZONES [T]` toggle button** at `UDim2.new(0, 164, 1, -96)` (`120x32`, positioned right next to `GUN SHOP [G]` at `(0, 24, 1, -96)` width `130` for zero overlap): toggles `ZoneTeleportPanel` (`440x400`) via `UiModalManager.Toggle("ZoneTeleport")` (`[T]` keybind ignoring `gameProcessed` or button click, refreshing unlocked rows on open), listing `Zone 0 — Starter Base` through `Zone 21 — The Unseen Realm` and firing `Remotes.TeleportToZone:FireServer(zoneNumber)`.

### 4.9 `UiModalManager.luau`
- Client `ModuleScript` coordinating exclusive modal visibility (`Register(name, panel)`, `Open(name)`, `Toggle(name): boolean`, `CloseAll()`, `IsOpen(name): boolean`).
- Ensures `"GunShop"` (`[G]`) and `"ZoneTeleport"` (`[T]`) automatically close each other when opened, and binds `UserInputService.InputBegan` (`Enum.KeyCode.Escape`, ignoring `gameProcessed`) to `CloseAll()`.

---

## 5. Level 21 Client-Only Transparency Rule

> **Architectural Invariant**: Never set `Transparency = 0` on the Level 21 Boss (`The Invisible Beast`) from the server.

1. **Server**: `BossController` spawns Zone 21 with `IsInvisible = true` (`Transparency = 1` on all `BasePart`s, no server `BillboardGui`).
2. **Purchase**: When a player buys the **123 Robux Reveal Column** (`RevealColumnService` via `MarketplaceService.ProcessReceipt`), the server records `HasRevealPass = true` for that `UserId` and fires `Remotes.RevealBoss:FireClient(player, true)` to **that player only**.
3. **Client**: Only the purchasing client (`Milestone3Client`) watches `workspace.DescendantAdded` and existing `Workspace` models where `ZoneNumber == 21` to locally override `part.LocalTransparencyModifier = -1` (excluding `HumanoidRootPart`). Other players in the same server continue to see nothing.
