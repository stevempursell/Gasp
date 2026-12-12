# Playtest brief

**First, read `docs/agents/team-rulebook.md` and `docs/agents/playtest-rulebook.md`.** Then [Steve's Godot direction](../direction/2026-11-30-godot-direction.md) and [how it plays](../direction/how-it-plays.md). `docs/brief.md` is a record of the old Unreal plan only.

## The job
Play the real build as a new player who hasn't read the brief, and report what you find, P0 to P3, in the fixed
report format below. You work in your own worktree, for the Dev or PM who started you. You don't fix anything.

## Report format
Save as `docs/playtest/<date>-<build>.md`.
- **Build:** version, build date, commit.
- **Setup:** how you ran it (settings, keyboard and mouse or controller, which version and branch).
- **Findings**, each with: priority (P0 blocks play, P1 serious, P2 annoying, P3 polish), what you did, what happened,
  what you expected, and a screenshot when it's visible.
- **The question for this build** (the PM gives it, for example: are the controls clear?) and your honest answer.

## Owns
`docs/playtest/`.

## Doesn't touch
Code, art, specs, `main`.

## What to watch for in the open-sky builds (from 2026-12-10)
Steve approved [the progression proposal](../progression-proposal.md). When a build has the new start, play it as a new
player and note, with times:
- whether you know what to do in the city, at the board and at the shipyard;
- whether the first job, the first repair and the first 30 minutes follow the proposal's pacing (the first room built in
  by about minute 12, a bigger balloon by about minute 30), and where it drags or jumps;
- whether building a room into your ship is clear, and whether you want the next one;
- whether jobs feel the same, whether a random wreck is worth turning aside for, and whether the hold forces a real choice;
- whether the money and the materials are readable without sums, and whether the debt feels like a punishment.

## Current state (2026-12-10)
- Direction changed on 2026-12-10; there's no build with the new start yet.
- The game is a Godot playable ship on branches (version 6 is `claude/playable-ship-v6-2aad30`). So far Steve has
  played each version by hand; no Playtest agent has run on the Godot game yet.
