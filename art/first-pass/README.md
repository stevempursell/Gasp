# First pass (kept for comparison): PixelLab art test for the ship and the player

> These are the first-pass files. Their paths below are as they were before they moved into `first-pass/`, and the
> preview no longer shows them. `preview-captures/` and `preview-main.gd` are that pass's screenshots and preview code.

The first set of pixel art made with PixelLab's free trial, using the concept art as a written guide. Nothing here is
used by the game yet. See `contact-sheet.png` for every picture at twice size.

## What's here
- `player/`: the player, 64 px canvas (the figure is about 48 px tall).
  - `rotations/`: facing south, east, north and west.
  - `walk_east/` (8 frames) and `idle_east/` (4 frames). For walking left, flip them. PixelLab also drew a real
    west view in `rotations/west.png`, but it has no walk of its own.
  - `climb_north/` (8 frames, 84 px canvas): climbing, seen from behind. It draws its own short ladder.
  - `rejected/climb_north_first_try/`: the first climb, where the arms barely move.
- `ship/`
  - `hull.png` (512 × 128): the hull as drawn, with a lower deck of lamp-lit bays and a hold at the right.
  - `hull_bow.png`, `hull_bay.png`, `hull_stern.png`: the same hull cut into three pieces. Repeat the 63 px bay to make
    the ship longer. The seams don't show. The preview uses four bays.
  - `workshop.png` (144 × 96): the workshop room that stands on the deck at the left. It's solid, with no see-through parts.
  - `balloon_a.png`, `balloon_b.png` (128 × 160): the two balloons, as separate pictures so the game can swell and sag them.
  - `rejected/`: two workshop tries that weren't used. One was drawn at an angle, and the other had a see-through back wall.
- `deck/`: `railing.png` (256 × 32, repeats), `tank.png`, `wheel.png` and `crate.png`.
- `preview/`: a small Godot 4.7.2 scene. It isn't the game. Run `preview/play.ps1`, or `preview/play.ps1 -Capture` to save
  the screenshots in `preview/captures/` and remake `contact-sheet.png`. Godot makes a `preview/.godot/` cache folder,
  which shouldn't be committed.

## Preview keys
Up/Down or the mouse wheel zoom, and Left/Right tip the ship. R resets the view. C makes the camera follow the player.
L turns climbing on and off, F turns smooth filtering on and off, and Space pauses the walk.

## PixelLab jobs (free trial only, no paid credits)
Before: 35 of 40 trial generations left, and $0 credits. After: 19 left, and $0 credits. That's 16 generations.

| Job | Tool | Generations |
|---|---|---|
| Player (8 views, side view, 64 px) | create_character v3 | 2 |
| Walk, east | animate_character template | 1 |
| Idle, east | animate_character template | 1 |
| Climb, first try (not used) | animate_character v3 | 1 |
| Climb, second try (used) | animate_character pixminimax | 1 |
| Hull | create_image_pixen | 1 |
| Balloons a and b | create_image_pixen | 2 |
| Workshop, 3 tries (1 used) | create_image_pixen | 3 |
| Railing, tank, wheel and crate | create_image_pixen | 4 |

The balance went down by 16. My own count of the jobs is 17, so one job may have cost less than its quote.
The hull pieces, contact sheet and screenshots were made with Godot, not PixelLab.
Requests used plain descriptions only. No pictures were uploaded, and no names or text were used.
