# AGENTS.md — Run for Mist (`roblox-21-boss-rush`)

This repository contains the Luau source and documentation for **Run for Mist**, a Roblox 21-zone boss-rush game built with Rojo.

## 1. Project Structure & Rojo Mapping

Defined in `default.project.json`:

| Local Path | Roblox DataModel Location | Purpose |
|---|---|---|
| `src/shared/` | `ReplicatedStorage.Shared` | `--!strict` configs, `Remotes`, `CombatMath` |
| `src/server/` | `ServerScriptService.Server` | Authoritative services (`ModuleScript`s) + `Main.server.luau` |
| `src/client/` | `StarterPlayer.StarterPlayerScripts.Client` | Local movement, gunplay, and HUD `.client.luau` scripts |
| `docs/` | *(Not synced)* | GDD, TDD, Data Schema, and Vertical Slice milestones |

## 2. Core Engineering Rules

1. **Strict Type Checking**: Every `.luau` file MUST begin with `--!strict`.
2. **Server Entry & Module Pattern**:
   - `src/server/` contains `ModuleScript`s (`WorldBootstrapService.luau`, `DataManager.luau`, `BasePlotService.luau`, `TreadmillService.luau`, `BossController.luau`, `GuardMobService.luau`, `EggCarryService.luau`, `WeaponService.luau`, `RevealColumnService.luau`, `GunShopService.luau`, `BaseUpgradeService.luau`, `ZoneTeleporterService.luau`) exposing a `.Init()` function. *(Note: `ZoneGateService` and `EggService` are retired.)*
   - `src/server/Main.server.luau` is the **only** server `Script` and initializes all 12 services in dependency order:
     1. `WorldBootstrapService.Init()`
     2. `DataManager.Init()`
     3. `BasePlotService.Init()`
     4. `TreadmillService.Init()`
     5. `BossController.Init()`
     6. `GuardMobService.Init()`
     7. `EggCarryService.Init()`
     8. `WeaponService.Init()`
     9. `RevealColumnService.Init()`
     10. `GunShopService.Init()`
     11. `BaseUpgradeService.Init()`
     12. `ZoneTeleporterService.Init()`
3. **Server Authority**:
   - All currency (`Coins`), training (`Speed`), `BestZone` progression, `BaseLevel` upgrades (`1..3`: Lv.1 = 5 animals, Lv.2 = 15 animals, Lv.3 = Unlimited + Vault) and max-health scaling, zone teleportation validation, damage calculation (`CombatMath`), boss HP/rewards, and Robux receipt validation run on the server.
   - Client scripts never mutate `leaderstats` or boss health directly.
4. **Data-Driven Design**:
   - Bosses, guns, eggs, treadmills, and base upgrades are configured in `src/shared/Config/` (`ZoneConfig.luau`, `GunConfig.luau`, `EggConfig.luau`, `TreadmillConfig.luau`, `BaseUpgradeConfig.luau`).
   - Adding Zones 8–20 must require only `ZoneConfig` entries and Studio `BossSpawn` parts—no `BossController` rewrites.
5. **Cleanup & Memory Safety**:
   - Disconnect per-character and per-player connections on `CharacterRemoving` / `PlayerRemoving`.
   - Clean up per-player server state tables (ammo, reload flags, cooldowns, session data) on `PlayerRemoving`.

## 3. Workspace Tags & Attributes (Roblox Studio)

*(When a tag has 0 instances in Studio at startup, `WorldBootstrapService` procedurally generates fallback parts under `Workspace.GeneratedWorld`.)*

