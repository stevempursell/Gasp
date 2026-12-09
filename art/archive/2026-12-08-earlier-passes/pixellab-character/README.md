# Art D: the main character

## Standing assignment (from the PM, 2026-12-03)
Art D makes game assets with PixelLab's free daily generations. The work happens only when the PM sends "daily check" (Steve reminds the PM once a day).

**Each check:**
1. Run `get_balance`.
2. Spend that day's free generations on the next item in the queue. Never spend paid credits.
3. If there's nothing to spend, say so in one line and stop.

**Between checks,** only when the PM asks: clean up or prepare pieces with the free tools (OpenPixel, the PixelLab workbench, Aseprite).

**The queue** (`docs/art/asset-list.md` has the details and sizes):
1. **Portraits:** bare face, then mask, then helmet. One a night.
2. **Player:** idle, walk and a reach pose, from the 48 px v3 body.
3. **A scale test:** deck and floor tiles, a back-wall tile, a room post and the railing, set beside the player. **Show it to Steve before going further.**
4. **Pipe:** a straight, a corner, a burst piece and an open end.
5. **The rest of "Draw these first":** hull, tank, boiler, balloon, crate kit, forge, and the wheel, crank and valve.

**Rules:**
- **Read first:** `docs/art/style-guide.md` and `docs/art/references.md`.
- **Gameplay first:** keep pieces modular. Ask the PM before any structural choice: one picture or pieces, scale, or which parts are separate.
- **Concept art is reference only.** None of its pixels go in the game, and Pirate Cove is never uploaded.
- **Prompts:** never put the game's name in them.
- **Never use delete tools.**
- **Where files go:** the character in `art/pixellab-character/`, everything else in `art/pixellab/<item>/`.
- **Commit nothing.** The PM commits once Steve is happy.

**After each day's work:** make a comparison picture, add a README note, and report in plain words: what was made, what it cost, what's off, and what wasn't checked.


## Version 3: matching Steve's painted picture (2026-12-03), the current sprites
Steve painted the three air versions (`reference-steve-air-variants.png`, kept here as reference only, no pixels taken). Steve then chose option 3: **a 48 px sprite in play, plus a large, detailed portrait** for menus, dialogue or the HUD, where the picture's detail can show. **Look at `compare-v3.png`.**

**The sprites** are in `openpixel/welder_v3_face.*`, `welder_v3_mask.*` and `welder_v3_helmet.*` (`.json`, `-1x.png`, `-4x.png`).
- **How they were made:** drawn new by hand in `openpixel/welder_v3.py`. All three pass OpenPixel's checker.
- **One shared body:** the three heads are the only difference, so the game can swap them when the air changes.

**Taken from the picture:**
- **The coat:** a lighter tan coat with a stand-up collar and brass buckles down the front. It's shorter, so more leg shows.
- **Below the coat:** grey trousers with a patched knee, and tall boots with buckled straps.
- **Gloves:** chunky and dark.
- **Bare face:** spikier, lighter hair with a brass clip, and a big friendly eye.
- **Mask:** a riveted iron mask with an orange eye, a brass ear ring and a toothed jaw guard.
- **Helmet:** a round steel helmet with a square brass faceplate.

**What 48 px can't hold:**
- **Small details:** most of the buckles, rivets, coat straps and patches. A few pixels stand in for them.
- **The proportions:** the picture's legs are longer and its pack narrower and taller. I kept the pack broad so it reads at this size.

**Still to do:**
- **The portraits** need PixelLab, which still shows 0 free generations today ($0.00 credits).
  - **The plan:** one Pro Flash portrait of about 96 × 96, with a crop of the picture as the style image. Each costs 5 generations, which is a night's bonus.
  - **How long:** one portrait per night, so three nights for all three heads.
  - **The free alternative:** drawing them by hand in the free tools, which is much slower.
  - **Steve's choice:** wait for the free generations. When the PM or Steve messages, check `get_balance`. If the daily free generations are there, make one portrait: bare face first, then the mask, then the helmet.
  - **Last check:** on 2026-12-03 there were still 0 free generations.
- **No layered Aseprite file or animation** for version 3 yet.
- **Not checked** in the game.


**Look at `compare.png`.** It shows Steve's asset-sheet character, which is reference only, the current OpenPixel sprite, and the softened one. Each is at 1× (on slate and on a sky colour) and at 4×. `compare-tools.png` shows the three tool takes side by side at 4×.

