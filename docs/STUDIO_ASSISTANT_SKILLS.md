# Roblox Studio Assistant Custom Skill

> [!WARNING]
> Roblox Studio's built-in Assistant runs inside Studio without disk access to `src/**`, `selene`, or `luau-lsp`, and can silently drift from `AGENTS.md`. Use it only for Studio-side inspection, tags/attributes, and layout—never as a source of truth over the Rojo repo.

## Copy-Paste into `Assistant Settings > Skills`

~~~markdown
# RUN TO MYTH Studio Rules

1. NEVER create, edit, or delete scripts under `ReplicatedStorage.Shared`, `ServerScriptService.Server`, or `StarterPlayer.StarterPlayerScripts.Client`—those are Rojo-synced from `src/**` on disk.
2. Server Authority: `Coins`, `Power`, `UnlockedZone`, `BaseLevel`, `CombatMath` damage, DataStore saves, and Robux receipts are server-authoritative. Clients never mutate `leaderstats` or boss HP.
3. Level 21 (`IsInvisible = true`): Zone 21 boss spawns on server with `Transparency = 1` on all `BasePart`s and no overhead HP `BillboardGui`. Reveal Column purchases must NEVER change server `Transparency`; reveal only on the purchasing client.
4. `CollectionService` Tags & Attributes:
   - `"Treadmill"` (`BasePart`): `Tier: number`
   - `"BossSpawn"` (`BasePart`): `ZoneNumber: number` (1..21)
   - `"Boss"` (`Model`, runtime): `Zone: number`, `ZoneNumber: number`, `IsInvisible: boolean`
   - `"ZoneGate"` (`BasePart`): `ZoneNumber: number`
   - `"EggStation"` (`BasePart`/`Model`): `EggId: string` (`StarterEgg`, `LavaEgg`, `FrostEgg`, `CosmicEgg`)
   - `"RevealColumn"`, `"GunShop"`, `"BaseUpgradePad"` (`BasePart`/`Model`)
5. All Luau scripts require `--!strict`. Limit Studio Assistant work to workspace instances, UI, tags, and attributes.
~~~
