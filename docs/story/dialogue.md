# What people say

**First draft for Steve, 2026-12-13.** This covers the first stretch: starting a new voyage, the first trip out, fitting
the first room, and the first time each danger or system matters. The people are in [characters.md](characters.md).

## How talking works

- **One idea each time.** A talk is one to four boxes, most are one or two, and no box is over 110 characters, so it fits
  the three lines of the big framed box. Every talk happens once in a voyage.
- **In the city** you press the key for the next box, and walking away ends the talk. Nothing waits for you to finish. If
  the person's behind a counter, the talk comes first and then the counter opens.
- **In the air** a box goes away by itself after long enough to read it, so you never have to let go of the wheel. You
  can still press a key to be rid of it sooner.
- **In the air there's always a gap.** At least 45 seconds go by between one of Josie's talks and the next. If something
  comes up sooner, the ones marked **can wait** go straight into the logbook and aren't spoken. The ones marked **now**
  ignore the gap, because they're no use later.
- **The robot comes first.** Nobody talks in the big box while P4.RR.0T's bubble is up or a red warning is on screen, or
  while you're inside rough air. He warns you, and Josie explains it afterwards.
- **Nobody talks while you're across on a wreck.** Josie's on the ship, and the speaking tube doesn't reach.
- **Everything said is kept** on that person's card in the logbook, so skipping a talk never loses anything.
- Josie's talks depend on Steve saying yes to her being aboard (question 1 in characters.md).

`{debt}` is the sum you owe, with the money's name, filled in by the game (`OpenSky.money(flight.debt)`). No line says the
name of the city, the money or the robot, so all of those can still change.

**What a programmer needs to know about the triggers.** Each one names something main.gd, hands.gd or hud.gd already knows
or already does. "Once" can be kept the way tips are now, as a key in `_told`, which is saved with the voyage. A few need
a small new thing, and those say **needs:**. The main ones are a person standing in a set place (a row in `city.gd`'s
`_people_out()`) and checking how close you are to them (`player.position.x` against `_city.position.x` plus theirs).

---

## Part 1: before you go

### greta_hello
- **Who and where:** Greta, on the pier at the bottom of your gangway
- **When:** a new voyage has started (`new_voyage()`), you're tied up, `flight.standing` is 0, and you step off the ship
  within reach of her. **Needs:** her standing at the gangway until this is done, and at her yard after it
- **Teaches:** you owe for the ship, and the first job's at the mission office
- **Replaces:** no tip. It does the job of the robot's opening message in the logbook

1. Greta: "Well, there she is. She's yours to fly, and she's yours to keep once you've paid me the {debt}."
2. Greta: "I know she's only got two rooms. What she wants first is a hold, and I know where there's one going spare."
3. Greta: "I've put it up on the board at the mission office. Go and take it before somebody else does."

### marlow_board
- **Who and where:** Marlow, at the mission office
- **When:** the first time you use the office (`_on_city("jobs")`), before the board opens
- **Teaches:** you choose your own jobs
- **Replaces:** nothing

1. Marlow: "Welcome. You'll be the new one in the shipwright's little boat, so I've started a page for you."
2. Marlow: "Take whichever job you like. Strictly speaking you should ask me first, but nobody ever does."

### marlow_fill
- **Who and where:** Marlow, at the mission office
- **When:** the board closes (`close_jobs()`) and you've taken your first job (`_job_taken()` has run), and you haven't
  used the Flue station yet
- **Teaches:** fill up before you leave
- **Replaces:** nothing

1. Marlow: "If you're going out, do see Elias at the Flue station first. He'll fill her up, and it's free."

### greta_cutting
- **Who and where:** Greta, at her yard, which you pass on the way to the Flue station
- **When:** you come near her with the job `first_room` taken (`Jobs.state(flight, "first_room") == Jobs.TAKEN`), or you
  use the yard, whichever's first
- **Teaches:** how to find and cut out a room, and that its crate stays shut until you're at a yard
- **Replaces:** no tip. It comes ahead of the messages in `_dock()` and `_cut_free()` about the lit room and the crate

1. Greta: "You took it, then. When you've got the barge alongside, climb down her ladder and look for the lit room."
2. Greta: "Cut that out and it comes away as a crate. Bring it back shut, because it needs a proper yard to open it."

### elias_fill
- **Who and where:** Elias, at the Flue station
- **When:** the first time you use the station (`_on_city("fuel")`), just after the tanks fill
- **Teaches:** filling up is free, heat's down in the storm, and the scoop's at the bow
- **Replaces:** `too_high`

