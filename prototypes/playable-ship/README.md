# The playable ship: fly it yourself

This is the third version of [the playable ship](../../docs/direction/playable.md). **Spot** a wreck, **dive** for
heat, **get out** before the storm wrecks the ship, **climb** and bring the boiler home, then **connect** it with pipe.
After that, **choose** where to go next. It's a rough version to play and change.

**New in this version:** one grab button for everything, a little zoom while flying, a small hold, crates you can move
with the winch, optional salvage on the wreck, and a new sky.

## Play
Run this in PowerShell from the main project folder:

```powershell
powershell -ExecutionPolicy Bypass -File prototypes\playable-ship\play.ps1
```

You can also run `play.ps1` from anywhere if you use its full path. It uses the copy of Godot 4.7.2 in your Downloads
folder. Screen sync is off because Godot runs at about 6 frames a second with it on here. The game is limited to 120
frames a second, so it doesn't run the graphics card flat out.

## Controls
**Grab whatever's lit up, then see what it does.** Bright corners show what you'd grab, with the button above
them. Only one thing lights up at a time.

| | Keyboard and mouse | Xbox controller | PlayStation controller |
|---|---|---|---|
| Grab, and let go | E | Y | Triangle |
| Walk, and work whatever you're holding | W A S D | Left stick | Left stick |
| Jump, or confirm while you're holding something | Space | A | Cross |
| Zoom in and out at the wheel | Scroll wheel | D-pad up and down | D-pad up and down |
| Start again | R | View | Create |
| Menu | Esc | Menu | Options |

The arrow keys also walk and work things. The D-pad only zooms, and moves through the menu. The menu has the **steady
view**, which keeps the ship level while the sky tips. You can also turn the sound off there.

| What you grab | What the movement controls do | Confirm |
|---|---|---|
| Wheel | Up and down send the ship up or down, and keep the balance you've set. Left and right change its speed. | |
| Burner crank | Up for more heat, down for less | |
| Workshop valve | Up opens it, down shuts it | |
| Scoop | Down lowers it, up reels it in (hold) | |
| Ladder | Up and down | |
| Winch | Move the hook | Hook something, or put it down |
| Workbench | Left or right to choose | Make it |
| Boiler's pipe | Left or right to choose a route. Then follow the arrow to lay pipe, or go back to pick it up. | Choose the route |
| Crate | Walk to push or pull it. Hold down to tie or untie it. | Open it, if it's salvage |
| Something broken | Nothing. It's fitted as soon as you grab it, if you're carrying the right replacement. | |

**To go faster:**
- With a crank, the valve or the scoop, just **walk away** and you'll let go. They stay where you left them.
- Press grab **while you're still running**. You'll lunge for whatever's lit up and hang on.
- If a crate's right beside something, where you're standing decides what lights up. To choose the crate, **lean on it**
  for a moment. In the hold, stand in front of the crate, or in the middle of the ladder to climb out.

## What you can do
- **The wheel:** the ship keeps its speed when you let go. The bar at the top shows how fast it's going and which way.
  The pointer on it shows the speed you've set. The propeller uses a little heat, and without any, the ship coasts to a
  stop. To turn around, it has to stop first. The game remembers your zoom for next time. Zooming in never hides a rough
  patch that's heading for you, because an arrow at the edge of the screen points to it.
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
  you fit a new part, nothing else can break for a little while. More hits don't make broken parts worse. The thin
  violet lightning far away is just part of the sky. It can't hurt you.
- **Broken parts:** they still work, but much worse, until you replace them. A spanner marks each one. A card says what
  it's doing to the ship and where to fit a new one.
  - **Pipe:** only about a third of the heat sent through it arrives. The rest sprays out, but only while heat's moving.
    That includes heat S sends back to the tank. If the boiler's outside pipe breaks, the boiler only helps a little,
    and a bit of the heat going to the balloons sprays out.
  - **Burner:** it uses about three times the heat for the same lift. The crank still works.
  - **Propeller:** it's about a third as fast and uses three times the heat.
  - **Scoop:** it gathers about a quarter as much.
- **Fixing things:** make pipe or a new part at the workbench, or find them in salvage. Then grab the broken part. You
  pick up finished pieces when you're at the bench, and they go on your back. With one thing broken, you may be able to
  limp through a trip. With two, you may not reach the wreck. If damage is the only thing stopping you, the note by the
  ghost ship tells you. If the boiler's pipe breaks, replace the broken piece before you take any of it apart.
- **Finding the wreck:** follow the beacon. Its bars fill up and its pulses speed up as you get closer. Stop with the wreck
  between the corner marks on the right side of the ship, then use the winch. If you drift away, go back and try again.
- **The winch:** the hook hangs from the beam, and slides out on a boom to reach the wreck. Whatever it can pick up
  lights up. Loads swing and tip the ship, so give them time to settle. The boiler goes in one of three marked places,
  and nudges loose crates out of its way. A crate has to be resting on something before you can unhook it, so you can't
  drop it by accident. If you let go of the winch, the load stays on the hook.
- **The hold:** it's a small room below deck, with space for about three crates. Lower crates in through its open hatch.
  The hatch's rim stops crates that are sliding around on deck, and you can walk across on the plank. Crates down there
  can slide, but can't fall overboard. It's off to the right, so a full hold tips the ship that way until you use the
  cranks. Climb down to push crates along and make room, or to pull them back under the hatch. You walk in front of
  crates down there, so they can't trap you.
