# PixelLab art test, second pass: the ship and the player, matched to the concept art

Steve asked for art "more 1:1 with the concept art", and approved uploading the concept art as a style guide.
Nothing here is used by the game yet. `contact-sheet.png` shows every picture, and `first-pass/` holds the first try
for comparison.

## What's here
- `references/`: the concept-art crops that were uploaded to PixelLab, all from `reference-1-vessel.jpg`.
  - `vessel-ship-crop.png`: the ship, with the name sign blanked. The minimap, the floating drone and the welding
    figure are painted over with the sky around them. No HUD is in the crop.
  - `vessel-player-crop.png`: the welding figure, untouched.
  - `vessel-sails-crop.png`: uploaded, but never used in a job.
- `ship/ship.png` (400 × 274): the whole ship from the concept art, made with PixelLab's image-to-pixel-art tool.
  - The sky was cut away by colour in Godot, and the leftover welding sparks were painted out.
  - It has the wheelhouse with windows, the engine room full of pipes and gauges, the bedroom with a hammock, the hold
    full of crates, the workshop with its green glowing bench, riveted metal and wood plates, patches and torn sails.
  - `ship/work/` keeps the converted picture with its sky, and the cut that PixelLab's background remover made (unused).
- `ship/balloon_a.png`, `ship/balloon_b.png` (96 × 120): patched sailcloth and leather balloons in the ship's own
  colours. They're separate pictures because each side's lift tips the ship.
- `deck/`: things players use, drawn with bold outlines so they stand out against the ship.
  - `wheel.png`, `tank.png`, `crate.png`, `crank.png`, `winch.png` and `ladder.png`. The ladder repeats to any height.
  - `deck/work/` keeps the sheets they were cut from, and two that weren't used: a pot-shaped tank, and a crate that was
    too big and drawn at an angle.
- `player/`: the new player, on a 48 px canvas. The figure is about 40 px tall, with adult proportions.
  - `rotations/east.png` and `west.png`, `walk_east/` (8 frames), `idle_east/` (4 frames) and `climb_east/` (8 frames,
    64 px canvas). For left, flip the frames.
  - The climb drew its own short ladder. It's kept, recoloured from bright orange to the ship's dark wood. The
    original frames are in `player/work/climb_east_with_ladder/`.
  - `player/work/concept_figure_pixel.png` is the concept figure converted to pixel art. It was used as the style guide.
- `preview/`: a Godot 4.7.2 scene. It isn't the game.
  - Run `preview/play.ps1`, or `preview/play.ps1 -Capture` to remake `preview/captures/` and `contact-sheet.png`.
  - Godot makes a `preview/.godot/` cache folder, which shouldn't be committed.
- `first-pass/`: the first pass, with its README, screenshots, contact sheet and preview code.

## Preview keys
- Up/Down or the mouse wheel zoom, and Left/Right tip the ship. R resets the view.
- C makes the camera follow the player, and L climbs the ladder to the wheelhouse.
- F turns smooth filtering on and off.
- D dims the ship's background art (on by default), so the things players use stand out.
- Space pauses the walk.

## Kept different from the concept art, and why
- **Two balloons above the ship.** Each side's lift tips the ship, and the cranks balance it. The sails stay as decoration.
- **One deck runs the whole length,** from the bow through the engine room, with ladders up to the wheelhouse and down
  to the lower rooms.
- **The wheel, tank, crates, cranks, winch and ladders are separate, outlined pieces** on top of a slightly dimmed ship,
  so they stand out without adding clutter.
- **The name sign is blank,** and there's no HUD, minimap or drone.

## PixelLab jobs (free trial only, $0 credits throughout)
Before: 19 of 40 free generations left. After: 1 left. So this pass used 18.

| Job | Tool | Generations |
|---|---|---|
| Ship from the concept crop | image_to_pixelart, faithful | 1 |
| Cut the ship from the sky (didn't work, unused) | remove_background | 1 |
| Concept figure to pixel art (style guide) | image_to_pixelart | 1 |
| New player, east and west | create_character_pro_flash, with the figure as style image | 6 (quoted) |
| Walk, idle, climb | animate_character: template, template, pixminimax | 3 |
| Balloons a and b | create_image_pixflux, with the ship's colours | 2 |
| Crank, winch, ladder (+ unused tank) on one sheet | create_image_pixflux, with the ship's colours | 1 |
| Tank | create_image_pixflux | 1 |
| Crate and wheel on one sheet (crate unused) | create_image_pixflux, with the ship's colours | 1 |
| Small crate | create_image_pixflux, with the ship's colours | 1 |

The quotes add up to 18, which matches the balance.

**What was uploaded:** the three crops in `references/`, plus two pictures made from them (`player/work/concept_figure_pixel.png`
as a style image, and `ship/ship.png` for its colours). Nothing else was uploaded.
