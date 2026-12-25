# GASP ship and progression proposal (draft)

Dec 10, 2026 · @Steve Pursell

## Summary

**Changed by Steve, 2026-12-12: ships are fully modular.** His words: "fully modular ships like FTL and No Man's Sky freighters, but structured and hand painted." There are no fixed ships with slots any more. This page was rewritten to match that day; where an older passage disagrees, this wins.

A new game starts in a floating city, where the player buys a small ship on credit: two rooms, a wheelhouse, a heat tank and a little balloon. From the first trip on they cut rooms out of wrecks and build them into her wherever they like, beside, below or up on deck, and the hull closes round them. More rooms weigh more, so she needs more balloons, which the shipwright sells. The player earns a living from the city's mission boards, and the ship they end up with is their own shape.

The dive-for-heat loop stays the core of every trip. What changes is why you go: jobs you choose, wrecks you find and modules you want, not the next stop on a fixed route.

## The first 30 minutes

The numbers here are guesses for Steve to play and change. The robot has flown the first four jobs from end to end (checks "missions" and "firstroom"), and nobody has played them yet.

**The ship you start with is fine as she is, and the first three trips teach you to fly her (Steve, 2026-12-13).** Growing her starts with the fourth. Until then the board has one job on it at a time.

| Mission | What happens | What the player learns |
| --- | --- | --- |
| 1. Greta's test flight | You leave with hardly any heat, drop into the hot current under the city, fill the tank and come home. Greta waits on the pier and pays you there. The Flue station won't fill you until it's done | Steering, climbing and diving, scooping, tying up |
| 2. Heat for the Holloways | Their burner's gone out. They want forty, and a full tank is sixty, so you have to scoop on the way there or on the way back | The mission board, the beacon, making heat last, stopping beside somebody |
| 3. Marlow's lost crate | Your first wreck, out west with clear sky all the way. Tie up, cross over in your mask and carry one sealed crate back | Throwing the line, the mask, carrying, weight |
| 4. A hold of her own | A coal barge with a cargo hold still whole below deck. Cut it out, which packs it in a crate, and fly it home. At the yard, unpack it and choose where it goes | Cutting a room free, and growing the ship |

| Time | What happens | What the player learns |
| --- | --- | --- |
| About 20 to 28 min | More jobs, each a little deeper or further out. Goods and scrap fill the new hold. The next room you find may be more than the little balloon can lift | Oxygen, steering round storms, choosing what to carry |
| About 28 to 34 min | Back in the yard, a bigger balloon costs about as much as two or three jobs pay. With it there's lift for three or four more rooms | The yard, and that lift is what lets her grow |

The hook at 30 minutes: you owe less, your ship is a shape you chose, she has lift to spare, and there are better rooms out there to find.

## The ship you build

There's one ship and it's yours for the whole voyage. She's a layout on a grid, not a hull with slots (`design.gd`).

- **Rooms go anywhere that joins on:** beside a room, below one, or up on deck, where they stack into a tower. At most 11 long, 4 deep and 3 up for now. The bow, stern, keel, deck, rails and ladders shape themselves round the rooms.
- **On deck or on a roof:** the wheelhouse and heat tank she can't do without, a workbench, a scoop reel, and things that are only for looks (telescope, funnel, lantern, crates, rope).
- **Balloons hold her up.** Three sizes, as many as fit over her. What they lift against what she weighs is the limit on growing: past four fifths of it she flies lower, and she can't be built heavier than all of it.
- **A room cut free is a crate (Steve, 2026-12-12).** You carry it like any other crate, with its name and class on the front, and it can't be unpacked until you're at a shipyard. You can bring home as many as your hold takes.
- **At the shipwright's yard** you unpack the rooms you brought home and choose where they go, and you can move any room, part or balloon, buy balloons and deck parts with crowns and scrap, sell them back for half, and learn to cut better classes of room.

**What happened to the fixed ships.** The First Gasp, the Second Wind and the Pneuma Horizon are still in the code so older saves load, but new voyages don't use them, and jobs for ship plans don't come up. The 10 or so random-drop hulls are dropped.

## Modules

**Terms.** Everything with a class, from D to A, is a module. A module is either a room below deck or a fitting on deck, such as a balloon. Every rule below covers both.

**Rules:**

