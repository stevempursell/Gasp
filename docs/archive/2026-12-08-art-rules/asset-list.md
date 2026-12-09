# Art pieces the game needs, made modular

> **The art restarts from Steve's single image (2026-12-08).** The list of pieces stands, but every piece is
> rebuilt to match that image. See [the art restart](../direction/2026-12-08-art-restart.md).

> Art agents: read [the style guide](style-guide.md) and [the references you may use](references.md) first.

**This is a list, not art.** It covers every picture GASP needs, so Steve can start building the collection in
Aseprite. Nothing here has been drawn. It was written by Art B on 2026-12-02 from version 4 of the playable ship
(`claude/playable-ship-v4-4fb0be`), the design pages in `docs/direction/` and Steve's concept art.

**The rule behind every row:** the game is about building and changing the ship, so **the ship stays in pieces.** Each
piece matches the concept art's look (riveted iron and wood, copper pipe, brass, patched canvas, warm lamp light
inside, cool sky outside), but bends wherever play needs it: clearer edges, bigger handles, states you can read at a
glance. [Steve rejected one fixed picture of the ship](../direction/2026-12-02-art-second-pass.md), so nothing here is
drawn as one.

**Before anyone draws, Steve needs to answer the questions at the end.** [Steve has answered the first one: the
player is 48 px tall](../direction/2026-12-02-art-scale.md). Rows that depend on another answer say **Not decided**
and name the question.

**Effects aren't drawn.** They come from Sprite Fusion's free effects library and are ported to Godot by a Dev (see
section 9).

## How to read this list
- **Sizes are in art pixels. The player is about 48 px tall,** as Steve chose, and the smallest building tile is
  **16 px**. Sizes come from what version 4 actually draws: the game's player is 56 units tall, so 1 game unit is
  about 0.86 art pixels, rounded to whole tiles.
- **Zoomed out at the wheel, 48 px art is shown smaller and may look grainy.** Steve's answer is haze: clouds pass in
  front of the ship, so the view looks soft for a reason. That's a game feature (see "Haze in front of the ship" in
  section 8), not a reason to draw anything smaller.
- **When:**
  - **Now:** version 4 already shows this, so it needs real art to replace the painted placeholder.
  - **Next:** the design already asks for it, or it's the obvious next step (more rooms, more wrecks, more player moves).
  - **Later:** mentioned in the design or the concept art, but not approved or designed yet.
- **Layers** means separate layers in the Aseprite file, exported as separate pictures, unless it says "frames".
  **Pieces** means separate Aseprite files that the game puts together.
- **Glow** always means its own layer, so the game can brighten, flicker or fade it without redrawing anything. The
  home gets "warmer and brighter" once the boiler is connected, so almost everything inside has a glow layer.

