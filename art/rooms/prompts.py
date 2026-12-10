"""Prompts for the room sheets. Usage: prompts.py ROOM clean|damaged, or prompts.py frame  -> prints the prompt."""
import sys

ROOMS = {
    "boiler": ("boiler room", "a round iron boiler with a glowing firebox door, pipes and pressure gauges, a coal or heat feed pipe",
               ["a dented salvaged boiler patched with mismatched plates, leaking pipe joints wrapped in rag, one weak lamp",
                "a sturdy riveted iron boiler, straight pipes, a gauge or two, a plain lamp",
                "a fine boiler with brass bands, brass valves and gauges, neat copper pipe runs, two warm lamps",
                "a grand polished copper and brass boiler with ornate scrollwork, a bank of brass gauges, glass-shaded lamps"]),
    "cargo": ("cargo hold", "stacked wooden crates, sacks and barrels held with cargo netting and straps, tie-down rings",
              ["a few battered crates and a sack held with frayed rope, a makeshift plank shelf, one dim lamp",
               "neat stacked crates and barrels behind a plain cargo net, sturdy plank shelving, a plain lamp",
               "well-built racks with brass-capped crates, taut cargo netting with brass hooks, two warm lamps",
               "polished shelving with brass rails, fine banded crates and chests, ornate brass tie-downs, glass-shaded lamps"]),
    "map": ("map room", "a chart table with spread maps, rolled charts in racks, a framed map on the back wall, navigation instruments. The maps are invented sky charts of a gas giant: swirling cloud bands, wind arrows drawn as lines, little floating islands and dotted routes, never real-world continents",
            ["a rickety crate used as a table with a torn map pinned to the wall with nails, a candle-like dim lamp",
             "a plain wooden chart table, a framed map, a rack of rolled charts, a plain lamp",
             "a fine chart table with brass edges, brass dividers and a sextant, a large framed map, warm lamps",
             "an ornate chart table with a brass globe and astrolabe, carved panelling, a grand framed map, glass-shaded lamps"]),
    "sonar": ("sonar room", "a listening station with a round glowing teal scope screen, headphones on a hook, dials and cables",
              ["a cobbled-together scope screen in a salvaged box, loose cables, a dim flickering teal glow",
               "a plain sonar console with one round teal scope, a few dials, tidy cables",
               "a fine console with brass-rimmed teal scope, rows of brass dials and switches, warm lamp plus teal glow",
               "an ornate brass sonar station with a large brass-rimmed glowing teal scope, polished instruments, carved wood panels"]),
    "tank": ("tank room", "two big upright storage tanks side by side, one heat tank glowing warm orange through a window, one oxygen tank in pale blue-grey steel, pipes and valves between them",
             ["two mismatched patched tanks strapped with rope, a leaking valve, one dim lamp",
              "two sound riveted iron tanks with gauge windows, straight pipes and valves, a plain lamp",
              "two fine tanks with brass bands, brass valves and gauges, neat copper pipe runs, warm lamps",
              "two polished copper and brass tanks with ornate bands, glass gauge tubes, a brass valve manifold, glass-shaded lamps"]),
    "forge": ("forge", "a small furnace with glowing coals, an anvil, a workbench with tools hung on the wall, a quench bucket",
              ["a makeshift furnace made from a cut barrel, a battered anvil, scrap tools on nails, dim coal glow",
               "a plain brick-and-iron furnace, a solid anvil, a workbench with a tool rack, a plain lamp",
               "a fine furnace with a brass hood and bellows, a heavy anvil, a neat brass tool rack, warm lamps",
               "an ornate furnace with a brass hood and decorative grille, polished anvil, a wall of fine tools, glass-shaded lamps"]),
    "storm": ("storm battery room", "large glass battery jars and coils holding stored lightning, crackling pale blue-white light inside, thick copper cables running up to the ceiling",
              ["a few salvaged glass jars wired together with bare cables, a weak flickering blue spark, dim",
               "a plain rack of glass battery jars with copper terminals, steady pale blue glow, a plain lamp",
               "a fine bank of glass jars and copper coils with brass terminals and gauges, bright blue glow, warm lamp",
               "an ornate brass-framed array of tall glass cells and polished copper coils, brilliant blue-white light, glass-shaded lamps"]),
}

STYLE = ("Style: richly detailed painterly pixel art with real depth, like the rooms inside the ship in the THIRD image. "
         "Weathered iron and copper plates (rust orange, verdigris teal, dark steel), dark wood with visible grain, chunky riveted iron, "
         "warm amber lamp light against cool blue-grey shadow. Light from the upper left. Saturated teal-and-orange palette. "
         "Dark outline, crisp pixel edges.")