1. Elias: "That's her full. There's no charge, because the heat comes up the Flue whether we sell it or not."
2. Elias: "It won't last you. When you want more, it's down in the storm, in the streaks that glow."
3. Elias: "Your scoop's under the bow, so put the bow in the streak. Then get out again."

### josie_aboard
- **Who and where:** Josie, on the pier by your ship
- **When:** you come near her on your way back with any job taken, before your first casting off (`_leave_city()`).
  **Needs:** her standing at the pier until then. If you walk straight past, she comes aboard anyway
- **Teaches:** who'll be talking to you out there
- **Replaces:** nothing

1. Josie: "You're the one with a map room and nobody in it! I draw the charts, and I need a lift down there."
2. Josie: "You do the flying and I'll shout up the speaking tube. I'm no trouble. I've brought my own pencils."

---

## Part 2: the first trip

### josie_current
- **Who and where:** Josie, up the speaking tube
- **When:** the same moment as the tip `gathering` (`flight.flow_scoop > 0.1`). **Now**
- **Teaches:** you've found a hot current, and what it fills
- **Replaces:** `gathering`

1. Josie: "There, you're in a hot current! Stay in it and watch the heat bar. I love this bit."

### josie_vent
- **Who and where:** Josie, up the speaking tube
- **When:** the same moment as the tip `vent` (the tank's full and the vent's blowing). **Can wait**
- **Teaches:** the tank's full, so there's no reason to stay down
- **Replaces:** `vent`

1. Josie: "That's the tank full, and the rest's just blowing out of the vent. Let's get up out of this."

### josie_rough
- **Who and where:** Josie, up the speaking tube
- **When:** the same moment as the tip `warn` (a rough patch is coming and isn't on the screen yet, in
  `_update_warnings()`), which gives up to 14 seconds. **Now**
- **Teaches:** what the dark patches do, and to go over or under
- **Replaces:** `warn`, `rough`

1. Josie: "Dark cloud coming up! It's rough in there and it breaks things, so go over it or under it."

