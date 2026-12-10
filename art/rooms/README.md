# Room pieces (2026-12-10)

Seven room families, classes D to A, clean and damaged, plus the empty slot, made by the process in
`docs/progression-proposal.md` ("Making it: the art"). Finished pieces are in
`prototypes/playable-ship/pictures/rooms/`; this folder holds the sheets and the scripts that make them.

## The pieces

- `pictures/rooms/<room>_<d|c|b|a>.png` and `<room>_<d|c|b|a>_damaged.png`, rooms `boiler cargo map sonar tank forge storm`:
  56 pieces, each exactly 220 x 200, fully opaque (110 x 100 game units at 2 px a unit). Floor line at y 190.
- `pictures/rooms/empty.png`: the unfilled slot, bare hull planks and ribs.
- Every piece has the same slot frame, copied pixel for pixel from `empty.png`: side walls 14 px wide with a doorway
  in each (x 0-14 and 206-220, y 52-190, 138 px tall, standing on the floor line), a ceiling beam 10 px deep with
  the ladder hatch (x 90-130), and the floor beam (y 190-200). Openings are painted near-black, opaque.
  So any two pieces side by side line up, door to door. The numbers live in `layout.py`.
- Art pixels are 2 x 2 screen pixels (each piece is a 110 x 100 painting doubled).
- `pictures/props/plans_crate.png`: crate of rolled ship plans, 160 x 202. The crate body is exactly as wide and tall
  as `props/crate.png` (160); the plan rolls add 42 px above it, so draw it bottom-aligned with the other crates.
- `pictures/hud/coin.png`: 44 x 44 coin icon, same painted style and outline as `hud/gear.png` and friends.

## Files here

| File | What it is |
| --- | --- |
| `layout.py` | Piece and sheet geometry shared by every script |
| `make_template.py` | Draws `template.png` (room sheets: four flat plank-wall blockouts, 2 x 2) and `template_frame.png` (the empty-slot sheet, with walls, doorways, hatch) |
| `prompts.py` | The prompts. `python prompts.py ROOM clean`, `python prompts.py ROOM damaged`, `python prompts.py frame` print them |
| `gen.sh` | Paints one sheet with Gemini through `tools/paint.py` |
| `palette.png`, `palette_map.py` | The locked master palette (132 colours) and the mapping every piece goes through |
| `cut_rooms.py` | Cuts a sheet into pieces: finds each box, shrinks it, lifts the shadows, maps to the palette, lays the slot frame over it |
| `check_pieces.py` | Checks all 57 pieces: size, opacity, openings dark and in place, frame identical to `empty.png` |
| `preview.py`, `preview.png` | Every piece at 2x with labels, plus a strip (empty, boiler C, cargo B, sonar D, empty) with the player at scale beside a crop of the Second Wind |
| `<room>/clean.png`, `<room>/damaged.png` | The chosen raw sheets (copies of the numbered takes beside them). `rejected/` keeps failed takes |
| `frame/frame.png` | The empty-slot sheet; `empty.png` is cut from its top-left box |
| `props/` | Prop sheets, their reference montages, `prompts.txt` and `cut_props.py` |

## How the sheets are made

1. **Layout as an image.** Sheets are 1:1 at 2K (2048 x 2048), four boxes in a 2 x 2 grid read like text:
   D C / B A. (The proposal says four in a row; a 21:9 row left big magenta margins and Gemini ignored the boxes and
   drew tall perspective rooms, see `boiler/rejected/`. A 2 x 2 grid fills the square, and Gemini keeps it.) Each box
   in `template.png` is a flat blockout of the back wall: horizontal planks, three upright ribs, a dark floor strip.
   Without that blockout Gemini drew every room as a 3D box with side walls, floor and ceiling (also in `rejected/`).
2. **Same two style references on every call:** `docs/direction/reference-8-style-sheet.jpg` and
   `prototypes/playable-ship/pictures/ship.png`. No new sheet is ever fed back as a style reference.
3. **Interiors only.** Gemini paints the back wall and the room's fittings. The doorways and hatch are not asked for
   (the prompt says the game adds them); the cutter lays the slot frame from `empty.png` over the edges, so the
   openings cannot drift.
4. **Damaged sheets** are edits of the chosen clean sheet (clean sheet as image 1, same two style refs), so they
   match piece for piece.
5. **One master palette.** `palette_map.py build` made `palette.png` once: 96 colours median-cut from `ship.png`
   and `second_wind.png`, 64 from the seven clean room sheets (lamp glow and lit wood the ships lack), the style
   sheet's hex colours, and small accent ramps (storm blue-white, sonar teal, lamp cores, void). Near duplicates
   dropped. It is locked: rebuilding it changes every piece.
