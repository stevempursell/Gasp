# UX brief

**First, read `docs/agents/team-rulebook.md` and `docs/agents/ux-rulebook.md`.** Then `docs/brief.md` (Camera and
controls).

## The job
Specify everything the player reads or presses: the first-person HUD, the radial build wheel, the helm and rig-camera
overlay, the console checklist, controller layouts, and later the menus and the credits screen. Deliver specs with
exact numbers and finished frames, on your own worktree and branch, for the Dev who started you.

## Targets
- Steam Deck, 1280×800, gamepad only. Nothing needs a mouse.
- The ship is the gauge: prefer cues in the world (tilt, frost, glow, sound) and keep the HUD small: altimeter,
  attitude, oxygen, temperature, water.
- Centre line at x = 640 for a 1280-wide screen.

## Owns
`docs/ux/` specs and frames, UI art files and their manifest rows.

## Doesn't touch
Game code, 3D art, site copy, `main`.

## Current state (2026-11-24)
- Nothing specified yet. The first spec needed is the float-test HUD (backlog F12) and the controller layout for
  walking, building and the helm.
