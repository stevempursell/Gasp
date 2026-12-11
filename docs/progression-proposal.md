# GASP ship and progression proposal (draft)

Dec 10, 2026 · @Steve Pursell

## Summary

A new game starts in a floating city, where the player buys the First Gasp on credit and learns to fly, dive and salvage with no shipbuilding at all. Within the first 30 minutes they find the Second Wind's ship plans at a wreck and build her in the city. She's the first ship that takes modules: rooms below deck and fittings on deck, cut free from wrecks. After that, the player earns a living from the city's mission boards, upgrades modules, and later builds the Pneuma Horizon. They own one ship at a time.

The dive-for-heat loop stays the core of every trip. What changes is why you go: jobs you choose, wrecks you find and modules you want, not the next stop on a fixed route.

## The first 30 minutes

**Decided by Steve (2026-12-10).** The First Gasp stays as she is, with no modules. She teaches flying, diving and salvage before the game teaches shipbuilding. The Second Wind, found as ship plans and built in the city, is the first ship the player can customise.

| Time | What happens | What the player learns |
| --- | --- | --- |
| 0 to 8 min | Arrive in the city. The shipwright sells you the First Gasp on credit. Take the first board job: fetch a named crate for a patron from a nearby wreck. Bring the wreck alongside with the hand line and carry the crate aboard. On the way back something breaks, and you mend it with one of her few repair parts | The burner, diving for heat, climbing, the hand line, hold F to repair |
| 8 to 18 min | Two or three more jobs, each a little deeper or further out. One crosses an oxygen band. Lightning starts as far-off flashes, then the odd strike that breaks something, with no way to stop it yet. Crates are tied down on deck and space is tight, so you choose what to carry. An off-route wreck turns up with loose scrap. Back in the city, you buy more repair parts | The oxygen lever, steering round storm cells, choosing what to carry, that the open sky pays |
| 18 to 24 min | A job wreck holds the Second Wind's ship plans, in a crate. Carry it home and open it while docked in the city. With the materials you've gathered, she's built in a short cutscene. The First Gasp is scrapped for materials. The debt is paid off separately, with money | Ship plans, the shipyard, that ships are earned |
| 24 to 30 min | The Second Wind has a bow crane for crates, a boiler room below deck and two empty slots. The shipwright teaches you to cut modules free, at rank D. The board points to a wreck with a guaranteed class D cargo hold room, so your rank D cutting can take it. Cut it free and install it in an empty slot | Cutting a module free and installing it, walking below deck |

The hook at 30 minutes: you owe less, you have a bigger ship with a hold below deck, there's one empty slot left, and there are better modules out there to find.

The Second Wind comes fast on purpose, as the tutorial's big step. After her, a major upgrade comes roughly every 8 to 10 missions.

## Ships and ship plans

The player owns one ship at a time. Each ship has a fixed layout: a set number of room slots below deck, a set of fittings on deck, and a highest module class it can take. Ships are built at the city shipyard from ship plans found at wrecks, never out at the wreck itself.

| Ship | How you get her | Room slots below deck | Highest class |
| --- | --- | --- | --- |
| First Gasp | Bought on credit at the start | None. No modules at all | None |
| Second Wind | Ship plans on a story job wreck | Boiler room installed, plus 2 empty slots | B |
| Pneuma Horizon | Ship plans on a later story or mission wreck | Boiler room installed, plus about 4 empty slots (to set) | A |
| About 10 more hulls | Ship plans dropped at random wrecks across the world | Varies by hull | Varies by hull |

**Decided by Steve (2026-12-10):** the Second Wind and the Pneuma Horizon come through the story and missions. About 10 more hulls come from random drops, so exploring can turn up a ship that suits how you play. Their damaged versions also serve as random wreck layouts.

**Ship plans.** Ship plans come in a crate found at a wreck. The crate is cargo: on the First Gasp it's tied down on deck like any crate, and on later ships it goes in the hold. Docked at the city, press E on it to open the build menu:

- a picture of the finished ship;
- the materials it needs, against what you have;
- its stats: lift, speed, toughness, room slots and highest class;
- a **Build** button, greyed out until you have the materials;
- a warning, **"This will scrap your current ship,"** with the materials scrapping returns and the modules you can keep.

Choose Cancel and it stays a crate until you come back with the materials. A crate lost to the storm or destroyed reappears at the wreck it came from.

**What's kept when you change ships.** Class D and C modules are built into the old hull and are scrapped for materials with it. Class B and A modules come across:

- a room goes into a free slot on the new ship;
- a fitting replaces the new ship's matching fitting (a class B balloon replaces her class D one);
- any the new ship can't take, because there's no free slot or the module is above her highest class, are scrapped.

