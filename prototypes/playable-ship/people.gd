extends RefCounted
## The people in the game: who they are, for their cards in the logbook, and what they say in the big framed box.
## Their notes are in docs/story. main.gd starts each talk the first time it matters (start_talk, and everything
## that calls it). Steve said the first stretch could go in on 2026-12-13, but names and lines are still easy to change. Names, jobs and lines are only written here, so they're easy to change.

## The order they're listed in. Each has a portrait in pictures/people/<key>.png and a face for the cog, <key>_face.png.
## "thing" is what's drawn on the scrap of paper, pictures/people/<key>_thing.png, or "" for none.
const PEOPLE: Dictionary[String, Dictionary] = {
	"greta": {"name": "Greta Hobb", "says": "Greta", "job": "Shipwright", "thing": "Her folding rule",
		"about": "Greta sold you your ship, and she'd quite like to be paid for it. She can tell what's wrong with a boat from the noise it makes coming in, and she'll say so before you've tied up. She's built more ships than she can remember, and she can tell you where every one of them is now, apart from two. She doesn't bring those up, but she'll always come out to look when you tie up.",
		"good": "Knowing where a room ought to go", "bad": "A ship that's late"},
	"josie": {"name": "Josie Tuck", "says": "Josie", "job": "The Watchtower", "thing": "Her unfinished chart",
		"about": "Josie watches the sky from the top of the tallest tower and talks to every ship that's out in it. She has a telescope, a radio and a chart she's drawn herself. She's cheerful about storms and cross about smudges. The bottom of the chart is still blank because nobody can see that far down. She'd love you to tell her what's there.",
		"good": "Reading weather, and getting ships home", "bad": "Sending somebody the wrong way"},
	"elias": {"name": "Elias Scrubbar", "says": "Elias", "job": "Chief Engineer", "thing": "His claw, the Iron Finch",
		"about": "Elias keeps the heat running under the city. Before that he spent years taking wrecks apart, until lightning came down on his own ship and he decided to work indoors. He doesn't say much, and most of what he does say is about valves. He won't take money for a full tank, because he's seen what happens to people who tried to save on one.",
		"good": "Tinkering, gas and heat, grabbing hooks", "bad": "Lightning, and hulls that creak"},
	"marlow": {"name": "Harbourmaster Marlow", "says": "Marlow", "job": "Mission Office", "thing": "His ledger",
		"about": "Marlow runs the mission office and writes everything down. The pier only has room for one ship, so every arrival gives him a bad ten minutes, and he's been trying to get a second one built for years. He's fussy about forms and generous about nearly everything else, though he'd probably want you to sign something to say so.",
		"good": "Lists, and finding work for people", "bad": "Two ships arriving at once"},
	"pell": {"name": "Pell", "says": "Pell", "job": "Chandler", "thing": "His hand scales",
		"about": "Pell buys nearly anything and knows everybody's business, because people talk while he's counting. He'll even tell you when somebody else pays better, since he'd never be able to keep it to himself. He's lost more stock to the weather than he likes to talk about, and he talks about it most days.",
		"good": "Prices, gossip, sums in his head", "bad": "Empty shelves"},
	"odile": {"name": "Odile", "says": "Odile", "job": "Cook, the Kettle", "thing": "Her ladle",
		"about": "Odile feeds half the city from one stove, and she'd like you to sit down and eat before you tell her anything. She pays more than anybody for fish because she can't bear a short menu. Her brother has a workshop and her mother had the best copper pans in town, and you'll hear about both of them while it cooks.",
		"good": "Making three fish feed thirty", "bad": "An empty pan"},
	"sen": {"name": "Doctor Sen", "says": "Doctor Sen", "job": "Looks after the city's air", "thing": "Her sample jar",
		"about": "Doctor Sen looks after the bubble of good air over the city, and she's never quite happy with it. She wants to know how far down the storm goes and what it's made of, and she'd go herself if anybody else could be trusted with her gauges. She remembers every reading you bring her. Your name might take a bit longer.",
		"good": "Telling you what you're breathing", "bad": "The gauge dropping in the night"},
	"bess": {"name": "Bess Holloway", "says": "Bess", "job": "The Holloway raft", "thing": "A child's mask",
		"about": "Bess keeps the Holloway raft going, which is three old ships tied together, several children and a great many pumpkins. Most of her neighbours left to look for somewhere warmer, and her family stayed. Her brother Will flew ahead to test the air and never came back, so she asks everybody who passes whether they've seen a little yellow ship.",
		"good": "Growing things in tubs", "bad": "The burner going out at night"},
	"tam": {"name": "Old Tam", "says": "Old Tam", "job": "Retired pilot", "thing": "His height gauge",
		"about": "Tam flew the second band for thirty years until he ran out of ship, and he'll tell you it was the best job he ever had. Now he patches the Holloways' raft and makes parts on his lathe. He never dared go down to the third band, and he'd like somebody to tell him what he missed. He'd like it to have been loud.",
		"good": "Turning scrap into parts", "bad": "Hearing it wasn't that hot after all"},
	"robot": {"name": "P4.RR.0T", "says": "P4.RR.0T", "job": "Ship's robot", "thing": "",
		"about": "Nobody's sure what he was built for. He floats along behind you, shines his lamp on whatever's broken and stays there until you've mended it, and shouts if there's lightning about. He won't leave the ship. When you go across to a wreck he waits by the bow, and he's still there when you come back.",
		"good": "Finding what's broken", "bad": "Getting off"},
	# Ansel's family and Captain Vender, who only ever talk to you over the radio.
	"fig": {"name": "Uncle Fig", "says": "Fig", "job": "Your uncle, on the radio", "thing": "",
		"about": "Fig brought you up with your gran on her ship, up in orbit. He told you every story there is about your mum and dad, a bit bigger every time, and he always stopped at the same place. He's the one who got you down here. He calls when your gran's asleep.",
		"good": "A good story", "bad": "Your gran finding out"},
	"nora": {"name": "Grandma Nora", "says": "Gran", "job": "Your gran, a long way up", "thing": "",
		"about": "Your gran has been everywhere there is to go, and she brought you up on her ship in orbit with Fig. She swore she'd never come back to this planet. She knows more about the night your mum and dad went than anybody, and she never told you any of it.",
		"good": "Being right", "bad": "This planet"},
	"vender": {"name": "Captain Vender", "says": "Vender", "job": "Captain of a much bigger ship", "thing": "",
		"about": "Vender's ship is three times the size of anything at the pier and he'd like you to notice. He was after the same thing as your parents twelve years ago, and he never stopped. He buys everybody's supper and he remembers all their names.",
		"good": "Letting other people do the finding", "bad": "Coming second"},
	"artimus": {"name": "Artimus", "says": "Dad", "job": "Your dad", "thing": "",
		"about": "Your dad went down to look for the core with your mum when you were three, and he's been there ever since. He left P4 on the pier and he's missed him nearly as much as soup. Most of the stories Fig told you were his to start with.",
		"good": "Stories, and robots", "bad": "Pumpkin"},
	"gesta": {"name": "Gesta", "says": "Mum", "job": "Your mum", "thing": "",
		"about": "Your mum worked out which night the storm would open, and she was right. Then she worked out which night it would open again, and she was right about that too. She's kept the Pneuma Horizon in one piece for twelve years with a forge and whatever she could find.",
		"good": "Sums, and mending things", "bad": "Waiting"},
}

