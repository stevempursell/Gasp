# Ships modelled in Blender, painted by Gemini

A trial started 2026-12-10 on Steve's word ("Try it with the second wind as an experiment"), on the branch
`trial/blender-hold`. It answers his note after 0.0.5 that the rooms looked pasted on (backlog P2.6).

## Why

A painted ship can't be cut into parts cleanly: each new piece is painted alone and doesn't share the hull's outlines,
light or shading. A model can be cut anywhere, and every render from it lines up, so it's the structure under the
painting, not the finished look.

## How the Second Wind's hold was made

1. `second_wind.py` builds her hull and hold row in Blender from the game's own numbers: the bays
   (`Ship.ROOM_SLOTS`), the floor line, the deck and the frame the painting is drawn into (`Ship.PAINTED_AT`). One
   Blender unit is 100 game units. The camera is orthographic and looks down 15 degrees, as the paintings do, at 2
   pixels to the game unit. Run it in Blender with
   `exec(open(r"F:/Dev/gasp-fable/art/blender/second_wind.py").read()); passes("v3")`.
2. The render (`renders/guide_v3.png`) is set into her current painting, and the strip round the hold
   (`renders/paint_in_v3.png`) goes to Gemini with her painting as the style reference, in two passes: first the
   whole cutaway, then only the room interiors as hand-made pixel art (`painted_v3a.png`, `painted_v3b.png`). The
   prompts asked it to keep every post, beam, lamp and object where the render put them, and it did.
3. The painting is lined up with the frame by search (scale 1.0025 by 0.9875, offset 0, 1 pixel) and cut:
   - the hold region goes into `second_wind.png` and `second_wind_front.png`, keeping her old outline and dropping
     any of Gemini's magenta background;
   - the front layer gets the three openings cut out (`renders/openings_v3.png`, drawn from the model's
     measurements: between the posts, under the beam, above the sill, corners cut by the braces). `Ship.FRONT_OPEN`
     tells the game to draw that layer whole instead of cutting its old rectangle;
   - each bay's rectangle (110 by 100 game units) becomes a room picture: `boiler_d`, `cargo_d` and `empty`.

Every bay is built the same (flat back wall, two ribs, a wall beam, posts 8 units wide), so any room's picture fits
any bay, and its edges are always hidden under the posts, the beam and the sill.

## What's left to make it the way all ship art is made

- The other room pictures (sonar, map, storm, tank, forge, and classes a to c, and the damaged ones) are still the
  old paintings, but framed in with the hull (Steve, 2026-12-10): their own painted posts, beam and floor band are
  trimmed off and the inside enlarged to fill the bay, so the hull's frame is the only one you see. Each new one: put that room's model in a bay, render, and have Gemini paint it with the
  painted hold as the reference; cut the bay rectangle out.
- The ladder and the stores board are still drawn by the game's code.
- A new ship (Mk3, the Pneuma Horizon's rooms) would be modelled whole first, then painted, then cut into layers.

## The 3D version of the rooms (2026-12-10, Steve: "Yeah try it")

Steve liked the raw 3D interior inside the flat painted hull. `second_wind_rooms.py` finishes the rooms as 3D sets
instead of flattening them: boards with staggered ends and mixed colours, rust on the boiler, burlap, caged lanterns,
coal, crate braces, barrel hoops, and real lamplight with the sun kept out. Each room is rendered at 4 pixels to the
game unit. One light Gemini pass (`painted_r2.png`) adds wear, knots, nail heads, stencils and thin outlines, told to
keep the depth, light and every shape. The painted frame from the 2D version stays in front. The room pictures are
now 440 by 400, cut from that pass; the 2D painted ones are in commit `ce1b3bb`. Blender's Freestyle outlines came out
as a pale glaze, so they're off and the outlines come from the paint pass.

## The top of the hold is her own plank (2026-12-10, Steve)

The painted beam across the top was a straight box laid over her deck edge, so it didn't look part of her. Now her
original top plank (the wale, from the painting in `main`) runs on over the hold, following her deck edge up toward
the bow, and the posts and the openings start under its foot (`renders/openings_v4.png`). The foot is a smooth line
fitted through her painting: about game y 38 amidships, rising to 25 at the bow.

## Every room, every class (2026-12-10, Steve: "Use the Right side as our art goal")

- `room_kit.py` models the sonar room, chart room, tank room, forge and storm battery in the middle bay and renders
  each as a guide (`renders/kit_<room>_k1.png`).
- `paint_room.py new <room> <guide>` sets the guide into the middle bay of the painted hold, between the finished
  boiler room and empty bay, and has Gemini paint it as class D to match them. `paint_room.py up <room> <class>
  <picture>` paints classes C, B and A from the class D picture: the same room and things, better made each step.
- The strip sent to Gemini is kept tight round the hold, or it zooms in. The alignment tries every zoom anyway, by
  normalised correlation (OpenCV).
- All 28 room pictures (7 rooms by 4 classes) and the empty bay are done this way. Gemini's originals and what was
  sent are in `renders/kit/`; the class D pictures the upgrades started from are in `renders/kit/src/`.
- The `_damaged` pictures are still the old ones; the game doesn't draw them yet.
- The filter room (2026-12-11) was added the same way: `filter_room.py` models it in the middle bay and renders
  `renders/kit_filter_k1.png`, run headless with `blender -b --python art/blender/filter_room.py`; then
  `paint_room.py new filter` and `up filter c|b|a`. It has no `_damaged` picture.

## The whole ship (2026-12-10): for new ships only

`second_wind_full.py` adds her deck fittings and balloon to the model, and `renders/full/` holds what Gemini painted
from it. With her own painting as the style reference Gemini just copied that painting. With only a small swatch it
followed the model, but it also copied the model's rough shapes (a square net, a flat roof) and dropped the hold's
rooms. Steve: existing ships keep their paintings, and only their rooms are redone. New ships are modelled with
care and painted this way, with parts that must stay exact (rooms) painted on their own.
- The tank room's classes C, B and A (2026-12-11) were remodelled with extra small tanks: `tank_rooms.py` builds
  `tank3` (heat, oxygen, foul air) and `tank4` (and ember gas), then `paint_room.py new tank3|tank4` and
  `up tank3 c`, `up tank4 b|a`, copied over `tank_c/b/a.png`. Each small tank's sight glass is left dark; its
  pixel rect is in modules.gd's tank room "glass", where the game draws the level.
