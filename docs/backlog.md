# Backlog

> **Mostly a record (2026-12-03, updated 2026-12-10).** The numbered tasks further down are from the old Unreal game.
> Since the Godot move (2026-11-30), the work is the playable ship, built one version at a time: Steve's feedback and
> each version's plan are in the dated notes in `docs/direction/`, and who is working on what is in
> `docs/team/roster.md`. Since 2026-12-10 the live work is the open-sky progression plan, which is the first section
> below.

The PM owns this file. Steve sets the priorities. Check items against the game before calling them done or open.

Status: `open`, `in progress (<agent>)`, `blocked (<why>)`, `done (<date>)`.
Lanes: **Sim** = Dev A (simulation core), **Play** = Dev B (player, building, camera). The two Devs stay out of each
other's files and assets.

---

## Now: the ship you build (Steve, 2026-12-12)

"Fully modular ships like FTL and No Man's Sky freighters, but structured and hand painted." This comes first, and it
replaces the fixed ships, slots and ship plans in the items further down (P1.2, P1.8, P2.1, P2.2, P2.4, P3.2).

| # | What | State |
|---|---|---|
| M1 | A ship worked out from any layout: floors, ladders, walls, weight, air, weather, docking | done (2026-12-12), check "built" |
| M2 | Cut rooms come home as crates and are unpacked at the yard, anywhere on her; the yard for moving things, balloons, deck parts and cutting lessons | done (2026-12-12), check "builder" |
| M3 | New voyages start in the two-room ship; the first job flown for real and home | done (2026-12-12), check "firstroom" |
| M3b | One set of numbers for the ship that every room, balloon, propeller and deck part adds to or takes from; every room does something; one screen for using any room; the yard shows what would change | done (2026-12-12), check "shipstats" |
| M4 | Prices, lift and weights played and tuned, so the next room always feels close | economy pass done on paper (2026-12-12, Steve asked for it), check "economy": something new to buy every one to three trips, everything paid for in about 90 minutes. Weight counts since 2026-12-21 (Steve chose it): once she weighs more than 0.7 of what her balloons lift, crates on deck included, their heat cools faster, so a bigger balloon brings more home (`Flight.load_cooling()`, check "liftplan"). Flown by the robot (demo "gameplay"): one room home from the Coal Pigeon costs about 8 heat more than it did, of a 60 tank. Still open: Steve playing it. First guesses for Steve: 50 off the debt at a time, the yard a fifth cheaper once it's paid, and what a crated room sells for |
| M5 | Wrecks in different shapes, laid out from the same pieces, longer and better loaded further out | done (2026-12-12), check "wreckshapes" |
| M5b | Go below on a wreck, and cut the sound room out of her hull instead of off her deck | done (2026-12-12), check "belowdeck" |
| M6 | Finer hull, balloon and deck parts, so a richer ship looks richer; burners, scoops and plating in classes on the ship you build | Balloons, propellers and hull plates done (2026-12-18): each class from D to A has its own painting, from patched cloth and grey iron to striped silk and brass, and wrecks keep class D ones. Check "built". The burner and the scoop followed (2026-12-20): the burner is a part of its own now, hung under the balloon on its chains instead of painted into it, in four classes from rusty iron to brass with a red band, and the scoop's bell has class C, B and A paintings. `tools/cut_burners.py` cuts them; pictures from the demo "classes". Planking and rails followed the same day, and go with her plating class: sound oak at C, dark walnut with brass nails and turned posts at B, red mahogany with a cream stripe, brass rails and a red rope at A (`tools/make_planks.py`, `tools/cut_rails.py`; the class C rails are the class B ones recoloured, after three paintings of them came back wrong). M6 done 2026-12-21 |
| M7 | Name your ship | done (2026-12-20), check and demo "naming". A row at the shipwright's yard opens a box to type a name or have one suggested. The name is saved with her layout, shows on the banner when you give it, and heads the title screen's log. It stays off the ship herself (Steve, 2026-12-20, after lettering on the balloon was tried and turned down). Open, for Steve: whether anybody should say her name, and whether it should cost anything |
| M8 | Laying your own pipe, parked until now for modular ships | open, for Steve to say |
| M9 | The little robot, P4.RR.0T for now (Steve, 2026-12-12), shows you what is broken. He never leaves the ship (Steve). He has his own bubble and six things to say; the big box at the bottom is for character dialogue, see M12 (Steve, 2026-12-13) | first version done (2026-12-12), check "mate". Open, for Steve: whether you start with him or find him broken on your first wreck |
| M10 | The HUD cleaned up to match Steve's picture (2026-12-13): one brass-and-slate look, heat and oxygen top left with what's next under them, height in feet, a bigger scope, two dials bottom left, and a framed box with a face for whoever's talking | first version done (2026-12-13), pictures from the demo "hudfull". Open, for Steve: who the Navigator in the picture is, and whether the second dial is the hull |
| M11 | More going on in the city (Steve, 2026-12-13): the flue tanks as real heat tanks, windows on and off, electricity off the wires | first version done (2026-12-13), drawn by `effects/city.gdshader` from two maps that `tools/map_city.py` makes out of the painting (run it again if the painting changes). Pictures from the demo "cityfx". The tops of the two tall buildings and the east end of the street were painted the same day (`tops.png`, `east.png`). Their windows stay lit: they aren't in the maps |
| M12 | The people (Steve, 2026-12-13): ten characters, what they say, and a Who's who in the logbook | Drafts in `docs/story`. Built: the talking box, the next key (Q, D-pad left), the Who's who page, all the portraits, saving who you've met (check and demo "talk"), what starts each talk, and people standing in their places. The main story is Steve's (2026-12-14): a kid raised on stories of his parents, and a path down to the core. How it could play is in `docs/story/storyline.md`, with five questions waiting for Steve |
| M13 | The first missions teach flying and scooping before growing the ship (Steve, 2026-12-13): Greta's test flight, heat for the Holloways, Marlow's lost crate, then the hold | Built (2026-12-13), check and demo "missions". Work that isn't fetching, once she has her hold (2026-12-14, check and demo "trips"): Odile's soup for the Long Table, which goes cold, Doctor Sen's reading from the third band, and Elias's three strikes once there's a storm battery. They come round again |
| M14 | **A much bigger map, up and down as well as across** (Steve, 2026-12-14: "in the future we need to greatly expand the map vertically and horizontally"). The main story needs it: the core is far below the third band | **Going down: first version built 2026-12-21**, the dark under the fire, for Steve to play. Still to do: the rest of the way down to the core, weather that differs from place to place, and a wider map. See "The bigger map" below |
| M15 | **Other planets, and travelling between the stars** (Steve, 2026-12-14) | An idea for much later. See "Other planets" below |
| M16 | **More cities** (Steve, 2026-12-21) | Three built (Steve, 2026-12-22). All three have their own look; Elsewhere's is put together from our own scrap (2026-12-28, Steve: "We should have plenty of scrap"). The people in the street talk, and each city has a job of its own (2026-12-22). They still need named characters. See "More cities" below |
| M17 | **A better guide for new players** (Steve, 2026-12-27: "Tutorial or parrot popups or something"). **Built 2026-12-28**, on his go-ahead: the opening plays when you start a new voyage, your first hot current and first wreck each have a short scene, and so does the first time you tie up at Highstair, Cinder and Elsewhere (`cutscene.gd`). P4.RR.0T goes to each new thing, shines his lamp on it and says which button (`guide.gd`), and the "next" button asks him what to do when nobody's talking. "Hints" in the settings turns his showing off | Checks "scenes", "guide" and "firstdock". Steve still has to read his lines and say what he thinks of the scenes **The part in orbit came off the front on 2026-12-28** (Steve: the airship "wouldn't work in space", and he'd "want to draw a spaceship probably"). If he does, the old orbit view is in git at `3f4c0f2` (`sky/orbit.gdshader` and `_voyage()` in `cutscene.gd`). |