## What they say. "when" is "city" for somebody standing in front of you, where you press a key for the next box. The others
## come over the radio and go by themselves: "now" is no use later, and "later" can go straight in the logbook if
## somebody's only just been talking. {debt} is what you owe, filled in when it's said.
const TALKS: Dictionary[String, Dictionary] = {
	# In the opening (cutscene.gd). The last line is Steve's own. What she nearly says about his face comes out in "greta_horizon".
	"greta_deal": {"who": "greta", "when": "city", "lines": [
		"You're the one who came in on the big ferry, aren't you? You've been up and down this street for days.",
		"Marlow says you've asked behind every door for something to fly. You never asked me.",
		"Well, that's her. I built her myself and I've been waiting for somebody daft enough to want her.",
		"I know you can't pay for her. Go out and find some work, and bring me the {debt} a bit at a time.",
		"Have we met? You've a look of somebody. No, never mind.",
		"But before I let you just run off with my property, you've gotta show me you know how the cloud sea works!",
	]},
	"greta_hello": {"who": "greta", "when": "city", "lines": [
		"There she is. Yours to fly today and yours for good once you've paid me the {debt}.",
		"I haven't put much in her tank. I want to see you fill it yourself before you go anywhere far.",
		"The heat's in the storm under the city. Find a streak that glows and put her bow in it.",
		"Then bring her home. Cast off from the wheel when you're ready. I'll be stood right here.",
	]},
	"greta_early": {"who": "greta", "when": "city", "lines": [
		"Back already? I don't mind. But she isn't full yet and I said full. Have another go.",
	]},
	"greta_flown": {"who": "greta", "when": "city", "lines": [
		"You came back! And she's full! I wasn't counting the minutes. Who told you I was counting?",
		"This is for your trouble. Go and see Marlow at the mission office. He's got somebody who needs you.",
		"And Elias will fill her for nothing from now on. He's the one by the big tanks.",
	]},
	"greta_hold": {"who": "greta", "when": "city", "lines": [
		"Three trips and you came back from every one. Right. Let's make her bigger.",
		"She wants a hold and I know where there's one going spare. It's up on the board at the mission office.",
	]},
	"marlow_board": {"who": "marlow", "when": "city", "lines": [
		"Welcome. You'll be the new one in the shipwright's little boat, so I've started a page for you.",
		"There's only the one job up today. The Holloways have no heat and they're a long way from anybody.",
	]},
	"marlow_fill": {"who": "marlow", "when": "city", "lines": [
		"Do see Elias at the Flue station before you go. Bess wants forty and you'll need the rest yourself.",
	]},
	"marlow_kit": {"who": "marlow", "when": "city", "lines": [
		"Bess called in on the radio. She used the word lovely four times. I counted.",
		"Now I've one of my own for you. I signed for a survey kit and it's sitting on a wreck.",
	]},
	"greta_cutting": {"who": "greta", "when": "city", "lines": [
		"You took the job? Good. Get the barge alongside and climb down her ladder. You want the room that's lit.",
		"It'll come away as a crate when you cut it out. Don't try opening it out there. That's my job.",
	]},
	"elias_wait": {"who": "elias", "when": "city", "lines": [
		"Not yet. Greta wants to see you fill her yourself first. Come and see me after that.",
	]},
	"elias_fill": {"who": "elias", "when": "city", "lines": [
		"That's her full. No charge. The heat comes up the Flue whether we sell it or not.",
		"It won't last you. Fill up again on the way out and again on the way back.",
		"Carry more than you need. Everybody I ever went out to fetch was carrying just enough.",
	]},
	"josie_hello": {"who": "josie", "when": "now", "lines": [
		"Hello! This is the Watchtower. That's me. I can see the whole sky from up here and now I can see you.",
		"I'll tell you what's coming. You do the flying. Wave if you can hear me! I can't see you waving.",
	]},
	"josie_current": {"who": "josie", "when": "now", "lines": [
		"That's it! You're in a hot current! Stay in it and watch your heat bar. I love this bit.",
	]},
	"josie_full": {"who": "josie", "when": "now", "lines": [
		"You're full! Look at that bar! Now come up out of there and head for the lights. That's us.",
	]},
	"josie_under": {"who": "josie", "when": "now", "lines": [
		"You can't go through us! Drop down and go right under the city. There's plenty of room below.",
	]},
	"josie_pier": {"who": "josie", "when": "now", "lines": [
		"Nearly home! Stop beside the pier and then throw your line from the bow. Greta's waving.",
	]},
	"josie_raft": {"who": "josie", "when": "now", "lines": [
		"See the washing? That's the Holloways! Stop right beside them and they'll shout across to you.",
	]},
	"josie_vent": {"who": "josie", "when": "later", "lines": [
		"You're blowing heat out of your vent. Your tank must be full! You can come up out of there.",
	]},
	"josie_rough": {"who": "josie", "when": "now", "lines": [
		"Dark cloud ahead of you! It's rough in there and it breaks things. Go over it or under it!",
	]},
	"josie_oxygen": {"who": "josie", "when": "later", "lines": [
		"See that pale patch near you? That's air you can breathe. There isn't any other sort out there.",
		"Pull the lever by the heat tank over to oxygen and then fly the scoop through it.",
		"Put the lever back to heat when you're done. I've forgotten that twice.",
	]},
	"josie_wheel": {"who": "josie", "when": "later", "lines": [
		"You can let go of the wheel if you need to. She'll carry on the way she's going.",
	]},
	"josie_wreck": {"who": "josie", "when": "now", "lines": [
		"That's her! Slow right down beside her and then throw your line across from the bow.",
	]},
	"josie_mask": {"who": "josie", "when": "now", "lines": [
		"Your mask's good for about a minute out in the open. It fills up again in any of your rooms.",
		"So pop back when it's low. I can't hear you over there and I do worry.",
	]},
	"josie_heavy": {"who": "josie", "when": "later", "lines": [
		"You're sitting lower than you were. It'll take more heat to climb with all that aboard.",
	]},
	"josie_home_heat": {"who": "josie", "when": "later", "lines": [
		"See the pale mark on your heat bar? That's how much it takes to get home from where you are.",
		"It moves when you do. If you ever get down near it you drop everything and find a current.",
	]},
	"greta_crate": {"who": "greta", "when": "city", "lines": [
		"You got it out in one piece! I'd have bet against you. Come on. Let's get it open.",
		"It can go anywhere that joins on to her. Hate it tomorrow and I'll move it for nothing.",
	]},
	"greta_fitted": {"who": "greta", "when": "city", "lines": [
		"Look at that. She left here looking like a bathtub and she's come back a bathtub with plans.",
		"Go and tell Marlow it's done. That job of mine pays.",
		"She won't lift much more on that balloon. Find another room you like and we'll talk about a bigger one.",
	]},
	"marlow_paid": {"who": "marlow", "when": "city", "lines": [
		"My survey kit! It's all here. I've gone over your name in ink. It was only pencil until now.",
		"Greta's been in twice asking for you. Something about a hold. She's at her yard.",
	]},
	"greta_debt": {"who": "greta", "when": "city", "lines": [
		"Thank you. You'd be amazed how many people sail off and forget that bit.",
		"I'll do your work cheaper once it's all paid. I'd hurry up if I were you.",
	]},
	"pell_hello": {"who": "pell", "when": "city", "lines": [
		"If it isn't nailed down I'll buy it. Fruit, fish, bottles, crystals. I'd even find room for a pumpkin.",
		"And I'll tell you if somebody pays more than me. You'd only hear it from Odile anyway.",
	]},
	"odile_hello": {"who": "odile", "when": "city", "lines": [
		"Have you eaten? No. I can tell. Bring me fish and I'll pay you more than Pell does.",
		"Does he mind? Of course he minds. It's good for him.",
	]},
	"josie_struck": {"who": "josie", "when": "later", "lines": [
		"I saw that from here! That was lightning! Are you all right?",
		"It builds up when you hang about near a dark cloud. Get away when the rigging sparks and it'll die down.",
	]},
	"elias_struck": {"who": "elias", "when": "city", "lines": [
		"Lightning got you. It got me once. I've worked indoors ever since.",
		"Look for a storm battery that's still whole on a wreck and cut it out. It turns a strike into heat.",
	]},
	"josie_sinking": {"who": "josie", "when": "now", "lines": [
		"You're dropping. Is your tank empty? It's all right! There's loads of heat where the clouds glow.",
		"That's right at the bottom. Point yourself at it and you'll come back up. Everybody does this once.",
	]},
	"josie_highstair": {"who": "josie", "when": "now", "lines": [
		"That's Highstair! I've had it down on my chart as a smudge on the lens.",
		"You can't get in from that side. Go right under it, and tie up at the bottom street.",
	]},
	"josie_cinder": {"who": "josie", "when": "now", "lines": [
		"What do you mean, there are lamps? You're in the fire. There isn't anything in the fire.",
		"That'll be Cinder, then. I've told everybody for years that somebody made it up. Go and have a look!",
	]},
	"josie_elsewhere": {"who": "josie", "when": "now", "lines": [
		"That's Elsewhere, right in front of you! Quick, before it's somewhere else.",
	]},
	"fig_stairs": {"who": "fig", "when": "now", "lines": [
		"The top of the stairs? That's out of one of mine!",
		"It's the city that kept building upwards because nobody would tell it to stop.",
		"Somebody at the top counted the clouds and could never get them to add up. You always wanted that one twice.",
		"Your dad told me that one. He said it was out west, in all that white. I thought he'd made it up.",
		"Ansel, I don't think they were stories. I think he was telling me where they'd been.",
	]},
	"josie_page": {"who": "josie", "when": "now", "lines": [
		"I've got the page! It's their way down, or the top of it. It just stops at the bottom edge.",
	]},
	"fig_cold": {"who": "fig", "when": "now", "lines": [
		"Stopped for the night? Oh, that's the one about the cold ships!",
		"Your dad said a ship that runs out of heat doesn't crash. She sinks to the fire and stops there for the night.",
		"He said there was a whole town of them down there that never got up in the morning.",
		"You wouldn't go to sleep until I'd done all their voices.",
		"It'd be right down in the fire, out east where it never stops thundering. Go carefully.",
	]},
	"josie_deep": {"who": "josie", "when": "now", "lines": [
		"This one's been under the fire and it still reads! It's more of their way down, from deeper than my chart goes.",
		"It runs off the bottom edge as well. How many pages did they cut out of this thing?",
	]},
	"fig_drift": {"who": "fig", "when": "now", "lines": [
		"Oh, I know who that is! That's the town that cut its own ropes!",
		"They never could agree where to live, so somebody took an axe to the moorings. Now they live everywhere.",
		"Your mum told that one better than I do. She did the axe.",
		"She always said it was no good looking for them. You had to ask whoever saw them last.",
	]},
	"josie_drift": {"who": "josie", "when": "now", "lines": [
		"It's got jam on it, and a hole where the string went, and it's the best thing I've ever seen!",
		"That's all three, and they join up! That's the way they went, from over the weather to right past the fire.",
		"I still don't know what they thought was at the bottom. But I've never had a chart with a bottom before.",
	]},
	"vender_race": {"who": "vender", "when": "now", "lines": [
		"Ahoy the little boat! Is that a sail? How charming.",
		"I bought supper for that whole town, and nobody would tell me a thing.",
		"Never mind. I can see it from here. Good day to you!",
	]},
	"vender_beaten": {"who": "vender", "when": "now", "lines": [
		"Well. That was nicely flown. Your father would have gone on about it for a week.",
		"Keep your bit of paper. I know what night it is, and now I know whose stern to follow.",
		"Most kind, as ever.",
	]},
	"josie_gran": {"who": "josie", "when": "now", "lines": [
		"Your gran's heard. Fig told her, and now he's hiding in the engine room. She wants to talk to you.",
	]},
	"josie_gloom": {"who": "josie", "when": "now", "lines": [
		"See that big black cloud? It's been there longer than I have, and it never moves.",
		"Ships have gone in for a look, but not one of them had a light that was any use. I'd go round if I were you.",
	]},
	"josie_lit": {"who": "josie", "when": "now", "lines": [
		"You've gone right into the black one and I can still see you! There's a great big glow coming out of it!",
		"What's in there? No, look where you're going first. Then tell me what's in there.",
	]},
	"josie_random": {"who": "josie", "when": "now", "lines": [
		"There's a wreck near you that isn't on Marlow's board and she's sinking. Will you go? Say yes.",
	]},
	"josie_too_full": {"who": "josie", "when": "now", "lines": [
		"Why aren't you moving? Too much aboard? Carry a crate back, or throw things out from your inventory.",
		"A proper cargo hold would fix it. I'm not nagging. I'm just saying it out loud.",
	]},
	"josie_slip": {"who": "josie", "when": "now", "lines": [
		"What's that scraping? Is that your cargo? Tie it down before it leaves without you!",
	]},
	"greta_broken": {"who": "greta", "when": "city", "lines": [
		"What have you done to her? No. Don't tell me. I'll only be upset.",
		"I'll mend it if you pay me. It's cheaper to buy a part and do it yourself. Keep a few aboard.",
	]},
	"josie_smoke": {"who": "josie", "when": "later", "lines": [
		"You're coughing. Did you scoop something in with your oxygen? Lever back to heat and it'll clear.",
	]},
	"josie_foul": {"who": "josie", "when": "now", "lines": [
		"You're in the green! That's foul air! If your lever's on oxygen it's going straight in with yours.",
		"Put the lever back to heat or get out of the green. Either's fine. Quickly's better.",
	]},
	"sen_foul": {"who": "sen", "when": "city", "lines": [
		"You've been in the green! It's all over your scoop. What did it smell of? Be as rude as you like.",
		"A class C tank room has a separate tank for it. Fit one of those and it can't get into your oxygen.",
		"Then bring back all you can. Pell will pay you for it and my chemists will take it off him.",
	]},
	"josie_ember": {"who": "josie", "when": "now", "lines": [
		"You've found ember gas! It's hotter than any current. Lever on heat and straight through the pink!",
	]},
	"pell_ember": {"who": "pell", "when": "city", "lines": [
		"Between you and me, that pink gas at the bottom's worth money. You'd need a tank to bring it home in.",
		"A class B tank room has one. They do turn up on wrecks but only a very long way out.",
	]},
	"greta_lesson": {"who": "greta", "when": "city", "lines": [
		"Josie says you found a lovely room and had to leave it there. That's horrible. I'm sorry.",
		"I can teach you to cut the better ones. It isn't cheap but I only have to show you once.",
	]},
	"bess_cold": {"who": "bess", "when": "city", "lines": [
		"You came! The burner's been out since last night and Tam's wearing every hat he owns.",
		"Can you pass us forty from your tank, dear? Do it from your bow. We'll hold the pipe.",
	]},
	"bess_short": {"who": "bess", "when": "city", "lines": [
		"You haven't enough to spare, dear. Go down and find a bit more. We've waited this long.",
	]},
	"bess_thanks": {"who": "bess", "when": "city", "lines": [
		"Oh that's lovely. It's lit! Tam's taken a hat off.",
		"Tam! You've left the valve open and had the whole tank off them!",
		"I'm so sorry dear. Here's a bit extra for it and don't you argue. Josie will know what to do.",
		"We sell apples and pumpkins and we'd give a lot for fish or bottles. Just ask from your bow when you're back.",
	]},
	"bess_hello": {"who": "bess", "when": "city", "lines": [
		"Hello! Mind the washing. We've apples and pumpkins to sell and we'd give a lot for fish or bottles.",
		"You can trade from your own bow, dear. The last person who jumped across landed on the teapot.",
	]},
	"tam_bands": {"who": "tam", "when": "city", "lines": [
		"You've been in the second band! It's all over your paint! I flew that for thirty years.",
		"The third one fills a tank faster than anything. Hits harder too. I never had the nerve.",
		"Come back and tell me if you go. Was it loud? If it wasn't loud you can lie.",
	]},
	"odile_soup": {"who": "odile", "when": "city", "lines": [
		"It's soup for the Long Table. Will it stay hot? Not for long. Why are you still here?",
		"It keeps better down low where the storm's warm. I know it's rough down there. It's very good soup.",
	]},
	"odile_fed": {"who": "odile", "when": "city", "lines": [
		"The Long Table sent my pot back clean! Nobody sends it back clean. Was it still hot when you got there?",
		"No. Don't tell me. Let me enjoy the pot.",
	]},
	"sen_deep": {"who": "sen", "when": "city", "lines": [
		"Go down to where the currents run white. Your gauges will remember how deep you went.",
		"Could you also remember the smell? I haven't got a gauge for that.",
	]},
	"sen_read": {"who": "sen", "when": "city", "lines": [
		"I've written your number on the wall. The book was upstairs and I couldn't wait.",
		"And the smell? Eggs? Everybody says eggs. I was so hoping for something else.",
	]},
	"elias_strikes": {"who": "elias", "when": "city", "lines": [
		"Stay close to a dark cloud until the rigging sparks. Then stay a bit longer.",
		"I know what I've just asked you to do. I'd fix anything that's broken before you go.",
	]},
	"elias_caught": {"who": "elias", "when": "city", "lines": [
		"Three strikes and it isn't even warm. I've been frightened of them all these years.",
		"I'm still not going out there.",
	]},
	# The story, missions 5 to 8 (docs/story/storyline.md). Old Tam's tale is Steve's own words, as he wrote it.
	"tam_gesta": {"who": "tam", "when": "city", "lines": [
		"Bess says you're Gesta's boy. I told her she wants her eyes testing.",
		"Then you came out on deck and I saw your chin. Sit down a minute. Mind the teapot.",
		"Fit those patches to the keel from your bow first. I'm old but I'm not daft.",
	]},
	"tam_tale": {"who": "tam", "when": "city", "lines": [
		"Your mother sat on that crate every time they tied up here. She always wanted the same story.",
		"Once, there was one moon. Two lovers so closely intertwined to appear as one. Soul mates.",
		"But over time there was a falling out, not an asteroid or an explosion but a drift in orbit.",
		"One moved away a little at a time, the other stayed firm and resolute. The seeker, and the solid.",
		"Eventually this conflict between them grew so fierce that it became the storm planet itself.",
		"But once in a great while these two quarreling lovers eyes' meet and a path through the storm appears,",
		"where calm skies appear and it is said they both cry diamond tears of regret at what they've become.",
		"Then the regret turns back to rage and the storm ignites once again.",
		"I said it was a story for babies. Your mother said so was flying.",
		"Most people laugh at the next bit. Your mum and dad thought the path was real.",
		"They worked out when it would open and they went. Nobody's seen them since.",
		"Go and ask Greta about them. She knows more than she lets on.",
	]},
	"fig_hello": {"who": "fig", "when": "now", "lines": [
		"Is this thing on? Ansel! It's Fig. Your gran's asleep so I've got the radio.",
		"How's the sky down there? Is it all clouds? Tell me it's all clouds.",
		"Somebody's told you about your mum and dad. I can hear it in how you're breathing.",
		"I always stopped the story early. Your gran made me promise. Don't tell her I called.",
	]},
	"greta_horizon": {"who": "greta", "when": "city", "lines": [
		"Tam's told you, then. I could see it on you from the end of the pier.",
		"I knew you the first day. I helped build your parents' ship when I was an apprentice. The Pneuma Horizon.",
		"Best thing I ever put a hammer to. She's one of the two I can't tell you where she is now.",
		"The week before they went your mum sold an old hauler. She had me fit a little map room in her first.",
		"She hid something in it. I've put it up on the board. I'm still not sure I ought to have.",
	]},
	"greta_piece": {"who": "greta", "when": "city", "lines": [
		"It's a bit of chart. That's your dad's writing and that's your mum crossing it out.",
		"There's a wreck marked on it. Josie will know her. Josie knows every wreck there is.",
		"Don't go showing it round the city. People will only talk.",
	]},
	"vender_hail": {"who": "vender", "when": "now", "lines": [
		"Ahoy the little boat! Don't trouble yourself with the box. We had it open an hour ago.",
		"Captain Vender. You'll have heard of me. No? You will.",
		"You've got his chin. I liked him. I'd still have beaten him down there.",
		"We were out there the same night they went, twelve years back. We were late.",
		"Whatever they found they found it without us.",
		"Keep looking for the rest. I'll be along behind you. Most kind.",
	]},
	"marlow_vender": {"who": "marlow", "when": "city", "lines": [
		"Your box was empty? I'm sorry. Captain Vender's been in the Kettle all afternoon buying everybody's supper.",
		"He asked after you by name. I didn't like the way he said it.",
		"Josie's been asking after you too. She sounded excited. She always sounds excited.",
	]},
	"josie_sums": {"who": "josie", "when": "now", "lines": [
		"I've got their notebook open on my chart. It's all sums. Pages and pages of moons.",
		"I checked them three times. They're right. Ilo and Maren come round to opposite sides again soon.",
		"Not in years. Soon.",
		"I told Marlow and he laughed. I told Doctor Sen and she went for a lie down.",
		"I'm not saying I believe it. I'm saying I'm watching.",
	]},
	"fig_sums": {"who": "fig", "when": "now", "lines": [
		"Josie got through to me. Lovely woman. She talks faster than I do.",
		"She read me your mum's sums. I had to sit down and I was already sitting down.",
		"I'm going to have to tell your gran. I'm sorry. Fly carefully for a day or two.",
	]},
	"nora_call": {"who": "nora", "when": "now", "lines": [
		"Ansel, it's your gran. Don't say anything yet, because Fig's told me all of it.",
		"I've been everywhere there is to go. I wasn't ever going back there.",
		"The last time I heard your mum and dad they were calling from up high like this.",
		"They'd worked out the night the path opens and they were going down after it.",
		"I told them not to and they went anyway. Fig told you they'd retired rich, and that was my idea.",
		"I don't think they're dead. I never have, and that's been the hardest part.",
		"Now you come home. I'll send your fare on the next ship up.",
		"You're not coming, are you? You've got your mother's chin and she never listened to me either.",
		"Then let Greta make that ship fit to go all the way down, and you call me before you go.",
	]},
	"josie_where": {"who": "josie", "when": "now", "lines": [
		"I've laid every piece of it over my chart, and your mum's crossing out isn't a mistake.",
		"It's a line straight down, far out west, further than anybody goes.",
		"And the moons are nearly there. Look up next time you're over the weather.",
		"I'll tell you the night as soon as I'm sure. Be ready when I do.",
	]},
	# The night (night.gd).
	"nora_night": {"who": "nora", "when": "now", "lines": [
		"It's your gran. Josie says you're up high, so I thought I'd catch you.",
		"I'm not going to tell you to come home. I've had all week to think of what else to say.",
		"I was cross with them, the last time. I had the radio in my hand and I was cross.",
		"So I'm not cross with you. Have you eaten? Go on, then. Go and get them.",
	]},
	"josie_opens": {"who": "josie", "when": "now", "lines": [
		"It's stopped. Everything's stopped! I can hear people opening their windows.",
		"There's a hole in it, Ansel. It goes all the way down. They were right!",
	]},
	# How fast she is, before you go and again if he's beaten you. {speed} is her speed as the yard shows it.
	"greta_slow": {"who": "greta", "when": "now", "lines": [
		"Before you go. Vender's ship does a hundred and thirty, I've timed him. She does {speed}.",
		"You'll not beat him down there in that, however well you fly her.",
		"Another propeller, or a better boiler, and get some weight off her. I'll be in the yard.",
	]},
	"greta_ready": {"who": "greta", "when": "now", "lines": [
		"Vender's ship does a hundred and thirty, I've timed him. She does {speed}, so she's as quick as he is.",
		"The rest's up to you. Stay in the middle, where the air's going down fastest, and keep her off the sides.",
	]},
	"vender_won": {"who": "vender", "when": "now", "lines": [
		"And that's the bottom! Bad luck. You wanted a quicker boat.",
	]},
	"vender_lost": {"who": "vender", "when": "now", "lines": [
		"Well, I'm damned. Your dad never flew like that!",
	]},
	# His mum and dad, at the core (horizon.gd). The first five are all one talk: MEETING in main.gd.
	"artimus_p4": {"who": "artimus", "when": "city", "lines": [
		"That's P4! Gesta, come and look at this! Somebody's got P4 on their boat!",
		"He took one look at where we were going and wouldn't get on. I had to leave him on the pier with Greta.",
		"He's hardly changed. Who's been polishing him?",
	]},
	"gesta_look": {"who": "gesta", "when": "city", "lines": [
		"Artimus, leave the robot alone a minute and look who's brought him.",
	]},
	"artimus_chin": {"who": "artimus", "when": "city", "lines": [
		"Oh. That's my chin.",
	]},
	"gesta_ansel": {"who": "gesta", "when": "city", "lines": [
		"It's my chin, and it's Ansel.",
		"You were three when we went, and you were asleep. I told your gran not to wake you.",
		"I've wished I'd woken you every day since. Look how tall you are. Come here.",
	]},
	"artimus_pumpkin": {"who": "artimus", "when": "city", "lines": [
		"Are you hungry? There's pumpkin. I'm sorry, it's always pumpkin.",
		"If you've got anything on that boat that isn't pumpkin I think I might cry.",
	]},
	"gesta_stuck": {"who": "gesta", "when": "city", "lines": [
		"It shut right behind us, twelve years ago, and it took all four balloons with it.",
		"The air's so thick down here that she just floats on it. It's going back up she can't do.",
		"I can mend most things at this forge, but you can't make balloon cloth on an anvil.",
		"We always knew which night it'd open again. We just had no way of getting up to it.",
		"Is your gran still cross with me? No, don't tell me yet. Tell me on the way up.",
	]},
	"artimus_gems": {"who": "artimus", "when": "city", "lines": [
		"Can you hear it? That's diamonds. They've been keeping me awake for twelve years.",
		"Put your scoop down and have as many as you like. We filled a bucket once, and then we needed the bucket.",
		"Greta's best rooms are down that ladder and this ship's not going anywhere. Take what you can carry.",
		"I'd start with a forge. Your mum won't say so, but she'd hate to leave them both.",
	]},
	# The way out.
	"gesta_shutting": {"who": "gesta", "when": "aboard", "lines": [
		"Did you hear that? That's thunder. It's starting to shut again.",
		"Get what you want off her, love, and we'll see you on your boat. We've a few minutes yet.",
	]},
	"artimus_aboard": {"who": "artimus", "when": "aboard", "lines": [
		"Hello, P4! Did you miss me? I don't think he did, you know. He's pretending he hasn't seen me.",
	]},
	"vender_hit": {"who": "vender", "when": "now", "lines": [
		"Well, that's my propeller gone. I'd only just got her how I like her.",
		"Don't you stop for me. I've got out of worse than this. I can't think when, but I have.",
	]},
	"artimus_vender": {"who": "artimus", "when": "aboard", "lines": [
		"Is that Vender? He still owes me four crates of apples!",
	]},
	"gesta_line": {"who": "gesta", "when": "aboard", "lines": [
		"We've got a line, if you want to throw him one. It's up to you. She'll be slower with him on the end of it.",
	]},
	"vender_line": {"who": "vender", "when": "now", "lines": [
		"I'd not have thrown you one, you know. I'd have waved. Right then, pull!",
	]},
	"vender_thanks": {"who": "vender", "when": "now", "lines": [
		"I owe you for that, and I can't stand owing people. You'll be seeing me.",
	]},
	# Home (cutscene.gd, "homecoming").
	"artimus_ship": {"who": "artimus", "when": "city", "lines": [
		"That's your mother's ship.",
	]},
	"gesta_ship": {"who": "gesta", "when": "city", "lines": [
		"I know whose ship it is, Artimus.",
	]},
	"nora_here": {"who": "nora", "when": "city", "lines": [
		"I said I'd never come back to this planet. Well. Here I am.",
	]},
	"gesta_hello": {"who": "gesta", "when": "city", "lines": [
		"Hello, Mum.",
	]},
	"nora_cross": {"who": "nora", "when": "city", "lines": [
		"Twelve years, Gesta. I told you not to go, and you went.",
		"I've been so cross with you that I didn't know where to put it all. And now look at you. You're so thin.",
		"I'm still cross. I'm going to be cross for a good while yet.",
	]},
	"gesta_right": {"who": "gesta", "when": "city", "lines": [
		"You were right about going. I was right about the night, though.",
	]},
	"nora_right": {"who": "nora", "when": "city", "lines": [
		"Yes. You were right about the night.",
	]},
	"artimus_hello": {"who": "artimus", "when": "city", "lines": [
		"Hello, Nora! You haven't got any soup, have you?",
	]},
	"nora_kettle": {"who": "nora", "when": "city", "lines": [
		"Hello, Artimus. You can carry the bags.",
		"Come on, all of you. I'll put the kettle on.",
	]},
	"nora_ansel": {"who": "nora", "when": "city", "lines": [
		"Not you, not yet. Let me look at you a minute.",
		"You went all the way down there and you fetched them. I don't know what to say to you.",
		"Have you eaten?",
	]},
	# And once they live here.
	"gesta_home": {"who": "gesta", "when": "city", "lines": [
		"Greta's let me loose on the yard's sums. She says they haven't added up since I left.",
		"Your gran and I had breakfast. We didn't say much. It was nice, though.",
		"You'll be off out again, I expect. Go on. I know what it's like.",
	]},
	"artimus_home": {"who": "artimus", "when": "city", "lines": [
		"This is my third bowl. Odile says I can have a fourth if I stop crying on the counter.",
		"She asked me what I'd like in it tomorrow and I said anything that isn't orange.",
	]},
	"nora_home": {"who": "nora", "when": "city", "lines": [
		"I've taken a room over the Kettle. It's only until my ship's ready to go back up.",
		"She's been ready since last week. I had things to do.",
	]},
	"vender_debt": {"who": "vender", "when": "now", "lines": [
		"I've been to see Greta, and you don't owe her a thing. So that's us straight.",
		"If you tell anybody I'm a decent sort I'll say you made it up.",
	]},
	"vender_coin": {"who": "vender", "when": "now", "lines": [
		"I've left you something with Josie. It's what the line was worth to me, so that's us straight.",
		"If you tell anybody I'm a decent sort I'll say you made it up.",
	]},
	"vender_back": {"who": "vender", "when": "now", "lines": [
		"I got myself out of there, you'll be glad to hear. It took me till morning and I swore the whole way up.",
	]},
	"gesta_hurry": {"who": "gesta", "when": "aboard", "lines": [
		"Ansel! Leave the rest of it, we have to go now!",
	]},
	"artimus_carried": {"who": "artimus", "when": "aboard", "lines": [
		"I had to carry you out of there. You'd have stopped for one more boiler, wouldn't you? So would I.",
	]},
	"gesta_climb": {"who": "gesta", "when": "aboard", "lines": [
		"It's pushing all the air up in front of it. Keep to the middle and let it take us!",
	]},
	"gesta_caught": {"who": "gesta", "when": "aboard", "lines": [
		"Is everybody all right? It's thrown us back to the bottom, that's all. Keep to the middle this time.",
	]},
	"gesta_out": {"who": "gesta", "when": "aboard", "lines": [
		"Artimus, look up. That's the sky. I'd forgotten how much of it there is.",
	]},
	"artimus_soup": {"who": "artimus", "when": "aboard", "lines": [
		"Is Odile still doing soup? Ansel, tell me she's still doing soup.",
	]},
	"vender_night": {"who": "vender", "when": "now", "lines": [
		"Twelve years I've waited to see that again! Good evening to you.",
		"I did say I'd follow your stern. I never said I'd stay behind it. After you!",
	]},
	"greta_paid_off": {"who": "greta", "when": "city", "lines": [
		"That's the last of it. She's yours. I can't even tell you off about the paintwork now.",
		"You'll pay a fifth less here from today. Don't tell the others or they'll all want to be liked.",
	]},
}


## Kept once they're loaded. A picture that nothing's holding is gone again before it's drawn.
static var _pics: Dictionary[String, Texture2D] = {}


static func pic(what: String) -> Texture2D:
	if not _pics.has(what):
		_pics[what] = load("res://pictures/people/%s.png" % what)
	return _pics[what]


static func portrait(who: String) -> Texture2D:
	return pic(who)


static func face(who: String) -> Texture2D:
	return pic(who + "_face")


static func thing(who: String) -> Texture2D:
	return null if PEOPLE[who]["thing"] == "" else pic(who + "_thing")
