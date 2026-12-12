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
  colours taken from the Second Wind and the class D rooms, and puts rooms into the frame's cells by arithmetic.
  It writes `kit_ship_a.png` and `kit_ship_b.png` (the same frame, two layouts), `kit_frame_only.png` and
  `kit_rooms.png`.

What it found is in the proposal doc. In short: pieces line up exactly and any room fits any cell; a frame made as
one authored hull looks like a boat where stacked end caps did not; the result is cleaner and less hand-drawn than
the painted rooms.

## The painted finish (2026-12-11)

Steve's brief: the kit must read as a hand-painted illustration, not a 3D render with an outline. So Blender no
longer renders a finished picture. `kit.py` shoots each piece three times (four since the shapes pass): flat colour (`_alb`), light on white
clay (`_lit`) and one colour per object (`_id`). `assemble.py` paints the piece from those:

- Colour comes only from the painted textures (`textures.py`: uneven boards, wandering seams, brush strokes, faded
  odd boards, stitched patches, brushed rust). Nothing is metallic or shiny, because no surface is ever shaded.
- Light is cut into three shapes (plum shadow, half-tone, warm light) with wandering edges. Lamp colour is kept.
- Lines are warm dark brown, heavy and uneven on the silhouette, lighter inside, weaker between like colours,
  fading in shadow and breaking off here and there.
- Boxes and rods sit a pixel or two out of true (`JIT`), the balloon is lumpy and her net hoops are uneven. The
  shared cell shell stays exact, so rooms still tile.
- Small detail is grouped by a median pass, then every pixel snaps to the palette of the approved art.

Gaps against the Second Wind painting at this point (see "The shapes" below): no cloth folds or sag, the net is still a grid, lamps do not bloom,
and shapes are still built from primitives. Those are modelling jobs, not finishing jobs.

## The Gemini textures (2026-12-11)

Gemini paints the tileable textures in `textures_ai/` (planks, hull, deck, canvas, iron), and the kit's painted pass
still renders the ship, so seams and light stay the same on every piece. `use_ai_textures.py <out>` puts them in
place of the stand-ins, tinted toward the Second Wind's colours. The order is `textures.py`, `use_ai_textures.py`,
`kit.py`, `assemble.py`, all with the same full output path. Blender 5.3 itself runs the third:
`blender -b --python kit.py -- <out>`.

All five tile. The first iron had rust round its rim, which made a grid of rust crosses, so it was painted again.

Beside the same ship with the stand-ins, the hull gains the most: real boards, odd repairs, bindings. The balloon gets
proper stitched patches. The rooms hardly change, because little of a room is big enough to show brushwork. Against
the Second Wind she is still redder and plainer, and what's left is mostly shapes: the hull is a half-moon with no
ribs or rails, the net is a grid, the cloth has no folds, the heat tank is a plain drum, and the fires and lamps
don't glow. Better textures won't fix those.

## The shapes (2026-12-12)

The weakest shapes were modelled again:

- **Hull:** a full stern, a long flat keel and a raked stem. Bent strakes, ribs, a stem and a keel run round her, each
  one mesh (`tube()`), so the grain doesn't break at every joint.
- **Balloon:** larger for her hull. The cloth bellies between the hoops and is pinched at them, one rope runs along
  her, and the lacing under it hangs in crosses. The tail fins, rudder and awning are hung cloth (`cloth()`) with
  torn edges.
- **Heat tank:** glass with brass bands and a capped dome, part full of orange heat. In the game the glass would be
  left empty, so the game can draw the liquid.
- **Fires and lamps:** a fourth pass (`_glo`) shows only what gives light, and `assemble.py` paints a glow round it.
- **Colours:** the palette was made from the commonest colours, so the rooms' reds crowded out her browns and golds:
  wood snapped to red and brass to orange. It now takes every colour that's really used, less the bright greens.
- A tilted `box()` used to swing round the middle of the world instead of its own, which is why plates, the bench and
  crates sat in odd places. They're now where they were meant to be.

Beside the Second Wind she now reads as the same kind of ship. What's still plainer: the wheelhouse is a flat board
on two posts, the deck is nearly edge-on and bare, the ropes have no knots, and the boiler's fire door is crude.
