<!-- PM's note: Steve's words are saved exactly as written. If Steve changes any of this, add a new dated file. -->

# The art starts again (2026-12-08)

After seeing Art E's polish pass and the missing parts (`art/pxl/out/_preview/partsv.png`), Steve wrote:

> 2 not yet. Pause all agents. The art is still bad. Very bad. We need to start the art again from the ground up with a single image.

**What this means:**
- **Art E's missing parts aren't committed.** They're left uncommitted in `art/pxl/`.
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
- **The earlier art is set aside:** the pxl work (`art/pxl/`), PixelLab (`art/pixellab-character/`) and Aseprite
  (`art/collection/`). It's kept for reference only.
- **Agents wait for Steve's image.** Dev D and Art E stay paused until it arrives.
- **Cut or redraw:** answered below. Every piece is redrawn.

## Cut or redraw (2026-12-08)

The PM asked whether agents may cut pieces straight from Steve's image (2) or must redraw everything to match it (1).
Steve wrote:

> 1. Write me a prompt to get what you need from my source image.

**What this means:**
- **Agents redraw every piece to match Steve's image.** They never cut its pixels into the game.
- **The PM wrote a prompt** for Steve's image tool, so the image shows everything the agents need. It's in
  [the source image prompt](../art/source-image-prompt.md).

## The source image arrives (2026-12-08)

Steve sent the image made with [the prompt](../art/source-image-prompt.md) and asked: "Good enough quality?" It's
saved as `docs/direction/reference-12-source-image.jpg` and listed in [the references](../art/references.md) as the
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
