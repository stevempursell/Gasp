# Art brief (from 2026-12-08)

## The job
Make the game's art look like Steve's concept art, as freely as it takes to get there.

The target is Steve's source image, `docs/direction/reference-12-source-image.jpg`. Steve's other concept art in
`docs/direction/reference-*.jpg` and `.png` is there for vibe and detail. Use any method, scale, palette, pixel size,
outline style or tool that gets closest to it.

Steve's current direction is in [the art restart](../direction/2026-12-08-art-restart.md), including the
"illustrated pixel art" direction being tried now. Steve's words there win over anything else.

## How ship art is made (Steve, 2026-12-10)

Ships, their rooms and their parts are modelled in Blender in the game's own measurements, rendered, and painted
over by Gemini as pixel art in the ship's own style, then cut into layers and pieces. The Second Wind's hold is the
goal: the "right side" Steve picked, painted from the render, not the render with a light paint pass. Anything
framing a room must look part of the hull: her own top plank runs over the hold and the posts tuck under it. The
method, scripts and renders are in `art/blender/` (see its README).

This is for new ships and their parts, and for rooms. Ships that already have a painting keep it: a whole-ship
Second Wind trial (`art/blender/second_wind_full.py`) showed no gain in redrawing them (Steve, 2026-12-10).

## What the new plan needs painted (from 2026-12-10)
Steve approved the open-sky progression plan, and [its art section](../progression-proposal.md) says what's wanted. Each
ship is painted once, and rooms are separate pieces that drop into fixed slots, so no hull is ever generated or redrawn.
- **The First Gasp:** nothing new.
- **The Second Wind, the Pneuma Horizon and about 10 random-drop hulls:** each repainted with walkable room slots below
  deck, ladders and hatches.
- **Rooms:** 7 rooms, each in classes D to A, clean and damaged. Every slot is one standard size for now, and every room
  has a doorway on each side and room for a ladder or hatch.
- **Deck fittings:** 6 fittings (balloon, burner, scoop, propeller, hull plating, lightning rod), each in classes D to A.
- **Wrecks:** a damaged version of each hull layout; rooms and damage are added on top in code.
- **The city:** one screen with the dock, the board and the shipyard, and a picture of a finished ship for the shipyard's
  build menu. Its name, Ember Reach, is the current build's and Steve may change it.
- **Keeping the style from drifting:** one generation per room family (all four classes in one image), the same two style
  references every time, a magenta layout template, one locked master palette, damaged versions as edits of the clean
  sheet, and a script that checks every room in a ship's slots. The prompt template is in the proposal.

Steve's art direction below still wins, and painted quality still applies to every visible thing.

## Everything before is archived (2026-12-08)
Steve asked for every earlier art pass, and every art instruction or limit, to be dated and archived, so the work
starts free. None of it applies any more:
- **Earlier art:** `art/archive/2026-12-08-earlier-passes/`. This holds:
  - the first PixelLab pass;
  - the second pass (ship, player, deck);
  - Art C's Aseprite tests;
  - Art D's PixelLab character;
  - the tool tests;
  - Art E's pxl work.
- **Earlier rules:** `docs/archive/2026-12-08-art-rules/`. This holds:
  - the old Art brief and art rulebook;
  - the style guide (palette, sizes, grid, outlines);
  - the asset list;
  - the references rules;
  - the source image prompt;
  - the art direction notes from 2026-12-01 to 2026-12-07.

Look at them for history, not as rules.

## The only rules left
These cover security, licences and how the team works, not how the art looks.
- **No game name, and no Steve's name or email,** in prompts or uploads to any outside tool.
- **Never upload Pirate Cove** (`art/third-party/pirate-cove/`) to an AI tool, because its licence bans it. Using it
  by hand is fine.
- **PixelLab:**
  - free generations only, and ask the PM before anything paid;
  - never use its delete tools.
- **Record anything that ends up in the game** in [`docs/licenses.md`](../licenses.md).
- **Work where the PM says, and commit nothing** unless the PM says. The PM commits art once Steve is happy.
- **Report** in plain words, with pictures. Use they/them for Steve.
- **If you're unsure, ask the PM, and the PM asks Steve.**
