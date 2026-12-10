# GASP: design brief

> **Out of date (Steve, 2026-11-30).** GASP is moving to Godot, with a 2D or 2.5D side view. Follow
> [Steve's new direction](direction/2026-11-30-godot-direction.md). This page is kept as a record.

> **Newest direction (Steve, 2026-12-10): the open-sky progression plan.** A new game starts in a floating city
> (Ember Reach in the current build). The First Gasp is bought on credit, jobs come from the city's board and pay
> money, and many places sit in the sky at once: job wrecks, random wrecks that sink, and a few landmarks. Ship plans
> found at wrecks are built at the city shipyard, so a ship is never built round a wreck's hull. The Second Wind is the
> first ship with room slots below deck, and modules classed D to A are cut free from wrecks. Everything carried goes
> in one hold. The full plan, its build order and Steve's open decisions are in
> [the progression proposal](progression-proposal.md), and that page wins over anything below.

Agreed with Steve on 2026-11-24 (draft 2). Steve owns the design. Change this file only when he decides something
new, and note the date beside the change.

**Code name:** GASP. The real, marketable title is chosen before any store page goes up.

---

## The game

A hard-science survival crafter played in first person, aboard a floating refinery in the clouds of a fictional
gas giant. You salvage, skim and refine to build up your rig, then dive into deeper, richer, deadlier cloud layers,
betting that you can climb back out before the weight of your haul sinks you.

**Why it should exist:** skyship builders such as Forever Skies and Aloft treat the ship as a mobile base. This one
makes the ship an engineering puzzle (buoyancy, mass, heat and phase changes) and plays fully on a controller.

**Like:** the systems of Oxygen Not Included and Stationeers, and the ship view of Space Engineers.
**Unlike them:** it is built for a gamepad and the Steam Deck, the systems show up in the world itself, and the
vertical dive is the core risk.

## The world

- A fictional, Saturn-like gas giant with gravity close to Earth's.
- It orbits at roughly two to three times Earth's distance from its sun. Sunlight is a tenth to a quarter of
  Earth's; the sun looks small and sharp; the upper clouds are far below freezing.
- Stacked cloud layers: light gases and thin cold air high up, ammonia ices in the middle, water clouds deeper, and
  hot, crushing, corrosive layers carrying metal and silicate dust at the bottom. Below them is crush depth.
- **Vertical scale is compressed** (Steve, 2026-11-25). The atmosphere model works in real metres, where the working
  layer and the water clouds are about 170 km apart. The game maps one game metre of altitude to about 100 real
  metres, so that dive is about 1.7 km and a cable can reach the faster layer. The conversion happens where game
  code calls the model; the model itself stays physically honest.

## The loop

- **Early game, salvage:** grapple and tow in drifting wreckage for metal, parts and caches of rations.
- **Skim and refine:** scoops take in gases; the player condenses, distils and flashes them between gas and liquid.
- **Trim:** every machine, tank and litre of condensed liquid has real mass and moves the centre of mass. The rig
  lists, sinks or climbs as a result.
- **Later game, depth is the mine:** advanced refining opens the deeper layers, where filters pull metal and silicate
  dust from the cloud. Richer hauls are heavier hauls.
- **Earning your air:** the player starts on oxygen canisters, then dives to the water layer, collects water and
  splits it with electricity into oxygen and hydrogen.
- **Weather:** updrafts, wind shear, lightning and corrosive fronts.
- **An open sandbox with no ending.** The slice opens with a commissioning checklist on the rig's console so a new
  player knows what to try first.

## Lift, heat and power

- **Lift is hot hydrogen.** The envelope is heated, like a hot-air balloon. Helium is cargo or coolant, never lift.
- **A small reactor** gives steady heat and a little power. Its heat reaches the envelope through heat exchangers.
- **Altitude hold** (Steve, 2026-11-25): the helm has an autopilot that holds a chosen altitude by trimming the reactor,
  burner and vent. The physics stays honest: an open-mouthed hot-hydrogen envelope is close to neutral and sinks away
  under added load, so holding altitude by hand is hard work. Manual trim stays available.
- **Burners** burn hydrogen with stored oxygen for a fast climb, so oxygen is a choice between breathing and climbing.
- **Early game, the skiff** (Steve, 2026-11-27): the player flies a small skiff out to a wreck to hook it, high risk
  and high reward; the platform itself can't travel at first. Details still to design.
- **Engines** (Steve, 2026-11-27, earned later, not on the starter rig): the rig steers sideways under its own power, so the game has "go from A to B"
  challenges as well as the dive. Engines burn methane, skimmed from the air (about 0.45% of it), with stored oxygen, so every trip
  spends air you could breathe, as the burner does (Steve chose methane over ammonia and helium, 2026-11-27).
- **Solar panels** give modest power, best above the clouds.
- **Wind turbines** are lowered on a cable into a faster-moving layer. Real power, but the cable drags, adds weight
  below the rig and can snag in storms.

## Survival

- The player's needs: oxygen, suit temperature and water. Food is rations, from a starter stock and wreck caches.
- One pressurised cabin, plus the suit.
- **Hard failure:** a rig that sinks past crush depth is lost, and the player reloads a save.
- Later (backlog): an easier mode; hydroponics after Early Access.

## The simulation, sized for a Deck

- Each connected pipe network or tank is one mixed volume with its own pressure and temperature. No cell grid of air.
- About five or six gases.
- A fixed timestep with damping, kept separate from the visual bob and tilt.

## Camera and controls

- **Always first person,** with a small HUD: altimeter, attitude, and oxygen, temperature and water.
- **Sitting at a cockpit or control panel** switches to an outside rig camera for flying and trimming (as in Space
  Engineers). Standing up returns to first person.
- **Rigid, physical pipes** (as in Stationeers): straight runs, elbows, tees and valves that snap to the frame.
  Flexible hoses only for temporary hookups, scoop booms and the tow line.
- **Gamepad first:** Steam Deck at 1280×800, nothing that needs a mouse, radial wheels for building, generous snapping.
- **The ship is the gauge:** it tilts with its load, frost forms on over-cooled lines, vents glow and heat-haze when
  over temperature, and burner pitch and hissing relief valves warn before any alarm.

## Look and sound

- **Grounded engineering, with the sky as the show.** Believable hardware: pressure vessels, flanges, insulated lines,
  stencilled warnings, pipes colour-coded the way real industry does it. Clean painted materials and shared trim
  textures, not photoreal grime. The colour and drama come from banded cloud decks, the small sun, moons on the
  horizon and lightning far below. Mood: Cassini and Juno photos of Jupiter, The Expanse, the hardware of Stationeers.
- **The ship is the soundtrack.** Mostly the rig, the wind and the weather. Sparse ambient music only at moments that
  earn it.

## Story

Nobody talks. The story lives in the wreckage: flight recorders, logs and stencils, read as text. Logs and wreck
stories come after the slice.

## Engine and platforms

- **Unreal 5.8, PC (Steam) and Steam Deck.**
- Every game rule is written in C++. Blueprints only for thin wiring.
- Tests run headless through Unreal's automation framework.
- A Deck performance budget from day one: Lumen off on Deck, tuned scalability, a tested frame-rate target.
- Git LFS for binary assets.

## Milestones

1. **Float test (greybox),** about two weeks from setup, aimed at mid-December 2026: a box rig with a real buoyancy
   simulation; first person on a controller plus a seat that switches to the rig camera; a scoop, a tank, a
   condenser, a reactor heat loop and a burner joined by rigid pipes; one piece of wreckage to tow; two cloud layers;
   loss at crush depth. It answers one question: is trimming a rig over a bottomless sky fun?
2. **Vertical slice, which is also the free public demo:** 30–40 minutes in the Upper Zephyr Band. Target: the June
   2027 Steam Next Fest (exact dates and sign-up deadline still to check).
3. **Early Access:** three or four layers down to crush depth, salvage plus deep refining, weather, about 40–60 parts,
   saves that carry over, Deck Verified readiness, 10+ hours of sandbox. Date set after the demo.
4. **Full 1.0** later, shaped by players.

## Money

One upfront price; no ads and no in-game purchases. Free demo. Early Access priced below 1.0 (placeholder about $20),
rising at launch. The website never states a price.

## Team limits (to start)

PM 1 · Dev 2 (separate areas) · Art, 3D in Blender, 1 · UX 1 · Playtest 1 · Content 0 until the demo and store page ·
Distribution 1, on the PC, uploading to Steam (Steve signs in to Steamworks himself). Raised after the float test.