| `CollectionService` Tag | Target Instance | Attributes | Handled By |
|---|---|---|---|
| `"Treadmill"` | `BasePart` | `PlotIndex: number` | `TreadmillService`, `BasePlotService`, `WorldDecoratorClient` |
| `"TreadmillUpgradeSign"` | `BasePart` / `Model` | `PlotIndex: number` | `TreadmillService`, `BasePlotService`, `WorldDecoratorClient` |
| `"BaseUpgradePad"` | `BasePart` / `Model` | `PlotIndex: number` | `BaseUpgradeService`, `BasePlotService`, `WorldDecoratorClient` |
| `"CashCollectPad"` | `BasePart` / `Model` | `PlotIndex: number` | `BasePlotService`, `WorldDecoratorClient` |
| `"EggIncubatorPad"` | `BasePart` / `Model` | `PlotIndex: number`, `EggSlot: number` | `EggCarryService`, `BasePlotService`, `WorldDecoratorClient` |
| `"AnimalPedestal"` | `BasePart` / `Model` | `PlotIndex: number`, `PedestalSlot: number` | `BasePlotService`, `WorldDecoratorClient` |
| `"BaseFence"` | `BasePart` / `Model` | `PlotIndex: number` | `BasePlotService`, `WorldDecoratorClient` |
| `"SpeedSign"` | `BasePart` / `Model` | `ZoneNumber: number` | `ZoneTeleporterService`, `WorldDecoratorClient` |
| `"BossSpawn"` | `BasePart` | `ZoneNumber: number` (1..21, default `1`) | `BossController`, `GuardMobService`, `ZoneTeleporterService` |
| `"Boss"` | `Model` *(runtime)* | `Zone: number`, `ZoneNumber: number`, `IsInvisible: boolean`, `BossName: string`, `HeadTopOffset: number` | `BossController`, `WeaponService`, `Milestone3Client` |
| `"RevealColumn"` | `BasePart` / `Model` | — | `RevealColumnService`, `WorldDecoratorClient` |
| `"GunShop"` | `BasePart` / `Model` | — | `GunShopService`, `WorldDecoratorClient` |

## 4. Network & Attribute Contracts

### `ReplicatedStorage.Remotes` (Managed by `src/shared/Remotes.luau`)
- `GunFire` (`RemoteEvent`, `Client -> Server`): `(origin: Vector3, direction: Vector3, hitPart: BasePart?, hitPosition: Vector3?)`
- `GunReload` (`RemoteEvent`, `Client -> Server`): `()`
- `GunVfx` (`UnreliableRemoteEvent`, `Server -> AllClients`): `(shooter: Player, origin: Vector3, endPos: Vector3, isHeadshot: boolean, gunId: string)`
- `HitConfirm` (`RemoteEvent`, `Server -> Client`): `(damage: number, isHeadshot: boolean, killed: boolean)`
- `GunState` (`RemoteEvent`, `Server -> Client`): `(gunId: string, ammo: number, maxAmmo: number, isReloading: boolean)`
- `UpgradeTreadmill` (`RemoteEvent`, `Client -> Server`): `()`
- `CollectBaseCash` (`RemoteEvent`, `Client -> Server`): `()`
- `EggRouletteStart` (`RemoteEvent`, `Server -> Client`): `(eggId: string, rarity: string, animalData: table, pool: { table })`
- `EggRouletteSkip` (`RemoteEvent`, `Client -> Server`): `()`
- `EggCarryState` (`RemoteEvent`, `Server -> Client`): `(carrying: boolean, zoneNumber: number?, eggRarity: string?)`
- `EggHatched` (`RemoteEvent`, `Server -> Client`): `(animalName: string, rarity: string, damageMultiplier: number)`
- `PlotAnimalsSync` (`RemoteEvent`, `Server -> Client`): `(plotIndex: number, animals: { table })`
- `BossCreditSync` (`RemoteEvent`, `Server -> Client`): `(zoneNumber: number, credited: boolean)`
- `GuardDangerCue` (`RemoteEvent`, `Server -> Client`): `(active: boolean, zoneNumber: number?)`
- `RevealBoss` (`RemoteEvent`, `Server -> Client`): `(revealed: boolean)`
- `BossSlamVfx` (`RemoteEvent`, `Server -> Client`): `(groundPos: Vector3, slamRadius: number, telegraphTime: number, startDiameter: number)` *(Zone 21 revealed players only)*
- `ZoneNotice` (`RemoteEvent`, `Server -> Client`): `(message: string)`
- `BuyOrEquipGun` (`RemoteEvent`, `Client -> Server`): `(gunId: string)`
- `GunInventorySync` (`RemoteEvent`, `Server -> Client`): `(ownedGuns: { string }, equippedGunId: string)`
- `OpenGunShop` (`RemoteEvent`, `Server -> Client`): `()`
- `RequestBaseUpgrade` (`RemoteEvent`, `Client -> Server`): `()`
- `TeleportToZone` (`RemoteEvent`, `Client -> Server`): `(zoneNumber: number)`

