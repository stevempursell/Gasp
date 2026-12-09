# Float-test HUD (backlog F12)

> **Out of date (2026-11-30).** This is from the old Unreal first-person game, kept as a record. GASP is now a Godot
> side-view game: follow [Steve's Godot direction](../direction/2026-11-30-godot-direction.md) and the newest notes in
> `docs/direction/`.

UX spec, 2026-11-25; Steve decided its choices the same day (see "Choices for Steve"). A Dev builds F12
from this. Controller layouts are in `controls.md`.

The game should make you feel small against the gas giant, so the HUD stays small and out of the middle of the
screen. The ship is the gauge: the HUD carries numbers the world can't show precisely (altitude, how far crush depth
is, how much oxygen is left) and leaves the rest to the world.

## Frames

All frames are 1280×800 PNGs drawn in code by `docs/ux/frames/src/build-frames.mjs` (HTML and SVG rendered in
headless Chrome over the game's captures). The same run measures every text box and writes the tables at the end of
this file, so every number below comes from the frame script.

| Frame | Shows | Background capture |
|---|---|---|
| `frames/01-walk.png` | Walking: instrument, vitals, crosshair ring, the canister prompt | `deck` |
| `frames/02-walk-warnings.png` | Warnings: oxygen danger, crush-depth caution, flat battery; vitals in caution and danger | `deck` |
| `frames/03-build-wheel.png` | Build wheel open, Tee lit | `deck` |
| `frames/04-build-place.png` | Placing a piece that's blocked, with the valve prompt above the hint | `deck` |
| `frames/05-helm-sky.png` | Helm just after sitting down: hold on, normal mode, holding; control card showing | `sky` (bright) |
| `frames/06-helm-dive.png` | Helm near crush depth: hold on, economy, danger; tow line and burner oxygen in caution | `dive` (dark) |

The `build`, `helm` and `vitals` captures have today's debug text drawn into them, so the build frames use `deck` and
the helm frames use `sky` and `dive`, which are taken from the helm's outside camera. Fresh captures with the debug
HUD hidden would make better backgrounds; the PM can ask a Dev for them.

## Ground rules for the build

- **Design canvas: 1280×800 at UI scale 1.0.** Every size here is in pixels at that scale. UMG's default DPI curve
  scales by the short side against 1080, which would shrink this HUD to about 0.74 on a Deck. Set the curve so a short
  side of 800 gives 1.0 and scale by the short side above that (1080p gives 1.35).
- **Anchors:** each element names its anchor and offsets. Centred elements must centre on x = 640 exactly; the tables
  check it.
- **Font: Roboto** (Regular, Medium and Bold), the copy that ships with the engine in `Engine/Content/Slate/Fonts`.
  It is Apache 2.0, which allows embedding in a commercial game; `docs/licenses.md` needs a Fonts row for it in the
  same commit that adds it as a game asset. Sizes here are pixels. Slate treats a font size as points at 96 DPI, so
  the UMG size is the pixel size × 0.75 (the tables list both). Check one string in UMG against its measured width
  in the tables before building the rest.
- **Line boxes:** the slot height for each size is ceil(size × 1.172), Roboto's ascent plus descent: 14 → 17,
  16 → 19, 18 → 22, 20 → 24, 26 → 31.
- **Plates:** text never sits on the sky directly. Every text sits on a plate, `#0A0C0F` at 72 % opacity with a 6 px
  corner radius. Text keeps at least 16 px from a plate's sides and 10 px from its top and bottom; plates keep at least
  16 px from the screen's sides and 10 px from its top and bottom; texts keep at least 12 px from each other; plates keep
  at least 8 px from each other. Button glyphs are icons: their letters are checked for gaps and contrast but not for
  the 16 px plate padding.
- **Numbers** use a true minus sign (U+2212), a sign on altitudes and climb rates, and a thousands comma.
  Altitude is whole metres on foot and one decimal at the helm; climb is two decimals in m/s; percentages are whole.

### Colours

| Token | Value | Used for |
|---|---|---|
| text | `#F2EEE4` | Values, sentences, gauge fills |
| text2 | `#B9B3A7` | Labels, captions |
| plate | `#0A0C0F` at 72 % | Behind all HUD text |
| amber | `#F5B841` | Caution: text, plate border, warning edge, bar fill; the lit wheel chip |
| dangerText | `#FF8C7F` | Danger text on a dark plate (vitals and systems rows) |
| dangerFill | `#E5483B` | Danger bar fill |
| redPlate | `#B2221A` at 92 % | Danger sentences and the instrument in danger, with `text` on it |
| cyan | `#7FD3EA` | Anything altitude hold is driving: bars, "auto", the hold sentence |
| track | `#FFFFFF` at 18 % | Empty part of a bar |
| dark | `#15120C` | Text on amber |
| glyphFill | `#2A2D33` | Button glyphs, with a 1.5 px `#FFFFFF` 55 % edge |

**Contrast.** For every text in every frame the script composites its plate over every second pixel under the text
in three backgrounds (the frame's own capture, the bright `sky` capture and the dark `dive` capture) and keeps the
lowest WCAG ratio. The lowest anywhere is 5.5 (the altitude on the red danger plate over `dive`); most text is above
8. Amber text needs the dark plate: amber straight on the bright sky would fail.

## What the world tells you, and what the HUD backs up

| Cue in the world | Tells you | In the game today? | HUD backup |
|---|---|---|---|
| The deck and railing tilting against the horizon | Attitude, load off centre | Yes (rig motion, F2/F5) | Attitude glyph, exaggerated ×3 because a 2° lean is hard to see |
| The sky darkening and closing in with depth | Roughly how deep you are | Yes (F11 light and fog by altitude) | Altimeter; crush-depth warnings, because the sky can't tell you how far crush depth is |
| The envelope seen from the helm | That the rig is a balloon | Greybox sphere (F9) | None needed |
| Burner roar and pitch; hissing relief valves | Burner working; pressure | No audio yet | Burner row at the helm |
| Frost on cold lines; vents glowing | Heat | Not built | None in the float test |
| The tow line going taut, creaking, the rig leaning toward the wreck | Line strain | Dev B is building F10 | Tow line row and strain warnings |
| Faster suit breathing; visor frost | Low oxygen; cold | Not built (proposed for later) | Vitals panel and warnings |

## Elements

Positions are top-left corners at 1280×800. The tables at the end give every text slot.

### 1. Instrument (on foot and building)

- **Plate:** x 507, y 10, 266 × 52; anchored top centre, 10 px down; centre x = 640.
- **Contents, left to right:** climb arrow (12 × 10 at x 523, y 31), 8 px gap, altitude slot 117 px wide at x 543,
  y 20 (Roboto Bold 26, right-aligned so the units digit doesn't move), 16 px gap, a 1 px divider at x 676 (y 22 to 50,
  `#F2EEE4` at 25 %), 16 px gap, attitude glyph 64 × 31 at x 693, y 20.
- **Altitude:** game altitude in whole metres, signed: "+7 m", "−2,236 m". The slot fits "−2,500 m" (110 px).
- **Climb arrow:** points up or down while the rig climbs or sinks faster than 0.05 m/s; hidden otherwise.
- **Attitude glyph:** grey wings fixed to the screen (2 px, `#B9B3A7`, x 0–14 and 50–64 of the glyph, with a 2 px
  dot at the centre); a white bar for the deck (3 px, 44 long, with a 6 px mast on the bow side), rotated by roll × 3
  and raised by pitch × 2 px per degree, both clamped at 10°.
- **States:** normal (as frame 01); caution (crush depth within 300 m: 2 px amber border, amber altitude and arrow);
  danger (crush depth within 100 m: red plate, white text).
- **Shows** always on foot and while building. Hidden while seated (the helm instrument replaces it).

### 2. Crosshair

- A 4 px dot at the screen centre (x 638, y 398), `#F2EEE4` with a 1 px `#0A0C0F` 60 % outline.
- It becomes an 8 px ring (2 px line, x 636, y 396) while something usable is under it, together with the prompt.
- Hidden while the wheel is open and while seated.

### 3. Use prompt

- **Plate:** centred on x = 640, 42 tall, 10 px above the bottom (y 748) on foot. While the build hint shows, it sits
  8 px above the hint plate (y 663 in frame 04). Width follows the sentence: 16 px + 26 px X glyph + 12 px + text +
  16 px, rounded up to an even number so it centres exactly.
- **Text:** Roboto Medium 18, `#F2EEE4`. Sentences, in X's order of priority (a valve first, then a canister, then
  the helm, as the code does it): "Open the valve." or "Close the valve."; "Take oxygen from the canister. It has
  0.25 kg in it." (the amount to two decimals); "Sit at the helm."
- **Shows** while the matching thing is in reach and under the crosshair; hides the moment it isn't.

### 4. Vitals panel

- **Plate:** x 16, y 658, 296 × 132; anchored bottom left, 16 px in and 10 px up.
- **Rows** (19 tall, 12 apart, first at y 668): label slot 64 at x 32 (Roboto Medium 16, `#B9B3A7`); bar 112 × 6 at
  x 108, 7 px below the row top; value slot 60 at x 232 (Roboto Bold 16, right-aligned).
- **Oxygen:** suit oxygen as a percentage of 0.54 kg. **Warmth:** suit temperature in whole °C on a 0–50 °C scale,
  with the 10–40 °C span where the suit does no harm drawn as a lighter track (`#F2EEE4` at 42 %) and a 2 × 12 tick at
  the temperature. **Water:** percentage of 3 L. **Battery:** suit battery as a percentage of 2 kWh.
- **Battery is in.** The heater runs on it, and nothing in the world shows a suit battery running down; without the
  row, the first sign would be the cold. (A choice for Steve; see below.)
- **States per row:** normal (label `#B9B3A7`, value and bar `#F2EEE4`); caution (label, value, bar and tick amber);
  danger (label and value `#FF8C7F`, bar `#E5483B`). Thresholds are in the warnings table.
- **Shows** always, in every mode, including at the helm.

### 5. Warnings

- **Plates:** centred on x = 640, 42 tall, stacked under the instrument with 8 px between plates (frame 02: y 70, 120,
  170; frame 06 at the helm: y 129, 179). Width follows the sentence: 16 px + text + 16 px, even. No plate is wider
  than 640.
- **Text:** Roboto Medium 18. Caution: amber text on the dark plate with a 4 px amber edge on the left. Danger: white
  text on the red plate, and the plate's opacity pulses from 100 % to 70 % and back once a second.
- **Order and number:** danger first, then caution, newest first within each; three at most.
- **Timing:** a caution sentence shows for 6 seconds when its condition starts, then hides; its row stays amber. A
  danger sentence stays while its condition holds. A condition ends only once it is 2 percentage points (or 20 m)
  back past its threshold, so warnings don't flicker.

| Condition | Level | Sentence | Also |
|---|---|---|---|
| Oxygen ≤ 25 % | caution | "Your oxygen is low. It will last about 4 minutes at this pace." (minutes at the current rate, rounded, at least 1) | Oxygen row amber |
| Oxygen ≤ 10 % | danger | "You're almost out of oxygen. Take a canister now." | Row red |
| Oxygen empty | danger | "You're out of oxygen and will black out in 10 seconds." (counts down the 10 s grace) | Row red |
| Warmth < 15 °C | caution | "Your suit is getting cold." | Warmth row amber |
| Warmth < 10 °C (where cold starts to harm) | danger | "You're too cold, and it's hurting you." | Row red |
| Warmth > 35 °C | caution | "Your suit is getting too hot." | Row amber |
| Warmth > 40 °C (where heat starts to harm) | danger | "You're too hot, and it's hurting you." | Row red |
| Battery ≤ 20 % | caution | "Your suit battery is low. The heater stops when it runs out." | Battery row amber |
| Battery empty | caution | "Your suit battery is flat, so the heater is off." | Battery row red; the cold follows |
| Water ≤ 20 % | caution | "You're getting thirsty." | Water row amber |
| Water empty | danger | "You're out of water, so you move slowly." | Row red |
| Crush depth within 300 m | caution | "Crush depth is 264 m below you." (metres, whole) | Instrument amber |
| Crush depth within 100 m | danger | "Crush depth is 59 m below you. Climb now." | Instrument red |
| Burner oxygen ≤ 2 minutes of full burn (80 kg) | caution | "The burner's oxygen is running low." | Helm row amber |
| Burner oxygen empty | danger | "The burner is out of oxygen." | Row red |
| Tow line strain ≥ 75 % | caution | "The tow line is under heavy strain." | Helm tow row amber |
| Tow line strain ≥ 90 % | danger | "The tow line is about to snap." | Row red |

The crush-depth band (300 m and 100 m above −2,500 m) and the tow-line numbers are UX proposals: Dev A owns the F13
warning band and Dev B owns F10's strain measure, and their numbers win. "About to snap" only makes sense if F10's
line can break; if it can't, the sentence becomes "The tow line is at its limit."

### 6. Build wheel (Y held)

- **Chips:** one per piece, in the code's wheel order clockwise from the top (Floor frame, Straight pipe, Elbow, Tee,
  Valve, Tank, Scoop, Condenser, Burner, Reactor), centred on an ellipse 260 wide and 210 tall (radii) around the
  screen centre, 36° apart. Each chip is 39 tall, 16 px + label + 16 px wide (sized for the bold label), Roboto
  Medium 16 on the dark plate. The lit chip is amber with Roboto Bold 16 in `#15120C`.
