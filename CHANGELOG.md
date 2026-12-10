# Playtest builds

One entry per build that goes to playtesters. The newest is at the top. The version is shown on the title screen
(for example "Playtest v0.0.2"), so a tester can say which build they played. `docs/RELEASES.md` has the rules and the log of
what was uploaded where.

## v0.0.4, 2026-12-10: a city to tie up at

Old saved voyages still load.

- **Ember Reach.** There's a floating city now, held up by engines over a shaft that goes down into the storm. Fly
  to the orange square on the scope, throw the line and walk ashore along the boardwalk. The mission office, the
  shipwright's yard and the Flue station are open, the other stalls say "Opening soon", and fourteen townsfolk are
  out on the street. The air's good under its bubble. The town is solid, and fenders ease you off if you fly into it.
  Save while you're tied up and you come back tied up.
- **No winch, no hook.** Every ship ties up to a wreck by throwing a line from the bow, and you carry what you want
  home by hand. The big crate opens where it stands on the wreck.
- **One look for the menus.** Pause, settings, controls, the mission board, the blueprint wall and the title screen
  all sit on the same brass-framed plate with wooden plank buttons. The logbook's map is a painted chart.
- **What to do next** tucks away behind a "!" card in the top corner once you've read it, and O brings it back.
- **The small ships** are repainted sharp, with rails and rigging in front of you, firelight under the balloon,
  hoses that light up at their controls, and crates sized to the ship. Building a bigger ship shows her name across
  the sky.
- **The Pneuma Horizon**'s pipes are slack hoses that sag and sway, and the crane is gone from her bow.
- **The Deep Light.** The flagship lies beside where you stop, with the light on her masthead, and the rafts moor
  clear of your bow.
- The lightning rod, storm battery, signal lamp, lever stand, bed plate and shipwright's board are painted.
- Hull, heat and oxygen are together at the top left. The breath dial only shows when your breath is in question.

Known problems:

- Nobody but the checks has played the city, the line docking or carrying by hand. Every number is a first guess.
- The townsfolk glide with a bob instead of walking, and none of them talks.
- The city is a smooth painting and the ships are pixel art, so they don't quite match up close.
- The two small ships show a little of their deck tops, which the big ship and the city don't.
- Five of the city's stalls do nothing yet.
- The Windows build is the one to test. The browser build is exported the same way and no more tested.

## v0.0.3, 2026-12-09: the ship grows

A new voyage is a different game from v0.0.2. Old saved voyages still load, into the big ship they were made in.

- **You start small.** A new voyage begins in the First Gasp, an open skiff with one balloon and a scoop bolted under
  her bow. At the first wreck a shipwright's board lets you build the Second Wind round the wreck's hull for scrap,
  and at a later wreck the Pneuma Horizon for scrap and ship drawings. A line in the top corner says what the next
  ship needs.
- **Oxygen.** There's no good air in the open sky. The two small ships carry an oxygen tank that only fills from
  pale pockets down in the storm. A lever by the tank sends the scoop to the heat tank or the oxygen tank.
- **Lightning.** Stay close to a rough patch and the ship charges up, then it strikes her. A lightning rod and a
  storm battery are new blueprints.
- **Pipes.** On the Pneuma Horizon nobody lays pipe now: the boiler bolts onto one of two bed plates where pipe
  already runs, each with a valve. A strip at the bottom left shows where the heat is going and what's going short.
- **More to do.** Three new jobs that send you into the storm, three named bands of depth, and a wide-mouth scoop.
- The "head for the next wreck or dive first?" card is gone.
- First look at Hold F to mend, one repair part for everything, the signal lamp, the rafts and the homecoming, all
  made since v0.0.2.

Known problems:

- None of the new parts has been played by a person, only by the checks. Every number is a first guess.
- The Windows build is the one to test. The browser build is exported the same way as v0.0.2 and no more tested.
- On the small ships the crates look too big, the painted steering wheel doesn't turn, and fittings are lit flat.
  The Pneuma Horizon hasn't had the same art pass.
- The lightning rod and storm battery aren't drawn on the ship.
- The bow boiler bed on the Pneuma Horizon is in a poor spot and tips her hard.
- The Second Wind's pipes don't light up when you use a control.
- The first-dive hints don't teach oxygen until you see a pocket or the tank runs low.

## v0.0.2, 2026-12-09: plays in the browser

The same game as v0.0.1, now also built to play in a web browser on the itch page. The Windows download is still
there.

- The browser build has only been tried briefly. The first load takes a while (about 55 MB).
- Edges look slightly rougher in the browser than in the Windows build, because the browser build can't smooth them.

Known problems are the same as v0.0.1, and for the browser build:

- How smoothly it runs and how it sounds in a browser haven't been measured.
- It hasn't been tried on a phone, and it has no touch controls.

## v0.0.1, 2026-12-09: first playtest build

The first build numbered for playtesters. What you can do in it:

- Fly a small airship, dive into the storm and scoop up heat from the warm currents to climb.
- Reach wrecks, haul them alongside, winch or carry their salvage home and open their strongboxes.
- Spend what you find at the Blueprints on new parts and rooms, and build them on the ship.
- Stop at the rafts of moored ships and take jobs from the people there.
- Repair what the storm breaks, with parts forged at the bench.
- Keyboard and mouse or a controller, with a settings screen, a pause menu, saving and a logbook.

New since the unnumbered build that went up earlier the same day:

- The storm has been repainted. Warm currents are glowing vapour, rough patches are dark knots of cloud with
  lightning in them, and banks of cloud sweep past close to the camera when you're down in it.
- The whole storm now rocks the ship a little, more the deeper you go. Only rough patches break things.
- The "Rough patch" tags at the edge of the screen are gone. Rough patches show on the scope.
- Leaks, steam and broken parts look like scorched metal and vapour, not badges and stars.
- A new title screen, with the planet filling the sky behind the ship.
- Most made-up sound effects have been replaced with recordings. The hen is silent for now.

Known problems:

- Footsteps, flowing heat and rolling cargo still use made-up sounds.
- A rough patch that's off the screen only shows on the scope, so it can be easy to miss.
- Linux is exported but has never been run, so only Windows is uploaded.
