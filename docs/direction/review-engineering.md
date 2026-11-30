# Engineering review: GASP in Godot

2026-11-30, at `b3210ca`. Part 1 is independent. **Nothing was built or run.** Findings about the old code come from reading it.

**Labels:** **Decided** is Steve's. **Fact** comes from code or official docs. **Idea** is my proposal, including unlabelled advice, rules and limits. **Guess** is an estimate. `.cpp` paths are under `Source/Gasp/Private/`; `.h` paths are under `Source/Gasp/Public/`.

## 1. Understanding

**Decided:** Godot, a 2D or 2.5D side view, and a modular home that flies. Pipes, weight and imbalance are core. Their detail, controls and consequences are open.

The vessel's saved data becomes the centre of the game: walking, building, pipes, balance, art and saves must agree on it. Screen left to right is the old bow-to-stern axis, so the old *pitch* is the tilt we'd see.

Both images show a cutaway vessel. Only the second has a dome, habitable-zone readout and seal percentage. Both look like pixel art, though the direction says painterly storybook. I don't assume any of those, sealed air or sails.

**Main recommendation:** keep one engine-independent vessel record and calculate one limited tilt value from it. First test **leaning the whole view aboard while collision floors stay level**. Use typed GDScript, Godot's own language with declared data types. Rewrite the few useful rules and leave Unreal alone.

## 2. Reuse

### Code audit

| System | Verdict | Keep | Change or leave behind |
|---|---|---|---|
| Weight, centre of mass | **Reuse rules** | Weighted average position (`Sim/GaspBuoyancy.cpp:92-106`); contents count (`Sim/GaspRigSim.cpp:51-71`) | Use two axes and one list |
| Fixed steps | **Reuse rule** | Equal rule steps, with drawing blended between them (`GaspBuoyancy.cpp:277-301`) | Use one clock; four classes copy this loop |
| Buoyancy, tilt | **Adapt / reconsider** | Lean towards the heavy side (`:334-376`) | Hot hydrogen, real air, 100,000 m³ envelope |
| Fluids, pipe graph | **Adapt** | Finding and splitting connections (`Sim/GaspFluids.cpp:565-648`) | Instant mixing, gas chemistry, heat |
| Building | **Adapt** | Part table, clear refusals, snapping, matching ports | Flat deck, Unreal objects |
| Towing | **Adapt** | Pull-only line, breaking, cutting, counting weight once (`Sim/GaspTow.cpp:147-238`) | One wreck, fixed stowage point |
| Heat, atmosphere, engine, altitude hold | **Reconsider** | Tests for limits and conservation | Real-gas model and tuning |
| Player, HUD, sky, tools | **Reconsider code** | Controller checks, captures, benchmark method | Unreal code, 3D assets, old thresholds |

Steve liked pipe placement. Keep the rules that find the nearest free end, require aiming beyond it, and turn the piece to fit (`Play/Build/GaspRigBuildComponent.cpp:202-251`). Ports join only if they meet and face each other (`:367-400`). **Don't port the code:** snapping sets height to zero (`:244`), and every port is 50 cm high (`Play/Build/GaspBuildPieces.h:167-168`). Side-view pipes need to run vertically too.

### Problems to leave behind

1. **Connecting pipes moves weight instantly.** Contents merge at once (`GaspFluids.cpp:545-563`, `:636-648`), and each part's weight becomes its share of total volume (`:497-501`). Connecting a 400 kg tank to an equal empty one 10 m away instantly moves about 200 kg, changing balance by **2,000 kg·m**. A valve first moves gas, then merges networks once pressures match (`:886-941`). **Liquid can jump too.**
2. **A top-heavy vessel can flip.** If its centre of mass is above its centre of lift, damping drops to zero and the angle has no limit (`GaspBuoyancy.cpp:363-374`). The current 30 m-high lift point hides this (`Sim/GaspBuoyancy.h:44-48`).
3. **There are two weight lists.** `AGaspRig` also copies built-piece weights (`GaspRigBuildComponent.cpp:634-647`). Each step searches the main list again for every fluid-carrying load (`GaspRigSim.cpp:103-111`, `GaspBuoyancy.cpp:62-72`), so cost grows roughly with the square of their number.
4. **Player weight can jump.** It updates once per drawn frame, not per rule step, and disappears when the player leaves the deck's bounds (`Play/Rig/GaspRigSimComponent.cpp:406-434`).
5. **Open ends don't leak, and any matching ports join without checking contents.** Removed contents go to a tracking record (`GaspRigBuildComponent.cpp:532-536`). Builders can't remove a frame that others need (`:453-477`), but damage needs its own separation rule.
6. **Salvage can jump.** Securing a wreck replaces its pull with a 450 kg load at a fixed point (`GaspTow.cpp:147-155`). Buoyancy has only one external-force slot (`GaspBuoyancy.h:111-123`).
7. **There's no save system.** I found no save code, and backlog A2 is open.

