# Gran's own ship: shapes to choose from (2027-01-01)

Steve: "Yeah but as a spaceship, it should be inherently less like a pirate ship or a balloon." She's an old, lived-in
spaceship in riveted iron and brass with round windows, washing hung up inside, and engines. Nothing on her comes from a
sailing ship or an airship, and there's no long cigar hull, because from the side that reads as an airship.

- `shapes.py` models three shapes at the game's scale (100 game units to the Blender unit, a person 60 units tall):
  `tower`, `hauler` and `tug`. Run one with `blender -b --factory-startup --python shapes.py -- <out_dir> tower 150`.
- `prompt.txt` is the prompt Steve asked for, to get concept art himself. It describes the tower, which is only my
  recommendation: Steve hasn't picked a shape.
- These are guides to shape and never go in the game. Her picture goes back into the start of the homecoming
  (`cutscene.gd`, `_homecoming()`); the old opening shot is in git before `e3f7aca`.
