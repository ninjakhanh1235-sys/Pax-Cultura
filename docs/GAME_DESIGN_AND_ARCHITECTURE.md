# Pax Cultura — Game Design & Technical Architecture

> [!NOTE]
> This mobile-first (Android + Desktop parity) blueprint defines the core gameplay loop, open-hybrid Tech/Magic/Faith trees, Gemini-optimized 3-tier AI Overlord protocol, standalone AI-to-pixel-art conversion pipeline, Godot 4.8 mobile architecture, and 5-phase roadmap for **Pax Cultura** (`C:\Users\ninja\OneDrive\Documents\pax-cultura`).

---

## 1. Vision & Core Pillars

**Pax Cultura** is a mobile-first 2D pixel-art civilization RTS and sandbox built in Godot `4.8`—blending *WorldBox*-style autonomous life with crisp touch-and-mouse tactical unit control. You grow a fledgling settlement across technology, arcane magic, and divine faith while rival civilizations plan wars, alliances, and ascension paths through the **Gemini Interactions API**.

### Four Design Pillars
1. **Living Autonomous Citizens with Touch & Mouse RTS Override** — Every citizen acts autonomously by default (eating, harvesting, building, studying, praying, defending). At any time, you can select citizens via touch or mouse, issue direct context-sensitive orders, and release them back to autonomy with one tap or keypress.
2. **Open Hybrid Tech, Magic & Faith Progression** — There are no hard class locks. Civilizations freely blend **Technology** (`Knowledge`), **Arcane Magic** (`Mana`), and **Divine Faith** (`Devotion`) depending on territory and structures, unlocking emergent hybrid synergies.
3. **Gemini-Commanded Rival Civilizations** — Rival factions execute at 60 FPS via deterministic GDScript while a batched, low-latency **Gemini Interactions API** strategic commander orchestrates all AI factions in a single shared call—setting workforce focus, research, military orders, and live diplomatic proclamations.
4. **Mobile-First 60 FPS Simulation & Cohesive Pixel Pipeline** — Architected from day one for Android phones (safe-area thumb HUD, low node counts, object pooling, pause/autosave lifecycle) paired with a zero-dependency standalone pixelizer script that turns raw AI-generated art into crisp, palette-locked pixel sprites.

---

## 2. World, Resources, Citizen Loop & Dual Touch/Mouse Controls

### Procedural 2D World (`TileMapLayer` + `AStarGrid2D`)
- **Map Scale:** `128x128` tiles by default (configurable up to `256x256`) using `16x16` px crisp pixel tiles.
- **Layer Stack:**
  - `TerrainLayer` (`TileMapLayer`): Deep Water (impassable), Shallow Water (coastal/slow), Sand, Grass, Fertile Soil (farm bonus), Mountain Rock (impassable except ore borders).
  - `ResourceLayer` (`TileMapLayer` backed by `Dictionary[Vector2i, ResourceCell]`): Forest Trees (`Wood`), Berry Bushes (`Food`), Stone Outcrops (`Stone`), Iron Veins (`Ore`), Leyline Crystals (`Mana`), and Sacred Groves (`Devotion` bonus zone).
  - `EntityLayer` (`Node2D` with `y_sort_enabled = true`): Citizens, Buildings, Pooled Projectiles, and Effects.
- **Dynamic Pathfinding:** Uses Godot 4's built-in `AStarGrid2D` directly over the tile grid. Chopping forests, placing stone walls, or reshaping terrain with Geomancy updates only the affected cells in `O(1)` time without navigation mesh rebakes.

### Resources & Currencies

| Category | Resource | Primary Sources | Core Uses |
| :--- | :--- | :--- | :--- |
| **Material** | **Food** | Berry Bushes, Farms, Fertility Miracles | Sustains citizens, prevents starvation, drives population growth |
| **Material** | **Wood** | Forests, Lumber Camps | Houses, Farms, Campfires, Bows, early workshops |
| **Material** | **Stone** | Stone Outcrops, Quarries | Walls, Watchtowers, Shrines, Arcane Obelisks, Libraries |
| **Material** | **Ore** | Mountain Iron Veins, Mines | Forges, Swordsmen, Paladins, Siege Engines, Runed Golems |
| **Progression** | **Knowledge** | Campfires, Libraries, Workshops | Unlocks **Tech** tree nodes |
| **Progression** | **Mana** | Leyline Crystals, Arcane Obelisks, Mages | Unlocks **Magic** nodes, summons Golems, fuels Arcane spells |
| **Progression** | **Devotion** | Wayshrines, Temples, Priests, Sacred Groves | Unlocks **Faith** nodes, empowers Templars, fuels Divine miracles |