### Tests

I counted **137 test declarations**; this isn't a new run. Under `Private/Tests/`:

- **Keep the properties:** total weight, load direction and frame-rate independence (`GaspBuoyancyTests.cpp:124-355`); fluid conservation (`GaspFluidTests.cpp:122-274`); snapping, networks and removal (`Play/GaspBuildTests.cpp:177-425`); counting a towed load once (`Play/GaspTowTests.cpp:408-480`).
- **Rewrite expectations** tied to gases, old angles, recovery times and volume shares. One test *requires* volume shares (`GaspFluidTests.cpp:235-263`). Others check that mass isn't lost, not that it stays where the player put it.
- **Not found:** tests for balance jumps, top-heavy vessels, leaks, incompatible contents, damage, separated rooms or saves.

**F20 shows some code can move.** Its script compiles **eight** Sim `.cpp` files, not towing, using a 179-line stand-in for Unreal. Its report says known values matched. It doesn't run the Unreal tests or prove Godot, Linux, saves or Deck speed. Build and player rules still need Unreal. Use old results to check retained rules, not as a reason to keep the simulation.

**Read in full:** buoyancy, fluids, tow and `RigSim` code and headers; buoyancy and fluid tuning; buoyancy tests; build component; build-piece header; rig, motion and rig-simulation component `.cpp` files; hull; engine and altitude-hold `.cpp` files. **In part:** piece table, heat, player movement, piece descriptions, fluid tests, two player tests, one integration test, config, tools and F20. For tow and build tests, I read names and most checks, not all the setup. I read only header excerpts for atmosphere, suit, warnings and input. **Not reviewed:** sky, helm, HUD layout, capture and benchmark code, most other tests, and binary assets.

## 3. Changes

### Pipes, weight and imbalance

**One vessel record:** save **parts** (ID, type, whole-number grid cell, turn or flip, condition, support), **contents** (owner, type, amount), and valve, damage and motion states. Rebuild pipe links from ports; don't save a second graph. Part types define weight, size, supports, ports and lift. Pipes may cross only at clear junctions, or on separate layers if Design wants them.

**Change the record in one action:** test a copy, then apply every change or none. Process saved IDs in order. Rebuild links, supports, weight, art and collision from the result. Optimise only if measurements show it's needed.

**Use one weight list.** For each item, mass **m** is in tonnes at **x, y**. Lift source capacity **l** is in tonnes at **xₗ, yₗ**.

- Weight `W = Σm`; centre of mass `xₘ = Σ(mx)/W`, and the same for `y`.
- Lift `L = Σl`; centre of lift `xₗc = Σ(lxₗ)/L`, and the same for `y`.
- Spare lift `S = L − W`; imbalance `B = W(xₘ − xₗc)` in tonne-metres.

Handle zero weight or lift as clear states. **A balanced vessel can still be too heavy.** Show spare lift and left/right balance separately. Design decides what each one does. Outside forces, such as towing, change lift or turning without becoming cargo.

A replaceable tilt rule can be:

- **Simple:** `tilt = limit × clamp(B / capacity, −1, 1)`. Capacity is above zero and could grow with the vessel. `clamp` keeps the result between −1 and 1.
- **Richer:** `atan((xₘ − xₗc) / height gap)`, then apply a limit. A small or negative gap becomes a clear **top-heavy** state. Towing needs its own tested turning effect.

Use one clock to move smoothly towards the target without overshooting. Keep picture wobble out of the rules.

**Pipes decide where things may flow. Tanks decide where their weight is.** Give pipes no contents, or a small fixed fill. Support:

1. **Connected or not:** easiest, but barely affects balance.
2. **Amounts and limited flow:** gradual transfers from a source to a destination. **Test this first.** Calculate all flows from the same starting amounts. Share limits fairly and never empty or fill a tank too far.
3. **Pressure and heat:** only if they create useful choices players can read.

Connecting pipes never moves contents by itself. Block incompatible types and say why until Design chooses a mixing rule.

| Change | Support (Design chooses the consequence) |
|---|---|
| Cargo, flow | Every item and amount has one owner and place. Save any transfer in progress. Total contents stay the same |
| Player | Compare no weight, smoothed weight or a small limit. Count carried items once; fade weight over a short distance at edges |
| Add or remove a room | Preview weight, lift, lean, support and broken pipes. Confirm as one action. Say where contents go |
| Damage | A broken pipe changes links and leaks. Broken structure becomes separate sections for Design to repair, detach or lose |
| Salvage | Use tow force, then one load at a chosen stowage point. Preview it and smooth the change |
| Incomplete pipe | Mark the open end and say how to fix it. Closed valves and caps don't leak; open ends follow Design's rule |

**The riskiest feedback loop:** cargo slides, moves weight, increases tilt, then slides further. At first, count loose items at fixed storage spots, so sliding is only visual. Real sliding needs friction, a small area with no effect, and limits.

**Tests:** mirror the vessel; compare the totals; split loops; repeatedly edit long or tall vessels; run equal step counts at 20–144 fps; save and compare the next step. **For players,** use the vessel outline to show weight, spare lift, sides and the three biggest causes of imbalance. Before building, say: "Adds 2 t to the left; lean 1° to 4°." Animate only actual flow, name both ends, and use words or icons as well as colour.

### What tilt does

| | **A. Physics tilts the vessel** | **B. Code tilts floors and picture** | **C. Code sets tilt; only the view leans** |
|---|---|---|---|
| Walking, ladders | Sliding and bumps; ladders turn | Predictable slopes, but moving floors need testing | Level floors and ladders; everyone aboard leans in the picture |
| Loose items | Can slide and feed back | Fixed slide rules possible | Visual sliding; real spills need a rule |
| Pipes, building | Turning collision makes placement harder | Convert positions for the turning vessel | Level grid; convert the pointer through the view |
| Collision, docking | Two moving bodies; hardest to predict | Turning doors and edges need care | Simple inside; doors need an inside/outside conversion |
| Camera, travel, comfort | Wobble may cause discomfort | Adjustable, but slopes affect play | Easy to limit; travel can use the tilt value |

