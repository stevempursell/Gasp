# Game Design review: GASP's new direction

2026-11-30. This is advice, not approval to build. **Fact** means it's in the records, code or images. **Steve**
means Steve's decision or comment. The rest is this review's idea or judgement. All proposed game numbers are
**guesses**, and nothing proposed here has been played.

# Part 1: independent review

**Main recommendation:** **building and salvage decide where the weight is, and pipes decide where the lift is.** Too
much weight makes the home ride lower. If weight and lift don't line up, it leans. Make both easy to see, quick and
recoverable, then test them in a small grey-box build before making the wider game.

## 1. Understanding

**Steve:** the vessel is home, workshop, survival system, transport and progress. Pipes, weight and imbalance are
core, but their detail isn't decided. Game Design's job changes from explaining a simulation to making choices
about a home: "I want that boiler, so what will I change to make room for it?"

**Why wasn't the old play fun? Facts from Steve's F17 play:** pipe placement was great. The goal seemed to be "move
up and down", there was no sense of motion, weight wasn't clear, and neither switches nor pipes explained themselves.
Steve hasn't played the fixes in F18 and F19, and Steve's verdict doesn't say which problem mattered most. The
records suggest four causes:

1. **Balance had no clear goal.**
2. **Results were slow or hard to see.** The rig took about 2 minutes to settle. A tonne 15 m off centre leaned it
   only about 2°.
3. **The reward caused the punishment.** Securing 450 kg sank the starter rig about 1.4 km in an hour. Autopilot
   helped, but took over much of the balancing.
4. **Pipes had no clear story.** Each connected network was one mixed volume, so a run had no start or end.

A side view helps players see. It doesn't fix goals, pace or choices.

## 2. Reuse

| Old idea | Advice and reason |
|---|---|
| Snapping pipes, valves, reasons for refused placements | **Keep the idea and retest.** Steve liked placement in first person. Old pieces turned only on a flat deck, with no vertical runs, so this may not carry over. |
| Weight with a position, full refunds | **Keep, simplify** to left and right. |
| Lift, reactor, burner, altitude hold | **Change** to one heat source, visible gas bags and a home that's steady by default. |
| Pressure, temperature, mixing, condensing | **Delay and question.** They hide causes before the basic choices have been tested. |
| Grapple and salvage | **Keep as central,** with a preview before players commit. |
| Ballast | **Change** to useful water that players can move or drain, not dead weight. |
| Skiff, engine, sideways travel | **Delay.** Retest them after the first version. Methane and oxygen fuel also need rethinking. |
| Suit oxygen, temperature and water | **Change** to trip air first. Question the rest. |
| Cloud layers | **Keep** as places with different dangers and rewards, not gas calculations. |
| Game over at crush depth, stories with nobody talking | **Question.** Losing the home hurts the main fantasy, and visitors could make it warmer. |

## 3. Changes

### The core loop

- **Moment to moment:** spot a need, preview a change, then build, connect, haul or repair. See the result within
  seconds, then adjust it.
- **Each trip:** choose a goal, make room, leave with limited air, choose salvage and return. At the winch, fit the
  find aboard and make it part of the home.
- **Over the whole game:** new rooms and tools open new heights and places, whose finds change the home again.

Survival gives trips a purpose and limit. Exploration brings useful, heavy finds. Building turns them into
progression, and progression adds places and choices. Better parts mustn't remove the choice of where things go.

### Pipes, weight and imbalance

**Three rules:**

1. **Lift minus weight sets height.** Each whole unit of weight, or **load**, changes it by one mark. Above zero is
   calm, zero is the edge, and below zero is rough. It settles in 3–5 seconds.
2. **Lean shows the gap between the centres of weight and lift.** Divide the home into equal-width **bays**. Under
   half a bay is level, half to under one is leaning, and one or more is straining. Cap the screen tilt at about 8°.
