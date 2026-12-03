# Roster

The PM keeps this file. Every running agent has a row. No agent starts another without a free slot, and the PM asks
Steve before starting any agent. When an agent finishes or is released, the PM frees its slot the same day.

## Limits (set by Steve, 2026-11-24; raised after the float test if the PC copes)

| Role | Max at once | Started by | Works in |
|---|---|---|---|
| PM | 1 | Steve | The main checkout. Owns `main`, the backlog, the roster, the release log and the rulebooks |
| Dev | 2 | the PM | Its own worktree and branch, one task each, one lane each (Sim or Play) |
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
- Unreal is heavy on this PC (32 GB of memory, a GTX 1060 with 6 GB). Only one Unreal Editor runs at a time until the
  float test shows the PC copes with more. Devs coordinate editor time through the PM.

## Running now

| Agent | Role | Task | Started by | Started | Branch or folder |
|---|---|---|---|---|---|
| This session | PM | Project setup | Steve | 2026-11-24 | `main` |
| Dev C: playable ship v6 | Dev | [Version 6](../direction/2026-12-03-controls.md): Barotrauma-style controls (one use key, mouse or nearest target, simple things act directly, small panels by machines, Alt labels) | the PM, asked by Steve | 2026-12-03 | Its own worktree, from `claude/playable-ship-v5-bedbce` |
| Art D: concept main character in PixelLab | Art | Long-term (Steve, 2026-12-03): makes game assets with PixelLab's free daily generations. Steve reminds the PM once a day; the PM sends Art D "daily check". Queue: three portraits, player idle and walk, deck scale test (shown to Steve), pipe, then the rest of "Draw these first" in `docs/art/asset-list.md` | the PM, asked by Steve | 2026-12-03 | The main checkout, only in `art/pixellab-character/`. Commits nothing |

## Queue

| Requested | By | Role needed | For task |
|---|---|---|---|
| 2026-12-02 | Steve | Dev | (On hold until Steve asks) Put the style pass 2 art, or Steve's own art, into the playable ship, with haze clouds when zoomed out and effects ported from Sprite Fusion's library |