- **No slots.** A room goes anywhere that joins onto her. A better room of the same kind has its own art, so a class C boiler room looks different from a class D one.
- **The deck stays (decided by Steve).** The helm, burner, balloons and scoop are on deck, where most of the play is. Rooms below deck are walked to and used.
- **Cutting free.** Most wrecks give scrap and goods, and now and then one intact module. Cutting it free is a skill the player learns, not a module. Its rank, D to A, sets the highest class you can cut: rank C takes class D or C, not B. You start knowing rank D, and the shipwright teaches C, B and A for crowns (80, 180 and 350 as a first guess).
- **Coming back for it.** With a map room, a module you can't cut yet is marked if it's on a job wreck or a landmark. Random wrecks sink, so those finds are now or never.
- **One loose module** can ride in the hold, to install later.
- **Swapping.** The module you replace is scrapped for materials.
- **Class A rooms stay on wrecks, and stay tough to find (Steve, 2026-12-14).** Only the farthest stray wrecks have them, about one in 28. The final story mission also gives class A rooms, from Ansel's parents' ship, the Pneuma Horizon.
- **Weight keeps it honest.** Higher-class modules are heavier, so a bigger hold needs more lift.

**How rooms work:**

- Every room has a standard doorway on each side and space for a ladder or hatch, so any set of rooms can be walked.
- The ship holds her course while you're below deck, so leaving the helm in a storm is a choice, not a mistake.
- **The ship is one set of numbers (Steve, 2026-12-12).** "Look at a ship as a series of stats and different rooms add or subtract to those stats. And some rooms also have unique interactions/menus like the map room." Lift, weight, speed, heat tank, heat kept, oxygen, hold, sight and toughness are always listed; air scrubbed, foul air, ember and heat from lightning join the list once she has some. Every room, balloon, propeller and thing on deck adds to them or takes from them, and the flying reads the same numbers.
- Everything with weight slows her a little and takes a little more heat to lift, from the first room on, not only when she's nearly full.
- You use every room the same way, and every room opens the same screen: what it is, what it does for her, her numbers with this room's share beside them, and a list of what you can do there. A short cargo summary is always on screen.
- While you choose where a room goes, every place it fits is outlined, and the ship is shown with it built in.

**Rooms below deck** (as built on 2026-12-12; the numbers for each class are in `modules.gd`):

| Room | What you do there | What a higher class gives | At the start |
| --- | --- | --- | --- |
| Boiler room | Works by itself: keeps her warm, so the balloons cool slower, and drives her faster | Keeps more heat, more speed | Class D |
| Cargo hold | See what's aboard, and throw things over the side | More space, more weight | None. The first job brings one home |
| Map room | Read the chart and set the beacon on any place on it. She sees wrecks from further off | Sees further | Class D |
| Sonar room | Ping for sinking wrecks, see how long each has, and set the beacon on one. Gas pockets aren't in yet | Longer range | None |
| Tank room | Holds heat and oxygen, and you can let the foul air out | Longer dives, more air, then foul air and ember gas | None. Small tanks on deck |
| Forge | Makes repair parts from scrap, and makes her tougher. Until then, parts are bought in the city | More parts from the same scrap, tougher still | None |
| Filter room | Works by itself: scrubs foul air from its tank into oxygen | Scrubs faster | None |
| Storm battery | Built for you in Cinder for jars and fire ice from under the fire, or found by luck in a wreck. Works by itself: a lightning strike goes in as heat and does no harm. It doesn't need a rod on the ship you build | More heat from each strike | None. Mid-game |

**On the ship you build**, the deck has its own parts, bought at the yard: balloons in three sizes, more propellers (one for each row of rooms below deck, and one more), and a telescope, lantern, funnel, crates and rope that each help one number a little. Burners, scoops and hull plating in classes are only on the older ships so far.

**Fittings on deck, on the older ships**, swapped in place. Better ones come from wrecks, like rooms:

| Fitting | What it does | What a higher class gives | At the start |
| --- | --- | --- | --- |
| Balloon | Lift | Carries more weight | Class D |
| Burner | Heats the balloons | Faster climb | Class D |
| Scoop | Gathers heat and gas | Faster, reaches richer gases | Class D |
| Propeller | Pushes the ship sideways | Faster | Class D |
| Hull plating | Toughness in the storm | Fewer breaks, deeper bands | Class D |
| Lightning rod | Earned in Cinder with two jobs for the lamplighter. Stops strike damage | Feeds the storm battery | None. Mid-game |

