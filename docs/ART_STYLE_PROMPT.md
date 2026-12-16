# Pax Cultura — Master Building Art-Style Prompt & Pixel Spec

Use this prompt template whenever generating building sprites with an AI image generator (Nano Banana, Gemini, Midjourney, etc.) before running them through `tools/pixelize_assets.gd` into `res://assets/sprites/buildings/`.

## Master Prompt Template
> `2D top-down 3/4 view RPG/RTS pixel art sprite of a [BUILDING_NAME AND KEY FEATURES], WorldBox and classic 16-bit SNES style. Strict 32x32 pixel grid resolution (16x16 for 1x1 structures), crisp hard pixel edges, no anti-aliasing, no blur, centered horizontally, bottom edge of the stone foundation resting flat at the very bottom of the canvas (y = 30 on 32x32) with no floating gap and no drawn ground shadow. 1px solid dark charcoal-black (#141013) outer silhouette outline. Consistent top-left warm sunlight with subtle cool bottom-right shadows and 2-to-3 shade pixel texture on stone bricks, wood planks, and roof shingles (never flat single-color fills). Architectural details: weathered grey stone foundation base, dark timber corner beams, warm glowing amber windows (#ffdf73), and [FACTION_ACCENT] painted in neutral light-grey (#d8d8d8) for dynamic team recoloring. Isolated on a solid flat bright magenta (#ff00ff) background. Single building only, no terrain, no grass, no text, no UI.`

## Negative Prompt
> `isometric diamond base, 3D render, blurry, anti-aliased, soft gradients, drop shadow, cast shadow, grass, ground tiles, multiple buildings, characters, text, watermark, off-center, mixels, inconsistent pixel sizes`

## Canonical Texel & Grounding Rules
- **Uniform Texel Density:** `16×16` px for `1×1` tiles, `32×32` px for `2×2` tiles (`16` pixels per tile, nearest-neighbor).
- **Grounded Base:** Foundation stones sit flush at `y = 26..29` (with 1px `#141013` bottom outline at `y = 30`), hugging the engine's elliptical contact shadow with zero floating gap.
- **Faction Masking:** Neutral light-grey (`#d8d8d8` shaded roof/banners) pairs with `team_tint.gdshader` for automatic hue-shifted faction colors.
- **Drop-In Override Path:** Place pixelized outputs at `res://assets/sprites/buildings/<building_id>.png` and `<building_id>_mask.png` — `PixelAtlasFactory` loads them automatically!