### Citizen Autonomy & RTS Control Override

Citizens run a lightweight finite-state machine (`CitizenFSM`) whose decision ticks are staggered across frames for mobile CPU efficiency. Player commands override autonomy cleanly until the order finishes or is released.

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> EatFood: Hunger below threshold
    Idle --> EvaluateJobBoard: Autonomous mode
    EvaluateJobBoard --> MoveToTarget: Job claimed
    MoveToTarget --> PerformTask: Arrived at tile
    PerformTask --> DeliverToStockpile: Carry capacity full
    DeliverToStockpile --> Idle: Resources deposited
    PerformTask --> Idle: Target depleted or complete

    Idle --> DirectOrderMove: Player command on ground
    EvaluateJobBoard --> DirectOrderMove: Player command on ground
    MoveToTarget --> DirectOrderMove: Player command on ground
    PerformTask --> DirectOrderMove: Player command on ground

    DirectOrderMove --> DirectOrderAction: Context target - Harvest, Build, Attack, or Channel
    DirectOrderMove --> Idle: Arrived and grace timer expired
    DirectOrderAction --> DirectOrderAction: Loop until depleted or released
    DirectOrderAction --> Idle: Tap Auto button or Esc
```

### Unified Android Touch + Desktop Mouse Controls

| Action | Android Touch Controls (Primary) | Desktop / Editor Parity |
| :--- | :--- | :--- |
| **Pan Camera** | 1-finger drag anywhere on map (smooth inertia) | Middle-mouse drag or `WASD` / Arrow keys |
| **Zoom Camera** | 2-finger pinch (`0.5x` island overview to `4.0x` close-up, midpoint anchored) | Mouse scroll wheel |
| **Select Single Unit / Building** | 1-finger tap on citizen or structure | Left-click |
| **Multi-Unit Box Select** | Tap thumb **Box-Select Toggle** then 1-finger drag, OR `0.25s` long-press + drag | Left-click drag box |
| **Issue Context Order** | While `1..N` citizens are selected, 1-finger tap target (ground = Move, node = Harvest, blueprint = Build/Repair, enemy = Attack, Library/Obelisk/Shrine = Channel) with crisp pixel target-ring feedback | Right-click target |
| **Release to Auto / Deselect** | Tap `48x48`+ thumb **Auto** or **Deselect** button on bottom action bar | `Esc` key or HUD **Auto** button |
| **Place Building** | Tap building in Build drawer -> drag ghost preview on map -> tap green **Confirm** or red **Cancel** checkmark | Click to place, Right-click / `Esc` to cancel |

---

## 3. Open Hybrid Progression: Tech, Magic & Faith

All three progression branches remain simultaneously open to every civilization. Unlocking nodes spends the branch's currency (`Knowledge`, `Mana`, or `Devotion`) and unlocks buildings, specialist roles, passive upgrades, or active spells/miracles.

| Tier | Tech Branch (`Knowledge`) | Arcane Magic Branch (`Mana`) | Divine Faith Branch (`Devotion`) |
| :--- | :--- | :--- | :--- |
| **Tier 1** | **Agriculture** — Unlocks Farms for steady renewable Food.<br>**Masonry** — Unlocks Stone Walls and Watchtowers.<br>**Woodworking** — Unlocks Lumber Camps and Archers. | **Leyline Attunement** — Enables harvesting Leyline Crystals and building Arcane Obelisks.<br>**Pyromancy** — Trains Apprentice Pyromancers with ranged AoE firebolts. | **Shrine Worship** — Unlocks Wayshrines and Priests with a nearby healing aura.<br>**Fertility Blessing** — Active miracle that regrows forests and accelerates farm yields. |
| **Tier 2** | **Metallurgy** — Unlocks Forges, Swordsmen, and faster tool harvesting.<br>**Engineering** — Unlocks Paved Roads (+move speed) and Ballista siege units. | **Geomancy** — Summons Stone Golems (heavy frontline tanks/builders) and enables tile reshaping.<br>**Arcane Wards** — Grants regenerating Mana shields to friendly structures. | **Zealotry** — Trains Templars/Paladins whose combat power scales with stockpiled Devotion.<br>**Sanctuary** — Sacred aura that repels raiders and can convert wavering enemy citizens. |
| **Tier 3** | **Alchemy & Blackpowder** — Unlocks Alchemist Labs, Bombardiers, and high-yield mining. | **Astral Mastery** — Trains Archmages and unlocks Meteor Strike and Mass Blink rituals. | **Divine Avatar** — Summons a Radiant Avatar and unlocks the targeted Smite miracle. |

### Emergent Hybrid Synergies
Open cross-branch investment automatically unlocks hybrid synergies without locking a civilization out of other paths:
- **Magitek (`Metallurgy` + `Geomancy`):** Upgrades Stone Golems into *Runed Iron Golems* and adds mana-forged bonus damage to melee units.
- **Crusader Order (`Metallurgy` + `Zealotry`):** Upgrades Templars into *Armored Paladins* with heavy armor and AoE inspiring banners.
- **Mystic Theocracy (`Leyline Attunement` + `Shrine Worship`):** Unlocks *Oracles* who generate both Mana and Devotion while shortening active miracle/ritual cooldowns.

---

## 4. 3-Tier AI & Gemini-Optimized Overlord Architecture

Rival AI is purpose-built for the **Gemini Interactions API** (`POST https://generativelanguage.googleapis.com/v1/interactions`) paired with a deterministic offline fallback (`OfflineHeuristicPlanner`) so gameplay runs at 60 FPS even on spotty cellular connections or airplane mode.