### Player Attributes (HUD, Shop & State Sync)
- Movement (`MovementController`): `DashCharges` (`number`), `MaxDashCharges` (`number`), `IsSprinting` (`boolean`), `IsSliding` (`boolean`)
- Weapon (`GunClient`): `EquippedGunId` (`string`), `GunAmmo` (`number`), `GunMaxAmmo` (`number`), `GunReloading` (`boolean`)
- Progression/Plot/Shop (`DataManager` & Plot Services): `Speed` (`number`), `TreadmillLevel` (`number`), `BaseLevel` (`number`), `BaseCoinMultiplier` (`number`), `BaseMaxHealthBonus` (`number`), `BestAnimalDamageMult` (`number`), `TotalAnimals` (`number`), `TotalIncomePerSec` (`number`), `StoredEggCount` (`number`), `PlotIndex` (`number`), `CarryingEgg` (`boolean`), `HasRevealPass` (`boolean`), `EquippedGun` (`string`), `OwnedGunsCsv` (`string`), `DataLoaded` (`boolean`)

## 5. Level 21 Special Rule (Client-Only Transparency)

For Zone 21 (**The Unseen Realm** / **The Invisible Beast**, `IsInvisible = true`):
- The server spawns the boss with `Transparency = 1` on all `BasePart`s and **omits** the server-replicated overhead `BillboardGui` HP bar.
- Purchasing the **123 Robux Reveal Column** must **never** change `Transparency` on the server (which would reveal the boss to all players).
- Instead, the server validates the purchase and notifies only the purchasing client, which applies local `Transparency` overrides and local UI visibility exclusively on that client.

## 6. Local Roblox Studio Browser Stream (Antigravity Integration)

### Purpose
Allows the user to view the native local Windows `RobloxStudioBeta.exe` window inside Antigravity's browser pane (`http://127.0.0.1:8765/`) alongside code/chat, and allows Antigravity agents to inspect the live Studio viewport, Explorer, and Toolbox state directly via the `browser` subagent without manual screenshots.

### Streamer Location & Files
Persisted outside the Rojo source tree at `C:\Users\cloak\.gemini\antigravity\brain\f3c1abc4-f41a-4a28-83e0-c83ae00432ba\scratch\studio-stream\`:
- `server.py`: Win32 `ctypes` window finder + `Windows.Graphics.Capture` (`windows-capture==2.0.1`) -> `cv2.imencode` JPEG over `aiohttp` WebSocket (`/ws`), HTTP UI (`/`), and JSON status (`/status`).
- `index.html`: Browser viewer rendering frames onto `<canvas id="view">` with `#statusText`, `#winTitle`, `#resText`, `#fpsText`, `Focus Studio`, and off-by-default `Click Forward (Focuses Studio)`.
- `start_stream.bat`: Launches `.venv\Scripts\python.exe server.py --port 8765`.
- `.venv\`: Isolated `uv` Python 3.11 environment (`windows-capture`, `aiohttp`, `pillow`, `opencv-python`, `numpy`).

### Startup & Usage Workflow
1. **User starts the streamer on the interactive Windows desktop (`WinSta0\Default`)**:
   - Run `start_stream.bat`, or in PowerShell:
     ```powershell
     & "C:\Users\cloak\.gemini\antigravity\brain\f3c1abc4-f41a-4a28-83e0-c83ae00432ba\scratch\studio-stream\.venv\Scripts\python.exe" "C:\Users\cloak\.gemini\antigravity\brain\f3c1abc4-f41a-4a28-83e0-c83ae00432ba\scratch\studio-stream\server.py" --port 8765
     ```
   - Optional tuning flags: `--fps 30` (raise e.g. to `60` if needed), `--max-width 1600` (`0` or `1920` for higher res), `--quality 78` (`1..100`), `--host 127.0.0.1`, `--target-title <substr>`.
   - **Window visibility rule**: Keep `RobloxStudioBeta.exe` **unminimized** (`IsIconic == False`). It may sit completely behind Antigravity on a single monitor; DWM `Windows.Graphics.Capture` still captures it cleanly without overlap.
2. **User views in Antigravity**:
   - Open `http://127.0.0.1:8765/` in Antigravity's browser/sidebar pane.
