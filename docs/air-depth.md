# How deep should the rig work? (F20)

A test and report by Dev A, 2026-11-28. **Nothing in the game changed.** This page is for Steve to choose from.

## The short answer

**Recommended: move the working layer to 2 bar, 441 game metres below today's level, and make the starter rig's
envelope smaller there.** The next best choice is to stay at 1 bar. I'd rule out 4 bar and 7 bar.

- **Thicker air fixes lift.** Each cubic metre lifts 50% more at 2 bar, 2.2 times as much at 4 bar and 3.3 times at 7.
- **Thicker air doesn't make the rig faster.** With the same engine, the same rig is slower the deeper it goes, because
  the thicker air holds it back more than it helps the propeller.
- **Thicker air doesn't make the skiff small.** A balloon skiff is 28 m across at 1 bar, 23 m at 2, 19 m at 4 and 16 m
  at 7. Wings aren't workable at 1 bar or sensible at 2. They could fly at 4 and 7, but a winged skiff can't stop beside
  a wreck to hook it.
- **4 bar breaks the plan to earn oxygen by diving.** The air there already holds enough water to give two resting
  people their oxygen (2.0 suits' worth), once the game can keep air flowing through a condenser. At 2 bar it's under 2%
  of one person's. At 7 bar you're already inside the water clouds.

So choose 2 bar for the rig's sake. The skiff will be a large, slow balloon at either 1 or 2 bar.

## Summary

| | 1 bar (today) | **2 bar** | 4 bar | 7 bar |
|---|---|---|---|---|
| Altitude, model m | 0 | −44,136 | −98,479 | −150,889 |
| Altitude, game m | 0 | −441 | −985 | −1,509 |
| Temperature | 165 K (−108 °C) | 203 K (−70 °C) | 250 K (−23 °C) | 296 K (23 °C) |
| Air density, kg/m³ | 0.168 | 0.273 | 0.443 | 0.674 |
| Wind, m/s | 60 | 82 | 110 | 137 |
| Where it is | upper layer, 134 m below the ammonia clouds' base | just inside the lower layer, in clear air | lower layer, in clear air | lower layer, **in the water clouds** (as drawn, at their top edge) |
| Down to the water clouds' base / crush depth, game m | 1,562 / 2,500 | 1,121 / 2,059 | 577 / 1,515 | 53 / 991 |
| **Starter rig, today's envelope (58 m across), reactor at 80%** | | | | |
| Lift, kg (the rig weighs 9,925) | 9,998 | 14,992 | 22,414 | 32,551 |
| Spare lift without / with the engine plant, kg | +73 / **−1,959** | +5,067 / +3,035 | +12,489 / +10,457 | +22,626 / +20,595 |
| **Envelope for today's spare lift** (+73 kg) | 100,000 m³, 58 m | 66,700 m³, 50 m | 44,600 m³, 44 m | 30,700 m³, 39 m |
| Same, **carrying the engine plant** | 120,300 m³, 61 m | 80,200 m³, 54 m | 53,700 m³, 47 m | 37,000 m³, 41 m |
| Heat for those two, MW (the reactor makes 2.5) | 2.00 / 2.26 | 1.53 / 1.73 | 1.17 / 1.32 | 0.91 / 1.03 |
| Same, if thicker air carries away more heat (estimate) | 2.00 / 2.26 | 2.11 / 2.39 | 2.23 / **2.52** | 2.30 / **2.60** |
| **F19 engine:** thrust standing still, N | 4,959 | 5,829 | 6,855 | 7,879 |
| Top speed, m/s: today's envelope / resized to carry the plant | 6.4 / 6.0 | 5.5 / 5.8 | 4.6 / 5.6 | 4.0 / 5.5 |
| Methane / oxygen at full throttle, kg/min | 0.80 / 3.19 | 0.80 / 3.19 | 0.80 / 3.19 | 0.80 / 3.19 |
| **Balloon skiff** (60 kg of oxygen): size across, total weight | 28 m, 1,131 kg | 23 m, 901 kg | 19 m, 782 kg | 16 m, 722 kg |
| Oxygen to stay up / with the engine too, kg/min | 1.86 / 2.02 | 1.22 / 1.38 | 0.85 / 1.01 | 0.63 / 0.79 |
| Top speed, time and range | 3.9 m/s, 29 min, 7 km | 4.1 m/s, 42 min, 10 km | 4.1 m/s, 55 min, 14 km | 4.1 m/s, 66 min, 16 km |
| **Winged skiff** that stalls at 20 m/s (72 km/h) | impossible | 83 m² wing, 26 m span: too big | 35 m², 17 m span, 17 kW: can fly | 20 m², 13 m span, 14 kW: can fly |
| Skiff that suits hooking a wreck | balloon (very large) | balloon (large) | balloon (wings can't hover) | balloon (wings can't hover) |
| Share of a resting person's oxygen one scoop's water would give | 0% | 1.6% | **198%** | 4,650% |
| Retuning | none | **medium** | large | very large: it needs a new world layout |

Skiff range is the whole trip through the air, so halve it for out and back. Every skiff row uses my assumed weights,
listed in section 4. At every depth, "spare lift" means the rig is held at that depth. Left alone it climbs or sinks
until its spare lift is zero, which is what the helm shows when it settles. At 1 bar with today's envelope and the
plant, the reactor can't hold the rig at that level at all.

## How the numbers were worked out

`tools/air-depth/run.ps1` compiles the game's own simulation files (atmosphere, buoyancy, heat, fluids, engine,
altitude hold, hull and rig) unchanged, without Unreal. They use a small stand-in for Unreal's basic types, and it
contains no game rules or tuning numbers. `air-depth.cpp` calls the game's functions at each depth. All its output is
in `tools/air-depth/results.txt`, and each section below names the functions used.