The Second Wind can take class B, so the move to the Pneuma Horizon can keep something. A loose module in the hold follows the same rule.

## Modules

**Terms.** Everything with a class, from D to A, is a module. A module is either a room below deck or a fitting on deck, such as a balloon. Every rule below covers both.

**Rules:**

- **Fixed slots (decided by Steve).** Installing a room fills a slot. A better room fits the same slot with its own art, so a class C boiler room looks different from a class D one. Ships never stretch or get redrawn.
- **The deck stays (decided by Steve).** The helm, burner, balloons and scoop are on deck, where most of the play is. Rooms below deck are walked to and used.
- **Cutting free.** Most wrecks give scrap and goods, and now and then one intact module. Cutting it free is a skill the player learns, not a module. Its rank, D to A, sets the highest class you can cut: rank C takes class D or C, not B. The shipwright teaches rank D when the Second Wind is built.
- **Coming back for it.** With a map room, a module you can't cut yet is marked if it's on a job wreck or a landmark. Random wrecks sink, so those finds are now or never.
- **One loose module** can ride in the hold, to install later.
- **Swapping.** The module you replace is scrapped for materials.
- **Weight keeps it honest.** Higher-class modules are heavier, so a bigger hold needs more lift.

**How rooms work:**

- Every room has a standard doorway on each side and space for a ladder or hatch, so any set of rooms can be walked.
- The ship holds her course while you're below deck, so leaving the helm in a storm is a choice, not a mistake.
- You use a room by interacting: see the map in the map room, sort and dump cargo in the hold, ping for wrecks in the sonar room. A short cargo summary is always on screen.
- Empty slots show as bare hull, so the player can see what's left to fill.

