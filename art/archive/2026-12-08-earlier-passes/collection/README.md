# GASP art collection (Aseprite)

## Cut test 2: less grain, waiting for Steve (2026-12-02)
Steve said the first cut looked "so grainy and low quality". This is the same set of pieces, cut again in a different way.
**Look at `test/scale-test-cut2.png`**: it shows the concept, the old cut and the new cut side by side, at 1× and 3×.
**`test/scene-cut2@3x.png`** is the new test scene alone. The pieces are in **`cut2/`**, laid out like `cut/`.

**What changed**
- **No blending.** The old cut shrank the picture by 0.539, so most new pixels were mixes of their neighbours. The new
  cut first cleans the JPEG noise (a 3×3 median) and then shrinks by exactly 2.
- **The concept has no clean pixel grid.** I measured the spacing, and there is no steady repeat, because the concept is
  painted rather than true pixel art. A factor of 2 is the closest whole number to its blocky look. **The welder is 45 px
  tall** (47 with the outline), in a 48 × 48 frame with the feet on the second-to-last row and the outline on the last.
- **12–20 colours a piece, taken from the concept itself.** Each piece's colours are grouped the way the eye sees them,
  and every pixel takes its group's colour. Specks of 1–3 pixels merge into what's around them. Counts: welder 20 plus a
  2-colour outline, engine room 20, hammock wall 18, props 12, deck 12, railing 14, pipe 14, wheel 9.
  - These colours are **not forced onto the old 124-colour palette**. Forcing them made everything dull brown and lost
    the red hair. If the game needs one shared palette, it can be built afterwards from the colours of all the pieces.
- **Hand fixes** (`_scripts/handfix.mjs`, written out pixel by pixel so a rebuild keeps them):
  - **Face:** cap with goggles, red hair, eyes, mouth.
  - **Wheel:** redrawn as a whole round ship's wheel (34 × 34) in the concept's wood colours, because the concept only
    shows its top half.
  - **Engine room:** the real gauge stamped onto the three blank faces. Riveted plates and copper pipes painted where the
    sparks, the far-left welding glow and the steam were.
  - The old spark test also removed every copper pipe in the room; that's fixed.
- **Not fixed by hand yet:** the hammock room's wall boards, the stand frame's hanging arm, and the far half of the
  engine room. The engine room is still busy and blotchy at 3×, because 20 colours is tight for a whole room.

Rebuild: `node _scripts/stage_cut2.mjs`, then run `push.mjs` with `MANIFEST` set to `<stage>-cut2/manifest.json`
(it needs `<stage>-cut/ref1.png`, as before).

## Cut from the concept art, first try (2026-12-02, kept for comparison)
Steve asked for the pieces to be cut out of their concept art instead of drawn by hand. **Look at
`test/scale-test-cut.png`** (and `@2x`). It shows the concept at the same scale, then a test scene built only from the
cut pieces at 1× and 2×, a 2× close-up of both, and every piece. **`test/scene-cut@3x.png`** is the scene alone at 3×.

The pieces are in **`cut/`**. Style 2 and the first version are kept further down. Style 3 was stopped before anything
was saved. Nothing else from the list has been drawn.

**How the pieces were made:**
1. **Scale:** I shrank `docs/direction/reference-1-vessel.jpg` so the welder is 48 px tall. They're 89 px in the
   original, so the factor is 0.539. Every piece uses that same factor.
   - The concept seems to be drawn at about 2 px per art pixel, so very little detail is lost.
   - Every pixel was averaged down, then snapped to the shared palette (`style2/palette`, now 124 colours).
2. **Cut out:**
   - Each piece was cut onto a clear background.
   - Its outline was redone in the palette's dark warm colours, and lone stray pixels were tidied away.
   - Hidden or baked-in things were removed and the gap painted from the surrounding pixels.
   - The scripts are `_scripts/cut.mjs`, `cut_pieces.mjs` and `stage_cut.mjs`.
   - Every `.aseprite` file was built, saved and exported headless with the Aseprite AI Artist tools.
   - No PixelLab, no OpenPixel, and nothing was uploaded.

