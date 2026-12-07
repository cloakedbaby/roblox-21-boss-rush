# 03 — Data & Config Schema: Run for Mist

All configuration modules live under `src/shared/Config/` (`ReplicatedStorage.Shared.Config`) and use `--!strict`.

---

## 1. `ZoneConfig.luau` (`ZoneData`)

Keyed by `[zoneNumber: number]` (`1..21`):

```luau
export type ZoneData = {
	Name: string,
	BossName: string,
	BossHP: number,
	BossDamage: number,
	BossSpeed: number,
	RewardCoins: number,
	IsInvisible: boolean,
	RevealCostRobux: number?,
	AggroRange: number?,
	AttackRange: number?,
	AttackCooldown: number?,
	SlamCooldown: number?,
	SlamRadius: number?,
	SlamDamage: number?,
	SlamTelegraphTime: number?,
	RespawnTime: number?,
	BodyColor: Color3?,
	Scale: number?,
}
```

### Reference Entries
- **`[1]` (Backyard)**: `BossName = "Starter Boss"`, `BossHP = 120`, `BossDamage = 10`, `BossSpeed = 14`, `RewardCoins = 50`, `IsInvisible = false`, `AggroRange = 65`, `AttackRange = 6`, `AttackCooldown = 1.4`, `SlamCooldown = 6.0`, `SlamRadius = 14`, `SlamDamage = 35`, `SlamTelegraphTime = 0.85`, `RespawnTime = 8`, `BodyColor = Color3.fromRGB(190, 75, 75)`, `Scale = 1.4`.
- **`[2]` (Wildlife)**: `BossName = "Wild Beast"`, `BossHP = 280`, `BossDamage = 16`, `BossSpeed = 16`, `RewardCoins = 120`, `IsInvisible = false`, `Scale = 1.5`.
- **`[3]` (Lava Core)**: `BossName = "Demon"`, `BossHP = 600`, `BossDamage = 24`, `BossSpeed = 17`, `RewardCoins = 260`, `IsInvisible = false`, `Scale = 1.6`.
- **`[4]` (Heavenly Heights)**: `BossName = "Angel"`, `BossHP = 1100`, `BossDamage = 32`, `BossSpeed = 19`, `RewardCoins = 500`, `IsInvisible = false`, `Scale = 1.65`.
- **`[5]` (Beast Ancient)**: `BossName = "Massive King Kong"`, `BossHP = 1800`, `BossDamage = 40`, `BossSpeed = 16`, `RewardCoins = 850`, `IsInvisible = false`, `Scale = 2.0`.
- **`[6]` (Abyssal Depths)**: `BossName = "Kraken"`, `BossHP = 2400`, `BossDamage = 45`, `BossSpeed = 18`, `RewardCoins = 1100`, `IsInvisible = false`, `Scale = 1.85`.
- **`[7]` (Frostbite)**: `BossName = "Ice Bigfoot"`, `BossHP = 3200`, `BossDamage = 52`, `BossSpeed = 19`, `RewardCoins = 1500`, `IsInvisible = false`, `Scale = 1.9`.
- **`[8]`–`[14]` (`Sandstorm Canyon` through `Sky Pirate Armada`)**: Mid-game progression scaling `BossHP` (`4500`–`19500`), `BossDamage`, `BossSpeed`, and `RewardCoins` (`IsInvisible = false`).
- **`[15]`–`[20]` (Rebalanced Endgame Zones)**: `[15]` Shadow Dojo (`BossHP = 28000`), `[16]` Lunar Base (`BossHP = 38000`), `[17]` Solar Flare (`BossHP = 52000`), `[18]` Gravity Rift (`BossHP = 72000`), `[19]` Chrono Citadel (`BossHP = 98000`), `[20]` Galaxy Core (`BossHP = 130000`).
- **`[21]` (The Unseen Realm)**: `BossName = "The Invisible Beast"`, `BossHP = 220000`, `BossDamage = 120`, `BossSpeed = 24`, `RewardCoins = 25000`, `IsInvisible = true`, `RevealCostRobux = 123`, `Scale = 2.2`.

*(AI fields omitted on a zone entry fall back to `BossController` defaults.)*

---

## 2. `GunConfig.luau` (`GunData`)

Keyed by `[gunId: string]`:

```luau
export type GunData = {
	Id: string,
	Name: string,
	Order: number,
	Damage: number,
	HeadshotMultiplier: number,
	FireRate: number,
	Range: number,
	MagazineSize: number,
	ReloadTime: number,
	SpreadDegrees: number,
	Automatic: boolean,
	CostCoins: number,
	RequiredZone: number,
	TracerColor: Color3,
	GunColor: Color3,
}
```