3. **Pipes carry one named thing from a source to a user.** A heater provides whole **flows** of warm gas. A gas bag
   needs one to stay full, and a second adds lift. Machines share the supply, and valves choose who gets it. Pipes
   cost materials but don't add weight, so attractive routes don't upset the balance.

**Players see** flow direction shown by pattern and symbol as well as colour, sagging bags, hanging lamps, height
marks and passing clouds. A hold-to-view mode brings pipes forward and shows the weight and lift centres. Building
and winching preview the new height and lean. Valves say who gains or loses a flow. Players don't need to do sums.

**Players decide** whether to keep, strip, leave or move weight; where bags go; which users get flow; and how much
lean to accept. Only rooms, bulk tanks, big machines and heavy salvage add weight.

**Consequences:** leaning slows the winch. Straining stops the winch and later travel, and loose cargo slides once to
the nearest wall. Secured belongings stay put. Rough air wears outer patches; leaning alone causes no damage.

**Recovery:** a fixed emergency bag stops the home at height −3, even after losing other lift. Nothing more can come
aboard there, but finds can stay tied outside. Players can always move loose cargo, close valves, leave finds or
slowly refill one main bag by hand. Balance changes only after an action or clear event.

#### Worked situations

In A and B, the five-bay starter home (−2 to +2) weighs **10**, centred on 0. Bags at −1 and +1 each lift **6**.
That gives height +2, level. The 10 includes 2 water at −1 and 2 scrap at +2.

**A. The boiler worth keeping.** A useful boiler weighing 4 waits at the winch in bay +2. Keeping it there makes
height −2 and a 0.57 gap, so the home leans. Choices include:

| Choice | Height and gap | Cost |
|---|---|---|
| Move it to bay +1 | −2, 0.29: level | Workshop space; still too heavy |
| Leave the right-hand scrap | 0, 0.33: level | Repair metal |
| Drain the left-hand water | 0, 0.83: leaning more | Water; total weight is fixed, but lean gets worse |
| Strip it to 2 loads of parts | 0, 0.33: level | The working boiler |
| Move the workshop's flow to the right bag (+2 lift) | 0, 0.43: level | Workshop stops |

The last choice uses **pipes** to make room for **salvage**. The water shows that weight and lean are different
problems.

**B. A pipe bursts on the way home.** This starts from the original starter home with a 2-load find at +2: height 0,
gap 0.33, level. In a later storm, the right bag's supply pipe splits, and gas leaks from the bag. At 2 lift, the
emergency bag holds the home at −3, and the gap is 0.83. At 1 lift, the gap is 1.05 and the home strains. At 2 lift,
the player can:

- **close the valve beside the bag:** keep the find and stay inside, but remain low and leaning until repaired;
- **cut the find loose:** reach −2 with a 0.50 gap, still leaning. Lose the find, and the leak continues;
- **go outside and patch it:** stop the leak and keep the find, but use trip air. If the bag reaches 1 lift first,
  the home strains.

**C. A greenhouse at one end.** A later seven-bay home (−3 to +3) has 20 weight and 24 lift, both centred on 0. A
5-load greenhouse at −3 makes height −1 and a 0.60 gap. A new bag weighs 1, lifts 6 and needs one flow:

- **above the greenhouse:** +4, gap 0.09. Long pipe, exposed bag;
- **in the middle:** +4, gap 0.58. Short, protected pipe, but it still leans;
- **instead, move a 3-load store from 0 to +2:** −1, gap 0.36. No flow used, but it's low and the layout changes.

Pipes make unusual homes possible. The game never calls a layout wrong.

#### Level of detail

| Level | Benefit and risk |
|---|---|
| **1. Light:** pipes only switch things on; weight sets height and lean. | Easiest, but pipes may feel like wires and not affect balance. |
| **2. Connected (recommended):** whole loads and flows, placed gas bags, one contents type per pipe, three lean states. | Connects all three and can be previewed, but needs several good answers. |
| **3. Detailed:** pressure, mixing, fluid weight and constantly changing lift. | May reward experts, but hidden causes and constant adjustment could bring back the old problem. |

