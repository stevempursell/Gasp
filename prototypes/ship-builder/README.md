# Ship builder: fully modular ships

**In the game since 2026-12-12.** The playable ship has its own copy of the layout rules, the drawing and the pieces
(`design.gd`, `ship_view.gd`, `pictures/parts/`), and that copy is the one to change. This prototype is kept as a record.

What Steve asked for (2026-12-12): "fully modular ships like FTL and No Man's Sky freighters, but structured and hand
painted." This replaces the idea of fixed hull frames with swappable rooms, which came from a handoff note and not
from him.

Open this folder in Godot 4.7 and press Play, or run `godot --path prototypes/ship-builder`. It's its own project and
shares no code with the playable ship. The room, player and sky pictures are copies of the game's.

## What you do

Pick a painted room and put it anywhere that joins onto her: beside, below, or up on deck, where rooms stack into
towers. The hull closes round whatever you've built. Then stand a wheelhouse, tanks and the rest on her deck or on any
roof, and hang balloons over her. T goes aboard, and you walk and climb through what you made.

| Key | Does |
| --- | --- |
| Left click | Picks a piece up, from the tray or off the ship, and puts it down |
| Right click | Empties your hand, or takes a piece off her |
| 1 to 4 | The rooms' class, D to A |
| Ctrl+Z | Undo |
| F1 to F4 | Load one of four ships to start from |
| T | Go aboard, and back. A and D walk, W and S climb |

Your ship is saved as you build.

## The rules (`design.gd`)

- Rooms join side to side or top to bottom. One room has to be just under the deck.
- A second floor on deck needs a room under it.
- She can be 10 rooms long, 4 deep and 3 high. Those are three numbers at the top of the file.
- She has to have a boiler room, a wheelhouse and enough balloon to lift her weight. Room weights are the game's.
- Uneven weight makes her lean, which you see once you're aboard.
- Ladders put themselves in, as few as reach every room, and any roof with something on it.

What each balloon lifts and what the deck parts weigh are first guesses.

## How the hull works (`ship_view.gd`)

There's no hull picture. The outline is the tightest curve that goes round all the rooms under the deck, with a
raised stern and a raked bow, and each straight run bellied out. Painted planks are bent to follow the deck's edge,
and a painted rail is laid along the keel, the deck and the ribs. The beams and posts are one shared timber frame, so
there are no doubled walls between rooms.

## The pictures

`source/` holds the four Gemini sheets: loose parts (two sheets), hull materials, and a balloon. `cut_parts.py` cuts
them into `pictures/parts/` at the rooms' scale. They're in the game too, and listed in `docs/licenses.md`.

## Checks

`godot --headless --path prototypes/ship-builder -- --check` runs 41 checks. They cover the rules, walking and
climbing, building with real mouse clicks, and 400 random ships, each of which has to hold together, fit inside its
hull and be walkable from end to end. `-- --shot=<file> --ship=<0 to 3>` saves a picture, with `--hold=boiler_d` or
`--aboard` if wanted.

## Not done

- She can't fly. This is the building and the look, not the game round it.
- Where rooms go matters only for weight and walking. The placement rules tested in `prototypes/modular-grid` (a vent
  for the boiler, a forge that plates its neighbours) aren't in.
- Every piece is free. In the game they'd be salvaged or bought.
- Mouse only, no gamepad.
- All three balloons are one painting at three sizes, and the deck parts come in one class.
