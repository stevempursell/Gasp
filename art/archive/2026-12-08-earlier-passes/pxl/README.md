# Art E: the main loop in pxl

Every pixel here is placed by code with the pxl skill (`.claude/skills/pxl-pixel-art/`). There are no AI image tools and
no pixels from the reference pictures. The style follows Steve's style sheet (reference 8) and
`docs/art/style-guide.md`.

**Status (2026-12-07):**
- Step 1, the scale test, was accepted. Pipe stays on 16 px cells, and a storey is 96 px.
- Step 2 is drawn: the player's moves, the hull and hold, the tank, the boiler, the balloon and burner, the crate kit,
  the controls, the winch and hook, and the drone.
- **The concept pass** (towards Steve's end goal, references 6 and 9, and the character guide, reference 11) is drawn:
  - more shades;
  - a layered storm sky;
  - the wear kit and the clutter kit;
  - restyled balloons with a burner flame;
  - a mast and sails;
  - the player redrawn with three swappable heads;
  - effects;
  - a rebuilt overview (a cutaway with the wheelhouse, engine room, bedroom, hold and workshop);
  - a salvage scene.
- Nothing is committed.

## Rebuild

Run from this folder:

```
node ../../.claude/skills/pxl-pixel-art/bin/pxl.js build all.px.js --godot
node ../../.claude/skills/pxl-pixel-art/bin/pxl.js lint all.px.js
node ../../.claude/skills/pxl-pixel-art/bin/pxl.js build overview.px.js --scale 2
node ../../.claude/skills/pxl-pixel-art/bin/pxl.js build kits.px.js --scale 2
node ../../.claude/skills/pxl-pixel-art/bin/pxl.js build scale_test.px.js --only scale_test
```

- **`all.px.js`** builds every game piece in about 3 seconds. `--godot` writes a Godot 4 `SpriteFrames` `.tres` beside
  every animation strip, and beside `player.png` (the sheet of all the player's moves, one animation per move). To build
  straight into the game, add `--out <res folder>`.
- **The overview and the salvage scene** build in a few seconds. Every animation in them is held on one frame,
  because a scene's length is the least common multiple of all its animations, and a big scene runs out of memory.
- **`kits.px.js`** builds a contact sheet for each concept-pass kit (sky, wear, clutter, balloons, sails, player,
  effects, extras) into `out/_preview/`.
- **Every file includes `palette.px.js`.** Files that include each other share one scope in pxl, so each file's body is
  wrapped in `{ }`.

## Files

| File | What's in it |
|---|---|
| `palette.px.js` | **The shared palette.** It clears pxl's default colours, so a key that isn't on the sheet stops the build |
| `player.px.js` | The player and its moves, with three heads; sheets `player`, `player_mask`, `player_helmet` |
| `deck.px.js` | Floor, back wall, room post, railing |
| `pipe.px.js` | Pipe straights, corners and the valve |
| `hull.px.js` | Stern, bays (closed and open), bow, hold light |
| `tank.px.js` | The heat tank |
| `boiler.px.js` | The boiler |
| `balloon.px.js` | Balloon envelope, stripes, load ring; burner |
| `crates.px.js` | Crate kit and loose items |
| `controls.px.js` | Ship's wheel, burner crank with dial, scoop (mouth, hose, lever) |
| `winch.px.js` | Winch, rope, hook; drone |
| `sky.px.js` | **The sky set,** as parallax layers: back gradient, planet, far, storm, mid and near clouds, mist, lightning |
| `wear.px.js` | **The wear kit:** riveted plates, holes, rust streaks, moss, tarps and canvas, rope, mismatched planks |
| `clutter.px.js` | **The clutter kit:** hammock, tools, wall pipes and gauges, lamp and glow, shelf things, maps, papers, teal screen |
| `sails.px.js` | Mast, spar, sails (full, slack, torn, reefed) |
| `effects.px.js` | Sparks, steam puff, the drone's light cone |
| `extras.px.js` | Blank name sign, wheelhouse window, salvage crane (post and boom), the wreck |
| `parts.px.js` | Ladders, crane beam, trolley and pulley, propeller and engine, forge, stores ledger |
| `kits.px.js` | Contact sheets for the kits above (preview scenes only) |
| `all.px.js` | Includes every piece file (no scenes) |
| `overview.px.js` | **The ship as it might look in play** (`overview`), and the **salvage scene** (`salvage`), built only from the pieces (not game assets) |
| `scale_test.px.js` | The step 1 scale test |
| `out/sprites/`, `out/anims/` | Every piece at 1×. Each animation is a horizontal strip with `.json`, `.gif` and `.tres` |
| `out/scenes/` | `overview.png`, `salvage.png`, `scale_test.png` and the kit sheets at 1× |
| `out/_preview/` | Upscaled previews: `overview.png` and `salvage.png` at 2×, the kit sheets (`skyv`, `wearv`, `clutterv`, `balloonv`, `sailsv`, `playerv`, `fxv`, `extrasv`) at 2×, the scale test at 4×, and each piece with a pixel grid |

## The palette

The style sheet's colours, plus in-between shades added in the concept pass (marked **+**), so each material has 4–8
steps. The added shades are blended between the sheet's colours and hue-shifted: shadows go cooler, lights go warmer.
`palette.px.js` holds all of them; a key that isn't there stops the build.

| Key | Hex | Name | Ramp (dark to light) |
|---|---|---|---|
| `k` (and `0`) | `#211717` | Outline | Bottom of the wood, brass, canvas and fire ramps |
| `1 2` **+`6`** `3` **+`7`** `4 5` **+`8`** | `#3B2421 #5D3A29` **`#74462D`** `#8C5333` **`#A2663F`** `#B8784E #D99B6A` **`#EDB98A`** | Rust and wood: deep bark, rich rust, **+dark timber**, warm timber, **+tan**, sunlit wood, weathered oak, **+pale wood / lit skin** | `k12637458` |
| `i c` **+`m`** `b` **+`n`** `z g` **+`o`** | `#2B231D #4E3B2C` **`#644B33`** `#7A5C3D` **`#916F46`** `#A8814F #CFA668` **`#E8C887`** | Brass and copper: dark iron, oxidised copper, **+dull brass**, raw brass, **+warm brass**, tarnished bronze, gilded brass, **+brass glint** | `kicmbnzgo` |
| `N O` **+`p`** `M` **+`q`** `S` **+`V`** | `#1A2238 #2D3D5A` **`#3B506A`** `#4A637A` **`#6B7F91`** `#8E9BA8` **`#B4BCC2`** | Iron and slate sky: indigo storm, cloud shadow, **+deep slate**, muted slate, **+steel**, overcast sky, **+pale steel / steam** | `NOpMqSV` |
| **+`t T u U`** | **`#34586A #4F8288 #73AAA4 #9FE0CF`** | **+Teal depth:** cloud shadow, glass, workshop screens. The screens' `U` stays brighter than any sky teal | `OtTuU` |
| **+`Q P G`** `E` **+`F`** `D` **+`H`** | **`#4B3A55 #7A5260 #A9665A`** `#C79E83` **`#E3946A`** `#E8B48D` **`#F6D3AA`** | Warm clouds and sunset: **+mauve shadow, +dusk rose, +clay**, sunset ember, **+peach**, dawn horizon, **+sunlit cloud top** | `QPGEFDH` |
| `h` **+`w`** `v` **+`x`** `s` **+`X W`** | `#40362C` **`#5B4C3B`** `#78644A` **`#8F7A5C`** `#A68F70` **`#C2AD89 #DDCDA9`** | Canvas and salvage: dirty hemp, **+old canvas**, weathered canvas, **+rope**, sunbleached sail, **+light canvas, +bleached canvas** | `khwvxsXW` |
| `R` **+`B`** `r` **+`C`** `y` **+`Y`** | `#A3392E` **`#B04E2B`** `#E85040` **`#E0783A`** `#F2A83B` **`#FFE3A3`** | Signals and fire: dark signal red (added in step 1), **+ember / rust streak**, health red, **+flame orange**, steam yellow, **+white-hot** | `kRrCyY` |
| **+`e f j`** | **`#3E4A2E #5E6B36 #8A9250`** | **+Moss** on wrecks and old wood | `iefj` |
| **+`I J K`** | **`#4B4845 #74706A #A39E94`** | **+Old iron** (polish pass): warm, dull greys for patch plates, less blue than the slate ramp | `kIJK` |
| **+`L l`** | **`#A99AD6 #F2EEFF`** | **+Lightning** glow and core | `QLl` |

The old key `a` (a second near-black) was removed: it was too close to `i`.

**What each material uses:**
- **Wood and copper pipe:** `1 2 6 3 7 4 5 8`.
- **Brass:** `c m b n z g o`.
- **Iron** (boiler, crank post, winch frame, plates, hook, helmet): `N O p M q S V`.
- **Canvas** (balloon, sails, tarps, rope, pack): `h w v x s X W`.
- **The player's coat:** tan wood `3 7 4 5`; trousers slate `N O p M q S`; skin `4 5 8`; hair brass-brown `c m b n`.
- **Sky:** `N O p t` behind, teal `t T u` and mauve `Q P` in cloud shadows, `G E F D H` on the sunlit sides.
- **Heat and fire:** `B C y Y`, with teal `u U` at the burner flame's root.

**Usable handles** are red (`r`/`R`) or carry a yellow mark, so they stand apart from the ship. The teal "in use"
highlight is left to the game.

**Outlines:**
- Characters and props use selective outline, or hand-drawn lines in `k`.
- Tiles have no automatic outline, because they join edge to edge.

**Light:** always from the top left.
- The pipe, the tank, the boiler, the hull curves and the balloon use small shaders. Each one works out a surface's
  light and snaps it to a palette ramp, so round things are lit the same way everywhere.
- Nothing has random noise.

## Grid and standard heights
- **One 16 px grid for everything.**
- **"Walk line"** means the top edge of a floor tile, where feet and machines stand.
- **One storey** is 96 px: a 16 px floor and 80 px of headroom. That's why machines are at most 80 tall.
- **The standard pipe height:** the pipe's axis is 40 px above the walk line, so a pipe cell sits at walk line − 48.
  The scale-test valve, the tank's ports and the boiler's stubs all use it.

## The pieces

| Piece | Size | Foot point, pivot or snap | Layers and states |
|---|---|---|---|
| **Player** `player_idle`, `_walk`, `_climb`, `_carry_idle`, `_carry_walk`; the same moves as `player_mask_*` and `player_helmet_*` | 32 × 48 a frame | Foot point (16, 48): stamp at walk line − 48. Faces right; flip for left. **Carry hand point (29, 21):** the held crate's bottom-front rests there, one row lower on dipped frames | After reference 11: tan coat with a stand-up collar and brass buckles, grey patched trousers, tall buckled boots, chunky gloves, a big pack with an orange bedroll. **Three heads on one body:** bare (`player`), iron mask (`player_mask`), steel helmet (`player_helmet`). The three sheets have the same frames and timing, so swapping the head = swapping the SpriteFrames (or the animation prefix) mid-move. idle 4 frames at 3 fps, with a blink; walk 8 at 10 fps; climb 4 at 6 fps; carry idle 2 at 2 fps; carry walk 8 at 9 fps. The climbing hand goes up in front of the face, never across it. `head_bare`, `head_mask`, `head_helmet` (14 × 14 + outline) are the heads alone, for menus |
| `deck_floor_a`, `_b` | 16 × 16 | Walk line = row 0 | Mix them |
| `wall_planks_a`, `_b`, `_c` | 16 × 16 | Room inside | Use mostly `c` |
| `room_post` | 16 × 80 | Between the roof slab and the walk line | — |
| `rail`, `rail_end` | 16 × 32 | Stamp at walk line − 32. The end is right-handed; flip x for a left end | — |
| `pipe_straight_h`, `_v`; `pipe_corner_lb`, `_rb`, `_lt`, `_rt` | 16 × 16 | Axis on the cell's centre; 8 px pipe; brass flange on each edge it leaves through | Corners are named by the edges they join. No burst piece yet |
| `valve_body` + `valve_wheel` | 16 × 16 each | The wheel is the handle: same origin, **pivot (8, 8)** | — |
| `hull_stern` | 80 × 112 | Every hull piece hangs from the row under the deck tiles (walk line + 16). **Propeller mount (44, 100)**. Joins a bay on its right | — |
| `hull_bay`, `_porthole`, `_patch` | 48 × 112 | Straight seams both sides; repeats | 3 variants, so a long hull doesn't repeat |
| `hull_bay_open` | 48 × 112 | The cutaway over the hold. **Hold walk line at row 80**; one rib on its left edge | — |
| `hold_light_shaft` | 48 × 80 | Same origin as an open bay | One-colour shape, for a Godot light texture or an additive overlay. The overview shows it as a light layer |
| `hull_bow` | 96 × 112 | Joins a bay on its left. **Scoop hose collar (70, 72)** | — |
| **Tank** `tank_back` → `tank_fill` → `tank_shell` → `tank_glow` | 64 × 80 | Stands on the walk line. **Pipe ports:** both sides, axis y 40, so pipe cells go at x −16 or x 64, y 32 | `tank_fill` is cropped from the top for the level, or use `tank_fill_levels` (6 frames, empty to full). `tank_vent_shut` and `_open` are 16 × 8, at (24, −6) |
| **Boiler** `boiler_firebox` → `boiler_fire` → `boiler_body` → `boiler_cracks` → `boiler_door_shut`/`_open` → `boiler_glow` | 48 × 64 | Stands on the walk line. **Pipe stubs:** axis y 24, both sides. **Gauge centre (24, 17)** | `boiler_cracks`: 3 frames, worst to nearly mended. `boiler_needle`: 11 × 11, pivot (5, 5), points up |
| **Balloon** `balloon_envelope` + `balloon_stripes` + `balloon_ring` | Envelope 160 × 176; ring 32 × 16 at (64, 160) | **The ring's centre stays at (80, 168) in every frame.** Ropes tie to the ring's corner eyes | Envelope and stripes: 5 frames (limp, sagging, half, full, over-full). Patched canvas: the gores are different old canvas tones, four stitched patches (mauve, teal, moss, light canvas), and a rope net over all of it. **Recolour the stripes per side:** they use the wood ramp; the patches and net stay put. The overview swaps the right one to slate |
| `burner`, `burner_broken`, `burner_glow` | 48 × 24 | Under the ring. Pipe socket on the left, axis y 16 | — |
| `burner_flame` | 48 × 40 | Stamp at (burner x, burner y − 37): its base row 39 sits on the burner's mouth | 6 frames at 12 fps: the flame flickers taller and shorter, teal at the root |
| **Crates** `crate_small_*` (32 × 32), `crate_wide_*` (48 × 32), `crate_big_*` (48 × 48, iron-banded, heavy) | as named | Bottom row on the floor; **hook point (w/2, 0)** | `_back` → item → `_front` (slats with gaps) → `_lid` or `_lid_open` (3 frames: prise, lift, lean; its canvas is 12 px bigger, at origin −12, −12) → `_handle` (the rope grips: the part the game lights up) |
| `item_apples`, `_bottles`, `_books`, `_fish`, `_scrap` | 16 × 16 | Inside a crate at (8, 12), or loose | — |
| `helm_stand` + `helm_wheel` | 48 × 64 and 48 × 48 | The wheel's **pivot (24, 24)** sits on the stand's hub (24, 22): stamp it 2 px above the stand | The yellow handle is the marked spoke |
| `crank_post`, `crank_handle`, `crank_needle`, `crank_heat_arc` | 32 × 64; 32 × 32; 11 × 11; 32 × 64 | **Handle pivot (16, 16)** on the axle (16, 38). **Needle pivot (5, 5)** on the dial (16, 11) | Heat arc: 6 frames, cold to hot |
| `scoop_mouth_open`, `_stowed`, `_shut`, `_broken`, `_glow` | 48 × 48 | Hose joins at the left edge, axis y 24 | Open (deployed), stowed (flap folded), shut (big red cross), broken (dented) |
| `scoop_hose` | 16 × 16 | Axis y 8; repeats; the game bends a chain | — |
| `scoop_lever_base` + `scoop_lever` | 24 × 48 | Lever pivot (8, 38) | Lever: 3 frames: up (reeled in), middle, down (lowered) |
| `winch_base` + `winch_drum` + `winch_crank` | 48 × 48 each | Same origin. Drum axle and **crank pivot (24, 26)**. The rope leaves the drum at (24, 0) | Drum: 4 frames turning |
| `rope_v` | 4 × 8 | Repeats down | — |
| `hook` | 16 × 24 | The rope ties on at (8, 0); a load hangs at (8, 21) | — |
| `drone_hover` + `drone_lamp` | 16 × 16 | Centre (8, 9) | 4 frames: the rotor spins and the body bobs. The lamp is its own layer |
| **Sky** `sky_back` 32 × 480 (repeat sideways); `sky_planet` 1024 × 160; `cloud_far` 512 × 192; `cloud_storm` 512 × 256; `cloud_mid` 512 × 224; `cloud_near` 512 × 160; `sky_mist` 512 × 48 | as named | **Every cloud layer and the mist tile sideways** (their billows wrap round the edges), so each can scroll at its own parallax speed | Back to front: back, planet, far, storm, lightning, mid, mist, near. Cloud bottoms are flat, so a layer can sit at the screen's foot |
| `sky_lightning` | 48 × 160 | Bolt from the top | 4 frames at 12 fps, no loop: flicker, strike, fade, afterglow |
| **Wear** `plate_riveted_a` 32 × 16, `_b` 16 × 16, `_c` 16 × 32; `hole_small` 16 × 16, `hole_big` 32 × 24; `rust_streak_a` 8 × 24, `_b` 8 × 40; `moss_clump` 16 × 8, `moss_patch` 32 × 8, `moss_hang` 16 × 16; `tarp_hang` 32 × 32, `canvas_torn` 48 × 24; `rope_coil` 16 × 16, `rope_hang` 8 × 32; `plank_odd_a` 32 × 8, `_b` 48 × 8, `_c` 32 × 8 | as named | Stamps to lay over hull, walls and decks. Rust streaks start at their top row (under a rivet or seam); tarps and canvas hang from their top row (the edge they're pinned to) | — |
| **Clutter** `hammock` 64 × 24 (hooks at (1, 1) and (62, 1)); `tool_board` 32 × 24; `wrench` 6 × 16; `hammer` 8 × 16; `wallpipe_h` 16 × 6, `wallpipe_v` 6 × 16, `wallpipe_corner` 6 × 6; `gauge_small` 10 × 10; `shelf` 48 × 12 (top face row 0); `jar` 6 × 8, `bottle` 4 × 10, `book_stack` 12 × 8; `map_pinned` 32 × 20; `papers` 16 × 12 | as named | Wall and shelf props | — |
| `lamp_hanging` + `lamp_glow` | 12 × 24; 48 × 48 | Lamp hangs from (6, 0); bulb (6, 19). Centre the glow on the bulb (glow at lamp − (18, 5)) | Lamp: 2 frames, flicker. The glow is a warm dither, for a light layer or an additive overlay |
| `screen_teal` | 32 × 24 | Wall screen in a brass frame | 4 frames at 6 fps: the waveform scrolls |
| **Sails** `mast` 8 × 160; `spar` 80 × 6; `sail_full`, `sail_slack`, `sail_torn` 72 × 96; `sail_reefed` 72 × 24 | as named | Mast foot on the walk line. The spar's centre (40, 3) lashes to the mast; a sail hangs at spar + (4, 4), its top row tied along the spar | Full (bellied, lit left), slack (hanging in folds, short at the corners), torn (holes, ragged hem, a loose strip). Reefed = furled under the spar |
| **Effects** `fx_sparks` 24 × 24; `fx_steam` 32 × 32 | as named | Sparks burst from (12, 12); steam rises from (16, 31) | Sparks: 6 frames at 16 fps, no loop. Steam: 8 frames at 10 fps, loop. No outline |
| `drone_light_cone`, `_mask` | 48 × 64 | Apex at (24, 0): stamp at drone centre − (16, −4) or so | Dithered beam for drawing; the one-colour `_mask` for a Godot light texture |
| `name_sign` | 48 × 20 | On the hull side | **Blank,** as asked: the name is left to the player |
| `window_frame` | 48 × 40 | Leave the back wall out behind it, so the sky shows through | — |
| `crane_post` + `crane_boom` | 16 × 48; 80 × 80 | Post foot on the walk line, boom pivot (8, 6) on the post. The boom is drawn raised at 45°; **its foot is (6, 73), the sheave (72, 7)**: the hook rope drops from the sheave | One angle only; a turning boom would need the game to rotate it about (6, 73) |
| `wreck_hulk` | 256 × 240 | Salvage scenes | A tilted, broken, mossy hull with a deckhouse, ribs through the holes and haze on the far end |
| `overview` | 720 × 680 | — | **The whole ship in cutaway** (towards reference 9): a wheelhouse on top (windows, wheel, maps, screen), the engine room (boiler, tank, pipe, valve, wall pipes and gauges), and below deck a bedroom (hammock), the hold (crates) and a workshop (screens, tools). Two balloons with flames, two masts with sails, the storm sky, wear and clutter. The three heads: helmet at the helm, bare on deck, mask in the hold |
| `salvage` | 720 × 480 | — | **Like reference 6:** the crane lowers the hook with a crate towards a mossy wreck, tow lines between, the drone lighting it |
| `scale_test` | 192 × 112 | — | Step 1 |

## How it was made
pxl (the `pxl-pixel-art` skill), drawn as code by Art E on 2026-12-07:
- The player is built from hand-placed part grids (three heads, pack, boots), plus code for the legs, coat and arms.
  That way every move and every head share one body. Art D's welder (`art/pixellab-character/`) was not used; the
  player was drawn fresh from reference 11.
- The clouds come from a shader: billows are merged into one height field, softened, and lit from the top left, then
  snapped to the cloud ramps with an ordered dither.
- The tiles are hand-placed rectangles and lines.
- The round things use small shaders, snapped to the palette ramps.

No pixels come from any reference picture, and nothing is third-party, so the licence entry is just "made from scratch
in pxl".

## Lint
`pxl lint all.px.js`: 113 findings in 190 pieces after the parts were added (104 in the polish pass).
- **82 orphans:** deliberate rivets, nail heads, glints and buckles, plus the clouds' dither seams.
- **20 jaggies:** on curved edges.
- **2 pillow-shading warnings:** the planet's rim and the burner flame's core.
- **No colour-count warnings:** the player is down to about 20 colours a frame.
- No near-duplicate colours.

## Polish pass (2026-12-07)
- **Clouds** (`sky.px.js`): rebuilt as cauliflower cumulus. Big masses carry smaller billows, with sunlit rims on top,
  creases where billows sit on the mass, and undersides that dither away into mist.
- **Hull** (`hull.px.js`): every closed bay, the stern and the bow carry seeded wear:
  - large grey riveted plates in the new old-iron greys;
  - a mismatched plank;
  - rust running from the iron bands;
  - a small hole;
  - moss at the keel.
  The wear kit's plates use the same greys.
- **Wreck** (`extras.px.js`):
  - the side is torn open into a dark inside, with ribs, a sagging inner deck and a tipped crate;
  - broken beams cross the gap and poke out of the broken stern;
  - moss hangs in strands;
  - the belly and the far end sink into shadow.
- **Salvage scene:** the warm cloud band now tiles across, so there's no hard edge.
- **Player:** about 20 colours a frame (was about 32). Neighbouring shades are merged, and the outline is drawn by
  hand from the player's own colours, not pxl's automatic outline.

### Changed for Dev (polish pass)
Nothing: every piece keeps its name, size, pivot and snap points.
- The player frames are still 32 × 48, with the same foot and hand points.
- The `head_*` sprites are still 16 × 16.
- `wreck_hulk` is still 258 × 242 with its outline.

## Missing parts for Dev D (2026-12-08)
In `parts.px.js` (plus the burst pipe and highlight samples in `pipe.px.js`). Contact sheet: `out/_preview/partsv.png`.
**Sprites with an outline grow by 1 px on every side.** The sizes below are the final PNG sizes. Points inside those
sprites are given in the final PNG's pixels.

| Piece | Size | Foot point, pivot or snap | States |
|---|---|---|---|
| `ladder_top` | 16 × 32 | Stamp at (x, upper walk line − 16): the grips curl above the floor; rows 16–31 pass through the floor slab | — |
| `ladder_mid` | 16 × 16 | Repeat down: upper walk line + 16, + 32, + 48, + 64 | — |
| `ladder_bottom` | 16 × 16 | At upper walk line + 80; feet on the lower walk line | — |
| `deck_hatch` | 16 × 16 | A floor tile with the opening; use it in place of `deck_floor_*` where the ladder goes through | — |
| `crane_beam`, `crane_beam_end` | 16 × 16 | The beam tiles sideways; its lower flange is rows 7–9. The end is right-handed with a wall plate; flip x for the left | — |
| `crane_trolley` | 34 × 18 | Stamp at (beam x − 1, beam y + 5): the wheels ride the lower flange. The rope drops from (17, 16) | Slides along the beam |
| `crane_pulley` | 18 × 18 | The rope ties on at (9, 1); the hook hangs from (9, 16); **the sheave centre (9, 8) turns** | — |
| `propeller` | 34 × 50 a frame | **Hub (17, 25)** = the stern's mount (44, 100), so stamp at (stern x + 27, stern y + 75) | 4 frames at 16 fps: face-on, angled, edge-on, angled |
| `propeller_broken` | 34 × 50 | Same hub | One blade snapped off, rust on the other |
| `engine_housing` + `engine_glow` | 48 × 64 | Stands on the walk line. **Drive shaft** leaves the left side, axis y 48. Exhaust stack top at (34, 0) | Glow lights the furnace grille |
| `engine_smoke` | 16 × 24 | At housing + (26, −24) | 4 frames at 6 fps |
| `forge_hearth` + `forge_fire` + `forge_glow` | 50 × 66 (hearth); 48 × 64 (fire, glow) | Hearth: stand on the walk line at x − 1. Fire and glow at the hearth's origin + (1, 1) | Fire: 4 frames at 8 fps |
| `anvil` | 34 × 26 | Stands on the walk line; the work face is row 5 | — |
| `hot_metal` | 16 × 8 | On the anvil at anvil + (9, −1): the bar's bottom row rests on the work face | 3 frames, used as states: white-hot, orange, dull red |
| `forge_bellows` + **`forge_bellows_handle`** | 34 × 18; 24 × 8 | The bellows stands on the walk line beside the hearth (nozzle on its left). **The handle is the use part:** pivot (2, 4) on the bellows' hinge at (29, 5); the red grip is its free end. The game rocks it | — |
| `ledger_desk` + `ledger_book` | 34 × 50; 26 × 14 | The desk stands on the walk line. The book goes at desk + (4, 2) | — |
| **`ledger_ribbon`** + `ledger_ribbon_hilite` | 6 × 12; 8 × 14 | **The use spot:** the red ribbon marker at desk + (21, 11). Its bright outline goes at desk + (20, 10) | — |
| `pipe_burst_h` | 16 × 16 | Same snap as `pipe_straight_h` | Split along the top, peeled lips, scorch |
| `pipe_burst_steam` | 24 × 32 | At (pipe x − 4, pipe y − 28) | 4 frames at 12 fps |
| `pipe_patched_h` | 16 × 16 | Same snap | A canvas wrap held by two iron clamps |
| `valve_wheel_glow_outline` | 18 × 18 | **Sample A:** a bright 1 px outline. Stamp at the wheel's origin − (1, 1); pivot (9, 9), so it turns with the wheel | — |
| `valve_wheel_sparkle` | 24 × 24 | **Sample B:** at the wheel's origin − (4, 4); pivot (12, 12) | 6 frames at 10 fps: three stars run round the rim |

`crane_boom` and `crane_post` from `extras.px.js` stay as the alternative raised boom.

### Changed for Dev
Nothing already in use changed.
