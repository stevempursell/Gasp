# Modular grid: a grey-box test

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
each room says how many doorways and ladders it is from the deck; red lines say what stops her launching, and gold
lines say what's worth fixing.

## The storm

75 seconds, the same strikes every time, so two layouts can be compared. A strike breaks the room behind a blue
edge. A broken boiler or tank drains heat, a broken filter drains air, a broken cargo hold loses crates, and a
leaking tank shifts her balance. Walk with A and D, climb with W and S at a ladder, and hold Space in a broken room to
mend it. She drifts off course whenever you're away from the wheel. Walking uphill on a leaning deck is slower.

The end card keeps your last four runs, each with its layout's letters, so you can see what a change did.

## The rules, in `grid.gd`

- A cell is today's bay, 110 by 100. Room weights are the game's class D weights.
- A frame is a fixed set of cells. Each row is no wider than the one above.
- Lean comes from each room's weight times its distance from the balloon.
- A room can be reached from a neighbour in its row or by a ladder. Unreachable rooms stop the launch.
- A filter only runs beside, above or below a tank room.

## Checks

`godot --headless --path prototypes/modular-grid -- --check` runs 35 checks of the rules and of walking, climbing and
mending, and prints the count. `-- --shot=<file>` saves a picture of the drydock, and with `--storm` of the storm.

## The robot

`godot --headless --path prototypes/modular-grid -- --robot=<file.csv>` has a robot play in your place. It stands at
the wheel, and when a room that matters breaks it walks there by the shortest way, mends it and comes back. It plays
300 random layouts of each frame through 5 different storms, and a second robot that never leaves the wheel plays the
same storms. It writes one line a layout (about 7 minutes). The score is heat left, plus air left, plus crates kept
out of 100, less a point for every second off the wheel; that weighting is a guess, so read the columns too.

What it found on 2026-12-11: the same rooms arranged differently score anywhere from about 90 to 250. Nearly all of
that is one thing, how many rooms that matter sit on an outside wall (each costs about 30 points and 15 seconds off
the wheel). Distance to those rooms matters a little. Balance doesn't matter at all in the storm, and cargo has no
reward, so the best ships carry none and put the map room and forge on the outside as armour.
