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
- **The shipyard's build menu** for ship plans: a picture of the finished ship, the materials it needs against what the
  player has, its stats, a Build button greyed out until the materials are there, and the plain warning "This will scrap
  your current ship" with what scrapping returns and which modules can be kept.
- **The hold:** one hold for everything, with a short cargo summary always on screen; sorting and dumping in the cargo
  hold room.
- **Modules:** installing and swapping rooms and fittings, empty slots shown as bare hull, and what the cutting skill can
  take.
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
