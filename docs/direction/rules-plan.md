# Rules and pass marks for the first tests

> **On the shelf (Steve, 2026-11-30).** We're building [a small playable ship](playable.md) to find out if it's fun. Don't
> use this page to build or judge it. It's kept as a record.

**This page is for building and testing. To understand the game, read [How it plays](how-it-plays.md).** Keep the
numbers here out of the game's text and out of messages to Steve, unless Steve needs one to decide something.

By the PM, 2026-11-30. **Steve has approved this version,** including the PM details and Steve's
[eight decisions](2026-11-30-test1-decisions.md) after Dev A's first check. It turns [Steve's heat loop and real lean](2026-11-30-heat-and-lean.md)
into rules we can test, using the [Game Design](review-game-design.md) and [Engineering](review-engineering.md)
reviews.

**On hold (Dev A's second check, `82b3e69`): don't build test 1 yet.** On the longest allowed ships, a crate can keep
sliding past the time limit. Steve also needs to decide about gaps in pipes, undo and racks, and approve a small
correction to example A. See the second check in `prototypes/godot-rules-test/PLAN-CHECK.md`, on the unmerged branch
`claude/godot-rules-test-0e6484`. **Only test 1 was approved.** If either the Dev or the PM finds a problem that changes the rules, pass marks or size of the test, they stop
and ask Steve. **Test 2 needs a separate yes.** Nothing here has been built or played. **Every number is a starting guess that
testing can change.** Section 5 says which results were worked out on paper.

> **What changed:** Steve's eight decisions are now in the rules, examples and pass marks. **"(PM detail)" marks the
> small details the PM added so the rules can be tested.** Steve has approved them too.

**Decide these before test 2. They don't hold up test 1:**
- **Extra bags and scoops:** with one scoop, each extra bag makes the home settle lower, unless weight or the store
  limits it. It settles at +1.33 with one bag, 0 with two, −0.8 with three and −1.33 with four. Should new bags need
  another scoop, or should they cool differently? Players need to see how adding one will change their home.
- **Crates passing through things:** in test 1, crates can overlap machines, tied-down items and other crates. That
  would look wrong in test 2.
- **A shortcut for diving:** removing a bag moves its heat to the store straight away, faster than a dive. Check that
  players don't keep removing and rebuilding bags to get around the limit.

---

## 1. The idea

> **Go low to gather heat. Use it to rise. Share what's left between staying up and getting things done.**

| | Low down | High up |
|---|---|---|
| **Outside air** | Hot, so there's lots of heat to scoop up | Cold, so there's less heat to gather and bags cool faster |
| **Sun (later)** | Little or no solar power | More solar power, which can run a boiler to make heat |
| **What it's for** | Filling up, and reaching deeper finds | Reaching higher wrecks, trading (details still open), and later making heat from sunlight |

**Three questions keep the game interesting:**
1. **Pipes:** who gets the heat when there isn't enough?
2. **Weight:** is this find worth losing height and how far we can rise?
3. **Balance:** where should it go, and is everything tied down?

**Heat is the home's energy source.** The same heat lifts the home and runs the workshop. Later, it can run tools and
engines too. Using it for one thing leaves less for the others.

**Running out of heat isn't the end.** The home sinks into hotter air, where a built-in scoop gathers heat for free.
That lets it rise again, as long as the bags can lift its weight and the pipes still reach them. The worst outcome is
being stuck low down until something changes, such as removing weight or fixing a pipe. **Running out of heat never
destroys the home.**

**Keeping it fun and not a chore:**
- The home settles by itself. Players change it when they want something, not to stop it from falling.
- Show players what a choice will do before they make it, in plain words. They never have to do the sums.
- Pressure, temperature numbers and mixed gases aren't part of the rules.

The heat rules are simplified. For example, heat gives the same lift at every height. **The science is there for
flavour, so choose what's clear and fun if the two clash.**

---

## 2. Rules

### Heat and height
1. **One unit of heat in a gas bag gives one unit of lift.** A bag holds 6. Heat in the store tank gives **no lift**.
2. **Height = lift − weight,** from **+6** at the top to **−5** at the bottom. The home moves smoothly towards its new
   height, usually within a few seconds. **Full bags set the highest it can go. Weight lowers that limit.**
3. **Bags cool slowly, and faster high up.** The store doesn't lose heat.
4. **Scoops gather heat for free, and gather more low down.** One scoop is built into the home and can't be removed or
   broken. It fills the store.
5. **At −5, thick air holds the home up.** It only adds enough lift to stop the home at −5, acting at the middle of the
   home's current width. It counts as soon as the home's final height would be −5 or lower. This can reduce the lean,
   and replaces the emergency bag. **The starter home's weight of 10 can't be removed,** so there's always at least 5
   lift for the balance sums.
6. **Dive moves heat from the bags to the store** without losing any, so the home sinks. Players choose how much to
   move, and the store must have room for it.
   - **Pipes matter:** a dive only takes heat from bags connected to the store by pipes with open valves. Each of those
     bags loses the same percentage of its heat. Cut-off bags keep theirs, which can make the home lean.
   - **Rise:** after a dive, the bags don't refill until the player presses **Rise**. Then they only refill through
     connected pipes and open valves. Until then, machines still get heat, but cut-off machines don't. Reconnecting a
     bag doesn't refill it before Rise.
   - **Speed:** pipes and dives share the limit of 30 heat a minute. Machines get their heat first.
   - **If connections change during a dive (PM detail):** it takes heat from whichever bags are still connected. If
     none are, it stops taking heat and says why. The bags still wait for Rise. Reconnecting them doesn't restart the
     dive, but players can press Dive again. **Rise** also cancels any heat still waiting to move.
   - **A second dive (PM detail):** if players press Dive again before Rise, it adds to the amount still to be moved,
     up to the space left in the store. If the store fills while a dive is moving heat, the dive stops, and any heat
     still in the bags stays there.
7. **If the home's weight is more than 5 above its full lift, it's overloaded.** It stays at −5 until players remove
   weight or add lift. The winch warns them and won't bring anything aboard that would overload the home. Building
   gives the same warning and won't allow it either. Finds can stay tied up outside. An overloaded home can still
   make changes that reduce the overload, even if one change doesn't fix it completely.
8. **Removing a bag moves its heat into the store straight away.** This doesn't count towards the 30-a-minute limit.
   **Any heat that won't fit is lost for good, but only after a warning.** Removing a bag isn't allowed if it would
   overload the home or make an overload worse, and the game says why. In test 1, players can't remove the store.
   - **The warning (PM detail)** shows exactly how much heat would be lost, along with the new height and lean. Heat
     doesn't move while the warning is open, so the amount can't change. Cancelling changes nothing. **If no heat would
     be lost, there's no heat-loss warning,** but the usual preview still shows the new height and lean.
9. **Undo covers building, removing, pipes, valves and securing things.** It doesn't turn back time. It can't bring
   back used or lost heat or cargo that went overboard, and it can't reverse a dive. If undo brings back a bag, it's
   empty. Undoing a new bag removes it, so rule 8 applies, **including the warning.** If an undo isn't possible now,
   nothing changes and players can try again later.
   - **If players cancel the warning during an undo (PM detail),** nothing changes and the undo stays available.

### Pipes
1. **Heat flows from the store along heat pipes.** An empty pipe has no weight, and neither does the heat in it.
   Connecting a pipe never moves everything to its new place instantly.
2. **Anything along a pipe takes what it needs first,** then passes on the rest.
3. **A split shares heat evenly.** If one branch can't use its full share, the others get the rest.
4. **A valve turns a branch on or off.** To give something more heat, players change the valves or the pipe layout.
   **There are no sliders or percentages in the first test.**
5. **Machines slow down when they're short of heat.** They don't break.
6. **In test 1, heat flows outwards from one store,** and each part gets heat from one direction. Two pipes from the
   store count as a split. Players can't make loops, join branches back together or add a second store, and the game
   says why. Test 1 only uses the built-in scoop.
7. **Show the flow with moving patterns and symbols, not just colour.** When heat is short, show who's going without
   and why. Before players change something, show the new height, lean and machine speeds.

**First test:** heat is the only thing pipes carry. **Later:** solar power, a boiler that turns power into heat, and an
engine for moving. Each gets its own test. We still need to decide whether solar makes heat directly
or needs its own power system. If it makes power, that power needs its own lines, not heat pipes.

### Weight and lean
1. **Weight counts where it really is.** Rooms, big machines, tanks, salvage and crates have weight. Pipes, small items
   and decorations don't. If the player carries a crate, it counts where they're standing. The player doesn't add
   weight in the first test.
2. **The lean depends on how far apart the centres of weight and lift are,** measured in **bays** (equal-width sections
   of the home). One bay apart makes a 10° lean. **The limit is 14°.** The angle changes by up to 2° a second, so
   players have time to react. This needs its own test before we use it for much bigger homes.

| State | Lean | What happens |
|---|---|---|
| **Level** | Under 5° | Everything works normally |
| **Leaning** | 5° to under 10° | Walking uphill is slower, and the winch is slower. Loose things slide after a warning |
| **Straining** | 10° or more | Walking uphill is much slower. The winch stops. Loose things slide sooner and faster |

3. **The ship really leans.** Rooms, floors, ladders, pipes, objects and people all lean together, and what players see
   matches what they can stand on. **The player never slides or falls off just because the ship leans.** Walking off
   an open edge uses the safety line.
4. **Leaning never damages the home.** Losing loose cargo is the risk.

### Loose things
1. **Crates, loose tools and unsecured finds can slide. Furniture, decorations and personal belongings can't.**
2. **Securing something takes one button press.** Anything on a storage rack is secured automatically. The whole-home
   view highlights everything that's loose.
3. **Warn players before anything moves.** Things creak and tremble for 3 seconds when leaning, or 1 second when
   straining. Then they slide downhill, at 0.5 bays a second when leaning or 1 when straining.
   - **Warnings:** dropping below 5° cancels a warning. If the lean reaches 10°, time already spent trembling counts,
     so something slides once it has trembled for 1 second in total.
   - **Stopping:** things stop when the lean drops below 3°. That gap below 5° stops them from starting and stopping
     over and over. Otherwise, walls, railings and racks stop them. If one is in the way, they stop at the centre of
     the last free bay. A rack fills its whole bay, but doesn't secure something that slides up to it. After stopping,
     something needs a full warning before it can slide again.
   - **Overlapping (test 1 only):** crates can share a spot. Machines and tied-down items don't block them.
4. **Their weight moves with them.** That can make the lean worse and set other things sliding. Loose things only
   slide downhill, they stop at something solid, and the lean never goes past 14°. These rules should stop it from
   running out of control, **but the rules test must prove it.**
5. **Anything that slides off an open edge goes overboard,** half a bay past the centre of the last bay. Railings stop it. The home gets lighter, and the lean
   updates. Building and winch previews say which loose things would slide, and which could go overboard.
6. **Ordinary cargo can be lost for good, including valuables (decided by Steve).** If something is needed to make
   progress, it can always be recovered. The PM suggests collecting it later from a marked spot. **Nothing
   players need should ever be lost for good.** Safety nets could be an upgrade later.

---

## 3. Starting numbers

| Thing | Starting number |
|---|---|
| Starter home | 5 bays, numbered −2 to +2. It weighs 10, balanced at the middle. It has bags at −1 and +1, with a storage tank that holds 10 |
| Built-in scoop | Gathers 2 heat a minute at height 0. It gathers 0.5 more for each step lower, and 0.5 less for each step higher. It never goes below 0 |
| Each bag's cooling | Loses 1 heat a minute at height 0. It loses 0.25 more for each step higher, and 0.25 less for each step lower. It always loses at least 0.25, unless it's empty |
| Moving heat through the pipes | Up to 30 heat a minute in total, shared with dives. Machines get their heat first |
| Height | Changes by up to 1 a second |
| Loose things | Slide at 0.5 bays a second when leaning, or 1 when straining |
| Home length in test 1 | Up to 15 bays |
| Workshop | Uses up to 1 heat a minute |
| Engine (on paper only) | Uses up to 3 heat a minute |
| Solar boiler (on paper only) | Makes 0.5 heat a minute at height 0. It makes 0.5 more for each step higher, and 0.5 less for each step lower. It never goes below 0 |

Store heat as small whole units, not decimals. That helps stop rounding from creating or losing heat. Keep any
leftover part of a unit for the next update. Use fixed time steps so the rules don't depend on the game's frame rate.

---

## 4. Examples to play with

### A. Dive, gather, rise
At first, the bags hold 10 heat, the store is empty and the home is at height 0. Both bags are connected to the store
with open valves and an even split, and nothing else is running. The player **dives** with 3 heat, and the home drops to
**−3**. While the scoop fills the store, the bags don't refill, so the home keeps sinking slowly. When the player presses
**Rise**, full bags lift it to **+2**, where it can reach a higher wreck. It stays at +1.5 or above until the heat runs low.

| Store size | Time to fill it | Time at +1.5 or higher |
|---|---|---|
| 6 | 0.8 minutes | 0.7 minutes |
| **10 (start with this)** | **1.9 minutes** | **2.4 minutes** |
| 14 | 2.9 minutes | 4.2 minutes |

**A bigger store means longer trips.** That makes it an upgrade players can feel. The time up high starts when the
home reaches +1.5. It doesn't include any delay from the smooth movement. **The fill times count the 3 heat as already
in the store.** Moving it takes about 6 seconds, so start the fill timer when the dive stops moving heat. Dev A checks
the timing with the new dive rule before building.

**If the right bag is cut off:** each bag starts with 5 heat, and the home weighs 10, balanced at the middle. Only the
left bag loses heat during a dive. These results are from straight after the dive, before the bags cool:

| Dive | Left bag | Right bag | Height | Lean |
|---|---|---|---|---|
| 3 heat | 2 | 5 | −3 | 4.3° left: level |
| 4 heat | 1 | 5 | −4 | **6.7° left: leaning, so loose things could slide** |

### B. The same parts, joined differently
The home weighs 10, each bag starts with 5 heat, the store is empty, and all the valves are open. Each row shows
where things settle. **The bags need to start with the same amount of heat.** For example, if the left bag starts with
6 and the right with 2, an even split leaves the first three layouts leaning 3–5.7°. On paper, the
engine wants 3 heat a minute, and the workshop wants 1. The left bag is at −1, and the right one is at +1.

| Pipe layout | Engine: height and speed | Engine: lean | Workshop: height and speed | Workshop: lean |
|---|---|---|---|---|
| Machine first, then a split to both bags | −3.0, 100% | Level | −1.0, 100% | Level |
| Split between the machine and a branch to both bags | −1.3, 44% | Level | −1.0, 100% | Level |
| Three-way split between the machine and each bag | −0.8, 27% | Level | −0.8, 80% | Level |
| Left bag, then right bag, then machine | 0.0, 0% | 2° right | 0.0, 0% | 2° right |
| Machine, then left bag, then right bag | −3.0, 100% | **7.1° right: leaning** | −1.0, 100% | 3.3° right |

**Every layout gives something up.** In the last one, the left bag fills before the right, so there's less lift on
the right. **How the pipes connect affects height, lean and machine speed.** Simply making a pipe longer doesn't.

### C. The boiler and the loose crates
A tied-down boiler weighing 4 is in bay +2. The home weighs 14 in total, and the lift is even, so it leans **5.7°** to
the right. Some loose crates start in the middle. Their weight is already part of the 14. In the first result, a railing stops them
at the centre of bay +2. In the second, there's no railing. Both results are for crates that have stopped or gone
overboard. As crates weighing 3 pass an open edge, the target lean can briefly reach 11.1°.

| Loose crates | After sliding to +2 | If they go overboard instead |
|---|---|---|
| **Weight 2** | **8.6°:** leaning more | **6.7°:** still leaning. The home weighs less, but the cargo is gone |
| **Weight 3** | **10°:** straining, so the winch stops | **7.3°:** the winch works again, but slowly |

Players could put the crates on a rack first, move them left, share the lift differently or choose another bay for the
boiler. They could also add a railing. That would keep the crates aboard, but wouldn't stop the extra lean.

### D. Later: high or low?
These sums use the starting solar numbers. The home weighs 10, with two bags that start with the same amount of heat
and an empty store. The workshops take heat first, then an even split feeds the bags. **Test 1 only checks these with
sums. It doesn't include working solar parts.**

| Setup | Starts at | After 15 minutes |
|---|---|---|
| **2 boilers, 1 workshop** (1 heat a minute) | Between −1 and +2 | **Stays where it starts** |
| | Below −1 | Rises to −1 |
| **3 boilers, 1 workshop** (1 heat a minute) | −0.9 or higher | Rises to +2, or stays there |
| | Below −1 | Rises to −1. **Even a small rise from there would take it to +2** |
| **3 boilers, 2 workshops** (2 heat a minute) | **+1.1 or higher** | **Rises to +2, or stays there** |
| | **+0.9 or lower** | **Settles at −2** |

**The last setup gives players the climb into the sun.** They can gather enough heat low down to get above +1, then
solar helps them reach +2 and stay there. Below +1, the home drops to −2 and relies on the scoop. It could be a big
moment, and it fits Steve's idea that staying afloat gets easier once power is plentiful.

**The risk:** using more heat, or adding more weight, could make the home fall back down. As it falls, it gets less
solar power. The scoop should stop the fall, but players need a clear warning, the cause and a way to recover. **These
are sums only. Decide how solar should really work, and test it, before adding it.**

### E. Removing a bag
The home weighs 10, balanced at the middle. Each bag has 5 heat, and the store has 7 of 10. In this example, **the bag
weighs nothing,** to keep the sums simple. The player removes the right bag:
- **Heat:** 3 goes into the store, and **2 is lost after a warning.** Before, there was 17 heat. After, there's 15 left
  and 2 lost, so it still adds up to 17.
- **Height and lean:** one full bag can lift a weight of up to 11, so the home isn't overloaded. The home heads for
  **−5**. The only lift is now on the left, so once the lean settles, it's **10° right: straining, and the winch
  stops.** This is before the remaining bag cools. **The warning shows all of this before players choose.**

---

## 5. What the paper checks show

The PM ran the numbers outside the game, updating once a second. Running example A, example B and the recovery
from empty again, with updates 20 times as often, gave the same results. Example D was checked again for 2 hours, with whole heat units and 20 updates a
second, and the totals matched after every update. **Examples A, B and D were tested over time. The cut-off dive,
example C and example E only cover before and after. None of this tests how it feels, or checks the Godot version.** The checks
changed height instantly, so they didn't test the smooth movement. They didn't test the slow change in lean, or the
sliding itself, either.

- **It recovers:** starting with nothing in the bags or store, with a weight of 10 and nothing else running, the home
  is at **−2.5 after 2 minutes**, **−0.1 after 5** and **0 after 10**. This also needs a clear pipe to the bags.
- **Using heat costs height:** with the machine connected first, it settles at **0** with nothing running, **−1** with
  the workshop and **−3** with the engine. Using both at once needs 4 heat a minute. Starting at 0, with an empty store
  and 5 heat in each bag, the machines run short **while the home sinks** to **−5**. Once there, there's just enough
  heat for the machines (4) and cooling (0.5).
- **Weight sets the limit:** with full bags (12 lift), the home can reach **+2** at weight 10, **−2** at 14 and **−5**
  at 17. At 18, it's overloaded and can't rise.
- **The heavier home still refills:** at weight 14, its bags and store filled up, even with the workshop running first.
  **A heavier home is limited more by lift than by heat, so a full store can't lift it any higher.** Test whether
  players understand that.
- **Watch out:** low down, heat may be so easy to get that **staying low becomes the best choice.** High wrecks, light,
  views and weather need to make rising worthwhile. The first test only has a high wreck, so check that people want
  to rise for it.

---

## 6. Test 1: do the rules work?

**This is a small, throwaway Godot test with no art.** It covers pipes, valves, heat, weight, height, lean and simple
sliding along a line. It leaves out saving, damage, solar, the engine and travel. Use Godot 4.7.2, typed GDScript and
plain data, as Engineering suggests. Put it in its own folder on its own branch, and **don't merge it.**

**Everything must pass:**

| Check | Pass mark |
|---|---|
| **Nothing is lost** | 10,000 random building, removing, undo, valve, pipe, securing, dive and rise changes. Heat always adds up exactly: **heat now = starting heat + gathered − used − cooled − lost when removing bags**. Heat is only lost that way if it won't fit in the store, after a warning, and the amount shown must match the amount lost. **If players don't confirm, nothing changes.** No items are lost by mistake, copied or counted twice. Things that go overboard stay on record. Changes that aren't allowed change nothing |
| **No sudden jumps** | Connecting a pipe alone moves no heat straight away. Pipes and dives together can't go over the flow limit. **Removing a bag is the only exception,** because its heat moves straight away. Bags don't refill between Dive and Rise, and a dive never takes heat from a cut-off bag. The order things were built doesn't change the result. Height and lean stay within their speed limits |
| **Matches this page** | Heights are within 0.1, lean within 0.2° and machine speeds within 2 percentage points. Example A's times are within 10 seconds, with the fill timer starting when the dive stops moving heat. Heat lost in example E matches exactly. **When comparing results with this page, change height instantly.** Use smooth height changes for the other checks. Test the engine and solar examples using numbers only, not working parts. Use the same starting points and timing. For example D, use at least these starts: 0, +1 and +2 for two boilers and one workshop, plus −3; −3, −0.9, 0 and +2 for three boilers and one workshop; and −5, 0, +0.9, +1.1 and +2 for three boilers and two workshops. Don't start right on a point where the result could go either way (−1 for three boilers and one workshop, or +1 for three boilers and two workshops), because tiny rounding differences could change the result |
| **Recovers** | From empty, a home with **two bags, the built-in scoop and a weight from 10 to under 13** gets back above −1 within 5 minutes. The bags are connected by an even split with open valves, the bags and store start empty, and nothing else is running. Test weights 10, 12 and 12.9, plus random weights in that range. **This doesn't cover other homes,** but they still have to pass the other checks. An overloaded home stays at −5 and says how to fix it |
| **Sliding always stops** | 10,000 random homes **with up to 15 bays** and loose items, including mirrored, long, top-heavy and nearly empty ones. **Nearly empty** means the home weighs at least 10, with little or no heat or cargo. **Moving something straight up or down doesn't change the lean.** Lean never goes past 14°, and everything stops within 60 seconds of the last outside change, **while the heat in each bag stays the same.** Include homes made to change direction as often as possible. Also run checks with heat flowing, but without a 60-second limit. In those, things may start sliding again as the heat changes, so check the totals, the lean limit and that everything keeps following the sliding rules. Count weight once while things move, including when they go overboard |
| **Frame rate doesn't matter** | The same actions give the same results at 20, 30, 40, 60 and 144 frames a second |
| **Mirrored homes match** | Swapping left and right gives the same height and the opposite lean |

**If any check fails,** stop and tell Steve what failed and what to change. Don't hide a failure by changing the
number it's checked against. If a rule or number here is wrong, ask Steve to approve a new one before testing it again.

---

## 7. Test 2: is it clear and fun?

**This is a simple, playable five-bay home made of plain shapes.** It needs Steve's approval after test 1, and the
decisions listed at the top of this page. **Crates passing through machines in test 1 doesn't mean they can in test 2.**
Include:
- walking, ladders, and placing pipes **both across and up and down**;
- valves, a store, two bags, the built-in scoop and a workshop;
- a winch, two wrecks (one high, one nearby), a boiler, and crates players can secure;
- railings, an open edge, the whole-home view, previews, undo and a quick restart.

Passing clouds and height markers should make it clear when the home moves. Leave out crafting lists, crew, fighting,
trips away from the home, storms, damage, solar, engines, travel and finished art.

### Build the real lean
**Test Engineering's option B first:** the game's code controls the angle of the whole home, including its floors,
ladders and collision. The game's own rules also move sliding crates. This should be easier to repeat and test than
letting the physics engine control the whole ship. If it's jerky, objects pass through each other, or walking feels
bad, ask Steve before trying full physics. **Don't quietly switch to floors that stay level.**

**Comfort:** add a setting that turns the camera with the home. The home looks level while the sky tilts, **so the
slopes and rules don't change.** Also add settings to reduce the camera's movement and shake. Show the lean with a
gauge and symbols too, not just the angle. Players can stop at any time.

**Before anyone else plays, check:**
- **What you see matches what you touch:** at every allowed angle and at 20, 30, 40, 60 and 144 frames a second, feet,
  floors, ladders, pipes, crates and edges line up within 1 pixel at 1280×800. Nobody gets stuck, and crates don't go
  through solid objects.
- **Controls:** every action works on both a gamepad and a keyboard and mouse. Walking, aiming, ladders and building
  all work while leaning.
- **Nobody gets trapped:** make 200 changes during play without trapping the player or losing anything by mistake.
- **Steve's Deck:** measure this plain version's frame rate and slowest frames, aiming for 40 fps at 1280×800. **This
  won't show how the finished art will run.**

### What players do
1. **Connect the first pipe,** and watch the home rise and level out.
2. **Reach the high wreck:** Dive, gather heat, then press Rise.
3. **Keep the workshop going:** it needs to run at 75% or more, with the home level and at −1.2 or higher, once heat
   flow has settled and the store is nearly empty. Start with the left bag, then the right bag, then the workshop, so
   the workshop gets no heat. In example B, **the other four layouts all work.** Check that at least two can be built
   with the parts players have. The −1.2 goal leaves room for rounding, because some layouts settle at exactly −1.
4. **Bring the boiler or its parts aboard:** loose crates start near an open edge. The aim is to finish level at −1 or
   higher. Set it up so at least one answer uses the pipes and one doesn't.
5. **Play freely:** build, bring in another find, or stop.

### Who plays, and what they need to show
Use **eight new people** who haven't worked on GASP. At least four should enjoy building or crafting games, and at
least two should use a gamepad. Allow 30 to 35 minutes to play without hints, then 10 minutes for questions. Steve
plays too, but is counted separately. Tell players beforehand that the ship leans. Record what they choose, their
mistakes, the time they take and how they explain what happened.

| Check (8 players) | Continue | Stop this version |
|---|---|---|
| **Heat loop:** can explain why going lower helps them rise again | 6 or more | 3 or fewer |
| **High wreck:** reach it within 6 minutes | 6 or more | 3 or fewer |
| **Pipes matter:** change the layout or valves to finish task 3, and can explain how that changed who got heat | **5 or more** | 2 or fewer |
| **Different pipe answers:** use the same main answer in task 3 | 5 or fewer | 7 or more |
| **Weight and lift:** can explain why extra heat couldn't lift a heavy home any further | 5 or more | 2 or fewer |
| **Lean:** can explain why the home leaned, and name one way to fix it | 6 or more | 3 or fewer |
| **Sliding:** secure something, move it or block its path to stop it sliding, after a warning or the first slide | 6 or more | 3 or fewer |
| **Fair:** say sliding and overboard losses seemed fair, even if they only saw the warning | 5 or more | 2 or fewer |
| **Placing pipes:** say it was satisfying, not just usable | 5 or more | 2 or fewer |
| **Chore:** say managing heat or balance felt mostly like a chore | 2 or fewer | 5 or more |
| **Comfort:** stop playing because the movement makes them uncomfortable | Nobody | 2 or more |
| **Want more:** choose to keep building or fetch something during free play | 5 or more | 2 or fewer |

- **Continue** only if **every** check gets its "continue" result. Steve still decides what happens next.
- **Stop this version** if **any** check gets its "stop" result. Bring Steve a different design. **Pipes, weight and
  imbalance stay core.**
- **Anything else means change.** Fix the weakest part and test with **eight different new people**. If that round
  doesn't pass, bring Steve a different design.

If someone feels unwell, they stop straight away and their result still counts. Decide **before the test** who'll
record each result. Use the same questions and setup for everyone in a round. **Don't change the pass marks after
seeing results.** Eight people can show clear problems, but can't prove that lots of people will enjoy it.

---

## 8. Suggested order

| Step | Work | Time guess | Steve decides |
|---|---|---|---|
| **1. Agree the rules** | Steve has approved this version. Next, Dev A checks it again | About half a day to a day for the check | Approve, or change the rules |
| **2. Test 1** | One Dev builds and tests the rules, with no art | 4–6 days | Go ahead, change it or stop |
| **3. Build test 2** | One Dev builds it. UI/UX helps with previews, warnings and controls | 2–3 weeks | Ready for players? |
| **4. Run test 2** | Find eight new people, run the test and report the results | 3–5 days | Continue, change it or stop |
| **5. If it passes** | Plan separate tests for saving and damage, art on the Deck, solar, and a short trip with two places to choose from | Not estimated | Choose and approve the next test |

Counting the first plan check, steps 1 to 4 come to about **4 to 6 weeks**, or **5 to 8** if there's a second round. A quick fix and eight new people
would add 1 to 2 weeks. **These are guesses.** The people doing the work haven't checked them, and they don't include
waiting or holidays. They're longer than the plan in the review summary because **sloped floors and sliding cargo are
harder to build and test.** They don't include the demo, so **don't use them to commit to Next Fest.** Art sketches can
start before the test results if Steve agrees, but finished art should wait.

**Who needs to agree what before a test starts:**
- **Game Design:** tasks, and what makes rising worthwhile.
- **Engineering:** one clear way for rooms, pipe points, slopes and loose objects to work together.
- **UI/UX:** warnings, previews, gamepad steps and comfort settings.
- **QA:** who'll play, the questions, and how to record results.

## 9. Biggest risks

1. **Heat becomes a timer players have to watch.** Cooling could feel like upkeep. The home settles by itself to help
   prevent that, but only the playtest can show whether it works.
2. **The best choice is always to stay low.** If rising isn't worth it, there's no heat loop. Steve wants wrecks and
   trade to be reasons to rise. Test 2 only covers the wreck, so trade needs its own design and test.
3. **One pipe layout is always best.** Task 3 checks for different answers.
4. **Sliding feels unfair or annoying.** Clear warnings, easy securing and recovery for important items should help.
   If players have to secure things before every action, change the rule.
5. **Real slopes are hard to get right.** Moving floors, ladders, crates and edges can cause movement or collision
   bugs. Build and check those before anything else in test 2.
6. **The movement makes people feel unwell.** Test the comfort settings early, with Steve first. The comfort check can
   stop this version.
7. **There's too much to learn at once.** Teach one pipe first, then the heat loop, sharing heat, and loose cargo and
   weight. Don't show a new problem until players have solved the last one.

## 10. Steve's answers, and the PM's check for players

**Steve's answers:**
1. **Pipes:** "Yes, mostly." Heat or hot gas is the home's energy source. This fits the rules and doesn't change test 1.
2. **Lost cargo:** ordinary cargo and valuables can be lost for good. Anything players need can always be recovered.
3. **Next step:** a Dev checked the plan, found eight decisions and stopped before building. Steve chose the PM's picks,
   **except 6C instead of 6A** ([details](2026-11-30-test1-decisions.md)). **Steve has approved the updated plan.** Dev A checks it
   again, then builds only test 1 if there's nothing else for Steve to decide.

**The PM read the rules as if new to the game. No players have tried them, so this doesn't replace test 2.** This check
found nothing to change, but it wasn't a technical check, and **it missed the eight decisions Dev A found.** **Test 2
needs to make these things clear:**
- **Use one word: "heat".** Don't switch between heat, hot gas, warm gas and energy for the same thing.
- **Say what's stopping the home from rising,** and how to fix it. For example: "Not enough heat in the bags," "The bags
  are full, so remove some weight," or "The home is overloaded." This matters most when the store is full but the
  home still can't rise.
- **Show the difference between bags and the store.** Bags give lift. The store saves heat for later.
- **Use "Dive" and "Rise".** Before a dive, show how far the home will sink, how it will lean, and that the heat is
  being saved. Name any cut-off bags that will keep their heat. **After a dive, show "Press Rise to refill the bags"
  until they do.** Otherwise, players may think the bags are broken.
- **Say when something low on heat is slow, not broken.** Show which pipe or split is limiting it.
- **Before removing a bag, show how much heat would be lost and what the new height and lean would be.** Make it easy
  to cancel.
- **Before anything slides, show which way it'll go** and whether it'll stop or fall overboard.
- **Teach these ideas one at a time,** in the order in section 9. If players understand each one but not how they
  work together, simplify the teaching before adding more rules.

## 11. What wasn't checked
- **Dev A hasn't checked this update,** including the PM details, 1C, 6C, the cut-off dive, example E and the new solar
  example. Dev A's 4–6 day estimate for test 1 was for 6A, and didn't include 1C or the extra solar example. Game
  Design hasn't checked the combined plan. Dev A checks it again before building test 1. The PM's check in section 10
  isn't a full UI/UX review or a test with players. The numbers, test sizes and times may change.
- Sloped movement, sliding cargo, the camera option and these rules haven't been tested in Godot or on the Deck.
- The paper sums use simplified timing, and only cover the cases listed here. Task 3 has been checked for where the
  home settles, not for what happens if players change layout quickly. Task 4's starting setup and possible answers
  still need designing and checking.
- Nobody knows if this is fun, comfortable or fair. That's what test 2 is for.
