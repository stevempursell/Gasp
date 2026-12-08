# Art references: what Art agents may use, and how

> **The art restarts from Steve's single image (2026-12-08).** When it arrives, it becomes the source for all game
> art and the end goal, ahead of references 6 and 9. See [the art restart](../direction/2026-12-08-art-restart.md).

**Every Art agent reads this, plus [the style guide](style-guide.md), before starting.** Steve asked on 2026-12-03 that
all of these be marked as available to Art agents. Each row says what's allowed. **Steve's concept art is reference
only:** never put its pixels in the game (Steve, 2026-12-03: it's too grainy). Make new art from it instead.

Rules for everything below:
- **Never put the game's name, or Steve's name or email, in prompts or uploads.**
- **Keep the name sign blank and leave the HUD out of game art,** unless Steve says otherwise.
- **Gameplay comes first:** keep pieces modular, and keep usable things readable.
- **Record anything that ends up in the game** in [`docs/licenses.md`](../licenses.md).

## Steve's own concept art (Steve made and owns these)
**Allowed:** look at them, crop them as reference pictures, and upload them (or crops) to an image or pixel-art tool
(PixelLab or Steve's own image tool) as the style or design to follow when making new art.
**Not allowed:** cutting, tracing or cleaning up pieces of them for use in the game. Steve said they're too grainy to
use directly; they're only reference for new art.

| File | What's in it |
|---|---|
| `docs/direction/reference-1-vessel.jpg` | The ship in cutaway: wheelhouse, engine room, hammock bedroom, hold, workshop, the welder on deck, drone, sails, storm sky |
| `docs/direction/reference-2-seal.jpg` | Concept piece |
| `docs/direction/reference-3-style-board.jpg` | Style board |
| `docs/direction/reference-4-menu.jpg` | Menu concept |
| `docs/direction/reference-5-chemistry.jpg` | The ship with the chemistry lab: flasks, coils, intake horns |
| `docs/direction/reference-6-salvage.jpg` | **End goal (Steve, 2026-12-07).** The ship salvaging a mossy wreck with the crane, in a storm sky over the planet |
| `docs/direction/reference-7-asset-sheet.jpg` | **The asset sheet**, each item on a plain background (see [its note](../direction/2026-12-03-asset-sheet.md)):<ul><li>the main character in idle, walk, run, climb, hang, weld and crouch-weld poses;</li><li>drones, the crane and winch, cargo, gas bottles and hull plates;</li><li>consoles, the forge and workbench, the wheel;</li><li>canvas, ladders, stairs, scaffolding and pipe;</li><li>a ship section and a mossy wreck.</li></ul>**The best reference for how characters and props should look.** Not for cutting pieces out |
| `docs/direction/reference-8-style-sheet.jpg` | **Steve's style sheet** (2026-12-07): the palette with hex codes, the player and drone sizes, the 16 px grid, the outline colour, and sample props. Its numbers are written out in [the style guide](style-guide.md). **The spec for all new art** |
| `docs/direction/reference-9-gameplay-mock.jpg` | **End goal (Steve, 2026-12-07).** **An in-game mock** (2026-12-07): the cutaway ship in play, the welder, a drone, clouds and storm. The look to aim for. Its HUD, name sign and glass dome aren't decided |
| `docs/direction/reference-10-overview-paintover.jpg` | **Steve's render over Art E's pxl overview** (2026-12-07): the same ship with a painted storm sky, patched balloons with rope nets, worn and cluttered hull, hammocks and tools, lit burners and sparks. A guide to how far to push detail; the mock (reference 9) is still the true goal. Its HUD isn't decided |
| `docs/direction/reference-11-character-guide.png` | **The character guide (Steve, 2026-12-07).** The player in side view with three swappable heads on one body: bare face (spiky brown hair, brass hair clip), a riveted iron mask with a glowing orange eye, and a round steel helmet with a square brass faceplate. Tan coat with a stand-up collar and brass buckles, grey patched trousers, tall buckled boots, chunky gloves, a big pack with pouches and an orange bedroll. **This is the player design; it wins over the welder in the mocks** |
| `docs/direction/reference-12-source-image.jpg` | **The source image (Steve, 2026-12-08). All game art is redrawn to match it; never cut from it.** It shows the whole ship in cutaway on three decks: wheelhouse and hammock nook; boiler room with pipes and red valves, and the forge workshop; the hold with crates, barrels and the ledger lectern. Outside: two netted balloons with sails between, the propeller, the crane and hook, the scoop on its hose, and a blank sign. The player stands at half a deck's height. It's a JPEG with soft, uneven pixels, so match its shapes, layout and colours, not its exact pixels |
| `art/references/vessel-*-crop.png` | Crops of reference 1 (the ship, the figure, the sails), for use as reference pictures only |

The original brief that produced these is in the [style guide](style-guide.md). Steve uses it, together with earlier
images as references, to make more concept art. Ask the PM if a missing piece needs a new image from Steve.

## Pirate Cove v1.0 by bubbabba (bought by Steve)
`art/third-party/pirate-cove/`: four zips (day, sunset, night and cursed palettes). Unzip them into a scratch folder
to use them, and don't commit the unzipped files. It's a 16 px side-scroller pack with tiles, ship props, characters,
skies and light pools.

**Allowed:** crop, edit, recolour and combine its pieces, and put them in the game.
**Not allowed, by its licence:**
- **Don't upload it to AI tools** (PixelLab, image generators or similar). The licence bans using it to train AI
  models, and an upload could be used that way.
- **Don't share or commit the pack itself** outside this private repo, and don't sell it.

Use it as a look reference by eye, and copy or edit its pieces by hand or with Aseprite.

## Earlier art made for GASP (ours to reuse)
**Allowed:** crop, edit and reuse freely, and upload to PixelLab as a style reference.

| Folder | What it is |
|---|---|
| `art/first-pass/` | The first PixelLab pass: aviator player, hull pieces, balloons, deck props. Steve called it "close enough for now" |
| `art/ship/`, `art/player/`, `art/deck/` | The second PixelLab pass. Steve rejected it as grainy, so use it only for parts |
| `art/tool-test/boiler/` | The boiler made in Aseprite and in OpenPixel |
| `art/collection/` | Art C's Aseprite tests. **Style pass 2 is the current art** (`test/scale-test-style2.png`, and `style2/`). The cut tests are kept for reference only |
| `art/pixellab-character/` | Art D's main character from PixelLab (in progress) |

## Effects
[Sprite Fusion's free pixel-art effects](https://www.spritefusion.com/pixel-art-vfx) (MIT licence, according to its
FAQ) are code, not pictures. A Dev ports them to Godot. Check each download's licence text first.
