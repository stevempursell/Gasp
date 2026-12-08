# The playable ship: fly it yourself

This is the seventh version of [the playable ship](../../docs/direction/playable.md). **Spot** a wreck, **dive** for
heat, **get out** before the storm wrecks the ship, **climb** to the wreck and bring the boiler home in its crate,
**build** it wherever you like and **lay pipe** to it. After that, **choose** where to go next. It's a rough version to
play and change.

**New in version 7: less fiddling, and one screen for everything you've got.**
- **The scoop goes all the way out or all the way in.** Tap the use key on it to lower it to its full length, and tap
  again to reel it all the way back. It never stops part-way, and you don't hold it.
- **Let go of a crate and it drops where you are.** It falls and settles like any other crate, and can land on top of
  another one. It never says "no room". Jump while you carry it to drop it and tie it down as soon as it lands.
- **Crates say what's in them,** such as "Crate of apples (6)", above the prompt. Unpack it and "+6 apples" go into
  the stores, one by one.
- **The inventory screen.** Press Tab or I (LB on an Xbox controller, L1 on a PlayStation one) anywhere to see what
  you're carrying, what's in the stores and what's in the hold. You stop while it's open.
- **Food and lamp oil.** Eat an apple, a fish or the pumpkin from the inventory and you're **well fed** for a while:
  you run and climb faster, heavy crates hardly slow you down, and sliding crates can't knock you over. A small "Well
  fed" sign at the top left shows how long it has left. Pour a bottle of **lamp oil** into the tank for a burst of heat
  when you're short.
- **Books are gone for now.** The crate of books in the cabin is a crate of bottles instead. Books may come back later
  with a use of their own.
- **One building grid.** The boiler, the store room and pipe all line up on the same squares, the size of one square
  of the art. Pipe goes down one square at a time, so a piece of pipe from the forge makes six squares' worth, a valve
  takes three, and mending the ship's own pipe takes three.

**New in version 6: one key, and things work where they are.**
- **One use key.** E (Y on an Xbox controller, Triangle on a PlayStation one) uses whatever's highlighted. The second
  key is gone.
- **One thing is highlighted at a time.** It has a teal outline and one prompt above it. With the mouse, it's whatever
  the mouse is over, as long as you can reach it. Otherwise, and always on a controller, it's the nearest thing in front
  of you. Turn round to pick something behind you.
- **The prompt says what will happen,** such as "E Close valve", "E Pick up" or "E Take wheel". Underneath, smaller,
  it says what holding the key does, such as "Hold: unpack".
- **Simple things just happen, with no menu.** Tap a valve and you see its wheel spin open or shut, and a puff of
  steam. Hold the key and it turns bit by bit, so you can leave it part open; a bar under the prompt shows how far. Tap
  a crate to pick it up, and tap again to drop it. Hold on a crate to unpack it straight into the stores, with "+4
  scrap" rising out of it. Light crates go up ladders with you. Tap the boiler's door to open or shut it. Tap the wheel to take it, and tap again or jump to step away.
- **The forge and the stores open a small panel beside them,** not in the middle of the screen, and never over you.
  The game keeps going. Walk away, or press the use key or Esc, and it closes. The pause button's still in its corner.
- **Hold Alt** (X on an Xbox controller, Square on a PlayStation one) to see the name of everything you can use nearby.
- **You can click too.** Clicking what's under the mouse is the same as the use key: click to tap, or hold the button
  down.

**New in version 5:**
- **Ladders just work.** Press up or down at a ladder and you climb it straight away. You step off at the top or the
  bottom by walking off, and running past one never grabs it.
- **Teal means you're using it,** or that it's what the use key will use.
- **Valves for the heat.** The boiler takes heat from the tank all the time, so it costs you something now. Shut its
  door, or build a valve into your pipe and shut that, and it stops taking heat and slowly goes cold. The forge's
  valve works the same way.
- **The stores are in the ship.** Use the ledger on the wall of the hold to see them, or the desk in the store room
  once you've built it.

**New in version 4:**
- **Crates go anywhere.** Pick one up, carry it, and put it down wherever its outline fits.
- **Open crates into the ship's stores.** What's inside counts at the middle of the ship, so it no longer tips the ship.
- **The workshop is a forge.** It turns scrap and heat into pipe and new parts. Junk on wrecks gives you more scrap.
- **A build button and a list.** Build the boiler where you want it, lay pipe anywhere, fit new parts, and build a
  small store room once you find its plans.