## The ship's layout in version 4 (for reference)
From left to right: the **stern** with the propeller underneath, then the **cabin** (a room with a walkable roof: the
forge and workshop, the engine, the tank, a hammock and a hanging lean pointer), then the **open deck** (the wheel, the
winch, the right crank, the hatch over the hold, the scoop's handle and a gap in the railing) and the **bow**. A ladder
climbs from the deck to the cabin roof, where the left crank is. **Below deck** are the iron keel in the middle and the
small **hold** on the right, with its own ladder and a grating over the hatch. Above it all, a long **beam** carries
both burners and the winch's trolley. The **two balloons** hang above the beam, roped to the beam and the deck. Lamps
swing from posts, and fairy lights hang along the beam.

---

## 1. Rooms and the deck
Rooms are built from a **tile kit**, not drawn whole, so any room can be any size the grid allows and new rooms can be
added onto the ship. **Every room is shown cut away,** like the concept art: you see its back wall and what's inside,
and its front wall is left off (see Q4).

**How rooms snap together (proposed, see Q2 and Q3):**
- Everything sits on one **16 px tile grid**. A **storey** is 96 px from floor to floor: a 16 px floor or deck slab
  and 80 px of headroom, enough for the player to jump. The version 4 cabin is taller (about 144 px); see Q3.
- Rooms are whole tiles wide. Walls between rooms are shared, so two rooms side by side need one wall, not two.
- A room's floor is the ceiling of the room below, and its roof is a floor you can walk on.
- Wall, floor and roof tiles have **sockets**: fixed places where a ladder, hatch, door or pipe collar can be fitted.
  This means the player can see where things go.

| Piece | What players do with it | Size | States and frames | Layers or pieces, and why | Joins | When |
|---|---|---|---|---|---|---|
| **Back wall tiles** (wood planks, iron plates) | Background of every room. Shows where "inside" is, which matters for pipe safety | 16 × 16, set of ~12 (plain, plank seam, plate, rivet row, porthole, shelf bracket, patch, stain, 2 lamp hooks) | Cold and warm (home glow) | Base, and a warm glow layer. Patches and stains as separate decals, so rooms don't look stamped | Fills the room's inside. Corners meet the frame | Now |
| **Room frame**: posts, beams and corner brackets | Outlines each room so players see its edges and size | Posts 16 wide × storey high; beams 16 tall, repeat | Intact, broken (later) | Front frame is its own layer, drawn **in front of** the player, so rooms read as boxes; it's thin so it never hides anyone | Posts sit on the floor's end tiles. Shared posts between rooms | Now |
| **Floor and deck tiles** | What players and crates stand on. Crates slide along it | 16 × 16 surface, plus a 16-tall slab edge | Plain, scuffed, tie-down ring socket, worn | Top surface and slab edge separate, so the deck can be any length | Repeats left and right. Ends meet a post, railing or hull edge | Now |
| **Roof (walkable)** | Players stand on the cabin roof to use the left crank | 16 × 16 tiles, with a 16 px edge cap | Plain | Same as the floor, plus an end cap that overhangs | Sits on the posts. It's also the floor for anything built on top | Now |
| **Railing** | Stops players and crates falling off. The gap in it is where crates go overboard | 16 wide × 32–48 tall, repeats (first pass: 256 × 32) | Whole, end post, **snapped (the gap)**, with the rag flapping (4 frames) | The gap is a separate piece, so it can go anywhere and its striped warning edge is clear by shape, not just colour | Clips onto the floor's edge tiles. End posts meet room posts | Now |
| **Back rail** (along the back of the open deck) | Background only | 16 wide, repeats | — | Behind everything, so nothing seems to bump it | Deck back edge | Now |
| **Ladder** | Climb between floors | 16 wide (24 with rails) × repeats every 16 | Plain. Later: broken | Rungs and rails as one repeating tile, plus top and bottom caps, so it fits any height | Top cap hooks into a hatch or floor socket | Now |
| **Hatch with grating** (top of a ladder, and over the hold) | Players walk across it. Crates fall through it into the hold | 64–96 × 16 (hold hatch about 88 wide; cabin roof hatch about 64) | Open grating. Later: shut lid | Grating bars drawn over a see-through hole, so players can see what's below | Replaces floor tiles. Ladder hooks under it | Now |
| **Door** | Walk between rooms | 32 × 64 (inside one storey) | Open, shut, broken (later) | Frame and leaf separate, so it can swing | Fits a wall socket | Next |
| **Window and porthole** | Light, and the outside sky in the room | Porthole 16 × 16; window 32 × 32 | Lit by day, dark in storms (tint) | Glass is its own layer, so the sky can show through | Fits a wall socket | Next |
| **Hanging lamp** | Shows the home warming when the boiler's on. Lamps swing to show the lean | 16 × 24, with its chain | Unlit, dim, warm. The swing is done by the game | Chain, lamp body and glow separate. Glow can be a Godot light | Hooks into a lamp hook on a wall or beam | Now |
| **Fairy lights** | Atmosphere along the beam | 4 × 4 bulb, and a 1 px wire | Off, on (flicker 2 frames) | Bulbs separate from the wire, which the game draws | Strung between beam points | Now |
| **Hammock** | Atmosphere in the cabin | 48 × 24 | Still, swaying (code) | One piece | Hooks into 2 wall sockets | Now |
| **Lean pointer** (hanging dial in the cabin) | Shows the lean without numbers, even in the steady view | 32 × 32 dial, plus pointer | — | Dial face and pointer separate, so the pointer swings by itself | Hangs from a wall hook | Now |
| **Cabin** (the starting room) | Holds the forge, engine, tank and hammock | About 300 × 144 (all of the deck left of the ladder) | Cold, warm | **Built from the kit above,** not drawn whole, so it can be resized or rebuilt | Its roof is a walkable floor with railing and the ladder hatch | Now |
| **Hold** (below deck, right side) | Players climb down and store crates. Off-centre, so filling it tips the ship | About 176 × 80 inside | Dark, lit through the hatch (light shaft layer) | Kit tiles, plus a **daylight shaft** layer from the hatch | Under the deck tiles, inside the hull. Hatch above, ladder in | Now |
| **Store room** | Built from plans found on the wreck. Crates put inside can't slide out | About 96 × 96 (version 4: 110 × 100 units) | Outline (fits, doesn't), being built, built, cold and warm | Back wall, **shelves**, roof, side posts and the **open front** as separate layers. The posts are what keep crates in, so they must be clear | Sits on any deck or roof floor. Its roof can be walked on. Walls join neighbours | Now |
| **Shelf, rack and tie-down ring** | Crates are tied to rings | Shelf 32 × 8; ring 8 × 8 | Ring free, rope tied | Ring separate, so it can go on any floor tile | Floor or wall socket | Now (ring), Next (shelf) |
| **Workshop or forge room** | Today the forge is a corner of the cabin. As its own room it could be built bigger | Kit + forge props | Cold, working (glow) | Kit, plus the forge (see section 5) | Like any room | Next. **Not decided** whether it becomes its own room |
| **Wheelhouse or bridge** (top of the concept ship) | Steering from inside, later automation | 1 storey, about 192 wide | — | Kit, plus big windows and a chart table | On a roof | Later |
| **Bunk room** (concept: hammock room) | Rest, crew later | 1 storey | — | Kit, plus bunks | Below deck | Later |
| **Engine room** (concept: full of pipes and gauges) | Where machines and pipe meet | 1–2 storeys | — | Kit, plus machines | Anywhere | Later |
| **Lab or gas room** (concept: glowing teal glassware) | Only if special gases are approved | 1 storey | — | Kit, plus glassware with glow | Anywhere | Later. **Not approved** in the design |
| **Bigger hold** | More room for packed crates | 2–3 storeys wide | — | Kit | Below deck | Later |

## 2. The hull
The hull is the ship's outside below the deck. Version 4's hull is about 900 × 150 px. **It's built from a bow, a
middle bay that repeats and a stern,** as in the first pass, so the ship can get longer (see Q13).

