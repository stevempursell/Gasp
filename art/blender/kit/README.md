# The kit test: a whole ship from Blender with no paint-over

Stage 1 of the "fully modular ships" proposal (2026-12-11). It asks whether a ship assembled from separately
rendered pieces can look like one of ours without the Gemini pass.

- `textures.py <out>` makes four stand-in textures (planks, hull planks with odd boards, patched canvas, rusty
  iron). Replace any of them with a hand-painted, Gemini-painted or CC0 texture of the same name.
- `kit.py <out>` renders five rooms (boiler, cargo, tank, forge, empty), a ladder, and one frame: a hull, deck,
  wheelhouse, heat tank, balloon and propeller as a single picture. Every room is modelled in one standard cell and
  rendered alone. Needs `pip install bpy` (run with Blender 5.3 as a Python module, Cycles on the CPU, about a
  minute). Everything is at the game's 2 texels to the unit, 15 degrees down.
- `assemble.py <out> <prototypes/playable-ship/pictures>` draws outlines where objects meet, snaps every pixel to
  72 colours taken from the Second Wind and the class D rooms, and puts rooms into the frame's cells by arithmetic.
  It writes `kit_ship_a.png` and `kit_ship_b.png` (the same frame, two layouts), `kit_frame_only.png` and
  `kit_rooms.png`.

What it found is in the proposal doc. In short: pieces line up exactly and any room fits any cell; a frame made as
one authored hull looks like a boat where stacked end caps did not; the result is cleaner and less hand-drawn than
the painted rooms.