- **Guide:** a 2 px ellipse outline through the chip centres, `#F2EEE4` at 22 %.
- **Centre:** a plate 148 × 75 at x 566, y 362 (centred on the screen) with the lit piece's name (Roboto Bold 20) and
  its dry mass (Roboto Medium 16, `#B9B3A7`), sized for "Straight pipe" and "1,200 kg". Around it, a ring of radius 93
  (2 px, `#F2EEE4` at 30 %) with an 18 × 12 amber pointer turned toward the lit chip.
- **Lit chip:** the slice the right stick points at; with the stick at rest, the current piece.
- **Shows** while Y is held; the crosshair and prompt hide; the hint plate shows one sentence: "Push the right stick
  toward a piece, then let go of Y to pick it."

### 7. Build hint

- **Plate:** centred on x = 640, 10 px above the bottom; 77 tall with the legend row (frame 04: x 331, y 713,
  618 wide), 39 tall with one sentence (frame 03). Its width is fixed by the longest status it can show,
  "Straight pipe, turned 270°. The railing, cabin or canisters are in the way.", so it doesn't change size as you
  aim. It stays 19 px clear of the vitals panel.
- **Status line:** Roboto Medium 16, centred, `#F2EEE4`, or amber when the piece can't go there. "{Piece}, turned
  {0, 90, 180 or 270}°. {Reason}", where the reason is one of: "It fits here.", "That spot is off the rig.", "The deck
  is already floor there.", "It has to touch the deck or another frame.", "It overlaps another piece.", "The railing,
  cabin or canisters are in the way.", "You're standing in the way.", "The rig can only have one of these." With no
  floor in reach: "Look at the floor within reach to place the {piece}."
- **Legend row:** 12 px under the status, 26 tall: RT Place, LT Remove, LB RB Turn, Y Pieces, D-pad down Put away.
  Glyph, 12 px, label (Roboto Medium 16); 16 px between items; 12 px between the LB and RB glyphs.
- **Shows** while the build tool is out.

### 8. Helm instrument (seated)

- **Plate:** x 350, y 10, 580 × 111; top centre, 10 px down; centre x = 640.
- **Columns** at x 366, 530, 686 and 850, 24 px apart: captions at y 20 (Roboto Medium 14, `#B9B3A7`): "Altitude",
  "Climb", "Hold target", "Attitude"; values at y 49 (Roboto Bold 26): altitude to one decimal (slot 140, fits
  "−2,500.0 m"), climb in m/s to two decimals (slot 132, fits "−9.99 m/s"), the hold target (slot 140; `#B9B3A7`
  while hold is off), and the attitude glyph from element 1.
- **Hold sentence** at x 366, y 92, slot 548 (Roboto Medium 16): cyan while hold is on, `#F2EEE4` while it's off.
  "Altitude hold is off, so you're flying by hand." / "Altitude hold is on in {normal or economy} mode and {holding
  the target, climbing to the target, descending to the target}." (The code's "holding" band is 2 m.)
- **States:** caution and danger exactly as element 1 (amber border; red plate with white text).
- **Shows** while seated.

### 9. Helm systems panel (seated)

- **Plate:** 396 wide, anchored bottom right, 16 px in and 10 px up; its height is 20 + 19 per row + 12 between rows
  (5 rows: x 868, y 627, 163 tall; 6 rows with the tow line: y 596, 194 tall).
- **Rows** (first at plate top + 10): label slot 112 at plate x + 16 (Roboto Medium 16, `#B9B3A7`); bar 112 × 6 at
  plate x + 140; value slot 72 at plate x + 264 (Roboto Bold 16, right-aligned); owner slot 32 at plate x + 348
  (Roboto Medium 14, 1 px lower).
- **Reactor, Burner, Vent:** throttle or opening in %. While altitude hold drives the control, the bar is cyan and
  the owner reads "auto" in cyan. While your hand is on it, the bar is `#F2EEE4` and the owner reads "you" in
  `#B9B3A7`. With hold off, the owner is blank.
- **Ballast:** "Shut" or "Dumping" (no bar).
- **Burner oxygen:** kilograms left in the burner's oxygen supply, bar against its capacity.
- **Tow line:** strain in %, only while towing (F10).
- **States** per row as the vitals panel.

### 10. Helm control card

- **Plate:** centred on x = 640, 8 px under the helm instrument (x 378, y 129, 524 × 153).
- **Title** (Roboto Medium 16, `#B9B3A7`): "These are the helm controls. Hold View to see them again."
- **Three rows** of glyph-and-label pairs (Roboto Medium 16), 26 tall and 12 apart: D-pad up/down Reactor, RT Burner,
  LT Vent, LB Dump ballast; Y Altitude hold, X Hold mode, L Hold target; R Look, RB Zoom, B Stand up.
- **Shows** for 10 seconds after sitting down, and while View is held. Warnings stack under it while it shows.
- This replaces today's always-on hint line, which at 776 px would collide with both side panels.

### What shows when

| Element | Walking | Build tool out | Wheel open | Seated |
|---|---|---|---|---|
| Instrument | yes | yes | yes | no |
| Crosshair | dot, or ring on something usable | the same | no | no |
| Use prompt | when in reach | when in reach, above the hint | no | no |
| Vitals | yes | yes | yes | yes |
| Warnings | yes | yes | yes | yes |
| Build wheel | no | no | yes | no |
| Build hint | no | yes | one sentence | no |
| Helm instrument, systems | no | no | no | yes |
| Helm control card | no | no | no | 10 s after sitting; while View is held |

The debug readout stays behind `gasp.Vitals.Show 1` and keeps its top-left place, which the new HUD leaves free.

## Choices for Steve

**Decided by Steve, 2026-11-25:** the recommendation for 1, 2, 3, 4, 5 and 7; for 6, a red border only, not a red
plate. Danger warnings and the instrument in danger keep the dark plate with a red border and danger-coloured text.
The frames `02-walk-warnings.png` and `06-helm-dive.png`, the colour table and the measurement tables below still show
the red plate and must be redrawn and re-measured (contrast included) before F12 is built.

1. **Vitals always on screen** (recommended for the float test, where the playtest needs to read them), or fade the
   panel out after 5 s of nothing changing and bring it back on any change or warning.
2. **Battery row always shown** (recommended: nothing in the world shows it, and it explains the cold), or only once
   it drops below 50 %.