### 5-Tier Weapon Roster
1. **`StarterPistol`** (`Order = 1`, `Name = "Backyard Blaster"`): `Damage = 15`, `HeadshotMultiplier = 1.5`, `FireRate = 0.22`, `Range = 250`, `MagazineSize = 12`, `ReloadTime = 1.2`, `SpreadDegrees = 1.2`, `Automatic = false`, `CostCoins = 0`, `RequiredZone = 1`, `TracerColor = Color3.fromRGB(255, 220, 90)`.
2. **`JungleSMG`** (`Order = 2`): `Automatic = true`, Tier 2 rapid-fire SMG with distinct `GunColor` and `TracerColor`.
3. **`MagmaCarbine`** (`Order = 3`): `Automatic = true`, Tier 3 mid-game carbine with distinct `GunColor` and `TracerColor`.
4. **`FrostRailgun`** (`Order = 4`): Tier 4 high-damage precision railgun with distinct `GunColor` and `TracerColor`.
5. **`CosmicNova`** (`Order = 5`): Tier 5 endgame weapon with distinct `GunColor` and `TracerColor`.

---

## 3. `EggConfig.luau` (`PetReward`, `EggData`)

Keyed by `[eggId: string]`:

```luau
export type PetReward = {
	PetName: string,
	Rarity: string,
	Weight: number,
	DamageMultiplier: number,
	SpeedMultiplier: number,
}

export type EggData = {
	DisplayName: string,
	CostCoins: number,
	Pool: { PetReward },
}
```

### 4-Tier Egg Roster
- **`StarterEgg`** (`DisplayName = "Backyard Egg"`, `CostCoins = 100`)
  - `Backyard Pup` (`Rarity = "Common"`, `Weight = 60`, `DamageMultiplier = 1.15`, `SpeedMultiplier = 1.05`)
  - `Forest Fox` (`Rarity = "Rare"`, `Weight = 30`, `DamageMultiplier = 1.35`, `SpeedMultiplier = 1.10`)
  - `Wild Wolf` (`Rarity = "Epic"`, `Weight = 9`, `DamageMultiplier = 1.75`, `SpeedMultiplier = 1.15`)
  - `Alpha Bear` (`Rarity = "Mythic"`, `Weight = 1`, `DamageMultiplier = 2.50`, `SpeedMultiplier = 1.25`)
- **`LavaEgg`** (`DisplayName = "Lava Egg"`, `CostCoins = 800`)
  - `Ember Imp` (`Rarity = "Common"`, `Weight = 60`, `DamageMultiplier = 2.00`, `SpeedMultiplier = 1.10`)
  - `Magma Hound` (`Rarity = "Rare"`, `Weight = 30`, `DamageMultiplier = 2.60`, `SpeedMultiplier = 1.15`)
  - `Sky Seraph` (`Rarity = "Epic"`, `Weight = 9`, `DamageMultiplier = 3.40`, `SpeedMultiplier = 1.22`)
  - `Ancient Kong` (`Rarity = "Mythic"`, `Weight = 1`, `DamageMultiplier = 4.75`, `SpeedMultiplier = 1.30`)
- **`FrostEgg`** (`DisplayName = "Frost Egg"`, `CostCoins = 3500`)
  - `Abyssal Squid` (`Rarity = "Common"`, `Weight = 60`, `DamageMultiplier = 3.50`, `SpeedMultiplier = 1.15`)
  - `Yeti Cub` (`Rarity = "Rare"`, `Weight = 30`, `DamageMultiplier = 4.50`, `SpeedMultiplier = 1.20`)
  - `Crystal Golem` (`Rarity = "Epic"`, `Weight = 9`, `DamageMultiplier = 6.00`, `SpeedMultiplier = 1.28`)
  - `Frost Monarch` (`Rarity = "Mythic"`, `Weight = 1`, `DamageMultiplier = 8.50`, `SpeedMultiplier = 1.35`)
- **`CosmicEgg`** (`DisplayName = "Cosmic Egg"`, `CostCoins = 14000`)
  - `Cyber Drone` (`Rarity = "Common"`, `Weight = 60`, `DamageMultiplier = 6.50`, `SpeedMultiplier = 1.22`)
  - `Void Wyvern` (`Rarity = "Rare"`, `Weight = 30`, `DamageMultiplier = 8.50`, `SpeedMultiplier = 1.28`)
  - `Chrono Phoenix` (`Rarity = "Epic"`, `Weight = 9`, `DamageMultiplier = 11.50`, `SpeedMultiplier = 1.35`)
  - `Unseen Oracle` (`Rarity = "Mythic"`, `Weight = 1`, `DamageMultiplier = 16.00`, `SpeedMultiplier = 1.45`)

