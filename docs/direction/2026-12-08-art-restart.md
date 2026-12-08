<!-- PM's note: Steve's words are saved exactly as written. If Steve changes any of this, add a new dated file. -->

# The art starts again (2026-12-08)

After seeing Art E's polish pass and the missing parts (`art/archive/2026-12-08-earlier-passes/pxl/out/_preview/partsv.png`), Steve wrote:

> 2 not yet. Pause all agents. The art is still bad. Very bad. We need to start the art again from the ground up with a single image.

**What this means:**
- **Art E's missing parts aren't committed.** They're left uncommitted in `art/archive/2026-12-08-earlier-passes/pxl/`.
- **All agents are paused.** Dev D (art into the playable ship) and Art E (pxl assets) stop where they are.
- **The pxl art isn't the direction.** The art starts again from the ground up, beginning with a single image.
- **Open:** what "a single image" means, and how it's made. The PM has asked Steve.

## Steve's answer (2026-12-08)

The PM offered three meanings: (1) an agent draws one finished scene first, (2) Steve provides the image, or (3) the
ship is one fixed picture in the game. Steve wrote:

> I mean option 2. None of the pixel tools have allowed you to match my concept image yet.

**What this means:**
- **Steve makes the single image.** It's the source for all the game's art.
- **Agents rebuild every piece of the game to match it:** the player, rooms, hull, balloons, pipes, machines, crates,
  wrecks and the sky.
- **The game stays modular.** Option 3, one fixed picture for the ship, wasn't chosen.
- **The earlier art is set aside:** the pxl work (`art/archive/2026-12-08-earlier-passes/pxl/`), PixelLab (`art/archive/2026-12-08-earlier-passes/pixellab-character/`) and Aseprite
  (`art/archive/2026-12-08-earlier-passes/collection/`). It's kept for reference only.
- **Agents wait for Steve's image.** Dev D and Art E stay paused until it arrives.
- **Cut or redraw:** answered below. Every piece is redrawn.

## Cut or redraw (2026-12-08)

The PM asked whether agents may cut pieces straight from Steve's image (2) or must redraw everything to match it (1).
Steve wrote:

> 1. Write me a prompt to get what you need from my source image.

**What this means:**
- **Agents redraw every piece to match Steve's image.** They never cut its pixels into the game.
- **The PM wrote a prompt** for Steve's image tool, so the image shows everything the agents need. It's in
  [the source image prompt](../archive/2026-12-08-art-rules/source-image-prompt.md).

## The source image arrives (2026-12-08)

Steve sent the image made with [the prompt](../archive/2026-12-08-art-rules/source-image-prompt.md) and asked: "Good enough quality?" It's
saved as `docs/direction/reference-12-source-image.jpg` and listed in [the references](../agents/art.md) as the
source for all game art.

## Gameplay goes on, art waits (2026-12-08)

After Art F started the test slice, Steve wrote:

> Dev can finish up gameplay changes but no more art changes until we get the new mandate.

**What this means:**
- **A Dev builds Steve's version 6 gameplay notes** ([version 6 notes](2026-12-03-sixth-play.md)), on version 6
  without the pxl art. The work starts from `claude/playable-ship-v6-2aad30`, not Dev D's art branch.
- **No art goes into the game** until the redraw is settled. Gameplay uses the art version 6 already has, or simple
  stand-ins.
- **Dev D's art branch is parked:** `claude/playable-ship-v7-art-ed3db9` at `0ce9814`, not pushed.
- **Art F's test slice is how the new art direction gets decided,** so it carries on.

## Illustrated pixel art (2026-12-08, a trial)

After seeing Art F's test slice next to the source image (`art/redraw/compare.png`), Steve sent a full art direction,
"Art Direction: Transition to Illustrated Pixel Art", to pass to Art F to "see what they change". Its main points:
- Aim for hand-crafted, illustrated pixel art, between pixel art and painted storybook illustration, not a
  conventional 16-bit look.
- Build with irregular pixel clusters of varied sizes in pxl, not one consistent pixel size.
- Use warm, layered light with falloff, a distinct look for each material, and selective outlines in dark brown or
  charcoal rather than an outline around everything.
- Add depth with occlusion, soft shadows and light spill.
- Keep the layout, objects, dimensions and proportions unchanged.

**For now this is a trial on the middle-deck slice only.** If Steve adopts it, the style guide's "one pixel size, 1 px
outline everywhere, limited palette" rules change, and every art doc gets swept.

## Everything earlier is archived (2026-12-08)

Steve wrote:

> Any art materials from previous art agent passes, including instructions or limits you perceive me to have put in place, need to be dated and archived so we can truly just work on emulating the concept art as freely as possible.