6. **Cutting** (`cut_rooms.py`): hard magenta key `(r-g>60)&(b-g>60)`, 1 px erosion, largest component per quarter,
   black bands Gemini sometimes paints round a box trimmed (storm also steps 6% inside its painted border); Lanczos
   to 110 x 100; gamma 0.88 on the shadows (stronger, down to 0.6, if a box is very dark, so damaged rooms still
   read); contrast x1.1, colour x1.06; nearest palette colour (Lab, no dithering); doubled to 220 x 200; frame laid on.
7. **Check and preview:** `check_pieces.py` then `preview.py`.

### The prompt (clean sheet), as sent for the boiler room

`prompts.py` builds it from one template and a per-room line plus four per-class lines. The template:

```
Edit the FIRST image. It is a layout template on a pure magenta (#FF00FF) background: four boxes in a two-by-two
grid, each exactly 964 x 904 pixels. Each box is the back wall of one room below deck on a sky ship. Paint one
[ROOM] inside each box, in the style of the SECOND and THIRD images. Use those two for style only: copy none of
their content or layout.

Every [ROOM] has [WHAT IS IN IT].

The four boxes, read left to right and top to bottom, are the same room at four quality levels:
1. Top left, class D: patched, makeshift, salvaged parts, dim. [D DETAIL].
2. Top right, class C: sound, plain, working. [C DETAIL].
3. Bottom left, class B: well made, brass fittings, better light. [B DETAIL].
4. Bottom right, class A: the best of its kind, polished, ornate. [A DETAIL].

View: a flat orthographic side elevation, like a 2D side-scrolling game where the camera looks straight at the
back wall. Each box in the FIRST image already shows that back wall as a flat blockout of horizontal planks and
upright ribs running from edge to edge: keep the wall flat and square to the viewer exactly like that, and paint
over it in the finished style. There are no side walls, no corners, no ceiling and no floor surface to see: no
perspective, no vanishing lines, nothing receding. The dark strip along the bottom edge is the floor seen exactly
edge-on; everything stands on it, drawn in side view. Do not draw ladders, doors or hatches: the game adds those.

Style: richly detailed painterly pixel art with real depth, like the rooms inside the ship in the THIRD image.
Weathered iron and copper plates (rust orange, verdigris teal, dark steel), dark wood with visible grain, chunky
riveted iron, warm amber lamp light against cool blue-grey shadow. Light from the upper left. Saturated
teal-and-orange palette. Dark outline, crisp pixel edges.

Strict rules:
- Each room fills its own box exactly, edge to edge: same position, size and shape. Do not zoom, crop, shift or
  rescale. No border, frame or dark outline drawn round a box: the painting runs right to the box edge.
- Nothing crosses from one box into another.
- Every pixel outside the boxes stays flat pure #FF00FF: no glow, shadow, haze or gradient.
- No text, letters, numbers, people, animals, sky or clouds.
```

The per-room and per-class lines, the damaged prompt and the empty-slot prompt are in `prompts.py`. The map room's
line asks for invented gas-giant sky charts: the first take drew Earth's continents (`map/rejected/`).

The props were painted with `tools/paint.py` at 1:1 1K: the plans crate with `props/crate_ref.png` (the existing
crate on magenta) as its only reference, the coin with `props/hud_ref.png` (six HUD icons enlarged). Their prompts
are in `props/prompts.txt`; `props/cut_props.py` keys, cleans and scales them.

## Regenerating one family

From this folder (Git Bash):

```sh
sh gen.sh forge clean v2                    # paints forge/clean-v2.png; look at it
cp forge/clean-v2.png forge/clean.png       # choose it
sh gen.sh forge damaged v2                  # damaged sheet is an edit of forge/clean.png
cp forge/damaged-v2.png forge/damaged.png
R="uv run --no-project --with pillow --with numpy --with scipy python"
$R cut_rooms.py forge                       # writes the 8 forge pieces
$R check_pieces.py && $R preview.py         # check, then look at preview.png
```

To change the slot frame: `sh gen.sh frame frame v3`, copy to `frame/frame.png`, `cut_rooms.py frame [box 0-3]`,
then re-cut every room (the frame is copied into each piece). To change a room's description, edit `ROOMS` in
`prompts.py`. Do not rebuild the palette for one family; map new sheets to the locked one.

## Known weak spots

- The art pixel is 2 px; the Second Wind's and ship.png's are about 4-5 px, so rooms read finer-grained than the
  hulls round them. Doubling to 4 px lost too much (boilers became blobs). Worth judging in the game.
- Doorways are plain black slots in the wall posts; they read as gaps, not framed doors.
- A few pieces keep a hint of Gemini's own framing inside the slot frame (storm, tank), and the forge D floor shows
  a little cobbled floor top.
- Storm battery D, and the damaged storm C, are the dimmest pieces even after the lift.
