# Steve's playtest notes, 2026-12-09 (build 0.0.2, the Pneuma Horizon)

Steve played 0.0.2 and listed what looked or felt wrong. Each item below says what he saw, then what's to be done.
Update the status here as each one is dealt with.

Status: `open`, `in progress`, `done (<date>)`.

| # | What Steve saw | What to do | Status |
|---|---|---|---|
| 1 | The burners' flame looks bad. | Replace the three flat triangles with a proper animated flame (the effects pack or a painted flame strip). | open |
| 2 | The crane's extension looks like cardboard. | Repaint the part of the beam the trolley runs out along, to match the painted crane. | open |
| 3 | The frame that says "you can use this" is jarring. The key above the character already says it. | Remove the frame and the glow round things in reach or in use. Keep only the key prompt. | done (2026-12-09): nothing in reach is marked; only what you're holding is |
| 4 | The hen: remove it, or draw it better and let it walk the deck. | Remove it for now. A painted hen that wanders is a later nicety. | done (2026-12-09): removed |
| 5 | The Stores board needs art. | Paint the ledger and its opened board. | open |
| 6 | The ship's name placard needs art. | Paint a name plate, one per mark (First Gasp, Second Wind, Pneuma Horizon). | open |
| 7 | "How do I know what a valve controls?" | Part of the pipe networks task below. | open |
| 8 | Rope is a brown line, and doesn't look or behave like rope. | Draw rope with twist and thickness, and let it sag and swing. Covers rigging, the hook's line and the grappling line. | open |
| 9 | "I should be able to jump off a high deck to a low one." | Let the player drop or jump from the bridge to the main deck, and from the deck into an open hatch. | open |
| 10 | The recovery tether looks bad. | Redraw it as rope, with the same rope as item 8. | open |
| 11 | The propeller looks bad. | Paint a propeller and spin the painting. | open |
| 12 | "How do I fix things?" Nothing walks you from a break to the forge to fitting the spare. | Teach the first break step by step, as the first dive is taught: make the spare at the forge, walk to the break, open the build menu and fit it. | open |
| 13 | "Tons of art/assets needed to match the same painted quality", for new ships too. | Every visible thing gets painted art; each ship is commissioned as a whole kit of parts at the same pixel size. | open |

## Task: the menus and the fixing mechanic, audited together

Steve, same day: "Audit both the interface and the fixing mechanic together." He then made it exact: by interface
he means the **menus**, "like the building menu and stuff". And on fixing: "is it best to fix using parts? Should
there be just one generic part? etc." He had to ask how to fix things at all.

Fixing today: something breaks and a message names it; you make a spare at the forge from scrap (New part, or
Pipe); you walk to the break, open the build menu, pick the spare and confirm. Nothing on screen links those steps.

The audit covers, from the player's side:

- **Every menu:** the build menu, the forge, the stores, the blueprint wall, the jobs board, the pause and title
  menus. For each: what it's for, how you open it, what's in it, how many presses to do the common thing, and
  whether it could go or merge with another.
- **The whole path of a repair:** how you learn something broke, where, what it costs you while broken, what you
  need, where you get it, and how you fit it. Count the steps and the menus.
- **What you fix with.** The questions Steve put: is fitting repair parts the best way to fix at all; should there
  be one generic part or several kinds; and the alternatives (mend straight from scrap, mend by hand over time,
  one "repair kit"). Say what each does to the storm's threat and to the forge's reason to exist.
- **Where the two meet:** today a repair goes through the build menu. Whether fixing should need a menu at all,
  or just the use key at the break.

**Decided by Steve (2026-12-09):** "the act of fixing should be a progress bar/hold key." So a repair is: stand
at the break, hold the use key, and a bar fills. What it uses up is still open, for the audit.

Steve then suggested (his word was "perhaps"): fixing gets its own key, **F**, not E, so it needs less describing.
When you're by something fixable, the F key hovers over the break itself.

Done means: a written audit with pictures from the game, a proposal put to Steve in plain words with a
recommendation on each question, then the changes he picks.

