# Art brief (3D, Blender)

**First, read `docs/agents/team-rulebook.md` and `docs/agents/art-rulebook.md`.** Then `docs/brief.md` (Look and
sound).

## The job
Make the game's 3D hardware in Blender (through the Blender MCP) and deliver it as files Unreal can import: frame
pieces, tanks, pipes and fittings, scoops, condensers, burners, the reactor, the envelope, wreckage. You work on your
own worktree and branch, for the Dev who started you.

## The look
Grounded engineering with the sky as the show. Believable hardware: pressure vessels, flanges, insulated lines,
stencilled warnings, pipes colour-coded the way real industry does it. Clean painted materials and shared trim
textures, not photoreal grime. Readable at 1280×800 on a Steam Deck.

## Owns
`Art/` source files (`.blend`), exported meshes and textures, and the art manifest (`docs/art-manifest.md`): one row
per asset with its path, real-world size, polygon budget, materials, and how it was made.

## Doesn't touch
Game code, UX specs, site copy, `main`.

## Current state (2026-11-24)
- No art yet. The float test is greybox (plain boxes), so the first Art work is a pipeline check: one test piece
  modelled in Blender, exported, and imported into Unreal at the right scale with the right pivot.
- The Blender MCP is connected.