- **Less clutter.** Only what you can use shows its button, and the controls only show while you're holding or building
  something.

## Play
Run this in PowerShell from the main project folder:

```powershell
powershell -ExecutionPolicy Bypass -File prototypes\playable-ship\play.ps1
```

You can also run `play.ps1` from anywhere if you use its full path. It uses the copy of Godot 4.7.2 in your Downloads
folder. Screen sync is off because Godot runs at about 6 frames a second with it on here. The game is limited to 120
frames a second, so it doesn't run the graphics card flat out.

## Controls
**One key uses what's highlighted.** Walk up to something and it's highlighted in teal, with one prompt above it that
says what the use key will do: "E Take wheel", "E Close valve", "E Pick up". With the mouse, whatever the mouse is
over is highlighted instead, if you can reach it, and clicking it is the same as the use key. Otherwise, it's the
nearest thing in front of you, so turn round to pick something behind you. Hold Alt to see the name of everything
nearby. **Press up or down at a ladder to climb it.**

| | Keyboard and mouse | Xbox controller | PlayStation controller |
|---|---|---|---|
| Use what's highlighted, or let go | E, or click it | Y | Triangle |
| See the names of everything nearby (hold) | Alt | X | Square |
| Walk, and work whatever you're holding | W A S D | Left stick | Left stick |
| Jump, or confirm while you're holding something | Space | A | Cross |
| Build, or stop building | B | B | Circle |
| Open or close the inventory | Tab or I | LB | L1 |
| Zoom in and out at the wheel | Scroll wheel | D-pad up and down | D-pad up and down |
| Start again | R | View | Create |
| Menu | Esc | Menu | Options |
| Pause | P | Menu, while a panel's open | Options, while a panel's open |

The arrow keys also walk and work things. The D-pad only zooms, and moves through the panels. The menu has the
**steady view**, which keeps the ship level while the sky tips. You can also turn the sound off there.

**What a tap and a hold do:**