```mermaid
flowchart TD
    subgraph T3 ["Tier 3: Batched Gemini Overlord (Async, ~35-45s or Crisis Event)"]
        Snap["WorldCouncilPromptBuilder (~500-700 Token Batch Snapshot)"]
        Cmd["GeminiCommander (Single HTTPRequest)"]
        GemLite["Routine Tick: gemini-3.5-flash-lite (thinking: minimal)"]
        GemH2["Major War/Era Tick: gemini-4-hydrogen (thinking: low)"]
        Off["OfflineHeuristicPlanner (Zero-Network Fallback)"]
        Val["DirectiveValidator (Clamp, Normalize & Verify IDs)"]
    end

    subgraph T2 ["Tier 2: Tactical Civ Controller (GDScript, 1 Hz per Civ)"]
        Dir["Active StrategicDirective per Civ"]
        JB["JobBoard (Weighted Workforce Ratios)"]
        BP["Spatial Building Placer"]
        Res["Progression Unlocker"]
        Sq["Squad & Raid Coordinator"]
    end

    subgraph T1 ["Tier 1: Citizen Agents (Staggered 8-10 Hz AI / 60 FPS Move)"]
        FSM["CitizenFSM (Needs, Combat, Harvesting)"]
        Path["AStarGrid2D PathfindingService"]
        RTS["Touch & Mouse RTS DirectOrder Override"]
    end

    Snap --> Cmd
    Cmd --> GemLite
    Cmd --> GemH2
    Cmd -. "Offline / Timeout / No Key" .-> Off
    GemLite --> Val
    GemH2 --> Val
    Off --> Val
    Val --> Dir

    Dir --> JB
    Dir --> BP
    Dir --> Res
    Dir --> Sq

    JB --> FSM
    BP --> FSM
    Sq --> FSM
    RTS -. "Player Civ Only" .-> FSM
    FSM --> Path
```

### Four Core Gemini API Optimizations

1. **"World Council" Multi-Civ Request Batching**
   - Rather than firing 3–4 separate HTTP requests every cycle, `GeminiCommander` bundles **all active rival civilizations into one single `v1/interactions` request** every `35–45s`.
   - One shared `system_instruction` defines the game rules, valid progression/building IDs, and schema once per cycle, and `response_format` returns `{ "directives": [ ... ] }` for every rival civ simultaneously.
   - **Impact:** Cuts total input tokens by ~65–70%, slashes requests-per-minute (RPM) 3x, and minimizes Android cellular/Wi-Fi radio wakeups to preserve battery. Single-civ urgent requests fire only for major interrupts (e.g., sudden war declaration or capital siege).
