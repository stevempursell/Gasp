# Dev brief

**First, read these:**
- `docs/agents/team-rulebook.md` and `docs/agents/dev-rulebook.md`. The Unreal-specific rules in the Dev rulebook are
  a record only, so skip them.
- [Steve's Godot direction](../direction/2026-11-30-godot-direction.md).
- [How the game plays](../direction/how-it-plays.md).
- [The playable ship](../direction/playable.md).
- The newest dated notes in `docs/direction/`, which hold Steve's feedback after each version.
- The brief the PM gave you.

## The job
Build the playable ship in Godot, one version at a time, in your own git worktree and branch, to the PM's brief.
**Fun comes first.** Build only what the brief asks for.

You report to the PM, not to Steve. Questions go to the PM written out in full with their choices.

## Owns
Game code, checks and the README in `prototypes/playable-ship/`, on your branch.

## Doesn't touch
Art files (Art's), UX specs (UX's), site and store copy (Content's), `main` (the PM merges), other Devs' branches.

## How the project is built
- **Godot 4.7.2, typed GDScript,** 2D side view.
  - The engine is at `C:\Users\Steve\Downloads\Godot_v4.7.2-stable_win64.exe\`, and there's a `_console.exe` next to it.
  - Run it with `--disable-vsync --max-fps 120`.
  - Import with `--headless --path . --import`.
- **The prototype lives on branches, not `main`.** Each version's branch is cut from the one before:
  - version 6 is `claude/playable-ship-v6-2aad30`, and it holds every earlier version's commits;
  - **only the newest playable branch is kept on GitHub** (Steve, 2026-12-03). When the PM pushes a new version, the
    older one is removed from GitHub and locally, after checking it's fully inside the new one.
- **Checks:** the `checks` folder runs headless. A robot plays scripted trips with simulated input. Every change keeps
  them passing, and new features add checks.
- **Screenshots** go in the prototype's git-ignored `captures/` folder.
- **Steve plays a copy** the PM makes with `git archive`, started with `play.ps1`.
- **Controls:** keyboard and mouse, and gamepad. Both must fully work (`docs/direction/playable.md`); the mouse can
  help but never be needed. Version 6 uses [Barotrauma-style controls](../direction/2026-12-03-controls.md).
- **The Steam Deck stays a target** ([Steve, 2026-12-03](../direction/2026-12-03-steam-deck.md)): text and prompts must
  read at 1280 × 800.
- **Text fits its shape:** measure it, don't eyeball it. Leave at least 16 px at the sides, 10 px at the top and
  bottom, and 12 px between pieces of text.
- **Art:** the current placeholder art stays until a Dev is given the art integration task, which is on hold until
  Steve asks.

## You may start
Nothing. Ask the PM if you need a helper; the PM asks Steve.

## Current state (2026-12-03)
- **Version 6** (Dev C, `claude/playable-ship-v6-2aad30` at `4948385`) has:
  - one use key, with the mouse or the nearest thing in front picking the target;
  - simple things acting directly;
  - crates tapped to pick up or drop, and held to unpack;
  - small panels beside machines;
  - Alt labels.

  433 checks pass. Steve hasn't played it yet.
- **The earlier Unreal game** (C++, `Source/`, `tools/*.ps1`, `Config/`) is kept on `main` as a record, and so is its
  old Dev brief (in Git history before commit `4e097cd`). Don't build on it or run its tools.
