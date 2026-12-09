# Art G: walk, idle, boiler, sky layers (2026-12-08)

Everything here is uncommitted work. The scripts in `scripts/` rebuild every output from the Gemini images
(run them from this folder with Python, numpy, scipy and Pillow).

## The character
- **`player-clean.png` checked:** it's one piece with no loose pixels and no pink fringe from the magenta. Its pixel
  grid matches a separate re-snap of `player-v1.png` (same 49 x 107 size and the same outline). Nothing needed
  fixing.
- **Walk, 6 frames** (`player/walk-1..6.png`, `player/player-walk-sheet.png`, 59 x 107 a frame, 110 ms each):
  - contact, settle, passing, contact, settle, passing;
  - drawn by Gemini from `player-v1.png`, then snapped to the same 10 px grid and stood on the same ground line;
  - every colour is mapped to `player-clean`'s own palette;
  - the original head is pasted back on every frame, so the face never changes.
- **Idle, 8 frames** (`player/idle-*.png`, `player/player-idle-sheet.png`): `player-clean` with a 1 px breath
  (head, shoulders and pack sink 1 px and rise), plus one quick blink. Timings are in `player/player-anim.json`.
- All frames share one canvas: feet on the bottom row, and `player-clean` sits at the canvas's top-left corner.
  The character faces right; flip the sprite to walk left.
- **Previews:**
  - walk: `player/player-walk-preview-x4.gif`, `player/player-walk-filmstrip-x4.png`;
  - idle: `player/player-idle-preview-x4.gif`, `player/player-idle-filmstrip-x4.png`.
- **Not done:**
  - The near arm swings forward in most walk frames. Gemini wouldn't draw it swung back.
  - One frame's far boot is a little lighter.
  - The frames weren't tried in the game.

## The boiler
- **`boiler/boiler-clean.png`: 82 x 126, the size it is in Steve's source image** (about the character's height
  without its stack).
- **How it was made:** `boiler-v2` was drawn on a coarser grid (61 x 94), which is smaller than the source. Gemini
  redrew it at the source's size with a clean grid, guided by a close-up of the source. It was then snapped and
  keyed, and its colours were reduced to 55.
- **Preview:** `boiler/boiler-preview-x4.png` shows the boiler next to the character and the source close-up.
- **Not done:**
  - The stack ends in a cap. In the source it runs up to the ceiling, so in the room a pipe can carry it on.
  - It isn't animated: the fire doesn't flicker.

## The sky: 4 layers, each repeating sideways
All of them are 134 art pixels tall, in the sky plate's own art pixels. One art pixel is 5.74 px of
`sky-plate-v3.png`. To fill a screen like the plate does, show them at 6x: the `-x6.png` copies are already scaled.

| Layer | File | Width | What it is |
|---|---|---|---|
| 1 far sky | `sky/sky-1-far.png` | 326 | Teal-to-peach colour bands, solid |
| 2 planet | `sky/sky-2-planet.png` | 152 | The gas giant's bands far below, with the glowing rim. Clear above |
| 3 storm | `sky/sky-3-storm.png` | 326 | Teal storm clouds with orange-lit tops, lightning and embers. Open sky at both ends |
| 4 side banks | `sky/sky-4-side-banks.png` | 293 | Big peach cloud banks low down, with a gap where the planet shows |

- **Previews:**
  - `sky/sky-stacked-preview-x3.png`: all four stacked and offset as if scrolled;
  - `sky/sky-layers-tiled-x2.png`: each layer shown twice, side by side. A red tick marks the join.
- **Checked:** the colours on both sides of each join match as well as two neighbouring columns do. The storm and
  bank layers have empty edges.
- **Not done:**
  - **The planet's curve.** A curve can't repeat sideways without becoming a row of bumps, so its bands are
    straightened into a flat, far-below horizon. The planet strip is mirrored to make it repeat, which shows as
    soft V-shaped folds in the bands.
  - **The storm layer's shape.** It's Gemini's completed version, a little fuller than the plate.
  - **Not checked in the game:** parallax speeds or layer heights.

## Gemini images used: 13 (about $1.95)
- 6 for the walk poses;
- 1 for the boiler;
- 6 for the sky:
  - 3 to isolate the storm, banks and planet;
  - 2 join tries that weren't used;
  - 1 to finish the storm's ends.

The full list is in `scripts/gen-log.txt`.
