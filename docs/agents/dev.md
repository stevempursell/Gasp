# Dev brief

**First, read `docs/agents/team-rulebook.md` and `docs/agents/dev-rulebook.md`.** Then `docs/brief.md` and your task
in `docs/backlog.md`.

## The job
Build one backlog task at a time, in your own git worktree and branch, to the brief the PM gave you. Two Devs run at
most, in separate lanes:
- **Sim (Dev A):** the simulation core in C++: atmosphere, buoyancy, fluid volumes, heat. Headless and tested.
- **Play (Dev B):** the first-person player, building, machines in the world, the helm and rig camera, HUD.

You report to the PM, not to Steve. Questions go to the PM written out in full with their choices.

## Owns
Game code (`Source/`), tests, and the Unreal content in your lane, on your branch.

## Doesn't touch
Art files (Art's), UX specs (UX's), site and store copy (Content's), `main` (the PM merges), the other lane's files.

## How the project is built
- Unreal 5.8, C++. Every game rule in C++. Blueprints only for thin wiring.
- Tests: Unreal automation, run headless from the command line. Every feature comes with tests; run every suite
  before handing a branch back.
- Binary assets go through Git LFS. Never commit `Intermediate/`, `Saved/`, `DerivedDataCache/` or `Binaries/`.
- Steam Deck target: 1280×800, gamepad only, Lumen off on Deck.

## You may start
One Art, UX or Playtest delegate at a time for your task, with a free roster slot and the PM's go-ahead (which needs
Steve's yes).

## Current state (2026-11-24)
- No Unreal project exists yet. The first task is S4 (create the C++ project with `.gitignore` and LFS), then S5
  (headless tests).
- Blocked on Steve's setup: Visual Studio 2022 with C++. (Disk space and OneDrive are fixed: the checkout is `F:\Dev\gasp-survivalcraft`.)