2. **Model Tiering & `thinking_level` Control**
   - **Routine Strategic Ticks (Default):** Uses `gemini-3.5-flash-lite` (defaults to `thinking_level: "minimal"`) for sub-second responses, lowest token cost, and minimal radio-open duration on Android.
   - **High-Stakes / War Council Mode:** Escalates to `gemini-4-hydrogen` with explicit `generation_config: { "thinking_level": "low" }`, overriding `gemini-4-hydrogen`'s `"high"` default so JSON directive turns never burn unnecessary reasoning latency or output tokens. *(Note: `"minimal"` is only supported on `gemini-3.5-flash-lite` / `3.6-flash` / `3.1-flash-lite`; `"low"` is the lowest supported level on `gemini-4-hydrogen`.)*
   - Strict JSON Schema enforcement uses `"response_format": { "type": "text", "mime_type": "application/json", "schema": ... }` and reads `steps[-1].content[0].text`.
3. **Stateless Delta Context (`"store": false`)**
   - Every call passes `"store": false` to avoid server-side retention overhead and sends a tight ~150-token snapshot + 3-entry rolling `recent_chronicle` per rival civ (~500–700 total input tokens for an entire 3-rival island).
4. **Android API Key Security (Dev/BYOK vs. Serverless Proxy)**
   - **Dev / BYOK Mode:** Desktop dev builds read `$GEMINI_API_KEY`; mobile dev/BYOK builds store user-supplied keys encrypted in `user://settings.cfg` via `ConfigFile.save_encrypted_pass()` and call `https://generativelanguage.googleapis.com/v1/interactions` directly.
   - **Play Store Release Mode:** Published Android APKs must never hardcode a raw developer key. `GeminiCommander` exposes a configurable `endpoint_url` so production builds route batched snapshots through a lightweight serverless proxy (e.g., Cloudflare Worker or Firebase Cloud Function) that injects `x-goog-api-key` server-side and enforces per-device quotas.

### Batched `StrategicDirective` JSON Response Schema

```json
{
  "directives": [
    {
      "civ_id": "civ_crimson",
      "thought": "Player is approaching the eastern leyline; unlock Pyromancy and fortify the ridge.",
      "grand_strategy": "arcane_ascension",
      "workforce_focus": {
        "food": 0.25,
        "wood": 0.15,
        "stone": 0.15,
        "ore": 0.05,
        "knowledge": 0.05,
        "mana": 0.25,
        "devotion": 0.10
      },
      "priority_unlock": "pyromancy",
      "priority_buildings": ["arcane_obelisk", "watchtower"],
      "diplomacy": [
        {
          "target_civ_id": "player",
          "stance": "wary",
          "proclamation": "Stay clear of the eastern crystal spire, mortals."
        }
      ],
      "military_order": {
        "action": "capture_feature",
        "target_id": "leyline_east_1"
      }
    }
  ]
}
```

> [!TIP]
> Each rival's `proclamation` streams into a compact **World Chronicle** ticker at the top of the HUD, while tapping any rival banner opens the **AI Inspector** showing their live `thought`, `grand_strategy`, and workforce allocation.

### Safety & Validation (`DirectiveValidator`)
Before directives apply to `CivTacticalAI`, `DirectiveValidator`:
1. Verifies valid JSON and extracts every entry in `directives` by `civ_id` (falling back to `OfflineHeuristicPlanner` for any missing civ).
2. Clamps negative weights and normalizes `workforce_focus` to sum to `1.0`, enforcing a survival floor on `food` during famine.
3. Validates `priority_unlock`, `priority_buildings`, `grand_strategy`, and `military_order.action` against `data/progression.gd` and `data/buildings.gd` so an unexpected ID never breaks simulation.

---

## 5. AI Asset Generation & Standard Pixel-Art Conversion Pipeline

Raw AI-generated images—even when prompted for "pixel art"—usually output `1K`/`2K` canvases suffering from **mixels** (uneven fake pixel sizes), semi-transparent anti-aliased edge fringes (which look jagged under nearest-neighbor filtering), 15,000+ noisy RGB shades, and off-center pivots.

To solve this cleanly with **zero external runtime dependencies** (no Python/Pillow installation required), Phase 1 includes a standalone Godot `4.8` script at `res://tools/pixelize_assets.gd` (runnable both via headless CLI and inside the Godot Editor) plus a curated Lospec-compatible master palette (`tools/palettes/pax_cultura_32.hex`).