**Facts:** Godot physics is [not deterministic](https://docs.godotengine.org/en/4.7/tutorials/physics/physics_introduction.html), so it may not repeat exactly. [`AnimatableBody2D`](https://docs.godotengine.org/en/4.7/classes/class_animatablebody2d.html) supports bodies moved by code. [`CharacterBody2D`](https://docs.godotengine.org/en/4.7/classes/class_characterbody2d.html) has slope and moving-platform settings. They don't prove walking in B feels good.

**Pictures and collision can come apart.** The old visible deck and collision use a smoothed angle (`Play/Rig/GaspRig.cpp:326-338`), but towing doesn't (`GaspTow.cpp:17-38`). Rotating only art, or smoothing pipes and ladders differently, would repeat that mistake.

**Test C first.** Keep interior art, the player, items and collision in one level space. Rotate its **whole view**, not separate sprites. [`Camera2D`](https://docs.godotengine.org/en/4.7/classes/class_camera2d.html) ignores rotation by default, but `ignore_rotation` can change that. Put the sky and HUD on separate [`CanvasLayer`](https://docs.godotengine.org/en/4.7/classes/class_canvaslayer.html)s. This setup is untested. Outside wrecks need their own view and shared position conversion, or they'd lean too. Let players cross, aim out or dock only through marked openings. Level the vessel or align both doors for docking.

**What would change my mind:** use B if slopes or real sliding matter, or C feels fake, *and* B passes the same tests. Drop C if edges, aiming or docking can't line up. Use A only if free physics is central and it passes repeatability tests. Reduce or remove the lean if it causes discomfort.

### Godot approach

**Version: Godot 4.7.2 stable**, released 18 August 2026. The [download archive](https://godotengine.org/download/archive/) lists 4.8 as a release candidate. Check again before starting.

**Location:** put each test in `prototypes/godot-<name>/` on an unmerged branch. An approved game could use `game-godot/`. Never create Godot's project file in the Unreal root. Ignore its `.godot/` cache. Current ignore rules also hide C#'s `*.sln` and Windows C++ `*.dll` files; those choices need narrow, reviewed exceptions. Image rules for Git LFS already exist.

**Scenes and data:** Godot [resources](https://docs.godotengine.org/en/4.7/tutorials/scripting/resources.html) describe part types. Plain data holds the vessel, and a view-builder makes modular room, pipe and collision scenes. Scenes request changes but **never own totals**. One inside/outside setting fades the hull and shows the cutaway without removing collision.

**Character and view:** move the character with code, not physics forces. Test camera zooms for repairs and the whole vessel. Use [`Parallax2D`](https://docs.godotengine.org/en/4.7/tutorials/2d/2d_parallax.html) for backgrounds. Keep C's sky level and test scrolling with a rotated camera. Weather changes one game state, which controls its effects. Start with a few large lights and shadows. 2.5D can use layered art without 3D rooms.

**Input and UI:** give every action a gamepad path, current-device icons and a keyboard path. Use contextual prompts and one build preview, not permanent clutter. Keep menu focus controls separate from game controls.

**Saves and tests:** save a version number. Rebuild links and totals on load. [JSON and binary](https://docs.godotengine.org/en/4.7/tutorials/io/saving_games.html) are options. JSON is easier to inspect, but [loads numbers as floats](https://docs.godotengine.org/en/4.7/classes/class_json.html), so use text IDs and check whole-number grid cells. Store exact integer amounts where practical. Write and check a temporary file, keep the last good save, then replace it. Run core tests [without a window](https://docs.godotengine.org/en/4.7/tutorials/editor/command_line_tutorial.html) and test scenes separately. I haven't chosen a test add-on.

### Language

**Fact:** Godot says [GDScript and C# speeds are broadly similar; C++ is usually faster but slower to develop](https://docs.godotengine.org/en/4.7/about/faq.html).

| Choice | Benefit | Cost |
|---|---|---|
| **Typed GDScript (recommended)** | One editor, quick scene work, plain rules testable without a window | Fewer checks before running |
| **C#** | Stronger checks; core could be tested outside Godot | Needs [extra tools; no Godot 4 web export](https://docs.godotengine.org/en/4.7/tutorials/scripting/c_sharp/c_sharp_basics.html); memory-cleanup pauses need checking |
| **C++ with [GDExtension](https://docs.godotengine.org/en/4.7/engine_details/engine_api/gdextension/what_is_gdextension.html)** | Can use selected Sim code; fastest for heavy work | Windows/Linux builds, extra connection code, harder debugging; F20 isn't ready to plug in |

Rewrite the small set of useful rules first. Store core numbers as 64-bit [`float`](https://docs.godotengine.org/en/4.7/classes/class_float.html), not Godot's usual 32-bit `Vector2`. Choose C# before production if T1 shows repeated errors it would prevent and Steve accepts its limits. Use C++ only for rules still too slow after simple fixes, or detailed fluids that Design needs and the old code passes. Either needs Windows and Linux checks. **Compiling the old code isn't enough reason to move it.**

## 4. Risks

Agree these proposed limits **before testing**. "Large" means three times the biggest first-release vessel. **Meeting every pass condition is a pass; missing any is a fail.**

| Risk | Test | Pass conditions |
|---|---|---|
| **1. Building** | Make 10,000 edits, including undo, damage and removed supports | No lost/duplicate items, bad links or wrong collision; refused edits change nothing |
| **2. Picture/collision mismatch** | At every allowed lean and 20–144 fps, test walking, ladders, edges, aiming and docking | Fixed points within 1 screen pixel; contacts and crossings correct |
| **3. Pipes** | Use random networks, shared pumps, leaks, splits and mixing | No lost contents, jumps on connection, rate-limit breaks or build-order effects |
| **4. Tilt/lift** | Try mirrored, long, tall, towed and near-zero-lift vessels; change inputs suddenly | Limited angle, mirrored result, stable or clear failed state; each weight counted once |
| **5. Saves** | Reload during changes and run 10,000 steps; try old, broken and interrupted saves | Exact record, all changing values within agreed limits; bad saves refused safely; last good save survives |
| **6. Layered art** | On the Deck, show a full cutaway, storm, lights, zoom and scrolling | Meets frame and agreed memory limits; no visible gaps; readable detail |
| **7. Larger vessels** | On the Deck, run a large vessel with art and edits | Meets frame limits; 99% of rule updates ≤3 ms and edits ≤8 ms |

**Fact:** Godot's [image guide](https://docs.godotengine.org/en/4.7/tutorials/assets_pipeline/importing_images.html) says Lossy images don't reduce video memory, while compression that does can damage 2D art. An uncompressed 4096×4096 RGBA image uses **64 MiB**, before smaller copies. Test tiled art and detail by zoom. Godot also says 2D drawing [isn't prepared in advance](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html), so first-use effects may stutter.

**Performance:** keep **40 fps at 1280×800 (25 ms a frame)** and full gamepad support for now. Deck Verified asks for [at least 30 fps at 800p and controller access](https://partner.steamgames.com/doc/steamdeck/compat). **Unreal results can't predict Godot's speed.**

Use a release build on Steve's Deck. Test Linux first, then Windows through Proton. Start with Godot's Compatibility renderer, [usually enough for 2D](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html). Record the build, renderer, system and power settings. Test first use separately, then run home, storm, scrolling, building and large-vessel scenes twice for 10 minutes each. Log frames, CPU, GPU, memory, loading, battery and heat. Run uncapped for cost, then capped at 40 Hz for steadiness.

**Frame pass:** 99% of uncapped frames ≤20 ms; when capped, slowest 1% average ≥38 fps and no post-loading frame over 50 ms. First-use stalls need an agreed limit. Every action works on gamepad, with correct icons. Any miss fails; don't hide it in an average.

## 5. Recommendations

1. Agree rules and limits before code. Keep Unreal unchanged.
2. First test pipe level 2 and tilt C. They aren't final rules.
3. Use Godot 4.7.2 and typed GDScript with a plain-data core.
4. Reuse the rules above, **not the hot-gas simulation or old tuning**.
5. Test before choosing production structure or final art.

**Reversible first step:** if Steve approves it separately, run T1 on its own branch, with fixed data and no art. Keep its report, then delete the branch. Nothing here approves T2, production or a port.

Times are **guesses** for one developer, excluding decisions and review. **Each test needs separate approval.**

| Throwaway test | Question and pass | Agree first | Guess |
|---|---|---|---|
| **T1. Rules, no art** | Can a vessel build, balance, transfer, break and reload correctly? Pass risks 1, 3, 4 and 5 | Parts, lift and balance rules, flow, player weight, damage, support, save limits | 3–5 days |
| **T2. Grey-box tilt** | With the same balance value, compare a gauge, C and B. Pick C only if it passes risk 2, gamepad tasks and comfort, and testers can explain the lean. Prefer B if only B passes; otherwise use the gauge. Choosing needs Steve | Lean, speed, comfort, camera, doors, docking, slopes and testers | 4–6 days after T1 |
| **T3. Art on the Deck** | Do planned art and the large vessel fit? Pass risks 6 and 7, using owned or licensed samples, not the references | Art style, detail, lights, zoom, largest vessel, Deck access and memory | 3–5 days after T1 |

## 6. Dependencies

| Area | Needed |
|---|---|
| **Steve, Game Design** | What weight, lift and tilt do; slopes; player weight; room supports; flow, leaks and mixing; damage; salvage; docking; first-release size |
| **Art** | Painterly or pixel look; joining rooms and pipes; close/far art; layers, lights and size limits |
| **UI/UX** | Simple balance words, causes and fixes; build preview; pipe cues; text, colour and comfort options; controller steps |
| **QA, Production** | Test vessels, old saves, comfort plan, Deck builds, captures, art licences and release limits |

**Suggested order (Guess):**

1. Agree rules, test content and limits. **Everything depends on this.**
2. After approval, run T1.
3. After approval, T2 needs T1's balance value and Design's inside/outside rule.
4. After approval, T3 needs T1 and Art's limits. Its still-vessel checks can overlap T2; leaning and docking checks wait.
5. Compare results. Steve chooses the rules and first-release limits. Plan production, then ask for separate approval to start it.

**For Steve:** *How should imbalance feel first?* **Recommended: the view leans and affects flying or work, but floors stay level.** Or: real slopes; a gauge and effects without a lean; or compare level and sloped floors first. This chooses a test, not a final rule.

**Checks:** I checked these Godot 4.7 pages, the release archive and Steam's page on **2026-11-30**. I didn't check Godot's source or bug list, rotated parallax, add-ons, licences, art quality or performance. I didn't rerun F20 or any tests.

**Independence:** until Part 1 was complete, I didn't open the pivot brief, PM assessment or Game Design review, or use project memory, transcripts, other sessions or shared notes. Listings showed names and file sizes, commit titles and the Game Design session's status. The project-memory index showed one line. The backlog mentioned the assessment. None revealed the restricted reviews' arguments. I treated PM opinions in the required backlog, including those on F20, as opinions.

## Comparison with the PM's assessment

*Part 1 is unchanged since `9d7cf4f`. I haven't read the Game Design review. The PM wrote most of the assessment **before** Steve made pipes, weight and imbalance core. Its opening answers already say balance, the single "lift" number and the still vessel need another look.*

**We agree on:** Godot 4.7.2, typed GDScript, one vessel record, all-or-nothing changes, versioned saves, layered 2D, separate engine projects, throwaway tests, real Deck tests and no bulk port. Easy walking matters too.

**We disagree on:**

- **Balance:** Steve overruled leaving it out of the first version. Test it in T1, before choosing the production structure. One lift number can't show left/right balance.
- **Swaying:** decoration isn't imbalance. Moving only the art could separate feet, ladders and doors from collision. Option C leans the **whole interior view** using calculated tilt. Edges and docking still need testing, with sloped floors as a fallback.
- **Pipes:** one thing per line is a good start. But stored contents affect balance, so test gradual, limited transfers, not just connection.
- **Tests:** test rules before tilt, so we know which caused a failure. "Holds 40 fps" also needs a slow-frame limit. My 10–16 developer days and the PM's two-week limit are guesses with different scopes.
- **Bubble:** putting it at the heart of the game is a design idea for Steve to decide, not an engineering requirement.

**Code claims:**

- **Wrong:** players don't get back what a removed piece holds. Its contents go to a `RemovedSink` record and the piece is destroyed (`GaspRigBuildComponent.cpp:532-543`). A refund would be new.
- **Wrong total:** gameplay `.cpp` files have **10,888** lines, not 10,864. The difference matches the 24-line `GaspPlayGameMode.cpp`.
- **Wrong source:** the linked C++ page doesn't say C++ is more complicated than GDScript or C#. Godot's [FAQ](https://docs.godotengine.org/en/4.7/about/faq.html) supports that point.
- **Correct:** 5,411 simulation lines, 137 tests and their group counts, three content files, 117 rulebook lessons and F20's limits. I didn't recheck GitHub, past sessions, Square One or Next Fest.
- **Out of date:** the 58 physics tests mix old tuning with rules that are now core. Review balance, conservation and frame-rate tests first. Keep their rules, not their old numbers.

**The PM missed:** sudden weight changes from pipes and salvage, unlimited top-heavy tilt, duplicate weight lists, disappearing player weight and unchecked pipe contents. The assessment says it wasn't a line-by-line code review.

**I missed or said less about:** trapped players, moving the sky past a still vessel, stopping wrecks before boarding, comparing art styles and production time, camera jumps, saving failed layouts, and example saves for every shared format. Next Fest and the wider game loop were outside this review.

**What I'd change now:**

1. Use `godot/` if a real project is approved. Keep prototypes separate.
2. Keep the vessel near the world centre and move the outside past it. Stop wrecks before boarding. **Show imbalance separately.** Check aiming and docking with this setup.
3. Start with **one named resource per pipe line** and reject the wrong contents. Keep limited flow.
4. Keep T1's 10,000 rule edits. Add the PM's 200 **live-scene** edits to T2, with a player, carried items, blocked exits and save/reload. Save every failed layout.
5. Make T3 compare one scene in both art styles and record the time to make and change each.

**My recommendation hasn't changed:** rewrite the useful rules, test gradual weight changes, then compare option C with sloped floors. None of this is approved.
