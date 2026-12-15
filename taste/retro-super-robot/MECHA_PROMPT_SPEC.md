# Retro 70s–90s Super Robot Taste & Prompt Spec (`retro-super-robot`)

> Extracted via `ibelick/extract-taste` from the 9 user-provided 1970s–1990s Japanese Super Robot & stylized polygonal mecha references.

## 1. `:root` Color Tokens (Measured Dominant Hex Palette)
- `--taste-vermilion`: `#F55339` — Heroic chest heat-sink plates, rooster crest, shoulder accents
- `--taste-crimson`: `#B0271F` — Lacquer crimson forearms, gauntlets, flared boots, wing-capes
- `--taste-crimson-deep`: `#852B4A` — Recessed panel shading & under-armor
- `--taste-cobalt`: `#1D234D` — Midnight cobalt Chogokin boots, forearms, combiner limbs
- `--taste-cobalt-mid`: `#224362` — Deep submarine/torso alloy plates
- `--taste-ink`: `#1C1B1A` — Charcoal-black core chassis, chevrons, joints
- `--taste-steel`: `#2F303C` — Brushed dark gunmetal mechanical frame
- `--taste-ivory`: `#E7DAAD` — Warm vintage ivory thighs, upper arms, chest accents (never sterile `#FFFFFF`)
- `--taste-titanium`: `#D5D8D3` — Brushed titanium silver faceplates, grilles, combiner plates
- `--taste-gold`: `#886636` — Burnished antique gold trims, collars, cuffs
- `--taste-gold-glow`: `#F0E094` / `#FAF6AC` — Solar crest crowns, visor eyes, seraph star reactors
- `--taste-cyan`: `#64AFCF` — Retro steel-cyan turbines, frost cores, combiner highlights

## 2. Five Numeric Design Rules
1. **Heroic Proportions:** Shoulder width `~2.2x` waist width; head-to-body ratio `1 : 6.5`; forearms and shins flare outward into classic bell-bottom Chogokin gauntlets/boots.
2. **Signature Motifs (>= 2 per Boss):** Every unit must combine at least two classic motifs: symmetrical **V-chest heat-sink plates**, **V-fin / crown head crest**, **conical shoulder spikes**, or **angular wing-cape / seraph energy wings**.
3. **Clean Color Blocking:** Maximum `2` main painted alloy colors per limb block separated by crisp panel bevels and burnished gold trims (`#886636` / `#F0E094`).
4. **3D-Ready Faceted Painted Metal:** Clean stylized 3D Roblox-ready faceted painted-metal Chogokin surfaces (smooth alloy sheen + crisp polygonal bevels + glowing visor/core accents).
5. **3D-Ready Framing:** Single centered full-body front-facing slight `3/4` A-pose (arms slightly angled away from torso) on a flat solid light-grey studio background.

## 3. Homage Policy & Avoid List
- **Homage Allowance (~85%):** Strong homage to classic 70s–90s Super Robot faceplates (slotted metal mouth grilles, fierce angular visor eyes), crowns, V-crests, and bell-bottom silhouettes is encouraged for both humanoid Super Robots and mechanical-beast bosses.
- **Avoid (Hard Bans):**
  - ZERO copyrighted anime logos, title text, or verbatim trademarked names.
  - ZERO messy 2D black ink cross-hatching lines (causes texture artifacts in Image-to-3D).
  - ZERO Lego stud bumps on mecha armor.
  - ZERO cyberpunk neon strip clutter.
  - ZERO grass, sky, fences, UI/HUD, or ground shadows in concept sheets.

## 4. Reusable Prompt Template (For Future Zones 8–21)
```text
Generate a single-subject 3D-ready concept image for a Roblox game boss:
Subject: <Name> (Zone <N> <Archetype>) — <Chassis description using exact Hex tokens above>, <~85% classic 70s-90s super-robot faceplate/crest/V-chest/flared-boot homage>.
Surface & Style: Clean stylized 3D Roblox-ready faceted painted-metal Chogokin toy/mecha figure (crisp polygonal beveled armor plates, smooth painted alloy sheen, zero Lego stud bumps, zero 2D messy black ink hatching lines).
Pose & Framing: Single centered full-body front-facing slight 3/4 A-pose with arms angled slightly away from torso (ready for 3D auto-rigging), generous margins.
Background & Avoid: Plain solid flat light-grey neutral studio background ONLY. ZERO text, ZERO anime logos, ZERO UI, ZERO grass/sky/props, ZERO ground shadows or floor grid.
```
