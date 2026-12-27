# What people say

**In the game since 2026-12-13.** main.gd starts every talk here the first time it matters (check "missions" plays the
first ones), and the lines live in `prototypes/playable-ship/people.gd`, so change them there and here together. This covers the first stretch: starting a new voyage, the first trip out, fitting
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
- **Nobody talks while you're across on a wreck.** The radio's on the ship.
- **Everything said is kept** on that person's card in the logbook, so skipping a talk never loses anything.
- **Josie's in the Watchtower, not on your ship** (Steve, 2026-12-13). She can see where you are and what the weather's doing.
  She can't see inside your ship, so she asks or goes by what she hears, and she says "you" and never "we".

`{debt}` is the sum you owe, with the money's name, filled in by the game (`OpenSky.money(flight.debt)`). No line says the
name of the city, the money or the robot, so all of those can still change.

**What a programmer needs to know about the triggers.** Each one names something main.gd, hands.gd or hud.gd already knows
or already does. "Once" can be kept the way tips are now, as a key in `_told`, which is saved with the voyage. A few need
a small new thing, and those say **needs:**. The main ones are a person standing in a set place (a row in `city.gd`'s
`_people_out()`) and checking how close you are to them (`player.position.x` against `_city.position.x` plus theirs).

---

## Part 0: the talks the first missions added (2026-12-13)

These go with the new order of the first four missions, which is in
[the progression proposal](../progression-proposal.md): Greta's test flight, heat for the Holloways, Marlow's lost crate and
then the hold.

### greta_early
- **Who and where:** Greta, at the bottom of your gangway
- **When:** you come home from the test flight and the tank still isn't nine tenths full
- **Teaches:** keep at it, and nobody minds

1. Greta: "Back already? I don't mind. But she isn't full yet and I said full. Have another go."

### greta_flown
- **Who and where:** Greta, at the bottom of your gangway
- **When:** you come home with the tank filled. She pays you on the spot, so there's no going to the office
- **Teaches:** who to see next, and that the station's free from now on

1. Greta: "You came back! And she's full! I wasn't counting the minutes. Who told you I was counting?"
2. Greta: "This is for your trouble. Go and see Marlow at the mission office. He's got somebody who needs you."
3. Greta: "And Elias will fill her for nothing from now on. He's the one by the big tanks."

### greta_hold
- **Who and where:** Greta, at her yard
- **When:** you come near her with the first three jobs done and the hold not taken yet
- **Teaches:** growing the ship starts here

1. Greta: "Three trips and you came back from every one. Right. Let's make her bigger."
2. Greta: "She wants a hold and I know where there's one going spare. It's up on the board at the mission office."

### marlow_kit
- **Who and where:** Marlow, at the mission office
- **When:** you use the office with his own job up (`survey_kit`), before the board opens
- **Teaches:** there's a crate to fetch off a wreck

1. Marlow: "Bess called in on the radio. She used the word lovely four times. I counted."
2. Marlow: "Now I've one of my own for you. I signed for a survey kit and it's sitting on a wreck."

### elias_wait
- **Who and where:** Elias, at the Flue station
- **When:** you use the station before Greta's test flight is done
- **Teaches:** why he won't fill her yet

1. Elias: "Not yet. Greta wants to see you fill her yourself first. Come and see me after that."

### josie_full
- **Who and where:** Josie, over the radio
- **When:** the tank's nine tenths full on the test flight. **Now**
- **Teaches:** time to climb and come home

1. Josie: "You're full! Look at that bar! Now come up out of there and head for the lights. That's us."

### josie_pier
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `city`, once you've been away from the pier. **Now**
- **Teaches:** how to tie up at home

1. Josie: "Nearly home! Stop beside the pier and then throw your line from the bow. Greta's waving."

### josie_under
- **Who and where:** Josie, over the radio
- **When:** you push against the city with the beacon on something east of it. **Now**
- **Teaches:** the way east is underneath

1. Josie: "You can't go through us! Drop down and go right under the city. There's plenty of room below."

### josie_raft
- **Who and where:** Josie, over the radio
- **When:** you come near the raft the beacon's on. **Now**
- **Teaches:** how to stop beside a raft

1. Josie: "See the washing? That's the Holloways! Stop right beside them and they'll shout across to you."