3. **Agent inspects the live Studio view**:
   - Delegate to the `browser` subagent (`Model: "flash"`) to open `http://127.0.0.1:8765/` and read `#statusText`, `#winTitle`, `#resText`, `#fpsText`, and inspect the rendered `<canvas id="view">` screenshot.

### Critical Operational Constraints (For Agents)
- **Sandbox Desktop Boundary**: Agent `run_command` executes in an isolated Win32 desktop (`WinSta0\exebox-...`), which cannot see `RobloxStudioBeta.exe` on `WinSta0\Default` and fails WGC calls with `0x80070057`. **Never** attempt to launch `server.py` from `run_command` to capture the user's desktop, and **never** bypass desktop isolation; ask the user to run `start_stream.bat` if the `browser` subagent reports `http://127.0.0.1:8765/` is unreachable.
- **Event-Driven FPS**: `Windows.Graphics.Capture` pushes frames only when Studio pixels/cursor update, so `#fpsText` reads lower or `0` when Studio is idle/static.
- **Input Limits**: Default mode is view-only. Enabling `Click Forward (Focuses Studio)` supports single left-clicks only and steals foreground focus/cursor to Studio. Full 3D viewport camera orbit/drag and keyboard input inside the browser are not implemented here (use native Studio or `agent-desktop` MCP for direct UI interaction on `WinSta0\Default`).

## 7. Dev Harness: Skills, MCP & Static Verification

### Rojo vs. StudioMCP Ownership & Precedence
- **Code (`src/**`)**: Owned strictly by filesystem + Rojo (`rojo serve` + Studio `Connect`). **Never** create, edit, or delete scripts under `ReplicatedStorage.Shared`, `ServerScriptService.Server`, or `StarterPlayerScripts.Client` via `StudioMCP` or Studio Assistant.
- **Studio (`roblox_studio` / `StudioMCP`)**: Owns Workspace instances/tags, playtests, and console logs (requires a loaded place + Studio `Assistant -> ... -> Manage MCP Servers -> Enable Studio as MCP server`; watch behind Antigravity for `MCP Permissions` popups). Save a local `.rbxl` checkpoint (`File -> Save to File As...`) or confirm with the user before destructive Workspace mutations or persistent `run_code`.
- **Visual Fallback**: Fail fast (`>10s` or disconnected) to Section 6 (`http://127.0.0.1:8765/` + `agent-desktop`) for viewport/UI inspection or visual verification.

### Project Skills (`.agents/skills/`) & DevForum MCP
- **Skills (`<= 2` per task)**: Audited Roblox `SKILL.md` packs live in `.agents/skills/` (Studio Assistant snippet in `docs/STUDIO_ASSISTANT_SKILLS.md`). `AGENTS.md` overrides conflicting third-party advice (no Wally/pesde, no live Studio script edits, no TestEZ/React-lua rewrites).
- **DevForum (`roblox_devforum`)**: Targeted API/bug queries only; never send proprietary code, tokens, or secrets; summarize answers rather than paging full threads (degrade gracefully on 429/offline).