**Checks (every one passed):**
- **Against numbers the game already reports.** The starter rig weighs 9,925 kg and floats at game +7.1 m. The water
  clouds are at game −1,562 m and crush depth is at 16.8 bar. The engine gives 4,959 N, 6.4 m/s, 0.80 kg/min of methane
  and 3.19 kg/min of oxygen. An hour of the altitude hold, stepped 60 times a second after 380 kg is added, gets back in
  11.2 minutes using 167.6 kg of oxygen (recorded in F9: about 11 minutes and 168 kg).
- **The engine plant.** It weighs 2,032 kg. F19 reported the rig 1,975 kg short, measured while flying. Here it's 2,032 kg
  short when the plant goes on and 1,979 kg short 75 seconds later, because a sinking rig gains a little lift. It's
  1,959 kg short if held at exactly 1 bar, as in the table. So these figures agree to within 4 kg, but F19's exact moment
  wasn't recorded. This is printed, not one of the pass-or-fail checks.
- **Against a second program.** `tools/air-depth/check.awk` shares no code with the game or the calculator. It works
  the air out from 1 bar downwards, then lift, static thrust, and the balloon's and 20 m/s wing's weight balances. Those
  agree within 1 kg on the skiffs, 1 N on thrust and 0.02% on envelope size. It doesn't check the reactor, altitude
  hold or condenser runs, or engine top speed.

Some weights and part volumes live in Unreal-only code, so they're copied into `air-depth.cpp` beside their source
(`GaspRigLoads` and `GaspBuildPieces.cpp`). The suit's numbers come straight from the game's header.

## 1. The air

*From `FAtmosphereModel::Sample` and `CloudBaseAltitude`.* One game metre is 100 model metres.

- **What it's made of:** outside the water clouds the air hardly changes: about 88.5% hydrogen, 11% helium, 0.45%
  methane and 0.04% ammonia. At 7 bar about 0.4% of it is water, which takes a little from each of the others. So almost
  all the extra density comes from pressure. Warmth takes some back: 4 bar air is 2.64 times as dense as 1 bar air, not 4.
- **Water, parts per million:** 0.01 at 1 bar, 3.3 at 2, 251 at 4 and 3,983 at 7. The clouds' base (7.38 bar, 300 K)
  has 5,000.
- **Clouds:** the ammonia clouds' base is at game +134 m (0.78 bar), and today's rig floats just below it. At 2 bar that
  ceiling is 575 m up, at 4 bar 1,119 m and at 7 bar 1,643 m. The sky draws the water clouds 50 game m thick above their
  base, and 7 bar is 53 m above it: 3 m over the drawn top. The model has no cloud top, and the air at 7 bar is already
  saturated, so I count that as inside the clouds.
