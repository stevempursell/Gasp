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

## Current state (2026-11-27)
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
- F13 (merged): `FHullWatch` (`Sim/GaspHull.h`, owned by `FRigSim`) ends the run on the first step below crush depth;
  creaks from 400 m above it, groans in the last 150 m (log lines for now). `UGaspRunSubsystem` (`Play/Run`) is the one
  path for deaths and the end of the run (`OnPlayerDied`, `OnRunEnded`); suit deaths still respawn at the clip. End
  screen `Play/UI/GaspEndScreen`; Restart reloads the map. `gasp.Rig.Dive <m above crush> <m/s down>`.
- F10 (merged): `FTowLine` (`Sim/GaspTow.h`, a pull-only spring-damper stepped through `FRigSim`'s step hook), wreck
  (`Play/Tow/GaspWreck`, 2.5 t, sinks under a torn canopy) and `UGaspTowComponent` on the rig. At the helm: A grapple,
  D-pad right reel, D-pad left cut. Securing brings 450 kg aboard as salvage; the frame is cut loose (Steve).
  `gasp.Tow.Spawn|Fire|Reel 0|1|Cut|Status|Demo <s>`, `gasp.Helm.View <pitch>,<yaw>`.
- F12 (merged): the HUD, a Canvas HUD drawn from a layout model (`Play/UI/GaspHudLayout`, `GaspHudStyle`,
  `GaspHudWarnings`), built from `docs/ux/hud-spec.md` (frames in `docs/ux/frames/`; `node docs/ux/frames/src/build-frames.mjs`
  redraws them). Danger is a 3 px `#E5483B` border, not a plate (Steve). Roboto, Slate size = pixel size × 0.75, UI scale
  1.0 at 800 px high. View shows the helm controls card. `gasp.Hud.Show 0` hides it; `capture.ps1 -Clean` takes any state
  with the HUD and debug text off.
- Capture states: empty, deck, vitals, build, rig, helm, sky, dive, crush, ended, tow, hud-walk, hud-warnings,
  hud-wheel, hud-helm, hud-helm-debug, hud-dive.
- The game and editor start in `L_Deck`. The rig takes its motion from a rig-motion source; today a scripted one.
  F8 plugs `FRigBuoyancy` in through that interface.
- Run every test with `powershell -ExecutionPolicy Bypass -File tools/run-tests.ps1` (137 tests pass). Exit 0 is a
  pass, 1 a test failure, 2 a build failure or another Unreal process open. `-SkipBuild` and `-Filter` exist.
- Screenshots: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\capture.ps1 -State <name> -Out captures\<name>.png`.
  Add a state with one line in `GaspCaptureStates.cpp`. Captures are git-ignored.
- Atmosphere: `FAtmosphereModel::Get().Sample(altitudeMetres)` in `Source/Gasp/Public/Sim/`; every tunable number
  is in `GaspAtmosphereTuning.h`. The model works in real metres.
- **Vertical scale (Steve, 2026-11-25):** one game metre of altitude stands for about 100 real metres. Convert where
  game code calls the model; don't change the model.
- Visual Studio Community 2022 17.14 is at `F:\VS2022`. Unreal also writes a VS 2026 `.slnx`; ignore it.
- Deck graphics profile (F14): `Play/Perf/GaspDeckProfile`, on by itself on a Deck; `-deck`, `-nodeck`, `gasp.Deck 0|1`.
  Benchmark: `-GaspBench` (never `-benchmark`), or `tools\bench.ps1 -Profile deck|normal [-Uncapped]`; see `docs/perf.md` (the Deck holds 40 fps on every scene, 2026-11-27).
  `capture.ps1 -Deck` takes a state with the Deck profile. The game has never run Lumen, on the PC either.
- Keyboard and mouse (F16): every gamepad action also has a key; `GaspInputDevice` tracks the last device used and the
  HUD follows it. `gasp.Input.Device gamepad|keyboard|auto`, `gasp.Input.MouseSensitivity`, `gasp.Input.InvertMouseY`.
  Capture states `hud-walk-keys`, `hud-wheel-keys`, `hud-helm-keys`; the other `hud-*` states hold the gamepad.
- Packaging: `tools\package.ps1 -Out F:\Builds\<name>` makes a Development build with the Visual C++ runtime next to
  the game (the Deck under Proton needs it). Builds stay outside git.
- Playtest fixes (F17): the old `DefaultInput.ini` mouse-axis sensitivity stays at 1 (Enhanced Input applies it); `Gasp.Play.Input.MousePath` proves mouse speed through the real input path. Tab, F1 or View holds the on-foot controls card (`gasp.Hud.ShowControls 1` for captures: `hud-foot-card`, `hud-foot-card-keys`, `hud-walk-beside`). Canister use follows the crosshair.
- Clarity (F18): `Gasp.Play.Input.GamepadPath` tests every stick direction; `gasp.Input.InvertGamepadY`; cloud wisps and drifting decks (`Play/Sky/GaspSkyMotion`); weight and spare lift on the helm panel; every piece describes itself (`Play/Build/GaspPieceInfo.h`).
- Engines (F19): `FRigEngine` in `Sim/GaspEngine.h` (tuning in `GaspEngineTuning.h`), CH4 + 2 O2 turning a propeller; CO2 is a gas; a methane separator part; `gasp.Rig.EngineDemo 1` (that rig is about 2 t too heavy to fly, by Steve's choice: the engine is earned later). Helm: L3 or T throttle up, G down, left stick sideways or A and D steer.
- Next up: nothing. On 2026-11-30 Steve chose Godot with a side view (`docs/direction/2026-11-30-godot-direction.md`). The Unreal notes here are kept as a record. **The rules test is on the shelf.** Build only the small playable ship in `docs/direction/playable.md`, on its own branch. Fun comes first. To understand the game, start with `docs/direction/how-it-plays.md`. Don't build anything else.
