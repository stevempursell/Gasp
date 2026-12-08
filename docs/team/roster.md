# Roster

The PM keeps this file. Every running agent has a row. No agent starts another without a free slot, and the PM asks
Steve before starting any agent. When an agent finishes or is released, the PM frees its slot the same day.

## Limits (set by Steve, 2026-11-24; raised after the float test if the PC copes)

| Role | Max at once | Started by | Works in |
|---|---|---|---|
| PM | 1 | Steve | The main checkout. Owns `main`, the backlog, the roster, the release log and the rulebooks |
| Dev | 2 | the PM | Its own worktree and branch, one task each (since the Godot move, Devs build versions of the playable ship) |
| Art (2D pixel art: PixelLab, Aseprite, OpenPixel) | 1 | a Dev or the PM | Its own worktree and branch, or one art folder in the main checkout if it commits nothing |
| UX | 1 | a Dev or the PM | Its own worktree and branch |
| Playtest | 1 | a Dev or the PM | Its own worktree; plays builds and writes reports |
| Content | 0 for now | the PM | `site/` and `docs/store/` only, once the demo and store page need it |
| Distribution | 1 | Steve | A separate build folder outside the main checkout; checks out a tag and commits nothing |

**Rules that go with the limits**
- One delegate per Dev task at a time (an Art, UX or Playtest agent).
- If a role is full, the request waits in the queue below, oldest first unless Steve says otherwise.
- An agent that has waited on Steve for more than a day gives its slot back.
- Subagents inside a turn don't count; standing roles are always sessions.
- The PC has 32 GB of memory and a GTX 1060 with 6 GB. Godot is light, but the PM staggers long headless check runs
  between Devs.

## Running now

| Agent | Role | Task | Started by | Started | Branch or folder |
|---|---|---|---|---|---|
| This session | PM | Project setup | Steve | 2026-11-24 | `main` |
| Dev D: pxl art into the playable ship | Dev | **Paused by Steve 2026-12-08 (art restarting).** Put Art E's pxl art into version 6: sync script, pixel-crisp display, art states wired, three heads swapped by air, parallax storm sky, lights and effects. Gameplay unchanged | the PM, asked by Steve | 2026-12-07 | Its own worktree, from `claude/playable-ship-v6-2aad30` |
| Art E: main loop assets in pxl | Art | **Paused by Steve 2026-12-08 (art restarting); its slot goes to Art F, the session is kept, not archived.** The main loop in pxl from Steve's style sheet and end goal (`db7a53f`), polish pass (`a0b808d`). Now drawing the missing pieces: ladders, crane beam and trolley, propeller and engine, forge, ledger, burst pipe, and the highlight and sparkle samples | the PM, asked by Steve | 2026-12-07 | The main checkout, only in `art/pxl/`. Commits nothing |
| Art F: test slice from Steve's source image | Art | Redraw the middle deck of reference 12 at game size, as a test before the full redraw | the PM, asked by Steve | 2026-12-08 | The main checkout, only in `art/redraw/`. Commits nothing |
| Dev E: version 7 gameplay from Steve's notes | Dev | Steve's version 6 notes: scoop all out or all in, set down anywhere with physics, useful crate items, see the hold, inventory screen from anywhere, one building grid. No art changes | the PM, asked by Steve | 2026-12-08 | Its own worktree, from `claude/playable-ship-v6-2aad30` |

## Queue

| Requested | By | Role needed | For task |
|---|---|---|---|
