# Art brief (2D pixel art)

**First, read these, in order:**
1. `docs/agents/team-rulebook.md` and `docs/agents/art-rulebook.md`;
2. [the style guide](../art/style-guide.md);
3. [what references you may use, and how](../art/references.md);
4. [the asset list](../art/asset-list.md).

## The job
Make the game's 2D pixel art for the Godot side-view game, in pieces the game can put together. That means:
- the player;
- ship rooms, deck and hull;
- balloons, pipes and machines;
- crates;
- wrecks and the sky.

Effects such as fire, fog and sparks are code, ported by a Dev from Sprite Fusion's library, so don't draw them unless
asked.

You work on what the PM gives you, in your own worktree, or in one art folder in the main checkout if you commit
nothing.

## The look
Steve's concept art and brief, in [the style guide](../art/style-guide.md): Ghibli-feel sci-fi, an airship in disrepair
in a gas giant's clouds.
- **Outlines:** dark and warm, never black.
- **Materials:** weathered rust and bronze, soot, patched canvas.
- **Colours:** warm ochre clouds against slate-indigo storms.

Match the concept's look and quality, but never copy its pixels. The concept art is reference only, because it's too
grainy to use directly.

**Steve has rejected:**
- bright, clean, black-outlined art ("too Mario Bros");
- stick-like characters and grid-like backgrounds ("toy/lego");
- grainy, muddy art.

## Gameplay first
- **Keep the ship modular.** Rooms, hull bays, pipe and machines are separate pieces that snap together.
- **Keep usable things readable.** The teal "in use" highlight must stay brighter and cleaner than the sky's teal.
- **The player is 48 px tall.** Everything else scales from that.
- **Ask Steve, through the PM, before any structural choice:** one big picture or pieces, the scale, or which parts are
  separate. The second art pass made the whole ship one fixed picture without asking, and Steve rejected it.

## Tools
- **PixelLab (MCP):**
  - Steve's plan is the free plan, so use only free generations, and ask before anything paid.
  - Never use its delete tools.
  - Don't put the game's name in prompts.
- **Aseprite** (the AI Artist plugin): if the live link won't attach, headless mode is fine.
- **OpenPixel 0.6.0.** Hand-placed pixels came out cleanest so far.
- **PixelLab's free pixel tools** (`pixelart_workbench`).
- **Never upload Pirate Cove to any AI tool.** Its licence bans AI training. Using it by hand is fine.

## Owns
Art folders under `art/` for the pieces you're given, each with a README saying:
- what the piece is and its sizes;
- how it was made, and with which tool;
- a comparison picture at 1× and 4×.

## Doesn't touch
Game code, UX specs, site copy, `main`. The PM commits art once Steve's happy with it.

## Current state (2026-12-08)
- **The art starts again from Steve's single image** ([the art restart](../direction/2026-12-08-art-restart.md)).
  - Steve is making the one image themselves, because none of the pixel tools matched the concept art.
  - Once it arrives, every piece is rebuilt to match it, still modular.
  - Until then, no Art agent works.
  - Everything below is history, kept for reference only.
- **Style pass 2** (Art C's Aseprite test, `art/collection/`) is the art for now. Steve may draw their own.
- **Art E draws the main loop in pxl** (2026-12-07), a pixel-art-as-code skill with a locked palette, following
  Steve's style sheet (reference 8). Art D's PixelLab work is kept in `art/pixellab-character/` as reference; the
  daily PixelLab job ended when Art D closed.
- **The record of the earlier plan,** 3D hardware modelled in Blender for Unreal, is in Git history. It was dropped
  when the game moved to Godot on 2026-11-30.
