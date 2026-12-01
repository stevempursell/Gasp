# The playable ship: fly it yourself

This is the second version of [the playable ship](../../docs/direction/playable.md). **Spot** a wreck, **dive** for
heat, **get out** before the storm wrecks the ship, **climb** and bring the boiler home, then **connect** it with pipe.
After that, **choose** where to go next. It's a rough version to play and change.

## Play
Run this in PowerShell from the main project folder:

```powershell
powershell -ExecutionPolicy Bypass -File prototypes\playable-ship\play.ps1
```

You can also run `play.ps1` from anywhere if you use its full path. It uses the copy of Godot 4.7.2 in your Downloads
folder. Screen sync is off because Godot runs at about 6 frames a second with it on here. The game is limited to 120
frames a second, so it doesn't run the graphics card flat out.

## Controls
The bar at the bottom of the screen shows the main controls for what you're doing, and changes when you take the wheel
or use the winch. Prompts show the rest.

| Walking | Keyboard and mouse | Xbox controller | PlayStation controller |
|---|---|---|---|
| Move | A and D | Left stick or D-pad | Left stick or D-pad |
| Climb | W and S | Left stick or D-pad | Left stick or D-pad |
| Jump | Space | A | Cross |
| Use | E | Y | Triangle |
| Second choice | Q | B | Circle |
| Fit a part or lay pipe (hold) | F | LB | L1 |
| Take back the last piece of pipe (hold) | G | LT | L2 |
| Grab cargo (hold) | Left mouse button | RT or RB | R2 or R1 |
| Tie down or untie cargo (hold) | Right mouse button | X | Square |
| Start again | R | View | Create |
| Menu | Esc | Menu | Options |

| At the wheel | Keyboard | Controller |
|---|---|---|
| Up and down, keeping the balance you've set | W and S | Left stick or D-pad |
| Change the speed, left or right | A and D | Left stick or D-pad |
| Let go | E or Q | Y or B (Triangle or Circle) |

The arrow keys also move, climb and steer. The menu has the **steady view**, which keeps the ship level while the sky
tips. You can also turn the sound off there.

## What you can do
- **The wheel:** the ship keeps its speed when you let go. The bar at the top shows how fast it's going and which way.
  The pointer on it shows the speed you've set. The propeller uses a little heat, and without any, the ship coasts to a
  stop. To turn around, it has to stop first.
- **The cranks:** there's one for each balloon's burner. On each dial, the needle is where you've set it, and the orange
  part is how hot the balloon is now. If one side's heavy, turn that side up, or turn the other side down. That also
  makes the whole ship rise or sink.
- **The tank:** this is where the scoop puts heat. Pipes take the heat from here to the burners, propeller and workshop.
  If there isn't enough for all of them, they share it. When the tank's full, extra heat goes out of the vent. The
  workshop's valve is beside the tank.
- **The scoop:** lower it, then go back to the wheel and fly it through a glowing current. It slows the ship and makes it
  slower to answer. Deeper currents have more heat, but they're near worse weather. The lowest clouds always have some
  heat, and rough patches stay above the very bottom.
- **Rough patches:** these are the dark, spinning clouds. A pale rim marks their edge. An arrow points to any you might
  hit that are off the screen. Going faster, going deeper or leaving the scoop out makes a hit worse. If you stay in one
  too long, something breaks. At most two things can be broken at once. After something breaks or
  you fit a new part, nothing else can break for a little while. More hits don't make broken parts worse.
- **Broken parts:** they still work, but much worse, until you replace them. A spanner marks each one. A card says what
  it's doing to the ship and where to fit a new one.
  - **Pipe:** only about a third of the heat sent through it arrives. The rest sprays out, but only while heat's moving.
    That includes heat S sends back to the tank. If the boiler's outside pipe breaks, the boiler only helps a little,
    and a bit of the heat going to the balloons sprays out.
  - **Burner:** it uses about three times the heat for the same lift. The crank still works.
  - **Propeller:** it's about a third as fast and uses three times the heat.
  - **Scoop:** it gathers about a quarter as much.
- **Fixing things:** make pipe or a new part at the workbench, then take it to the broken part and hold Fix. You pick up
  finished pieces when you're at the bench, and they go on your back. With one thing broken, you may be able to limp
  through a trip. With two, you may not reach the wreck. If damage is the only thing stopping you, the note by the ghost
  ship tells you. If the boiler's pipe breaks, replace the broken piece before you take any of it apart.