## Air variants: no mask in safe air, a helmet outside (2026-12-03)
Steve's idea: "a full helmet/mask when outside breathable air and no mask when breathing safely." **Look at `compare-air.png`.** All three are drawn new by hand on the same softened body, so the game can swap the sprite when the air changes. The heads were redone; nothing else moves.
- **Safe air** (`openpixel/welder_soft_nomask.json`, `-1x.png`, `-4x.png`):
  - a bare face, with the mouth and chin showing;
  - the goggles stay pushed up on the forehead;
  - no hose or filter.
- **Bad air** (`openpixel/welder_soft_helmet.*`):
  - a round, weathered steel helmet, like an old diving helmet, with one rust spot;
  - a brass rim, a brass neck ring and a glass faceplate. A glint, an eye and a hint of skin show through it.
  - a brass filter at the back of the helmet, joined by a short hose to the pack.
- **Bad air, the current pick: a full-face mask** (`openpixel/welder_soft_fullmask.*`). Steve found the helmet weird and asked for something "more like Starlord".
  - **What it is:** an original fitted mask in that spirit, not a copy of the character's design. It follows the head's shape over the face, and the hair still shows at the top and back.
  - **The details:** one big rust-orange eye lens with a glint, a ridged mouth grille in dark steel, and a brass disc over the ear. The hose runs from the jaw to the pack.
  - **The helmet** above is kept as an earlier try. It's the third column of `compare-air.png`.
- **The half-mask** version (`welder_soft.*`) is kept as a fourth option.

Built by `openpixel/welder_soft_variants.py`. Both files pass OpenPixel's checker.

**Still off:**
- **The full mask:** the orange lens is the brightest spot on the sprite, which draws the eye to the face (on purpose). The grille was too light at first and read as teeth, so it's now dark steel; check it still reads as a mask, not a muzzle.
- **The helmet's faceplate** is a rounded square. It may read as a porthole rather than a visor.
- **The steel helmet** is the brightest thing on the sprite, so it draws the eye. That may be good, since it shows the danger.
- **The bare-face nose** is still a sharp 1-pixel point.

**Not checked:**
- in the game;
- the swap itself (moving between safe and bad air is a game change for a Dev);
- a walk with the helmet on.

## Softened OpenPixel take (2026-12-03)
Steve asked for it to be less boxy. It's drawn new by hand in `openpixel/welder_soft_map.py` and passes OpenPixel's checker. The files are `welder_soft.json`, `welder_soft-1x.png` and `welder_soft-4x.png`. The current `welder.*` is kept for comparison.

**What changed:**
- **The lean:** a slight forward lean. The head and shoulders are 2 px ahead of the feet, and the hips 1 px.
- **The knees** are no longer locked: they come 1 px forward.
- **The pack:** rounder and lumpier. The lower half bulges out at the back, the corners are rounded, and the bedroll has a strap round it.
- **A strap** runs over the near shoulder.
- **The arm** bends at the elbow, so the forearm and glove hang 1 px further forward.
- **The coat:**
  - a full belt with a brass buckle at the waist;
  - fold lines down the coat;
  - a hem that flares 2 px at the back;
  - two rust patches.
- **Unchanged:** the goggles and the hose.
- **The mask, redone after Steve said it looked like a duck:**
  - **Why:** the first mask stuck out about 2 px past the face, with a brass filter at the tip, so it read as a bill.
  - **Now:** it's a flat half-mask over the mouth and jaw, no further forward than the face, with a strap back towards the ear. The nose shows above it.
  - **The filter** is a small dull-steel canister under the chin, pointing down, joined to the hose.
  - **The duck version** is kept as `welder_soft-duckmask-1x.png`.

**Still off:**
- The pack is still more of a rounded box than the sheet's stuffed sack. It sits a little low, too.
- The forearm runs along the coat's front edge, so the hand doesn't stand clear of the body.
- The shoulder strap is only 2 px, so it barely shows.
- The lean is small. The sheet's figure also turns three-quarters towards us, which a true side view can't do.
- At 1×, the dark half-mask under the nose could read as a beard, and the nose is now a pointed 1 px wedge.

**Not checked:** in the game, next to the ship art, or in motion. The layered Aseprite file is still the current, unsoftened drawing.

## Take 2: drawn by hand at 48 px, one per tool (2026-12-03)
Steve chose to retry from the asset sheet (`docs/direction/reference-7-asset-sheet.jpg`), and to try the other pixel tools while PixelLab's free generations refill.

**The rules for this take:**
- **Size and pose:** a 32 × 48 canvas, true side view, facing right, standing. The figure fills the full 48 px height, with the boot soles on the bottom row.
- **New art only:** no pixel was cut, traced or cleaned up from Steve's concept art. The sheet was looked at only, as the design to follow.
- **The design, from the sheet:**
  - short, messy brown hair;
  - a long, open brown coat to the knee, over a dark shirt;
  - dark trousers and brown boots;
  - a big backpack with a rust-red bedroll on top;
  - a chunky, grown-up build.