Teach Level 2 one part at a time: warm gas first, then water and breathable air only if they add choices. If weight
works but the pipes don't, simplify the pipes instead of adding detail.

- **A chore:** constant balancing, counting small items, frequent random leaks, hunting for breaks, or rebuilding
  pipes to move a room.
- **Punishes creativity:** forced symmetry, extra balance penalties for long pipes, decorations with weight, damage
  from leaning alone, or one best layout.
- **The old problem again:** slow or hidden effects, runaway sinking, realistic numbers instead of useful
  information, or autopilot making the choices.

### The first 30 minutes

A mast safely holds the home. The timings are guesses.

1. **0–3, look around:** walk through a warm, lived-in home. Its right bag sags, and it leans. Feel curious.
2. **3–6, first pipe:** add one missing piece between the heater and bag. Gas moves, the bag fills, and the home
   rises and levels. **One lesson: pipes carry lift.** There are no valves, weight choices or other contents. Feel capable.
3. **6–10, settle in:** fix a light, place a weightless belonging and prepare an air line.
4. **10–16, explore:** follow a safety line to a nearby wreck with limited air, and choose small finds. Home's light
   and sound guide players back. Running out of air pulls them home. Feel nervous, then relieved.
5. **16–20, first weight choice:** preview a heavy find. Keep, strip or move something, with time to think.
6. **20–26, put it to use:** install the find. Its machine and the bag compete for a flow, introducing the first
   valve. This **brings all three mechanics together**, and players can undo it.
7. **26–30, enjoy it:** see a changed room and a distant wreck, then decorate or plan a trip. Feel proud.

Lean matters from minute 3, total weight around 18 and pipe choices around 22. There are no emergencies.

### Failure, recovery and cosiness

After a **failed trip**, players return home with their tools and small finds. Heavy salvage stays at a marked spot.
**Damage at home** can turn off exposed machines, but never destroys decorations or the core home. Visible repairs
become part of its history. Losing the whole home could be an optional mode later.

Warm light, belongings that stay put, safe time and visible upgrades make home cosy. Trips feel dangerous through
limited air, distance, weather and choosing how much to carry. Forecast storms can reach home, but no new problems
start there during early trips.

## 4. Risks

1. **One obvious answer:** matching bags at each end might solve everything. Limited flows and off-centre finds need
   to create different good answers.
2. **Balance may still be paperwork:** clear displays won't help unless it leads to a find, room or trip people want.
3. **The picture may be hard to read:** rooms and weather can hide pipes. Side-view placement might not feel as good
   as it did to Steve in first person.
4. **Too many games at once:** flight, outings, crew, survival meters or combat could bury the loop. Combat isn't
   requested, so leave it out of the test.
5. **Cosiness and danger may clash:** too much damage discourages homemaking, but too little makes balance pointless.

### Questions for Steve

These are recommendations, not decisions.

| Question | What's known | Recommendation and why |
|---|---|---|
| When can the home travel? | **Steve:** 27 November said travel is earned later. The new direction calls it transport but doesn't say when. | **Start tied up, earn early drifts between stops, then free steering later.** It becomes transport early, and steering stays a reward. Check that drifting fits Steve's rule. |
| Player or crew? | **Steve:** "crew or player". One person in the images doesn't settle it. | **One character, with no crew to manage at first.** A crew adds another main system. Multiplayer isn't mentioned, so ask separately. |
| How do players leave? | **Steve:** players leave the vessel. The skiff was an idea from 27 November. | **Use a safety line first, then the skiff.** It tests trips without another flying system. |
| Is there air outside? | Only image 2 has a dome, oxygen and seal readouts. Neither image clearly shows a breathing mask. | **No dome at first.** Rooms have air, a line supplies the deck, and trips use carried air. Leaving matters and the sky stays open. A dome could be an upgrade. |
| What holds it up? | Both show sails, but no clear source of lift. | **Use original, visible gas bags.** Their loss and recovery are easy to see. |
| How harsh is losing? | The old rig was lost at crush depth. The new rule isn't set. | **Make home damage recoverable.** Losing everything can be optional later. |