```mermaid
flowchart LR
    Gen["AI Generator (Gemini Nano Banana 3 / 2.1)"] --> Raw["raw_assets/ (High-Res PNG/JPG)"]
    Raw --> S1["1. Strip BG & Hard Alpha Snap (128)"]
    S1 --> S2["2. Auto-Trim & Pivot Frame (16/32/48px)"]
    S2 --> S3["3. Opaque-Cell Median Downsample"]
    S3 --> S4["4. Master Palette Quantize (.hex)"]
    S4 --> S5["5. 1px Silhouette Outline (--outline)"]
    S5 --> S6["6. Faction Mask Extract (--team-mask)"]
    S6 --> Out["assets/sprites/ (RGBA8 PNG / Atlas)"]
```

### Seven-Stage Standard Pixelizer (`res://tools/pixelize_assets.gd`)
1. **Background Removal & Binary Alpha Thresholding:** Accepts native RGBA transparent PNGs (e.g., `gemini-nano-banana-3` on `v1beta` with `background: "transparent"` and `mime_type: "image/png"`, or `gemini-nano-banana-2.1`) OR opaque-background assets via corner flood-fill chroma-key removal. Snaps alpha cleanly (`alpha < 128 -> 0`, `>= 128 -> 255`) to eliminate semi-transparent fringes.
2. **Auto-Trim & Smart Pivot Framing:** Finds the tight opaque bounding box, preserves aspect ratio inside the target cell (`16x16` citizens/props, `32x32` buildings/golems, `48x48` wonders/avatars), and aligns **bottom-center** so feet and foundations sit flush on tiles—or **full-bleed** (`--mode tile`) for seamless `16x16` terrain tiles.
3. **Anti-Mixel Opaque-Cell Downsampling:** Divides the cropped source into `W x H` target cells and computes the dominant/median color across **opaque pixels only** per cell so transparent neighbors never bleed gray or darken outer edges.
4. **Master Palette Quantization (`pax_cultura_32.hex`):** Maps every opaque pixel in perceptual color space to a shared 32- or 64-color `.hex` palette so separately generated units, trees, shrines, and terrain feel hand-crafted by one artist. Supports optional `--dither` (`2x2` ordered Bayer) for organic terrain tiles (off by default for small units).
5. **1px Crisp Silhouette Outline (`--outline`):** Automatically adds or sharpens a 1px dark outer contour around unit and building silhouettes so `16x16` citizens stay unmistakably readable on compact Android screens.
6. **Dynamic Faction Color Mask (`--team-mask`):** Optionally extracts accent-hue pixels (e.g., bright magenta/cyan cloak or banner accents) into a companion `_mask.png` so a single citizen or watchtower sprite tints dynamically to any civilization's banner color via a lightweight 2D shader.
7. **Lossless PNG & Spritesheet Packing:** Writes lossless `RGBA8` PNGs to `assets/sprites/` and optionally stitches folders or animation frames into packed grid atlases ready for Godot `TileSetAtlasSource` / `SpriteFrames`.

### CLI Workflow Example

```powershell
# 1. Optional: Generate a raw transparent PNG with Gemini Nano Banana 3 (v1beta)
gemini-api image "Top-down 2D RPG stone watchtower, crisp silhouette, flat lighting, no drop shadow" `
  -m gemini-nano-banana-3 --background transparent --output-mime-type image/png `
  --aspect-ratio 1:1 --out raw_assets/buildings/watchtower.png

# 2. Convert a single sprite or entire folder into crisp game-ready pixel art via Godot 4.8 headless
godot --headless -s res://tools/pixelize_assets.gd -- `
  --in raw_assets/buildings `
  --out assets/sprites/buildings `
  --size 32x32 `
  --palette res://tools/palettes/pax_cultura_32.hex `
  --outline --team-mask --pivot bottom_center
