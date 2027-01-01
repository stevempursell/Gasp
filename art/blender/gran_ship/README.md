# Gran's own ship: shapes to choose from (2027-01-01)

Steve: "Yeah but as a spaceship, it should be inherently less like a pirate ship or a balloon." She's an old, lived-in
spaceship in riveted iron and brass with round windows, washing hung up inside, and engines. Nothing on her comes from a
sailing ship or an airship, and there's no long cigar hull, because from the side that reads as an airship.

- `shapes.py` models three shapes at the game's scale (100 game units to the Blender unit, a person 60 units tall):
  `tower`, `hauler` and `tug`. Run one with `blender -b --factory-startup --python shapes.py -- <out_dir> tower 150`.
- `prompt.txt` is the prompt Steve asked for, to get concept art himself. It describes the tower. His picture came back the
  same day and is the one in the game: `art/nora_ship/ship.jpg`. He called her "a vertical lander".
- These are guides to shape and never go in the game. She's cut out by `tools/make_pad.py`, drawn by `lander.gd`, and lands
  at the start of the homecoming (`cutscene.gd`, `_lands()`).