The rest of the two images is the same, and they leave other questions open. The vessel looks like pixel art, while
Steve's text asks for an illustrated look. Use its light, shape and materials as a starting point, not a studio's
style. The four bars' meanings and the top-right panel are unclear. Image 2's healthy-looking 100% seal is red, which
could read as danger. The floating sphere, sails and curved horizon are unexplained too. Don't copy the ship,
name, character, layout or HUD.

## 5. Recommendations

### The smallest useful playtest

**This is a proposal, not approved.** Make one side-view, five-bay grey box with two bags, a heater, a workshop that
shares its flows, snapping pipes, one valve, water, scrap, a wreck beside the winch and a quick restart. Cloud marks show
movement. Leave out final art, crafting trees, crew, combat, travel and storms. Players:

1. fix the first pipe;
2. in situation A, bring the boiler or its parts aboard and finish level at height 0 or higher;
3. reset and solve A with the boiler and winch at the other end;
4. build freely, bring in another find, or stop.

Invite **eight people who haven't worked on GASP:** at least four building or crafting players and two using a
gamepad. Allow 20–25 minutes without hints, then 10 minutes of questions. Steve plays too, but is counted separately.
Use one build per round, and record choices, times, mistakes and explanations.

This tests whether people understand cause and effect, enjoy placing pipes, find more than one good answer and want
to keep going. Set these results in advance:

| Check (8 players) | Continue | Stop this version |
|---|---|---|
| Explain, without help, the valve and why the home was low or leaning | 6+ | 3 or fewer |
| Meet task 2's goal within 4 minutes, without hints | 6+ | 3 or fewer |
| Choose the most common first solution in task 2 | 5 or fewer, with at least one person changing a flow | 7+ |
| Say pipe placement was satisfying, not just usable | 5+ | 2 or fewer |
| Say balance was mainly a chore | 2 or fewer | 5+ |
| Choose to build or fetch more when free to stop | 5+ | 2 or fewer |

**Continue** only if every check passes. Steve still decides what's next. **Stop** if any check reaches its stop
result. Anything else means **change** the weakest part and try **eight new people**. If that second round doesn't
pass, stop this version. Stopping means returning to Steve with a different design, not dropping the core mechanics.
Eight people can reveal patterns, but can't prove wider appeal, the survival loop or cosiness.

**Best path:** approve the rules and test separately. If the test passes, propose one short trip, one room choice and
one planned storm. Then test drifting, water, the skiff and useful-water ballast trips one at a time.

**Next best:** test Level 1 if Level 2 costs too much. It's cheaper, but doesn't show whether pipes earn their core
role.

## 6. Dependencies

| Area | What Game Design needs |
|---|---|
| **Steve** | Choose a detail level, approve the test and its limits, and give a travel direction before planning the wider loop. |
| **Engineering** | Check vertical snapping, flow changes, previews, undo and controls while the home leans. Check saving before longer play. |
| **UI/UX** | Make causes, valves and failed placements clear on mouse and gamepad, and on Steam Deck if it stays a target. |
| **Art** | Test readable pipes, full and empty bags, and a leaning home. Offer original styles and the cost of each room. |
| **QA and Production** | Find new players, keep rounds separate, record results and allow time for a second round. |

**Suggested order (all times are guesses):**

1. **Agree limits (1–2 days):** Steve reviews the assessments and chooses the level and test.
2. **Plan on paper (2–3 days, after 1):** Design and UI/UX define the actions and previews. Engineering and Art
   check them.