- **Finding the wreck:** follow the beacon. Its bars fill up and its pulses speed up as you get closer. Stop with the wreck
  between the corner marks on the right side of the ship, then use the winch. If you drift away, go back and try again.
- **The boiler:** choose where it goes, then choose its pipe's route at the tank. Both prompts say how many pieces that
  route needs. The outside route is shorter, but storms can break it. Pieces go in order, starting at the tank. You can
  take back the last one, or switch routes until the boiler's connected. You won't lose any pipe.

  | Boiler spot | Outside | Inside | What it does |
  |---|---|---|---|
  | Workshop roof | 4 | 6 | Needs the least pipe, but tips you left |
  | Middle | 8 | 10 | Keeps you level, but needs the most pipe, because it has to go around the iron keel |
  | By the scoop | 6 | 9 | Gathers more heat, but tips you towards the gap |

- **What's next:** once the boiler's working, take the wheel and fly towards the new beacon, or dive. Whichever way you
  fly fills up its bar, and the trip ends when one is full.

On the height chart, the yellow marker is you. The yellow line is where you'll level off, and only shows when it isn't
close to your height. The ghost ship shows how high your heat could take you by the time you reach the beacon. It allows
for the balloons cooling, the propeller and broken parts, but not for storms. You want the ghost above the
wreck's mark.

**You can always recover.** Even with no heat and everything broken, the ship slowly gains heat. Steer down to the
glowing clouds at the bottom, lower the scoop and turn both balloons down so the tank can fill. If the propeller's
running, stop it. The quickest fix is to open the workshop's valve, then replace its pipe, the scoop's pipe and the
scoop. If you don't replace anything, fill the balloons until you're near the top of those clouds, fill the tank again,
then climb out. Your safety line pulls you back if you fall. Cargo can be
lost for good, but you can always finish the trip without it.

## Change how it feels
Most speeds, weights, heat amounts and timings are in `tuning.gd`. It's also where you'll find:
- **The tanks:** `TANKS` has the ship's tank and the bigger one on the next wreck. `START_TANK_KIND` is the one the ship
  starts with.
- **The weather:** `CURRENTS` and `PATCHES` list where each one starts and how it drifts. Nothing's random, so the weather
  is always the same when a trip starts.
- **Damage and repairs:** `BROKEN_PIPE`, `BROKEN_BURNER`, `BROKEN_SCOOP`, `BROKEN_PROPELLER` and `PROPELLER_WASTE` set how
  bad each broken part is. `BROKEN_BOILER_PIPE` and `BOILER_SPRAY` do the same for the boiler's pipe. `BOTH_BROKEN` is for
  a broken pipe that leads to another broken part: the weaker one counts in full, and the other only makes it slightly
  worse. If both counted in full, a badly damaged ship could never recover. The other settings are `MOST_BROKEN` (0 turns
  damage off), `SAFE_TIME`, `BREAKS_AT`, and the costs of pipe and parts.
- **Pipe routes:** `ROUTE_PIECES` sets how many pieces each route needs. The routes are drawn in `ROUTES` in `ship.gd`.

`storm.gd` moves the weather, and `storm_view.gd` draws it and the wrecks. `flight.gd` works out heat, speed, height,
lean and damage. `ZONES` there sets what each part of the ship can lose in a hit. Each kind of crate is at the top of
`crate.gd`, and the starting cargo is at the top of `main.gd`.

## Quick checks
These commands use the `_console.exe` version of Godot:
- `--headless --fixed-fps 60 --path prototypes\playable-ship -- --check` plays three whole trips: two with the keyboard
  and mouse, and one with a controller. It tries most of the controls and repairs both ways. It checks that
  broken parts are much worse, that more hits don't make them worse, and that there are no free repairs. It levels the
  ship with the boiler in each place. It also recovers with no heat and every part broken, both with and without making
  replacements. It makes sure heat only
  leaves in ways the game shows, rough patches can be seen before they hit, nothing breaks in calm air and text fits. It
  takes about 15 minutes, and only prints failures and a summary. Add `--verbose` to see everything.
- `--disable-vsync --fixed-fps 60 --path prototypes\playable-ship -- --demo=good` plays one trip and saves pictures in
  `captures/`, which Git ignores. You can also use `middle`, `scoop`, `steady` or `burst`.

The automatic player can show that a trip works, but not whether it's fun.