### josie_oxygen
- **Who and where:** Josie, up the speaking tube
- **When:** the same moment as the tip `oxygen_seen` (an oxygen patch is near and you're in the storm), but only once
  there's some room in the oxygen tank, so you're never sent to fill a full one. **Can wait**
- **Teaches:** pale patches are the only air you can breathe, and how the lever works
- **Replaces:** `oxygen_seen`, `oxygen_start`, and `scoop_valve` in hands.gd

1. Josie: "See that pale patch? That's air we can breathe, and there isn't any other sort out here."
2. Josie: "Pull the lever by the heat tank over to oxygen, then fly the scoop through it."
3. Josie: "And put the lever back to heat after. I've forgotten that twice, so I'm only saying."

### josie_wheel
- **Who and where:** Josie, up the speaking tube
- **When:** the same moment as the tip `keeps_going` in hands.gd (you let go of the wheel while she's under way).
  **Can wait**
- **Teaches:** the ship flies on without you
- **Replaces:** `time`, and `keeps_going` in hands.gd

1. Josie: "You can leave the wheel, you know. She'll carry on the way she's going while you see to things."

### josie_wreck
- **Who and where:** Josie, up the speaking tube
- **When:** the first time one of the tips `reached_<number>` would show (you've come near the wreck the beacon's on, in
  `_step_sky()`). **Now**
- **Teaches:** how to tie up to a wreck
- **Replaces:** `wreck`, and `city` as well, because it's done the same way at the pier

1. Josie: "That's her! Slow right down beside her, then go to the bow and throw the line across."

### josie_mask
- **Who and where:** Josie, up the speaking tube
- **When:** the first wreck comes alongside (`_dock()`), while you're still on your own ship. **Now**
- **Teaches:** your mask runs down outside and fills up again indoors
- **Replaces:** no tip. It explains the "watch your air" in the messages in `_dock()`

1. Josie: "Your mask's good for about a minute out in the open, and it fills up again in any of our rooms."
2. Josie: "So pop back when it's low. I'd come with you, only somebody has to mind the pencils."

### josie_heavy
- **Who and where:** Josie, up the speaking tube
- **When:** you've cast off from a wreck for the first time (`_cast_off()`) with more aboard than when you tied up.
  **Needs:** `hold_used()` remembered from when you tied up. **Can wait**
- **Teaches:** weight costs heat
- **Replaces:** `trade_first`

1. Josie: "Can you feel how heavy we are now? It'll take more heat to climb than it did on the way here."

### josie_home_heat
- **Who and where:** Josie, up the speaking tube
- **When:** the same moment as the tip `home_heat` (you're a fair way out, in `_step_home()`). **Can wait**
- **Teaches:** the pale mark on the heat bar
- **Replaces:** `home_heat`

1. Josie: "There's a pale mark on the heat bar, look. That's how much it takes to get us home from here."
2. Josie: "It moves when we do. If we ever get down near it, we find a current before we do anything else."

---

## Part 3: home again, and the first room

### greta_crate
- **Who and where:** Greta, at her yard
- **When:** you're tied up with a room in a crate for the first time (`_crated_rooms()` isn't empty), and you come near
  her, use the yard, or hold the key on the crate. It comes before the building screen opens
- **Teaches:** you choose where it goes, and you can change your mind
- **Replaces:** no tip. It does the job of the "take that crate to the shipwright" message in `_dock_city()`

1. Greta: "You got it out in one piece! I'd have bet against you. Come on, let's get it out of that crate."
2. Greta: "It can go anywhere that joins on to her. If you hate it tomorrow, I'll move it for nothing."

### greta_fitted
- **Who and where:** Greta, at her yard
- **When:** the building screen closes and a room's been built in for the first time (`_on_ship_changed()` with a room in
  `bill["unpacked"]`)
- **Teaches:** balloons are the limit on growing
- **Replaces:** nothing
- **Note:** box 2 only shows if the job `first_room` is ready to hand in

1. Greta: "Look at that. She left here looking like a bathtub, and now she looks like a bathtub with plans."
2. Greta: "Go and tell Marlow it's done, because that job of mine pays."
3. Greta: "She won't lift much more on that balloon. Find another room you like and we'll talk about a bigger one."

### marlow_paid
- **Who and where:** Marlow, at the mission office
- **When:** the board closes after you've handed in your first job (`job_handed_in`, and `flight.standing` is 1)
- **Teaches:** nothing. It's a pat on the back
- **Replaces:** nothing

1. Marlow: "That's all in order. I've gone over your name in ink, by the way. It was only in pencil until now."

### greta_debt
- **Who and where:** Greta, at her yard
- **When:** the counter closes after the first time you pay some of it off (`_on_yard("pay")`), and you still owe her
- **Teaches:** what paying it off gets you
- **Replaces:** nothing

1. Greta: "Thank you. You'd be amazed how many people sail off and forget that bit."
2. Greta: "Once it's all paid I'll do your work cheaper, so I'd hurry up if I were you."

### pell_hello
- **Who and where:** Pell, at his shop
- **When:** the first time you use the chandler (`_on_city("chandler")`), before the counter opens
- **Teaches:** what sells, and that he'll say who pays more
- **Replaces:** nothing

1. Pell: "If it isn't nailed down I'll buy it. Fruit, fish, bottles, crystals, I'll even find room for a pumpkin."
2. Pell: "And if somebody pays more than me I'll say so, because you'd only hear it from Odile anyway."

### odile_hello
- **Who and where:** Odile, at the Kettle
- **When:** the first time you use the Kettle (`_on_city("kettle")`), before the counter opens
- **Teaches:** different people pay different prices
- **Replaces:** nothing

1. Odile: "Have you eaten? You haven't, I can tell. Bring me some fish and I'll pay you more than Pell does."
2. Odile: "Does he mind? Of course he minds. It's good for him."

---

## Part 4: the first time it matters

These can happen on the first trip or the tenth.

### josie_struck
- **Who and where:** Josie, up the speaking tube
- **When:** after the first lightning strike that did harm (the tip `struck`), once `flight.charge` is back under 0.05 and
  you're out of rough air. **Can wait**
- **Teaches:** why it struck, and how to stop it happening again
- **Replaces:** `struck`, `static` (the robot still shouts the warning himself)

1. Josie: "That was lightning, and I've drawn a line right across the chart. I'm calling it a river."
2. Josie: "It builds up when we hang about near a dark cloud. If the rigging sparks, get away and it'll die down."

### elias_struck
- **Who and where:** Elias, at the Flue station
- **When:** the next time you use the station after you've been struck (`_told` has `struck`), and you've no storm battery
- **Teaches:** there's a room that turns lightning into heat
- **Replaces:** the part of `struck` about the storm battery

1. Elias: "Lightning got you. It got me once as well, and I've worked indoors ever since."
2. Elias: "If you find a storm battery still whole on a wreck, cut it out. It'll take a strike and give you heat."

### josie_sinking
- **Who and where:** Josie, up the speaking tube
- **When:** the tank's empty for the first time while you're flying (`flight.tank < 0.05`). **Now**
- **Teaches:** you can always get out of it
- **Replaces:** `floor`, `no_power`, `no_heat`, `hungry`

1. Josie: "The tank's empty, so we're going down. It's all right, there's loads of heat where the clouds glow."
2. Josie: "That's right at the bottom. Point us at it and we'll come back up. Everybody does this once."

### josie_random
- **Who and where:** Josie, up the speaking tube
- **When:** the first time you can see a wreck nobody's sent you to (`_random_seen()` stops being `Vector2.INF`). **Now**,
  because the wreck won't wait
- **Teaches:** other wrecks turn up, they sink, and you can turn aside
- **Replaces:** nothing

1. Josie: "There's a wreck out there that isn't on Marlow's board, and she's sinking. Shall we? Say yes."

### josie_too_full
- **Who and where:** Josie, up the speaking tube
- **When:** the first time the ship won't cast off because she's too full (the branch in `_cast_off()` that calls
  `hud.no`). **Now**
- **Teaches:** something has to stay behind, and a hold gives you more space
- **Replaces:** nothing. The few words beside you stay as they are
- **Note:** box 2 only shows if she has no cargo hold

1. Josie: "We've got too much aboard to leave. Put something back on the wreck, or drop it over the side."
2. Josie: "A proper cargo hold would fix it. I'm not nagging. I'm just saying it out loud."

### josie_slip
- **Who and where:** Josie, up the speaking tube
- **When:** the same moment as the tip `slip` (a crate's about to slide). **Now**
- **Teaches:** tie things down
- **Replaces:** `slip`

1. Josie: "That crate's on the move! Tie it down before it leaves without us."

### greta_broken
- **Who and where:** Greta, at her yard
- **When:** the first time you use the yard (`_on_city("repair")`) with something broken (`flight.parts` has a `BROKEN` in
  it)
- **Teaches:** pay her, or buy a part and mend it yourself for less
- **Replaces:** nothing. The robot teaches mending himself, in one of his agreed lines

1. Greta: "What have you done to her? No, don't tell me, I'll only be upset."
2. Greta: "I'll mend it if you pay me. It's cheaper to buy a part and do it yourself, so keep a few aboard."

### josie_smoke
- **Who and where:** Josie, up the speaking tube
- **When:** the same moment as the tip `oxygen_stale` (`flight.stale > 0.6`). **Can wait**
- **Teaches:** something's got in with the oxygen, and it clears
- **Replaces:** `oxygen_stale`

1. Josie: "Does the air taste funny to you? We've scooped something in with it. Lever back to heat, and it'll clear."

### josie_foul
- **Who and where:** Josie, up the speaking tube
- **When:** the same moment as the tip `foul_air` (the scoop's mouth is in the green), and she has no foul air tank yet
  (`flight.foul_holds()` is 0). **Now**
- **Teaches:** the green haze spoils your oxygen
- **Replaces:** `foul_air`

1. Josie: "Green haze is foul air! If the lever's on oxygen it's going straight in with ours."
2. Josie: "Put the lever back to heat or get us out of the green. Either's fine. Quickly's better."

### sen_foul
- **Who and where:** Doctor Sen, beside the shut chart room
- **When:** you come near her after you've met foul air (`_told` has `foul_air`). **Needs:** her standing there
- **Teaches:** foul air's worth having once you've the right room for it
- **Replaces:** the part of `foul_air` about the class C tank room

1. Sen: "You've been in the green, it's all over your scoop. What did it smell of? Be as rude as you like."
2. Sen: "A class C tank room has a separate tank for it. Fit one of those and it can't get into your oxygen."
3. Sen: "Then bring back all you can. Pell will pay you for it, and my chemists will take it off him."

### josie_ember
- **Who and where:** Josie, up the speaking tube
- **When:** the same moment as the tip `ember_gas` (the scoop's mouth is in the pink glow). **Now**
- **Teaches:** what it is, and to scoop it as heat
- **Replaces:** `ember_gas`

1. Josie: "That pink glow's ember gas, and it's hotter than any current. Lever on heat, and straight through it!"

### pell_ember
- **Who and where:** Pell, at his shop
- **When:** the first time you use the chandler after you've met ember gas (`_told` has `ember_gas`), and she's nowhere to
  keep it (`flight.ember_holds()` is 0)
- **Teaches:** there's a room worth going a long way for
- **Replaces:** the part of `ember_tank` about selling it

1. Pell: "Between you and me, that pink gas at the bottom's worth money. You'd need a tank to bring it home in."
2. Pell: "A class B tank room has one. They do turn up on wrecks, but only a very long way out."

### greta_lesson
- **Who and where:** Greta, at her yard
- **When:** you come near her after you've been alongside a wreck with a room too good for you to cut. **Needs:** `_dock()`
  to remember it, where it already checks `flight.cut_rank` against the room's class
- **Teaches:** you can pay to learn to cut better rooms
- **Replaces:** nothing

1. Greta: "Josie says you found a lovely room and had to leave it there. That's horrible. I'm sorry."
2. Greta: "I can teach you to cut the better ones. It isn't cheap, but I only have to show you once."

### bess_hello
- **Who and where:** Bess, calling across from the Holloway raft
- **When:** the first time you stop beside her raft (`_step_trade()` sets `_raft` to the `holloway` row)
- **Teaches:** trade from your own bow, and what they want
- **Replaces:** no tip. It does the job of the first message you get beside a raft

1. Bess: "Hello! Mind the washing. We've apples and pumpkins to sell, and we'd give a lot for fish or bottles."
2. Bess: "You can trade from your own bow, dear. The last person who jumped across landed on the teapot."

### tam_bands
- **Who and where:** Old Tam, calling across from the Holloway raft
- **When:** you stop beside the raft after you've been down to the second band (`flight.band_reached >= 2`), on a later
  stop than Bess's hello
- **Teaches:** deeper is hotter, faster and rougher
- **Replaces:** nothing. The two messages about the bands in `_update_hud()` can stay in the logbook

1. Tam: "You've been in the second band, it's all over your paint! I flew that for thirty years."
2. Tam: "The third one fills a tank faster than anything, and it hits harder too. I never had the nerve."
3. Tam: "If you go, come back and tell me. If it isn't loud, lie."

### greta_paid_off
- **Who and where:** Greta, at her yard
- **When:** the counter closes and `flight.debt` has just reached 0
- **Teaches:** the yard's cheaper for you now
- **Replaces:** no tip. It does the job of the "all paid off" message in `_on_yard()`

1. Greta: "That's the last of it, so she's yours. I can't even tell you off about the paintwork now."
2. Greta: "You'll pay a fifth less here from today. Don't tell the others, they'll all want to be liked."

---

## Every old tip, and where it went

This is every `_tell(...)` key in main.gd, so nothing's been missed.

| Tip | Where it goes |
|---|---|
| `gathering` | josie_current, and elias_fill gets you there |
| `too_high` | elias_fill |
| `vent` | josie_vent |
| `warn`, `rough` | josie_rough |
| `oxygen_seen`, `oxygen_start` | josie_oxygen |
| `oxygen_stale` | josie_smoke |
| `time` | josie_wheel |
| `wreck`, `city` | josie_wreck |
| `home_heat` | josie_home_heat |
| `trade_first` | josie_heavy |
| `struck`, `static` | josie_struck, elias_struck, and the robot's own warning |
| `floor`, `no_power`, `no_heat`, `hungry` | josie_sinking |
| `slip` | josie_slip |
| `foul_air` | josie_foul, sen_foul |
| `ember_gas` | josie_ember |
| `ember_tank` | pell_ember has the part about selling it. The rest is for later, see below |
| `reached_<number>` | josie_wreck the first time. After that it stays in the logbook |
| `broken`, `oxygen_low`, `pipes_full` | The robot already says these in his agreed lines. The longer words stay in the logbook |
| `oxygen_out` | Stays in the logbook, and the gauge flashes. The robot's already shouted by then |
| `enough` | Stays in the logbook. The "what's next" box already tells you to climb out |
| `city_fender` | Stays in the logbook. You've bumped the pier, and you know |
| `junk`, `level`, `boiler_valve` | Nobody. From reading the code, they only come up in the older ships |
| `filter_room`, `foul_tank`, `foul_full`, `ember_boost` | Not written yet. They need a class C tank room or better, which is well after the first stretch. Sen should have the first three and Josie the last |

The smaller tips sent from hands.gd are `scoop_valve` (josie_oxygen), `keeps_going` (josie_wheel), and `bolted`, `heavy`
and `crank_empty`, which can stay as they are.

## What a normal first trip sounds like

Before you leave you hear from Greta, Marlow twice, Greta again, Elias and Josie. That's thirteen boxes, and you can skip
any of them. In the air you'll usually hear josie_current, josie_rough, josie_wreck, josie_mask, josie_heavy and
josie_home_heat, then one or two of josie_vent, josie_oxygen and josie_wheel depending on what you do. At home it's Greta
twice and Marlow once. If that's too much before the first cast off, marlow_fill is the first one to drop, because Greta
could say it instead.