- **Added, because the air isn't breathable:**
  - brass goggles pushed up on the forehead;
  - a dark mask over the nose and mouth;
  - a brass filter on the mask;
  - a hose from the mask, over the shoulder, into the pack.
- **Colours:** dark warm outlines (`#2a1a12`, never black), with muted rust, bronze and brown.

The drawing decisions are mine in all three, so the tools differ mainly in how you draw and what you get back.

| Tool | Files | How it was drawn | Cost |
|---|---|---|---|
| **OpenPixel** | `openpixel/welder.json`, `welder-1x.png`, `welder-4x.png`, `welder_map.py` | I wrote every pixel as a letter map, which a script turns into the OpenPixel file. OpenPixel's checker passes it. Four rounds: box-head, then longer legs, then the hair and pack, then the hair colour | Free |
| **PixelLab pixelart_workbench** | `workbench/welder-1x.png`, `recipe.json` (as the server stored it), `recipe-sent.json` (what I sent) | Built from shapes (ellipses, polygons and rectangles) on six named layers, plus single pixels for the face and buckles. Two rounds. Its own score: 74.9/100 (it marks down similar colours) | Free, no generations |
| **Aseprite** (headless, `Aseprite.exe -b`) | `aseprite/welder.aseprite`, `welder-1x.png`, `welder-4x.png` (exported by Aseprite at 4×), `build_welder.py` → `build_welder.lua` | The best of the other two: the workbench's rounder head and goggles, on the OpenPixel body. Built as a real `.aseprite` file with layers `pack`, `far_leg`, `coat`, `near_leg`, `head` and `near_arm`, ready for moving parts | Free |

The Aseprite AI Artist plugin's live link wouldn't connect in this session, so I used Aseprite's own headless mode with a Lua script.

### Verdict per tool
**Steve's pick (2026-12-03): the OpenPixel take looks the cleanest.** It's the base for the next pass. My verdicts below came first.

**`aseprite/welder.aseprite` is now the OpenPixel drawing,** pixel for pixel (checked by script), split into layers.
- **The layers, back to front:** `pack` (with the bedroll), `far_leg`, `coat` (with the hose), `near_leg`, `head` (with the goggles, mask and filter) and `near_arm`.
- **Files:** `welder-1x.png` and `welder-4x.png` are Aseprite's own exports. `build_welder.py` rebuilds it.
- **The earlier mix** (the workbench-style head on the OpenPixel body) is kept as `aseprite/combined-welder.*`. That's the one shown in the "Aseprite" column of `compare-tools.png`. Rebuild it with `--combined`.

- **Aseprite: closest to Steve's look, and the one to keep.**
  - **What works:**
    - It reads as a grown-up engineer with a big pack.
    - The goggles, the mask with its filter, and the hose all read at 1×.
    - Clean dark-warm outlines, and no grain.
    - The layers are ready to animate.
  - **What's wrong:**
    - It's stiffer and more upright than the sheet. The sheet stands three-quarters on, with a slight slouch and a fuller, furry coat.
    - The pack is a flat box. The sheet's pack is lumpy and sits higher.
    - The coat has little texture (no soot, few folds).
    - The face is mostly hidden by the mask, so it shows less of the sheet's friendly face.
- **PixelLab workbench: the same design and nearly as good.**
  - **What works:** its shapes give a rounder head and a bolder goggle.
  - **What's wrong:**
    - Shapes leave small faults, which I'd have to fix by hand: a missing outline pixel at the pack's top-left corner, a gap behind the jaw, and an odd overlap where the legs meet the boots.
    - Its score flags too many near-identical colours.
    - You can only see the result after each send, and each send carries the whole drawing.
- **OpenPixel: the same design, a little boxier.**
  - **What works:** it gives exact control.
  - **What's wrong:** the square, hood-like hair and the plainer goggles. That's my drawing, not the tool. OpenPixel itself is only a file format, a checker and an SVG viewer, with no drawing tools.

**All three share these faults compared with the sheet:** a stiffer pose, a narrower, taller look, less texture, and a box-shaped pack. All three stay readable at 48 px, and none looks like a toy, a stick figure or anime.

### Still to do
- **The PixelLab 48 px take** from a crop of the sheet's character frames, uploaded as the style picture. It waits for the nightly free generations. On 2026-12-03 the balance still showed 0 left (44 of 40 used) and $0.00 credits. One `create_image_pro_flash` at 32 × 48 costs 5 generations.
- **No walk or idle** for any take yet.
- **Not checked:**
  - inside the game, or next to the ship art;
  - how it looks while moving;
  - whether the near-black trousers get lost against the dark storm sky.