| Piece | What players do with it | Size | States and frames | Layers or pieces, and why | Joins | When |
|---|---|---|---|---|---|---|
| **Bow** (right end, by the scoop) | Shape of the front. The scoop's hose comes out here | About 128 × 160 | Intact, scraped, holed (later) | Hull skin, rim, and a damage overlay | Joins the first bay at a straight seam. Deck tiles run on top | Now |
| **Middle bay** (repeats) | Makes the ship longer | 48 wide × 160 (first pass: 63 × 128) | Plain, porthole, patch plate, rivet strip, vent | Skin; trim (planks, rivets); decals (patches, rust) as separate layers, so repeats don't look the same | Straight seams both sides. Top edge meets the deck slab | Now |
| **Stern** (left end) | Holds the propeller and its shaft | About 128 × 160 | Intact, damaged (later) | Skin, and a **propeller mount** socket | Joins a bay. Propeller sits under it | Now |
| **Underside and keel** | The bottom curve. The iron keel in the middle is something pipe must go round | Keel about 176 × 80; underside bands 48 wide | — | Underside as repeating bands; keel as its own piece (it's solid to pipe) | Under the bays | Now |
| **Hull inside wall** (where the hold and lower rooms cut into the hull) | Shows inside versus outside under the deck | Kit tiles, darker | Dark, lit | Uses the room kit, with a darker shade | Behind the hold | Now |
| **Patch plates and rivet strips** | Show repairs and age | 16 × 16 to 32 × 24 decals | — | Decals, placed by the game or by hand | Anywhere on the skin | Now |
| **Name board** | The ship's name, if the player names it | 64 × 24 | — | Board and painted text separate. **Don't copy the concept's name** | Bow or stern | Later |
| **Hull damage** (dents, holes, scorch) | Show where a storm hit | 16–32 decals, 3–4 kinds | — | Overlay decals | Anywhere on the skin | Later (version 4 doesn't break the hull) |
| **Torn sails and canvas** (concept art) | Decoration only, unless Steve wants sails (see Q5) | Various | Flapping (4 frames) | Separate pieces | Masts or the beam | Later. **Not decided** |

## 3. Balloons and rigging
Each side's balloon is separate, because **each side's lift tips the ship.** Players must be able to see which balloon
is fuller **at a glance**.

| Piece | What players do with it | Size | States and frames | Layers or pieces, and why | Joins | When |
|---|---|---|---|---|---|---|
| **Balloon envelope**, left and right | Swells with heat, sags when cold. Its fullness is the main way players read lift | Full: about 224 × 224 (version 4 draws it up to 300 × 256 units). First pass: 128 × 160 | **5 fullness frames**: limp, sagging (droopy skirt, creases), half, full, over-full (taut). Breathing bob is done by the game | Envelope, **panel stripes** (so the two sides can differ), net or rigging lines, and a shading layer. **Not decided** whether fullness is drawn frames or stretched by the game (Q6) | Bottom load ring is the one point all ropes meet | Now |
| **Balloon patches** | Show the balloon's been mended or is old | 16–32 decals | — | Decals on their own layer | On the envelope | Now (decoration) |
| **Balloon damage** (tears, leaking) | Not in version 4: storms break burners, not balloons | Tear decals, plus leak puff | Torn, patched | Overlay | On the envelope | Later |
| **Load ring and skirt** | Where the balloon meets its ropes and burner flame | 32 × 16 | — | Its own piece, so ropes can attach to fixed points | Ropes to the beam and deck | Now |
| **Rope** (rigging, safety line, winch rope) | Holds balloons; the safety line pulls a fallen player back | 1–2 px repeating segment, 8 px long | Slack and tight are done by the game | One tile the game stretches. Tight ropes "hum" (game) | Ends tie into fittings | Now |
| **Rope fittings**: cleat, eye bolt, pulley | Where ropes meet the beam and deck | 8 × 8 each | — | Separate, so ropes can attach anywhere | Socket on the beam, deck or roof | Now |
| **Burner** (one under each balloon) | Heat goes up into the balloon. It breaks in storms | 48 × 24 cup | Intact; **broken** (cracked, coughs sooty flame) | Body; crack overlay; glow. **The flame isn't drawn:** it's the library's Fire, sized by the game from pilot light to roaring, with soot from Fog when broken (section 9) | Sits on the beam. A pipe socket on its side | Now |
| **Adding or removing a balloon** | Design idea, not approved | — | Being built (outline), deflating | — | — | Later |

## 4. Pipes
**Pipe is laid by the player, one piece at a time, on a grid,** inside or outside the ship. Version 4's grid steps
about one player height (60 units, about 48 px). Pipe uses the **same grid as rooms** (each pipe cell is 3 × 3 room
tiles), so pipe always lines up with walls and floors (see Q2).

Pipe is an **auto-joining set**: the game picks the right piece from which neighbours are connected.

| Piece | What players do with it | Size | States and frames | Layers or pieces, and why | Joins | When |
|---|---|---|---|---|---|---|
| **Straight** (across and up-down) | Carries heat | 48 × 48 cell, pipe about 10 px thick | Intact, **burst** | Pipe; **joint flanges** at each cell edge so pieces read as separate pieces | Meets the next cell's flange in the middle of the cell edge | Now |
| **Corner** (4 turns) | Turns the pipe | 48 × 48 | Intact, burst | Same layers | Two edges | Now |
| **T join** (4 ways) | Splits heat: the branches share | 48 × 48 | Intact, burst | Same, plus a **valve socket** | Three edges | Now (the ship's own pipe has splits). Players can't lay T joins in version 4 |
| **Cross** | Four ways | 48 × 48 | Intact | Same | Four edges | Next |
| **End cap and open end** | Where laying starts and stops. The open end lights up to show you can carry on | 48 × 48 | Capped, open (with a ring players can see) | Open end has a **"you can start here" ring** layer | One edge | Now |
| **Pass-through collar** | Where pipe goes through a wall, floor or deck. Shows the change from outside to inside | 16 × 16 collar | — | Its own piece, so the boundary is obvious | Wall or floor socket | Now |
| **Inside versus outside pipe** | Outside is shorter but storms break it; inside is safe | — | Two looks for every piece above | Version 4 marks inside pieces with a **grey band**. Proposed: outside pipe is bare copper with exposed bolts; inside pipe is lagged (wrapped) with a band. **Shape as well as colour** | — | Now. **Not decided** which look means which (Q7) |
| **Brass stripe on laid pipe** | Tells pipe the player laid apart from the ship's own pipe (version 4 does this already) | 4 px stripe along the pipe | — | Overlay layer, so any piece can have it | — | Now |
| **Burst pipe** | Only a third of the heat gets through. Spray shows it | Same cells | **Tearing open** (3 frames: bulge, split, peeled open), then stays burst | Burst overlay, drawn in Aseprite because the metal changes shape. The spray and the gas moving along the pipe are made in code (section 9). Plus the spanner mark | Same joins | Now |
| **Being laid** (outline) | Shows where the next piece will go | Same cells | Fits (bright, steady edge, tick); doesn't fit (broken edge, cross); "take up" (arrow back) | Outline is a **single-colour version** of each piece, so the game can tint it | Snaps to the open end | Now |
| **Pole** (from the player's hands to the pipe's end) | Shows what the player is guiding | 2 px line, 8 px hook end | — | The game draws the line; only the hook end is art | Player's hand to the open end | Now |
| **Valve** (on a pipe) | Turns a branch on or off. Up opens, down shuts | 24 × 24 | **Open** (handle along the pipe), **shut** (handle across, plus a cross above it) | Body and handle separate, so the handle can turn | Fits a T join or straight socket | Now |
| **Gauge** (on a pipe or machine) | Shows heat moving, without numbers | 16 × 16 | — | Face and needle separate | Pipe or machine socket | Next |
| **Vent** (on the tank) | Extra heat goes out here when the tank's full | 16 × 24 | Shut, open | Flap separate; puff effect | Top of the tank | Now |

## 5. Machines and controls
Things players grab need to **stand out from the ship behind them**: a clear outline and a brighter handle. Each one
has the part players grab as its own layer, so the game can light it up.

**The targeted-thing highlight (Steve, 2026-12-03, not decided yet):** version 6 shows a teal outline round whatever
you're about to use. In the long run Steve wants something brighter: a brighter outline piece, or a **sparkle** on the
thing. Make a sample of each when the machines are drawn, for Steve to choose.

| Piece | What players do with it | Size | States and frames | Layers or pieces, and why | Joins | When |
|---|---|---|---|---|---|---|
| **Tank** | Holds the gathered heat. Pipes go in and out. Must be swappable for better tanks | About 72 × 96 (version 4: 84 × 116 units). First pass: 64 × 64 | **Fill level** (empty to full, 6 steps, or a fill layer the game crops); vent open | Shell; **window** showing the gas; gas fill layer; glow; pipe ports at fixed heights; vent. The gas swirling in the window is made in code from the library's Fog (section 9) | Stands on the floor. Pipe ports at the standard pipe height | Now |
| **Bigger tank** (seen on the next wreck) | The thing players want next | About 112 × 128 (version 4: 132 × 150 units) | As above, plus far-away small version | Same layers as the tank, so it's one design in two sizes | Same ports | Now (seen far away), Next (to get) |
| **Boiler** | Arrives in a crate. Built anywhere. Connecting its pipe warms the home | About 56 × 64 (version 4: 68 × 78 units), a little taller than the player. **The tool test was 48 × 48,** so redo it at this size | Outline; **cold and cracked** (crack layer closes in 3 steps as it's mended); **lit**; small version for icons | Already done in the test as `pipes`, `body`, `fire_glow`, `door_grille`. Add `cracks` and `pressure gauge needle`. The fire behind the grille flickers with the library's Fire, or the game flickers `fire_glow` | Pipe stubs on both sides at the standard pipe height. Feet on the floor | Now (redo the test at game size) |
| **Forge and workshop** | Grab it, choose pipe or a new part. It smelts scrap with heat by itself | About 80 × 64 (version 4: 74 × 60 units) | Cold; **working** (fire, metal glowing on the anvil, embers rising) | Stove; firebox door; **anvil**; **hot metal on the anvil** (cold, warm, white-hot); tools on the wall; glow. Fire and rising embers are the library's Fire and Embers (section 9) | Stands in a room. A pipe socket by the workshop valve | Now |
| **The hen** (sits on the warm stove) | Charm. Gets scared in storms | 16 × 16 | Sitting (bob, 2 frames), scared (wide eyes, 2 frames) | Separate, so it can sit anywhere warm | On the stove | Now (keep? Q10) |
| **Engine** (in the cabin) | Drives the propeller. Breaks in storms | About 56 × 48 | Running (shake, 2 frames); broken (smoke from section 9) | Body, moving part, glow | Floor. Shaft to the propeller | Now |
| **Propeller** | Moves the ship. Uses a little heat | About 32 × 64 | **Spin** (4 frames, faster or slower by the game); stopped; **broken** (bent blade, wobbly spin) | Blades separate from the hub and mount | Stern mount socket | Now |
| **Steering wheel** | Grab it to fly: up and down for height, left and right for speed | About 48 × 64 with its stand | Turns to show the set speed | Wheel separate from the stand, so the game can turn it; a **marked spoke** (yellow in version 4) so the turn reads | Stand on the floor | Now |
| **Burner crank with dial** (2) | Up for more heat on that side, down for less | About 32 × 64 (crank, post and dial) | Handle positions (5 frames), or turned by the game | Post; **handle**; **dial face**; **needle** (where it's set); **heat arc** (how hot the balloon is now). Separate, because they show two different things | Floor. A rope or pipe up to its burner | Now |
| **Workshop valve** | Up opens heat to the forge, down shuts it | 24 × 32 | Open, shut | As the pipe valve | On the workshop's pipe | Now |
| **Winch** (drum and base) | Grab it to move the hook; confirm to hook or drop a load | About 48 × 48 | Idle; turning (4 frames) | Base; drum; crank | Floor. Rope up to the beam | Now |
| **Beam** (above the deck) | Carries the burners, the trolley and the boom | 16 tall, repeats; ends 32 wide | — | Repeating tile and two end caps, so it fits any ship length | Posts down to the deck. Balloons' ropes tie to it | Now |
| **Trolley** | Runs along the beam carrying the hook | 32 × 24 | Wheels turning (2 frames) | Separate from the beam | Rides on the beam | Now |
| **Boom** | Slides out from the beam's end to reach the wreck, and tips up | 16 tall, repeats; end piece 32 × 32 | Pulled in, sliding out | Repeating segment and end, so it can be any length | Slides out of the beam's end | Now |
| **Hook** | Hooks any crate or salvage | 16 × 24 | Empty, holding | Hook separate from the rope | Bottom of the winch rope | Now |
| **Scoop mouth** | Lowered into hot air to gather heat. Gets knocked shut. Breaks | About 48 × 48 | **Lowered and open**; **reeled in**; **shut** (with a big cross, readable far away); **broken** (dented, gathers slowly) | Mouth, flap, glow. The gas swirling in is made in code (section 9) | On the end of the hose | Now |
| **Scoop hose** | Joins the mouth to the ship | 16 × 16, repeats | — | Repeating segment the game bends | Bow socket | Now |
| **Scoop handle** (lever) | Down lowers it, up reels it in | 24 × 48 | Up, middle, down | Base and lever separate | Deck | Now |
| **Spanner mark** | Bounces over each broken thing | 16 × 16 | Bounce (game) | One piece | Above a broken part | Now |
| **Beacon** | Points to the wreck from the screen's edge. Fills as you get closer | See UI | — | — | — | Now (UI) |
| **Better tanks, steering helpers, solar parts** | Things to earn later | — | — | — | — | Later |

## 6. Crates and cargo
Crates are **real objects**: carried, set down anywhere, tied down, slid and lost overboard, then opened into the
stores. They're built from a **crate kit**, so every kind shares a body and only the label and contents change.

| Piece | What players do with it | Size | States and frames | Layers or pieces, and why | Joins | When |
|---|---|---|---|---|---|---|
| **Crate body** in 3 sizes | Carry, set down, slide, tie, open | **Small 32 × 32, wide 48 × 32, big 48 × 48** (version 4's are 40–58 × 40–52 units) | Closed; **trembling** (game shakes it); **lid off** (open, 3 frames: prise, lift, lean); gone (the library's Pickup carries the contents off to the stores) | Back and inside; **contents**; **front slats with gaps** so you can see what's inside; corner posts; **lid**. Separate so contents show through and the lid can come off | Bottom edge sits on the floor. Rope point at the top middle for the hook | Now |
| **Contents and labels**: apples, bottles, fish, books, pumpkin | Everyday cargo. Tells players what's what without reading | 16 × 16 each | — | Content picture, and a **stencil label** on the slats (shape, not just colour) | Inside a crate body | Now |
| **Junk crate** | Holds scrap. Heavy | Wide 48 × 40 | Full of bent metal | Scrap pieces as contents | — | Now |
| **Plans crate** | Holds the store room's plans and some scrap | Wide 48 × 32 | Rolled plans inside | Plans as contents | — | Now |
| **Boiler crate** | Too heavy to slide. Tips the ship a lot until opened | About 72 × 80 | Closed, open | Big body with iron bands; boiler shown inside (uses the boiler picture) | — | Now |
| **Tied down** | Crate won't slide | Rope tile + 8 × 8 floor ring | Tying (flash), tight, humming when the ship leans | Rope drawn by the game round the crate; rings are separate | Floor ring sockets | Now |
| **On the hook** | Winched aboard, swings | — | Hanging | Rope point on the crate | Hook | Now |
| **Delivery crate** (for missions) | Must not be opened; deliver it | Same sizes | Sealed, with a seal mark | A **seal** overlay, so any crate can become one | — | Later |
| **Sliding and overboard** | Shows loose cargo | — | Scrape dust as it slides; tumble as it falls | Effects only (section 9) | — | Now |

## 7. The player
The player is the scale for everything else. All moves are drawn **facing right** and flipped for left. Version 4 draws
a sailor in a yellow raincoat, red scarf and wide rain hat. The first pass drew an aviator with a cap and goggles, and
the concept art has a goggled welder (see Q8).

**Layers for every frame:** body; **front arm** (reaches towards whatever's held, because version 4 aims the hands at
the thing); hat; **scarf** (the game can trail it in the wind). Splitting the front arm means far fewer frames.

| Move | When it plays | Frames (rough) | Notes | When |
|---|---|---|---|---|
| **Idle** | Standing | 4 | Breathing, blink | Now |
| **Walk** | Walking | 8 | — | Now |
| **Run** | Running between jobs | 6–8 | Version 4 has a run speed | Now |
| **Jump, fall and land** | Jumping, falling | Jump 2, fall 2, land 2 | Land squash | Now |
| **Balance** | Walking while the ship leans | Arms-out overlay or 4 | Shows the lean | Now |
| **Climb** | Ladders | 6–8 | **Not decided:** side view or from behind (Q9). First pass was from behind | Now |
| **Grab and reach** | Grabbing anything; holding a control | 3 reach poses: up, forward, down | With the separate front arm, these cover most controls | Now |
| **Lunge** | Grab pressed while running | 3 | — | Now |
| **Steer** | At the wheel | Hold, lean left, lean right (3) | — | Now |
| **Crank** | Burner cranks, winch | 4 loop | — | Now |
| **Pull lever** | Valve, scoop handle | 3 | — | Now |
| **Carry** | Carrying a crate | Idle 2, walk 8 | Arms under the crate | Now |
| **Heavy carry** | Heavy crates slow you down | Walk 8, slower and bent | — | Now |
| **Push and lean on a crate** | Leaning on a crate to pick it | 2–4 | — | Now |
| **Set down** | Putting a crate down | 3 | — | Now |
| **Tie down** | Holding down on a crate | 4 loop | Hands working the rope | Now |
| **Open a crate** | Holding up on a crate | 4–6 | Prise the lid | Now |
| **Build and fit** | Building something, fitting a new part | 4 loop (hammer) | Also used when the outline is confirmed | Now |
| **Lay pipe** | Guiding pipe with the pole | Hold 2, push 3 | Holds the pole's end | Now |
| **Bonked** | Hit by a crate or a lurch | 3, plus stars (the library's Sparkle) | — | Now |
| **Flail and overboard** | Falling off the ship | 4 loop | — | Now |
| **Hauled back** | The safety line pulls the player in | 2–3 | Rope from the waist | Now |
| **Sweat drops** | Pushing hard | Made in code, as version 4 does | — | Now |
| **Weld or hammer at the forge** | If the forge becomes hands-on | 6 | Concept art pose | Later |
| **Portrait** | Menus, end of trip | 64 × 64 | — | Later |

## 8. Wrecks, salvage and the world

| Piece | What players do with it | Size | States and frames | Layers or pieces, and why | Joins | When |
|---|---|---|---|---|---|---|
| **Wreck kit**: broken hull bays, snapped deck, tilted rooms | Find it, park beside it, winch crates off | Reuses the ship's kit with **rust and moss** versions | — | Same tiles as the ship plus decay decals, so wrecks look like old ships and cost little to make | Same grid. Wrecks can tilt as one piece | Now |
| **Wreck's balloon remains** | Shows how it fell | About 160 × 96 | Torn and sagging, flapping (4 frames) | Separate | Wreck's rigging | Now |
| **Salvage crates on the wreck** | Winch them aboard | The crate kit | Same, dusty | Same | — | Now |
| **Winch reach marks** | Show where to park | 16 × 16 corner marks | Dashed (too far), solid (close enough) | UI-style, separate | Around the boiler's crate | Now |
| **Far-away wreck** | The next wreck, small in the sky, with the bigger tank showing | About 96 × 64 silhouette | — | Silhouette and a **tank highlight**, so the tank is what you notice | — | Now |
| **Loose junk** (pieces floating near wrecks) | Later, if scrap can be picked up outside crates | 16–24 each | — | — | — | Later |
| **More wreck kinds** (other ships, sunk rooms) | Variety between trips | Kit | — | — | — | Next |
| **Haze in front of the ship** (a game feature for a Dev) | At the wheel, zoomed out, a cloud or two drifts between the camera and the ship, so the view looks hazy for a reason and the 48 px art shrunk down doesn't look grainy. [Steve's idea](../direction/2026-12-02-art-scale.md) | Across the screen | Thicker the further out you zoom; thin or gone when walking around. **It must never hide** rough patches, hot currents, the beacon, the wreck or storm warnings, and it mustn't flicker (steady view) | **Not drawn:** ported from the library's **Fog**, which already passes in front of characters. Version 4 already has thin clouds passing in front of the ship (`main.gd`), so the Dev builds on those | In front of the ship, behind the screen's pictures | Now (when the real art goes in) |
| **Haze cloud puffs** (art, only if Fog isn't enough) | Bigger, painted-looking clouds for the haze, matching the sky | 3–4 puffs, 128–256 px wide, soft pixel edges, in the sky's colours | — | Separate pictures, so the game can move and fade each one | — | Next, only if the ported Fog doesn't look right |
| **Sky layers** | The gas giant and clouds | Wraps left to right; size per layer in `sky.gd` | Darkened in storms by the game | **Already painted by the game in code.** Painted pictures can replace one layer at a time (`towers.png` and so on) | — | Later (only if painted layers look better) |
| **Hot currents and rough patches** | Fly the scoop through currents, steer round patches | Drawn by the game | — | Could later use painted textures | — | Later |
| **Trade post, other ships, the title screen planet** | Mentioned in the design | — | — | — | — | Later |

## 9. Effects
**Effects aren't drawn.** They come from [Sprite Fusion's free pixel-art effects
library](https://www.spritefusion.com/pixel-art-vfx), which Steve pointed to ([note](../direction/2026-12-02-art-scale.md)).
It has 25 effects, each made as code (one TypeScript file each), not as pictures. **A Dev ports each one used to
Godot.** The effects run as code, so they can change size, colour and timing to match what's happening, which drawn
frames can't. Each row says where its effect comes from:
- **Ported:** one of the library's effects, ported to Godot and recoloured to fit the game.
- **Built from:** made in code by changing one or more of the library's effects. For example, the library has no steam,
  so steam is built from Fog and Embers.
- **Drawn:** drawn in Aseprite, only for things that change shape and that the library can't do.

**Licence:** the library's FAQ says the effects are MIT licensed and free for commercial games. That's from the web
page only. **Before any effect goes into the game, check the licence text in what's downloaded, and record it in
[`docs/licenses.md`](../licenses.md)** in the same commit, as that page's rules ask. Nothing has been downloaded yet.

**Hot gas should all look like the same stuff,** as Steve asked: the scoop, pipes, tank, leaks, vent and balloons all
use one gas effect built from Fog, tinted warm.

| Effect | What it shows | Where it comes from | Library effect | Notes | When |
|---|---|---|---|---|---|
| **Hot gas** | Heat moving anywhere: the one gas look everything else uses | Built from | Fog | Small, warm puffs that drift and fade. The game moves them from where heat starts to where it goes | Now |
| **Gas moving along pipes** | Which pipes are carrying heat | Built from | Fog, Embers | Bright streaks moving along the pipe. Version 4 already does this in code | Now |
| **Gas swirling into the scoop and the tank** | The scoop gathering heat; the tank filling | Built from | Fog, Pickup | Gas pulled inwards, the way Pickup pulls sparkles in | Now |
| **Pipe spray** | A burst pipe losing heat, only while heat moves | Built from | Fog, Impact | A jet of gas with a few sparks | Now |
| **Pipe tearing open** | A pipe bursting in a storm | Drawn | — | The burst overlay in section 4 (3 frames). The metal changes shape, which the library can't do | Now |
| **Vent puff** | The tank's full, and heat's being wasted | Built from | Fog | A short burst upwards | Now |
| **Balloon cooling** | Heat drifting off the top of a balloon | Built from | Fog | Thin and rising. More of it up high | Now |
| **Steam** | Boiler, forge, broken things | Built from | Fog, Embers | Pale, rising, fading. The library has no steam effect | Now |
| **Soot and smoke** | A broken burner or engine | Built from | Fog, Embers | Dark gas, with ash | Now |
| **Burner flame** | Heat going into a balloon | Ported | Fire | The game sets its size, from pilot light to roaring. Coughs and gutters when broken | Now |
| **Forge fire and embers** | The forge is working | Ported | Fire, Embers | Low and dim when the forge waits | Now |
| **Boiler fire** | The boiler's lit | Ported | Fire | Behind the grille. Or the game just flickers the boiler's own `fire_glow` layer | Now |
| **Sparks** | Hammering, fitting a part, metal hitting metal | Ported | Impact | Sparks only | Now |
| **Dust** | Landing, crates sliding, building | Ported | Impact | Dust only | Now |
| **Splinters** | Hard knocks, crates scraping | Ported | Impact | Chips and shards only | Now |
| **A part breaking** | A storm breaks a burner, the propeller or the scoop | Ported | Explosion | Small, with no ground. Shows clearly what broke and where | Now |
| **Storm hit** | A rough patch shoves the ship | Ported | Impact | Debris and a shake (the game). **No harsh flashes** (steady view) | Now |
| **Lightning in rough patches** | A rough patch is dangerous | Ported | Lightning | Forked bolts inside the patch, flickering more as you get close. The faint lightning far away stays in the sky's own code, and mustn't look like danger | Now |
| **Rain and mist** | Being in the storm | Ported | Rain | Splashes on the deck and roofs only | Next |
| **Haze in front of the ship** | Softens the view when zoomed out (section 8) | Ported | Fog | — | Now |
| **Glints** | A pipe piece snapping into place, a crate tied down, shiny things | Ported | Sparkle | Makes laying pipe and tying down feel good | Now |
| **Stars when bonked** | The player's been knocked | Ported | Sparkle | Circling over the head | Now |
| **Crate opened** | What's inside goes into the stores | Ported | Pickup | The contents are pulled off towards the stores. Then the stores show for a moment | Now |
| **Built or fitted** | Something's been built, a part fitted or the boiler connected | Ported | Power Up | A short glow around the thing's outline, plus Sparkle | Now |
| **Light glows** | Lamps, fires, the home warming | Not the library | — | Godot lights, not pixel art | Now |
| **Hot currents** | Glowing ribbons of gas to fly the scoop through | Built from | Embers, Fog | Version 4 draws them in code. Only if they need to look better | Later |
| **Gases, cold and other weather** | Special gases, the cold high sky | Ported | Poison, Snow, Ice, Bubbles | Only if those ideas are approved and designed | Later |

**The library effects used:** 10 now (Fire, Embers, Fog, Impact, Explosion, Rain, Lightning, Sparkle, Pickup and
Power Up), and up to 4 more later (Poison, Snow, Ice and Bubbles). The others (Slash, Muzzle Flash, Blood, Dash &
Blink, Energy, Shield, Black Hole, Holy Light, Heal & Mana, Fireflies and Falling Leaves) don't fit the game yet.

**Dev jobs:** port Fog, Fire, Embers and Impact first, since most other effects are built from them. Then Sparkle,
Pickup, Power Up, Explosion and Lightning, then Rain. Build the haze in front of the ship with Fog.

## 10. Building outlines and the screen
**Nothing may rely on colour alone.** Every "fits" or "doesn't fit" uses shape too: a steady edge with a tick, or a
broken edge with a cross.

| Piece | What it's for | Size | States | Notes | When |
|---|---|---|---|---|---|
| **Outline edge** (stretches to any size) | Where a crate or building will go | 9-slice, 16 × 16 corners | **Fits**: bright steady edge; **doesn't fit**: broken edge | Single colour so the game tints it | Now |
| **Tick and cross** | Fits or doesn't, without colour | 16 × 16 each | — | Centre of the outline | Now |
| **Tip beam** | Which way building something will tip the ship | 32 × 16 | Leans (game turns it) | A little beam, heavy end down | Now |
| **Grab corners** | What you'd grab | 4 corner brackets, 8 × 8 | Breathe in and out (game) | Only one thing has them | Now |
| **Held line** | What you're holding | 1–2 px line | — | Game draws it | Now |
| **Pipe start ring** | Where pipe can start | 16 × 16 | Pulse (game) | — | Now |
| **Aim arrow** | Which way the next pipe piece goes | 16 × 16 | — | — | Now |
| **Build list icons**: pipe, new part, boiler, store room | The build list | 32 × 32 each | Ready, **"Need more"** (dimmed and hatched, not just dim) | Small versions of the real things | Now |
| **Build list icons for later rooms** | — | 32 × 32 | — | One per room in section 1 | Later |
| **Stores icons**: scrap, pipe, part, boiler, plans | The stores row, the forge, the build list | 16 × 16 and 24 × 24 | — | Must read at small size | Now |
| **Heat dot** | How much heat a recipe takes | 8 × 8 | Full, empty | — | Now |
| **Forge queue ring** | How far along the forge is | 32 × 32 | Fills (game) | — | Now |
| **Button pictures**: keys, Xbox, PlayStation, stick with arrows | Prompts above things and in the bottom bar | 24 × 24 to 32 × 24 | Pressed, not pressed | **Not decided:** pixel art, or the game's own font and shapes (Q11) | Now |
| **Height chart**: you, where you'll level off, the ghost ship, the wreck's mark | Shows where you are and where heat can take you | Marker 16 × 8; ghost ship 24 × 12 | — | The ghost ship is a tiny side view of our ship | Now |
| **Speed bar** with set-speed pointer | How fast and which way | 9-slice bar; pointer 8 × 8 | — | — | Now |
| **Beacon** | "Wreck detected", at the screen's edge | 32 × 32, plus 4 bars | Pulse (2–4 frames), bars fill | Arrow points the way | Now |
| **Off-screen storm arrow** | A rough patch heading for you | 16 × 16 | — | — | Now |
| **Damage card icons**: pipe, burner, propeller, scoop | What broke and what it's doing | 24 × 24 each | — | — | Now |
| **Message and card panels** | Short messages, cards, menu | 9-slice, 16 px corners | — | Paper and ink, like version 4 | Now |
| **Next choice bars** ("go" or "dive") | Choosing the next trip | 9-slice | Fills | — | Now |
| **End-of-trip screen** | How the trip went | Panel and icons | — | — | Now |
| **Title screen** | The striped planet from the menu concept (the PM's suggestion) | Screen size | — | **Steve hasn't confirmed** | Later |

---

## Rough count
These are separate things to draw in Aseprite. Frames, tiles and layers inside one piece aren't counted separately.
Effects are counted apart, because they're code, not drawings.

| Group | Now | Next | Later | Total |
|---|---|---|---|---|
| 1. Rooms and the deck | 17 | 4 | 5 | **about 26** |
| 2. Hull | 6 | 0 | 3 | **about 9** |
| 3. Balloons and rigging | 6 | 0 | 2 | **about 8** |
| 4. Pipes | 13 | 2 | 0 | **about 15** (about 45 cells with every join, look and state) |
| 5. Machines and controls | 21 | 0 | 1 | **about 22** |
| 6. Crates and cargo | 8 | 0 | 1 | **about 9** (3 bodies, 8 contents) |
| 7. The player | 22 moves | 0 | 2 | **about 24 moves, about 110 frames** |
| 8. Wrecks and the world | 5 | 2 | 4 | **about 11** (the haze cloud puffs only if Fog isn't enough) |
| 9. Effects | 0 | 0 | 0 | **none drawn** (the pipe tearing open is counted in pipes) |
| 10. Outlines and the screen | 21 | 0 | 2 | **about 23** |
| **All to draw** | | | | **about 147 pieces** |

| Effects (code, for a Dev) | Now | Next | Later | Total |
|---|---|---|---|---|
| Ported from the library | 14 | 1 | 1 | **16** |
| Built in code from library effects | 8 | 0 | 1 | **9** |
| Godot lights | 1 | 0 | 0 | **1** |
| **Library effects to port** | 10 | | up to 4 | Fire, Embers, Fog, Impact, Explosion, Rain, Lightning, Sparkle, Pickup, Power Up; later Poison, Snow, Ice, Bubbles |

## Draw these first
These ten settle the scale, the palette and how pieces join, so everything after them is easier. **Draw 1–3 as one
scale test** and show Steve before going further.

1. **Player: idle and walk** (and one reach pose). It's the scale everything else follows.
2. **Deck and floor tiles, a back wall tile, a room post and the railing,** set together with the player. This shows
   the grid and the room look.
3. **A pipe straight, corner and burst piece, and the open end,** on that same test, to check pipe lines up with rooms.
4. **Hull: bow, one middle bay and stern.**
5. **Tank,** with its fill and glow layers.
6. **Boiler,** redone at game size, with its cracks and lit layers.
7. **Balloon envelope** in its five fullness states, with the burner. The flame is the library's Fire.
8. **Crate kit:** the three bodies, a lid, two contents and the tie-down ring.
9. **Forge and workshop,** with the anvil, hot metal and glow. The fire is the library's Fire.
10. **Wheel, crank with dial and valve,** the three controls players use most.

Then the build outline, tick and cross, and the stores icons, because version 4 shows them all the time.

**At the same time, a Dev can start on the effects,** which need no drawing: port Fog, Fire, Embers and Impact from
the library first, build the hot gas from Fog, and add the haze in front of the ship. Check and record each effect's
licence in `docs/licenses.md` first.

---

## Questions Steve must answer before drawing starts
**These change how the whole ship is put together, so they need a conversation first.** None of them has been chosen
on Steve's behalf.

1. **How big is a pixel? Answered:** [the player is 48 px tall](../direction/2026-12-02-art-scale.md). When the art
   looks grainy zoomed out at the wheel, clouds pass in front of the ship so the view looks hazy for a reason (section
   8). The zoom levels stay as they are.
2. **One grid for everything?** The proposal, still sound at 48 px: rooms on **16 px tiles** (a third of the player),
   and pipe on **48 px cells**, 3 tiles across and about one player tall, like version 4's pipe grid. That keeps laying
   pipe quick, and pipe always lines up with walls and floors. A finer pipe grid (24 px) would look neater but take
   twice as many pieces to lay. Is one pipe piece per player height right?
3. **How tall is a storey?** At 48 px, the proposal is **96 px from floor to floor**: a 16 px floor and 80 px of
   headroom, which is two pipe cells and about two players, like the concept art's rooms. Version 4's cabin is taller,
   about 144 px (three players). A lower storey fits more rooms on screen and stacks neatly; the Dev would need to check
   the player's jump still fits under a ceiling. Should rooms be one fixed height, so they always stack?
4. **Cut away, or walls that fade?** The concept art shows every room cut open, with no front wall. That's clearest for
   building and pipe. The other choice is a front wall that fades when the player walks in, which looks more like a
   ship from outside but hides what's inside.
5. **Balloons or sails?** The concept art's ship has sails and no balloons. The game's lift comes from two balloons.
   What should the balloons look like: round hot-air balloons (first pass), long gasbags, or something patched
   together? Should sails stay as decoration?
6. **Should the balloons be drawn in each fullness state, or stretched by the game?** Drawn states look better and
   read clearly, but need about five pictures per balloon. Stretching one picture is cheaper, but pixel art stretches
   badly.
7. **The palette, and what marks pipe.** Should there be one shared palette for everything, taken from the concept art?
   Version 4 marks inside pipe with a grey band and pipe the player laid with a brass stripe, so a piece can have both.
   Should real art keep those two marks, or show inside pipe another way, such as lagging (wrapped pipe)? Each mark
   needs a shape as well as a colour.
8. **Who is the player?** Version 4's sailor (yellow raincoat, red scarf, rain hat), the first pass's aviator (cap and
   goggles), or the concept's goggled welder?
9. **Does the player climb seen from the side or from behind?**
10. **Keep the hen?**
11. **Are the screen's pictures pixel art too?** Button prompts, the height chart and cards could be pixel art or stay
    as the game's clean shapes and text, which stay sharp at any size.
12. **Baked light or game light?** The home gets warmer and brighter when the boiler's connected. Should that come from
    drawn glow layers (simple, the proposal here) or from Godot lights on the art (richer, more set-up)?
13. **How does the ship grow?** Version 4 builds rooms on the deck and the cabin roof. Should the hull also get longer,
    by adding middle bays, or taller, with rooms below the deck?
14. **Tipping.** The ship leans a lot. Pixel art turned at an angle goes jagged. Should the ship turn smoothly (a bit
    jagged), turn in pixel steps (crisp, but steppy), or should the steady view be the main view?
15. **Which things are drawn frame by frame, and which does the game move?** For example, the wheel turning, the
    propeller, dial needles, lamps swinging and ropes. The proposal is that the game moves anything that only turns
    or swings, and frames are only for things that change shape.
16. **Damage as overlays or as broken versions?** The proposal is overlays (cracks, holes, soot) that fit any piece, so
    broken things don't need a second copy of each picture.
17. **Wrecks from the same kit?** The proposal is to reuse the ship's tiles with rust and moss, so wrecks look like old
    ships like yours.
18. **The concept art's floating helper drone:** wanted later, perhaps as the helpers that steer for you?

## What I couldn't work out
- **The exact sizes.** Version 4 has no art files, so I could only convert its measurements to a 48 px player. The
  first scale test will show whether any piece needs to change.
- **Each library effect's options.** I only read the library's index page, not each effect's page, so I don't know
  which ones loop, which play once, or how easily each can be recoloured. The Dev porting them will find out.
- **Whether the ported Fog is enough for the haze,** or whether it needs drawn cloud puffs.
- **Whether the forge becomes its own room** or stays a corner of the cabin. The design calls it "the workshop" and
  "the forge" in different places.
- **How rooms below the deck would work,** and whether the hold's position stays fixed.
- **Which later rooms Steve actually wants.** The later rooms here come from the concept art, not from an approved
  design.
- **The sky:** version 4 paints it in code, and Steve likes it. This list assumes it stays that way unless painted
  layers are asked for.
