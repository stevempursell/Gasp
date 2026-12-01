# The tipping deck

The first part of [the playable ship](../../docs/direction/playable.md): a deck that tips, with crates that slide. This
is a rough version to play and change.

## Play
In PowerShell, from the main project folder:

```powershell
powershell -ExecutionPolicy Bypass -File prototypes\playable-ship\play.ps1
```

You can run `play.ps1` from any folder if you use its full path. It uses the copy of Godot 4.7.2 in your Downloads
folder.

## Controls
| | Keyboard and mouse | Xbox controller | PlayStation controller |
|---|---|---|---|
| Move | A and D | Left stick or D-pad | Left stick or D-pad |
| Climb | W and S | Left stick or D-pad | Left stick or D-pad |
| Jump | Space | A | Cross |
| Grab a crate, or dive for one (hold) | Left mouse button | RT or RB | R2 or R1 |
| Tie or untie (hold) | Right mouse button | X | Square |
| Pull the lever | E | Y | Triangle |
| Start again | R | View | Create |
| Menu | Esc | Menu | Options |

The arrow keys also move and climb. The menu has the **steady view**, which keeps the ship level while the sky tips, and
a sound switch.

## What to try
- **Pull the lever** and watch the big weight roll to one side. The ship leans until the machine pulls the weight back
  to the middle. The first pull tips the ship towards the gap. The next one tips it the other way.
- **You have three ropes for seven crates.** Crates tremble before they slide. Which ones will you save?
- **Hold on to a crate** until the deck is level again. Watch out for the ones sliding down behind you.
- **If a crate goes overboard, jump after it!** Hold grab and you'll dive for it. Your safety line will pull you back,
  along with anything you're holding.
- **Pull the lever early** to bring the weight back sooner. It's a long run back uphill.

## Change how it feels
The main speeds, weights and timing are in `tuning.gd`. Each crate's size, weight and how long it trembles are at the
top of `crate.gd`. Where the crates start is at the top of `main.gd`.

## Quick checks
These commands use the `_console.exe` version of Godot:
- `--headless --fixed-fps 60 --path prototypes\playable-ship -- --check` tries the controls, climbing, sliding, rescues
  and restart.
- `--fixed-fps 60 --path prototypes\playable-ship -- --demo=show` plays a scramble and saves pictures in `captures/`,
  which Git ignores.