## Task: pipe networks (audit and revisit)

Steve asked for a whole task on this: audit the pipe networks and their mechanics, then revisit them.

What the audit has to answer, from the player's side:

- **What does each valve control?** Today nothing on screen says. Every valve should show what it feeds when you're
  near it, and the pipe it sits on should be traceable by eye from the tank to what it feeds.
- **Which pipes are there?** List every built-in pipe and every pipe the player can lay, what flows in each, and
  what happens when it breaks.
- **Can you read the flow?** Whether heat moving in a pipe, a shut valve, a burst and an empty pipe each look
  different at a glance.
- **Is laying pipe worth doing?** What the player gains by laying their own pipe to the boiler, and whether the
  rules (where pipe may run, what it must go round) can be understood without being told.
- **What's coming.** The air types Steve approved each need a network: heat (amber), sweet air (pale blue, with
  its own tank), and the boost air he asked to explore (its own tank and its own pipes). Networks must be
  tellable apart by colour and by what their valves say.
- **How pipes look and hang.** Steve asked (2026-12-09) to investigate whether the pipes up to the balloons should
  hang and move with physics, or whether all pipes should be more "noodley" (soft hoses that sag and sway, not
  rigid runs). Try both in the game and show him.
- **Per ship.** Each mark has its own pipes. The First Gasp's are painted on and can't be changed; the bigger
  marks have more.

Done means: a written audit of the above with pictures from the game, a proposal put to Steve in plain words, and
then the changes he picks.

## Task: Sprite Fusion effects (Steve, 2026-12-09)

Steve: "Those effects are too cool to leave on the table." He asked for the Sprite Fusion pixel effects wherever
they fit, since the Breath Bubble already uses their shield.

In the game now (2026-12-09), looks only: pixel fire on the burners, pixel rain and lightning in the storm, embers
in the glowing bottom band, and a sparkle when a repair lands.

