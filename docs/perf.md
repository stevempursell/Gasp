# Performance and the Steam Deck

> **Out of date (2026-11-30).** This is from the old Unreal first-person game, kept as a record. GASP is now a Godot
> side-view game: follow [Steve's Godot direction](direction/2026-11-30-godot-direction.md) and the newest notes in
> `docs/direction/`.

Backlog F14. This page holds the Deck graphics profile, the benchmark, and the frame times measured so far.

**The Deck holds 40 fps** on every scene of the benchmark (Steve's run, 2026-11-27; see "Steam Deck" below). The
PC numbers further down ran on the development PC (GTX 1060 6 GB, Ryzen 5 5600X, 32 GB) at 1280×800 with the Deck's
settings; they show what each scene costs and where the time goes.

## The Deck profile

There are two graphics profiles: **Normal** (the project's own settings, Epic scalability) and **Deck**. Deck is on
when:

1. `-deck` is on the command line (`-nodeck` forces Normal and wins over everything else); or
2. the environment variable `SteamDeck` is `1`. Steam sets it for every game it starts on a Steam Deck, and Proton
   passes it through to a Windows build; or
3. failing both, the game runs under Proton (Wine's `ntdll.dll` exports `wine_get_version`) on a 1280×800 screen.

In a running game, `gasp.Deck 1` switches to Deck, `gasp.Deck 0` back to Normal, and `gasp.Deck` alone prints which is on
and why. The profile is applied once the engine is up and before the first map loads. Applied later, the sun keeps
the shadow setup it was created with and casts no shadow at all until the map reloads.

What Deck sets (code: `Source/Gasp/Private/Play/Perf/GaspDeckProfile.cpp`):

| Setting | Deck | Normal on this PC | Why |
|---|---|---|---|
| Scalability | view distance 2, anti-aliasing 1, shadows 1, global illumination 0, reflections 0, post-process 1, textures 2, effects 1, foliage 1, shading 1, landscape 1, resolution 100% | all 3 (Epic), 100% | medium for the Deck's GPU; high textures, since the Deck has 16 GB shared |
| `r.DynamicGlobalIlluminationMethod` | 0 (no Lumen) | 0 | the brief: Lumen off on the Deck. The sky light gives the ambient light |
| `r.ReflectionMethod` | 0 (none) | 2 (screen-space) | nothing in the float test is shiny |
| `r.Shadow.Virtual.Enable` | 0 (cascaded shadow maps) | 1 (virtual shadow maps) | virtual shadow maps cost about 0.9 ms on the 1060 |
| `r.Shadow.CSM.MaxCascades` | 3 | 10 | medium shadows have one cascade, which leaves the deck with no sun shadows at all |
| `r.AntiAliasingMethod` | 2 (TAA) | 4 (TSR) | TSR costs about 2.1 ms on the 1060 at 1280×800; TAA 0.2 ms |
| `r.SkylightIntensityMultiplier` | 1.0 | 1.0 | low GI drops it to 0.8; kept at 1.0 so the deck still reads |
| `r.SkyLight.RealTimeReflectionCapture.TimeSlice` | 1 | 0 | spreads the sky light's live capture over several frames |
| `t.MaxFPS` | 40 | 0 (none) | the frame cap; see the target below |

**The lighting fallback** is what the game already uses: the moving sun with its altitude colour and strength, the sky
light's live capture of the sky, the height fog and the sky atmosphere, all set by altitude by `AGaspSky`. At Deck
settings the sky's decks, the haze and the darkening with depth look the same as on the PC; shadows on the deck are
softer (`captures/f14-compare-*.png`, made with `tools/capture.ps1 -State <name> -Deck`).

**Finding: the game has never run Lumen.** The project never turned it on, and the engine's own default for
`r.DynamicGlobalIlluminationMethod` is 0. So on the PC "Normal" means no Lumen too, and every capture so far was taken
without it. The Deck profile still sets it off, so the Deck stays off if the PC turns Lumen on later. Turning it on for
the PC changes the look and costs GPU time; that is a choice for Steve and Art, not part of F14.

### The frame-rate target: 40 fps, locked

Recommended: **40 fps locked**, with 30 fps locked as the fallback if the Deck misses it.

- The Deck's screen can run at 40 Hz (Quick Access → Performance → refresh rate), so 40 fps paces evenly at a
  frame every 25 ms. 40 feels noticeably smoother than 30 when turning the camera, for a third less battery than 60.
- The measured cost leaves room for it. At Deck settings the heaviest scene needs about 3.0 ms of GPU and 1.3 ms of game
  thread on the PC. Valve's published figures put the Deck's GPU at about 1.6 TFLOPS against the 1060's 4.4, and its CPU
  well below the 5600X. Guessing generously at three times the GPU time and three times the game thread (a guess,
  not a measurement), the Deck would need about 9 ms and 4 ms, well inside 25 ms.
- 30 fps is Valve's floor for Deck Verified and stays the fallback.

The cap is `GaspDeck::DeckMaxFps`. If the game runs at 40 fps on a 60 Hz screen, frames pace unevenly; the Deck test
asks Steve to set the screen to 40 Hz.

## The benchmark

`-GaspBench` on the command line plays a fixed route through the heavy scenes, measures each, writes a CSV and a
text summary, and quits. **Never `-benchmark`:** that is the engine's own switch, which fixes the time step at 1/30 s
a frame and ignores the frame cap. The game refuses to run the route with it.

The route (`GaspBench::GetRoute()` in `Source/Gasp/Private/Play/Perf/GaspBenchmark.cpp`). Each scene loads `L_Deck`
afresh, runs its setup commands (reused from the capture states, with the debug readout off and the helm's controls
card skipped), points the player's view, warms up for 6 s and measures for 15 s of real time. Durations are in
seconds, not frames, and views are fixed, so the route is the same at any frame rate.

| Scene | What it shows | Setup |
|---|---|---|
| `deck-plant` | on the deck of the flying rig with a small plant built | `gasp.Rig.Demo 1` |
| `helm-sky` | the outside rig camera at the helm with the sky's decks and haze, altitude hold on | `gasp.Helm.View -15,35; gasp.Helm.Sit 2` |
| `dive-crush` | at the helm, held 40 m above crush depth, hull warnings up | `gasp.Helm.Sit 1; gasp.Rig.Dive 40 0` |
| `tow` | at the helm, 10 minutes into towing the wreck | `gasp.Helm.View 3,0; gasp.Helm.Sit 1; gasp.Tow.Demo 600` |
| `build-wheel` | building on the deck with the wheel held open | `gasp.Rig.HoldTime 5; gasp.Build.Demo 1` |

Options: `-BenchOut=<folder>` (default `<game>/Gasp/Saved/Benchmark`), `-BenchUncapped` (no frame cap, to see the
headroom), `-BenchProfileGpu` (after each scene's measured window, one `profilegpu` into the log).

Files: `bench-<date>-<profile>[-uncapped].csv` and `.txt`. CSV columns: `scene, profile, width, height, max_fps,
frames, seconds, avg_ms, avg_fps, low1_fps, worst_ms, game_ms, render_ms, gpu_ms, rhi_ms`. The 1% low is the frame
rate over the slowest 1% of frames.

On the PC: `powershell -NoProfile -ExecutionPolicy Bypass -File tools\bench.ps1 -Profile deck` (or `normal`, add
`-Uncapped`, or `-Exe <packaged Gasp.exe>`). Results go to `benchmarks\` (git-ignored).

Reading the numbers:
- **GPU time is the cost to watch.** With a frame cap the GPU idles and clocks down, so its time per frame reads high
  (5–6 ms capped against 3 ms uncapped below). Use an uncapped run for costs and a capped run for "does it hold".
- The render-thread time includes waiting for the GPU, so uncapped it is close to the frame time.

## PC baseline (2026-11-26)

GTX 1060 6 GB, Ryzen 5 5600X, Windows 11, D3D12, the editor build running the game (`UnrealEditor.exe -game`,
Development), 1280×800 window. Averages in milliseconds.

**Deck profile, capped at 40 fps** (does it hold?):

| Scene | avg fps | 1% low | worst ms | game ms | GPU ms (capped, reads high) |
|---|---|---|---|---|---|
| deck-plant | 40.0 | 39.3 | 25.5 | 1.60 | 5.48 |
| helm-sky | 40.0 | 39.3 | 25.5 | 1.48 | 6.10 |
| dive-crush | 40.0 | 39.1 | 25.9 | 1.39 | 6.29 |
| tow | 40.0 | 39.2 | 25.7 | 1.52 | 5.87 |
| build-wheel | 40.0 | 39.3 | 25.5 | 1.37 | 5.24 |

**Deck profile, uncapped** (what it costs):

| Scene | avg fps | 1% low | worst ms | frame ms | game ms | GPU ms |
|---|---|---|---|---|---|---|
| deck-plant | 269.5 | 222.1 | 4.97 | 3.71 | 1.32 | 2.94 |
| helm-sky | 264.7 | 215.1 | 5.07 | 3.78 | 1.04 | 3.01 |
| dive-crush | 263.3 | 215.7 | 5.02 | 3.80 | 1.04 | 3.02 |
| tow | 264.1 | 216.9 | 4.83 | 3.79 | 1.32 | 2.99 |
| build-wheel | 277.6 | 224.1 | 4.99 | 3.60 | 1.09 | 2.82 |

**Normal profile** (Epic, TSR, virtual shadow maps; no cap):

| Scene | avg fps | 1% low | worst ms | frame ms | game ms | GPU ms |
|---|---|---|---|---|---|---|
| deck-plant | 151.9 | 135.8 | 7.58 | 6.58 | 1.42 | 5.81 |
| helm-sky | 158.5 | 140.1 | 7.51 | 6.31 | 1.19 | 5.52 |
| dive-crush | 158.5 | 140.5 | 7.45 | 6.31 | 1.17 | 5.52 |
| tow | 159.6 | 140.9 | 7.35 | 6.27 | 1.41 | 5.47 |
| build-wheel | 152.2 | 132.9 | 7.83 | 6.57 | 1.21 | 5.77 |

The Deck profile halves the GPU time. The game thread is about 1.0–1.4 ms either way; the tow and the plant add about
0.3 ms of simulation (F3's fluid step and F10's line).

**The packaged build** (`F:\Builds\gasp-f14`, Development, run with `Gasp.exe -GaspBench -deck`) matches the editor
build within noise: capped, every scene held 40.0 fps with a 1% low of 39.2–39.4; uncapped, GPU 2.83–3.03 ms and game
thread 0.87–1.07 ms.

### Where the GPU time goes

From `profilegpu` (`-BenchProfileGpu`), one frame each, the 1060 at 1280×800. Inclusive times in milliseconds.

| Pass | Deck: deck-plant | Deck: helm-sky | Normal: deck-plant | Normal: helm-sky |
|---|---|---|---|---|
| Whole frame | 2.9 | 3.2 | 5.7 | 5.7 |
| Anti-aliasing (Deck TAA, Normal TSR) | 0.25 | 0.22 | 2.04 | 2.15 |
| Ambient occlusion (two passes) | 0.63 | 0.83 | 0.64 | 0.74 |
| Shadows (Normal: virtual shadow maps, marking, depths and projection) | 0.18 | under 0.12 | 1.14 | 0.66 |
| Sky planes (translucency, seen from the helm) | – | 0.48 | – | 0.48 |
| Motion blur | 0.25 | 0.22 | 0.25 | 0.22 |
| Sky light and reflection environment | 0.16 | under 0.12 | 0.16 | under 0.12 |

The costliest items at Deck settings are ambient occlusion (about a quarter of the frame), the sky planes from the
helm (about a sixth), then TAA and motion blur. TSR and virtual shadow maps, the two biggest costs at Normal, are gone.
The HUD and everything else are each under 0.1 ms.


## Steam Deck (2026-11-27)

Steve's Steam Deck, AMD Custom APU 0405 (VANGOGH), under Proton, D3D12, 1280×800, the Development build copied to
`/home/deck/Downloads/Windows/`. The Deck profile switched on by itself (`SteamDeck=1` in the environment). Two full
runs of `-GaspBench`, capped at 40 fps. Averages in milliseconds; the raw files and logs are in
`F:\Builds\gasp-f14-results\deck-2026-11-27\`.

| Scene | avg fps | 1% low (run 1 / run 2) | worst ms (run 1 / run 2) | game ms | render ms | GPU ms (capped, reads high) |
|---|---|---|---|---|---|---|
| deck-plant | 40.0 | 38.8 / 36.3 | 25.9 / 32.4 | 3.5 | 5.4 | 9.1 |
| helm-sky | 40.0 | 38.8 / 38.9 | 26.0 / 25.9 | 3.2–3.3 | 5.3–5.5 | 11.5 |
| dive-crush | 40.0 | 38.5 / 39.0 | 26.4 / 25.7 | 3.2–3.5 | 5.3–5.5 | 11.4–11.5 |
| tow | 40.0 | 38.9 / 39.0 | 25.9 / 25.8 | 3.5 | 5.7 | 10.5–10.6 |
| build-wheel | 40.0 | 39.2 / 38.8 | 25.8 / 26.2 | 3.2–3.3 | 5.4–5.6 | 8.7 |

What it says:
- **The 40 fps target holds.** Every scene ran at 40.0 fps in both runs. Nine of the ten scene runs kept a 1% low of
  38.5 or more.
- **One miss:** the second run's `deck-plant` had a 1% low of 36.3 from a single 32 ms frame. It was not a shader
  stall: the 25 shader pipelines the game had not prepared ahead were all made while the map loaded, before the
  warm-up. The first run of the same scene was clean, so it reads as a one-off hitch. Watch for it in later runs.
- **Headroom:** the heaviest scene's GPU time is 11.5 ms of the 25 ms frame, and that is with the cap on, where the
  GPU clocks down and its time reads high. The real cost is lower; an uncapped run (`-BenchUncapped`) would show it.
  Capped against capped, the Deck's GPU time is about 1.8 times the 1060's.
- **The game thread** takes 3.2–3.5 ms, about 2.5 times the PC's. Plenty of room.
- **The logs are clean:** no errors in either full run. The PC's 24 "failed to create compute pipeline" errors (F15)
  do not happen on the Deck.
- A first launch, before these two, stopped during the `tow` scene with nothing in the log; most likely it was
  closed by hand.
## What to cut first if the Deck misses 40

In order, cheapest look first. Savings are from `profilegpu` at Deck settings on the 1060; on the Deck each will be
bigger in milliseconds.

1. **Motion blur off** (`r.MotionBlurQuality 0`): about 0.2 ms (the blur and its velocity pass). The rig moves slowly;
   little is lost.
2. **Ambient occlusion down or off** (`r.AmbientOcclusionLevels 1`, or `0`): up to 0.7 ms, the biggest single pass.
   Off loses the contact darkening under machines.
3. **Fewer sky slices** (`GaspSkyTuning` slice counts): the translucent sky planes cost about 0.6 ms from the helm.
   Fewer, thicker slices, or opaque decks seen from above. Needs Art's eye.
4. **Render at 83% and upscale** (`r.ScreenPercentage 83` with TAA): about a third fewer pixels for every
   full-screen pass. Softer image.
5. **Drop to 30 fps** (`GaspDeck::DeckMaxFps = 30`): the fallback target.

If the game thread is the problem instead (the CSV's `game_ms` near 25), the first suspects are the rig simulation's
fixed steps (F3 fluids at 0.37 µs per volume per step, the tow line) and the HUD's text layout.

## Not measured yet

- The Deck uncapped (its true GPU cost per scene), and the Deck's GPU passes (`-BenchProfileGpu`).
- A packaged Shipping build (only Development was packaged; the launcher engine has no Test configuration for games).
- Long play: memory growth, hitches from garbage collection, battery drain.
- Shader compile hitches on first play under Proton (the warm-up absorbs most; a second run shows the steady state).