3. **Attitude as a glyph only** (recommended: the deck's tilt is the real gauge, and the glyph exaggerates it ×3), or
   add roll and pitch in degrees at the helm.
4. **Helm controls as a card for 10 s after sitting and while View is held** (recommended), or keep today's
   always-on line (doesn't fit between the panels), or show them only on the controls pages.
5. **Button names: LT, RT, LB, RB, as the code and today's hints use** (recommended for the float test), or the Deck's
   own L2, R2, L1, R1, or Steam Input's glyphs for whatever pad is connected (the right answer before the demo).
6. **Danger shown as a red plate** (recommended: it's rare and should be impossible to miss), or a red border only.
7. **Roboto** (recommended: it ships with the engine and reads well small), or Art picks a font with more character
   later; the layout would need re-measuring.

## Measurement tables

<!-- tables:begin (generated by docs/ux/frames/src/build-frames.mjs; do not edit by hand) -->

#### Frame `01-walk.png` (1280×800, over the `deck` capture)

Plates and shapes:

| id | x | y | w | h | fill | anchoring and notes | edges | centre x | nearest plate |
|---|---|---|---|---|---|---|---|---|---|
| instrument | 507 | 10 | 266 | 52 | #0A0C0F 72%, radius 6 | top centre, 10 px down; caution: 2 px amber border; danger: red plate | ok | 640 ok | 596 (vitals) ok |
| vitals | 16 | 658 | 296 | 132 | #0A0C0F 72%, radius 6 | bottom left, 16 px in, 10 px up | ok |  | 93 (prompt) ok |
| prompt | 405 | 748 | 470 | 42 | #0A0C0F 72%, radius 6 | bottom centre; one line; shows while something usable is under the crosshair | ok | 640 ok | 93 (vitals) ok |
| instrument.divider | 676 | 22 | 1 | 28 | #F2EEE4 25% | line | | | |
| instrument.attitude | 693 | 20 | 64 | 31 | #F2EEE4 | attitude: wings #B9B3A7 2 px at 0-14 and 50-64; deck bar #F2EEE4 3 px, 44 long, roll x3, pitch 2 px/deg, clamp 10 deg; shown here: roll 1.2 deg, pitch -0.4 deg | | | |
| crosshair | 636 | 396 | 8 | 8 | #F2EEE4 | ring: 8 px ring, 2 px, when something usable is under it | | | |
| vitals.oxygen.bar | 108 | 675 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.warmth.bar | 108 | 706 | 112 | 6 | #F2EEE4 | temperature scale: 0-50 C; 10-40 C band #F2EEE4 at 42%; tick 2 x 12 at 22 C | | | |
| vitals.water.bar | 108 | 737 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.battery.bar | 108 | 768 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| prompt.0 | 421.5 | 756 | 26 | 26 | #2A2D33 | glyph: face X; edge #FFFFFF at 55% 1.5 px | | | |

Text boxes (slot = the space the text may use; widths in px; contrast is the lowest WCAG ratio over every second pixel under the text, after its plate, over this frame's background, the bright `sky` capture and the dark `dive` capture):

| id | shown | longest it must hold | font | px (UMG) | colour | slot x, y, w × h | shown w | longest w | spare | pad L/R/T/B | nearest text | contrast frame / sky / dive | ok |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| instrument.altitude | +7 m | −2,500 m | Roboto Bold | 26 (19.5) | #F2EEE4 | 543, 20, 117 × 31 | 58.1 | 109.8 | 7.2 | 36/113/10/11 | 707 (prompt.1) | 13.1 / 12.9 / 10.1 | ok |
| vitals.oxygen.label | Oxygen | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 668, 64 × 19 | 53.3 | 51.5 | 10.7 | 16/216/10/103 | 12 (vitals.warmth.label) | 8.7 / 8.3 / 8.6 | ok |
| vitals.oxygen.value | 82% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 668, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/10/103 | 12 (vitals.warmth.value) | 15.4 / 14.2 / 15.1 | ok |
| vitals.warmth.label | Warmth | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 699, 64 × 19 | 56.2 | 51.5 | 7.8 | 16/216/41/72 | 12 (vitals.oxygen.label) | 8.8 / 8.3 / 8.6 | ok |
| vitals.warmth.value | 22 °C | −40 °C | Roboto Bold | 16 (12) | #F2EEE4 | 232, 699, 60 × 19 | 38.8 | 47.6 | 12.4 | 216/20/41/72 | 12 (vitals.oxygen.value) | 15.5 / 14.2 / 15.1 | ok |
| vitals.water.label | Water | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 730, 64 × 19 | 42 | 51.5 | 12.5 | 16/216/72/41 | 12 (vitals.warmth.label) | 8.8 / 8.4 / 8.6 | ok |
| vitals.water.value | 64% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 730, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/72/41 | 12 (vitals.warmth.value) | 15.5 / 14.3 / 15.1 | ok |
| vitals.battery.label | Battery | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 761, 64 × 19 | 51.5 | 51.5 | 12.5 | 16/216/103/10 | 12 (vitals.water.label) | 8.8 / 8.4 / 8.7 | ok |
| vitals.battery.value | 71% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 761, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/103/10 | 12 (vitals.water.value) | 15.6 / 14.5 / 15.2 | ok |
| prompt.0.letter | X | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 421.5, 760.5, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (prompt.1) | 11.9 / 11.9 / 11.9 | ok |
| prompt.1 | Take oxygen from the canister. It has 0.25 kg in it. | = | Roboto Medium | 18 (13.5) | #F2EEE4 | 459.5, 758, 399 × 22 | 398.5 | 398.5 | 0.5 | 54.5/16.5/10/10 | 12 (prompt.0.letter) | 11.7 / 14.2 / 15.2 | ok |

#### Frame `02-walk-warnings.png` (1280×800, over the `deck` capture)

Plates and shapes:

| id | x | y | w | h | fill | anchoring and notes | edges | centre x | nearest plate |
|---|---|---|---|---|---|---|---|---|---|
| instrument | 507 | 10 | 266 | 52 | #0A0C0F 72%, border 2 px #F5B841, radius 6 | top centre, 10 px down; caution: 2 px amber border; danger: red plate | ok | 640 ok | 8 (warning.1) ok |
| warning.1 | 425 | 70 | 430 | 42 | #B2221A 92%, radius 6 | top centre, 8 px under the instrument; danger: red plate, white text, pulses | ok | 640 ok | 8 (instrument) ok |
| warning.2 | 492 | 120 | 296 | 42 | #0A0C0F 72%, radius 6 | top centre, 8 px under the warning above; caution: dark plate, amber text and edge | ok | 640 ok | 8 (warning.1) ok |
| warning.3 | 450 | 170 | 380 | 42 | #0A0C0F 72%, radius 6 | top centre, 8 px under the warning above; caution: dark plate, amber text and edge | ok | 640 ok | 8 (warning.2) ok |
| vitals | 16 | 658 | 296 | 132 | #0A0C0F 72%, radius 6 | bottom left, 16 px in, 10 px up | ok |  | 446 (warning.3) ok |
| instrument.arrow | 523 | 31 | 12 | 10 | #F5B841 | triangle: points down; hidden when \|climb\| < 0.05 m/s | | | |
| instrument.divider | 676 | 22 | 1 | 28 | #F2EEE4 25% | line | | | |
| instrument.attitude | 693 | 20 | 64 | 31 | #F2EEE4 | attitude: wings #B9B3A7 2 px at 0-14 and 50-64; deck bar #F2EEE4 3 px, 44 long, roll x3, pitch 2 px/deg, clamp 10 deg; shown here: roll 3.5 deg, pitch 1.5 deg | | | |
| warning.2.stripe | 492 | 120 | 4 | 42 | #F5B841 | stripe: caution marker on the plate's left edge | | | |
| warning.3.stripe | 450 | 170 | 4 | 42 | #F5B841 | stripe: caution marker on the plate's left edge | | | |
| crosshair | 638 | 398 | 4 | 4 | #F2EEE4 | dot: 4 px dot; 1 px dark outline at 60% | | | |
| vitals.oxygen.bar | 108 | 675 | 112 | 6 | #E5483B | bar: track #FFFFFF at 18%, fill #E5483B from the left | | | |
| vitals.warmth.bar | 108 | 706 | 112 | 6 | #F5B841 | temperature scale: 0-50 C; 10-40 C band #F2EEE4 at 42%; tick 2 x 12 at 13 C | | | |
| vitals.water.bar | 108 | 737 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.battery.bar | 108 | 768 | 112 | 6 | #E5483B | bar: track #FFFFFF at 18%, fill #E5483B from the left | | | |

Text boxes (slot = the space the text may use; widths in px; contrast is the lowest WCAG ratio over every second pixel under the text, after its plate, over this frame's background, the bright `sky` capture and the dark `dive` capture):

| id | shown | longest it must hold | font | px (UMG) | colour | slot x, y, w × h | shown w | longest w | spare | pad L/R/T/B | nearest text | contrast frame / sky / dive | ok |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| instrument.altitude | −2,236 m | −2,500 m | Roboto Bold | 26 (19.5) | #F5B841 | 543, 20, 117 × 31 | 109.8 | 109.8 | 7.2 | 36/113/10/11 | 29 (warning.1.0) | 8.6 / 8.4 / 6.6 | ok |
| warning.1.0 | You’re almost out of oxygen. Take a canister now. | = | Roboto Medium | 18 (13.5) | #F2EEE4 | 441, 80, 398 × 22 | 397.2 | 397.2 | 0.8 | 16/16/10/10 | 28 (warning.2.0) | 5.7 / 5.8 / 5.5 | ok |
| warning.2.0 | Crush depth is 264 m below you. | = | Roboto Medium | 18 (13.5) | #F5B841 | 508.5, 130, 263 × 22 | 262.4 | 262.4 | 0.6 | 16.5/16.5/10/10 | 28 (warning.1.0) | 7.2 / 7.4 / 6.9 | ok |
| warning.3.0 | Your suit battery is flat, so the heater is off. | = | Roboto Medium | 18 (13.5) | #F5B841 | 466.5, 180, 347 × 22 | 346.6 | 346.6 | 0.4 | 16.5/16.5/10/10 | 28 (warning.2.0) | 6.7 / 6.3 / 7.6 | ok |
| vitals.oxygen.label | Oxygen | Battery | Roboto Medium | 16 (12) | #FF8C7F | 32, 668, 64 × 19 | 53.3 | 51.5 | 10.7 | 16/216/10/103 | 12 (vitals.warmth.label) | 8.1 / 7.6 / 7.9 | ok |
| vitals.oxygen.value | 8% | 100% | Roboto Bold | 16 (12) | #FF8C7F | 232, 668, 60 × 19 | 21 | 39.4 | 20.6 | 216/20/10/103 | 12 (vitals.warmth.value) | 7.9 / 7.3 / 7.7 | ok |
| vitals.warmth.label | Warmth | Battery | Roboto Medium | 16 (12) | #F5B841 | 32, 699, 64 × 19 | 56.2 | 51.5 | 7.8 | 16/216/41/72 | 12 (vitals.oxygen.label) | 10.3 / 9.7 / 10.1 | ok |
| vitals.warmth.value | 13 °C | −40 °C | Roboto Bold | 16 (12) | #F5B841 | 232, 699, 60 × 19 | 38.8 | 47.6 | 12.4 | 216/20/41/72 | 12 (vitals.oxygen.value) | 10.1 / 9.3 / 9.8 | ok |
| vitals.water.label | Water | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 730, 64 × 19 | 42 | 51.5 | 12.5 | 16/216/72/41 | 12 (vitals.warmth.label) | 8.8 / 8.4 / 8.6 | ok |
| vitals.water.value | 64% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 730, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/72/41 | 12 (vitals.warmth.value) | 15.5 / 14.3 / 15.1 | ok |
| vitals.battery.label | Battery | = | Roboto Medium | 16 (12) | #FF8C7F | 32, 761, 64 × 19 | 51.5 | 51.5 | 12.5 | 16/216/103/10 | 12 (vitals.water.label) | 8.1 / 7.8 / 8 | ok |
| vitals.battery.value | 0% | 100% | Roboto Bold | 16 (12) | #FF8C7F | 232, 761, 60 × 19 | 21 | 39.4 | 20.6 | 216/20/103/10 | 12 (vitals.water.value) | 8 / 7.4 / 7.8 | ok |

Sentence catalogue: Warnings (18 px Medium); space: 608 px of text in a plate no wider than 640

| sentence | width | space | spare | ok |
|---|---|---|---|---|
| Your oxygen is low. It will last about 4 minutes at this pace. | 473.4 | 608 | 134.6 | ok |
| You’re almost out of oxygen. Take a canister now. | 397.2 | 608 | 210.8 | ok |
| You’re out of oxygen and will black out in 10 seconds. | 430.5 | 608 | 177.5 | ok |
| Your suit is getting cold. | 194.8 | 608 | 413.2 | ok |
| You’re too cold, and it’s hurting you. | 285.2 | 608 | 322.8 | ok |
| Your suit is getting too hot. | 217.3 | 608 | 390.7 | ok |
| You’re too hot, and it’s hurting you. | 277 | 608 | 331 | ok |
| Your suit battery is low. The heater stops when it runs out. | 465.6 | 608 | 142.4 | ok |
| Your suit battery is flat, so the heater is off. | 346.6 | 608 | 261.4 | ok |
| You’re getting thirsty. | 170.5 | 608 | 437.5 | ok |
| You’re out of water, so you move slowly. | 319.2 | 608 | 288.8 | ok |
| Crush depth is 264 m below you. | 262.4 | 608 | 345.6 | ok |
| Crush depth is 59 m below you. Climb now. | 345.4 | 608 | 262.6 | ok |
| The burner’s oxygen is running low. | 281.6 | 608 | 326.4 | ok |
| The burner is out of oxygen. | 224.9 | 608 | 383.1 | ok |
| The tow line is under heavy strain. | 273.4 | 608 | 334.6 | ok |
| The tow line is about to snap. | 235.9 | 608 | 372.1 | ok |

Sentence catalogue: Use prompts (18 px Medium); space: 570 px of text after the 26 px glyph and 12 px gap

| sentence | width | space | spare | ok |
|---|---|---|---|---|
| Take oxygen from the canister. It has 0.25 kg in it. | 398.5 | 570 | 171.5 | ok |
| Sit at the helm. | 121.2 | 570 | 448.8 | ok |
| Open the valve. | 123.4 | 570 | 446.6 | ok |
| Close the valve. | 126.7 | 570 | 443.3 | ok |

#### Frame `03-build-wheel.png` (1280×800, over the `deck` capture)

Plates and shapes:

| id | x | y | w | h | fill | anchoring and notes | edges | centre x | nearest plate |
|---|---|---|---|---|---|---|---|---|---|
| instrument | 507 | 10 | 266 | 52 | #0A0C0F 72%, radius 6 | top centre, 10 px down; caution: 2 px amber border; danger: red plate | ok | 640 ok | 108 (wheel.chip0) ok |
| wheel.chip0 | 582 | 170 | 116 | 39 | #0A0C0F 72%, radius 6 | centre at (640, 190): 0 deg clockwise from the top on the 260 x 210 ellipse | ok |  | 32 (wheel.chip1) ok |
| wheel.chip1 | 730 | 210 | 126 | 39 | #0A0C0F 72%, radius 6 | centre at (793, 230): 36 deg clockwise from the top on the 260 x 210 ellipse | ok |  | 32 (wheel.chip0) ok |
| wheel.chip2 | 849 | 315 | 76 | 39 | #0A0C0F 72%, radius 6 | centre at (887, 335): 72 deg clockwise from the top on the 260 x 210 ellipse | ok |  | 66 (wheel.chip1) ok |
| wheel.chip3 | 858 | 445 | 58 | 39 | #F5B841, radius 6 | centre at (887, 465): 108 deg clockwise from the top on the 260 x 210 ellipse | ok |  | 66 (wheel.chip4) ok |
| wheel.chip4 | 757 | 550 | 72 | 39 | #0A0C0F 72%, radius 6 | centre at (793, 570): 144 deg clockwise from the top on the 260 x 210 ellipse | ok |  | 66 (wheel.chip3) ok |
| wheel.chip5 | 606 | 590 | 68 | 39 | #0A0C0F 72%, radius 6 | centre at (640, 610): 180 deg clockwise from the top on the 260 x 210 ellipse | ok |  | 80 (wheel.chip6) ok |
| wheel.chip6 | 448 | 550 | 78 | 39 | #0A0C0F 72%, radius 6 | centre at (487, 570): 216 deg clockwise from the top on the 260 x 210 ellipse | ok |  | 66 (wheel.chip7) ok |
| wheel.chip7 | 338 | 445 | 110 | 39 | #0A0C0F 72%, radius 6 | centre at (393, 465): 252 deg clockwise from the top on the 260 x 210 ellipse | ok |  | 66 (wheel.chip6) ok |
| wheel.chip8 | 353 | 315 | 80 | 39 | #0A0C0F 72%, radius 6 | centre at (393, 335): 288 deg clockwise from the top on the 260 x 210 ellipse | ok |  | 66 (wheel.chip9) ok |
| wheel.chip9 | 443 | 210 | 88 | 39 | #0A0C0F 72%, radius 6 | centre at (487, 230): 324 deg clockwise from the top on the 260 x 210 ellipse | ok |  | 51 (wheel.chip0) ok |
| wheel.centre | 566 | 362 | 148 | 75 | #0A0C0F 72%, radius 6 | screen centre; sized for the longest name | ok | 640 ok | 113 (wheel.chip1) ok |
| vitals | 16 | 658 | 296 | 132 | #0A0C0F 72%, radius 6 | bottom left, 16 px in, 10 px up | ok |  | 58 (hint) ok |
| hint | 370 | 751 | 540 | 39 | #0A0C0F 72%, radius 6 | bottom centre, 10 px up; width follows the longer line | ok | 640 ok | 58 (vitals) ok |
| instrument.divider | 676 | 22 | 1 | 28 | #F2EEE4 25% | line | | | |
| instrument.attitude | 693 | 20 | 64 | 31 | #F2EEE4 | attitude: wings #B9B3A7 2 px at 0-14 and 50-64; deck bar #F2EEE4 3 px, 44 long, roll x3, pitch 2 px/deg, clamp 10 deg; shown here: roll 1.2 deg, pitch -0.4 deg | | | |
| wheel.guide | 380 | 190 | 520 | 420 | #F2EEE4 22% | ellipse: 2 px outline through the chip centres | | | |
| wheel.ring | 547 | 307 | 186 | 186 | #F2EEE4 30% | circle: 2 px ring, radius 93 | | | |
| wheel.pointer | 631 | 293 | 18 | 12 | #F5B841 | triangle: on the ring, turned toward the lit piece (108 deg) | | | |
| vitals.oxygen.bar | 108 | 675 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.warmth.bar | 108 | 706 | 112 | 6 | #F2EEE4 | temperature scale: 0-50 C; 10-40 C band #F2EEE4 at 42%; tick 2 x 12 at 22 C | | | |
| vitals.water.bar | 108 | 737 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.battery.bar | 108 | 768 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |

Text boxes (slot = the space the text may use; widths in px; contrast is the lowest WCAG ratio over every second pixel under the text, after its plate, over this frame's background, the bright `sky` capture and the dark `dive` capture):

| id | shown | longest it must hold | font | px (UMG) | colour | slot x, y, w × h | shown w | longest w | spare | pad L/R/T/B | nearest text | contrast frame / sky / dive | ok |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| instrument.altitude | +7 m | −2,500 m | Roboto Bold | 26 (19.5) | #F2EEE4 | 543, 20, 117 × 31 | 58.1 | 109.8 | 7.2 | 36/113/10/11 | 129 (wheel.chip0.label) | 13.1 / 12.9 / 10.1 | ok |
| wheel.chip0.label | Floor frame | = | Roboto Medium | 16 (12) | #F2EEE4 | 598, 180, 84 × 19 | 82.9 | 82.9 | 1.1 | 16/16/10/10 | 129 (instrument.altitude) | 10.6 / 9.7 / 11.6 | ok |
| wheel.chip1.label | Straight pipe | = | Roboto Medium | 16 (12) | #F2EEE4 | 746, 220, 94 × 19 | 91.1 | 91.1 | 2.9 | 16/16/10/10 | 231 (wheel.chip9.label) | 10.2 / 10.1 / 12.5 | ok |
| wheel.chip2.label | Elbow | = | Roboto Medium | 16 (12) | #F2EEE4 | 865, 325, 44 × 19 | 43.1 | 43.1 | 0.9 | 16/16/10/10 | 111 (wheel.chip3.label) | 9.5 / 11.9 / 14.8 | ok |
| wheel.chip3.label | Tee | = | Roboto Bold | 16 (12) | #15120C | 874, 455, 26 × 19 | 25.2 | 25.2 | 0.8 | 16/16/10/10 | 111 (wheel.chip2.label) | 10.5 / 10.5 / 10.5 | ok |
| wheel.chip4.label | Valve | = | Roboto Medium | 16 (12) | #F2EEE4 | 773, 560, 40 × 19 | 39.1 | 39.1 | 0.9 | 16/16/10/10 | 182 (hint.status) | 15 / 13.8 / 15.2 | ok |
| wheel.chip5.label | Tank | = | Roboto Medium | 16 (12) | #F2EEE4 | 622, 600, 36 × 19 | 34.3 | 34.3 | 1.7 | 16/16/10/10 | 142 (hint.status) | 15 / 13.6 / 15.2 | ok |
| wheel.chip6.label | Scoop | = | Roboto Medium | 16 (12) | #F2EEE4 | 464, 560, 46 × 19 | 45.3 | 45.3 | 0.7 | 16/16/10/10 | 182 (hint.status) | 15 / 13.6 / 15.1 | ok |
| wheel.chip7.label | Condenser | = | Roboto Medium | 16 (12) | #F2EEE4 | 354, 455, 78 × 19 | 77.4 | 77.4 | 0.6 | 16/16/10/10 | 111 (wheel.chip8.label) | 14.9 / 13.2 / 15.1 | ok |
| wheel.chip8.label | Burner | = | Roboto Medium | 16 (12) | #F2EEE4 | 369, 325, 48 × 19 | 47.7 | 47.7 | 0.3 | 16/16/10/10 | 111 (wheel.chip7.label) | 10.4 / 12 / 14.8 | ok |
| wheel.chip9.label | Reactor | = | Roboto Medium | 16 (12) | #F2EEE4 | 459, 220, 56 × 19 | 55.4 | 55.4 | 0.6 | 16/16/10/10 | 231 (wheel.chip1.label) | 10.3 / 9.8 / 12.6 | ok |
| wheel.centre.name | Tee | Straight pipe | Roboto Bold | 20 (15) | #F2EEE4 | 582, 372, 116 × 24 | 31.5 | 115.4 | 0.6 | 16/16/10/41 | 12 (wheel.centre.mass) | 14.5 / 11.6 / 13.8 | ok |
| wheel.centre.mass | 12 kg | 1,200 kg | Roboto Medium | 16 (12) | #B9B3A7 | 582, 408, 116 × 19 | 39.4 | 61.1 | 54.9 | 16/16/46/10 | 12 (wheel.centre.name) | 8.1 / 6.5 / 7.6 | ok |
| vitals.oxygen.label | Oxygen | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 668, 64 × 19 | 53.3 | 51.5 | 10.7 | 16/216/10/103 | 12 (vitals.warmth.label) | 8.7 / 8.3 / 8.6 | ok |
| vitals.oxygen.value | 82% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 668, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/10/103 | 12 (vitals.warmth.value) | 15.4 / 14.2 / 15.1 | ok |
| vitals.warmth.label | Warmth | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 699, 64 × 19 | 56.2 | 51.5 | 7.8 | 16/216/41/72 | 12 (vitals.oxygen.label) | 8.8 / 8.3 / 8.6 | ok |
| vitals.warmth.value | 22 °C | −40 °C | Roboto Bold | 16 (12) | #F2EEE4 | 232, 699, 60 × 19 | 38.8 | 47.6 | 12.4 | 216/20/41/72 | 12 (vitals.oxygen.value) | 15.5 / 14.2 / 15.1 | ok |
| vitals.water.label | Water | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 730, 64 × 19 | 42 | 51.5 | 12.5 | 16/216/72/41 | 12 (vitals.warmth.label) | 8.8 / 8.4 / 8.6 | ok |
| vitals.water.value | 64% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 730, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/72/41 | 12 (vitals.warmth.value) | 15.5 / 14.3 / 15.1 | ok |
| vitals.battery.label | Battery | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 761, 64 × 19 | 51.5 | 51.5 | 12.5 | 16/216/103/10 | 12 (vitals.water.label) | 8.8 / 8.4 / 8.7 | ok |
| vitals.battery.value | 71% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 761, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/103/10 | 12 (vitals.water.value) | 15.6 / 14.5 / 15.2 | ok |
| hint.status | Push the right stick toward a piece, then let go of Y to pick it. | Straight pipe, turned 270°. The railing, cabin or canisters are in the way. | Roboto Medium | 16 (12) | #F2EEE4 | 386.5, 761, 507 × 19 | 432.5 | 506.8 | 0.2 | 16.5/16.5/10/10 | 94.5 (vitals.battery.value) | 11.7 / 14.2 / 15.2 | ok |

#### Frame `04-build-place.png` (1280×800, over the `deck` capture)

Plates and shapes:

| id | x | y | w | h | fill | anchoring and notes | edges | centre x | nearest plate |
|---|---|---|---|---|---|---|---|---|---|
| instrument | 507 | 10 | 266 | 52 | #0A0C0F 72%, radius 6 | top centre, 10 px down; caution: 2 px amber border; danger: red plate | ok | 640 ok | 596 (vitals) ok |
| vitals | 16 | 658 | 296 | 132 | #0A0C0F 72%, radius 6 | bottom left, 16 px in, 10 px up | ok |  | 19 (hint) ok |
| hint | 331 | 713 | 618 | 77 | #0A0C0F 72%, radius 6 | bottom centre, 10 px up; width follows the longer line | ok | 640 ok | 8 (prompt) ok |
| prompt | 541 | 663 | 198 | 42 | #0A0C0F 72%, radius 6 | bottom centre; one line; shows while something usable is under the crosshair | ok | 640 ok | 8 (hint) ok |
| instrument.divider | 676 | 22 | 1 | 28 | #F2EEE4 25% | line | | | |
| instrument.attitude | 693 | 20 | 64 | 31 | #F2EEE4 | attitude: wings #B9B3A7 2 px at 0-14 and 50-64; deck bar #F2EEE4 3 px, 44 long, roll x3, pitch 2 px/deg, clamp 10 deg; shown here: roll 1.2 deg, pitch -0.4 deg | | | |
| crosshair | 636 | 396 | 8 | 8 | #F2EEE4 | ring: 8 px ring, 2 px, when something usable is under it | | | |
| vitals.oxygen.bar | 108 | 675 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.warmth.bar | 108 | 706 | 112 | 6 | #F2EEE4 | temperature scale: 0-50 C; 10-40 C band #F2EEE4 at 42%; tick 2 x 12 at 22 C | | | |
| vitals.water.bar | 108 | 737 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.battery.bar | 108 | 768 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| hint.legend.0 | 347 | 754 | 38 | 26 | #2A2D33 | glyph: shoulder RT; edge #FFFFFF at 55% 1.5 px | | | |
| hint.legend.2 | 453 | 754 | 38 | 26 | #2A2D33 | glyph: shoulder LT; edge #FFFFFF at 55% 1.5 px | | | |
| hint.legend.4 | 577 | 754 | 38 | 26 | #2A2D33 | glyph: shoulder LB; edge #FFFFFF at 55% 1.5 px | | | |
| hint.legend.5 | 627 | 754 | 38 | 26 | #2A2D33 | glyph: shoulder RB; edge #FFFFFF at 55% 1.5 px | | | |
| hint.legend.7 | 726 | 754 | 26 | 26 | #2A2D33 | glyph: face Y; edge #FFFFFF at 55% 1.5 px | | | |
| hint.legend.9 | 829 | 754 | 26 | 26 | #2A2D33 | glyph: dpad; edge #FFFFFF at 55% 1.5 px | | | |
| prompt.0 | 557.5 | 671 | 26 | 26 | #2A2D33 | glyph: face X; edge #FFFFFF at 55% 1.5 px | | | |

Text boxes (slot = the space the text may use; widths in px; contrast is the lowest WCAG ratio over every second pixel under the text, after its plate, over this frame's background, the bright `sky` capture and the dark `dive` capture):

| id | shown | longest it must hold | font | px (UMG) | colour | slot x, y, w × h | shown w | longest w | spare | pad L/R/T/B | nearest text | contrast frame / sky / dive | ok |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| instrument.altitude | +7 m | −2,500 m | Roboto Bold | 26 (19.5) | #F2EEE4 | 543, 20, 117 × 31 | 58.1 | 109.8 | 7.2 | 36/113/10/11 | 622 (prompt.1) | 13.1 / 12.9 / 10.1 | ok |
| vitals.oxygen.label | Oxygen | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 668, 64 × 19 | 53.3 | 51.5 | 10.7 | 16/216/10/103 | 12 (vitals.warmth.label) | 8.7 / 8.3 / 8.6 | ok |
| vitals.oxygen.value | 82% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 668, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/10/103 | 12 (vitals.warmth.value) | 15.4 / 14.2 / 15.1 | ok |
| vitals.warmth.label | Warmth | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 699, 64 × 19 | 56.2 | 51.5 | 7.8 | 16/216/41/72 | 12 (vitals.oxygen.label) | 8.8 / 8.3 / 8.6 | ok |
| vitals.warmth.value | 22 °C | −40 °C | Roboto Bold | 16 (12) | #F2EEE4 | 232, 699, 60 × 19 | 38.8 | 47.6 | 12.4 | 216/20/41/72 | 12 (vitals.oxygen.value) | 15.5 / 14.2 / 15.1 | ok |
| vitals.water.label | Water | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 730, 64 × 19 | 42 | 51.5 | 12.5 | 16/216/72/41 | 12 (vitals.warmth.label) | 8.8 / 8.4 / 8.6 | ok |
| vitals.water.value | 64% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 730, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/72/41 | 12 (vitals.warmth.value) | 15.5 / 14.3 / 15.1 | ok |
| vitals.battery.label | Battery | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 761, 64 × 19 | 51.5 | 51.5 | 12.5 | 16/216/103/10 | 12 (vitals.water.label) | 8.8 / 8.4 / 8.7 | ok |
| vitals.battery.value | 71% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 761, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/103/10 | 12 (vitals.water.value) | 15.6 / 14.5 / 15.2 | ok |
| hint.status | Tee, turned 90°. The railing, cabin or canisters are in the way. | Straight pipe, turned 270°. The railing, cabin or canisters are in the way. | Roboto Medium | 16 (12) | #F5B841 | 386.5, 723, 507 × 19 | 432.8 | 506.8 | 0.2 | 55.5/55.5/10/48 | 15.5 (hint.legend.1) | 7.7 / 9.1 / 9.9 | ok |
| hint.legend.0.letter | RT | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 347, 758.5, 38 × 17 | 16.6 | 16.6 | 21.4 | icon | 12 (hint.legend.1) | 11.9 / 11.9 / 11.9 | ok |
| hint.legend.1 | Place | = | Roboto Medium | 16 (12) | #F2EEE4 | 397, 757.5, 40 × 19 | 39.9 | 39.9 | 0.1 | 66/512/44.5/13.5 | 12 (hint.legend.0.letter) | 15.4 / 14.7 / 15.2 | ok |
| hint.legend.2.letter | LT | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 453, 758.5, 38 × 17 | 14.4 | 14.4 | 23.6 | icon | 12 (hint.legend.3) | 11.9 / 11.9 / 11.9 | ok |
| hint.legend.3 | Remove | = | Roboto Medium | 16 (12) | #F2EEE4 | 503, 757.5, 58 × 19 | 57.9 | 57.9 | 0.1 | 172/388/44.5/13.5 | 12 (hint.legend.2.letter) | 15.4 / 14.5 / 15.2 | ok |
| hint.legend.4.letter | LB | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 577, 758.5, 38 × 17 | 16.7 | 16.7 | 21.3 | icon | 12 (hint.legend.5.letter) | 11.9 / 11.9 / 11.9 | ok |
| hint.legend.5.letter | RB | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 627, 758.5, 38 × 17 | 17.8 | 17.8 | 20.2 | icon | 12 (hint.legend.4.letter) | 11.9 / 11.9 / 11.9 | ok |
| hint.legend.6 | Turn | = | Roboto Medium | 16 (12) | #F2EEE4 | 677, 757.5, 33 × 19 | 32.6 | 32.6 | 0.4 | 346/239/44.5/13.5 | 12 (hint.legend.5.letter) | 12.2 / 14.2 / 15.4 | ok |
| hint.legend.7.letter | Y | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 726, 758.5, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (hint.legend.8) | 11.9 / 11.9 / 11.9 | ok |
| hint.legend.8 | Pieces | = | Roboto Medium | 16 (12) | #F2EEE4 | 764, 757.5, 49 × 19 | 48.1 | 48.1 | 0.9 | 433/136/44.5/13.5 | 12 (hint.legend.7.letter) | 12.3 / 14.2 / 15.5 | ok |
| hint.legend.10 | Put away | = | Roboto Medium | 16 (12) | #F2EEE4 | 867, 757.5, 66 × 19 | 65.3 | 65.3 | 0.7 | 536/16/44.5/13.5 | 15.5 (hint.status) | 12 / 14.5 / 15.5 | ok |
| prompt.0.letter | X | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 557.5, 675.5, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (prompt.1) | 11.9 / 11.9 / 11.9 | ok |
| prompt.1 | Open the valve. | Close the valve. | Roboto Medium | 18 (13.5) | #F2EEE4 | 595.5, 673, 127 × 22 | 123.4 | 126.7 | 0.3 | 54.5/16.5/10/10 | 12 (prompt.0.letter) | 13.5 / 13.9 / 15.2 | ok |

Sentence catalogue: Build hint status (16 px Medium); space: the hint plate’s text width when no wider than 608 px

| sentence | width | space | spare | ok |
|---|---|---|---|---|
| Straight pipe, turned 270°. It fits here. | 267.4 | 608 | 340.6 | ok |
| Straight pipe, turned 270°. That spot is off the rig. | 353.3 | 608 | 254.7 | ok |
| Straight pipe, turned 270°. The deck is already floor there. | 410.9 | 608 | 197.1 | ok |
| Straight pipe, turned 270°. It has to touch the deck or another frame. | 486.4 | 608 | 121.6 | ok |
| Straight pipe, turned 270°. It overlaps another piece. | 371.7 | 608 | 236.3 | ok |
| Straight pipe, turned 270°. The railing, cabin or canisters are in the way. | 506.8 | 608 | 101.2 | ok |
| Straight pipe, turned 270°. You’re standing in the way. | 380.8 | 608 | 227.2 | ok |
| Straight pipe, turned 270°. The rig can only have one of these. | 439.2 | 608 | 168.8 | ok |
| Look at the floor within reach to place the straight pipe. | 394.1 | 608 | 213.9 | ok |
| Push the right stick toward a piece, then let go of Y to pick it. | 432.5 | 608 | 175.5 | ok |

#### Frame `05-helm-sky.png` (1280×800, over the `sky` capture)

Plates and shapes:

| id | x | y | w | h | fill | anchoring and notes | edges | centre x | nearest plate |
|---|---|---|---|---|---|---|---|---|---|
| helm.instrument | 350 | 10 | 580 | 111 | #0A0C0F 72%, radius 6 | top centre, 10 px down; caution: 2 px amber border; danger: red plate | ok | 640 ok | 8 (helm.card) ok |
| helm.card | 378 | 129 | 524 | 153 | #0A0C0F 72%, radius 6 | top centre, 8 px under the instrument; shows for 10 s after sitting down and while View is held | ok | 640 ok | 8 (helm.instrument) ok |
| vitals | 16 | 658 | 296 | 132 | #0A0C0F 72%, radius 6 | bottom left, 16 px in, 10 px up | ok |  | 376 (helm.card) ok |
| helm.systems | 868 | 627 | 396 | 163 | #0A0C0F 72%, radius 6 | bottom right, 16 px in, 10 px up | ok |  | 345 (helm.card) ok |
| helm.attitude | 850 | 49 | 64 | 31 | #F2EEE4 | attitude: wings #B9B3A7 2 px at 0-14 and 50-64; deck bar #F2EEE4 3 px, 44 long, roll x3, pitch 2 px/deg, clamp 10 deg; shown here: roll 0.6 deg, pitch 0.2 deg | | | |
| helm.card.row1.0 | 394 | 170 | 26 | 26 | #2A2D33 | glyph: dpad; edge #FFFFFF at 55% 1.5 px | | | |
| helm.card.row1.2 | 512 | 170 | 38 | 26 | #2A2D33 | glyph: shoulder RT; edge #FFFFFF at 55% 1.5 px | | | |
| helm.card.row1.4 | 634 | 170 | 38 | 26 | #2A2D33 | glyph: shoulder LT; edge #FFFFFF at 55% 1.5 px | | | |
| helm.card.row1.6 | 741 | 170 | 38 | 26 | #2A2D33 | glyph: shoulder LB; edge #FFFFFF at 55% 1.5 px | | | |
| helm.card.row2.0 | 394 | 208 | 26 | 26 | #2A2D33 | glyph: face Y; edge #FFFFFF at 55% 1.5 px | | | |
| helm.card.row2.2 | 548 | 208 | 26 | 26 | #2A2D33 | glyph: face X; edge #FFFFFF at 55% 1.5 px | | | |
| helm.card.row2.4 | 689 | 208 | 26 | 26 | #2A2D33 | glyph: stick L; edge #FFFFFF at 55% 1.5 px | | | |
| helm.card.row3.0 | 394 | 246 | 26 | 26 | #2A2D33 | glyph: stick R; edge #FFFFFF at 55% 1.5 px | | | |
| helm.card.row3.2 | 492 | 246 | 38 | 26 | #2A2D33 | glyph: shoulder RB; edge #FFFFFF at 55% 1.5 px | | | |
| helm.card.row3.4 | 608 | 246 | 26 | 26 | #2A2D33 | glyph: face B; edge #FFFFFF at 55% 1.5 px | | | |
| vitals.oxygen.bar | 108 | 675 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.warmth.bar | 108 | 706 | 112 | 6 | #F2EEE4 | temperature scale: 0-50 C; 10-40 C band #F2EEE4 at 42%; tick 2 x 12 at 22 C | | | |
| vitals.water.bar | 108 | 737 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.battery.bar | 108 | 768 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| helm.reactor.bar | 1008 | 644 | 112 | 6 | #7FD3EA | bar: track #FFFFFF at 18%, fill #7FD3EA from the left | | | |
| helm.burner.bar | 1008 | 675 | 112 | 6 | #7FD3EA | bar: track #FFFFFF at 18%, fill #7FD3EA from the left | | | |
| helm.vent.bar | 1008 | 706 | 112 | 6 | #7FD3EA | bar: track #FFFFFF at 18%, fill #7FD3EA from the left | | | |
| helm.oxygen.bar | 1008 | 768 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |

Text boxes (slot = the space the text may use; widths in px; contrast is the lowest WCAG ratio over every second pixel under the text, after its plate, over this frame's background, the bright `sky` capture and the dark `dive` capture):

| id | shown | longest it must hold | font | px (UMG) | colour | slot x, y, w × h | shown w | longest w | spare | pad L/R/T/B | nearest text | contrast frame / sky / dive | ok |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| helm.altitude.caption | Altitude | = | Roboto Medium | 14 (10.5) | #B9B3A7 | 366, 20, 140 × 17 | 49 | 49 | 91 | 16/424/10/84 | 12 (helm.altitude.value) | 8 / 8 / 6 | ok |
| helm.altitude.value | +7.1 m | −2,500.0 m | Roboto Bold | 26 (19.5) | #F2EEE4 | 366, 49, 140 × 31 | 80.6 | 132.3 | 7.7 | 16/424/39/41 | 12 (helm.altitude.caption) | 13.7 / 13.7 / 11.2 | ok |
| helm.climb.caption | Climb | = | Roboto Medium | 14 (10.5) | #B9B3A7 | 530, 20, 132 × 17 | 36.4 | 36.4 | 95.6 | 180/268/10/84 | 12 (helm.climb.value) | 7.6 / 7.6 / 6.1 | ok |
| helm.climb.value | +0.00 m/s | −9.99 m/s | Roboto Bold | 26 (19.5) | #F2EEE4 | 530, 49, 132 × 31 | 119.4 | 119.6 | 12.4 | 180/268/39/41 | 12 (helm.climb.caption) | 12.4 / 12.4 / 10.3 | ok |
| helm.target.caption | Hold target | = | Roboto Medium | 14 (10.5) | #B9B3A7 | 686, 20, 140 × 17 | 70 | 70 | 70 | 336/104/10/84 | 12 (helm.target.value) | 7.1 / 7.1 / 5.9 | ok |
| helm.target.value | +7.1 m | −2,500.0 m | Roboto Bold | 26 (19.5) | #F2EEE4 | 686, 49, 140 × 31 | 80.6 | 132.3 | 7.7 | 336/104/39/41 | 12 (helm.target.caption) | 12.4 / 12.4 / 10.3 | ok |
| helm.attitude.caption | Attitude | = | Roboto Medium | 14 (10.5) | #B9B3A7 | 850, 20, 64 × 17 | 49.9 | 49.9 | 14.1 | 500/16/10/84 | 24 (helm.target.caption) | 7.1 / 7.1 / 6 | ok |
| helm.hold.sentence | Altitude hold is on in normal mode and holding the target. | Altitude hold is on in economy mode and descending to the target. | Roboto Medium | 16 (12) | #7FD3EA | 366, 92, 548 × 19 | 410.6 | 474 | 74 | 16/16/82/10 | 12 (helm.altitude.value) | 8.3 / 8.3 / 7.1 | ok |
| helm.card.title | These are the helm controls. Hold View to see them again. | = | Roboto Medium | 16 (12) | #B9B3A7 | 431.5, 139, 417 × 19 | 416.5 | 416.5 | 0.5 | 53.5/53.5/10/124 | 15.5 (helm.card.row1.1) | 5.7 / 5.7 / 5.9 | ok |
| helm.card.row1.1 | Reactor | = | Roboto Medium | 16 (12) | #F2EEE4 | 432, 173.5, 56 × 19 | 55.4 | 55.4 | 0.6 | 54/414/44.5/89.5 | 15.5 (helm.card.title) | 10.9 / 10.9 / 11.6 | ok |
| helm.card.row1.2.letter | RT | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 512, 174.5, 38 × 17 | 16.6 | 16.6 | 21.4 | icon | 12 (helm.card.row1.3) | 11.9 / 11.9 / 11.9 | ok |
| helm.card.row1.3 | Burner | = | Roboto Medium | 16 (12) | #F2EEE4 | 562, 173.5, 48 × 19 | 47.7 | 47.7 | 0.3 | 184/292/44.5/89.5 | 12 (helm.card.row1.2.letter) | 10.2 / 10.2 / 11.4 | ok |
| helm.card.row1.4.letter | LT | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 634, 174.5, 38 × 17 | 14.4 | 14.4 | 23.6 | icon | 12 (helm.card.row1.5) | 11.9 / 11.9 / 11.9 | ok |
| helm.card.row1.5 | Vent | = | Roboto Medium | 16 (12) | #F2EEE4 | 684, 173.5, 33 × 19 | 32.8 | 32.8 | 0.2 | 306/185/44.5/89.5 | 12 (helm.card.row1.4.letter) | 9.7 / 9.7 / 11.5 | ok |
| helm.card.row1.6.letter | LB | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 741, 174.5, 38 × 17 | 16.7 | 16.7 | 21.3 | icon | 12 (helm.card.row1.7) | 11.9 / 11.9 / 11.9 | ok |
| helm.card.row1.7 | Dump ballast | = | Roboto Medium | 16 (12) | #F2EEE4 | 791, 173.5, 95 × 19 | 94.3 | 94.3 | 0.7 | 413/16/44.5/89.5 | 12 (helm.card.row1.6.letter) | 9.8 / 9.8 / 11.7 | ok |
| helm.card.row2.0.letter | Y | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 394, 212.5, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (helm.card.row2.1) | 11.9 / 11.9 / 11.9 | ok |
| helm.card.row2.1 | Altitude hold | = | Roboto Medium | 16 (12) | #F2EEE4 | 432, 211.5, 92 × 19 | 91.1 | 91.1 | 0.9 | 54/378/82.5/51.5 | 12 (helm.card.row2.0.letter) | 9.8 / 9.8 / 12.3 | ok |
| helm.card.row2.2.letter | X | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 548, 212.5, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (helm.card.row2.3) | 11.9 / 11.9 / 11.9 | ok |
| helm.card.row2.3 | Hold mode | = | Roboto Medium | 16 (12) | #F2EEE4 | 586, 211.5, 79 × 19 | 78.2 | 78.2 | 0.8 | 208/237/82.5/51.5 | 12 (helm.card.row2.2.letter) | 9.8 / 9.8 / 12.2 | ok |
| helm.card.row2.4.letter | L | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 689, 212.5, 26 × 17 | 7.8 | 7.8 | 18.2 | icon | 12 (helm.card.row2.5) | 11.9 / 11.9 / 11.9 | ok |
| helm.card.row2.5 | Hold target | = | Roboto Medium | 16 (12) | #F2EEE4 | 727, 211.5, 81 × 19 | 80 | 80 | 1 | 349/94/82.5/51.5 | 12 (helm.card.row2.4.letter) | 10.1 / 10.1 / 12.3 | ok |
| helm.card.row3.0.letter | R | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 394, 250.5, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (helm.card.row3.1) | 11.9 / 11.9 / 11.9 | ok |
| helm.card.row3.1 | Look | = | Roboto Medium | 16 (12) | #F2EEE4 | 432, 249.5, 36 × 19 | 35.2 | 35.2 | 0.8 | 54/434/120.5/13.5 | 12 (helm.card.row3.0.letter) | 11.1 / 11.1 / 14.2 | ok |
| helm.card.row3.2.letter | RB | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 492, 250.5, 38 × 17 | 17.8 | 17.8 | 20.2 | icon | 12 (helm.card.row3.3) | 11.9 / 11.9 / 11.9 | ok |
| helm.card.row3.3 | Zoom | = | Roboto Medium | 16 (12) | #F2EEE4 | 542, 249.5, 42 × 19 | 41.6 | 41.6 | 0.4 | 164/318/120.5/13.5 | 12 (helm.card.row3.2.letter) | 11 / 11 / 14.2 | ok |
| helm.card.row3.4.letter | B | = | Roboto Bold | 14 (10.5) | #F2EEE4 | 608, 250.5, 26 × 17 | 8.9 | 8.9 | 17.1 | icon | 12 (helm.card.row3.5) | 11.9 / 11.9 / 11.9 | ok |
| helm.card.row3.5 | Stand up | = | Roboto Medium | 16 (12) | #F2EEE4 | 646, 249.5, 64 × 19 | 63.5 | 63.5 | 0.5 | 268/192/120.5/13.5 | 12 (helm.card.row3.4.letter) | 11 / 11 / 13.9 | ok |
| vitals.oxygen.label | Oxygen | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 668, 64 × 19 | 53.3 | 51.5 | 10.7 | 16/216/10/103 | 12 (vitals.warmth.label) | 8.3 / 8.3 / 8.6 | ok |
| vitals.oxygen.value | 82% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 668, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/10/103 | 12 (vitals.warmth.value) | 14.2 / 14.2 / 15.1 | ok |
| vitals.warmth.label | Warmth | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 699, 64 × 19 | 56.2 | 51.5 | 7.8 | 16/216/41/72 | 12 (vitals.oxygen.label) | 8.3 / 8.3 / 8.6 | ok |
| vitals.warmth.value | 22 °C | −40 °C | Roboto Bold | 16 (12) | #F2EEE4 | 232, 699, 60 × 19 | 38.8 | 47.6 | 12.4 | 216/20/41/72 | 12 (vitals.oxygen.value) | 14.2 / 14.2 / 15.1 | ok |
| vitals.water.label | Water | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 730, 64 × 19 | 42 | 51.5 | 12.5 | 16/216/72/41 | 12 (vitals.warmth.label) | 8.4 / 8.4 / 8.6 | ok |
| vitals.water.value | 64% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 730, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/72/41 | 12 (vitals.warmth.value) | 14.3 / 14.3 / 15.1 | ok |
| vitals.battery.label | Battery | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 761, 64 × 19 | 51.5 | 51.5 | 12.5 | 16/216/103/10 | 12 (vitals.water.label) | 8.4 / 8.4 / 8.7 | ok |
| vitals.battery.value | 71% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 761, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/103/10 | 12 (vitals.water.value) | 14.5 / 14.5 / 15.2 | ok |
| helm.reactor.label | Reactor | Burner oxygen | Roboto Medium | 16 (12) | #B9B3A7 | 884, 637, 112 × 19 | 55.4 | 102.9 | 9.1 | 16/268/10/134 | 12 (helm.burner.label) | 7.9 / 7.9 / 8.5 | ok |
| helm.reactor.value | 80% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 1132, 637, 72 × 19 | 30.2 | 39.4 | 32.6 | 264/60/10/134 | 12 (helm.reactor.owner) | 14.6 / 14.6 / 15.9 | ok |
| helm.reactor.owner | auto | = | Roboto Medium | 14 (10.5) | #7FD3EA | 1216, 638, 32 × 17 | 27.8 | 27.8 | 4.2 | 348/16/11/135 | 12 (helm.reactor.value) | 10.1 / 10.1 / 10.9 | ok |
| helm.burner.label | Burner | Burner oxygen | Roboto Medium | 16 (12) | #B9B3A7 | 884, 668, 112 × 19 | 47.7 | 102.9 | 9.1 | 16/268/41/103 | 12 (helm.reactor.label) | 8 / 8 / 8.6 | ok |
| helm.burner.value | 0% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 1132, 668, 72 × 19 | 21 | 39.4 | 32.6 | 264/60/41/103 | 12 (helm.reactor.value) | 14.8 / 14.8 / 15.9 | ok |
| helm.burner.owner | auto | = | Roboto Medium | 14 (10.5) | #7FD3EA | 1216, 669, 32 × 17 | 27.8 | 27.8 | 4.2 | 348/16/42/104 | 12 (helm.burner.value) | 10.1 / 10.1 / 10.9 | ok |
| helm.vent.label | Vent | Burner oxygen | Roboto Medium | 16 (12) | #B9B3A7 | 884, 699, 112 × 19 | 32.8 | 102.9 | 9.1 | 16/268/72/72 | 12 (helm.burner.label) | 8.1 / 8.1 / 8.6 | ok |
| helm.vent.value | 0% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 1132, 699, 72 × 19 | 21 | 39.4 | 32.6 | 264/60/72/72 | 12 (helm.burner.value) | 14.9 / 14.9 / 15.9 | ok |
| helm.vent.owner | auto | = | Roboto Medium | 14 (10.5) | #7FD3EA | 1216, 700, 32 × 17 | 27.8 | 27.8 | 4.2 | 348/16/73/73 | 12 (helm.vent.value) | 10.2 / 10.2 / 10.9 | ok |
| helm.ballast.label | Ballast | Burner oxygen | Roboto Medium | 16 (12) | #B9B3A7 | 884, 730, 112 × 19 | 49.2 | 102.9 | 9.1 | 16/268/103/41 | 12 (helm.vent.label) | 8.1 / 8.1 / 8.6 | ok |
| helm.ballast.value | Shut | Dumping | Roboto Bold | 16 (12) | #F2EEE4 | 1132, 730, 72 × 19 | 33.5 | 64.8 | 7.2 | 264/60/103/41 | 12 (helm.vent.value) | 14.9 / 14.9 / 15.8 | ok |
| helm.oxygen.label | Burner oxygen | = | Roboto Medium | 16 (12) | #B9B3A7 | 884, 761, 112 × 19 | 102.9 | 102.9 | 9.1 | 16/268/134/10 | 12 (helm.ballast.label) | 8.1 / 8.1 / 8.6 | ok |
| helm.oxygen.value | 168 kg | 9,999 kg | Roboto Bold | 16 (12) | #F2EEE4 | 1132, 761, 72 × 19 | 49 | 62.3 | 9.7 | 264/60/134/10 | 12 (helm.ballast.value) | 15 / 15 / 15.8 | ok |

Sentence catalogue: Altitude hold sentence (16 px Medium); space: the 548 px slot in the helm instrument

| sentence | width | space | spare | ok |
|---|---|---|---|---|
| Altitude hold is off, so you’re flying by hand. | 311.8 | 548 | 236.2 | ok |
| Altitude hold is on in normal mode and holding the target. | 410.6 | 548 | 137.4 | ok |
| Altitude hold is on in normal mode and climbing to the target. | 437.2 | 548 | 110.8 | ok |
| Altitude hold is on in normal mode and descending to the target. | 458.5 | 548 | 89.5 | ok |
| Altitude hold is on in economy mode and holding the target. | 426.1 | 548 | 121.9 | ok |
| Altitude hold is on in economy mode and climbing to the target. | 452.7 | 548 | 95.3 | ok |
| Altitude hold is on in economy mode and descending to the target. | 474 | 548 | 74 | ok |

#### Frame `06-helm-dive.png` (1280×800, over the `dive` capture)

Plates and shapes:

| id | x | y | w | h | fill | anchoring and notes | edges | centre x | nearest plate |
|---|---|---|---|---|---|---|---|---|---|
| helm.instrument | 350 | 10 | 580 | 111 | #B2221A 92%, radius 6 | top centre, 10 px down; caution: 2 px amber border; danger: red plate | ok | 640 ok | 8 (warning.1) ok |
| warning.1 | 451 | 129 | 378 | 42 | #B2221A 92%, radius 6 | top centre, 8 px under the instrument; danger: red plate, white text, pulses | ok | 640 ok | 8 (helm.instrument) ok |
| warning.2 | 487 | 179 | 306 | 42 | #0A0C0F 72%, radius 6 | top centre, 8 px under the warning above; caution: dark plate, amber text and edge | ok | 640 ok | 8 (warning.1) ok |
| vitals | 16 | 658 | 296 | 132 | #0A0C0F 72%, radius 6 | bottom left, 16 px in, 10 px up | ok |  | 437 (warning.2) ok |
| helm.systems | 868 | 596 | 396 | 194 | #0A0C0F 72%, radius 6 | bottom right, 16 px in, 10 px up | ok |  | 375 (warning.2) ok |
| helm.attitude | 850 | 49 | 64 | 31 | #F2EEE4 | attitude: wings #B9B3A7 2 px at 0-14 and 50-64; deck bar #F2EEE4 3 px, 44 long, roll x3, pitch 2 px/deg, clamp 10 deg; shown here: roll -2.4 deg, pitch 1.1 deg | | | |
| warning.2.stripe | 487 | 179 | 4 | 42 | #F5B841 | stripe: caution marker on the plate's left edge | | | |
| vitals.oxygen.bar | 108 | 675 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.warmth.bar | 108 | 706 | 112 | 6 | #F2EEE4 | temperature scale: 0-50 C; 10-40 C band #F2EEE4 at 42%; tick 2 x 12 at 34 C | | | |
| vitals.water.bar | 108 | 737 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| vitals.battery.bar | 108 | 768 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| helm.reactor.bar | 1008 | 613 | 112 | 6 | #7FD3EA | bar: track #FFFFFF at 18%, fill #7FD3EA from the left | | | |
| helm.burner.bar | 1008 | 644 | 112 | 6 | #F2EEE4 | bar: track #FFFFFF at 18%, fill #F2EEE4 from the left | | | |
| helm.vent.bar | 1008 | 675 | 112 | 6 | #7FD3EA | bar: track #FFFFFF at 18%, fill #7FD3EA from the left | | | |
| helm.oxygen.bar | 1008 | 737 | 112 | 6 | #F5B841 | bar: track #FFFFFF at 18%, fill #F5B841 from the left | | | |
| helm.tow.bar | 1008 | 768 | 112 | 6 | #F5B841 | bar: track #FFFFFF at 18%, fill #F5B841 from the left | | | |

Text boxes (slot = the space the text may use; widths in px; contrast is the lowest WCAG ratio over every second pixel under the text, after its plate, over this frame's background, the bright `sky` capture and the dark `dive` capture):

| id | shown | longest it must hold | font | px (UMG) | colour | slot x, y, w × h | shown w | longest w | spare | pad L/R/T/B | nearest text | contrast frame / sky / dive | ok |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| helm.altitude.caption | Altitude | = | Roboto Medium | 14 (10.5) | #F2EEE4 | 366, 20, 140 × 17 | 49 | 49 | 91 | 16/424/10/84 | 12 (helm.altitude.value) | 5.6 / 6 / 5.6 | ok |
| helm.altitude.value | −2,441.3 m | −2,500.0 m | Roboto Bold | 26 (19.5) | #F2EEE4 | 366, 49, 140 × 31 | 132.3 | 132.3 | 7.7 | 16/424/39/41 | 12 (helm.altitude.caption) | 5.5 / 5.9 / 5.5 | ok |
| helm.climb.caption | Climb | = | Roboto Medium | 14 (10.5) | #F2EEE4 | 530, 20, 132 × 17 | 36.4 | 36.4 | 95.6 | 180/268/10/84 | 12 (helm.climb.value) | 5.6 / 5.9 / 5.6 | ok |
| helm.climb.value | −0.08 m/s | −9.99 m/s | Roboto Bold | 26 (19.5) | #F2EEE4 | 530, 49, 132 × 31 | 119.6 | 119.6 | 12.4 | 180/268/39/41 | 12 (helm.climb.caption) | 5.5 / 5.8 / 5.5 | ok |
| helm.target.caption | Hold target | = | Roboto Medium | 14 (10.5) | #F2EEE4 | 686, 20, 140 × 17 | 70 | 70 | 70 | 336/104/10/84 | 12 (helm.target.value) | 5.6 / 5.8 / 5.6 | ok |
| helm.target.value | −2,300.0 m | −2,500.0 m | Roboto Bold | 26 (19.5) | #F2EEE4 | 686, 49, 140 × 31 | 132.3 | 132.3 | 7.7 | 336/104/39/41 | 12 (helm.target.caption) | 5.5 / 5.8 / 5.5 | ok |
| helm.attitude.caption | Attitude | = | Roboto Medium | 14 (10.5) | #F2EEE4 | 850, 20, 64 × 17 | 49.9 | 49.9 | 14.1 | 500/16/10/84 | 24 (helm.target.caption) | 5.6 / 5.8 / 5.6 | ok |
| helm.hold.sentence | Altitude hold is on in economy mode and climbing to the target. | Altitude hold is on in economy mode and descending to the target. | Roboto Medium | 16 (12) | #F2EEE4 | 366, 92, 548 × 19 | 452.7 | 474 | 74 | 16/16/82/10 | 12 (helm.altitude.value) | 5.5 / 5.7 / 5.5 | ok |
| warning.1.0 | Crush depth is 59 m below you. Climb now. | = | Roboto Medium | 18 (13.5) | #F2EEE4 | 467, 139, 346 × 22 | 345.4 | 345.4 | 0.6 | 16/16/10/10 | 28 (helm.hold.sentence) | 5.6 / 5.5 / 5.6 | ok |
| warning.2.0 | The tow line is under heavy strain. | = | Roboto Medium | 18 (13.5) | #F5B841 | 503, 189, 274 × 22 | 273.4 | 273.4 | 0.6 | 16/16/10/10 | 28 (warning.1.0) | 7.8 / 6.3 / 7.8 | ok |
| vitals.oxygen.label | Oxygen | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 668, 64 × 19 | 53.3 | 51.5 | 10.7 | 16/216/10/103 | 12 (vitals.warmth.label) | 8.6 / 8.3 / 8.6 | ok |
| vitals.oxygen.value | 57% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 668, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/10/103 | 12 (vitals.warmth.value) | 15.1 / 14.2 / 15.1 | ok |
| vitals.warmth.label | Warmth | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 699, 64 × 19 | 56.2 | 51.5 | 7.8 | 16/216/41/72 | 12 (vitals.oxygen.label) | 8.6 / 8.3 / 8.6 | ok |
| vitals.warmth.value | 34 °C | −40 °C | Roboto Bold | 16 (12) | #F2EEE4 | 232, 699, 60 × 19 | 38.8 | 47.6 | 12.4 | 216/20/41/72 | 12 (vitals.oxygen.value) | 15.1 / 14.2 / 15.1 | ok |
| vitals.water.label | Water | Battery | Roboto Medium | 16 (12) | #B9B3A7 | 32, 730, 64 × 19 | 42 | 51.5 | 12.5 | 16/216/72/41 | 12 (vitals.warmth.label) | 8.6 / 8.4 / 8.6 | ok |
| vitals.water.value | 41% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 730, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/72/41 | 12 (vitals.warmth.value) | 15.1 / 14.3 / 15.1 | ok |
| vitals.battery.label | Battery | = | Roboto Medium | 16 (12) | #B9B3A7 | 32, 761, 64 × 19 | 51.5 | 51.5 | 12.5 | 16/216/103/10 | 12 (vitals.water.label) | 8.7 / 8.4 / 8.7 | ok |
| vitals.battery.value | 55% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 232, 761, 60 × 19 | 30.2 | 39.4 | 20.6 | 216/20/103/10 | 12 (vitals.water.value) | 15.2 / 14.5 / 15.2 | ok |
| helm.reactor.label | Reactor | Burner oxygen | Roboto Medium | 16 (12) | #B9B3A7 | 884, 606, 112 × 19 | 55.4 | 102.9 | 9.1 | 16/268/10/165 | 12 (helm.burner.label) | 8.5 / 7.9 / 8.5 | ok |
| helm.reactor.value | 100% | = | Roboto Bold | 16 (12) | #F2EEE4 | 1132, 606, 72 × 19 | 39.4 | 39.4 | 32.6 | 264/60/10/165 | 12 (helm.reactor.owner) | 15.9 / 14.4 / 15.9 | ok |
| helm.reactor.owner | auto | = | Roboto Medium | 14 (10.5) | #7FD3EA | 1216, 607, 32 × 17 | 27.8 | 27.8 | 4.2 | 348/16/11/166 | 12 (helm.reactor.value) | 10.9 / 9.9 / 10.9 | ok |
| helm.burner.label | Burner | Burner oxygen | Roboto Medium | 16 (12) | #B9B3A7 | 884, 637, 112 × 19 | 47.7 | 102.9 | 9.1 | 16/268/41/134 | 12 (helm.reactor.label) | 8.5 / 7.9 / 8.5 | ok |
| helm.burner.value | 65% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 1132, 637, 72 × 19 | 30.2 | 39.4 | 32.6 | 264/60/41/134 | 12 (helm.reactor.value) | 15.9 / 14.6 / 15.9 | ok |
| helm.burner.owner | you | auto | Roboto Medium | 14 (10.5) | #B9B3A7 | 1216, 638, 32 × 17 | 22.5 | 27.8 | 4.2 | 348/16/42/135 | 12 (helm.burner.value) | 8.9 / 8.2 / 8.9 | ok |
| helm.vent.label | Vent | Burner oxygen | Roboto Medium | 16 (12) | #B9B3A7 | 884, 668, 112 × 19 | 32.8 | 102.9 | 9.1 | 16/268/72/103 | 12 (helm.burner.label) | 8.6 / 8 / 8.6 | ok |
| helm.vent.value | 0% | 100% | Roboto Bold | 16 (12) | #F2EEE4 | 1132, 668, 72 × 19 | 21 | 39.4 | 32.6 | 264/60/72/103 | 12 (helm.burner.value) | 15.9 / 14.8 / 15.9 | ok |
| helm.vent.owner | auto | = | Roboto Medium | 14 (10.5) | #7FD3EA | 1216, 669, 32 × 17 | 27.8 | 27.8 | 4.2 | 348/16/73/104 | 12 (helm.vent.value) | 10.9 / 10.1 / 10.9 | ok |
| helm.ballast.label | Ballast | Burner oxygen | Roboto Medium | 16 (12) | #B9B3A7 | 884, 699, 112 × 19 | 49.2 | 102.9 | 9.1 | 16/268/103/72 | 12 (helm.vent.label) | 8.6 / 8.1 / 8.6 | ok |
| helm.ballast.value | Shut | Dumping | Roboto Bold | 16 (12) | #F2EEE4 | 1132, 699, 72 × 19 | 33.5 | 64.8 | 7.2 | 264/60/103/72 | 12 (helm.vent.value) | 15.9 / 14.9 / 15.9 | ok |
| helm.oxygen.label | Burner oxygen | = | Roboto Medium | 16 (12) | #F5B841 | 884, 730, 112 × 19 | 102.9 | 102.9 | 9.1 | 16/268/134/41 | 12 (helm.ballast.label) | 10.1 / 9.5 / 10.1 | ok |
| helm.oxygen.value | 42 kg | 9,999 kg | Roboto Bold | 16 (12) | #F5B841 | 1132, 730, 72 × 19 | 39.8 | 62.3 | 9.7 | 264/60/134/41 | 12 (helm.ballast.value) | 10.3 / 9.7 / 10.3 | ok |
| helm.tow.label | Tow line | Burner oxygen | Roboto Medium | 16 (12) | #F5B841 | 884, 761, 112 × 19 | 58.7 | 102.9 | 9.1 | 16/268/165/10 | 12 (helm.oxygen.label) | 10.1 / 9.5 / 10.1 | ok |
| helm.tow.value | 82% | 100% | Roboto Bold | 16 (12) | #F5B841 | 1132, 761, 72 × 19 | 30.2 | 39.4 | 32.6 | 264/60/165/10 | 12 (helm.oxygen.value) | 10.3 / 9.8 / 10.3 | ok |

<!-- tables:end -->