```

---

## 6. Android Mobile Optimization & Godot 4.8 Technical Setup

The existing project at [project.godot](file:///C:/Users/ninja/OneDrive/Documents/pax-cultura/project.godot) already targets Godot `4.8` with `renderer/rendering_method="mobile"` and `window/stretch/mode="canvas_items"` (`expand`). Phase 1 tunes it specifically for Android phones and tablets:

### Mobile Rendering, Display & Ergonomics
- **Nearest-Neighbor Crispness:** `rendering/textures/canvas_textures/default_texture_filter=0` (Nearest).
- **Orientation & Multi-Aspect Scaling:** Sensor-landscape orientation (`1280x720` logical viewport with `canvas_items` + `expand`) cleanly adapting from `16:9` tablets to tall `21:9` modern Android phones.
- **Notch & Gesture Safe Areas:** Root HUD `MarginContainer` dynamically queries `DisplayServer.get_display_safe_area()` on startup and viewport resize so punch-hole cameras, rounded corners, and Android navigation bars never obscure buttons or stockpiles.
- **Thumb Ergonomics:** All interactive HUD controls meet `>= 48x48` logical px minimum touch targets, with primary actions anchored in the lower-left and lower-right thumb zones and collapsible drawers instead of overlapping desktop windows.
- **Lossless Pixel Texture Imports:** Small `16x16`–`256x256` pixel atlases import as lossless uncompressed `RGBA8` with `mipmaps = false`—eliminating blurry ASTC/ETC2 block compression artifacts while keeping total game atlas VRAM under ~8 MB.

### CPU, Thermal & Battery Budget
- **Low-Node World Representation:** All trees, berries, stone outcrops, ore veins, and leyline crystals live in `TileMapLayer` + a lightweight `Dictionary[Vector2i, ResourceCell]` rather than spawning thousands of `Node2D` scenes—keeping active scene-tree nodes under ~300 even in late-game battles.
- **Staggered Citizen AI Ticks:** Movement interpolates smoothly every frame while `CitizenFSM` decision evaluation runs in staggered buckets (`citizen_id % 6`, ~`8–10 Hz`) and `CivTacticalAI` runs at `1 Hz` to minimize mobile thermal throttling.
- **Zero-Stutter Object Pooling:** Projectiles (arrows, firebolts, smites) and floating resource/damage popups reuse pre-allocated pools instead of frequent `instantiate()`/`queue_free()` allocations.
- **Android Background Lifecycle:** Handles `NOTIFICATION_APPLICATION_PAUSED` and `NOTIFICATION_APPLICATION_FOCUS_OUT` to write an instant `user://autosave.json`, pause simulation clocks, and suspend Gemini HTTP timers so Pax Cultura drains zero battery when backgrounded.
- **Minimal Android Export Permissions:** `export_presets.cfg` requests only `android.permission.INTERNET` and can be deployed/verified directly on AVDs or physical Android devices via `adb` / `android` CLI.

### Project Directory Layout

```text
pax-cultura/
├── project.godot
├── docs/
│   └── GAME_DESIGN_AND_ARCHITECTURE.md
├── raw_assets/           # Gitignored staging folder for raw high-res AI generations
├── tools/
│   ├── pixelize_assets.gd       # Standalone 7-stage AI-to-pixel-art CLI & Editor converter
│   └── palettes/
│       └── pax_cultura_32.hex   # Curated Lospec-compatible 32-color master palette
├── assets/
│   ├── sprites/          # Game-ready lossless RGBA8 pixel sprites, masks & atlases
│   └── fonts/            # Crisp pixel UI font
├── data/
│   ├── buildings.gd      # Building stats, costs, footprint, and unlock requirements
│   ├── progression.gd    # Tech, Magic, Faith node catalog and hybrid synergy definitions
│   └── civ_archetypes.gd # Rival AI personalities, prompt traits, and faction color palettes
├── scenes/
│   ├── main/
│   │   └── Main.tscn     # Root orchestrator (WorldMap, CivManager, Camera, Input, HUD)
│   ├── world/
│   │   └── WorldMap.tscn # TileMapLayers, ResourceCell dictionary, AStarGrid2D
│   ├── entities/
│   │   ├── Citizen.tscn  # Autonomous + RTS-controllable pixel citizen (with team-tint shader)
│   │   ├── Building.tscn # Constructible structure with build progress, HP, and production
│   │   └── Projectile.tscn # Pooled arrows, firebolts, and divine smites
│   └── ui/
│       └── GameHUD.tscn  # Safe-area mobile HUD, thumb bars, drawers, Chronicle & Gemini settings
└── scripts/
    ├── core/             # GameManager, EventBus, SimulationClock, AutosaveLifecycle
    ├── world/            # WorldGenerator, PixelAtlasFactory, PathfindingService (AStarGrid2D)
    ├── entities/         # Citizen, CitizenFSM, DirectOrder, Building, ProjectilePool
    ├── civ/              # Civilization, JobBoard, ProgressionState, CivTacticalAI
    ├── rts/              # TouchInputController (Touch + Mouse), SelectionManager, CommandDispatcher, BuildingPlacer
    └── llm/              # GeminiCommander, WorldCouncilPromptBuilder, OfflineHeuristicPlanner, DirectiveValidator
```