- **Wind:** the rig drifts with the air, so only the difference in wind matters, mainly for the cable turbine. At 100
  game m down, the wind is 5.0 m/s faster at 1 bar, 5.2 at both 2 and 4, and 3.8 at 7. Going to 2 or 4 bar costs the
  turbine nothing.
- **Layers:** the upper layer ends at −400 game m, so 2 bar is 41 game m inside the lower layer. If 2 bar is the new
  working layer, that line should move down.

## 2. The starter rig

*From `SteadyGasTemperature`, `ComputeForces`, `RequiredVolume`, `RequiredGasTemperature` and `RequiredHeat`. Spare
lift uses the helm's formula.*

**"Working gas temperature"** here means the gas is as far above the air as it is today: 192 K, which is what the
reactor gives at 80%. That's 357 K at 1 bar, 395 K at 2, 442 K at 4 and 488 K at 7 (84, 122, 169 and 215 °C). All are
under the altitude hold's 600 K cap. Whether the envelope's material can take that heat isn't modelled.

**Today's envelope** is far too big deeper down. To keep only today's spare lift, it needs this much heat:

| | 1 bar | 2 bar | 4 bar | 7 bar |
|---|---|---|---|---|
| Without the plant: gas / heat / share of the reactor | 357 K / 2.00 MW / 80% | 281 K / 0.81 MW / 32% | 282 K / 0.33 MW / 13% | 296 K / almost none |
| With the plant | 509 K / 3.59 MW / **143%, it can't cope** | 318 K / 1.20 MW / 48% | 300 K / 0.52 MW / 21% | 307 K / 0.11 MW / 5% |

At 7 bar, today's envelope almost floats the rig on unheated hydrogen. Heat would hardly matter, and heat is a core part
of the game.

**A resized envelope** keeps the gas 192 K above the air. The summary keeps the rig's weight the same. If the envelope's
skin is re-weighed at the rig's own 0.30 kg/m² plus 400 kg of rigging, it can be smaller still, shown here as without /
with the plant:

| | 1 bar | 2 bar | 4 bar | 7 bar |
|---|---|---|---|---|
| Volume, m³ | 100,300 / 125,700 | 61,000 / 77,100 | 38,100 / 48,400 | 25,000 / 31,900 |
| Across, m | 58 / 62 | 49 / 53 | 42 / 45 | 36 / 39 |
| Heat, MW | 2.00 / 2.33 | 1.44 / 1.68 | 1.05 / 1.23 | 0.79 / 0.93 |

Re-weighing changes the 1 bar size slightly because 3,500 kg is a rounded figure. If the gas stayed at today's 357 K
instead, the envelope without the plant would need 73,100 m³ at 2 bar, 58,200 at 4 and 50,500 at 7.

**Does the reactor cope?** By the game's own numbers, a resized envelope is easy for it at every depth. But the game uses
the same heat-loss figure at every depth, and real thicker air carries heat away faster. As an **estimate that isn't in
the game**, I raised the loss with density to the power of two thirds (a rule of thumb for natural convection, not
measured for this envelope). That multiplies it by 1.38 at 2 bar, 1.91 at 4 and 2.52 at 7. Without re-weighing the skin,
a resized envelope with the plant then needs 2.39 MW at 2 bar, which just fits; 2.52 at 4 and 2.60 at 7 are just over the
reactor's 2.5 MW. Re-weighing the skin brings all three under the limit, at 2.32, 2.36 and 2.36 MW. The model also has a
15 cm gap of still hydrogen inside the skin. I expect that gap to need baffles to keep the gas still, even at 1 bar, but
I didn't test that.

**A smaller envelope also helps the cabin.** Today's 57.6 m sphere hangs 1.2 m above the deck, and its bottom cuts
through the 2.6 m cabin roof. With the same centre height, a 66,700 m³ envelope hangs 4.9 m above the deck. It may
still touch the 6.2 m engine propeller, so Art needs to check that.

## 3. The F19 engine

*From `FRigEngine::PropellerThrust` and `SideDragFactor`. I also ran the whole rig for ten minutes at full throttle.*