| What's highlighted | Tap the use key | Hold the use key |
|---|---|---|
| A valve (the forge's, or one in your pipe) | Opens it or shuts it all the way. Its wheel spins and lets off steam. | Turns it bit by bit, the other way from how it is. Let go to leave it part open. |
| The boiler's door | Opens or shuts it | |
| A crate | Picks it up. A crate that's tied down is untied first. | Unpacks it into the stores once the bar fills, with "+4 scrap" rising out of it |
| The scoop | Lowers it all the way, or reels it all the way in | |
| The wheel, a burner crank or the winch | Takes hold of it. Tap again, or walk off, to let go. | |
| The forge or the stores | Opens a small panel beside it | |

A part-open valve lets that much heat through: half open, the boiler gets half the heat it wants, and the forge works
at half speed.

| What you're holding | What the movement controls do | Confirm |
|---|---|---|
| Wheel | Up and down send the ship up or down, and keep the balance you've set. Left and right change its speed. | Step away |
| Burner crank | Up for more heat, down for less | |
| Winch | Move the hook | Hook something, or put it down |
| A crate you're carrying | Walk to carry it, and climb ladders with a light one. The use key lets go of it. | Let go and tie it down where it lands |

**Panels.** The forge and the stores' ledger each open a small panel beside them, and the build button opens the
build list beside you. The game keeps going. Move through it with up and down (W S, the arrow keys, the D-pad or the
stick), or point at a row with the mouse. Confirm or a click chooses. The use key, build, Esc or B on a controller
closes it, and so does walking away to the left or right. The pause button in its top corner stops the game until you
press it again: P, Menu or Options, or click it.

**The inventory.** Tab, I, LB or L1 opens it from anywhere, and the same button closes it. It has three columns:
what's in your hands, what's in the stores, and the crates in the hold. You stand still while it's open, but the game
keeps going. Food has an Eat button and bottles have a Pour in button: move to one and confirm, and one gets used up.
- **Apples and fish** make you well fed for a minute and a half, and **the pumpkin** for three minutes. While you're
  well fed you run and climb faster, heavy crates hardly slow you down, and a sliding crate can't knock you over. A
  small sign at the top left, beside the height chart, counts down, and blinks in the last ten seconds. While more
  than half of it is left, eating again is refused, so you don't waste food.
- **A bottle of lamp oil** pours a quarter of a tank of heat into the tank. If the tank's full, it's refused and you
  keep the bottle.

Everything you use makes the ship a little lighter, because it was weighing the stores down.

**To go faster:**
- With a crank, just **walk away** and you'll let go. They stay where you left them.
- Press the use key **while you're still running**. You'll lunge for whatever's in front of you.
- If a crate's right beside something, lean on the crate for a moment to highlight it, or point at it with the mouse.

## Crates
- **Tap the use key on a crate to pick it up.** Above its prompt is what's in it, such as "Crate of apples (6)". The
  prompt says "E Pick up", and underneath, "Hold: unpack". A crate that's tied down is untied as you lift it. While you
  carry it, the prompt says "E Let go". Tap the use key again and it drops where you are, falling and settling like
  any crate, even on top of another one. It never refuses.
- **While you're carrying a crate, nothing else lights up,** so the use key can only drop it. Drop it first to use
  something else. This keeps the one key from ever doing the wrong thing with your hands full.
- **Light crates go up and down ladders** with you, held over your head: the apples, bottles, fish and pumpkin.
  **Heavy crates slow you down,** and you can't climb a ladder with one: use the winch to get junk, the plans and the boiler's
  crate into and out of the hold. Let go of one on a ladder and it drops in front of you.
- **Jump while you're carrying it to let go and tie it down.** It's tied as soon as it lands and stops. A crate that's
  tied down doesn't slide.
- **Hold the use key on a crate to unpack it.** A bar under its prompt fills, and when it's full, what's inside goes
  into the stores, and "+4 scrap" or "+6 apples" rises out of it as the empty crate goes. Let go before the bar's full,
  and you pick it up instead. Once it's in the stores, its weight counts at the middle of the ship, so it doesn't tip
  the ship any more. You can't pack anything back into a crate yet. The stores show for a moment whenever they change,
  and in the build list and at the forge. To see everything in them, open the inventory, use the ledger on the wall of
  the hold, or the desk in the store room once it's built.
- **Crates still slide** when the ship tips, and ones on deck can fall overboard. The hatch over the hold has a grating
  you can walk across, but crates fall through it into the hold, where they're safe. You can also carry a crate over
  the hatch and let go, and it drops in.
- **The boiler's crate is too heavy to slide,** so you can never lose it. It tips the ship a lot until you open it.

## Building
Press the build button for a list of what you've unlocked, beside you. Each one shows what it needs from the stores, and the
ones you haven't got enough for are dimmer and say "Need more". Choose one, and its outline appears in front of you.
Walk to where you want it. It moves a square of the ship's grid at a time, so everything you build lines up. The bar
at the bottom says whether it fits, and which way it'll tip the ship. A small beam over the outline leans the same
way. Confirm to build it. Press the build button again to stop.

- **The boiler:** bring its crate aboard and open it. Then build it anywhere it fits on the deck or the cabin roof. The
  outline says about how much pipe it'll need. In the middle it keeps you level. Near the tank, it needs very little
  pipe. Close to the scoop, it helps the scoop gather more heat once it's connected, but it tips you towards the gap.
- **Pipe:** walk to the tank, the boiler or the open end of a pipe. Its circle lights up. Confirm to start there. Then
  aim with the movement controls, and the next square's outline shows where it'll go. Confirm to lay it, or hold
  confirm to keep going. Each square uses one pipe from the stores. Aim back along the last square to take it up again,
  and it goes back in the stores. Connecting the tank to the boiler finishes the repair. Pipe can cross the deck.
  Pipe inside the cabin or under the deck is safe, but it's usually longer. Pipe outside is shorter, but storms can
  break it. Joints and bends have a collar, and so does every third square of a long run. Pipe inside has a grey band
  every third square.
- **A valve:** once you've laid some pipe, it's on the build list. It takes three pipe. Walk along your pipe,
  and the piece it'll go into lights up. It only goes on pipe you can reach from the floor below it. Confirm to build
  it there. Then tap the use key on the valve to open or shut it, or hold it to turn it bit by bit. The boiler only
  takes heat while every valve on its pipe is open and its own door is open too, and it only takes as much as the most
  closed valve on its way lets through.
- **A new part:** walk to a broken burner, propeller or scoop, and its outline appears. Confirm to fit it.
- **The store room:** its plans are in a crate on the wreck. Open that, and it's on the list. Build it on the deck or
  the cabin roof where it fits. You can walk straight through it, but crates you put inside it can't slide out. Its
  weight counts where you build it.

Built things stay where they are. Nothing can be built where it would cover a ladder or a control, or trap you.

## The forge
Use the workshop to open the forge's panel, beside it. Choose pipe or a new part. Each shows what it makes, the scrap it
takes and how much heat. Confirm to start, and it uses the scrap straight away. Then it works by itself, using heat
through the workshop's valve, so you can go and fly or fix things. With the valve shut, it waits. The fire and the
metal on the anvil glow while it's working. What it makes goes into the stores. The ship starts with some scrap, and
junk on the wreck has more. Scrap is heavy, so lots of it makes the ship harder to keep up.

## What you can do
- **The wheel:** the ship keeps its speed when you let go. The bar at the top shows how fast it's going and which way.
  The pointer on it shows the speed you've set. The propeller uses a little heat, and without any, the ship coasts to a
  stop. To turn around, it has to stop first. The game remembers your zoom for next time. Zooming in never hides a rough
  patch that's heading for you, because an arrow at the edge of the screen points to it.
- **The cranks:** there's one for each balloon's burner. On each dial, the needle is where you've set it, and the orange
  part is how hot the balloon is now. If one side's heavy, turn that side up, or turn the other side down. That also
  makes the whole ship rise or sink.
- **The tank:** this is where the scoop puts heat. Pipes take the heat from here to the burners, propeller and forge.
  If there isn't enough for all of them, they share it. When the tank's full, extra heat goes out of the vent. The
  workshop's valve is beside the tank.
- **The scoop:** tap it to lower it all the way, then go back to the wheel and fly it through a glowing current. It slows the ship and makes it
  slower to answer. Deeper currents have more heat, but they're near worse weather. The lowest clouds always have some
  heat, and rough patches stay above the very bottom.
- **Rough patches:** these are the dark, spinning clouds. A pale rim marks their edge. An arrow points to any you might
  hit that are off the screen. Going faster, going deeper or leaving the scoop out makes a hit worse. If you stay in one
  too long, something breaks. At most two things can be broken at once. After something breaks or you fit a new part,
  nothing else can break for a little while. More hits don't make broken parts worse. The thin violet lightning far
  away is just part of the sky. It can't hurt you.
- **Broken parts:** they still work, but much worse, until you replace them. A spanner marks each one. A card says what
  broke and what it's doing to the ship.
  - **Pipe:** only about a third of the heat sent through it arrives. The rest sprays out, but only while heat's moving.
    If a piece of the boiler's pipe breaks, the boiler only helps a little, and a bit of the heat going to the balloons
    sprays out.
  - **Burner:** it uses about three times the heat for the same lift. The crank still works.
  - **Propeller:** it's about a third as fast and uses three times the heat.
  - **Scoop:** it gathers about a quarter as much.
- **Fixing things:** build a new part over a broken burner, propeller or scoop, or lay a new piece of pipe over burst
  pipe. Mending the ship's own pipe takes three pipe. Taking up a broken piece of pipe gives you nothing back, so you can't fix it that way for free.
- **Finding the wreck:** follow the beacon. Its bars fill up and its pulses speed up as you get closer. Stop with the
  boiler's crate between the corner marks on the right side of the ship, then use the winch. If you drift away, go
  back and try again.
- **The winch:** the hook hangs from the beam, and slides out on a boom to reach the wreck. It can lift any crate, on
  the wreck, on deck or in the hold, and whatever it can lift lights up. Loads swing and tip the ship, so give them
  time to settle. A crate has to be resting on something before you can unhook it, so you can't drop it by accident.
  If you let go of the winch, the load stays on the hook.
- **The hold:** a small room below deck, with space for about three crates. Climb down to carry crates along and make
  room. It's off to the right, so a full hold tips the ship that way until you use the cranks. You walk in front of
  crates down there, so they can't trap you.
- **The boiler's heat:** once it's connected, the boiler takes a little heat from the tank all the time, and warms up
  the ship. Shut its door, or a valve you've built into its pipe, and it stops taking heat and slowly goes cold. Leave a valve part open, and it takes part of the heat and warms the ship part of the way. Open it
  again when you've got heat to spare. The forge's valve, by the tank, works the same way for the forge.
- **What's next:** once the boiler's working, take the wheel and fly towards the new beacon, or dive. Whichever way you
  fly fills up its bar, and the trip ends when one is full.

On the height chart, the yellow marker is you. The yellow line is where you'll level off, and only shows when it isn't
close to your height. The ghost ship shows how high your heat could take you by the time you reach the beacon. It allows
for the balloons cooling, the propeller and broken parts, but not for storms. You want the ghost above the
wreck's mark.

**You can always recover.** Even with no heat, no scrap and everything broken, the ship slowly gains heat. Steer down to
the glowing clouds at the bottom, lower the scoop and turn both balloons down so the tank can fill. If the propeller's
running, stop it. Fill the balloons until you're near the top of those clouds, fill the tank again, then climb out.
New parts make it quicker, but you never need scrap to get out. Your safety line pulls you back if you fall. Cargo on
deck can be lost for good, but you can always finish the trip without it.

## Change how it feels
Most speeds, weights, heat amounts and timings are in `tuning.gd`. It's also where you'll find:
- **Using things:** `GRAB_REACH` is how close you need to be, `GRAB_EARLY` is how early you can press the use key,
  and `HANG_ON` is how hard you hang on. `_score` in `hands.gd` decides which of the things in reach is highlighted when
  the mouse isn't over one, and lower scores win. `HOLD_TIME` is how long a press has to be to count as a hold.
  `TURN_SPEED` is how quickly a valve turns while you hold, and `SWING_SPEED` how quickly a tapped one turns all the way.
  `LABEL_REACH` is how near things have to be to get a label while you hold Alt, and `MOUSE_SLACK` is how close to
  something's edge the mouse can be and still pick it. `RUN_SPEED` is how fast you run between jobs.
- **Crates:** `CARRY_LIGHT` and `CARRY_HEAVY` are how fast you carry the lightest and heaviest ones. `UNPACK_TIME` is
  how long you hold to unpack one, and `CLIMB_CARRY` is the heaviest you can carry up a ladder. Where buildings can't
  go is `KEEP_CLEAR` in `place.gd`. `CARGO_COUNTS` is how many things are in each everyday crate (apples, bottles,
  fish, pumpkin), and `CARGO_CRATE_WEIGHTS` is what a full one weighs. `FOOD` is how many seconds each food keeps
  you well fed, `FED_SPEED` and `FED_CARRY` are what being well fed does, and `LAMP_OIL` is how much of a tank a
  bottle pours in.
- **The forge and building:** `FORGE` has what pipe and new parts take and make. `START_SCRAP` is the scrap you start
  with. `GRID` is the size of one square of the building grid, the same as one square of the art. `BUILD_NEEDS` is
  what each thing needs from the stores, `MEND_PIPE` is the pipe it takes to mend the ship's own, `LAY_REPEAT` is how
  quickly pipe goes down while you hold confirm, and `ROOM_SIZE` and `ROOM_WEIGHT` are for the store room. `BOOST_FROM` is how far right the boiler has to be
  to help the scoop.
- **Ladders:** `LADDER_CATCH` is how close you need to be for up or down to climb one.
- **Valves:** `VALVE_REACH` is how far above or below the floor a valve can go.
- **The boiler's heat:** `BOILER_USE` is how much heat it takes from the tank each second while it's open, and
  `BOILER_COOLS` is how many seconds it takes to go cold once it's shut.
- **The stores:** `SCRAP_WEIGHT`, `PIPE_WEIGHT` and `PART_WEIGHT` are how heavy each thing is. The boiler weighs
  `BOILER_WEIGHT`.
- **The wreck:** `SALVAGE` lists the crates on it and where they are. `JUNK_SCRAP` and `PLANS_SCRAP` are how much scrap
  is in them.
- **Zoom:** `ZOOM_OUT` and `ZOOM_IN` set how far it goes, and `ZOOM_STEP` is one click of the scroll wheel.
- **The winch:** `HOOK_SPEED` and `CRATE_SPEED` are for the empty hook and crates. Heavy crates go slower. `LOAD_PUSH`
  and `HOOK_SETTLE` set how much loads swing, and `HOOK_WEIGHT` sets how much swinging crates rock the ship.
- **The tanks:** `TANKS` has the ship's tank and the bigger one on the next wreck. `START_TANK_KIND` is the one the ship
  starts with.
- **The weather:** `CURRENTS` and `PATCHES` list where each one starts and how it drifts. Nothing's random, so the weather
  is always the same when a trip starts.
- **Damage and repairs:** `BROKEN_PIPE`, `BROKEN_BURNER`, `BROKEN_SCOOP`, `BROKEN_PROPELLER` and `PROPELLER_WASTE` set how
  bad each broken part is. `BROKEN_BOILER_PIPE` and `BOILER_SPRAY` do the same for the boiler's pipe. `BOTH_BROKEN` is for
  a broken pipe that leads to another broken part. The other settings are `MOST_BROKEN` (0 turns damage off),
  `SAFE_TIME` and `BREAKS_AT`.

`hands.gd` decides what's highlighted, what the use key does to it, and how building works. `panel.gd` keeps track of
the small panels, and `hud.gd` draws them, the prompt, the labels and the "+4 scrap" that rises from opened crates. `player.gd` moves the sailor, and
`winch.gd` moves the hook. `place.gd` decides where built things fit and snaps them to the grid, `pipes.gd` is the
grid that pipe is laid on, and
`stores.gd` keeps what's in the stores. `art.gd` draws the small pictures of things. `storm.gd` moves the weather, and
`storm_view.gd` draws it and the wrecks. `flight.gd` works out heat, speed, height, lean and damage. `ZONES` there sets
what each part of the ship can lose in a hit. Each kind of crate is at the top of `crate.gd`, and the starting cargo is
at the top of `main.gd`.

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
  and mouse, and two with a controller, each with and without junk from the wreck. Each trip builds the boiler in a
  different place and lays its pipe inside or outside. With each kind of control, it climbs the ladders by pressing up and down,
  opens every panel, checks it sits beside its machine and off the player, and pauses it. It builds a valve, taps it
  shut and open, holds it to leave it part open and checks the boiler gets that much heat, and taps the boiler's door.
  It checks there's only ever one prompt, that it names the action, that the mouse picks what it's over, that Alt
  labels everything nearby and that a held crate unpacks and sends "+4 scrap" up, and that light crates go up ladders. It tries using and letting go of things,
  zooming, carrying, tying and opening crates, forging and fitting new parts, and laying pipe and taking
  it up. It taps the scoop all the way out and in, lets go of crates on deck, on a ladder and on top of another crate,
  opens the inventory from anywhere and checks it shows your hands, the stores and the hold and fits the screen, eats
  food and pours lamp oil, checks the boiler builds at each trip's spot, and
  checks pipe joints and built things sit on the grid. It puts a crate beside every control, and makes sure you can still highlight either one. It winches crates into
  the hold, tips the ship as far as it goes, then gets everything out again. It checks where things can and can't be
  built, that pipe can reach the boiler wherever it fits, and that the store room keeps crates in. It levels the ship
  with a full hold and the boiler in three places. It also recovers with no heat and every part broken, both with and
  without making new parts. It makes sure heat only leaves in ways the game shows, rough patches can be seen before
  they hit, nothing breaks in calm air and text fits. It takes about half an hour, and only prints failures and a
  summary. Add `--verbose` to see everything.
- `--disable-vsync --fixed-fps 60 --path prototypes\playable-ship -- --demo=good` plays one trip and saves pictures in
  `captures/`, which Git ignores. You can also use `middle`, `scoop`, `steady`, `burst`, `hold`, `salvage`, `build`,
  `pipe`, `ladder`, `prompts`, `panels`, `valves`, `sky` or `pictures`.
- `--disable-vsync --max-fps 120 --path prototypes\playable-ship -- --demo=speed` prints the frame rate in calm air and
  in the storm.

The automatic player can show that a trip works, but not whether it's fun.