| Piece | Files in `cut/` | What was done |
|---|---|---|
| **Welder (player)** | `player/welder.aseprite`, `welder.png` + `.json` | Frames `stand` and `weld`. The sky, the railing behind the legs, the welding machine and the sparks were removed. For `stand`, the reaching arm was taken away and a hanging front arm painted from their own back arm |
| **Engine room** (whole-room back wall with its pipes and gauges) | `rooms/engine_room.aseprite`, `.png` | 246 × 88. The baked-in sparks and steam were removed and painted over. The welding machine's edge at the bottom left is still there |
| **Hammock room** (living room) | `rooms/hammock_room.aseprite`, `hammock_room_wall.png`, `_props.png`, `_lamp_glow.png`, `hammock_room.png` | 77 × 75. Layers: `wall`, `props` (the hammock and two pictures, lifted off), `lamp_glow` (the ceiling lamp's light). The wall behind the hammock was painted in, though a few marks remain |
| **Deck and railing** | `rooms/deck_railing.aseprite`, `deck_railing.png`, `deck.png`, `railing.png` | 48 × 31. Layers `deck` and `railing`, with the sky removed between the bars. The deck strip repeats along the ship |
| **Pipe** | `pipes/pipe.aseprite`, `pipe.png` + `.json` | The concept's own pipe colours: a slice across its copper pipe, run along 48 px cells. Frames: across, up and the 4 corners. About 10 px thick |
| **Wheel** | `controls/wheel.aseprite`, `wheel.png`, `wheel_in_use.png` | 36 × 34. The top half is from the concept. The lower half is hidden behind the console there, so it's mirrored. Layer `in_use` (hidden) puts teal on the handle pegs |
| **Gauge** | `controls/gauge.aseprite`, `gauge_face.png`, `gauge_needle.png` | 13 × 13, from the engine room. The baked-in needle was painted out, and the needle redrawn on its own layer so the game can turn it |
| **Valve** | `controls/valve.aseprite`, `valve_body.png`, `_handle.png`, `_in_use.png`, `_shut_mark.png` | The concept has no clear valve, so this one is built from concept parts: a small handwheel (the ship's wheel, shrunk) on a fitting in the concept pipe's colours. Layers `body`, `handle`, `in_use` (hidden), `shut_mark`; frames `open`, `shut` |
| **Test** | `../test/scale-test-cut.aseprite` + `.png` + `@2x`; `../test/scale-test-scene-cut.aseprite`, `scene-cut.png`, `@2x`, `@3x` | The scene keeps every part on its own layer. The valve's `in_use` is on, because the welder is turning it |

**Checks:**
- **The plugin's `validate`:** every piece is clean. The sheet's one "error" is its label lettering.
- I compared everything by eye with the concept at 1×, 2× and 3×. Nothing has been tried in Godot.

**What the concept pictures don't show, so it would need new concept images from Steve:**
- **The player's moves:** walking, running, climbing, jumping, carrying and every other pose. The concept has one
  pose only (welding), and only from one side. A character sheet (turnaround plus a walk cycle) at the same style
  would let them be cut the same way.
- **The wheel's stand and the lower half of the wheel** (the scene uses a stand made from deck wood).
- **A real valve, a crank with dial, the winch, the scoop, the tank, the boiler and the forge.**
- **Room sizes:** the concept's rooms are all different sizes (the engine room is 88 px tall, the hammock room 75 px).
  They don't fit one storey height, and they're single pictures, so they can't be resized. Rooms of other sizes, or
  the forge, hold and workshop on their own, would need their own concept pictures, or the 96 px storey dropped.
- **Pipe pieces:** the concept's pipes are painted into the walls, so there are no clean T-joins, ends, burst pipe,
  wrapped inside pipe or pass-through collars to cut.
- **Hull sections, sails, balloons, crates** are in the pictures, but overlapped by other things. I haven't cut those
  yet; they're for the next round if this method is approved.
- **Clean versions without effects:** the engine room has sparks and steam painted in. Removing them leaves smudged
  patches (left of centre). A version of the picture without effects would cut cleaner.

---

# Style 2 (hand-drawn, kept for comparison)

## Style 2 (2026-12-02): Steve said "much closer", but too stick-like and grid-like
Steve approved the scale but said the first test "still looks too Mario Bros, and not like my concept art yet". So
the scale-test pieces were redrawn in a second style. **Look at `test/scale-test-style2@2x.png`:** it puts Steve's
concept art (shrunk so its figure is 48 px, like ours) above the old and new versions, then a 2× close-up of all three,
then every new piece. The new pieces are in **`style2/`**. Style 2 follows [Steve's style guide](../../docs/art/style-guide.md)
(Ghibli-inspired sci-fi, a ship in disrepair, air you can't breathe). The first version further down is kept as it was. Nothing
from the rest of the list has been drawn.

**What changed, and why:**
- **Colours:** a new palette of 105 colours (`style2/palette/gasp-style2.gpl`), sampled from the concept art.
  - Dusty browns, grey-green iron, faded canvas, rust and muted copper, all at low saturation.
  - Weathered **bronze** on flanges and the valve body. The test sky goes from slate-indigo to muted teal, with a
    warm terracotta cloud band low down.
  - The only bright colours are lamp light and the teal "in use" paint. That teal is clean and saturated, so it
    stands out from the sky's muted teal, as the guide asks.
- **Outlines:** dark and warm, never black. Each shape's edge is the darkest shade of its own colour (cool colours such
  as iron and khaki take a warm dark brown instead), a step lighter and broken
  in places on the lit top-left side. Inside a shape, parts are separated by shading, not lines.
- **The player:** slimmer and more grown-up. They're still 48 px tall, but now with a head about a sixth of the
  height, long legs and narrow shoulders.
  - Still the aviator: leather cap with goggles pushed up, long auburn hair, faded red scarf.
  - They now wear a khaki flight suit, like the concept figure, with a leather chest strap, gloves, a belt pouch,
    knee pads and tall boots.
  - **The air isn't breathable,** so they wear a respirator: an iron mask over nose and mouth with a bronze filter,
    and a ribbed tube over the shoulder to a small bronze air tank on the back.
  - The hair and the breathing gear are their own layers. The game can sway the hair like the scarf, and choose when
    the gear is worn.
- **Worn surfaces:**
  - **Living-room boards:** 6 tiles, with boards in three tones (brown, grey and red-brown), plus a water stain and a
    tin patch.
  - **Engine-room iron:** 9 tiles, with plates of different sizes (one big plate made of 4 tiles), rivet rows, a vent
    grille, a mismatched rust-red plate welded on as a repair, and a soot-blackened plate. All of them have rust
    streaks and grime in the corners.
  - **Wall decals:** a pinned paper, a small gauge, a grime corner and a soot smear.
  - **Soot:** in the scene, lamp smoke has blackened the wall above each lamp.
  - **Deck:** 7 tiles, with planks in different tones, a riveted iron strip, rusty nails and a patched tile.
- **Light:** the scene shows warm lamp light falling off into dark corners.
  - This is done by shading each pixel up or down a step depending on how far it is from a lamp. In the game, a Godot
    light would do the same job.
  - The tiles themselves are evenly lit, so they still tile. Cold and warm versions are kept as before.
- **Small detail:** rivets, bolts, nails, straps, the gauge, paper notes, the vent grille and patina spots on the
  copper.
- **Steve's answers from the scale test, now drawn:**
  - **Teal only while you're using something.** The valve's handle is plain iron with worn leather grips. A separate
    `in_use` layer (hidden by default) paints the grips teal while the player turns it. In the scene the player is
    turning the valve, so it's on.
  - **Inside pipe is wrapped and runs high** (`pipes/pipe_inside`): faded canvas lagging with iron clamps, 12 px thick.
    It has no burst state, because inside pipe is safe from storms.
  - **Outside pipe stays bare copper at waist height** (`pipes/pipe_outside`), now with all 4 corners.
  - **Boards in living rooms, iron in the engine room.** The engine room's posts are iron too.
  - **Warning stripes are dull ochre,** and the jagged break still shows the shape.

| Piece | Files in `style2/` | Layers, frames and states |
|---|---|---|
| Player | `player/player.aseprite`, `player_sheet.png` + `.json`, `player_preview.gif` | Layers `back_arm`, `hair`, `legs`, `body`, `scarf`, `breather`, `hat`, `front_arm`. Tags `idle` (4), `walk` (8), `reach_forward` (1) |
| Living-room wall | `rooms/back_wall_boards.aseprite`, `_cold.png` / `_warm.png` + `.json` | Frames `boards_a` to `boards_d`, `boards_stain`, `boards_patch`. Layers `cold`, `warm` |
| Engine-room wall | `rooms/back_wall_iron.aseprite`, `_cold.png` / `_warm.png` + `.json` | Frames `plate_big_tl`, `_tr`, `_bl`, `_br` (one 32 px plate), `plate_small`, `plate_rivet_row`, `plate_vent`, `plate_repaired`, `plate_sooty` |
| Wall decals | `rooms/wall_decals.aseprite`, `.png` + `.json` | Frames `paper`, `gauge`, `grime_corner`, `soot` |
| Deck and floor | `rooms/deck.aseprite`, `.png` + `.json` | Frames `plain_a`, `plain_b`, `plain_c`, `scuffed`, `patched`, `ring_socket`, `end_cap` |
| Tie-down ring | `rooms/tie_ring.aseprite`, `.png` | — |
| Room post | `rooms/room_post.aseprite`, `.png` + `.json` | Frames `wood` (living rooms) and `iron` (engine room, forge) |
| Railing | `rooms/railing.aseprite`, `.png` + `.json` | Frames `whole`, `end_post`, `snapped_left_side`, `snapped_right_side` |
| Outside pipe | `pipes/pipe_outside.aseprite`, `.png` + `.json`, plus `_laid_stripe`, `_start_ring`, `_lay_outline` | Frames: across, up, the 4 corners, open end up, burst (3). Layers `pipe`, `burst`, `laid_stripe`, `start_ring` (hidden), `lay_outline` (hidden) |
| Inside pipe | `pipes/pipe_inside.aseprite`, `.png` + `.json`, plus `_laid_stripe`, `_lay_outline` | Frames: across, up, the 4 corners. Layers `pipe`, `laid_stripe`, `lay_outline` (hidden) |
| Valve | `controls/valve.aseprite`, `valve_body.png`, `valve_handle.png`, `valve_in_use.png`, `valve_shut_mark.png` (each with `.json`) | Frames `open`, `shut`. Layers `body`, `handle`, **`in_use`** (hidden: teal grips, shown only while turned), `shut_mark` |
| Palette | `palette/gasp-style2.gpl`, `palette.aseprite`, `gasp-style2-palette.png` + `@4x` | 105 colours in named ramps |
| Test | `../test/scale-test-style2.aseprite` + `.png` + `@2x.png`; `../test/scale-test-scene-style2.aseprite`, `scene-style2.png`, `@2x`, `@3x` | The scene keeps every part on its own layer, including `valve in_use` |

**How it was made and checked:**
- **Drawn headless,** as before: the pixels come from the scripts in `_scripts/` (`style2.mjs`, `player2.mjs`,
  `scene2.mjs`, `stage2.mjs`), and the Aseprite AI Artist tools build, save and export every `.aseprite` file.
- **The plugin's `validate`:** every piece is clean.
  - The comparison sheet's one "error" is its label lettering.
  - The palette has more than the 32 colours the checker suggests, which is expected for a whole game's palette.
  - The checker notes that some outlines change colour part-way round. That's on purpose: the outlines are broken by design.
- **I compared it by eye with the concept art at the same scale.** I didn't run `pixel-critic` this time.
- **The concept crops on the sheet are averaged down,** so they're a guide to colour and detail, not exact pixels.
- **Not tried in Godot.**

**Still open, for Steve to judge:**
- The player's khaki is close to the iron wall's grey-green, so in the engine room they stand out mostly by their
  outline, scarf and hair. If that's too weak, the iron could go a step darker, or the suit a step warmer.
- The face is still tiny (about 4 px of profile), and the mask now covers half of it. Should the goggles also come
  down over the eyes outdoors? That would read even more as "you can't breathe here", but hide the face entirely.
- The walk is still made by moving the legs' joints, not drawn frame by frame.
- The lamps are a scene prop only: the hanging lamp is a later piece on the list.

**Running the scripts:**
1. Convert the concept art to PNG:
   `Aseprite -b docs/direction/reference-1-vessel.jpg --save-as <stage>-style2/ref1.png`, and the same for
   `reference-5-chemistry.jpg` as `ref5.png`.
2. Run `node stage2.mjs`.
3. Start the relay (`node daemon.mjs`). Then run
   `MANIFEST=<stage>-style2/manifest.json GASP_STAGE=<stage>-style2 node push.mjs`.

`<stage>` is `GASP_STAGE`, which defaults to `gasp-art-stage` in the system temp folder. Set `ASEPRITE_AI_ARTIST` to the
package folder of a working copy of the server, or the scripts run it through `npx`. No script points at a scratch
folder any more.

---

# The first version (style 1, kept for comparison)

This is the start of the art collection from [the art list](../../docs/art/asset-list.md). **So far it's only the scale
test** (items 1–3 of the list's "Draw these first"). Steve needs to see and approve the scale, the grid and the look
before the rest is drawn.

![scale test](test/scale-test@2x.png)

- **Look first:** `test/scale-test@2x.png` (the whole sheet) and `test/scene@3x.png` (the scene alone, bigger).
- Made by Art C on 2026-12-02 with **Aseprite AI Artist, in headless mode**: a background copy of Aseprite, not Steve's
  open window. The PM agreed to this because the add-on wouldn't connect to the open window (details below). The files
  are ordinary `.aseprite` files with named layers, the same as if they'd been drawn in the window.
- No PixelLab and no OpenPixel were used, and nothing was uploaded.

### What's on the test sheet
- **The scene:** a cut-away room (back wall, posts, roof, floor), the open deck with railing and a snapped gap, a pipe
  run along the back wall, the valve, plain rope and a cleat, and the player three times: reaching for the valve,
  standing, and walking.
- **Every piece on its own,** at 1×.
- **The same room and pipe at 1×, 2× and 3×,** so you can judge how the player sits against the room and pipe at each
  zoom.
- **The shared palette.**

### The pieces

| Piece | List item | Files | Size | Layers, frames and states |
|---|---|---|---|---|
| **Player** (aviator) | 7. The player: idle, walk, one reach pose | `player/player.aseprite`, `player_sheet.png` + `.json`, `player_preview.gif` | 48 × 48 frames; the player is 47 px from cap to sole | Layers `back_arm`, `legs`, `body`, `scarf`, `hat`, `front_arm`. Tags `idle` (4 frames, with a blink), `walk` (8), `reach_forward` (1). Faces right; flip for left |
| **Back wall tiles** | 1. Back wall tiles | `rooms/back_wall.aseprite`, `back_wall_cold.png` / `back_wall_warm.png` + `.json` | 16 × 16 each | Frames: `plank`, `plank_seam` (use now and then so long walls don't look striped), `iron_plate`. Layers `cold` (greyer and darker) and `warm` (the home warmed up). Both stay darker than anything in front of them, so the player stands out |
| **Deck and floor tiles** (the roof uses them too) | 1. Floor and deck tiles; Roof | `rooms/deck.aseprite`, `deck.png` + `.json` | 16 × 16 | Frames: `plain`, `plain_b` (nails moved, so a long deck doesn't show a grid), `scuffed`, `ring_socket`, `end_cap`. The walk surface is the top 3 px; the rest is the slab edge |
| **Tie-down ring** | 1. Shelf, rack and tie-down ring | `rooms/tie_ring.aseprite`, `tie_ring.png` | 8 × 8 | Layer `ring_free`. Stands on the deck's `ring_socket` tile |
| **Room post** | 1. Room frame | `rooms/room_post.aseprite`, `room_post.png` | 16 × 80 | Layer `post`. Thin (6 px of timber) so it can be drawn in front of the player without hiding them. It fills the 80 px between floor and roof |
| **Railing** | 1. Railing | `rooms/railing.aseprite`, `railing.png` + `.json` | 16 × 32 | Frames: `whole`, `end_post`, `snapped_left_side`, `snapped_right_side`. The snapped ends have yellow and black warning stripes **and** a jagged broken shape. The gap between them is just no tiles |
| **Pipe** | 4. Straight, corner, end cap and open end, burst, brass stripe, being laid | `pipes/pipe.aseprite`, `pipe.png` + `.json`, `pipe_laid_stripe.png`, `pipe_start_ring.png`, `pipe_lay_outline.png` (each with `.json`) | 48 × 48 cells; the pipe is 10 px thick, centred | Frames: `straight_across`, `straight_up`, `corner_left_up`, `open_end_up`, `burst` (3 frames: bulge, split, peeled open). Layers `pipe`, `burst` (drawn over a straight), `laid_stripe` (pipe the player laid), `start_ring` (on the open end: "you can carry on from here"), `lay_outline` (hidden: a one-colour version for "being laid", for the game to tint) |
| **Valve** | 4. Valve (the usable piece) | `controls/valve.aseprite`, `valve_body.png`, `valve_handle.png`, `valve_shut_mark.png`, `valve_handle_plain.png` (each with `.json`) | 24 × 24 | Frames `open` (handle along the pipe) and `shut` (handle across, plus a red cross). Layers `body`, `handle` (teal, the usable look), `handle_plain` (hidden: plain iron, only for comparing), `shut_mark` |
| **Cleat and rope** (plain rigging, for comparing) | 3. Rope; Rope fittings | `rigging/cleat.aseprite` + `.png`, `rigging/rope.aseprite` + `.png` | Cleat 16 × 8; rope 4 × 8, repeats up and down | One layer each |
| **Shared palette** | — | `palette/gasp.gpl` (load it in Aseprite or anywhere), `palette.aseprite`, `gasp-palette.png`, `gasp-palette@4x.png` | 60 colours | Named ramps: ink, wood, cold wood, iron, copper, brass, canvas, red, skin, hair, trousers, lamp glow, **usable teal**, sky (test background only), warning yellow, glass |
| **Test sheet and scene** | "Draw these first" 1–3 | `test/scale-test.aseprite`, `scale-test.png`, `scale-test@2x.png`; `test/scale-test-scene.aseprite`, `scene.png`, `scene@2x.png`, `scene@3x.png` | Sheet 816 × 812; scene 432 × 160 | The scene file keeps every part on its own layer (`sky (test only)`, `back_wall`, `pipe`, `valve`, `deck_and_roof`, `railing`, `rigging`, `players`, `room_posts`, `start_ring`) |

Every sprite sheet's `.json` atlas lists the frames, their timings, the tags and the layers, for Godot to read.

### Defaults I used (Steve can change any of these)
I used the art list's proposals wherever a question is still open:
- **Player 48 px tall** (Steve's choice). It's drawn 47 px from cap to sole in a 48 × 48 frame, so the feet are on the
  bottom row.
- **Grid (Q2):** rooms on **16 px tiles**, pipe on **48 px cells** (3 tiles, about one player tall). Pipe cells line up
  with the tiles, so pipe always meets walls and floors cleanly.
- **Storey (Q3):** **96 px** floor to floor: a 16 px floor slab and 80 px of headroom. Rooms are one fixed height, so
  they stack.
- **Rooms cut away (Q4):** no front wall. Only the thin posts are drawn in front.
- **Inside or outside pipe (Q7):** only one look so far: **bare copper with brass flanges and iron bolts.** I haven't
  drawn the wrapped "inside" pipe yet. Pipe the player laid gets the **brass stripe**, as in version 4.
- **Pipe height:** the test pipe runs along the back wall at **waist height** (the bottom pipe cell of the room), so the
  player walks in front of it.
- **Palette (Q7):** one shared palette, taken by eye from the concept art: warm wood, cool iron, copper, brass, cream
  canvas, warm lamp light inside, cool sky outside.
- **The "you can use this" look** (from Steve's notes on version 4): **teal enamel paint** on the part you grab, with a
  bright top edge. Nothing else on the ship uses teal, so it stands out from wood, iron, copper, brass and rope. The
  valve shows it, with a plain iron valve beside it for comparison. The pipe's "start here" ring uses the same teal,
  because you can act there too.
- **Player (Q8):** the **first pass's aviator** (leather cap with goggles, red scarf, cream shirt, brown vest), redrawn
  at 48 px. The red scarf is a separate layer, so the game can make it trail in the wind.
- **Light:** from the top left on everything, with a 1 px dark outline on things that stand out (the player, pipe,
  railing, valve, posts). Tiles have no outline, so they join without seams.
- **Warm and cold rooms (Q12):** drawn as two full versions of each wall tile (`cold` and `warm` layers), not as a
  see-through glow over the top. Lamps and glow will brighten things further later. Both are full colour, so they stay crisp, and the game can fade from one to the other.
- **Damage (Q16):** as overlays. The burst pipe is a layer over a normal straight piece.
- **Turning and swinging (Q15):** drawn once, for the game to move. For example, the valve handle is its own layer.

### Questions for Steve
1. **Scale:** does the 48 px player look right against a 96 px storey and 48 px pipe cells? (See the 1×, 2× and 3×
   panel.)
2. **The "you can use this" colour:** teal enamel stands out clearly here. Is teal right, or would you prefer another
   colour (red enamel, for example, like real valve handles, though that's closer to the copper)? Should it also get a
   slight glow the game can pulse?
3. **Pipe size and height:** a 10 px pipe at waist height crosses the player's middle. Is that OK, or should pipe be
   thinner, or run higher on the wall (like overhead pipes)?
4. **Who is the player?** I kept the aviator. A goggled welder like the concept art's would also suit the forge, and
   version 4's sailor is easier to spot from far away (yellow raincoat). Tell me which you prefer.
5. **The room look:** the wall is warm horizontal boards with an iron skirting row. Is that the right feel, or would
   more iron (like the concept art's engine room) be better?
6. **Warning stripes:** the snapped railing has yellow and black stripes, as the list asks. The critic felt they compete
   with the teal "you can use this" look. Keep them, or make them dull?
7. **Wrapped "inside" pipe (Q7):** should inside pipe look wrapped (lagged), as the list proposes? I'll draw it next if
   so.

### What I couldn't do or check
- **Drawn headless, not in Steve's window.** The app's built-in Aseprite link fails because the plugin's installed copy
  is missing a package (`ajv-formats` in `~/.claude/plugins/cache/aseprite-ai-artist/aseprite/0.8.5/node_modules`). The
  npx copy works, and I ran that myself. But the add-on in the open Aseprite window never joined, even after I brought
  the window to the front twice. It may be waiting on a permission dialog there. I didn't touch the window.
- **How it was drawn:** I drew each piece as pixels in a small script, checked it by eye at 3–8×, and then the Aseprite
  tools built every `.aseprite` file (layers, frames, tags, palette), saved it and exported it. The scripts are in
  `_scripts/` (paths are now worked out from that folder; see "Running the scripts" above).
- **Checks run:** the plugin's `validate` on every file. Everything is clean apart from style notes:
  - Tiles and pipe ends are left open on purpose, so they join their neighbours.
  - The test sheet's one "error" is its label lettering, which the checker counts as stray pixels.
- The plugin's `pixel-critic` agent reviewed the exported pictures. It couldn't open the files live, because the
  plugin's link is broken in this session. It scored the first version **6/10** (player 5, room tiles 6, railing 7,
  pipe 7, valve 8) and said **the teal "you can use this" look reads clearly.** I then fixed what it raised:
  - The player got lost against the wall. The cap is now a step lighter, and the warm wall a step darker.
  - The ear flap made the head a blob. It's smaller now.
  - The walk was a shuffle. The stride is longer and the passing foot lifts higher.
  - The pipe flanges merged with the posts' iron bands. They're brass now.
  - The deck nails made a grid. There's a second deck tile, and the wall has fewer grain marks.
  - The rope vanished against the sky. It's darker now.
  - The shut cross was tiny. It's bigger now.

  The critic hasn't looked again since the fixes. I checked them by eye at 1–3×.
- **Still to improve (later, not blocking the scale decision):** the face is small (about 4 px of profile) and the
  goggles carry most of the character. The walk is still simple, made by moving the legs' joints rather than drawn
  frame by frame. The first burst frame reads more like a joint than damage.
- **Not tried in Godot,** and not next to the version 4 game.
- **Not drawn yet,** because they're outside the scale test: the climb, run, jump and other player moves, the other
  reach poses, other wall decals, the door, the lamp, the hull, and everything else on the list.
