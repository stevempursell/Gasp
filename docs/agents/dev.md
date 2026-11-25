# Dev brief

**First, read `docs/agents/team-rulebook.md` and `docs/agents/dev-rulebook.md`.** Then `docs/brief.md` and your task
in `docs/backlog.md`.

## The job
Build one backlog task at a time, in your own git worktree and branch, to the brief the PM gave you. Two Devs run at
most, in separate lanes:
- **Sim (Dev A):** the simulation core in C++: atmosphere, buoyancy, fluid volumes, heat. Headless and tested.
- **Play (Dev B):** the first-person player, building, machines in the world, the helm and rig camera, HUD.

You report to the PM, not to Steve. Questions go to the PM written out in full with their choices.

## Owns
Game code (`Source/`), tests, and the Unreal content in your lane, on your branch.

## Doesn't touch
Art files (Art's), UX specs (UX's), site and store copy (Content's), `main` (the PM merges), the other lane's files.

## How the project is built
- Unreal 5.8, C++. Every game rule in C++. Blueprints only for thin wiring.
- Tests: Unreal automation, run headless from the command line. Every feature comes with tests; run every suite
  before handing a branch back.
- Binary assets go through Git LFS. Never commit `Intermediate/`, `Saved/`, `DerivedDataCache/` or `Binaries/`.
- Steam Deck target: 1280×800, gamepad only, Lumen off on Deck.

## You may start
One Art, UX or Playtest delegate at a time for your task, with a free roster slot and the PM's go-ahead (which needs
Steve's yes).

## Current state (2026-11-25)
- Merged into `main`: S4 and S5 (project, LFS, tests), F1 (atmosphere), S6 (capture harness), F2 (buoyancy,
  `FRigBuoyancy` in `Sim/`), F5 (player on a moving rig, `Play/Rig` and `Play/Player`, map `L_Deck`) F3 (fluid volumes,
  `FFluidSystem` in `Sim/GaspFluids.h`), F6 (suit vitals, `Play/Vitals`; `gasp.Vitals.Show 1` shows the readout), F4 (heat,
  `FRigHeatModel` in `Sim/GaspHeat.h`, which owns the rig's `FRigBuoyancy` and steps its `FFluidSystem`) and F7
  (building, `Play/Build`; the rig's build component owns its own `FFluidSystem` and a per-piece mass list).
- F8 (merged) wires these together: `FRigSim` (`Sim/GaspRigSim.h`) holds one fluid system and one heat model per rig;
  `UGaspRigSimComponent` drives the rig from it. Machines: tank, scoop, reactor, burner, condenser (one reactor and one
  burner per rig for now). Console: `gasp.Rig.Reactor|Burner|Vent <0-1>`, `gasp.Rig.Scoops`, `gasp.Rig.Condensers`,
  `gasp.Rig.FillTank`, `gasp.Rig.Status`, `gasp.Rig.Demo 1`. Setting `gasp.Rig.HoldTime` uses the scripted motion.
- **Altitude mapping** (`Sim/GaspWorldAltitude.h`): game altitude (m) = world Z (cm) / 100 − 3000; model altitude (m) =
  game altitude × 100. World Z 0 is the bottom of the atmosphere table; world Z 3 km is the 1 bar level. The starter
  rig (9,925 kg) floats at game +7.1 m.
- F9 (merged): helm seat placed by the rig (`Play/Helm`), outside rig camera, seated controls (D-pad reactor, RT burner,
  LT vent, LB ballast, Y hold, X hold mode, left stick target, right stick orbit, RB zoom, B stand). `FAltitudeHold`
  (`Sim/GaspAltitudeHold.h`, owned by `FRigSim`) with modes as table rows (normal, economy). `gasp.Helm.Sit 1|2`.
  The envelope sphere shows only while seated (Steve).
- F11 (merged): `AGaspSky` (`Play/Sky`) places the ammonia deck, water deck and crush-depth haze from F1 at runtime, and
  sets light and fog by altitude. `gasp.Sky.PlaceRig <game m>`, `gasp.Sky.Hide`, `gasp.Sky.LogCost 1`.
- Capture states: empty, deck, vitals, build, rig, helm, sky, dive.
- The game and editor start in `L_Deck`. The rig takes its motion from a rig-motion source; today a scripted one.
  F8 plugs `FRigBuoyancy` in through that interface.
- Run every test with `powershell -ExecutionPolicy Bypass -File tools/run-tests.ps1` (82 tests pass). Exit 0 is a
  pass, 1 a test failure, 2 a build failure or another Unreal process open. `-SkipBuild` and `-Filter` exist.
- Screenshots: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\capture.ps1 -State <name> -Out captures\<name>.png`.
  Add a state with one line in `GaspCaptureStates.cpp`. Captures are git-ignored.
- Atmosphere: `FAtmosphereModel::Get().Sample(altitudeMetres)` in `Source/Gasp/Public/Sim/`; every tunable number
  is in `GaspAtmosphereTuning.h`. The model works in real metres.
- **Vertical scale (Steve, 2026-11-25):** one game metre of altitude stands for about 100 real metres. Convert where
  game code calls the model; don't change the model.
- Visual Studio Community 2022 17.14 is at `F:\VS2022`. Unreal also writes a VS 2026 `.slnx`; ignore it.
- Next up: F12 (HUD, needs a UX spec first) and F13 (failure at crush depth and restart). Not started.