### A town made of old spaceships (Steve's remark, 2027-01-01)

> This is great it almost looks like the town is made up of old space ships

He said it on seeing Gran's ship beside Ember Reach. It isn't story yet. It would fit what's there already: the first colonists lived in orbit before they came down
(`docs/story/storyline.md`, "Who tells it"), so their ships could be what the first streets were built from.

For Steve: do you want that to be true?

### Wildlife in the clouds (Steve's idea, 2026-12-30)

> I keep thinking we might need creatures down in the clouds. Native wildlife even.

Nothing's built or settled. A suggestion to start from: big, slow drifters that graze along the hot currents, so following them finds you heat, and that scatter
just before lightning. On the night the storm opens they could hang still in the shaft as you go down past them.

For Steve: on 2026-12-14 he said "of course life couldn't have originated here", about where people came from. Native creatures would mean Hesper has life of its own.
They need painted art, so pictures come first.

### The bigger map (M14)

**The dark under the fire (built 2026-12-21, on Steve's yes to starting the deeper map).** The design is development's, so it's
all open to change:
- The bottom of the storm is a bed of fire where a ship with no heat comes to rest, and the scoop always finds some. That's
  unchanged, so nobody can be stranded.
- A **sinking weight** stands on deck. You earn it in Cinder, where the ice fisher builds one for you after two jobs (2026-12-25). Greta only sells them once you've been given one, or if your voyage is past "Calling home" already (160 crowns and 10 scrap, first guesses). Resting in the fire, let go of down
  and press it again, and the weight goes out on its chain and pulls her through. Up winds it in, and she floats back to the fire
  with no heat at all.
- Under the fire it's dark and nearly still. There's no heat and no air to scoop down there, so what she carries is how long she can stay.
- **Fire ice** (frozen methane, which burns) falls in streams. The scoop catches it. Sell it to the chandler, or burn it from the hold:
  it's the only heat down there. Sitting under a thick stream breaks something in
  about a quarter of a minute.
- **Every wreck that sinks ends up there,** where she went down, with whatever was left aboard. Older ones lie there too, with better rooms.
- Josie asks what's under the fire once you've been in the third band.
- The numbers and words are in `planet.gd`, apart from the ship's and the shop's. Check "under", pictures "under".


**How big it was before that, from the code (2026-12-14).** The places go from 800 to the west of the city to 1,080 to the east, which is
about four minutes end to end at top speed. Up and down it's only about 180, from just over the highest raft to the
bottom of the storm. So it's ten times wider than it is tall, in a game about diving.

**What stops it growing today:**
- The weather is one strip 420 wide that repeats all the way along, with every current, pocket and rough patch placed by hand
  (`CURRENTS`, `POCKETS` and `PATCHES` in tuning.gd). A wider map would just be more of the same sky.
- The bottom is fixed at about -78, in the air grid (`BOTTOM`, `ROWS`), the bands (now a list in `planet.gd`) and the rule that the scoop always finds
  heat down there (`FLOOR_TOP`).
- How rough it gets stops rising 1,200 out (`FAR_EDGE`).
- The painted sky, the depth gauge, the scope and how fast heat is used are all set for today's height.

**Suggested order (mine, for Steve to change):** go down first, because the story and the dive both need it (the first part's done, above). Then give each stretch of sky its own weather, so going further
looks and flies differently. Then go wider, with more places to stop.

**Watch out for** empty flying. The map should only grow as fast as there are things to find in it and faster ships to cross it, and
it probably needs somewhere to fill up and sell a long way from home.

**The stretches of sky (built 2026-12-21, development's design, for Steve to play).** The sky's the same as ever for about 330 each
way from the city, so the first lessons haven't changed. Past that, going west: **the Sours** (thick foul air) and **the Pale**
(white, snowing, and balloons cool faster; the line to the core lies out this way). Going east: **the Rattles** (hot currents, quicker lightning and bigger rough
patches), **the Long Calm** (little to hurt you or to scoop) and **the Furnace** (the hottest currents, and rough air to match). Each has its own
colour, says what it is the first time, and goes on the chart. They're `SKIES` in `planet.gd`. Check "skies", pictures "skies".
Still to do for M14: the rest of the way down, and going wider with more places to stop.

### More cities (M16)

Steve, 2026-12-22: use Ember Reach's art as a placeholder, and try "a vertical city or one at a depth we wouldn't expect or maybe one that
is never in the same place twice". All three are built. The names, words, places and prices are development's, so they're open to change.

- **Highstair**, the vertical one, far out west in the Pale. It's three streets, one over another, from down in the storm up into the sun. You come in at the
  bottom, under it and round to the far side. A hoist lifts the whole ship: stay at the wheel and push up or down, one street a push. The
  climb costs no heat, and the crew set her balloons for the new height. Glass and crystal are cheap at the bottom and dear at the top.
- **Cinder**, the one nobody would look for, in the bed of fire under the Rattles. It floats where a ship with no heat comes to rest. The
  heat's free. Food's dear, and they buy the air out of your oxygen tank, up to what they have bottles for. It's in the fire and not under it, because
  nobody's supposed to know what's underneath.
- **Elsewhere**, the one that's never in the same place twice. It moves once you've been and gone, or after ten minutes, but never while you could see it.
  You hear where it is at piers and rafts, and that word can be out of date. Its trade is different each time, and its odd stall has one crated
  class C or B room.

You hear of them one at a time on the pier or at a raft once the teaching jobs are done, or find them by flying. Then they're on the chart, the scope
and the map room's list. Only Ember Reach has a mission office and a yard. It's all data in `cities.gd`. Check "cities", pictures "cities".

**People in the street (2026-12-22).** Walk past somebody and they stop, look at you and say something in a small bubble over their
head. It's one line each, once a voyage, and it's about you when it can be: the fish you're carrying, a rattle in the ship, having been under the fire.
The words are in `passers.gd`, and they're development's, so they're open to change. News of the other cities comes this way too. Before
this it only went into the logbook, so nobody would have seen it. Josie also calls on the radio the first time you see each city. Passers-by have no names
or portraits, and nobody with a name from Ember Reach is out in another city any more.
Four people from the first batch who weren't in use live there instead: the mechanic in goggles, the cook with the pot, the one in glasses, and the messenger. Named characters there need portraits
painted. Check "passers", pictures "passers".

**Work from each city (2026-12-22).** Each city's market has a job at the top of its list, and it's handed over by itself when you tie up in the right
street. They come round again. The jobs, words and pay are development's first guesses, all in `errands.gd`. Check "errands", pictures "ride".
- **Highstair:** a crate of glass for Ember Reach. Rough air cracks it, and they pay less for cracked glass.
- **Cinder:** somebody who wants to go home to Ember Reach. They wait below deck, breathe your oxygen and talk on the way. Cinder can't refill your oxygen.
- **Elsewhere:** a parcel for a neighbour who's moved to Highstair, Cinder or Ember Reach. It puts the place on your chart if you hadn't heard of it.

**Chapters (Steve, 2026-12-22).** The story goes city by city. You help the people there first, then somebody trusts you with a page your mum left, and
each city gives your ship something new that opens places you've already flown past. The outline Steve said yes to: Highstair (a great lamp, for
dark places in the storm), Cinder (the sinking weight, earned there and not bought), Elsewhere (a sail for the fast winds, and racing Vender to
the last page), then going down. Story missions after chapter one don't wait for ordinary jobs. Ideas for later: calls for help on the way, and
people you've helped living aboard.
- **Highstair's missions are built (2026-12-22):** the furnace, the hoist, the cloud counter's glasses and the page. They're in `chapters.gd`, and the words
  are development's, so they're open to change. Its trouble is there from the start, so you can help before the story sends you. Voyages that
  had already taken "Calling home" find everything working. Check "highstair", pictures "highstairs".
- **The great lamp and the dark places (2026-12-23).** The glassblower on Low Street builds you the lamp once you've fetched its lens (2026-12-25). Four great
  black clouds hang in the storm and never move, one of them just west of home. Without the lamp you can't see anything in there and there's nothing to
  find. With it, each has an old ship lost inside, with a room or fitting better than you'd find nearby, and amber crystals. They're in `glooms.gd`, drawn by
  `effects/gloom.gdshader`, and the lamp is the painted signal lamp from the older ships. Check "gloom", pictures "gloom".
- **Cinder's missions are built (2026-12-24).** The town has all the heat there is and hardly any air, so its lamps burn low until you give it sixty
  seconds out of your oxygen tank. Then a market boat comes down cold to the east with somebody aboard, and you tie up to her and bring them in. The outline
  said "take somebody home", but Cinder's ordinary job already does that, so this is fetching somebody who's just arrived. After both, there are two jobs
  for the ice fisher (2026-12-25), who then bolts a sinking weight to your deck, in the first clear space. The page is with a ship of the town that sank under the street, so you dive for it with the
  new weight. Josie puts "Stopped for the night" on the board alongside Highstair's page, in either order, and "Calling home" waits for both. Josie doesn't
  ask what's under the fire until you have a weight. The words are development's. Check "cinder", pictures "cinders".
- **Lightning gear comes from Cinder (Steve, 2026-12-24).** His words: "You should have to fly down without either the first time. Then seeing a big
  rod in action at the city, ask around about the tech and have a mission path to outfit yourself with a rod and then later a battery to store it", and
  "we'd want a functional city rod". Built the same day. Cinder's tower carries the Needle, a great rod that lightning hits every few seconds, and a ship
  within 85 of the pier is under it: a strike that builds up on her goes to the Needle and does her no harm. After the rescue, the child with the kite and
  the lamplighter explain it, and the lamplighter puts a rod up at your stern for copper you fetch, which takes strikes harmlessly. After the weight, the ice
  fisher builds a storm battery for jars and three lumps of fire ice and crates it for Greta to fit. A battery keeps half as much again of each strike with a rod to feed it. Development's
  choices, open to change: a storm battery found by luck in a wreck still works without a rod.
  Electricity doing more than making heat (the lamp, the sonar, the weight's winch) is an idea for later.
- **New gear is earned (Steve, 2026-12-25).** His words: "Your consistently handing new tech over without it feeling earned. A single button press and then
  you have a whole new room. I suggest making these things mission rewards for completing 1-3 missions for a person." So nobody gives your ship anything for
  a chat now. Each piece is the end of one to three jobs for the person who gives it, and the check "highstair" fails if one isn't:
  - **The great lamp**, from the glassblower: relight their furnace, then fetch the big lens off a sunken lightship, the Steady Light, out west.
  - **The lightning rod**, from the lamplighter: fill the air bottles, then fetch copper off the Tall Order, in the storm where the lightning's worst.
  - **The sinking weight**, from the ice fisher: fetch a drum for their own chain off the Big Nora, resting in the fire, then bring up chain from the bottom
    of the Deep Breath, three decks down on your mask.
  - **The storm battery**, from the ice fisher again: a dive under the fire for the jars off the Sour Grapes and three lumps of fire ice.
  - The words, wrecks and places are development's. In `chapters.gd` a step with "bring" is one of these. The second half of Cinder has its own check, "cinderdeep".
  - **The sail**, from the rigger in Elsewhere: a parcel for a neighbour first, then a mast off the Quick Sister under the fire, and canvas off the Paper Moon in a black cloud.
- **Elsewhere is built (2026-12-25, released in 0.0.15).** Everything about it past the outline Steve said yes to is development's choice: the jobs, the wrecks, the words, and how the race goes.
  - **The fast winds** are at 112 to 127 (east) and 132 to 147 (west), over the top of every town. `WINDS` in `planet.gd`. They add 1.5 to any ship's speed and 13 with the sail out.
  - Rough air takes the sail in for you. It never tears.
  - **The race** is in `chase.gd`. The kite turns round at each edge of the map, Vender only ever gets a bit of its tail, and if you drop out it waits for you.
  - Elsewhere drifts between 38 and 52 now. It used to go up to 88, which would put its towers in the wind.
  - Checks "elsewhere" and "kite", with pictures of the same names.
- **Its own street (2026-12-28):** old paintings that never got used, lashed together by `art/elsewhere/make_elsewhere.py`: two early Ember Reaches, a wall of rooftops, and the first ship's hull. It cost nothing.
- **Next:** chapter five with Steve.

**Highstair's painting (2026-12-22, Steve picked it to go first).** Three streets that stack on one lift shaft, with the hoist's rail up the west side:
glassblowers at the bottom, homes and the mender in the middle, marble and gardens at the top. The originals are in `art/highstair/`,
`tools/cut_highstair.py` cuts them, and `STREETS` in `city.gd` says where the stalls, lights and sparks are. Pictures "highstair".

**The size of them (Steve, 2026-12-22: "people look like munchkins").** Both paintings came out with doors nearly twice as tall as a person, so
they've been made smaller: Highstair to 68% and Cinder to 57%. Highstair's streets are 30 apart now (6, 36 and 66), so the paintings still
meet. The scale's written down in `docs/agents/art.md`, `tools/scale_sheet.py` shows a picture with the people in front of it, and the check "cities" measures the doors.

**Cinder's painting (2026-12-22).** The town is made of the ships that came down cold: four hulls chained side by side carry the street, one stood
on end is the tower, a broken one roofs the smithy, and a stern cabin is somebody's house. Fire ice burns blue in tubs at the Cold counter. The original
is in `art/cinder/`, and `tools/cut_cinder.py` cuts it and makes a few corrections by hand, because the Gemini account ran out of credit after the first
picture. Worth another pass with Gemini one day: the street's seen slightly from above, and the balloon could be baggier. Pictures "cinder".

**Still to do:** a few people in each with something to say (they only have strollers now), and work on a board of their own. The
blank signboards in the borrowed painting are stalls with nothing in them yet.

**For Steve:** the names, whether any of them belongs to the story, and whether Highstair is too far west (the story's line
straight down is "far out west" too, and hasn't been given a place).

### Other planets (M15)

Nothing is designed. Two things to do meanwhile so we don't block it:
- When M14 is built, keep everything that makes this planet what it is (its bands, weather, gases, places and painted sky) together
  as one set of data, so that a second planet is another set and not a rewrite.
- Leave a door open in the story. The kid's home is a space ship in Steve's words, so there's already a way to arrive from
  somewhere else and a way to leave.

## The open-sky progression (Steve approved the plan, 2026-12-10)

This section is the live work, and it comes before everything below. The plan is
[the progression proposal](progression-proposal.md); read it first, because each item here is only a pointer into it.
Each step has to be playable before the next one starts. Steve's open decisions in the proposal stay open: build what
doesn't depend on them, use a placeholder where one is needed, and ask the PM before settling one. The currency's name
is a placeholder until Steve picks it.

Today's fixed line of places, building the next ship round a wreck's hull, jobs only at rafts, and stores with no
limit are all replaced by this plan.

**Step 1. The first 30 minutes' foundation** (city, board, currency, many places at once, ship plans and shipyard)

| # | Task | Status | Done means |
|---|---|---|---|
| P1.1 | The city: one screen with the dock, the board and the shipyard, in Ember Reach for now (name still Steve's to confirm) | done (2026-12-10) | A new game starts docked in the city; the board and the shipyard can be walked to |
| P1.2 | The First Gasp bought on credit: the shipwright sells her, and the debt shows | done (2026-12-10) | The debt's size is a placeholder; it's paid off with money, not with scrap |
| P1.3 | The currency, with a placeholder name: job wages and selling goods pay it; it pays the debt and buys repair parts | done (2026-12-10): wages only, no selling yet | Money isn't carried in the hold |
| P1.4 | The city board: three or four jobs, refreshed each time the player comes home, built from a few mission types plus hand-written patron jobs (Bess and Old Tam's jobs become patron jobs) | done (2026-12-10) | The player picks the job, so two runs needn't match |
| P1.5 | Hold many places at once, replacing the fixed list and the "next place and the one after" tracking: job wrecks, random wrecks and landmarks | done (2026-12-10) | A real code change; job wrecks stay until the job is done |
| P1.6 | One hold for everything: goods, crates, ship plans, a loose module, materials and repair parts all count toward its space and weight. The First Gasp's hold is the few crates tied down on deck; no warehouse | done (2026-12-10): space counted in crates' worth (First Gasp 5, Second Wind 6, Pneuma Horizon 8, cargo holds add more); "Hold 3 of 5" beside the purse; she won't cast off overfull, the counter won't sell into a full hold, and the inventory can throw things over the side; check "holdspace" | Replaces stores with no limit; a full hold forces a choice |
| P1.7 | Ship plans: a crate found at a wreck, opened docked in the city to a build menu (picture, materials against what you have, stats, a Build button, the "This will scrap your current ship" warning). The crate comes back at its wreck if lost | done (2026-12-10): a plans crate lost over the side drifts back to its wreck; check "plansback" | Replaces building the next ship round a wreck's hull |
| P1.8 | The first 30 minutes as a path: the first job, the repair, two or three more jobs, plans found by about minute 18, the Second Wind built by about minute 24 | done (2026-12-10): timed from the game's own numbers (check "opening"): job 2 done at about 13.5 min, plans found at about 17, the Second Wind built at about 22, leaving a few minutes for an off-route wreck. No numbers needed changing | Playable start to finish with the First Gasp scrapped and the debt still owed |

**Step 2. Rooms and modules on the Second Wind**

| # | Task | Status | Done means |
|---|---|---|---|
| P2.1 | The Second Wind with a boiler room below deck and two empty slots, walkable, with a standard doorway and ladder space in every room | done (2026-12-10) | The ship holds her course while the player is below deck |
| P2.2 | Modules as rooms and fittings, classed D to A, in fixed slots: a better class fits the same slot with its own art | done (2026-12-10): rooms below deck, and five fittings on deck (balloon, burner, scoop, propeller, hull plating) from the Second Wind on; better ones are cut from random wrecks and swapped in, with painted pallets and a brass class tag; checks "horizon", "fittings". Fitted-on-the-ship art per class still to come | Empty slots show as bare hull; a swapped-out module is scrapped for materials |
| P2.3 | The cutting skill, rank D to A, taught by the shipwright at rank D; one intact module per wreck now and then, one loose module can ride in the hold | done (2026-12-10): the "first_room" story job; random module drops wait for step 3 | The board's guaranteed class D cargo hold room can be cut free and installed |
| P2.4 | Changing ships: class D and C modules are scrapped with the old hull; B and A come across into free slots or matching fittings | done (2026-12-10): the Pneuma Horizon has four bays (one with her boiler room) as a placeholder for Steve; class B and A rooms and fittings come across, the rest are scrapped; checks "horizon", "fittings" | The Pneuma Horizon's slot count and plan timing stay open for Steve |
| P2.6 | Rooms belong to the hull, not pasted on it (Steve, 2026-12-10, after 0.0.5). Today each room is its own painting drawn through a window cut in the front layer, so its outlines, light and shading don't match the ship | done (2026-12-10): modelled in Blender, painted by Gemini as one with her hull, her own top plank over the hold; all 28 room pictures redone (art/blender) | Each bay and each room class is painted into the Second Wind's own picture (or a matching cutaway layer), lit by the same lamps, with the hull's edges running over it; an empty bay looks like bare hull of the same ship |
| P2.5 | Decide with Steve how much the fittings change stats (balloon, burner and plating, or all cosmetic); left to development | built the middle way as a switch (Modules.FITTINGS_THAT_COUNT), written up for Steve in docs/progression-proposal.md: balloon, burner and plating change how she flies, scoop and propeller are looks only. Waiting on Steve | Written up in plain words for Steve, not guessed |

**Step 3. Random wrecks**

| # | Task | Status | Done means |
|---|---|---|---|
| P3.1 | Random wrecks across the map that drift and sink, made from the known hull layouts with random rooms, cargo, hazard and damage | done (2026-12-10): one wreck picture for all of them for now; one every 1 to 2 minutes, lasting 4 to 7, are placeholders | A find is now or never; how often and how long are Steve's open decisions |
| P3.2 | About 10 more random-drop hulls with their own slots and highest class, found as ship plans at random wrecks | replaced (closed 2026-12-21): wrecks are laid out from pieces since M5, in 15 or more shapes, and there are no ship plans to find any more | See M5, check "wreckshapes" |
| P3.3 | Distance sets danger and reward; the ship's range is the edge, not a wall | done (2026-12-10): further out, random wrecks carry better rooms and fittings, and the weather hits up to 1.8 times harder; a mark on the heat bar shows the heat to get home, with warnings near and past it; weight already slows the climb; check "faraway" | Heat, oxygen and carrying weight decide how far the player goes |

**Step 4. Air on a coarse grid, with deep gas harvesting** (Steve chose a coarse grid first; one set of rules on every build, browser included)

| # | Task | Status | Done means |
|---|---|---|---|
| P4.1 | Coarse air grid with simple rules: sort by weight, drift, drain, refill; shown as soft fields, not sprites | done 2026-12-10 (open sky only; air_grid.gd, sky/gas.gdshader, check "gasgrid") | Scooping visibly drains a pocket, which refills from its source |
| P4.2 | Deep gas harvesting: new gases found only in deeper bands, richer and riskier | done (2026-12-10): foul air (spoils oxygen) and ember gas (hot fuel on the cloud tops); ember gas has its own tank on the Second Wind and Pneuma Horizon, burns for a hard climb with the burner cranked all the way up, and sells to the city chandler; check "embertank". Foul air has its own tank too (2026-12-11): it catches foul air before it spoils the oxygen, weighs her down, sells in the city and can be vented; check "foultank". A filter room (2026-12-11) scrubs it into good air for the oxygen tank, burning a little heat, quicker in better classes; found on random wrecks, and Doctor Sen's job "Breathing the bad air" brings the first one after four jobs; painted by the Blender method (art/blender/filter_room.py); check "filter". Both tanks now come with the tank room (2026-12-11, Steve): class D holds more heat and oxygen, class C adds a foul air tank, class B an ember gas tank, class A holds more of all four; without one, foul air spoils the oxygen and ember gas can't be kept. The Pneuma Horizon starts with a class C tank room. You read the levels in the small tanks' sight glasses in the room's picture, not on the HUD; classes C to A repainted by the Blender method (art/blender/tank_rooms.py) | Each gas has a colour and a pattern or symbol |

**Step 5. Trade runs** (prices and a menu at the raft stations; only fun with danger or a choice of route)

| # | Task | Status | Done means |
|---|---|---|---|
| P5.1 | Buy cheap at one station, sell dear at another | done 2026-12-10 (chandler and Kettle open in the open sky; two rafts in OpenSky.RAFTS; check "trade") | Prices read without sums |

**Step 6. Floating islands** (once the art pipeline is proven)

| # | Task | Status | Done means |
|---|---|---|---|
| P6.1 | Land on islands held up by vents or lifting gas; mine ore, gather crystals, find caches | done (2026-12-10): two islands (OpenSky.ISLANDS), ore and crystals that grow back, painted island, ore and crystal art; and a strongbox cache on each that never comes back (money and stores); checks "islands", "caches" | A landmark worth exploring |

**Art that goes with these steps** is in `docs/agents/art.md`: pieces for the ship you build, rooms and fittings in
classes D to A, and damaged pieces for wrecks.

**Risks to keep watching** (from the proposal): generated jobs feeling the same, pacing of lucky and unlucky finds, a
balloon that costs too much to reach, the cost of the city's art, the return trip doubling the flying, money plus materials being two
economies, and the debt feeling like a punishment.

---

The older sections below are records of the Unreal game and earlier Godot versions.

## 0. Setup (before any Dev starts)

| # | Task | Owner | Status | Done means |
|---|---|---|---|---|
| S1 | Free disk space or choose a drive for the project | Steve | done (2026-11-24: project on F:, 401 GB free; Unreal cache at `F:\UnrealDDC`) | 100 GB+ free where the project, engine cache and builds live |
| S2 | Move the checkout out of OneDrive | Steve + PM | done (2026-11-24: `F:\Dev\gasp-survivalcraft`) | The repo lives outside OneDrive sync; OneDrive locks and re-uploads Unreal's thousands of cache files |
| S3 | Install Visual Studio 2022 (Community) with "Game development with C++" and the Windows SDK | Steve | done (2026-11-24: VS Community 2022 17.14 at `F:\VS2022`) | `vswhere` finds it; Unreal compiles a blank C++ project |
| S4 | Unreal C++ project `Gasp` created; `.gitignore` for Unreal; `.gitattributes` sending `.uasset`/`.umap` and binaries to LFS | Dev (Sim) | done (2026-11-25, merged) | Clean clone builds headless; no Intermediate/Saved/DerivedDataCache in git |
| S5 | Headless test run from the command line (Unreal automation, `-nullrhi`) and one passing smoke test | Dev (Sim) | done (2026-11-25, merged) | One command runs every suite and reports pass or fail |
| S6 | Capture harness: launch the game into a named state from the command line and save a screenshot | Dev (Play) | done (2026-11-25, merged: `tools/capture.ps1 -State <name>`) | `-state=<name>` produces a PNG; used for every milestone screenshot |

## 1. Float test (greybox), the first playable

Order below is the build order. Sim and Play run side by side after S4–S5.

| # | Task | Lane | Status | Done means |
|---|---|---|---|---|
| F1 | Atmosphere table: pressure, temperature, density and composition by altitude; two layers plus crush depth | Sim | done (2026-11-25, merged) | Tests: density falls with height; layer boundary and crush depth where the table says |
| F2 | Buoyancy core (convert game altitude to model altitude at about 1:100, per the brief): rig mass, centre of mass, envelope lift from hot hydrogen versus ambient air, drag, damping, fixed timestep | Sim | done (2026-11-25, merged) | Tests: a balanced rig holds altitude without bouncing; added mass sinks it; uneven mass tilts it toward the load |
| F3 | Fluid volumes: tanks and pipe networks as lumped volumes; 5–6 gases; pressure, temperature, mass conserved; condensing gas to liquid | Sim | done (2026-11-25, merged) | Tests: mass conserved through join, split, condense and detach; no orphaned fluid on deconstruct |
| F4 | Heat: reactor to heat exchanger to envelope temperature; burner boost that consumes hydrogen and oxygen | Sim | done (2026-11-25, merged) | Tests: reactor alone holds a light rig; a heavy rig needs burn; burn uses oxygen at the stated rate |
| F5 | First-person player on a moving, tilting rig; gamepad; tether so falling off reels you back | Play | done (2026-11-25, merged; not yet played on a real gamepad) | Walks the deck while it pitches and climbs without sliding or jitter; Deck controls only |
| F6 | Suit vitals: oxygen, suit temperature, water; canisters refill oxygen | Play | done (2026-11-25, merged; not yet played on a real gamepad) | Tests: vitals drain and refill at stated rates; empty oxygen kills the player |
| F7 | Building: place frame, rigid pipe pieces and machines on snap points with a radial wheel | Play | done (2026-11-25, merged; not yet played on a real gamepad) | Every piece placeable and removable on a gamepad; removal returns fluid per F3 |
| F8 | Machines wired to the sim: scoop, tank, condenser, reactor loop, burner | Sim + Play | done (2026-11-25, merged) | Each machine reads and writes its volume; changes show in the rig's mass and lift |
| F9 | Helm seat: sitting switches to the outside rig camera; reactor, burner, vent and ballast-dump controls; altitude-hold autopilot (Steve, 2026-11-25) | Play | done (2026-11-25, merged; not yet played on a real gamepad) | Sit, fly, trim and stand up again on a gamepad; with altitude hold on, the rig holds a set altitude within a stated band after a load is added |
| F10 | One piece of wreckage with a grapple and tow line; the salvage brought aboard joins the rig (Steve, 2026-11-25: a 2.5 t wreck towed at full weight, its 450 kg tank cluster kept, frame and canopy cut loose) | Play | done (2026-11-25, merged; not yet played on a real gamepad) | Towing it visibly drags and tilts the rig |
| F11 | Greybox sky: two visible cloud layers and a crush-depth floor | Play | done (2026-11-25, merged; not checked on a Deck) | Layers readable from the helm camera at 1280×800 |
| F12 | HUD at 1280×800: altimeter, attitude, oxygen, temperature, water | Play (UX spec) | done (2026-11-26, merged; not yet played on a real gamepad; View not pressed) | Matches UX's spec numbers; text fits with 16 px side and 10 px top and bottom clearance |
| F13 | Failure: crush depth loses the rig; restart | Sim + Play | done (2026-11-25, merged; Restart not pressed on a real gamepad) | Sinking past crush depth ends the run and offers a restart |
| F14 | Deck performance check of the float test | Dev + Distribution | done (2026-11-27: the Deck holds 40 fps on every benchmark scene, numbers in `docs/perf.md`) | Frame rate measured on a Deck (or Deck settings on PC) and written down |
| F15 | Playtest: Steve and the Playtest agent play the float test | Playtest | open (2026-11-26: the first run was cancelled for want of keyboard and mouse controls; F16 added them, and a fresh build follows) | P0–P3 report; Steve answers "is trimming fun?" |
| F16 | Keyboard and mouse controls, found by the F15 playtest (2026-11-26): WASD and mouse-look do nothing, so the PC is unplayable without a gamepad; prompts show gamepad buttons only ("(X) Take oxygen from the canister") | Play | done (2026-11-26, merged; not tried with a real mouse, gamepad or Deck) | Every float-test action works on keyboard and mouse as well as a gamepad; prompts show the key for the device in use |
| F17 | Fixes from the F15 second run (2026-11-26): mouse look about 7 times too slow; no controls card on foot; the oxygen prompt shows when near a canister instead of when aimed at | Play | done (2026-11-27, merged) | A full turn takes about 16 cm of mouse at 800 dpi, proved through the real input path; Tab, F1 and View show an on-foot card; use prompts follow the crosshair. Then Steve plays the float test |
| F18 | Fixes from Steve's own play (2026-11-27): gamepad controls feel inverted (camera and build wheel); no sense of motion; the rig's weight isn't shown; switches don't say what they switch; pipes don't say what flows where | Play | done (2026-11-27, merged) | Every gamepad axis checked against the usual convention (stick up looks up, stick right turns right, the wheel picks the slice the stick points at) with a test each, plus an invert-Y setting for the gamepad; altitude change visible in the world (clouds passing, layers moving by); the helm shows the rig's mass and its lift; every switch and valve names what it controls and its state; a pipe shows what's in it and which way it flows |
| F19 | Engines: steer the rig sideways, burning methane with stored oxygen (Steve, 2026-11-27), for "go from A to B" challenges | Sim + Play | done (2026-11-27, merged) | An engine part on the build wheel, fed by pipe with methane and oxygen, that pushes the rig sideways with an honest thrust and propellant use; the helm steers it; spent propellant lightens the rig |
| F20 | Thicker air test (Steve, 2026-11-28): measure the starter rig, the F19 engine and a simple skiff at 1, 2, 4 and 7 bar, so Steve can choose the working layer's depth. Nothing in the game changes | Sim | stopped (2026-11-28: report finished on `claude/f20-air-depth-e656b9`, not merged, by Steve's choice; the game stays at 1 bar) | A report in `docs/air-depth.md`: for each depth, air density and temperature, the envelope size for the starter rig's weight, spare lift with and without the engine plant, the engine's thrust and top speed, a skiff's lift and wing needs, and what else would need retuning; a recommendation |

## 2. Right after the float test

| # | Task | Status | Notes |
|---|---|---|---|
| A1 | Credits and licences screen in the pause menu | open | Reads `docs/licenses.md` entries; includes the Unreal notice; a test fails when a font or asset is added without a credit. Square One shipped without one and needed 1.0.1 |
| A2 | Save and load (first save format) | open | Every store release adds a test save that later versions must load |
| A3 | Raise team limits if the PC copes | open | PM reviews with Steve |

## 3. Later (logged, not scheduled)

- **Design question for Steve:** should the starting rig be expandable, should it be steerable around the map like an
  airship, and can players spend resources to build a new, larger airship? (Steve, 2026-11-25, raised after F5.)
- Rig feel from F2, for the float-test playtest: it settles slowly (about 2 minutes), and a tonne 15 m off centre
  leans it only about 2° because the envelope sits 40 m above the deck. Knobs: damping, the altitude scale, envelope
  height.
- The deck map's rig sits at world Z 3 km, which is 300 km at the ×100 scale, above the atmosphere table's 100 km top,
  so its air is clamped to 110 K. F8 needs to give the rig a real starting altitude (Dev B, F6, 2026-11-25).
- F6 tuning for Steve's review: the body runs ×20 real time (a full suit lasts about 46 min at rest, 15 min walking),
  and the suit battery lasts about 26 min in the cold with nothing to recharge it yet.
- F3 simplifications: liquid doesn't pool at the bottom of a tank; ammonia condenses slightly too easily when warm;
  no burst pressure. Cost 0.37 µs per volume per step on the PC, not measured on a Deck.
- **Design question for Steve (F4):** one minute of full burn uses about 40 kg of oxygen, which is 3,400 minutes of
  suit breathing. Options: bigger oxygen stores, a smaller burner, or burning stays rare.
- **F4 stability:** answered by the F9 altitude-hold autopilot (Steve, 2026-11-25).
- **F8 finding, decided:** added weight runs the rig away downward (cold air enters the open mouth as it falls). Steve
  chose an altitude-hold autopilot on the F9 helm (2026-11-25).
- F8 gaps: only one reactor and one burner per rig; the condenser's heat-pump work isn't modelled; the sim rig doesn't
  drift with the wind; console commands not typed into a running game.
- Altitude hold modes (Steve, 2026-11-25, F9): a helm setting. Normal (default) burns, with the reactor at full, while
  sinking or more than 2 m below target and climbing too slowly; it recovers from +380 kg in about 11 min for 168 kg of O2.
  Economy burns only to stop a fall, then creeps back on the reactor over hours. Built to grow: more automation modes later.
- Envelope visual (Steve, 2026-11-25): for now a greybox sphere shows only from the helm camera. Drawn at the sim's
  size and place (100,000 m³, 57.6 m across, centre 30 m above the deck) its bottom sits 1.2 m above the deck, through
  the 2.6 m cabin roof. Art must resolve it: reshape the envelope or cabin, or raise the envelope.
- F9 gaps: no rig carries ballast yet, so the ballast dump does nothing; one tank pair can't recover a 1 t load (tanks
  run dry at 46 min). F11 gaps: the water deck seen from above is the weakest look; no shot from above the ammonia deck;
  not checked with Lumen off or on a Deck; sky planes cost about 0.8 ms on the GTX 1060.
- F10 finding, for the playtest: the rig floats so close to neutral that, with the hold off, it follows a sinking
  wreck down and the line carries little. With the hold on and F9's burner and tanks, a tow takes about a minute and
  the rig is back at height 11 min later for 167 kg of O2. The starter rig has no burner: securing the 450 kg sinks it
  about 1.4 km in an hour. So salvage needs a burner and tanks first. Is that the progression we want?
- F10 gaps: the line is drawn straight even when slack; no pay-out; the cut-loose frame vanishes; the wreck doesn't
  collide with the rig; the winch isn't a build obstacle; in the capture the torn canopy sits beside the frame.
- F13 gaps: hull creaks and groans are log lines, not sounds; the starter rig wasn't sunk to crush depth without the
  debug dive.
- F12 HUD gaps for UX: the helm controls card has no tow buttons (A grapple, D-pad right reel, D-pad left cut), and the
  old hint line that showed them is gone; warnings can overlap the build wheel's top chips when both are up; no frame
  for building with a blocked piece. The burner-oxygen bar's full mark is the most the supply has held, for want of a
  capacity in the spec.
- F12 spec follow-ups: Steam Input button glyphs before the demo; captures with the debug text off for UX; a
  colour-blind check; Roboto needs a `docs/licenses.md` row (Apache 2.0) when it goes in.
- **Decision for Steve and Art (F14, 2026-11-26):** the game has never run Lumen, on the PC either: the project never
  turned it on and the engine's default is off, so every capture so far is without it. Turning it on for the PC changes
  the look and costs GPU time. The Deck stays off either way.
- F14 PC numbers (GTX 1060): the Deck profile costs 2.8–3.0 ms of GPU a frame and holds 40 fps on every scene; Normal
  costs 5.5–5.8 ms.
- F14 Deck follow-ups (2026-11-27): run the benchmark uncapped on the Deck (`-BenchUncapped`) to learn the true GPU cost
  (capped, the heaviest scene reads 11.5 ms of 25); one 32 ms hitch on `deck-plant` in one of two runs, not a shader stall,
  watch for it again.
- F15 first-run findings on the packaged build (GTX 1060, 2026-11-26): about 15 D3D12 "failed to create compute
  pipeline" errors at startup and no `stable.upipelinecache` (P2); "Failed to find resolution value strings in
  scalability ini" with `-nodeck` (P3). Nothing past the start screen was tested.
- **F15 second run, stopped after about 15 minutes (2026-11-26, F16 build, simulated mouse and keys):**
  - P1: mouse look is about 7 times too slow. A full turn takes about 73,500 counts, roughly 117 cm at 1600 dpi
    against the 16 cm target, at 85 fps and 30 fps alike. Check with a real mouse.
  - P1: Tab (tap or hold) shows no controls card on foot, so a new player can't find the keys.
  - P3: the oxygen prompt shows when near a canister, not when aiming at it.
  - Worked: E refills oxygen (92% to 100%), WASD walking, 81–86 fps at 1600×900 on the GTX 1060.
  - Not tested: the tether, building, the helm and flying, the tow, warnings, crush depth. Playing through
    screenshots is slow and costly; Steve playing, or a scripted capture run, is cheaper.
- F19 numbers and gaps (2026-11-27): 200 kW engine at 30%, 4 m propeller, 4,959 N static thrust, top speed 6.4 m/s;
  0.80 kg/min methane and 3.19 kg/min oxygen at full. Methane can't be condensed where the rig flies (it needs over
  5,000 bar), so a carbon-bed methane separator collects 0.32 kg/min (its blower power isn't modelled). Gaps: no real
  gamepad, keyboard or Deck; the engine's waste heat goes to the sky, not the envelope; number keys reach only the
  first 10 of 12 wheel pieces; the use prompt reaches 3 m, so the demo's player start is just out of reach of the engine.
- **F20 result (Dev A, 2026-11-28; report on branch `claude/f20-air-depth-e656b9`, not merged, by Steve's choice; Steve chose to stay at 1 bar):** Dev A
  recommends 2 bar with a 66,700 m³ envelope, else 1 bar. The PM recommends staying at 1 bar: deeper air lifts more
  (1.5 times at 2 bar, 2.2 at 4) but makes the rig slower, a balloon skiff is still 23 m across at 2 bar (28 m at 1),
  and 2 bar needs medium retuning plus a breathing and cabin-pressure decision. 4 bar breaks earning oxygen by diving;
  7 bar is in the water clouds. Wings fly at 4 and 7 bar but can't hover at a wreck.
- **Safe clouds, dangerous depths (Steve, 2026-11-30):** see `docs/direction/2026-11-30-safe-clouds.md`. If players sink too deep, they can
  always save the ship for now. **Still to design:** what each danger does, special gases, and how players save a ship
  that's too heavy or has broken pipes. **Later:** a harder mode where they can lose the ship. None of this is in test 1.
- **Core mechanics (Steve, 2026-11-30):** pipes, weight and imbalance stay. How detailed they are and how they work are
  still open. Steve's later answers add a heat loop and a ship that really leans, with sliding cargo
  (`docs/direction/2026-11-30-heat-and-lean.md`). The reviews are compared in `docs/direction/review-summary.md`, and the
  approved rules and pass marks are in `docs/direction/rules-plan.md`. **The rules test is on the shelf.** On 2026-11-30 Steve approved a small playable ship instead
  (`docs/direction/playable.md`). Notes from the rules test (`docs/direction/2026-11-30-test1-decisions.md`). For how the game
  plays, start with `docs/direction/how-it-plays.md`. Before test 2, decide how extra bags and scoops work. Wrecks and trade
  are reasons to go high, and trade still needs designing
  (`docs/direction/2026-11-30-energy-high-goals-and-art.md`). See `docs/direction/2026-11-30-core-mechanics.md`.
- **New direction (Steve, 2026-11-30):** Godot, with a 2D or 2.5D side view, about building a home in the sky. See
  `docs/direction/2026-11-30-godot-direction.md` and the PM's `docs/direction/pivot-assessment.md` (waiting for
  review). The tasks in this file are on hold. Don't close, delete or start any until Steve approves the new plan.
- **Float test verdict (Steve, 2026-11-28): the hard-science approach is not fun, and the game needs a new loop.** All
  Devs are recalled. Start no feature work until Steve picks a loop; the brief still describes the old one. From
  Steve's play: pipe placement was great; the goal, the motion and what the systems were doing weren't clear. Steve
  hasn't played F18 or F19, which tried to fix some of that.
- **Answered (Steve, 2026-11-28: stay at 1 bar): thicker air.** The working layer at 1 bar holds 0.17 kg/m³ of air, a seventh
  of Earth's, which weakens lift, propellers and wings. A giant's air can't be heavy, but deeper is denser (about 0.45
  at 4 bar, 0.65 at the 7.4 bar water clouds). PM recommends a Dev test of the rig, engine and a simple skiff at 1, 2,
  4 and 7 bar before choosing.
- **F19 decisions (Steve, 2026-11-27):** keep methane and oxygen driving a propeller (an electric motor on the
  reactor was offered and declined: methane gets a use, and travel costs air). The engine plant (about 2 t) leaves the
  starter rig 1,975 kg short of lift; leave it: moving the platform like a ship is earned later. Before merge, the
  engine panel shows oxygen time too and says which runs out first. Wind drift is about 20 lines (Dev B); not added.
- **Design idea, the skiff (Steve, 2026-11-27):** early game, the player flies a small skiff from the platform to a wreck,
  high risk and high reward, to hook it and bring it back. Moving the platform itself like a ship is earned later.
  Open questions for Steve: what keeps the skiff up, what drives it, and what happens if it fails.
- **Steve's own play of the F17 build (2026-11-27):**
  - P1: controls feel inverted: the camera directions and the radial (build) wheel. Which device and which views not
    yet known.
  - P1: no sense of motion. The background looks still whatever the altitude change; the rig seems to sit in place.
  - P2: the rig's weight isn't shown anywhere clear, so trimming has nothing to read.
  - P2: switching reactors and valves on and off doesn't say what is being switched or what it does.
  - P2: pipes place well, but nothing says what material is moving, or from where to where.
  - Design: the goal reads as "move up and down". Steve expected a "go from A to B" challenge, since the controls are
    all about manoeuvring. The brief's loop (dive for richer hauls, climb back before the weight sinks you) isn't
    visible in the float test. The atmosphere model already has wind speed by altitude; the sim rig doesn't drift
    with it (F8 gap).
- F18 findings and gaps (2026-11-27): no gamepad axis was inverted in code (tested through the real input path); one
  real fault fixed, the helm view stuck about 0.6 s after pushing past its pitch limit. Which view felt inverted to
  Steve is still unknown. `gasp.Input.InvertGamepadY` has no menu yet. The cloud wisps cost about 0.1–0.2 ms on the PC,
  unmeasured on the Deck, and nobody has felt them in play. Until F19 gives the engine its own sentence it reads "This
  is the engine."
- F17 gaps: the helm use prompt still uses the wide 60° cone; nothing tells a new player that Tab shows the controls
  (Dev B suggests showing the on-foot card for 10 s at the start, as the helm card does); a "Windows Security"
  window (`PickerHost.exe`) opened as the packaged F17 build started, left unanswered for Steve.
- F16 gaps: the mouse speed (about 16 cm a full turn) is a guess, not felt; the Deck's trackpads may flip the prompts
  to keyboard labels; standing up with E right after sitting with E relies on Unreal ignoring held keys, untried by
  hand; UX's HUD spec lacks the fourth card row and the keycap and mouse glyphs.
- F7 limits: frames only at deck level (no stacking, no vertical pipe runs); outboard frames not walked on yet.
- F5 cabin renders white instead of grey-blue under auto exposure.
- Easier mode (Steve, 2026-11-24).
- Wreck logs and stories (Steve, 2026-11-24).
- Hydroponics bay, after Early Access (Steve, 2026-11-24).
- Check the June 2027 Steam Next Fest dates and sign-up deadline.
- Check the working title "Aetherdrift" and the final title for clashes before the store page.
- Decide where private test builds go: a password-protected Steam beta branch or the private itch.io page.
- Decide whether GASP gets a website, and whether a Content agent runs it.