- **More thrust:** 18% more at 2 bar, 38% at 4 and 59% at 7. Power stays at 200 kW, so it uses the same fuel per minute.
- **Less speed:** drag grows with density, but static thrust grows only with its cube root. So today's rig slows down
  at each depth. A resized envelope wins back some speed, but not all of it. In the full simulation with today's
  envelope, the rig reached 5.45 m/s at 2 bar and 4.64 at 4. That matches the calculation, but it isn't an independent
  test. At 1 bar it couldn't hold its height and sank 77 m. At 7 bar it ran out of usable methane before ten minutes were
  up (1.95 m/s at the end, slowing down).
- **The methane separator gets better with depth.** It makes 0.32, 0.51, 0.83 and 1.23 kg/min, which is 39%, 64%, 104%
  and 153% of what full throttle burns. At 4 bar it can run the engine by itself, so the limit becomes oxygen alone.
- **The methane tank gets worse.** It's limited to 10 bar and can't push out gas that's below the outside pressure. Filled
  at the local temperature, a full tank lasts 33 minutes at 1 bar, 24 at 2, 14.5 at 4 and 6 at 7, before counting the
  separator. The ten-minute run used the demo's filling at 165 K instead, with the separator off.

## 4. A simple skiff

Skiff weights are **my assumptions**, not the game's. The lift, thrust, drag and fuel formulas are the game's where it
has them. The wing formulas and the added-heat-loss estimate aren't.

