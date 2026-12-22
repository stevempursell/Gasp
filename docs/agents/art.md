# Art brief (from 2026-12-08)

## The job
Make the game's art look like Steve's concept art, as freely as it takes to get there.

The target is Steve's source image, `docs/direction/reference-12-source-image.jpg`. Steve's other concept art in
`docs/direction/reference-*.jpg` and `.png` is there for vibe and detail. Use any method, palette, pixel size,
outline style or tool that gets closest to it. The one thing that's fixed is the scale, below.

Steve's current direction is in [the art restart](../direction/2026-12-08-art-restart.md), including the
"illustrated pixel art" direction being tried now. Steve's words there win over anything else.

## The scale (Steve, 2026-12-22: "all new Art should be in the same scale")
**Everything is sized to the people.** The kid and the townsfolk are painted already, and a grown person is **60 units** tall. Ember Reach
is the picture to match. In the game's units:

| Thing | Tall |
| --- | --- |
| A grown person | 60 |
| A door | 66 to 78, so a bit taller than a person |
| A counter, a table, an anvil on its block | 25 to 40, waist high or a little over |
| A barrel or a tub | 25 to 40 |
| A ground-floor storey | about 100 to 130 |

A big thing can be as big as it likes (a furnace, a lift engine, a tower), but a door, a counter or a barrel near it has to be the right size, because
that's what people read the scale from. Pictures of places come out at about 2.3 pixels to a unit, so the lines are the same weight everywhere.

How to keep to it:
1. Put the game's own people in the layout guide, and draw a door and a counter there at the sizes above. People on their own weren't enough:
   Highstair and Cinder were painted from guides with people in them, and their doors still came out nearly twice too tall.
2. Before the picture goes in, make a sheet with `tools/scale_sheet.py`, which stands the people in front of it, and look at it.
3. If it came out too big, resize the whole picture. Don't leave it and don't resize the people.
4. A painted street says how tall its door is (`STREETS` in `city.gd`), and the check "cities" fails if it's outside 66 to 78.

## How ship art is made (Steve, 2026-12-10)

Ships, their rooms and their parts are modelled in Blender in the game's own measurements, rendered, and painted
over by Gemini as pixel art in the ship's own style, then cut into layers and pieces. The Second Wind's hold was the
goal: the "right side" Steve picked, painted from the render, not the render with a light paint pass. Anything
framing a room must look part of the hull: her own top plank runs over the hold and the posts tuck under it. The
method, scripts and renders are in `art/blender/` (see its README).

**Since 2026-12-12 there are no whole ships to paint** (Steve: "fully modular ships like FTL and No Man's Sky freighters,
but structured and hand painted"). The ship is put together in the game from painted pieces at the rooms' scale, 220 x 200
pixels a room. `prototypes/ship-builder/README.md` says how the pieces were painted and cut.

## What the new plan needs painted (from 2026-12-10)
Steve approved the open-sky progression plan, and [its art section](../progression-proposal.md) says what's wanted.
- **Hull pieces** (planks, beams, deck, rails, ladders, bow and stern parts): a first set is done. Finer versions are
  wanted, so a richer ship looks richer. A piece has to tile or stretch, because no two ships are the same shape.
- **Balloons and deck parts:** a first set is done. The three balloons are one painting at three sizes, and want their own.
- **Rooms:** 7 rooms, each in classes D to A, clean and damaged. Every room is one standard size, and every room
  has a doorway on each side and room for a ladder or hatch.
- **Deck fittings:** 6 fittings (balloon, burner, scoop, propeller, hull plating, lightning rod), each in classes D to A.
- **Wrecks:** a first set is done (2026-12-12): three holes, a snapped mast, a fallen balloon, broken rail, ropes, cloth and a bent propeller. The filter room has no damaged painting yet, so no wreck shows one.
- **The city:** one screen with the dock, the board and the shipyard. Its name, Ember Reach, is the current build's and Steve may change it.
- **Keeping the style from drifting:** one generation per room family (all four classes in one image), the same two style
  references every time, a magenta layout template, one locked master palette, damaged versions as edits of the clean
  sheet, and a script that checks every room in a ship. The prompt template is in the proposal.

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
