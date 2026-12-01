# Roster

The PM keeps this file. Every running agent has a row. No agent starts another without a free slot, and the PM asks
Steve before starting any agent. When an agent finishes or is released, the PM frees its slot the same day.

## Limits (set by Steve, 2026-11-24; raised after the float test if the PC copes)

| Role | Max at once | Started by | Works in |
|---|---|---|---|
| PM | 1 | Steve | The main checkout. Owns `main`, the backlog, the roster, the release log and the rulebooks |
| Dev | 2 | the PM | Its own worktree and branch, one task each, one lane each (Sim or Play) |
| Art (3D, Blender) | 1 | a Dev or the PM | Its own worktree and branch |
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
| dev-a-rules | Dev A | Rules test is on the shelf. Nothing built, and the session is idle | the PM, approved by Steve | 2026-11-30 | own worktree; only uses `prototypes/godot-rules-test/` |
| dev-a-play | Dev A | Playable ship: one short trip through the main loop, for Steve to play | the PM, approved by Steve | 2026-11-30 | own worktree; only uses `prototypes/playable-ship/` |

## Queue

| Requested | By | Role needed | For task |
|---|---|---|---|
| | | | Empty |