### bess_cold
- **Who and where:** Bess, calling across from the Holloway raft
- **When:** you stop beside her with the job `holloway_heat` taken
- **Teaches:** hand it over from your own bow

1. Bess: "You came! The burner's been out since last night and Tam's wearing every hat he owns."
2. Bess: "Can you pass us forty from your tank, dear? Do it from your bow. We'll hold the pipe."

### bess_short
- **Who and where:** Bess, calling across from the Holloway raft
- **When:** you try to hand the heat over with less than forty in the tank. After the first time it's a few words beside you
- **Teaches:** go and scoop some more

1. Bess: "You haven't enough to spare, dear. Go down and find a bit more. We've waited this long."

### bess_thanks
- **Who and where:** Bess, calling across from the Holloway raft
- **When:** you hand the heat over. It takes the place of `bess_hello`
- **Teaches:** they trade as well

1. Bess: "Oh that's lovely. It's lit! Tam's taken a hat off. That money's yours and don't you argue."
2. Bess: "We sell apples and pumpkins and we'd give a lot for fish or bottles. Just ask from your bow."

---

## Part 1: before you go

### greta_hello
- **Who and where:** Greta, on the pier at the bottom of your gangway
- **When:** a new voyage has started (`new_voyage()`), you're tied up, `flight.standing` is 0, and you step off the ship
  within reach of her. **Needs:** her standing at the gangway until this is done, and at her yard after it
- **Teaches:** you owe for the ship, the heat's in the storm, and scooping it is the first job
- **Replaces:** no tip. It does the job of the robot's opening message in the logbook

1. Greta: "There she is. Yours to fly today and yours for good once you've paid me the {debt}."
2. Greta: "I haven't put much in her tank. I want to see you fill it yourself before you go anywhere far."
3. Greta: "The heat's in the storm under the city. Find a streak that glows and put her bow in it."
4. Greta: "Then bring her home. Cast off from the wheel when you're ready. I'll be stood right here."

### marlow_board
- **Who and where:** Marlow, at the mission office
- **When:** the first time you use the office with the Holloways' job up, before the board opens
- **Teaches:** jobs come from here, and somebody's waiting on this one
- **Replaces:** nothing

1. Marlow: "Welcome. You'll be the new one in the shipwright's little boat, so I've started a page for you."
2. Marlow: "There's only the one job up today. The Holloways have no heat and they're a long way from anybody."

### marlow_fill
- **Who and where:** Marlow, at the mission office
- **When:** the board closes with the Holloways' job taken, and you haven't used the Flue station yet
- **Teaches:** fill up before you leave
- **Replaces:** nothing

1. Marlow: "Do see Elias at the Flue station before you go. Bess wants forty and you'll need the rest yourself."

### greta_cutting
- **Who and where:** Greta, at her yard, which you pass on the way to the Flue station
- **When:** you come near her with the job `first_room` taken (`Jobs.state(flight, "first_room") == Jobs.TAKEN`), or you
  use the yard, whichever's first
- **Teaches:** how to find and cut out a room, and that its crate stays shut until you're at a yard
- **Replaces:** no tip. It comes ahead of the messages in `_dock()` and `_cut_free()` about the lit room and the crate

1. Greta: "You took the job? Good. Get the barge alongside and climb down her ladder. You want the room that's lit."
2. Greta: "It'll come away as a crate when you cut it out. Don't try opening it out there. That's my job."

### elias_fill
- **Who and where:** Elias, at the Flue station
- **When:** the first time you use the station (`_on_city("fuel")`), just after the tanks fill
- **Teaches:** filling up is free, and one tank isn't enough for a long trip

1. Elias: "That's her full. No charge. The heat comes up the Flue whether we sell it or not."
2. Elias: "It won't last you. Fill up again on the way out and again on the way back."
3. Elias: "Carry more than you need. Everybody I ever went out to fetch was carrying just enough."

---

## Part 2: the first trip

### josie_hello
- **Who and where:** Josie, over the radio
- **When:** you take the wheel for the first time after casting off from the city (`_leave_city()` has run, then `at_wheel`)
- **Teaches:** who'll be talking to you out there
- **Replaces:** nothing

