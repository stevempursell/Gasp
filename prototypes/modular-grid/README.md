# Modular grid: a grey-box test

> **Superseded 2026-12-12.** Fixed hull frames were never what Steve asked for. See `prototypes/ship-builder` for ships built room by room.

A throwaway test for the "fully modular ships" proposal (stage 2). It asks one thing: when a ship is rooms on a grid,
does where you put them matter, and is arranging them fun? It is its own Godot project and shares no code or art with
the playable ship.

Open this folder in Godot 4.7 and press Play, or run `godot --path prototypes/modular-grid`.

## The drydock

| Key | Pad | Does |
| --- | --- | --- |
| Arrows or WASD | D-pad | Move the cursor over the cells, and down onto the dock |
| Space | A | Pick up the room under the cursor, or put down the one you hold (it swaps) |
| L | X | Add or remove a ladder in the cell. A ladder goes up to the level above |
| Q and E | Bumpers | Move the balloon along the deck |
| Tab | Y | The next frame (three to try) |
| Enter | Start | Take her into the storm, once nothing is in red |

What it shows while you build: the gold outline is how she will lean; blue edges are the faces the weather can hit;
each room says how many doorways and ladders it is from the deck, and whether its place suits it; a silver edge means
the forge has plated it; red lines say what stops her launching, and gold
lines say what's worth fixing.

## The storm

75 seconds, the same strikes every time, so two layouts can be compared. A strike breaks the room behind a blue
edge. A broken boiler or tank drains heat, a broken filter drains air, a broken cargo hold loses crates, and a
leaking tank shifts her balance. Walk with A and D, climb with W and S at a ladder, and hold Space in a broken room to
mend it. She strays off course whenever you're away from the wheel. Walking uphill on a leaning deck is slower.

Flying burns heat and the crew use up air, so both fall all through the storm. At the end the trip is worth the heat
and air left, plus 15 for each crate brought home, less how far she strayed.

The end card keeps your last four runs, each with its layout's letters, so you can see what a change did.

## The rules, in `grid.gd`

- A cell is today's bay, 110 by 100. Room weights are the game's class D weights.
- A frame is a fixed set of cells. Each row is no wider than the one above.
- Lean comes from each room's weight times its distance from the balloon.
- A room can be reached from a neighbour in its row or by a ladder. Unreachable rooms stop the launch.
- A filter only runs beside, above or below a tank room.
- The balloon moves half a cell either way, so it can't hide bad balance.

Where rooms want to be (2026-12-12). These are there to stop "hide everything inside" being the only answer:

- A boiler wants a side wall for its vent. Without one it burns nearly twice the heat.
- A map room wants a side wall for its window. Then she strays half as fast while you're off the wheel.
- A filter with nothing under it draws fresh air, and gives back twice as much.
- A forge plates the rooms joined to it: each takes one strike before it breaks.
- Each tank room adds to the heat she sets out with, and crates pay, so both are worth their weight and their risk.
- A ship leaning more than 2 degrees strays even with you at the wheel.

## Checks

`godot --headless --path prototypes/modular-grid -- --check` runs 48 checks of the rules and of walking, climbing and
mending, and prints the count. `-- --shot=<file>` saves a picture of the drydock, and with `--storm` of the storm.

## The robot

`godot --headless --path prototypes/modular-grid -- --robot=<file.csv>` has a robot play in your place. It stands at
the wheel, and when a room that matters breaks it walks there by the shortest way, mends it and comes back. It plays
300 random layouts of each frame through 5 different storms, and a second robot that never leaves the wheel plays the
same storms. It writes one line a layout. `--frame=<0, 1 or 2>` does one frame, so three can run side by side.

Add `--climb` to look for the best ships instead: from 16 random starts it keeps making the best single change (swap
two rooms, or move a ladder) until nothing helps, then scores where it ended up on 20 storms it hasn't seen. That
takes 10 to 20 minutes a frame. `report.py <files>` (needs pandas) sums the files up.

What it found with the first rules, on 2026-12-11: one thing, how many rooms that matter sit on an outside wall,
explained 16 to 45% of the score, balance explained about 1% or less, and the best ships put the map room and forge
outside as armour.

What it found with the rules above, on 2026-12-12:

- No one thing explains more than 21% of the score. Outside walls explain 4% or less, and balance 13 to 21%.
- Of 300 random layouts, those close to the best (the top 15% of the spread) are of 10 different kinds on the test
  frame, 6 on the hauler and 14 on the diver. Two layouts are different kinds if more than two cells differ.
- The best tenth always has a boiler, and nearly always a tank and cargo. Forge, filter and map room are each in
  about 40 to 86% of them, so those are real choices.
- The hauler is the hard one: a random layout is worth about nothing, but a planned one reaches about 100.

Still weak: climbing ends on one layout that leads the next different kind by 11 to 23 points (`CCTFGB`, `BFTCG` and
`BCTCFG`), the map room is the least wanted room, and the robot isn't a person, so whether arranging them is fun
still needs someone to play it.