- **Salvage:** there are three optional crates on the wreck. Two have pipe inside, and one has a spare part. They're
  heavy, so each one pulls the ship down and tips it. Once one's aboard, grab it and open it. You take as much as you
  can carry, and the rest stays inside. Crates get lighter as they empty. Salvage saves heat at the workshop, but you
  never need it.
- **The boiler:** choose where it goes, then grab the tank to choose its pipe's route. Each route shows how many pieces it
  needs. The outside route is shorter, but storms can break it. Grab the pipe's open end to lay more pipe or pull some
  back. Until it's connected, you can pull it all the way back to the tank and choose again. You won't lose any pipe. Once
  you've laid some pipe, the boiler can't be moved.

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
then climb out. Your safety line pulls you back if you fall. Cargo on deck can be
lost for good, but you can always finish the trip without it.

## Change how it feels
Most speeds, weights, heat amounts and timings are in `tuning.gd`. It's also where you'll find:
- **Grabbing:** `GRAB_REACH` is how close you need to be, `GRAB_EARLY` is how early you can press the button, and
  `HANG_ON` is how hard you hang on. `_score` in `hands.gd` decides what lights up, and lower scores win. `RUN_SPEED` is
  how fast you run between jobs.
- **Zoom:** `ZOOM_OUT` and `ZOOM_IN` set how far it goes, and `ZOOM_STEP` is one click of the scroll wheel.
- **The winch:** `HOOK_SPEED`, `CRATE_SPEED` and `TROLLEY_SPEED` are for the empty hook, crates and the boiler.
  `LOAD_PUSH` and `HOOK_SETTLE` set how much loads swing, and `HOOK_WEIGHT` sets how much swinging crates rock the ship.
- **Salvage:** `SALVAGE` lists what's in each crate and where it is on the wreck. Use `SALVAGE_WEIGHT` and `EMPTY_CRATE`
  to change how heavy they are. To change the hold, start with the constants for it near the top of `ship.gd`.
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

`hands.gd` decides what you'd grab and what it does. `player.gd` moves the sailor, and `winch.gd` moves the hook.
`storm.gd` moves the weather, and `storm_view.gd` draws it and the wrecks. `flight.gd` works out heat, speed, height,
lean and damage. `ZONES` there sets what each part of the ship can lose in a hit. Each kind of crate is at the top of
`crate.gd`, and the starting cargo is at the top of `main.gd`.

### The sky
The sky is all in the `sky` folder. Godot paints it once, when the game starts, so there are no picture files. At the top
of `sky.gd`:
- **`LAYERS`** lists the cloud layers and distant lightning from back to front: how much each one moves, where it is,
  how big it is, and how much it shows at each height. The swirls and planet are drawn behind them by
  `backdrop.gdshader`.
- **`SHADES`** and **`SKY`** are the colours for the deep, the storm, the safe clouds and the high sky. Keep the storm's
  clouds away from orange, so hot currents stand out.
- **`ZONE_HEIGHTS`** is how high each of those is at its clearest.

`_heap` and `_lobe` build each cloud out of lumps, and `paint_puff.gdshader` paints each lump.

**To use painted layers later,** save a picture in `sky` with the same name as a cloud layer, such as `towers.png`, and
let Godot import it. It needs a clear background, has to wrap around from left to right, and should be about the same
shape as that layer's `size`. The game uses the picture's own colours, darkens them in the storm, and keeps the layer's
movement. You can swap one layer at a time. Distant lightning can't be replaced this way. `streaks.png` would replace
the brush strokes that make up the swirls and planet, but it isn't a finished picture. Add `--save-sky` to a command
that opens the game to save our own pictures in `captures/`. Clouds look red and purple there, because the game adds
their colours later.

## Quick checks
These commands use the `_console.exe` version of Godot:
- `--headless --fixed-fps 60 --path prototypes\playable-ship -- --check` plays four whole trips: two with the keyboard
  and mouse, and two with a controller, each with and without salvage. With each kind of control, it tries grabbing,
  using and letting go of things, zooming, tying down crates, replacing parts, and laying pipe and taking it back. It
  puts a crate beside every control, and makes sure you can still choose either one. It winches crates into the hold,
  tips the ship as far as it goes, then gets everything out again. It levels the ship with a full hold and the boiler in
  each place. It also recovers with no heat and every part broken, both with and without making replacements. It makes
  sure heat only leaves in ways the game shows, rough patches can be seen before they hit, nothing breaks in calm air
  and text fits. It takes about 15–20 minutes, and only prints failures and a summary. Add `--verbose` to see everything.
- `--disable-vsync --fixed-fps 60 --path prototypes\playable-ship -- --demo=good` plays one trip and saves pictures in
  `captures/`, which Git ignores. You can also use `middle`, `scoop`, `steady`, `burst`, `hold`, `salvage`, `sky` or
  `pictures`.
- `--disable-vsync --max-fps 120 --path prototypes\playable-ship -- --demo=speed` prints the frame rate in calm air and
  in the storm.

The automatic player can show that a trip works, but not whether it's fun.
