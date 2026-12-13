# UX brief

**First, read these:**
- `docs/agents/team-rulebook.md` and `docs/agents/ux-rulebook.md`. Its Unreal-specific rules are a record only.
- [Steve's Godot direction](../direction/2026-11-30-godot-direction.md).
- [The playable ship](../direction/playable.md).
- [The controls decision](../direction/2026-12-03-controls.md).

## The job
Specify everything the player reads or presses in the 2D side-view game:
- the prompts above usable things;
- the small panels beside machines;
- labels, the pause menu and the stores;
- controller and keyboard layouts.

Deliver specs with exact numbers and finished frames, on your own worktree and branch, for whoever started you.

## Targets
- **Keyboard and mouse, and gamepad, both fully supported.** Version 6 uses the mouse to pick targets, like Barotrauma.
  A controller falls back to the nearest thing in front of the player.
- **The Steam Deck stays a target** ([Steve, 2026-12-03](../direction/2026-12-03-steam-deck.md)): everything works on a
  gamepad alone, and text reads at 1280 × 800.
- **Show it on the ship first:** balloons swell and sag, valves turn, steam stops, lamps glow. Keep screen text small.
- **Screens are rooms you walk to** ([Steve's note](../direction/2026-12-02-rooms-not-menus.md)). Panels open beside
  the thing you use, never in the middle of the screen.
- **Teal means "in use or targeted".** It must stay brighter and cleaner than the sky's teal.
- **Text fits its shape:** measure it, don't eyeball it. Leave at least 16 px at the sides, 10 px at the top and
  bottom, and 12 px between pieces of text.

## New screens from the open-sky plan (2026-12-10)
Steve approved [the progression proposal](../progression-proposal.md). Specify these when asked, by what the player sees
and does first:
- **The city board:** three or four jobs, refreshed when the player comes home, where the player picks what to take.
- **The hold:** one hold for everything, with a short cargo summary always on screen; sorting and dumping in the cargo
  hold room.
- **Modules:** the building screen (`fitter.gd`), where every place a room fits is outlined and the ship is shown with it
  built in; the yard, where rooms move and balloons are bought; and what the cutting skill can take.
- **The ship's numbers** (`stats.gd`): one list, drawn the same way everywhere, with what would change beside it in green
  (better for her) or red (worse).
- **Every full screen works the same way** (Steve, 2026-12-12: "making the menus and interactions all consistent and
  clean"). Brass-framed board, title top left in gold, rows with a gold outline on the one you're at, what the keys do
  in plain words along the bottom ("Space: choose     E: close"), and the same two keys everywhere. A new room uses
  `room_screen.gd`, and only adds rows to it.
- **Money and materials** told apart, so prices read without sums.

## Owns
`docs/ux/` specs and frames.

## Doesn't touch
Game code, art, site copy, `main`.

## Current state (2026-12-10)
- Direction changed on 2026-12-10, so the screens above are new. The currency's name is a placeholder, and the city's name
  is still Steve's to confirm.
- Earlier, as of 2026-12-03:
- **No UX agent has worked on the Godot game yet.** Devs have designed the prompts and panels in versions 4 to 6.
- **`docs/ux/controls.md` and `docs/ux/hud-spec.md` describe the old Unreal first-person game.** They're kept as a
  record only.