3. **Build the grey box (1–2 weeks, after 2 and Steve's build approval):** Engineering builds it, UI/UX checks the
   controls, and QA tests restart and recovery.
4. **Test it (3–5 days, after 3):** QA runs it, Design reports, and Steve chooses continue, change or stop. Allow
   another week to change and retest.
5. **Plan the wider test (after 4 passes and Steve approves more work):** Engineering checks saving, and Art makes a
   sample room.

## What wasn't checked

There was no web research, game run, code test or outside playtest, and no claims about other games. Both full images,
the brief, the backlog and selected pipe, fluid, weight and balance headers were read, but not the full code. Godot,
performance and art costs weren't checked. The example sums were checked, but not how they feel. PM opinions in the
backlog weren't treated as Steve's decisions. Before Part 1 was committed, its author didn't read the PM's
assessment, the earlier pivot brief or the Engineering review, or open the shared notes folder.

# Comparison with the PM's assessment

Written after Part 1 was committed as `a017aeb`. Part 1 hasn't changed. Most of the PM's assessment came before Steve
made pipes, weight and imbalance core. Steve's answers already say its advice on balance, lift, swaying artwork and
testing needs another look.

## What we agree on

Finds should improve home, one-contents pipes should show cause and effect, and the old simulation shouldn't return.
We agree on limited trip air, one player, a safety line before a skiff, recoverable failures and tests with new
players. We each suggested visible lift bags or cells independently.

## Where we disagree

- **Heart of the game:** the PM chose the breathable bubble. I'd use pipe-fed lift against weight, because it links
  the three core mechanics. Safe rooms and carried air don't need a dome. Steve hasn't decided on the bubble.
- **Systems and first lesson:** the PM starts with seal, power and lift, then a leak and an engine. I'd use warm gas
  and one shared flow supply, with one pipe that levels the home.
- **Travel:** the PM starts with slow travel. I'd earn drifting. The PM's two early destinations answer Steve's "go
  from A to B" concern sooner, which is a real cost of my plan.
- **Testing:** in the PM's plan, new players wouldn't try the main choices until after a first playable version of up
  to six weeks. I'd test balance first, so room and art plans don't rely on an untested mechanic.
- **Losing:** the PM takes the whole trip's haul. I'd keep small finds and leave heavy ones to recover. Test both.

If **only the artwork sways**, players can't see real imbalance. Engineering should check tilting the rooms, pipes
and character together on screen, while keeping walking collisions still.

## What each review missed

**The PM's review** didn't explain how salvage became a punishment, or mention the missing vertical pipe runs or
image 2's red 100% seal. It also lacked left-right choices and recovery from imbalance, mainly because of when it was
written.

**My review** missed:

- the Next Fest dates, the images' unknown source and licence, and a side-by-side painted and pixel art test;
- safe room removal, and longer walks and repairs in larger homes;
- options to reduce tilt, shake and lightning flashes;
- one shared guide to room sizes, pipe points and cameras.

I haven't checked the PM's Godot or Next Fest claims, code counts, backup or past-session search.

## What I'd change now

My main recommendation and Level 2 stay the same. I'd change five things:

1. Add reduced tilt to the balance test, with markers and a level gauge that show the same information.
2. Give the **later loop test** two visible destinations and one short drift. Leave both out of the first test. Steve
   decides whether drifting counts as earned travel.
3. Measure an unprompted second trip in that later test. My "build or fetch more" check can't show whether people
   want to explore again.
4. Add safe room removal and the time spent walking and repairing to that later test.
5. Compare painted and pixel art, and check that pipes, bags and lean are readable in both. If Steve approves,
   sketches can start alongside the grey box. Finished art should wait for its results.

Don't let Next Fest shorten the test or lower its pass marks. Before work starts, the PM should combine Steve's
choices into one plan, so teams don't follow two different first tests.