---

## 7. Five-Phase Implementation Roadmap

> [!IMPORTANT]
> Every phase concludes with a runnable, verified Godot 4.8 build (and asset/Android sanity checks) before layering the next system.

### Phase 1 — Pixel Pipeline, Mobile Touch World & Autonomous/Controllable Citizens
- Configure `project.godot` for crisp nearest-neighbor pixel art, landscape mobile viewport, and touch/mouse input actions; ignore `raw_assets/` in `.gitignore`.
- Build `res://tools/pixelize_assets.gd` + `tools/palettes/pax_cultura_32.hex` and verify conversion on a test image.
- Build procedural fallback `PixelAtlasFactory` and `WorldMap` (`TerrainLayer`, `ResourceLayer` dictionary, `AStarGrid2D`).
- Implement `TouchInputController` (1-finger inertial pan, 2-finger pinch zoom, tap select/context order, Box-Select toggle / long-press drag, plus full desktop mouse/keyboard parity).
- Implement `Citizen` + staggered `CitizenFSM` autonomous loop (harvest food/wood/stone, deliver to Town Hall, eat when hungry) + RTS `DirectOrder` override & Auto release.
- Build safe-area-aware mobile `GameHUD` showing stockpiles, population, Box-Select toggle, and selected citizen status/Auto controls.

### Phase 2 — Touch Building Placement, Pooled Combat & Rival Tactical AI
- Implement `Building` blueprints, builder jobs, and touch-friendly `BuildingPlacer` (drag ghost + Confirm/Cancel buttons) for Town Hall, House, Farm, Lumber Camp, Watchtower, and Barracks.
- Implement `ProjectilePool` and melee/ranged combat, HP bars, death, and food-driven population growth.
- Spawn 2–3 rival civilizations running `CivTacticalAI` + `OfflineHeuristicPlanner`.
- Implement `AutosaveLifecycle` (`NOTIFICATION_APPLICATION_PAUSED` auto-save & timer suspension).

### Phase 3 — Open Hybrid Tech, Magic & Faith Progression
- Add `Knowledge`, `Mana`, and `Devotion` generation loops (Library, Arcane Obelisk on Leylines, Wayshrine near Sacred Groves).
- Build the thumb-friendly **Progression Drawer UI** showing Tech, Magic, Faith branches and unlocked hybrid synergies.
- Implement Tier 1–2 specialists with team-mask shader tinting: Archers, Swordsmen, Pyromancers (AoE firebolts), Stone Golems, Priests (healing aura), plus the Fertility Blessing miracle.

### Phase 4 — Batched Gemini Interactions Overlord & AI Inspector
- Implement `GeminiCommander` (`POST https://generativelanguage.googleapis.com/v1/interactions`, World Council multi-civ batching, `gemini-3.5-flash-lite` default + `gemini-4-hydrogen` `thinking_level: "low"` escalation, `"store": false`), `WorldCouncilPromptBuilder`, and `DirectiveValidator`.
- Build the in-game **Gemini Settings Modal** supporting encrypted BYOK API keys, custom serverless proxy `endpoint_url`, model preset toggle (Economy Lite vs. War Council Hydrogen), tick interval, and Test Connection.
- Add the **World Chronicle** proclamations ticker and tap-to-open **AI Inspector** drawer.

### Phase 5 — Touch-Targeted Spells, Minimap & Android APK Export
- Add touch-targeted Tier 2–3 miracles and arcane rituals (Meteor Strike, Smite, Sanctuary, Radiant Avatar).
- Add tap-to-jump interactive Minimap, simulation speed controls (`Pause`, `1x`, `2x`, `4x`), and victory / endless sandbox modes.
- Configure Android `export_presets.cfg` (`INTERNET` permission only) and verify APK build / touch ergonomics on an Android emulator or device.