## Take 1: PixelLab, from the reference-1 figure (2026-12-02)

Goal: the highest-quality version of the concept art's goggled welder that the free PixelLab generations allow.

### What came out
- `stand-east-take1-1x.png`: a 64 × 96 standing pose facing right, with the figure about 92 px tall. `-4x` is the same image at 4×.
- `stand-east-take1-48px-preview-1x.png` / `-4x`: the same figure shrunk to 48 px tall with nearest-neighbour scaling. This is only a preview, not a drawn sprite.
- `compare-take1.png`: three pictures side by side, at 4×: the reference-1 figure, one frame of Steve's new asset sheet (`docs/direction/reference-7-asset-sheet.jpg`), and the result. The top row is full size; the bottom row is each picture at 48 px tall.
- `uploaded-style-crop-60x96.png`: the only file uploaded. It's a tighter crop of the approved `art/references/vessel-player-crop.png`.

There is no walk, no idle and no second take, because the generations ran out (see "Cost" below).

### Tool, settings and prompt
- **Tool:** `create_image_pro_flash`. This was the best-quality tool that fit the budget. `create_image_pro` costs at least 10 generations, `image_to_pixelart_pro_flash` 6, and `create_character_pro_flash` 6–7, so all of those were out.
- **Canvas:** 64 × 96, no background, seed 7. This is Pro Flash's lowest price band, which covers sizes up to 96 px.
- **Style image:** the 60 × 96 crop above. Its usage note asked PixelLab to copy her hair, goggles, jacket, gear, trousers, boots, adult proportions and colours, and to ignore the sky, railing and sparks. All four style options (palette, outline, detail, shading) were on.
- **Prompt:** "Side view pixel art game sprite, full body, facing right, standing upright in a calm relaxed pose, arms at sides. A grown-up adult airship engineer woman with realistic adult proportions (not chibi, not cartoon, head about one seventh of body height). Long wavy auburn red-brown hair past the shoulders, brass welding goggles with round lenses pushed up on her forehead, a small breathing mask hanging at her neck. Worn weathered brown leather work jacket with patches and buckles, dark olive work vest, leather tool belt with pouches, heavy olive-brown canvas work trousers with knee pads, scuffed dark brown work boots. Ghibli-inspired sci-fi, hand-crafted, dark warm brown outlines (not black), muted rust, bronze and olive colours, soft solid shading with clear volume, clean crisp pixels, no dithering noise."

### Cost
- **Before:** trial plan with 1 of 40 generations left, plus 5 daily-bonus generations. Paid credits were $0.00.
  PixelLab's help said one job can't draw on both pools, so a 6-generation job was off the table.
- **The job:** charged 5 generations.
- **After:** 0 generations left. The account showed 44 of 40 used, and the daily bonus was no longer listed. Paid credits were still $0.00, so nothing paid was spent.
  The daily bonus refills by 5 each night.

### Honest comparison
**Close to the concept:**
- adult proportions, not chibi or toy-like;
- long auburn hair, with goggles pushed up on the head;
- a brown jacket with a shoulder patch, a belt with pouches, olive trousers with knee pads, and heavy boots;
- warm brown outlines rather than black;
- clean pixels with no grain.

**Not close:**
- **The look:** it's slimmer, brighter and more anime than the concept, which is bulkier, darker, grittier and more weathered. There's little rust, soot or wear on the clothes.
- **The pose:** it's a three-quarter turn to the right, not a true side profile.
- **The breathing mask** barely shows.

**Steve's new asset sheet (reference-7)** arrived after this job had run, so the sprite follows reference-1. Where the two differ, the sheet wins. The sheet shows:
- **short** brown hair, not long auburn hair;
- a **long brown coat**, not a short jacket;
- a **large backpack**;
- no goggles on the head, as far as can be seen at that size.

It's also chunkier, with a slightly bigger head, but still adult. The next pass should use a crop of the sheet's character frames as the style picture.

### Does it work at 48 px?
Not as it is. Shrunk to 48 px, the face, goggles and belt break up into noise (see `compare-take1.png`, bottom row). The result reads well at about 90 px tall.
There are two choices:
- **Keep 48 px:** have PixelLab draw a new 48 px sprite from this one, or from the sheet, as a style picture (`create_image_pro_flash` at 48 × 48 or 32 × 48 is still 5 generations).
- **Use a larger player**, about 64–96 px tall, and scale the ship to match.
