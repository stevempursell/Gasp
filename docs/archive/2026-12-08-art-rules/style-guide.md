<!-- PM's note: Steve's words are saved exactly as written. If Steve changes any of this, add a new dated note below. -->

# GASP art style guide

> **The art restarts from Steve's single image (2026-12-08).** Steve is making one image that every piece will be
> rebuilt to match; see [the art restart](../direction/2026-12-08-art-restart.md). Once it arrives, it wins over
> everything below that disagrees with it. The pxl, PixelLab and Aseprite art so far is reference only.

**Every art session reads this first, then [what references may be used and how](references.md).** Steve wrote it as the brief that produced the concept art
(`docs/direction/reference-*.jpg`). It's the target look for all game art.

## Steve's original brief, word for word (shared 2026-12-02)

> 2D side view survival game set aboard an airship in disrepair navigating the clouds of a gas giant. Sci-fi with a ghibli feel. Built in Godot engine with a single cohesive design language. The air isn't breathable.
>
> For repetition: 2D side-view cutaway pixel art in a Ghibli-inspired sci-fi style, hand-crafted with dark warm outlines, weathered rust and bronze textures, sun-bleached canvas sails, and warm ochre/terracotta clouds contrasting against deep slate-indigo storms and muted teal atmosphere. Tactile lived-in engineering with visible pipes, glass flasks, sparks, and steam, paired with crisp retro-modern sci-fi HUD gauges and a clean cohesive design language.
> Key Ingredients That Lock in the Look
>
> * Composition & Framing: 2D side-view cutaway (shows interior rooms, crew, and machinery alongside exterior clouds and sky).
> * Ghibli + Sci-Fi Blend: Pair Ghibli-inspired sky/cloud warmth and lived-in tactile charm with retro-futuristic machinery, drones, and atmospheric/buoyancy gauges rather than sleek neon sci-fi.
> * Surface & Material Rules: Mention weathered metal, rust patches, soot, worn canvas, glass coils, and copper piping so surfaces feel physically heavy and repaired over time.
> * Color Harmony: Specify warm sunlit cloud bands (ochre, peach, rust) against moody storm clouds and teal/indigo depth—this contrast makes the ship pop cleanly in 2D.
> * Consistency Across Prompts: When generating follow-up shots, pass one or more of the earlier generated images as `image_references` and start with "Maintaining the same pixel art style, character design, color palette, and HUD layout..."

## What it means for drawing pieces
- **The setting:** an airship in disrepair, in the clouds of a gas giant. It's sci-fi with a Ghibli feel: warm, lived
  in and hand-made, not sleek neon sci-fi.
- **The air isn't breathable.** The crew's outfit should show that, for example with goggles, a mask or a breathing
  tube.
- **Outlines are dark and warm,** never pure black.
- **Materials:** weathered metal, rust patches, soot, bronze, copper pipe, glass coils and flasks, and sun-bleached,
  worn canvas. Everything looks heavy and repaired over time, with patches, rivets and mismatched plates.
- **Colours:** the ship is in warm rust, bronze and wood. The sky has warm ochre, peach and terracotta clouds against
  deep slate-indigo storms and muted teal depth. The ship should stand out against both.
- **Lived-in engineering:** visible pipes, gauges, glass flasks, sparks and steam. Rooms are full of small, tactile
  detail.
- **One design language,** shared by everything from the hull to the screen's gauges. Screen gauges are crisp and
  retro-modern.
- **Gameplay still comes first.** Keep the ship in modular pieces, and keep things you can use readable. See
  [why the second pass was rejected](../direction/2026-12-02-art-second-pass.md).
- **Watch the teal:** the atmosphere is muted teal, and the "in use" highlight is teal, so the highlight must be
  brighter and cleaner than the sky's teal to read.

## Steve's style sheet (reference 8, shared 2026-12-07)

Steve shared a one-page style sheet (`docs/direction/reference-8-style-sheet.jpg`) and an in-game mock
(`docs/direction/reference-9-gameplay-mock.jpg`), and asked for the main gameplay loop's art "with one cohesive art
style". The sheet's numbers are the spec for all new art:

**Palette** (use these colours; add in-between shades only when a ramp needs one):

| Group | Colours |
|---|---|
| Rust and wood | Deep bark `#3B2421`, rich rust `#5D3A29`, warm timber `#8C5333`, sunlit wood `#B8784E`, weathered oak `#D99B6A` |
| Brass and copper | Dark iron `#2B231D`, oxidised copper `#4E3B2C`, raw brass `#7A5C3D`, tarnished bronze `#A8814F`, gilded brass `#CFA668` |
| Skies and clouds | Deep indigo storm `#1A2238`, cloud shadow `#2D3D5A`, muted slate `#4A637A`, overcast sky `#8E9BA8`, sunset ember `#C79E83`, dawn horizon `#E8B48D` |
| Canvas and salvage | Dirty hemp `#40362C`, weathered canvas `#78644A`, sunbleached sail `#A68F70` |
| Signals | Health red `#E85040`, steam yellow `#F2A83B` |

**Sizes and drawing rules:**
- **Player:** about 32 × 48 px. That matches the 48 px player height already chosen.
- **Drones:** about 16 × 16 px.
- **One 16 × 16 px modular grid** for tiles, rooms and pipe. It's the same grid Steve asked for in building
  ([version 6 notes](../direction/2026-12-03-sixth-play.md)), so art and building share it.
- **Outlines:** 1 px, dark (`#211717`), never pure black.
- **No automatic smoothing.** Use selective clusters and dither, never blur or filtered scaling.

**The mock** shows the look of the game in play: the cutaway ship with rooms, the welder on deck, a drone, and warm
clouds against a storm. Its HUD, name sign and glass dome are not decided. Keep the sign blank, and leave the HUD and the
dome out of game art unless Steve says otherwise.

**Pipe grid (Steve, 2026-12-07):** pipe stays on 16 px cells, the same grid as everything else, after Art E's scale
test in pxl (`art/pxl/`). One storey is 96 px floor to floor (16 px floor and 80 px headroom).