**What this means:**
- **Every earlier art pass** moved to `art/archive/2026-12-08-earlier-passes/`.
- **Every earlier art rule and limit** moved to `docs/archive/2026-12-08-art-rules/`. That covers:
  - the old Art brief and rulebook;
  - the style guide (palette, sizes, grid, outlines);
  - the asset list;
  - the references rules;
  - the source image prompt;
  - the art direction notes.
- **The new Art brief** ([`docs/agents/art.md`](../agents/art.md)) has one goal: look like Steve's concept art, by any
  method. The only rules left are security, licences and team working.
- **Steve's concept images stay** in `docs/direction/`, with reference 12 as the target.
- **Earlier sections of this note** that mention a 16 px grid, a fixed player size or "one pixel size" are history.

## Gemini test: the boiler and the main character (2026-12-08)

Steve added a Gemini image skill and asked whether the PM could call it. With Steve's yes, the PM made two test pieces
from close-ups of reference 12: the boiler, then the main character, at the source's size. Steve said the character
was "the real test" and wrote:

> Yes it passes.

**What this means:**
- **Gemini, guided by close-ups of Steve's image, is the method that passed.** Each piece is made on a plain
  background, then cleaned up: snapped to its pixel grid and cut out.
- **The character is 49 by 107 pixels at the source's size.** That's about twice the height of the player in version 6.
- **Steve loaded $20 of Gemini credit.** Each image costs roughly 15 cents. The PM asks before larger batches.
- **Work so far:** `art/redraw/gemini/`, uncommitted.

## The game grows to fit the art (2026-12-08)

The cleaned-up character is 49 by 107 pixels, about twice the height of the version 6 player. The PM asked whether
to grow the game to fit the art, or shrink the art to fit the game. Steve wrote:

> Grow the game

**What this means:**
- **The art stays at the source's scale.** Every piece is drawn the size it is in reference 12.
- **The ship grows to match.** A Dev scales up the rooms, ladders, decks, crates and the player's body so they match
  the source image. The camera is adjusted so the view still feels right.
- **Gameplay should feel the same.** Speeds, jumps and reach scale with the world.

### Shape and camera (2026-12-08)

Dev E pointed out that doubling everything keeps today's roomy proportions, unlike the source image's ship. In the
source, rooms are about 1.2 character heights tall and the ship is about 9 characters long. Today, rooms are about 2.8
player heights and the ship is about 19 players long. The PM recommended doubling evenly and moving the camera closer.
Steve wrote:

> Yes, your picks

**What this means:**
- **Everything doubles evenly.** Play feels the same as version 7. Matching the source's tighter proportions can be
  looked at later, after Steve has played it.
- **The camera sits closer.** While walking, the player shows at the source's own size, about 107 pixels tall, so the
  new art shows every pixel. The storm and wheel views still pull back.

### How the growing is built (2026-12-08, PM and Dev E)

Dev E found that doubling every world number and halving the camera zoom gives exactly the same picture as moving the
camera closer. Godot's physics can't scale bodies through a parent, so a true doubling would mean changing hundreds of
numbers. So the world's numbers stay as they are. The camera moves closer so the player shows about 107 px tall while
walking, and art is drawn at the source's scale and placed at half size in the world, so it shows pixel for pixel on
screen. What Steve sees and how it plays are what Steve chose; only the way it's built changed.

## The sky (2026-12-08)

Gemini's first sky test (three layers) didn't pass. Steve wrote: "No quite. I like the original concept art sky better.
More gas giant/oranges/ghibli vibe." Steve then sent two more of their pictures, a title screen with a huge banded
planet and a play scene with teal storm clouds and a wreck on cables, and wrote about the sky made from them:

> It looks good but fyi the planet should be below you. We're just using it to show that we're soaring in a cloud layer above it

**What this means:**
- **The gas giant is below the ship, never hanging in the sky above.** Its banded, curving surface shows far below,
  so you can tell you're soaring in a cloud layer above it.
- **The sky's feel:** warm oranges and peaches, teal storm clouds, a Ghibli glow, as in reference 12 and Steve's two
  pictures.
- **Passed for now.** Steve passed the try with the planet below (`art/redraw/gemini/sky-plate-v3.png`): "2 good enough for now". Its bands are neater than Steve's pictures, so they may get another pass later.

## Art G's pieces pass (2026-12-08)

Art G made the walk cycle and idle for the character, cleaned up the boiler at the source's size, and split the sky
into 4 layers that repeat sideways (`art/redraw/gemini/ART-G-NOTES.md`). Steve wrote:

> Art G looks good!

**What this means:**
- **The character, walk, idle, boiler and sky layers are approved** as the first pieces of the new art.
- **Known flaws, for later:** the near arm stays swung forward in the walk; the boiler's fire doesn't flicker; the
  planet's horizon is flat, with faint folds where its bands are mirrored.
- **Next:** a Dev puts them in the game after Dev E's closer camera is done. The rest of the ship still needs making.