VIEW = ("View: a flat orthographic side elevation, like a 2D side-scrolling game where the camera looks straight at the back wall. "
        "Each box in the FIRST image already shows that back wall as a flat blockout of horizontal planks and upright ribs running "
        "from edge to edge: keep the wall flat and square to the viewer exactly like that, and paint over it in the finished style. "
        "There are no side walls, no corners, no ceiling and no floor surface to see: no perspective, no vanishing lines, nothing receding. "
        "The dark strip along the bottom edge is the floor seen exactly edge-on; everything stands on it, drawn in side view.")

def clean(room):
    name, what, cls = ROOMS[room]
    return f"""Edit the FIRST image. It is a layout template on a pure magenta (#FF00FF) background: four boxes in a two-by-two grid, each exactly 964 x 904 pixels. Each box is the back wall of one room below deck on a sky ship. Paint one {name} inside each box, in the style of the SECOND and THIRD images. Use those two for style only: copy none of their content or layout.

Every {name} has {what}.

The four boxes, read left to right and top to bottom, are the same room at four quality levels:
1. Top left, class D: patched, makeshift, salvaged parts, dim. {cls[0]}.
2. Top right, class C: sound, plain, working. {cls[1]}.
3. Bottom left, class B: well made, brass fittings, better light. {cls[2]}.
4. Bottom right, class A: the best of its kind, polished, ornate. {cls[3]}.

{VIEW} Do not draw ladders, doors or hatches: the game adds those.

{STYLE}

Strict rules:
- Each room fills its own box exactly, edge to edge: same position, size and shape. Do not zoom, crop, shift or rescale. No border, frame or dark outline drawn round a box: the painting runs right to the box edge.
- Nothing crosses from one box into another.
- Every pixel outside the boxes stays flat pure #FF00FF: no glow, shadow, haze or gradient.
- No text, letters, numbers, people, animals, sky or clouds."""

def frame():
    return f"""Edit the FIRST image. It is a layout template on a pure magenta (#FF00FF) background: four boxes in a two-by-two grid, each exactly 964 x 876 pixels. Each box is one empty compartment below deck on a sky ship, waiting for a room to be fitted, seen flat from the side. The light grey bands are the ship's structure: a thick upright timber post at the left and right edges, a ceiling beam across the top and a floor beam across the bottom. The black shapes are openings: a tall narrow doorway gap in each side post, standing on the floor beam, and a small ladder hatch gap in the ceiling beam. Between them is the bare back wall, already blocked out flat as horizontal planks and two upright ribs. Paint four versions of the same bare compartment in the style of the SECOND and THIRD images, for style only.

Each compartment is bare hull: weathered planking with a few gaps, two plain upright wooden ribs with iron knees and rivets, a few old bolt holes where fittings were removed, dust, a cobweb in a corner, dim cold light. No furniture, no machines, no crates, no lamps.

The side posts, the ceiling beam and the floor beam are heavy dark timber with iron straps, painted exactly over the light grey bands and exactly as wide as them. The openings stay pure dark, almost black, exactly where the black shapes are and exactly that size.

{VIEW}

{STYLE}

Strict rules:
- Each compartment fills its own box exactly, edge to edge. Do not zoom, crop, shift or rescale. No extra border.
- Nothing crosses from one box into another.
- Every pixel outside the boxes stays flat pure #FF00FF.
- No text, letters, numbers, people, animals, sky or clouds."""

def damaged(room):
    name = ROOMS[room][0]
    return f"""Edit the FIRST image. It shows four finished {name}s of a sky ship, painted in a two-by-two grid on a pure magenta (#FF00FF) background. Paint the same four rooms again after a storm wreck: torn holes and splintered planks in the back wall showing dark empty void behind, scorch marks, heavier rust and grime, broken and fallen fittings, cracked glass, snapped pipes, sagging cables, lamps out or broken so each room is darker. Each room must still be clearly the same room and the same quality as before.

Strict rules:
- Keep every room exactly the same size and position, with every outer edge and the floor line exactly where they are now, and the same flat cutaway view. Do not zoom, crop, shift or rescale.
- The room still fills its whole box: holes show dark void, never magenta.
- Every pixel outside the four rooms stays flat pure #FF00FF.
- Same painterly pixel-art style and palette as the SECOND and THIRD images: crisp pixel edges, dark outline.
- No text, letters, numbers, people, animals, sky or clouds."""

if __name__ == "__main__":
    if sys.argv[1] == "frame": print(frame())
    else: print((clean if sys.argv[2] == "clean" else damaged)(sys.argv[1]))