1. Josie: "Hello! This is the Watchtower. That's me. I can see the whole sky from up here and now I can see you."
2. Josie: "I'll tell you what's coming. You do the flying. Wave if you can hear me! I can't see you waving."

### josie_current
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `gathering` (`flight.flow_scoop > 0.1`). **Now**
- **Teaches:** you've found a hot current, and what it fills
- **Replaces:** `gathering`

1. Josie: "That's it! You're in a hot current! Stay in it and watch your heat bar. I love this bit."

### josie_vent
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `vent` (the tank's full and the vent's blowing). **Can wait**
- **Teaches:** the tank's full, so there's no reason to stay down
- **Replaces:** `vent`

1. Josie: "You're blowing heat out of your vent. Your tank must be full! You can come up out of there."

### josie_rough
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `warn` (a rough patch is coming and isn't on the screen yet, in
  `_update_warnings()`), which gives up to 14 seconds. **Now**
- **Teaches:** what the dark patches do, and to go over or under
- **Replaces:** `warn`, `rough`

1. Josie: "Dark cloud ahead of you! It's rough in there and it breaks things. Go over it or under it!"

### josie_oxygen
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `oxygen_seen` (an oxygen patch is near and you're in the storm), but only once
  there's some room in the oxygen tank, so you're never sent to fill a full one. **Can wait**
- **Teaches:** pale patches are the only air you can breathe, and how the lever works
- **Replaces:** `oxygen_seen`, `oxygen_start`, and `scoop_valve` in hands.gd

1. Josie: "See that pale patch near you? That's air you can breathe. There isn't any other sort out there."
2. Josie: "Pull the lever by the heat tank over to oxygen and then fly the scoop through it."
3. Josie: "Put the lever back to heat when you're done. I've forgotten that twice."

### josie_wheel
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `keeps_going` in hands.gd (you let go of the wheel while she's under way).
  **Can wait**
- **Teaches:** the ship flies on without you
- **Replaces:** `time`, and `keeps_going` in hands.gd

1. Josie: "You can let go of the wheel if you need to. She'll carry on the way she's going."

### josie_wreck
- **Who and where:** Josie, over the radio
- **When:** the first time one of the tips `reached_<number>` would show (you've come near the wreck the beacon's on, in
  `_step_sky()`). **Now**
- **Teaches:** how to tie up to a wreck
- **Replaces:** `wreck`, and `city` as well, because it's done the same way at the pier

1. Josie: "That's her! Slow right down beside her and then throw your line across from the bow."

### josie_mask
- **Who and where:** Josie, over the radio
- **When:** the first wreck comes alongside (`_dock()`), while you're still on your own ship. **Now**
- **Teaches:** your mask runs down outside and fills up again indoors
- **Replaces:** no tip. It explains the "watch your air" in the messages in `_dock()`

1. Josie: "Your mask's good for about a minute out in the open. It fills up again in any of your rooms."
2. Josie: "So pop back when it's low. I can't hear you over there and I do worry."

### josie_heavy
- **Who and where:** Josie, over the radio
- **When:** you've cast off from a wreck for the first time (`_cast_off()`) with more aboard than when you tied up.
  **Needs:** `hold_used()` remembered from when you tied up. **Can wait**
- **Teaches:** weight costs heat
- **Replaces:** `trade_first`

1. Josie: "You're sitting lower than you were. It'll take more heat to climb with all that aboard."

### josie_home_heat
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `home_heat` (you're a fair way out, in `_step_home()`). **Can wait**
- **Teaches:** the pale mark on the heat bar
- **Replaces:** `home_heat`

1. Josie: "See the pale mark on your heat bar? That's how much it takes to get home from where you are."
2. Josie: "It moves when you do. If you ever get down near it you drop everything and find a current."

---

## Part 3: home again, and the first room

### greta_crate
- **Who and where:** Greta, at her yard
- **When:** you're tied up with a room in a crate for the first time (`_crated_rooms()` isn't empty), and you come near
  her, use the yard, or hold the key on the crate. It comes before the building screen opens
- **Teaches:** you choose where it goes, and you can change your mind
- **Replaces:** no tip. It does the job of the "take that crate to the shipwright" message in `_dock_city()`

1. Greta: "You got it out in one piece! I'd have bet against you. Come on. Let's get it open."
2. Greta: "It can go anywhere that joins on to her. Hate it tomorrow and I'll move it for nothing."

### greta_fitted
- **Who and where:** Greta, at her yard
- **When:** the building screen closes and a room's been built in for the first time (`_on_ship_changed()` with a room in
  `bill["unpacked"]`)
- **Teaches:** balloons are the limit on growing
- **Replaces:** nothing
- **Note:** box 2 only shows if the job `first_room` is ready to hand in

1. Greta: "Look at that. She left here looking like a bathtub and she's come back a bathtub with plans."
2. Greta: "Go and tell Marlow it's done. That job of mine pays."
3. Greta: "She won't lift much more on that balloon. Find another room you like and we'll talk about a bigger one."

### marlow_paid
- **Who and where:** Marlow, at the mission office
- **When:** the board closes after you've handed in his crate, which is the first job you hand in at the office
- **Teaches:** Greta's next. The rest is a pat on the back
- **Replaces:** nothing

1. Marlow: "My survey kit! It's all here. I've gone over your name in ink. It was only pencil until now."
2. Marlow: "Greta's been in twice asking for you. Something about a hold. She's at her yard."

### greta_debt
- **Who and where:** Greta, at her yard
- **When:** the counter closes after the first time you pay some of it off (`_on_yard("pay")`), and you still owe her
- **Teaches:** what paying it off gets you
- **Replaces:** nothing

1. Greta: "Thank you. You'd be amazed how many people sail off and forget that bit."
2. Greta: "I'll do your work cheaper once it's all paid. I'd hurry up if I were you."

### pell_hello
- **Who and where:** Pell, at his shop
- **When:** the first time you use the chandler (`_on_city("chandler")`), before the counter opens
- **Teaches:** what sells, and that he'll say who pays more
- **Replaces:** nothing

1. Pell: "If it isn't nailed down I'll buy it. Fruit, fish, bottles, crystals. I'd even find room for a pumpkin."
2. Pell: "And I'll tell you if somebody pays more than me. You'd only hear it from Odile anyway."

### odile_hello
- **Who and where:** Odile, at the Kettle
- **When:** the first time you use the Kettle (`_on_city("kettle")`), before the counter opens
- **Teaches:** different people pay different prices
- **Replaces:** nothing

1. Odile: "Have you eaten? No. I can tell. Bring me fish and I'll pay you more than Pell does."
2. Odile: "Does he mind? Of course he minds. It's good for him."

---

## Part 4: the first time it matters

These can happen on the first trip or the tenth.

### josie_struck
- **Who and where:** Josie, over the radio
- **When:** after the first lightning strike that did harm (the tip `struck`), once `flight.charge` is back under 0.05 and
  you're out of rough air. **Can wait**
- **Teaches:** why it struck, and how to stop it happening again
- **Replaces:** `struck`, `static` (the robot still shouts the warning himself)

1. Josie: "I saw that from here! That was lightning! Are you all right?"
2. Josie: "It builds up when you hang about near a dark cloud. Get away when the rigging sparks and it'll die down."

### elias_struck
- **Who and where:** Elias, at the Flue station
- **When:** the next time you use the station after you've been struck (`_told` has `struck`), and you've no storm battery
- **Teaches:** there's a room that turns lightning into heat
- **Replaces:** the part of `struck` about the storm battery

1. Elias: "Lightning got you. It got me once. I've worked indoors ever since."
2. Elias: "Look for a storm battery that's still whole on a wreck and cut it out. It turns a strike into heat."

### josie_sinking
- **Who and where:** Josie, over the radio
- **When:** the tank's empty for the first time while you're flying (`flight.tank < 0.05`). **Now**
- **Teaches:** you can always get out of it
- **Replaces:** `floor`, `no_power`, `no_heat`, `hungry`

1. Josie: "You're dropping. Is your tank empty? It's all right! There's loads of heat where the clouds glow."
2. Josie: "That's right at the bottom. Point yourself at it and you'll come back up. Everybody does this once."

### josie_random
- **Who and where:** Josie, over the radio
- **When:** the first time you can see a wreck nobody's sent you to (`_random_seen()` stops being `Vector2.INF`). **Now**,
  because the wreck won't wait
- **Teaches:** other wrecks turn up, they sink, and you can turn aside
- **Replaces:** nothing

1. Josie: "There's a wreck near you that isn't on Marlow's board and she's sinking. Will you go? Say yes."

### josie_too_full
- **Who and where:** Josie, over the radio
- **When:** the first time the ship won't cast off because she's too full (the branch in `_cast_off()` that calls
  `hud.no`). **Now**
- **Teaches:** something has to stay behind, and a hold gives you more space
- **Replaces:** nothing. The few words beside you stay as they are
- **Note:** box 2 only shows if she has no cargo hold

1. Josie: "Why aren't you moving? Too much aboard? Carry a crate back, or throw things out from your inventory."
2. Josie: "A proper cargo hold would fix it. I'm not nagging. I'm just saying it out loud."

### josie_slip
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `slip` (a crate's about to slide). **Now**
- **Teaches:** tie things down
- **Replaces:** `slip`

1. Josie: "What's that scraping? Is that your cargo? Tie it down before it leaves without you!"

### greta_broken
- **Who and where:** Greta, at her yard
- **When:** the first time you use the yard (`_on_city("repair")`) with something broken (`flight.parts` has a `BROKEN` in
  it)
- **Teaches:** pay her, or buy a part and mend it yourself for less
- **Replaces:** nothing. The robot teaches mending himself, in one of his agreed lines

1. Greta: "What have you done to her? No. Don't tell me. I'll only be upset."
2. Greta: "I'll mend it if you pay me. It's cheaper to buy a part and do it yourself. Keep a few aboard."

### josie_smoke
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `oxygen_stale` (`flight.stale > 0.6`). **Can wait**
- **Teaches:** something's got in with the oxygen, and it clears
- **Replaces:** `oxygen_stale`

1. Josie: "You're coughing. Did you scoop something in with your oxygen? Lever back to heat and it'll clear."

### josie_foul
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `foul_air` (the scoop's mouth is in the green), and she has no foul air tank yet
  (`flight.foul_holds()` is 0). **Now**
- **Teaches:** the green haze spoils your oxygen
- **Replaces:** `foul_air`

1. Josie: "You're in the green! That's foul air! If your lever's on oxygen it's going straight in with yours."
2. Josie: "Put the lever back to heat or get out of the green. Either's fine. Quickly's better."

### sen_foul
- **Who and where:** Doctor Sen, beside the shut chart room
- **When:** you come near her after you've met foul air (`_told` has `foul_air`). **Needs:** her standing there
- **Teaches:** foul air's worth having once you've the right room for it
- **Replaces:** the part of `foul_air` about the class C tank room

1. Sen: "You've been in the green! It's all over your scoop. What did it smell of? Be as rude as you like."
2. Sen: "A class C tank room has a separate tank for it. Fit one of those and it can't get into your oxygen."
3. Sen: "Then bring back all you can. Pell will pay you for it and my chemists will take it off him."

### josie_ember
- **Who and where:** Josie, over the radio
- **When:** the same moment as the tip `ember_gas` (the scoop's mouth is in the pink glow). **Now**
- **Teaches:** what it is, and to scoop it as heat
- **Replaces:** `ember_gas`

1. Josie: "You've found ember gas! It's hotter than any current. Lever on heat and straight through the pink!"

### pell_ember
- **Who and where:** Pell, at his shop
- **When:** the first time you use the chandler after you've met ember gas (`_told` has `ember_gas`), and she's nowhere to
  keep it (`flight.ember_holds()` is 0)
- **Teaches:** there's a room worth going a long way for
- **Replaces:** the part of `ember_tank` about selling it

1. Pell: "Between you and me, that pink gas at the bottom's worth money. You'd need a tank to bring it home in."
2. Pell: "A class B tank room has one. They do turn up on wrecks but only a very long way out."

### greta_lesson
- **Who and where:** Greta, at her yard
- **When:** you come near her after you've been alongside a wreck with a room too good for you to cut. **Needs:** `_dock()`
  to remember it, where it already checks `flight.cut_rank` against the room's class
- **Teaches:** you can pay to learn to cut better rooms
- **Replaces:** nothing

1. Greta: "Josie says you found a lovely room and had to leave it there. That's horrible. I'm sorry."
2. Greta: "I can teach you to cut the better ones. It isn't cheap but I only have to show you once."

### bess_hello
- **Who and where:** Bess, calling across from the Holloway raft
- **When:** the first time you stop beside her raft (`_step_trade()` sets `_raft` to the `holloway` row)
- **Teaches:** trade from your own bow, and what they want
- **Replaces:** no tip. It does the job of the first message you get beside a raft

1. Bess: "Hello! Mind the washing. We've apples and pumpkins to sell and we'd give a lot for fish or bottles."
2. Bess: "You can trade from your own bow, dear. The last person who jumped across landed on the teapot."

### tam_bands
- **Who and where:** Old Tam, calling across from the Holloway raft
- **When:** you stop beside the raft after you've been down to the second band (`flight.band_reached >= 2`), on a later
  stop than Bess's hello
- **Teaches:** deeper is hotter, faster and rougher
- **Replaces:** nothing. The two messages about the bands in `_update_hud()` can stay in the logbook

1. Tam: "You've been in the second band! It's all over your paint! I flew that for thirty years."
2. Tam: "The third one fills a tank faster than anything. Hits harder too. I never had the nerve."
3. Tam: "Come back and tell me if you go. Was it loud? If it wasn't loud you can lie."

### greta_paid_off
- **Who and where:** Greta, at her yard
- **When:** the counter closes and `flight.debt` has just reached 0
- **Teaches:** the yard's cheaper for you now
- **Replaces:** no tip. It does the job of the "all paid off" message in `_on_yard()`

1. Greta: "That's the last of it. She's yours. I can't even tell you off about the paintwork now."
2. Greta: "You'll pay a fifth less here from today. Don't tell the others or they'll all want to be liked."

## Part 5: work that isn't fetching (2026-12-13)

These go with the jobs in `TRIPS` in open_sky.gd, which turn up once she has her hold. What each job asks for is on its card at
the mission office, so you can do all three without hearing any of this.

### odile_soup
- **Who and where:** Odile, by the Kettle
- **When:** you walk up to her with the soup job taken
- **Teaches:** soup goes cold quicker up in the wind

1. Odile: "It's soup for the Long Table. Will it stay hot? Not for long. Why are you still here?"
2. Odile: "It keeps better down low where the storm's warm. I know it's rough down there. It's very good soup."

### odile_fed
- **Who and where:** Odile, by the Kettle
- **When:** you walk up to her after the Long Table's had its soup
- **Teaches:** nothing

1. Odile: "The Long Table sent my pot back clean! Nobody sends it back clean. Was it still hot when you got there?"
2. Odile: "No. Don't tell me. Let me enjoy the pot."

### sen_deep
- **Who and where:** Doctor Sen, in the street
- **When:** you walk up to her with the reading taken and not made yet
- **Teaches:** how deep to go

1. Doctor Sen: "Go down to where the currents run white. Your gauges will remember how deep you went."
2. Doctor Sen: "Could you also remember the smell? I haven't got a gauge for that."

### sen_read
- **Who and where:** Doctor Sen, in the street
- **When:** you walk up to her once she's had a reading
- **Teaches:** nothing

1. Doctor Sen: "I've written your number on the wall. The book was upstairs and I couldn't wait."
2. Doctor Sen: "And the smell? Eggs? Everybody says eggs. I was so hoping for something else."

### elias_strikes
- **Who and where:** Elias, by the Flue station
- **When:** you walk up to him with the lightning job taken and not finished
- **Teaches:** lightning builds up beside a dark cloud, and to mend her first

1. Elias: "Stay close to a dark cloud until the rigging sparks. Then stay a bit longer."
2. Elias: "I know what I've just asked you to do. I'd fix anything that's broken before you go."

### elias_caught
- **Who and where:** Elias, by the Flue station
- **When:** you walk up to him after he's had his three strikes
- **Teaches:** nothing

1. Elias: "Three strikes and it isn't even warm. I've been frightened of them all these years."
2. Elias: "I'm still not going out there."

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

Before you leave you hear from Greta, Marlow twice, Greta again and Elias. That's eleven boxes, and you can skip
any of them. In the air Josie says hello, and then you'll usually hear josie_current, josie_rough, josie_wreck, josie_mask, josie_heavy and
josie_home_heat, then one or two of josie_vent, josie_oxygen and josie_wheel depending on what you do. At home it's Greta
twice and Marlow once. If that's too much before the first cast off, marlow_fill is the first one to drop, because Greta
could say it instead.

## The first sight of each city (2026-12-22)

Josie, over the radio, the first time you see each one. They're in `people.gd`. What passers-by say in the street is in `passers.gd`.

- **Highstair:** "That's Highstair! I've had it down on my chart as a smudge on the lens." / "You can't get in from that side. Go right
  under it, and tie up at the bottom street."
- **Cinder:** "What do you mean, there are lamps? You're in the fire. There isn't anything in the fire." / "That'll be Cinder, then. I've
  told everybody for years that somebody made it up. Go and have a look!"
- **Elsewhere:** "That's Elsewhere, right in front of you! Quick, before it's somewhere else."

## Chapter two, Highstair (2026-12-22)

What the people there say is in `chapters.gd`. These two are in `people.gd`.

- **Fig**, once you're out of the city with the job: "The top of the stairs? That's out of one of mine!" / "It's the city that kept building
  upwards because nobody would tell it to stop." / "Somebody at the top counted the clouds and could never get them to add up. You always
  wanted that one twice." / "Your dad told me that one. He said it was out west, in all that white. I thought he'd made it up." / "Ansel, I don't
  think they were stories. I think he was telling me where they'd been."
- **Josie**, the first time you come near one of the black clouds without a lamp: "See that big black cloud? It's been there longer than I have, and it
  never moves." / "Ships have gone in for a look, but not one of them had a light that was any use. I'd go round if I were you."
- **Josie**, the first time you take the lamp into one: "You've gone right into the black one and I can still see you! There's a great big glow
  coming out of it!" / "What's in there? No, look where you're going first. Then tell me what's in there."
- **Josie**, when you bring the page home: "I've got the page! It's their way down, or the top of it. It just stops at the bottom edge."

## Chapter three, Cinder (2026-12-24)

What the people there say is in `chapters.gd`. These are in `people.gd`.

- **Fig**, once you're out of the city with the job: "Stopped for the night? Oh, that's the one about the cold ships!" / "Your dad said a ship
  that runs out of heat doesn't crash. She sinks to the fire and stops there for the night." / "He said there was a whole town of them
  down there that never got up in the morning." / "You wouldn't go to sleep until I'd done all their voices." / "It'd be right down in the fire, out
  east where it never stops thundering. Go carefully."
- **Josie**, when you bring Cinder's page home: "This one's been under the fire and it still reads! It's more of their way down, from deeper than
  my chart goes." / "It runs off the bottom edge as well. How many pages did they cut out of this thing?"
- **Josie**, once all three pages are home, Elsewhere's as well: "Your gran's heard. Fig told her, and now he's hiding in the engine room. She wants to talk to you."
- **The cook off the Onion Run**, coming aboard: "Oh, thank goodness, a ship that goes up as well as down. I only went out for onions."
- The words about the Needle, the rod and the battery are the street people's, in `chapters.gd` ("c_rod", "c_drum", "c_weight" and "c_battery").

## Chapter four, Elsewhere (2026-12-25)

What people say in the street is in `chapters.gd`, and the radio talks are in `people.gd`. The words are development's first guesses, so they're Steve's to change.

- **Fig, about the note** (`fig_drift`): "That's the town that cut its own ropes!" Your mum told the story better, and she did the axe.
- **The one with the crate:** "We're all very nice to visitors, but nobody tells them anything. You only ever get the one visit, you see." When you go back: "You came back! Everybody, look, they came back!"
- **The rigger:** "New canvas tears the first time the wind leans on it."
- **The child with the kite:** "Gran said paper that good ought to fly, so we made this."
- **Vender, as the race starts** (`vender_race`): "I bought supper for that whole town, and nobody would tell me a thing." And after it (`vender_beaten`): "Your father would have gone on about it for a week."
- **Josie, with the last page** (`josie_drift`): "It's got jam on it, and a hole where the string went." The three pages join up, from over the weather to right down past the fire.
