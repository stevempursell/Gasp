# Roster

The PM keeps this file. Every running agent has a row. No agent starts another without a free slot, and the PM asks
Steve before starting any agent. When an agent finishes or is released, the PM frees its slot the same day.

## Limits (set by Steve, 2026-11-24; raised after the float test if the PC copes)

| Role | Max at once | Started by | Works in |
|---|---|---|---|
| PM | 1 | Steve | The main checkout. Owns `main`, the backlog, the roster, the release log and the rulebooks |
| Dev | 2 | the PM | Its own worktree and branch, one task each (since the Godot move, Devs build versions of the playable ship) |
| Art (any method that matches the concept art) | 1 | a Dev or the PM | Its own worktree and branch, or one art folder in the main checkout if it commits nothing |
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
| Dev E: version 7 gameplay from Steve's notes | Dev | Steve's version 6 notes: scoop all out or all in, set down anywhere with physics, useful crate items, see the hold, inventory screen from anywhere, one building grid. No art changes. **Next (changed 2026-12-10): the open-sky progression plan, step 1** (the city, the board, the currency, many places at once, ship plans and the shipyard), from [the progression proposal](../progression-proposal.md). This replaces the earlier "grow the game to the source image's scale" plan, after version 7 is committed | the PM, asked by Steve | 2026-12-08 | Its own worktree, from `claude/playable-ship-v6-2aad30` |
| Art G: clean up the Gemini art, walk cycle | Art | **Done 2026-12-08, Steve approved.** Walk, idle, boiler and 4 sky layers in `art/redraw/gemini/` | the PM, asked by Steve | 2026-12-08 | The main checkout, only in `art/redraw/gemini/`. Commits nothing |

**Direction change, 2026-12-10.** Steve approved the open-sky progression plan
([the progression proposal](../progression-proposal.md)). Its build order is now the top section of
`docs/backlog.md`. Every new Dev, Art, UX or Playtest brief starts from that plan, and each is a fresh session
(a new round of work counts as a new task). No new agent starts without Steve's yes, as before.

## Queue

| Requested | By | Role needed | For task |
|---|---|---|---|