**Rooms below deck** (first draft; the development work confirms the list and sets each class's numbers):

| Room | What you do there | What a higher class gives | Second Wind at the start |
| --- | --- | --- | --- |
| Boiler room | Keeps the ship warm from the heat tank | Uses less heat | Class D |
| Cargo hold | Sort and dump cargo | More space, more weight | Empty slot. The first module cut free fills it |
| Map room | Shows wrecks further out, marks modules you've seen. The helm has a basic map without it | Wider view | None |
| Sonar room | Ping for wrecks and gas pockets | Longer range, rarer wrecks | None |
| Tank room | Holds heat and oxygen | Longer dives, more air | None. Small tanks on deck |
| Forge | Makes repair parts from scrap. Until then, parts are bought in the city | Faster, more recipes | None |
| Storm battery | Stores lightning as power, with a lightning rod on deck | Holds more | None. Mid-game |

**Fittings on deck**, swapped in place from the Second Wind on. Better ones come from wrecks, like rooms:

| Fitting | What it does | What a higher class gives | Second Wind at the start |
| --- | --- | --- | --- |
| Balloon | Lift | Carries more weight | Class D |
| Burner | Heats the balloons | Faster climb | Class D |
| Scoop | Gathers heat and gas | Faster, reaches richer gases | Class D |
| Propeller | Pushes the ship sideways | Faster | Class D |
| Hull plating | Toughness in the storm | Fewer breaks, deeper bands | Class D |
| Lightning rod | Stops strike damage | Feeds the storm battery | None. Mid-game |

**For development to decide: are fittings mostly cosmetic?** Steve sees them that way. If they are, the hull sets lift, speed and toughness, and fittings only change the look. The catch: the balloon and burner are what keep the weight trade-off alive. Without them, the only answer to a heavy hold is a new ship. One middle way: the balloon, burner and plating change stats, and the rest are cosmetic. Steve has left this call to development (2026-12-10).

**What development chose (2026-12-10), for Steve to look over.** The middle way. Three fittings change how she flies, and two only change her look:

- A better **balloon** lifts more, so she can carry a fuller hold without sinking. Class A lifts a fifth more than class D.
- A better **burner** heats the balloon faster, so she climbs out of trouble sooner. Class A is nearly twice as quick.
- Better **hull plating** takes more of a beating in rough weather before something breaks. Class A takes nearly twice as much.
- A better **scoop** or **propeller** is finer made and looks it, but does nothing else.

Better burners and plating are heavier, so they eat into what the balloon can carry. When you change ships, class B and A fittings come across and the rest are scrapped, as with rooms. If Steve would rather they were all looks, it's one list in the code to empty, and no fitting changes anything after that.

The Second Wind's bow crane winches crates aboard. It's part of the ship, not a module.

**Variety.** Two players' ships differ by which hull they own and which modules they've pushed up:

| Kind of ship | Pushed up | Gives up |
| --- | --- | --- |
| Runner | Propeller, burner | Cargo space |
| Hauler | Cargo hold, balloons | Speed, needs more heat to climb |
| Diver | Hull plating, tank room | Cargo space |
| Salvager | Sonar room, map room | Toughness |

An option for more to find without more classes: modules of the same class in a few makes, such as a light hold that holds less but weighs little.

## Missions and patrons

The city's board always shows three or four jobs and refreshes each time the player comes home. The player picks what to take, so no two runs need to go the same way.

Most jobs are built from a small set of mission types. A few hand-written jobs from named patrons are mixed in to carry the characters and the story, the way Bess Holloway's search for the Tin Canary does today. Some jobs are the safety net for progress: the Second Wind's ship plans and the first cargo hold are guaranteed on job wrecks.

| Mission type | What the player does | Why it sends them into the storm | Needs |
| --- | --- | --- | --- |
| Salvage for a patron | Bring back a named crate from a derelict | Heat to reach the wreck and climb home with the weight | Nothing extra |
| Delivery | Carry goods from the city to a raft or outpost | The route crosses rough weather | Nothing extra |
| Bulk salvage | Bring back any 5 crates of a kind (scrap, bottles, fish) | More weight means more heat, so more dives | A cargo hold |
| Recovery | Find a lost ship and bring back its logbook page | The wreck lies deeper than usual | Class C hull plating |
| Depth survey | Take the ship down to a named band and come back | The depth is the job | Class C hull plating |
| Storm work | Catch lightning strikes and store them | Lightning only happens down in the storm | Lightning rod and storm battery |

**Job wrecks don't sink** until the job is done. Only random wrecks drift and sink.

## The hold and the economy

**Decided by Steve (2026-12-10): one hold for everything, and no warehouse.** The ship is the player's home and only storage. Everything carried goes in the hold and counts toward its space and its weight: goods, crates, ship plans, a loose module, materials and repair parts. The First Gasp has no hold room, so her hold is the crates tied down on her deck, and there's little of it. From the Second Wind on, the cargo hold room is the hold. Carrying more means finding a bigger cargo hold.

Two kinds of thing go in the hold, and one rule says what each is for:

|  | What it is | Earned from | Spent on |
| --- | --- | --- | --- |
| Goods | Things to sell or hand in: bottles, fish, a patron's crate | Wrecks and jobs | Sold for money, or handed in for patron jobs |
| Materials | Things to build with: scrap, plates, repair parts | Wrecks | Building ships from ship plans, installing modules, repairs |

Money isn't carried. It comes from job wages and selling goods in the city, and pays off the debt and buys repair parts until you have a forge.

Why the hold matters:

- **It weighs the ship down.** A full hold needs more heat to climb, so a greedy run means more dives.
- **It forces choices.** A full hold means dumping something or heading home. Selling goods now or keeping them for a patron job is a choice too.

The currency is new, since today's jobs pay in findings and repair parts. Its name is a placeholder until the setting is chosen. What's lost from the hold when a trip goes wrong is still undecided.

## The open map and random wrecks

The city sits in the middle of the map, and the sky opens out on both sides. **The further from the city, the deeper, richer and more dangerous it gets.**

- **Job wrecks** are placed in the sky when a job is taken, at a distance that suits the job and the ship. They stay until the job is done.
- **Random wrecks** turn up across the map with no job attached. They're found by flying, by sight, or with the sonar room. They drift and slowly sink, so a find is now or never. That's the pull to turn aside from a job.
- **Landmarks stay put:** the story wrecks, raft stations and outposts. They give the map a shape the player learns.
- **The ship's range is the edge, not a wall.** Heat, oxygen and what the ship can carry home decide how far the player can go. Bigger ships reach further.

**How a random wreck is made.** A wreck uses one of the known hull layouts, the story ships or the 10 or so random-drop hulls, with random rooms in its slots, random cargo, a hazard and damage. Most rooms come out wrecked, and now and then one is intact enough to cut free. Because slots are fixed, no hull has to be generated.

What a wreck can hold: salvage to sell, materials, goods for patron jobs, logbook pages, now and then an intact module and, rarely, ship plans for one of the random-drop hulls.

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

Fixed slots keep the art bounded. Each ship is painted once, and rooms are separate pieces that drop into slots. No hull is ever generated or redrawn.

| Art | What's needed | Notes |
| --- | --- | --- |
| First Gasp | Nothing new | Keeps her current painted art |
| Second Wind, Pneuma Horizon and about 10 random-drop hulls | Each hull repainted with walkable room slots below deck, ladders and hatches | In build 0.0.3 the Second Wind has no hold or rooms below |
| Rooms | 7 rooms, each in classes D to A, clean and damaged: up to 56 pieces | All slots one standard size for now. Classes could share a base drawing with changes, to cut the count |
| Ship fittings | 6 ship fittings, each in classes D to A | Swapped in place on deck |
| Wrecks | A damaged version of each hull layout | Rooms and damage are added on top in code |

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
| The First Gasp | Kept as she is: the starter ship, with no modules |
| The Second Wind and the Pneuma Horizon | Kept as story ships. Built from ship plans at the city shipyard, with room slots below deck |
| Building the next ship round a wreck's hull | Replaced by ship plans found at wrecks and built in the city |
| Jobs board with Bess and Old Tam's jobs | Becomes the city board. Their jobs become patron jobs |
| Stores, and the weight they add | Becomes the hold: everything carried counts toward its space and weight. No warehouse |
| Oxygen pockets, lightning, depth bands | Kept as the dangers that make jobs hard |
| Logbook pages and the Deep Light story | Kept as the long story thread, followed through recovery jobs |
| The fixed list of places | Replaced by job wrecks, random wrecks and a few landmarks |

**Build order**, each step playable before the next:

1. **The first 30 minutes' foundation:** the city, the board, the currency, holding many places at once, and ship plans with the shipyard.
2. **Rooms and modules on the Second Wind:** fixed slots, modules as walkable rooms and ship fittings, classes, and the cutting skill.
3. **Random wrecks,** using the story hulls and the 10 or so random-drop hulls.
4. **Air on a coarse grid,** with deep gas harvesting.
5. **Trade runs.**
6. **Floating islands,** once the art pipeline is proven.

## Risks and pushback

- **Generated jobs can feel the same.** "Fetch a crate from a wreck" wears out fast. Each job needs something to vary: a storm front, scarce oxygen, a deeper wreck, a crate too heavy for one trip.
- **Progress needs pacing.** A lucky module could jump the player ahead, or bad luck could leave them stuck. How often intact modules turn up, at what class and how far out all need tuning. Guaranteed finds on job wrecks, like the Second Wind's ship plans and the first cargo hold, are the safety net.
- **The First Gasp phase could drag.** She has no upgrades, so if her successor's ship plans come too late, the start feels flat. The ship plans should be found by about minute 18 and built by minute 24.
- **The city is a lot of art.** A small city keeps the cost down: one screen with the dock, the board and the shipyard.
- **The return trip doubles the flying.** If every job ends in the city, the trip home can become dead time. Outposts that take hand-ins, or carrying two jobs at once, would help.
- **Money plus materials is two economies.** The split rule keeps it readable, but prices still need to work without sums, in line with how-it-plays.
- **The debt can feel like a punishment.** How much failure costs has to be set with the debt in mind.

## Open decisions for Steve

- [ ] The city: its name, and how it fits the convoy and raft lore
- [ ] The currency: what it's called
- [ ] The debt: its size, and what it's for after the Second Wind (balance later)
- [x] Fittings: whether they change stats or are mostly cosmetic. Development chose the middle way (balloon, burner and plating count; scoop and propeller are looks), written up above for Steve to look over
- [ ] Modules: confirm the room and fitting lists, and what each class gives
- [ ] Cutting free: how higher ranks are learned
- [ ] The research wall at the forge in 0.0.3: keep it, or drop it now that the lightning rod and storm battery are modules
- [ ] The Pneuma Horizon's slot count, and when her ship plans turn up (placeholder in the game: four bays, one of them her boiler room, and her plans on the board after eight jobs)
- [ ] The 10 or so random-drop hulls: their slots, highest classes and how rare their plans are
- [ ] How often intact modules turn up, and at what class
- [ ] Random wrecks: how often they appear, and how long before they sink
- [ ] Failure: what's lost from the hold when a trip goes wrong
- [ ] The edge of the map: ship range only, or a story reason as well
- [ ] Long-term play: what keeps players going once they have a ship they like (a long-term balance question, TBD)
- [ ] Whether the Deep Light stays the ending, or becomes one thread among several

## Background: why change

In build 0.0.3 the voyage is a fixed line of places (checked in the code on 2026-12-10):

- Six story wrecks in a set order, from the Marrow to the Halcyon, ending at the Deep Light, which ends the game.
- Three side wrecks and two raft stations just off that line.
- The whole route is about 2,200 units across, roughly four to five minutes of flying at top speed.
- Nothing stops the ship past either end, but there's nothing there: the storm repeats every 420 units.
- The game only tracks the place you're heading for and the one after it.
- The jobs board has seven hand-written jobs from Bess Holloway and Old Tam.

It plays as A, then B, then C. Once the line is done there's no reason to keep flying, and replaying it is the same trip.