**For development to decide: are fittings mostly cosmetic?** Steve sees them that way. If they are, the hull sets lift, speed and toughness, and fittings only change the look. The catch: the balloon and burner are what keep the weight trade-off alive. Without them, the only answer to a heavy hold is a new ship. One middle way: the balloon, burner and plating change stats, and the rest are cosmetic. Steve has left this call to development (2026-12-10).

**What development chose (2026-12-10), for Steve to look over.** The middle way. Three fittings change how she flies, and two only change her look:

- A better **balloon** lifts more, so she can carry a fuller hold without sinking. Class A lifts a fifth more than class D.
- A better **burner** heats the balloon faster, so she climbs out of trouble sooner. Class A is nearly twice as quick.
- Better **hull plating** takes more of a beating in rough weather before something breaks. Class A takes nearly twice as much.
- A better **scoop** or **propeller** is finer made and looks it, but does nothing else.

Better burners and plating are heavier, so they eat into what the balloon can carry. When you change ships, class B and A fittings come across and the rest are scrapped, as with rooms. If Steve would rather they were all looks, it's one list in the code to empty, and no fitting changes anything after that.

There's no crane on the ship you build. Crates and rooms are carried across by hand.

**Variety.** Two players' ships differ in shape, and in which rooms they've pushed up:

| Kind of ship | Pushed up | Gives up |
| --- | --- | --- |
| Runner | Propeller, burner | Cargo space |
| Hauler | Cargo hold, balloons | Speed, needs more heat to climb |
| Diver | Hull plating, tank room | Cargo space |
| Salvager | Sonar room, map room | Toughness |

An option for more to find without more classes: modules of the same class in a few makes, such as a light hold that holds less but weighs little.

## Missions and patrons

After the first three trips, which come one at a time, the city's board always shows three or four jobs and refreshes each time the player comes home. The player picks what to take, so no two runs need to go the same way.

Most jobs are built from a small set of mission types. A few hand-written jobs from named patrons are mixed in to carry the characters and the story, the way Bess Holloway's search for the Tin Canary does today. Some jobs are the safety net for progress: the first cargo hold and the first filter room are guaranteed on job wrecks.