### Verification Gate (`rokit.toml`; shims in `%USERPROFILE%\.rokit\bin`)
Run after `.luau` changes (`rojo sourcemap` first whenever files are added/renamed; never weaken `--!strict`):
1. `rojo sourcemap default.project.json --output sourcemap.json`
2. `stylua --check <changed_files>` *(full `src` baseline: 11 pre-existing diffs)*
3. `selene src` *(baseline: 0 errors, 12 warnings)*
4. `luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --definitions=@roblox=.luau-types/globalTypes.None.d.luau src` *(gate: 0 new diagnostics beyond 61 baseline `TypeError`s; `lune` deferred)*

## 8. Visual & Map Design Standards (Reference-Driven)
- **Trend & Reference Gate**: Before building or restyling maps, lighting, models, or UI, check current patterns via `roblox_devforum` (`search_devforum`, `search_creator_docs`) and vetted GitHub Luau/Rojo references alongside `.agents/skills/roblox-world-building` or `roblox-ui` (`<= 2` skills/task). Extract proven numeric parameters and current APIs; never blindly copy unverified third-party scripts or restricted asset IDs.
- **Mecha Boss Taste Reference**: Before 2D/3D mecha boss art or palette work, read `taste/retro-super-robot/index.html` and `taste/retro-super-robot/MECHA_PROMPT_SPEC.md`.
- **Art Direction (`High-Key Stylized + Zone MoodLighting`)**: Replace/hide default `Baseplate` and avoid uniform `SmoothPlastic` programmer art; frame hubs and zones with varied `Material`/`MaterialVariant` surfaces, grounded props (slight floor overlap, `CanCollide = false` on tiny decor), and `ZoneConfig` color accents.
- **Lighting & Atmosphere**: Use `Lighting.LightingStyle` (`Soft`/`Realistic`, never superseded `Lighting.Technology`), `Atmosphere` (`Density` ~0.25–0.35, non-black shadow `Ambient`/`OutdoorAmbient` + `Color`/`Decay`), `BloomEffect` (`Threshold >= 0.9` so only neon glows), and subtle `ColorCorrectionEffect` / `SunRaysEffect`.
- **Zone Contrast & Performance**: Use at most one wide non-shadow-casting `PointLight` (`Shadows = false`) per landmark/zone (e.g., warm campfire hearth vs. zone boss tint) and optional client `TweenService` atmosphere crossfades; keep server maps in `Part`/unit `MeshPart`s (runtime `EditableMesh` does not replicate) and preserve `WorldDecoratorClient` tag boundaries.
- **Visual Verification**: Inspect live edits via `StudioMCP` `screen_capture` (or Section 6 stream) and `rbx-device-simulator-lua` across desktop/mobile before sign-off.

## 9. Git Auto-Sync Policy (Private GitHub Repo)
- **Scope & Trigger**: After completing any task that modifies tracked workspace files (`src/**`, `docs/**`, `AGENTS.md`, or root project configs), automatically stage, commit, and push to `origin/main` without asking for per-turn push confirmation.
- **Verification Gate First**: If any `.luau` file changed, the Section 7 Verification Gate (`rojo sourcemap`, `stylua --check`, `selene`, `luau-lsp`) MUST pass before committing or pushing. Never push failing, half-edited, or unverified code.
- **Branch & Safety Guards**:
  - Auto-push ONLY when currently checked out on `main` (`git rev-parse --abbrev-ref HEAD` == `main`). On other branches, do not auto-push to `main`.
  - Use one logical Conventional Commit (`feat:`, `fix:`, `refactor:`, `docs:`, `chore:`) per completed task.
  - **Never** run `git add -f` on ignored paths (`.luau-types/`, `.agents/`, `sourcemap.json`, `*.rbxl*`), **never** commit secrets/tokens, and **never** run `git push --force`.
  - Skip auto-sync and report to the user if a merge/rebase/cherry-pick is in progress or if unrelated dirty files exist outside the current task.
