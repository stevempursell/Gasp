# The playable ship: one whole trip

This is the first full trip from [the brief](../../docs/direction/playable.md). **Spot** a wreck, **dive** for heat,
**choose** what gets it, **climb** and bring the boiler home, then **fix** it. After that, **choose** your next trip.
It's a rough version to play and change.

## Play
Run this in PowerShell from the main project folder:

```powershell
powershell -ExecutionPolicy Bypass -File prototypes\playable-ship\play.ps1
```

You can also run `play.ps1` from anywhere if you use its full path. It uses the copy of Godot 4.7.2 in your Downloads
folder. Screen sync is off because Godot runs at about 6 frames a second with it on here. The game is limited to 120
frames a second, so it doesn't run the graphics card flat out.

## Controls
| | Keyboard and mouse | Xbox controller | PlayStation controller |
|---|---|---|---|
| Move, or move the boiler | A and D | Left stick or D-pad | Left stick or D-pad |
| Climb | W and S | Left stick or D-pad | Left stick or D-pad |
| Use (Dive and Rise, valves, winch) | E | Y | Triangle |
| Second choice, or let go of the winch | Q | B | Circle |
| Jump | Space | A | Cross |
| Grab cargo (hold) | Left mouse button | RT or RB | R2 or R1 |
| Tie down or untie cargo (hold) | Right mouse button | X | Square |
| Start again | R | View | Create |
| Menu | Esc | Menu | Options |

The arrow keys also move and climb. The menu has the **steady view**, which keeps the ship level while the sky tips. You
can also turn the sound off there.

## What you can see
- **Height chart (left):** the yellow marker is you. The ghost ship shows how high you'd get if you pressed Rise now,
  with the valves as they are. In the storm, it goes up, then drops if you go too deep.
- **Tank (in the hull):** the flag shows how much heat your goal will use. The bright part past it is spare. If there's
  no bright part, you don't have enough, or it'll be close.
- **Balloons:** they swell and glow with heat, and sag without it.
- **Pipes and valves:** bright beads show which way heat is moving. When a valve is open, its handle follows the pipe.
  When it's shut, the handle crosses the pipe and you'll see an X.

## Your choices
- **When to leave the storm:** leave early and you may not reach the wreck. Stay too long and the climb uses up some of
  your heat. The deeper you go, the more it takes to climb back.
- **Which valves to open:** Dive moves heat from open balloons into the tank. A balloon that's shut off keeps its heat,
  so you don't sink as far, but the ship tips and the scoop catches less. Rise sends heat back out, shared between
  everything that's open. The workshop only gets heat during Rise.
- **Where to put the boiler:**
  - **Workshop roof:** takes the least heat to fix, but tips the ship left.
  - **Middle:** keeps the ship level, but takes the most heat to fix.
  - **By the scoop:** gathers more heat once it's fixed, but tips the ship towards the gap.

  Before your next dive, try shutting off the balloon on the heavy side. It can balance the ship. You can move the
  boiler until it's fixed.
- **What to do next:** go to the new wreck now, or dive for more heat first. The trip ends once you choose.

**You can always recover.** If you sink into the storm, the scoop will gather more heat. Your safety line pulls you back
if you fall. Cargo can be lost for good, but you can always finish the trip without it.

## Change how it feels
Most speeds, weights, heat amounts and timings are in `tuning.gd`. `flight.gd` works out heat, height and lean. Each kind
of crate is at the top of `crate.gd`, and the starting cargo is at the top of `main.gd`.

## Quick checks
These commands use the `_console.exe` version of Godot:
- `--headless --fixed-fps 60 --path prototypes\playable-ship -- --check` plays four different trips. Three use the
  keyboard and mouse, and one uses a controller. It also tries recovering from bad situations.
- `--disable-vsync --fixed-fps 60 --path prototypes\playable-ship -- --demo=good` plays one trip and saves pictures in
  `captures/`, which Git ignores. You can also use `level`, `poor`, `greedy` or `steady`.