Still to do, from his ideas (all his "could", so each is shown to him before it's kept):

- **Lightning that matters.** A bolt can hit the ship at random in the storm and risk breaking something.
- **Lightning rod** as research, so strikes stop doing damage.
- **Rod upgrade** that channels some of a strike into a battery.
- **Poison effect** for the "bad air" type, when that air type is built.
- **Sparkle as a repair mechanic**, beyond the finish sparkle that's in now.
- All 25 recipes, poison and sparkle included, are in `third_party/spritefusion-vfx` (fetched 2026-12-09; see
  `EFFECTS.md` there).

## Pipe networks: what the audit found, and what's changed (2026-12-09)

**What's there on the Pneuma Horizon.** Five built-in pipes, all carrying heat, all starting at the tank:

| Pipe | Feeds | Worked by | When it bursts |
|---|---|---|---|
| Left balloon feed | Left balloon's burner | Left burner crank | Heat leaks out on the way up |
| Right balloon feed | Right balloon's burner | Right burner crank | The same |
| Forge feed | The forge | The forge valve, the only valve on the ship | The forge starves |
| Propeller feed | The propeller | The wheel's throttle | Less push |
| Scoop pipe | Brings heat from the scoop to the tank | Putting the scoop out | You gather less |

Plus the pipe the player lays from the tank to the boiler, which can have valves fitted on it.

**What was wrong.** Nothing said which pipe a control worked. The pipes all look alike and run together under the
deck, so they couldn't be followed by eye. The cranks are called burners in the prompt but look like valves.

**Changed now.**
- Stand by a control (either burner crank, the forge valve, the wheel, the scoop) and its pipe lights up from the
  tank to what it feeds, with a small tag at the far end naming it.
- A burst in the ship's own pipe mends with one repair part, like everything else.
- Three ways of drawing pipes are in the game behind one setting (`Ship.HOSES`): all rigid; the last run up to each
  balloon as a hanging hose that sags and sways (the one that's on now); every pipe as a hose. Pictures in
  `captures/pipes-compare.png`. Steve to pick.

**Still open, for Steve.**
- Whether the hoses should swing with the ship's lean and with gusts, not only sway gently on their own.
- Colour per network, once sweet air and boost air exist: heat amber, sweet air pale blue, boost its own colour.
- Whether laying pipe to the boiler earns its keep, or the boiler should simply connect when built.
- The First Gasp's pipes are part of her painting and can't light up yet.

**Decided by Steve (2026-12-09).**
- Keep the second style: rigid pipe, with the last run up to each balloon a hanging hose.
- The hoses swing with the ship's lean. Not with wind ("that's too much").
- Laying your own pipe is **backlogged until modular ship building**. He always pictured it as part of building the
  ship in pieces.
- Until then, the pre-built pipe is re-laid "in a logical manner with valves that can add an interesting play
  element (if I am low on heat, I'll close off the workshop, for example)".

What that means to build: a tidy pre-built network with one valve per branch that the player has a reason to shut;
the boiler and later machines join pre-built pipe when they're built, with no pipe to lay; the pipe-laying code and
its layout stay in the project, switched off, for modular ships.

## The pull: growing the ship (built 2026-12-09)

Steve's mandate the same day: with little oversight, make the next itch build "fun and with a pull to keep diving,
keep growing". The dive is settled as the value; the work is the reasons round it. The Breath Bubble needn't be tied
to heat. He also asked for the old "head for the next wreck or dive first?" card to go: it was a leftover from the
proof of concept.

**What a new voyage is now.**
- It starts in the **First Gasp**: an open skiff, one bag, a scoop bolted under the bow, no forge. She carries two
  repair parts because she can't make any.
- At **the Marrow** you throw the line, bring her alongside, and find a **shipwright's board** on the gangway. With
  10 scrap (her crates are scrap once carried across and opened) you build the **Second Wind** round her hull.
- The Second Wind has an iron tank that holds more, a forge, a scoop on a reel from her bow crane, and a boiler in
  her hull that keeps her warm for nothing while there's heat in the tank.
- At **the Sparrowhawk** or any later wreck, with 20 scrap and 3 ship drawings, you build the **Pneuma Horizon**.
  Ship drawings are the same ones the Blueprints at the forge spend, so research and the bigger ship compete.
- Everything comes with you each time: heat, stores, cargo, what you've researched and fitted, jobs. Anything left
  on the wreck comes aboard, her page goes in the logbook, and she's gone from the sky. The new ship is whole.
- A line in the top corner always says what the next ship needs and how much of it you have, and it glows when you
  have it all. That's the "one more dive gets you this".

**Decisions I made, and why.**
- No heat cost for the rebuild. The robot played it: the First Gasp spends nearly her whole tank climbing to the
  Marrow, so charging heat there meant casting off and diving again for no interesting reason.
- The Marrow's boiler is scrap to the two small ships, which have nowhere to stand one. The Pneuma Horizon gets a
  boiler in her stores when she's built.
- The second rebuild isn't tied to one wreck, so nobody can miss it for good.
- The four old trip checks still end with the old card, inside the checks only. They want rewriting round the new
  voyage.

**What the robot's play-through showed** (check `growtrip`): one dive and about two minutes to reach the Marrow in
the First Gasp; the Second Wind fills her tank in under a minute with the reel, and reaches the Calliope crossing
low over the storm and climbing at the end.

**Found on the way.** On ships with no hold, the player had been walking through crates (a ladder check compared
"no ladder" with "no hold ladder" and called it the hold). Fixed. The First Gasp's crate of apples now starts at
her stern so it doesn't block the bow.

**Not done yet.**
- The Second Wind's pipes are painted on, so they don't light up, and her forge valve is the only valve.
- The rebuild is a flash, a bell and a camera pull-back. It deserves a proper moment.
- Nobody has played this with their hands. The numbers (10 scrap; 20 scrap and 3 drawings) are first guesses.
- The Pneuma Horizon still asks you to lay pipe to the boiler. Pre-built pipe with valves is the next batch.
- The board's jobs haven't been audited against "does this send you into the storm".

## Oxygen on the open ships (built 2026-12-09, Steve's design)

Steve's rules: it's a gas giant, so there is no good air in the open sky at any height; oxygen comes in pockets you
scoop. His idea for the valve: one scoop, and a changeover between the oxygen tank and the heat tank depending on
what you're trying to scoop, forgiving if you mix them a little by accident.

- The First Gasp and the Second Wind each have an **oxygen tank** (four and six minutes of breathing). It starts
  full, runs down while you breathe by the wheel, and tops your mask up out of the same supply. Empty, you're on
  your mask everywhere.
- **Pale pockets** drift in the storm, richer the deeper they lie. With the **changeover lever** on oxygen, the
  scoop fills the oxygen tank in one and gathers no heat; on heat, a pocket gives nothing.
- **Mixing:** heat scooped with the lever on oxygen is lost and makes the air stale. A few seconds does nothing.
  Badly stale air is used up a third faster at worst, and it clears by itself in under a minute.
- The lever is a lever with an amber and a blue lamp, so it never reads as one of the heat valves. The HUD has a
  pale bar under the heat bar and a dot beside whichever tank the scoop is feeding.
- The Pneuma Horizon keeps her cabin air for now. Pockets are data with a "kind", ready for the other air types.

Not done: the pockets are code-drawn and want painting; they aren't on the radar; nobody has played it, so the tank
sizes and pocket richness are first guesses; the Pneuma Horizon needs the same system with rooms.

## Built-in pipe and lightning (built 2026-12-09)

**Built-in pipe (Pneuma Horizon).** Nobody lays pipe on her now; the laying code stays for ships built piece by
piece. Pipe is already run inside the hull to two boiler berths (hold by the tank, bow by the scoop), each branch
with one valve you can reach from a floor. The boiler snaps to the nearest berth. Open question for Steve: keep the
bow berth (it sits beyond the rail and tips her hard) or have one berth only. The bed plates are code-drawn.

**Lightning.** Within about twice a rough patch's size the ship charges up: sparks in the rigging, static creeping
in from the screen's edges, a hint the first time. At full charge (six seconds right at a patch's edge) the patch
strikes her. Pull away and the charge leaks off.
- Nothing fitted: a strike knocks 7 heat out of the tank and shakes her just over halfway to breaking something.
- Lightning rod (Instruments blueprint: 1 instrument, 1 drawing, 4 scrap): strikes do no harm.
- Storm battery (Ship blueprint, after the rod: 1 drawing, 2 instruments, 2 parts): each strike is 9 heat in the
  tank, so rough patches become worth skirting.
Not done: the rod and battery aren't drawn on the ship; the bolt and flash are code-drawn; numbers are unplayed.
The robot's older checks run with lightning off.

## Pipes strip, storm jobs, depth ladder, wide scoop (built 2026-12-09)

- **Pipes strip** (bottom left, on ships with a forge or boiler): one column per branch showing its share of what the
  pipes can carry; a branch going short flashes red, and a hint the first time says to shut the forge or boiler
  valve when you need to climb. No balance change: the pipes already carried 12 a second against burners that ask
  for 13, so the forge and boiler were already slowing a climb without the player being able to see it.
- **Jobs that send you down.** Three more, each appearing when an earlier one is done: air for Bess (two minutes
  from the oxygen tank), a dive to the third band for Tam, then three lightning strikes caught in a storm battery.
  They pay in findings, which are what blueprints and the Pneuma Horizon cost.
- **Depth ladder.** The storm has three named bands (edges in tuning BANDS). The ship remembers her deepest dive
  and the first time into the second and third bands is announced. Currents and pockets were already richer deeper.
- **Wide-mouth scoop** blueprint (Air): half as much again from every current and pocket.
- Effects: the strike bolt, static and pocket bubbles now use the Sprite Fusion ports in effects/pixelfx.gd.

## Art audit of the small ships (2026-12-09, from Steve)

Steve: drawn-on items sit on top of the painted ships with the wrong size, scale, shadow and depth, and one ship had
a steering wheel on top of a painted steering wheel.
- Both small ships' paintings already have a wheel. The game no longer draws its own over it: only the glow when you
  can use it and a brass marker that travels the painted rim as you steer (Ship.HELM_PAINTED).
- The Second Wind's painting already has a bench and anvil. The game no longer draws its bench over them; the
  forge's glow and sparks sit on the painted anvil (Ship.BENCH_PAINTED).
- Fittings drawn onto a painting (gauge, burner wheel, forge valve, lever, gramophone, signal lamp) are drawn at
  the painting's scale (Ship.PROP_SCALE, 0.78 on the small ships) with a contact shadow on the planks.
- The gramophone moved off the rail on both.
Still wrong: crates are one size on every ship and look big on the small ones; fittings are lit flat, not by the
painting's light; the painted wheel doesn't turn; the Pneuma Horizon hasn't had the same pass; bed plates, the
shipwright's board and the lever are code-drawn.

## Painted fittings (2026-12-09, after 0.0.3)

Five pieces that were drawn in code are now painted (Gemini, cut with `tools/cut_prop.py`, sources in
`art/props/fittings/`): the scoop's changeover lever stand, the shipwright's board, the boiler bed plate, the
lightning rod and the storm battery.
- The rod and battery show on the ship once fitted (Ship.ROD_AT, Ship.BATTERY_AT in each mark). A strike runs to
  the rod's tip. The battery's jars glow as a strike builds.
- Second Wind: the lever moved clear of the bottles crate. Pneuma Horizon: the bridge crate moved off the burner
  control.
- `--demo=kit` takes close pictures of these on all three ships.
Seen while doing it, not fixed: you can walk straight off the Second Wind's stern past the wheelhouse.

## After 0.0.3: crates, first-dive oxygen, the rebuild moment (2026-12-09)

- Crates are drawn and collide at each ship's scale (Crate.SCALE, 0.82 on the small ships).
- The first dive teaches oxygen: a line when you first sink into the storm on tank air, and a step to top up from a
  pale pocket before climbing if the tank is under 70%. Every tip now says "pull the lever by the tank".
- Building a ship shows her name across the sky for six seconds with a line naming the hull she's built round,
  sparks along her whole deck and a run of hammer knocks. The stores list and the long description wait until
  the name has gone.

## Sharper small ships, plain growth words, a gameplay video (2026-12-09)

- Steve: the painted ships look a little fuzzy. Cause: the two small ships' paintings had about 1.4 painted pixels
  to each game unit where the Pneuma Horizon has 2, so the game stretched them unevenly. Both were redrawn by Gemini
  at 2K from the same picture (`tools/upres.py`), lined up with the old one by search (`tools/align_sharp.py`), and
  now have 2 pixels to the unit. Sources and overlays are in `art/marks/sharp/`.
- Steve: don't add reverence to wreck names. Growth text says "you salvaged enough of that wreck to turn your ship
  into something new" and "a bigger ship", with no wreck names.
- `--demo=film` with `--write-movie` records the robot's whole voyage. `clips/voyage-after-0.0.3.mp4`.
- Seen in the video: the "new beacon" message comes up under the new ship's name; it should wait like the others.

## HUD: the ship's bars up top, your breath below (2026-12-09, Steve: "All three")

Steve asked what the two bottom-left dials were for and how a player would tell them from the top bars. They couldn't:
two things were labelled "O2". Now:
- Top left is the ship: heat, oxygen tank (small ships), and a new Hull bar that drops as parts break.
- Bottom left is you: one dial labelled "Breath", shown only on the mask or helmet or once it's dropping. Hidden
  while you're breathing tank or cabin air and it's full.
- The hull dial is gone. Labels beside the depth tube keep clear of the bars and the goal line.
Also this evening: no crane hook drawn beside ships with no crane; the sonar set's horn swings; the video robot
starts without the sonar set, as a player does.