**In the game since 2026-12-14:** a delivery (Odile's soup for the Long Table), a depth survey (Doctor Sen) and storm work (Elias). Once she has her hold, one of them is nearly always up beside the wrecks, and never the same kind twice running. The soup goes cold in just under three minutes up in the wind and half as fast down in the storm. Hot it pays 95, warm about three quarters of that and cold half, and you can always go home for a fresh pot. A first guess, like the rest of the prices.

| Mission type | What the player does | Why it sends them into the storm | Needs |
| --- | --- | --- | --- |
| Salvage for a patron | Bring back a named crate from a derelict | Heat to reach the wreck and climb home with the weight | Nothing extra |
| Delivery | Carry goods from the city to a raft or outpost | The route crosses rough weather | Nothing extra |
| Bulk salvage | Bring back any 5 crates of a kind (scrap, bottles, fish) | More weight means more heat, so more dives | A cargo hold |
| Recovery | Find a lost ship and bring back its logbook page | The wreck lies deeper than usual | Class C hull plating |
| Depth survey | Take the ship down to a named band and come back | The depth is the job | Nothing extra for the third band. A sinking weight (earned in Cinder) for the dark under the fire |
| Storm work | Catch lightning strikes and store them | Lightning only happens down in the storm | A storm battery room |

**Job wrecks don't sink** until the job is done. Only random wrecks drift and sink.

## The hold and the economy

**Decided by Steve (2026-12-10): one hold for everything, and no warehouse.** The ship is the player's home and only storage. Everything carried goes in the hold and counts toward its space and its weight: goods, crates, a loose module, materials and repair parts. Until she has a cargo room, she only has space for a few crates tied down on deck, so every trip is a choice about what to carry.

Two kinds of thing go in the hold, and one rule says what each is for:

|  | What it is | Earned from | Spent on |
| --- | --- | --- | --- |
| Goods | Things to sell or hand in: bottles, fish, a patron's crate | Wrecks and jobs | Sold for money, or handed in for patron jobs |
| Materials | Things to build with: scrap, plates, repair parts | Wrecks | Building ships from ship plans, installing modules, repairs |

Money isn't carried. It comes from job wages, selling goods, and selling the yard any crated room you don't want, and pays off the debt and buys repair parts until you have a forge.

Why the hold matters:

- **It weighs the ship down.** A full hold needs more heat to climb, so a greedy run means more dives.
- **It forces choices.** A full hold means dumping something or heading home. Selling goods now or keeping them for a patron job is a choice too.

The currency is new, since today's jobs pay in findings and repair parts. Its name is a placeholder until the setting is chosen. What's lost from the hold when a trip goes wrong is still undecided.

## The open map and random wrecks

The city sits in the middle of the map, and the sky opens out on both sides. **The further from the city, the deeper, richer and more dangerous it gets.**

- **Job wrecks** are placed in the sky when a job is taken, at a distance that suits the job and the ship. They stay until the job is done.
- **Random wrecks** turn up across the map with no job attached. They're found by flying, by sight, or with the sonar room. They drift and slowly sink, so a find is now or never. That's the pull to turn aside from a job.
- **Landmarks stay put:** the story wrecks, raft stations and outposts. They give the map a shape the player learns.
- **The map will get a lot bigger later, down as well as across (Steve, 2026-12-14).** The first new layer down, the dark under the fire, was built on 2026-12-21. It's M14 in the [backlog](backlog.md), and other planets are M15.
- **The ship's range is the edge, not a wall.** Heat, oxygen and what the ship can carry home decide how far the player can go. Bigger ships reach further.

**How a random wreck is made.** Each wreck is laid out from the same rooms and parts as your ship, so each one is a different shape, longer and better loaded further out. Now and then one of her rooms is still whole, and you climb down into her and cut it out. Both were built on 2026-12-12.

What a wreck can hold: salvage to sell, materials, goods for patron jobs, logbook pages and now and then an intact module.

Build 0.0.3 only tracks the next place and the one after it, so the game needs to hold many places at once. That's a real code change.

## Other ways to get resources

Wrecks shouldn't be the only source. These six are candidates, not decisions. The effort and fun ratings are judgement calls from reading the current build, not tested. The order they're built in is set in the build order below.

| Source | What the player does | Effort to build | Fun |
| --- | --- | --- | --- |
| Deep gas harvesting | Scoop new gas types found only in deeper bands. Richer gas lies deeper, at more risk | Low. Builds on the scoop, oxygen pockets and depth bands | High. Strengthens the dive |
| Trade runs | Buy goods cheaply at one station, sell them dearly at another | Low. Prices and a menu at the raft stations already in the game | Medium. Only fun with danger or a choice of route |
| Floating islands | Land on islands held up by vents or lifting gas. Mine ore, gather crystals, find caches | High. Lots of new art, and drifting islands need saving and spacing | High. Landmarks, and exploring pays |
| Drifting outposts | Small islands or rafts that move, so trading spots change between runs | Medium to high, shared with islands | Medium |
| Flotsam netting | Net small debris carried by the storm | Low | Low. Busywork fast |
| Sky creatures | Harvest wild creatures, or follow them to caches | Highest. Behaviour, animation, balancing | Uncertain |

**What new gases are for:** they sell in the city, and later they fuel a burner boost and other fittings. The storm battery stores lightning, not gas.

## Air you can see: ideas from Oxygen Not Included

**Decided by Steve (2026-12-10): coarse grid first.** Build a coarse grid with a few simple rules (sort by weight, drift, drain, refill). If it proves fun, upgrade it later to a fuller gas simulation. One set of rules runs on every build, browser included.

In build 0.0.3, each oxygen pocket is a single point with a radius, drawn as a pale, slowly turning cloud, and the hot currents are glowing bands. They read as objects, not gas. Oxygen Not Included treats air as gas that fills space: each gas has its own look, and gases sort by weight, with oxygen rising and carbon dioxide and chlorine settling low ([Gamepressure guide](https://www.gamepressure.com/oxygen-not-included/base-layout-and-gas-flow/z89d56)). It also has overlays showing oxygen and other materials across the map ([wiki: Overlays](https://oxygennotincluded.wiki.gg/wiki/Overlays)).

Suggestions, cheapest first:

1. **Air as soft fields, not sprites.** Large grid cells each hold a gas and how rich it is. A shader blends them into fog with uneven edges.
2. **Gases sort by weight.** Light gases high, oxygen in the middle, heavy and harmful gases (carbon dioxide, sulphur) low. Choosing a depth becomes choosing a gas.
3. **Vents make the gas.** Thermal vents breathe out rising plumes the player can follow back to the vent.
4. **Scooping visibly drains a pocket,** which slowly refills from its source.
5. **Borders mix.** Mixed air where two gases meet is worth less, as the stale-air rule already starts.
6. **Harmful gases to avoid,** using the poison effect already planned.
7. **An air scope:** an optional view of each gas's type and richness, like Oxygen Not Included's overlays.

Each gas needs a colour **and** a pattern or symbol, so nothing depends on colour alone.

**Cost and limits.** The pocket code already has a slot for other air types. This is mostly shader work, not painted art. The Steam Deck runs Oxygen Not Included and Stationeers well, so it isn't the limit for a fuller simulation later. The browser build and writing the simulation are: a later upgrade would need C# or a GPU compute shader, not GDScript.

## Making it: the art

**Update, 2026-12-10 (Steve):** rooms and new ships are now modelled in Blender in game units, then painted over by
Gemini as pixel art and cut into pieces (method in `art/blender/README.md`). All 28 room pictures were made this way,
one room at a time inside the painted hold, with classes C to A painted from class D. Ships that already have a
painting keep it. The template-sheet method below is how it was first planned, kept for reference.

**Update, 2026-12-12:** the ship is put together from painted pieces (hull planks, beams, deck, rails, ladders, bow and stern parts, balloons, deck parts) at the rooms' own scale, so any layout looks painted without painting a hull. How the pieces were made and cut is in `prototypes/ship-builder/README.md`.

| Art | State |
| --- | --- |
| Rooms, classes D to A | Done, all 28 |
| Hull pieces, deck parts, three balloons | Done as a first set, one class each; the three balloons are one painting at three sizes |
| Better classes of hull, balloon and deck part | Wanted, so a richer ship looks richer |
| Wrecks in different shapes | Wanted |

**Keeping the style from drifting.** No prompt will reliably produce a whole set of pieces in one image that line up exactly. Drift is better controlled by the process round the prompt. The current pipeline already keys out magenta, snaps to the pixel grid and maps colours to a fixed palette.

1. **One generation per family:** all four classes of one room in one image. Pieces made in the same call share a style.
2. **The same two style references every time:** a locked style board and one finished ship. Never feed a new sheet back in as the reference.
3. **Give it the layout as an image:** a magenta template with each piece's outline drawn, asking for an overpaint, as the ship structure prompt does today.
4. **Lock one master palette** and map every sheet to it afterwards. This removes most of the old-and-new look.
5. **Damaged versions are edits of the clean sheet,** so they match piece for piece.
6. **Check the pieces automatically:** a script places every room in a ship's slots and makes a preview sheet.

**Prompt template** for one room family. Image 1 is the template, image 2 the style board, image 3 a finished ship. Bracketed parts change per sheet.

```
Edit the FIRST image. It is a layout template on a pure magenta (#FF00FF) background: four boxes side by side, each exactly [W] x [H] pixels, each with a grey outline showing a ship's room seen from the side, with a doorway on the left and right walls and a ladder opening in the ceiling. Paint one [ROOM, e.g. boiler room] inside each box, in the style of the SECOND and THIRD images. Use those two for style only: copy none of their content or layout.

The four boxes, left to right, are the same room at four quality levels:
1. Class D: patched, makeshift, salvaged parts, dim.
2. Class C: sound, plain, working.
3. Class B: well made, brass fittings, better light.
4. Class A: the best of its kind, polished, ornate.

Style: richly detailed painterly pixel art with real depth. Weathered iron and copper plates (rust orange, verdigris teal, dark steel), dark wood with visible grain, chunky riveted iron, warm amber lamp light against cool blue-grey shadow. Light from the upper left. Saturated teal-and-orange palette. Dark outline, crisp pixel edges.

Strict rules:
- Each room fills its own box exactly: same position, size and shape. The doorways and ladder opening stay in the same place in all four. Do not zoom, crop, shift or rescale.
- Nothing crosses from one box into another.
- Every pixel outside the boxes stays flat pure #FF00FF: no glow, shadow, haze or gradient.
- No text, people, sky or clouds.
```

For the damaged sheet, attach the finished clean sheet as the first image and ask for the same rooms with holes, scorch marks and heavier rust, keeping every edge, doorway and ladder opening in place.

## What carries over, and the build order

Most of build 0.0.3 fits this plan. The table is a reading of the code, not a test of it.

| Today's piece | In this plan |
| --- | --- |
| Dive for heat, climb to a wreck, bring crates aboard | Unchanged. Every mission's core |
| The First Gasp, the Second Wind and the Pneuma Horizon | Only for older saves. A new voyage has one ship, built room by room |
| Building the next ship round a wreck's hull | Gone. You build rooms cut from wrecks into your own ship |
| Jobs board with Bess and Old Tam's jobs | Becomes the city board. Their jobs become patron jobs |
| Stores, and the weight they add | Becomes the hold: everything carried counts toward its space and weight. No warehouse |
| Oxygen pockets, lightning, depth bands | Kept as the dangers that make jobs hard |
| Logbook pages and the Deep Light story | Kept as the long story thread, followed through recovery jobs |
| The fixed list of places | Replaced by job wrecks, random wrecks and a few landmarks |

**Build order**, each step playable before the next:

1. **The first 30 minutes' foundation:** the city, the board, the currency, holding many places at once, and ship plans with the shipyard.
2. **Rooms and modules:** walkable rooms, fittings, classes and the cutting skill. Then, from 2026-12-12, the ship built from them room by room.
3. **Random wrecks.**
4. **Air on a coarse grid,** with deep gas harvesting.
5. **Trade runs.**
6. **Floating islands,** once the art pipeline is proven.

## Risks and pushback

- **Generated jobs can feel the same.** "Fetch a crate from a wreck" wears out fast. Each job needs something to vary: a storm front, scarce oxygen, a deeper wreck, a crate too heavy for one trip.
- **Progress needs pacing.** A lucky module could jump the player ahead, or bad luck could leave them stuck. How often intact modules turn up, at what class and how far out all need tuning. Guaranteed finds on job wrecks, like the first cargo hold, are the safety net.
- **Lift could stall the player.** If a balloon costs too much, good rooms pile up with nowhere to go. Watch how long it takes to buy the first bigger one.
- **The city is a lot of art.** A small city keeps the cost down: one screen with the dock, the board and the shipyard.
- **The return trip doubles the flying.** If every job ends in the city, the trip home can become dead time. Outposts that take hand-ins, or carrying two jobs at once, would help.
- **Money plus materials is two economies.** The split rule keeps it readable, but prices still need to work without sums, in line with how-it-plays.
- **The debt can feel like a punishment.** How much failure costs has to be set with the debt in mind.

## Open decisions for Steve

- [ ] The city: its name, and how it fits the convoy and raft lore
- [ ] The currency: what it's called
- [ ] The debt: its size, and what paying it off gives you (balance later). In the game since 2026-12-12 as a first guess: you owe 300, pay 50 at a time, and once it's paid the yard charges a fifth less
- [x] Fittings: whether they change stats or are mostly cosmetic. Development chose the middle way (balloon, burner and plating count; scoop and propeller are looks), written up above for Steve to look over
- [ ] Modules: confirm the room and fitting lists, and what each class gives
- [ ] Cutting free: higher ranks are lessons at the yard for crowns, as a first guess
- [ ] The research wall at the forge in 0.0.3: keep it, or drop it now that the lightning rod and storm battery are modules
- [ ] What balloons lift and cost, and how long, deep and tall she can grow
- [ ] Her name: the player's ship is only called "the ship" for now
- [ ] How often intact modules turn up, and at what class
- [ ] Random wrecks: how often they appear, and how long before they sink
- [ ] Failure: what's lost from the hold when a trip goes wrong
- [ ] The edge of the map: ship range only, or a story reason as well
- [ ] Long-term play: what keeps players going once they have a ship they like (a long-term balance question, TBD)
- [ ] Whether the Deep Light stays the ending, or becomes one thread among several. The main story is now Steve's of 2026-12-14 ([storyline](story/storyline.md)), which suggests folding the Deep Light into it

## Background: why change

In build 0.0.3 the voyage is a fixed line of places (checked in the code on 2026-12-10):

- Six story wrecks in a set order, from the Marrow to the Halcyon, ending at the Deep Light, which ends the game.
- Three side wrecks and two raft stations just off that line.
- The whole route is about 2,200 units across, roughly four to five minutes of flying at top speed.
- Nothing stops the ship past either end, but there's nothing there: the storm repeats every 420 units.
- The game only tracks the place you're heading for and the one after it.
- The jobs board has seven hand-written jobs from Bess Holloway and Old Tam.

It plays as A, then B, then C. Once the line is done there's no reason to keep flying, and replaying it is the same trip.