| Part | Assumed |
|---|---|
| One person and suit | 100 kg (the game's figure) |
| Hook, 60 m of line and a hand winch | 40 kg |
| Frame, seat, skids and controls | 80 kg |
| Engine and 2 m propeller | 10 kg + 1.25 kg per kW; 30% efficient, with the propeller at 85% of ideal (both the game's) |
| Tanks | 152 kg per m³ (the rig's own tank, scaled down), 50 bar, at the air's temperature, ideal gas |
| Balloon | 15 kg burner, 10 kW engine, 60 kg of oxygen, 0.30 kg/m² skin, 1.0 W/m²K heat loss, gas 192 K above the air, 2 m² of body drag area, game's balloon drag |
| Wings | 4 kg/m² including the tail, 10 kg of oxygen, most lift 1.5, basic drag 0.05, aspect ratio 8, wing efficiency 0.8, cruising at 1.3 times the stall speed, engine sized for 1.5 times the power to fly level |

Tanks include methane for the engine. Oxygen and methane below the outside air's pressure can't be used, as in the game.
**The balloon carries no hydrogen fuel:** I assume its burner takes hydrogen from the air or the envelope. It would burn
0.23, 0.15, 0.11 and 0.08 kg/min at the four depths. The game's burner needs a hydrogen tank; at 50 bar that's
about 25 kg of tank per kg of hydrogen at 2 bar, so these sizes would grow.

### (a) A balloon

| | 1 bar | 2 bar | 4 bar | 7 bar |
|---|---|---|---|---|
| Envelope | 11,300 m³, 28 m | 6,000 m³, 23 m | 3,500 m³, 19 m | 2,200 m³, 16 m |
| Skin, total weight | 731 kg, 1,131 kg | 479 kg, 901 kg | 334 kg, 782 kg | 247 kg, 722 kg |
| Heat to stay up | 468 kW | 307 kW | 213 kW | 158 kW |
| Burner oxygen / engine oxygen / engine methane, kg/min | 1.86 / 0.16 / 0.04 | 1.22 / 0.16 / 0.04 | 0.85 / 0.16 / 0.04 | 0.63 / 0.16 / 0.04 |
| **60 kg of oxygen:** time / range at full throttle | 29 min / 6.9 km | 42 min / 10.2 km | 55 min / 13.6 km | 66 min / 16.2 km |
| Hovering only | 32 min | 47 min | 65 min | 82 min |
| **20 kg of oxygen:** size / time / range | 26 m / 11 min / 2.7 km | 21 m / 16 min / 4.1 km | 17 m / 21 min / 5.7 km | 15 m / 26 min / 7.0 km |
| 60 kg with the thicker-air estimate: size / time / range | 28 m / 29 min / 6.9 km | 23 m / 31 min / 7.7 km | 19 m / 31 min / 7.7 km | 16 m / 30 min / 7.4 km |

- **It can hover beside a wreck at every depth**, so this is the type that suits the job. Most of the weight at 1 bar is
  the balloon's own skin. It only moves at about 4 m/s.
- **Its air costs a lot.** At 2 bar, staying up burns 1.22 kg of oxygen a minute, while a resting suit uses 0.0117 kg.
  That's a high cost for a trip to a wreck, which suits high risk and high reward. A hydrogen tank would make the skiff bigger.
- **The added fuel savings may not be real.** With the thicker-air estimate, the burner lasts about 30 minutes at
  every depth. The balloon still gets smaller.
- **A plain single-layer skin loses too much heat** at 5 W/m²K and 0.15 kg/m². At 2 bar it would be 20 m across, but
  60 kg of oxygen would last 12 minutes. 5 is the low end of the range in the heat tuning's note.
- **Other gas temperatures:** cooler gas (100 K above the air) saves oxygen but makes a 2 bar balloon 26 m across.
  Hotter gas (300 K above) makes it 21 m across and burns 1.61 kg/min.
- **With no burner at all,** plain unheated hydrogen in a single 0.15 kg/m² skin would be 53 m across at 1 bar, 38 m at
  2, 29 m at 4 and 22 m at 7, with 20 kg of oxygen for the engine only. It would never need oxygen to stay up.
- **What didn't go in:** keeping the balloon from drifting away, warming it up before a trip, climbing, and
  lift spare for carrying or pulling a wreck. It only lifts its own load.

### (b) Wings

| Stall speed | 1 bar | 2 bar | 4 bar | 7 bar |
|---|---|---|---|---|
| 12 m/s (43 km/h) | impossible | impossible | impossible | 106 m², 29 m span |
| 15 m/s (54 km/h) | impossible | impossible | 100 m², 28 m span, 25.6 kW | 44 m², 19 m span, 14.4 kW |
| **20 m/s (72 km/h)** | impossible | 83 m², 26 m span, 29.7 kW | **35 m², 17 m span, 17.0 kW** | **20 m², 13 m span, 13.7 kW** |
| 25 m/s (90 km/h) | 96 m², 28 m span, 42.4 kW | 37 m², 17 m span, 22.2 kW | 19 m², 12 m span, 17.0 kW | 12 m², 10 m span, 15.2 kW |

"Impossible" means no wing up to 400 m², with these assumptions, can carry itself and its load. Power is what it needs
at the shaft to fly level at cruise (1.3 times stall); the fitted engine has half as much again. The glide is
about **10 to 1 at every depth**: depth changes the speed and wing size, but I kept the drag coefficients the same.
Without power at 26 m/s it would sink 2.6 m/s. With 10 kg of oxygen, the 20 m/s wing flies for 20 minutes at 2 bar
(32 km), 34 at 4 (53 km) and 39 at 7 (61 km).

- **At 1 bar,** there's no wing at 20 m/s. The 25 m/s one needs 96 m², which isn't a small skiff. **Not workable.**
- **At 2 bar,** the 20 m/s wing is 83 m² and wider (26 m) than the rig is long (20 m). The 25 m/s one still has a 17 m
  span and must land at 90 km/h. **Not workable for this job.**
- **At 4 bar,** a 35 m² wing with a 17 m span **can fly**, but it's large for a 20 × 12 m deck and lands at about
  72 km/h.
- **At 7 bar,** a 20 m² wing with a 13 m span **can fly** too, with the same landing problem.
- **No wing can hover.** At 20 m/s it crosses all 120 m of the grapple's reach in about six seconds, even flying
  straight past the wreck. Stopping evenly in the deck's full 20 m would mean braking at about 1 g, so landing would
  need a catch line or net. I didn't work out a powered climb, take-off, turns or extra lift at high speed. **So I
  wouldn't use wings for this skiff at any depth.**

## 5. What else would need retuning

Small is under half a day, medium is about half a day to two days, and large is several days. These are **my estimates,
from reading the code, not from trying the changes.** They assume altitude zero stays at the 1 bar level (the rig would
show about −441 m at 2 bar) and the planet, clouds and crush depth don't move. Moving zero would touch everything that
uses altitude, at every depth: **large.**

| What | What changes | 2 bar | 4 bar | 7 bar |
|---|---|---|---|---|
| **Starter rig** | New envelope size, weight and throttle; the engine demo's filling temperature. Keeping today's envelope would let players fit the engine on day one, against Steve's choice | Medium | Medium | Large: heat hardly matters unless the envelope shrinks |
| **Layers and crush depth** | 2 bar is 41 m into the lower layer, so move the layer line. Crush depth stays, but the drop to it shrinks from 2,500 m to 2,059 / 1,515 / 991. Pressure there is 16.8 times the working layer's today, but 8.4 / 4.2 / 2.4 times at 2 / 4 / 7 bar. 400 m of warnings still fit | Small | Medium: fit the deeper layers into a shorter space | Large |
| **Water clouds and earning oxygen** | One 0.5 m³/s scoop would bring in 0.2 / 26 / 613 g/min of water, if every gram were caught. That water holds 0.19 / 23 / 544 g/min of oxygen, against a resting suit's 11.7. At 1 bar there's almost none. At 4 bar, oxygen from water wouldn't need a dive, but would need cold condensing, air moving through it and an electrolyser, which the game doesn't have yet | Small: keep a test that says it's nearly dry | Large: redesign the reward | Large |
| **Ammonia clouds** | Ammonia in the air stays the same, but it doesn't condense without more cooling. The ceiling is higher above the rig. The sky won't look the same | Small | Medium | Large |
| **Condenser** | In five minutes of the real plumbing at its normal 278 K, a full tank catches 0 / 0.08 / 3.5 / 67 g of water at 1 / 2 / 4 / 7 bar. At 230 K it's 0 / 0.08 / 6.1 / 103 g. Today's 1 bar air is so cold that each tank also condenses 7.3 g of ammonia with no cooling below the air. **From 2 bar down it catches none unless the condenser is set much colder than the air;** at 165 K it catches about 7.7 g at all four. A full tank doesn't get fresh air until it's vented, which the game doesn't do by itself yet | Medium: choose cold settings and their cost | Large: water changes too | Large |
| **Methane separator and tanks** | It collects more methane, but the 10 bar tank holds less that can be used. Raise the tank's limit, or keep the changing balance. At 7 bar the tank lasts six minutes | Small | Medium | Large |
| **Suit warmth** | At rest, the game's suit loses 260 / 183 / 89 W at 1 / 2 / 4 bar and gains 2 W at 7, while the body makes 137 W. So the heater needs about 123 W at 1 bar and 47 W at 2. The battery would last about 49 and 129 minutes (worked out from the tuning, not played). **Cold stops being a danger at rest at about 3 bar.** At 7 bar, a walking person makes 412 W more than the suit passes to the air, just over its 400 W cooling limit. The model doesn't raise suit heat loss as hydrogen gets thicker, which it would in reality | Small: feel it in play | Large: needs a new danger | Large |
| **Breathing and the cabin** | Not modelled, but honest science needs an answer. Pure oxygen becomes dangerous at higher pressures. The outside pushes 1, 3 or 6 bar harder than a 1 bar cabin at 2, 4 or 7 bar (3 bar is about 29 tonnes on each square metre). A stronger cabin or a mixed breathing gas, and time to adjust on the way back up, would need designing. **Today's dive already has this gap.** This uses general physics and diving knowledge, not a checked design | Medium to large design choice | Large | Large |
| **Sky and haze** | The look changes smoothly with altitude. By its own settings, 52% of sunlight reaches today's rig, 42% at 2 bar, 29% at 4 and 17% at 7. Fog is thicker by 1.4, 1.9 and 2.4 times. The colours, the rig's shadow, exposure and the cloud captures need checking. I only read and calculated from the settings | Medium | Medium to large | Large |
| **Wrecks and towing** | Wrecks appear beside the rig, so they move with it. Their fixed 0.1 m/s sinking speed and fixed sideways drag don't change with air density. If drag grew with density, they'd sink at about 0.08 / 0.06 / 0.05 m/s. The test that adds a wreck's weight must be run again | Small | Medium | Medium |
| **Altitude hold** | See the results below. A resized rig at 2 bar meets the three main limits for adding a tank, but the tow needs its own test. At 4 bar it just misses all three | Small to medium | Large | Large: new goals, though smaller rigs recover faster here |
| **The test suite** | Some tests fix their values around today's setup. See the list below | Medium | Medium | Large |
| **Art, captures and benchmark views** | Cabin clearance, the starting place in `L_Deck`, and camera positions fixed to today's level. The dive capture starts at −1,500 m, which is 9 m above 7 bar | Medium | Medium | Large |

**Altitude hold:** I used the autopilot test's rig, with a burner and full tanks, and started it steady at each depth.
I resized the envelope for its weight (11,643 kg including the burner, fuel and tanks), with re-weighed skin. I added a
load with normal hold on and ran the simulation for an hour. Then I ran it again with hold off. For 380 kg, the current
test limits are at most a 60 m fall, back in the 2 m band by 15 minutes, and a fall of more than 500 m with hold off.
Times below say when it last came back into the band. The real test also checks other things, such as climbing too high
and how the burner is used. This table doesn't, so it can't prove that the whole test passes.

| Resized rig at | 380 kg: fall, back, oxygen | 450 kg (a wreck's weight): fall, back, oxygen | Hold off for an hour: 380 / 450 kg |
|---|---|---|---|
| 1 bar (120,900 m³) | 36 m, 10.3 min, 165 kg | 50 m, 13.3 min, 222 kg | −547 / −1,396 m |
| **2 bar** (74,000 m³) | **51 m, 12.9 min, 172 kg: inside all three limits** | 71 m, 16.9 min, 229 kg | −731 / −787 m |
| 4 bar (46,500 m³) | **66 m, 15.3 min, 174 kg: outside** | 90 m, 19.9 min, 228 kg | −363 m / −395 m |
| 7 bar (30,600 m³) | 45 m, 11.5 min, 141 kg | 60 m, 14.4 min, 178 kg | −991 m / −991 m (lost at crush depth) |

At 4 bar, falling less with hold off is good for the player, but the test expects more than 500 m, so it would still
fail until that number changed.

The 450 kg is added all at once. This isn't a tow, so it doesn't include a line pulling on the rig. The current tow test
allows 20 minutes after securing the wreck, but this run doesn't prove that a real tow meets it. With today's large
envelope, hold is much worse at 4 bar: 380 kg drops the rig 187 m and takes 34 minutes to fix. Its envelope holds much
more gas to warm and more air to move: 313 MJ/K and 54 t of total moving mass, against 97 MJ/K and 25 t today.

**Tests and tools that fix today's setup** (from reading the code, not a full list of what would fail):
- `Gasp.Integration.StartAltitude` expects the rig within 50 m of game 0 and between 0.9 and 1.1 bar.
- `Gasp.Play.Hud.WeightRows` checks the rig is about 9,925 kg, and other HUD examples use +7 m.
- The autopilot and tow tests check how far the rig falls and how long it takes to recover. Their
  tank fillings and several engine and heat tests use 165 K.
- `Gasp.Sim.Engine.TopSpeed` uses 100,000 m³ as its own expected size. If `FEnvelopeConfig`'s default changes, the
  engine's expectation must change too. Heat and buoyancy tests with their own envelopes don't need to change just for
  a new starter rig.
- The atmosphere's test that 1 bar is in the upper layer still passes if only the layer line moves down. It needs
  changing if the working layer gets a different meaning.
- The sky, vitals and shared test scene use world height 300,000 cm (1 bar). Some should keep using the mapping, and
  some should use the new working height. Sky motion tests also use the old rig height.
- `tools/make-deck-map.py`, `L_Deck`, the sky capture and some benchmark cameras assume 1 bar. Check the rig, player
  and camera start together after the rig moves to its float height; I haven't tried it.
- Keep tests of actual rules. Change the old numbers only after Steve approves the new behaviour.

## Why 2 bar

**For it:**
1. Each cubic metre lifts **50% more** (0.150 kg instead of 0.100). Today's spare lift needs a 50 m envelope instead of
   58 m. It leaves more space for the cabin and uses less heat in the game's model. Even with the thicker-air
   estimate, the reactor can cope.
2. **The dive still matters.** The water clouds are 1,121 game m below, 72% of today's drop. They hold about 1,500 times
   more water as a share of the air, so the dive stays worth making.
3. **Cold still matters.** Resting players still need their suit heater, but for less power.
4. **The altitude hold still meets its three main tank limits** with the resized rig, so its controls may need only a
   little tuning. Flying and towing still need a proper test.
5. A balloon skiff is smaller, but still 23 m across with 60 kg of oxygen, or 21 m with 20 kg.

**Against it:**
1. It isn't free. The envelope, captures, sky, condenser and tests need changes, and the breathing gas and cabin need
   a design decision.
2. The rig is **slower**: 5.8 m/s with a resized envelope and the engine plant, against 6.0 at 1 bar. It reaches 5.5 m/s
   with today's envelope, against 6.4.
3. It doesn't make wings sensible or the balloon small. If a small skiff is the only reason to change the air, **stay
   at 1 bar.** The balloon's weight, fuel, size and catching a wreck are the next design questions.
4. The methane tank lasts 24 minutes instead of 33 at full throttle, before counting the separator.
5. The ammonia clouds are 575 m overhead instead of 134 m, the light is dimmer and today's easy ammonia condensing
   goes away.

**Why not 4 bar:** the water from one scoop could give two resting people their oxygen, once the missing machines exist.
Cold stops being dangerous at rest, the water dive is only 577 m, and the resized rig misses the altitude hold's current limits. Wings can fly,
but can't hover. **Why not 7 bar:** it's already in the water clouds, at about 23 °C, with
only 53 game m down to their base.

### How big to make the envelope at 2 bar

Don't keep today's 100,000 m³. That would give the starter rig **5,067 kg** of spare lift, enough for the whole
2,032 kg engine plant with 3,035 kg left. Steve has chosen to make the engine something players earn. Here are two
clear choices, keeping the same rig weight and 192 K above the air. The plant still doesn't fit either one:

- **66,700 m³:** 50 m across, 1.53 MW (2.11 with the thicker-air estimate) and today's +73 kg. The engine plant still
  leaves it 1,959 kg short. This keeps today's game balance.
- **About 74,500 m³:** 52 m across, 1.64 MW and **about 1,240 kg** spare (worked out with the same lift and heat-loss
  figures). That carries one 450 kg wreck's salvage with about 790 kg to spare. It isn't enough for a
  burner and two tanks as well (1,060 kg empty), or for the 2,032 kg plant. This gives players more room, but it's a
  change to the design, not just the air.

**My choice is 66,700 m³ first.** It tests the new depth without changing early progress. Then, if carrying the first
wreck feels too hard, try about 74,500 m³. Re-weighing the skin would change these sizes a little. Neither has been
played.

## What I couldn't work out

- Whether any of this is fun or looks right. Nothing was changed or played at the new depths.
- Real heat loss for this envelope, suit or skiff at depth, or whether the envelope's material can take the heat. The
  game has one fixed loss per square metre; my thicker-air figures are estimates.
- Breathing at higher pressure, safe changes in pressure, cabin strength and how the body copes. These aren't in the
  game. I didn't do medical or structural design work.
- A real skiff: its exact weights, strength, controls, stability, heating up, take-off, turns, climbing, hooking or
  landing. Nor did I work out its hydrogen tank, whether burning the surrounding hydrogen is practical, how far
  away a wreck will be, or wreck weight on the skiff. Methane and oxygen at 50 bar are treated as ideal gases; real
  ones may behave differently, especially cold methane at 1 bar.
- A whole tow at the new depths, any economy-mode hold run, the burner's climbing performance or the cost of changing
  altitude from the new level. I only ran normal hold with loads added at once, for one hour.
- The exact work and test failures. The sizes come from reading the code. I didn't make or test any of the changes.
- Other layouts. I checked 1, 2, 4 and 7 bar, plus a short list of other pressures for water, suit warmth and lift
  (in section 5a of `results.txt`). Water rises fast: one scoop's share of a resting suit's oxygen would be 1.6% at
  2 bar, 8.5% at 2.5 and 30% at 3. I didn't do complete rig, skiff, sky and hold tests at those extra depths. I also
  didn't test different mixes of gas, gravity or temperature.