*(Note: `CombatMath.calculateGunDamage` clamps `petDamageMult` to `[1.0, 15.0]` and applies sub-linear Power scaling `1 + max(0, power)^0.45 * 0.12` via `CombatMath.getPowerMultiplier`.)*

---

## 4. `TreadmillConfig.luau` (`TreadmillTier`)

```luau
export type TreadmillTier = {
	PowerPerTick: number,
	CoinsPerTick: number,
	RequiredPower: number,
}
```

Top-level fields:
- `TagName: string` = `"Treadmill"`
- `TickInterval: number` = `1.0`
- `Tiers: { [number]: TreadmillTier }`:
  - `[1]`: `{ PowerPerTick = 5, CoinsPerTick = 2, RequiredPower = 0 }`
  - `[2]`: `{ PowerPerTick = 15, CoinsPerTick = 6, RequiredPower = 100 }`
  - `[3]`: `{ PowerPerTick = 30, CoinsPerTick = 12, RequiredPower = 500 }`

---

## 5. `BaseUpgradeConfig.luau` (`BaseUpgradeTier`)

Keyed by `[level: number]` (`1..5`):

```luau
export type BaseUpgradeTier = {
	Level: number,
	Title: string,
	CostCoins: number,
	PowerMultiplier: number,
	CoinMultiplier: number,
	MaxHealthBonus: number,
}
```

### 5-Tier Base Progression
- **`[1]`**: `Title = "Campfire Starter Base"`, `CostCoins = 0`, `PowerMultiplier = 1.0`, `CoinMultiplier = 1.0`, `MaxHealthBonus = 0`
- **`[2]`**: `Title = "Reinforced Timber Base"`, `CostCoins = 250`, `PowerMultiplier = 1.35`, `CoinMultiplier = 1.25`, `MaxHealthBonus = 25`
- **`[3]`**: `Title = "Iron Bastion Base"`, `CostCoins = 1200`, `PowerMultiplier = 1.85`, `CoinMultiplier = 1.60`, `MaxHealthBonus = 60`
- **`[4]`**: `Title = "Frost Citadel Base"`, `CostCoins = 4500`, `PowerMultiplier = 2.60`, `CoinMultiplier = 2.15`, `MaxHealthBonus = 110`
- **`[5]`**: `Title = "Mythic Astral Fortress"`, `CostCoins = 15000`, `PowerMultiplier = 4.00`, `CoinMultiplier = 3.00`, `MaxHealthBonus = 200`

---

## 6. Persistence Schema (`DataManager.luau`)

DataStore Name: `"PlayerData_v1"`, Key: `"Player_" .. tostring(player.UserId)`

```luau
export type EquippedPetData = {
	PetName: string,
	Rarity: string,
	DamageMultiplier: number,
	SpeedMultiplier: number,
}

export type PlayerSaveData = {
	Coins: number,
	Power: number,
	UnlockedZone: number,
	BaseLevel: number,
	HasRevealPass: boolean,
	EquippedPet: EquippedPetData?,
	OwnedGuns: { string },
	EquippedGunId: string,
}
```

- **Defaults**: `Coins = 0`, `Power = 0`, `UnlockedZone = 1`, `BaseLevel = 1`, `HasRevealPass = false`, `EquippedPet = nil`, `OwnedGuns = { "StarterPistol" }`, `EquippedGunId = "StarterPistol"`.
- **Validation**: `BaseLevel` is validated on load as a finite integer `>= 1` present in `BaseUpgradeConfig` (defaulting to `1` otherwise).
- **Mirrored `leaderstats`**: `IntValue` children `Coins`, `Power`, `UnlockedZone` under `player.leaderstats`.
- **Synced Player Attributes**: `BaseLevel` (`number`), `BasePowerMultiplier` (`number`), `BaseCoinMultiplier` (`number`), `BaseMaxHealthBonus` (`number`), `HasRevealPass` (`boolean`), `PetDamageMultiplier` (`number`), `PetSpeedMultiplier` (`number`), `EquippedPetName` (`string`), `EquippedGun` (`string`), `OwnedGunsCsv` (`string`), `DataLoaded` (`boolean`).
