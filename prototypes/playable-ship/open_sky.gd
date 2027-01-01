extends RefCounted
## The open sky. A new voyage starts tied up at the city, in a ship bought on credit, and the work comes from the
## mission office's board: a patron wants a crate fetched from a wreck, or the yard wants scrap. Taking a job puts
## its wreck in the sky, and it stays there until the job's done. Jobs pay money, money pays off the debt and buys
## repair parts, and one job leads to the plans for a bigger ship. See docs/progression-proposal.md.
##
## Everything here is data, so jobs, patrons, wrecks and prices can change without touching the game's code.

## What the money is called. A stand-in until the setting is chosen.
const MONEY := "crowns"
## What your first ship cost, on credit from the shipwright.
const DEBT := 300
## What a repair part costs in the city.
const PART_PRICE := 15
## What the shipwright asks to teach you to cut out each class of room, D first. A new voyage knows the first already.
const LESSONS: Array[int] = [0, 80, 180, 350]
## What the shipwright charges to mend one break.
const MEND_PRICE := 25
## How much you pay off at a time.
const PAYS_OFF := 50
## Once you owe her nothing, the yard does everything for you at this much of the price. A first guess.
const FRIEND := 0.8
## What the yard gives you for a room still in its crate, class D first, so every room you cut free is worth bringing
## home even if your ship has no use for it.
const ROOM_WORTH: Array[int] = [25, 55, 110, 200]
## How many jobs the board shows at once, besides the ones you've taken.
const BOARD_SIZE := 3

## The people who put work on the board, and the things they've lost. "says" takes the wreck's name, the thing
## and the pay, in the order "order" gives, so a patron's line can be written whichever way round suits them.
const PATRONS: Array[Dictionary] = [
	{"name": "Harbourmaster Marlow", "short": "Marlow", "order": [0, 1, 2], "lost": ["the harbour's survey kit", "a crate of pier bolts", "the old harbour charts"],
		"says": "The %s went down out there with %s aboard. Bring the crate home to the mission office and there's %s in it for you."},
	{"name": "Odile at the Kettle", "short": "Odile", "order": [1, 0, 2], "lost": ["a crate of my spice jars", "my mother's copper pans", "the Kettle's good crockery"],
		"says": "I sent %s out with a carrier, the %s, and she never came back. Fetch the crate for me and I'll pay you %s."},
	{"name": "Doctor Sen", "short": "Doctor Sen", "order": [0, 1, 2], "lost": ["a crate of air-testing glass", "my field notes from the second band", "a case of sample jars"],
		"says": "The %s was carrying %s when she went quiet. I'd like the crate back, sealed, and I'll pay %s for it."},
	{"name": "Pell the chandler", "short": "Pell", "order": [0, 1, 2], "lost": ["a crate of lamp oil", "a crate of rope and canvas", "my winter stock"],
		"says": "My order's out there on the %s, %s, and it's no good to anybody floating in the weather. Bring the crate in for %s."},
]
## Names for the wrecks the jobs send you to.
const WRECK_NAMES: Array[String] = [
	"Pennywhistle", "Saltgrass", "Little Bertha", "Hollow Oak", "Morrow's Pride", "Tallow", "Dun Heron", "Second Thoughts",
	"Kittiwake", "Brass Ferret", "Good Intent", "Ashby", "Lark Rising", "Copper Kettle", "Wayfarer", "Low Tide",
]
## How far out a job's wreck lies: how far across from the city, how high, and what the job pays. Further out is
## deeper and pays more. Each job done unlocks the next ring.
const RINGS: Array[Dictionary] = [
	{"across": [200.0, 300.0], "high": [78.0, 88.0], "pay": [40, 55]},
	{"across": [320.0, 520.0], "high": [55.0, 80.0], "pay": [60, 80]},
	{"across": [520.0, 820.0], "high": [30.0, 60.0], "pay": [85, 115]},
	{"across": [800.0, 1200.0], "high": [5.0, 40.0], "pay": [130, 180]},
]

## The jobs that are always there in time, because the game's growth hangs on them. "after" is how many jobs must be
## done before it's on the board. Its wreck is fixed, so it's the same for everyone.
##
## The "lesson" ones are a new voyage's first three trips (Steve, 2026-12-13: the starting ship teaches flying and
## scooping, and growing her comes after). They come one at a time with nothing else on the board, and only for the ship
## you build room by room. "full" is how much of her tank you have to fill out in the storm, "with" is who pays you in
## person on the pier, and "raft" is where you take what they asked for. "built" is "after" for that ship, where it differs.
const STORY: Array[Dictionary] = [
	{"key": "test_flight", "after": 0, "lesson": true, "type": "test", "from": "Greta", "short": "Greta", "with": "greta", "title": "Greta's test flight",
		"ask": "Take her down into the storm under the city, fill her tank in a hot current and bring her home again. I'll be on the pier.",
		"proof": {"full": 0.9}, "pay": 20,
		"thanks": "Greta looked her over from end to end, twice, and paid you."},
	{"key": "holloway_heat", "after": 1, "lesson": true, "type": "deliver", "from": "Bess Holloway", "short": "Holloway", "raft": "holloway", "title": "Heat for the Holloways",
		"ask": "Our burner went out in the night and there's no heat left to light it with. Could somebody bring us some? We're moored out west of the city, up above the cloud.",
		"give": {"heat": 40}, "pay": 35,
		"thanks": "The Holloways' burner's alight again."},
	{"key": "survey_kit", "after": 2, "lesson": true, "type": "fetch", "fetch": true, "from": "Harbourmaster Marlow", "short": "Marlow", "title": "Marlow's lost crate",
		"ask": "The Plain Jane went down with the harbour's survey kit aboard, and it's my signature on the form. She isn't far. Tie up beside her, go across and bring me the sealed crate.",
		"pay": 45, "wreck": {"name": "the Plain Jane", "at": [-140.0, 74.0], "found": "She's a little harbour tender, and there's a sealed crate on her deck with Marlow's mark on it.",
			"log": "Harbour tender Plain Jane. The survey kit's lashed down and dry. Tell Marlow we're sorry about the boat."},
		"salvage": [["parcel", -150.0], ["junk", -50.0], ["junk", 60.0]],
		"thanks": "Marlow ticked off everything in the crate, one thing at a time, and then paid you."},
	{"key": "yard_plans", "after": 2, "type": "plans", "from": "the shipwright", "title": "Plans for a bigger ship",
		"ask": "A yard tender called the Long Shot went down below the safe clouds with the plans for a ship I've always wanted to build. She's called the Second Wind. Bring the plans home, and scrap enough for her frame, and I'll build her for you on my slip.",
		"pay": 85, "wreck": {"name": "the Long Shot", "at": [610.0, 58.0], "found": "She's a yard tender, and there's a long crate of plans lashed amidships.",
			"log": "Yard tender Long Shot. We were taking the Second Wind's plans down to the convoy's yard when the gas went. If you're from Ember Reach, the shipwright will know what to do with them."},
		"salvage": [["ship_plans", -140.0], ["junk", -50.0], ["junk", 30.0], ["junk", 100.0]], "plans": 2,
		"thanks": "The shipwright's already got the plans. Bring them ashore when you're tied up, and the scrap for her frame, and she'll build the Second Wind for you."},
	{"key": "first_room", "after": 0, "built": 3, "mark": 2, "type": "module", "room": ["cargo", "d"], "from": "the shipwright", "title": "A hold of her own",
		"ask": "You can fly her, so now she wants a hold. There's a coal barge out east with a patched-up one still bolted into her. Cut it free and bring the crate home to my yard. We'll unpack it here and you can have it wherever you like on her.",
		"pay": 60, "wreck": {"name": "the Coal Pigeon", "at": [400.0, 66.0], "found": "She's a coal barge, and her hold is about the only room on her that's still whole.",
			"log": "Coal barge Coal Pigeon. The hold's sound, it's the rest of her that went."},
		"salvage": [["module", -150.0, "cargo", "d"], ["junk", -40.0], ["junk", 40.0], ["junk", 100.0]],
		"thanks": "She's got a hold now, so anything you carry down there stays put in a storm."},
	{"key": "first_filter", "after": 4, "built": 7, "mark": 2, "type": "module", "room": ["filter", "d"], "from": "Doctor Sen", "title": "Breathing the bad air",
		"ask": "A class C tank room will catch the green stuff, but then it's only good for selling. A survey ship called the Patient Ember went down with a filter room aboard that scrubs it into air you can breathe. Cut it free, bring the crate home and have it built in at the yard, and the deep's yours for as long as your heat lasts.",
		"pay": 90, "wreck": {"name": "the Patient Ember", "at": [760.0, 40.0], "found": "She's a survey ship, low in the weather, and her filter room has come through it in one piece.",
			"log": "Survey ship Patient Ember. We were sampling the vents when the gas took the burner. The filter room's sound, and it kept us breathing to the end."},
		"salvage": [["module", -150.0, "filter", "d"], ["junk", -40.0], ["junk", 40.0], ["junk", 100.0]],
		"thanks": "With the filter room fitted, foul air's as good as oxygen, once it's scrubbed."},
	# The story, missions 5 to 8 (docs/story/storyline.md): who his parents were, the first piece of their chart, Vender,
	# and their sums. Each waits for the one before it ("story_after"), with an ordinary job or so between, and only
	# comes up for the ship you build ("mark" 4). "crate" is what the fetched crate is called, and "crate_say" what's
	# said about it when you tie up.
	{"key": "tams_keel", "after": 99, "built": 5, "mark": 4, "story_after": "first_room", "type": "deliver", "from": "Old Tam", "short": "Tam", "raft": "holloway", "title": "A patch for Tam's keel",
		"ask": "There's a split along the raft's keel and I can't get down to it any more. Greta's put three repair parts by for me. Would you bring them out and fit them from your bow? Bess says you've a look of somebody.",
		"lend": {"part": 3}, "patches": 3, "pay": 50,
		"thanks": "Tam's keel is sound again."},
	{"key": "first_piece", "after": 99, "built": 6, "mark": 4, "story_after": "tams_keel", "type": "fetch", "fetch": true, "from": "Greta", "short": "Greta", "title": "Your mother's tin box",
		"crate": "the tin box", "crate_say": "The tin box is right down in her map room, three decks under. Her doors will be stuck, so you'll have to force them, and you'll be on your mask the whole way. If it runs low get back up here and go again.",
		"ask": "Your mum sold a hauler called the Bramble and had me fit her a little map room first, right down at the bottom of her. The Bramble went down a long while back, out east. There's a tin box bolted under the chart table. Bring it to me. You'll be on your mask the whole way down, so go with the oxygen full, because that's what fills your mask again if you have to come back up for another go.",
		"pay": 70, "wreck": {"name": "the Bramble", "at": [470.0, 62.0], "deep": true, "found": "She's an old hauler, three decks deep, and her little map room at the bottom's still shut tight.",
			"log": "Hauler Bramble. We bought her cheap off the Horizon's people. There's a tin box in the map room that came with her and nobody's got the key."},
		"salvage": [["parcel", 300.0, 2], ["junk", 120.0, 0], ["junk", -40.0, 1], ["junk", 40.0]],
		"thanks": "Greta opened the tin with a screwdriver. There's a scrap of chart inside in two people's writing."},
	{"key": "second_piece", "after": 99, "built": 8, "mark": 4, "story_after": "first_piece", "type": "fetch", "fetch": true, "from": "Josie", "short": "Josie", "title": "The wreck on the chart",
		"crate": "the box from her chart room", "crate_say": "The box from her chart room is the one we want. Somebody's been aboard her.",
		"ask": "Your scrap of chart has a wreck marked on it and I know her! She's the Sorrel, out west and down in the weather. If your mum and dad left you another piece it'll be on her. You'll want money where this is going, so learn to trade while you're out. The Holloways sell pumpkins for next to nothing and the Long Table pay a fortune for them. Sell them twenty-five crowns' worth and bring me whatever's on her.",
		"proof": {"sold": 25}, "pay": 80, "wreck": {"name": "the Sorrel", "at": [-430.0, 46.0], "found": "She's a fast packet, and somebody's been aboard her not long ago. There are fresh boot marks on her deck.",
			"log": "Packet Sorrel. A. and G. asked us to carry a box for them and not to open it. We haven't. It's in the chart room."},
		"salvage": [["parcel", -150.0], ["junk", -50.0], ["junk", 40.0], ["junk", 110.0]],
		"thanks": "The box was empty apart from a dent in the felt where something used to sit."},
	{"key": "notebook", "after": 99, "built": 10, "mark": 4, "story_after": "second_piece", "type": "fetch", "fetch": true, "from": "Josie", "short": "Josie", "title": "Their notebook",
		"crate": "the oilskin bundle", "crate_say": "The oilskin bundle under her bench is the one we want. Keep it dry.",
		"ask": "I've been through my old charts. Before the Horizon your mum and dad flew a little tender called the Wagtail, and she went down far out east. Vender doesn't know about her. If they wrote anything down it'll be on her.",
		"pay": 90, "wreck": {"name": "the Wagtail", "at": [630.0, 36.0], "found": "She's a little tender, sitting low in the weather, and there's an oilskin bundle wedged under her bench.",
			"log": "Tender Wagtail. We're leaving her here and taking the Horizon on. The workings are in the bundle under the bench, wrapped up dry. A. and G."},
		"salvage": [["parcel", -150.0], ["junk", -50.0], ["junk", 40.0]],
		"thanks": "Josie had the bundle sent up the Watchtower stairs before you'd let go of it."},
	# Chapter two, Highstair (chapters.gd). Its own three jobs are found by talking to people there, so they're never on a board ("town").
	{"key": "h_furnace", "town": "highstair", "after": 99, "type": "chapter", "from": "The glassblower on Low Street", "short": "the glassblower", "title": "The furnace on Low Street", "pay": 60,
		"ask": "The furnace on Low Street has gone out, and it won't catch again without forty heat.", "thanks": "Low Street's furnace is lit."},
	{"key": "h_hoist", "town": "highstair", "after": 99, "type": "chapter", "from": "The porter on Low Street", "short": "the porter", "title": "The stuck hoist", "pay": 90,
		"ask": "Three joints have jumped on the big rail up the side of Highstair, and they can only be reached from a ship.", "thanks": "Highstair's hoist is moving."},
	{"key": "h_glasses", "town": "highstair", "after": 99, "type": "chapter", "from": "The cloud counter on Sun Street", "short": "the cloud counter", "title": "New glasses", "pay": 70,
		"ask": "The cloud counter sat on their glasses. The lenses come from Low Street and the frames from Middle Street.", "thanks": "The cloud counter can see again."},
	{"key": "h_lamp", "town": "highstair", "after": 99, "type": "chapter", "fetch": true, "from": "The glassblower on Low Street", "short": "the glassblower", "title": "A great lamp", "pay": 0,
		"crate": "the big lens", "crate_say": "The lens is in the padded crate. It's the only one that size there is, so don't drop it.",
		"ask": "The glassblower on Low Street will build a great lamp for your bow, if you fetch the lens for it.",
		"wreck": {"name": "the Steady Light", "at": [-1080.0, 24.0], "found": "She's a lightship, painted red once, with a lamp room as tall as a house and no light in it.",
			"log": "Lightship Steady Light. Nobody's come past for a year, so we've been taking turns to wave at ourselves."},
		"salvage": [["parcel", -150.0], ["bottles", -50.0], ["junk", 50.0]],
		"thanks": "There's a great lamp on your bow."},
	{"key": "page_high", "after": 99, "built": 0, "mark": 4, "story_after": "notebook", "before": "call_home", "type": "chapter", "from": "Josie", "short": "Josie", "title": "The top of the stairs",
		"ask": "Somebody's cut a page out of that notebook, very neatly. Your mum's written inside the cover where it went. It says it's with whoever counts the clouds, at the top of the stairs. I've been up every stair in this city. If it doesn't mean anything to you, ask your uncle.",
		"pay": 100, "thanks": "Josie's pinned the page to the middle of her chart already."},
	# Chapter three, Cinder (chapters.gd). The ship that's just come down cold is the second job's wreck, and the page's is under the fire.
	{"key": "c_air", "town": "cinder", "after": 99, "type": "chapter", "from": "The lamplighter in Cinder", "short": "the lamplighter", "title": "Something to breathe", "pay": 70,
		"ask": "Cinder's bottles of good air are nearly empty, and sixty seconds from your oxygen tank would fill them.", "thanks": "Cinder's lamps are burning properly."},
	{"key": "c_cold", "town": "cinder", "after": 99, "type": "chapter", "from": "The messenger in Cinder", "short": "the messenger", "title": "The one who's just come down", "pay": 110,
		"ask": "A ship came down cold east of Cinder with somebody still aboard, and nobody in the town has a ship that flies.",
		"wreck": {"name": "the Onion Run", "at": [700.0, -88.0], "found": "She's a little market boat, quite whole, with cold balloons and one lamp still lit in her cabin.",
			"log": "Market boat Onion Run. Burner's out and the tank's dry. I can see lamps to the west, down here in the fire, which can't be right."},
		"salvage": [["junk", -60.0], ["apples", 40.0]],
		"thanks": "There's one more living in Cinder."},
	{"key": "c_rod", "town": "cinder", "after": 99, "type": "chapter", "fetch": true, "from": "The lamplighter in Cinder", "short": "the lamplighter", "title": "The Needle", "pay": 0,
		"crate": "the copper", "crate_say": "The copper's rolled up in a crate. Be quick, because it isn't going to stop hitting her while we're here.",
		"ask": "The lamplighter will put a lightning rod on your ship, if you fetch the copper for it out of the storm.",
		"wreck": {"name": "the Tall Order", "at": [640.0, -20.0], "found": "She's black from end to end where the lightning's been at her, and there's copper hanging off her in strips.",
			"log": "Trader Tall Order. Eleven strikes since breakfast. The captain's put copper on everything, and I think that's why."},
		"salvage": [["parcel", -150.0], ["junk", -50.0], ["junk", 50.0]],
		"thanks": "There's a lightning rod at your stern."},
	{"key": "c_drum", "town": "cinder", "after": 99, "type": "chapter", "fetch": true, "from": "The ice fisher in Cinder", "short": "the ice fisher", "title": "A drum for the chain", "pay": 80,
		"crate": "the drum", "crate_say": "The drum's unbolted and crated already. Somebody else had the same idea and didn't come back for it.",
		"ask": "The drum that winds the ice fisher's chain has worn through, and there's a good one on a tug that came down cold to the west.",
		"wreck": {"name": "the Big Nora", "at": [330.0, -88.0], "found": "She's a salvage tug, all hooks and winches, and she's stone cold.",
			"log": "Salvage tug Big Nora. We came down here to pull somebody out. If you're reading this, please pull us out."},
		"salvage": [["parcel", -150.0], ["junk", -50.0], ["junk", 50.0]],
		"thanks": "The ice fisher's chain is winding again."},
	{"key": "c_weight", "town": "cinder", "after": 99, "type": "chapter", "fetch": true, "from": "The ice fisher in Cinder", "short": "the ice fisher", "title": "A sinking weight", "pay": 0,
		"crate": "the chain", "crate_say": "The chain's in her bottom locker, three decks under. Her doors will be stuck, and you'll be on your mask the whole way.",
		"ask": "The ice fisher will build a sinking weight for your ship, if you fetch enough chain for it.",
		"wreck": {"name": "the Deep Breath", "at": [180.0, -60.0], "deep": true, "found": "She's a diving ship, three decks deep, and there's a chain hanging out of her that doesn't end in anything.",
			"log": "Diving ship Deep Breath. We let out all but the spare chain and never touched anything. The spare's in the bottom locker."},
		"salvage": [["parcel", 300.0, 2], ["junk", 120.0, 0], ["junk", -40.0, 1], ["junk", 40.0]],
		"thanks": "There's a sinking weight on your deck."},
	{"key": "c_battery", "town": "cinder", "after": 99, "type": "chapter", "fetch": true, "from": "The ice fisher in Cinder", "short": "the ice fisher", "title": "Somewhere to keep it", "pay": 0,
		"crate": "the jars", "crate_say": "The jars are packed in straw, in the crate. There's no air down here at all, so be quick.",
		"ask": "The ice fisher will build a storm battery to keep what your rod catches, for three lumps of fire ice and the jars off a pickle boat.",
		"wreck": {"name": "the Sour Grapes", "at": [425.0, -154.0], "found": "She's a pickle boat, lying on an even keel, and every jar on her deck is still shut.",
			"log": "Pickle boat Sour Grapes. We're sinking, but the onions should be ready by Thursday."},
		"salvage": [["parcel", -150.0], ["bottles", -50.0], ["junk", 50.0]],
		"thanks": "There's a storm battery in a crate for Greta to fit."},
	{"key": "page_cinder", "after": 99, "built": 0, "mark": 4, "story_after": "notebook", "before": "call_home", "type": "chapter", "fetch": true, "from": "Josie", "short": "Josie", "title": "Stopped for the night",
		"crate": "the tin from her safe", "crate_say": "The tin from the captain's safe is the one we want. There's no air down here at all, so be quick.",
		"ask": "There's another page gone from that notebook, further on, and this time it's your dad who's written where it went. He says he left it with the ones who stopped for the night. Does he mean an inn? There are a lot of inns. Ask your uncle.",
		"pay": 100, "wreck": {"name": "the Slow Morning", "at": [540.0, -152.0], "found": "She's lying on her side under Cinder, with a length of the town's chain still shackled to her bow.",
			"log": "Slow Morning, of Cinder. The chain's parted and we're going down slowly, so there's time to write this. The page those two left is in the safe. I said I'd keep it, and I have."},
		"salvage": [["parcel", -150.0], ["junk", -50.0], ["crystal", 40.0], ["junk", 110.0]],
		"thanks": "Josie's pinned the page to her chart and stood back to look."},
	# Chapter four, Elsewhere (chapters.gd). The last page has been made into a kite.
	{"key": "e_post", "town": "elsewhere", "after": 99, "type": "chapter", "from": "The one with the crate in Elsewhere", "short": "the one with the crate", "title": "A parcel for next door", "pay": 80,
		"ask": "Somebody from Elsewhere got off at the Holloway raft and was left behind. Take them their parcel, and then go back and say you did.", "thanks": "Elsewhere always sends you word when it moves."},
	{"key": "e_mast", "town": "elsewhere", "after": 99, "type": "chapter", "fetch": true, "from": "The rigger in Elsewhere", "short": "the rigger", "title": "A mast", "pay": 110,
		"crate": "her mast", "crate_say": "The mast comes apart in three, and it's already packed. There's no air down here at all, so be quick.",
		"ask": "The rigger in Elsewhere will build you a sail. The mast for it is on a clipper that went down through the fire.",
		"wreck": {"name": "the Quick Sister", "at": [235.0, -152.0], "found": "She's a clipper, as thin as a knife, and she looks as if she's still going somewhere.",
			"log": "Clipper Quick Sister. Ember Reach to the Furnace in half a day. We'd have told everybody, but we didn't stop in time."},
		"salvage": [["parcel", -150.0], ["junk", -50.0], ["crystal", 50.0]],
		"thanks": "There's a mast ready for you in Elsewhere."},
	{"key": "e_sail", "town": "elsewhere", "after": 99, "type": "chapter", "fetch": true, "from": "The rigger in Elsewhere", "short": "the rigger", "title": "Old canvas", "pay": 0,
		"crate": "her canvas", "crate_say": "The canvas is folded up in the crate, and it's hardly been rained on. Mind you know which way out is.",
		"ask": "The mast needs canvas, and the best there is went into the black cloud east of Ember Reach.",
		"wreck": {"name": "the Paper Moon", "at": [384.0, -15.0], "found": "She's got all her masts and not one sail up, and somebody's painted a face on the moon at her bow.",
			"log": "Schooner Paper Moon. We took the sails in to be safe. Now there's no wind in here to put them up for."},
		"salvage": [["parcel", -150.0], ["bottles", -50.0], ["junk", 50.0]],
		"thanks": "There's a sail on your deck."},
	{"key": "page_else", "after": 99, "built": 0, "mark": 4, "story_after": ["page_high", "page_cinder"], "before": "call_home", "type": "chapter", "from": "Josie", "short": "Josie", "title": "Not where we left them",
		"ask": "There's one more gone, right at the back, and they've both written where. Your mum's put that they left it with some friends, and your dad's put that the friends won't be where they left them. Well, that's no help at all. How do you put that on a chart? Ask your uncle.",
		"pay": 120, "thanks": "Josie's pinned the last page to her chart, string and all."},
	# Nine: your gran wants you on Josie's long set, and it only reaches her from high over the weather.
	{"key": "call_home", "after": 99, "built": 0, "mark": 4, "story_after": ["page_high", "page_cinder", "page_else"], "from": "Josie", "short": "Josie", "title": "Calling home",
		"ask": "Your gran's been on to Fig and she wants you on my long set herself. It won't reach her through the weather or past all the iron in this city. Take her up high over the top of it and out east past the Long Table, then wait. It's a long way so go with full tanks. Don't look at me like that. Go on.",
		"proof": {"high": 90.0, "far": 850.0}, "pay": 0,
		"thanks": "Josie doesn't ask what your gran said. She puts the kettle on and finds you the good cup."},
	# Ten: Greta makes her fit to go all the way down and bring people back up.
	{"key": "getting_ready", "after": 99, "built": 0, "mark": 4, "story_after": "call_home", "from": "Greta", "short": "Greta", "title": "Getting ready",
		"ask": "If you're going down there you want air for three on the way back up, so fit a tank room. And a forge, because the way down won't be kind to her. Her burners want two amber crystals as well if they're to take her that deep. They grow on the Lantern Rock, far out east and down in the deep, so fill up before you go. Come and show me when she's got the lot.",
		"proof": {"rooms": ["tank", "forge"]}, "give": {"crystal": 2}, "pay": 0,
		"thanks": "Greta went over every rivet twice and said she'd do."},
	# Eleven: the night itself (night.gd).
	{"key": "the_night", "after": 99, "built": 0, "mark": 4, "story_after": "getting_ready", "from": "Josie", "short": "Josie", "title": "Tonight",
		"ask": "It's tonight. One moon goes down in the west just as the other comes up in the east, and there's nothing between them but us. Go far out west, past Highstair, and wait up high over the weather. Marlow says I want a lie down as well. Fill both your tanks, take that weight, and see Greta before you go.",
		"proof": {"depth": -285.0, "depth_words": "whatever's past the bottom of Josie's chart"}, "pay": 0,
		"thanks": "Josie's drawing the rest of her chart, and she won't let anybody talk to her until it's done."},
	# The third ship. When it comes up, and how deep her plans lie, are placeholders until Steve sets them.
	{"key": "horizon_plans", "after": 8, "mark": 2, "type": "plans", "from": "the shipwright", "title": "Plans for the Pneuma Horizon",
		"ask": "When I was an apprentice I helped build a ship called the Pneuma Horizon, and her plans went down with the Gallant Reach, far out to the west and deep in the weather. Bring them home with thirty-six scrap for her frame, and I'll build her for you. She takes the best rooms there are.",
		"pay": 150, "wreck": {"name": "the Gallant Reach", "at": [-800.0, 26.0], "found": "She's a big yard ship, sitting deep in the weather, and her plans are in a long crate amidships.",
			"log": "Yard ship Gallant Reach. We've the Horizon's plans aboard, and the storm's got us. If Ember Reach's yard still stands, take them there."},
		"salvage": [["ship_plans", -140.0], ["junk", -50.0], ["junk", 30.0], ["junk", 100.0]], "plans": 3,
		"thanks": "The shipwright unrolled the plans on her bench and didn't say anything for a long while. Bring them ashore with the scrap, and she'll build the Pneuma Horizon for you."},
]

## The story's steps in order. The moons come nearer with each one you finish, and they line up on the night.
const STORY_STEPS: Array[String] = ["tams_keel", "first_piece", "second_piece", "notebook", "page_high", "page_cinder", "page_else", "call_home", "getting_ready"]


## Work that isn't fetching something off a wreck. One of these is on the board at a time, once the ship has her hold, and
## they come round again. "asks" is how it's put the first time, and then every time after. "raft" is who it's for, and
## "band" is how deep you have to have been before anybody asks.
## "carry" is what you take them. "fresh" means only what you do after taking it counts, and "needs" is the room your ship
## has to have before anybody asks, and "part" is a deck fitting she has to have.
const TRIPS: Array[Dictionary] = [
	{"trip": "soup", "from": "Odile at the Kettle", "short": "Odile", "title": "Supper for the Long Table", "raft": "long_table", "carry": "soup", "pay": 95,
		"asks": ["There's a pot of soup going out to the Long Table and I want it to get there hot. It cools quickest up high in the wind, so don't dawdle. They'll pay you less for it cold.",
			"The Long Table's finished the last pot and they're asking for more. Keep it out of the wind and be quick about it."],
		"thanks": "The Long Table have their supper."},
	{"trip": "reading", "from": "Doctor Sen", "short": "Doctor Sen", "title": "How far down?", "proof": {"depth": -45.0}, "fresh": true, "pay": 70,
		"asks": ["Nobody's sure how deep the storm goes and I'd like a number. Take her down to the third band, where the currents run white, and your gauges will remember it for me.",
			"One number on its own could just be a mistake, so I'd like another. Would you go down to the white currents again and bring me back a reading?"],
		"thanks": "Doctor Sen copied the number off your gauges, read it back to you twice and paid you."},
	{"trip": "strikes", "from": "Elias", "short": "Elias", "title": "Three strikes", "proof": {"caught": 3}, "fresh": true, "needs": "storm", "pay": 90,
		"asks": ["I want to know what three strikes do to a storm battery, and I'm not going out there to find out. Let yours catch three and then bring it home so I can look at it.",
			"Your battery looked all right after the last three. I'd like to see it after three more."],
		"thanks": "Elias put his ear to the battery, nodded and paid you."},
	{"trip": "under", "from": "Josie", "short": "Josie", "title": "What's under the fire?", "band": 3, "part": "sinker", "fresh": true, "pay": 160,
		"proof": {"depth": -140.0, "depth_words": "a dive down through the fire, into the dark underneath"},
		"asks": ["My chart stops at the fire because everybody does. But things sink through it, so there has to be something underneath. And now you've got that weight from Cinder, so you can go and look. Go on, then come back and tell me what to draw!",
			"I've drawn what you told me and now there's a hole in the middle of it. Could you go down under the fire again and tell me what's in the gap?"],
		"thanks": "Josie made you say it all again slowly while she drew, and glued another sheet on the bottom of her chart."},
]
## How long a pot of soup takes to go cold, up in the wind. It lasts twice as long down in the storm, where it's warm.
const SOUP_COLD_IN := 170.0
const SOUP_KEEPS := 0.5
## What it fetches while it's hot, once it's only warm, and cold. It's warm below the first of SOUP_IS, and cold below the second.
const SOUP_PAYS: Array[float] = [1.0, 0.75, 0.5]
const SOUP_IS: Array[float] = [0.5, 0.12]


## Which of TRIPS a job is, by its key, or "".
static func trip_of(key: String) -> String:
	for t: Dictionary in TRIPS:
		if key.begins_with(String(t["trip"])) and key.trim_prefix(String(t["trip"])).is_valid_int():
			return t["trip"]
	return ""


## One of TRIPS made into a job for the board. "n" numbers it, and "done" is how many times you've done it before.
static func make_trip(t: Dictionary, n: int, done: int) -> Dictionary:
	var j: Dictionary = t.duplicate(true)
	j["key"] = "%s%d" % [t["trip"], n]
	j["type"] = "trip"
	j["ask"] = t["asks"][mini(done, t["asks"].size() - 1)]
	j.erase("asks")
	return j


# --- Trade: goods from wrecks sell in the city and at the rafts, and each raft sells its own goods cheap ---

## Prices are for one of a thing (one apple, one pumpkin); the game always shows the whole sum, so nobody has to work
## it out. A raft sells by the crate, and has a few crates of each to spare, more coming in as time goes by.
const CITY_BUYS: Dictionary[String, int] = {"apples": 2, "bottles": 3, "fish": 3, "pumpkin": 10, "crystal": 9, "fire_ice": 12, "diamond": 15}
## Nobody talks about wanting these until you've got some to sell.
const UNHEARD: Array[String] = ["diamond"]
const KETTLE_BUYS: Dictionary[String, int] = {"fish": 4}
## What the chandler pays for ember gas, for each of the measures her ember tank holds (a full Second Wind's is 40).
const EMBER_PRICE := 1
## And for foul air, which the city's chemists want: it's harder to come by, deep down.
const FOUL_PRICE := 2
const RAFT_STOCK := 2
## Seconds for a raft to get another crate in, of each thing it sells.
const RAFT_RESTOCK := 90.0
## The rafts: families of the old convoy who stayed up here, moored together. Each floats where it is, and you trade
## with them from your own deck once you've stopped beside them. "at" is where your ship stops; the raft floats just
## off your bow.
const RAFTS: Array[Dictionary] = [
	{"key": "holloway", "name": "the Holloway raft", "folk": "the Holloways", "at": [-300.0, 80.0],
		"found": "Three small ships are lashed together here with washing strung between them, and somebody is waving.",
		"hello": "The Holloways grow apples and pumpkins in tubs on their decks, more than they can eat, and they're short of fish and glass.",
		"sells": {"apples": 1, "pumpkin": 5}, "buys": {"fish": 4, "bottles": 4}},
	{"key": "long_table", "name": "the Long Table", "folk": "the Long Table", "at": [820.0, 44.0], "flip": true,
		"found": "A raft of old barges is moored low here, with one long table set out on the biggest deck.",
		"hello": "The Long Table feeds everybody who passes, and they net more fish than they can cook, but nothing grows down here.",
		"sells": {"fish": 1, "bottles": 1}, "buys": {"apples": 3, "pumpkin": 14}},
]
# --- Floating islands: rock held up by the heat rising under it, with iron ore and amber crystals to dig ---

## Each is always there, and you tie up to it like a wreck. The line is thrown to the last thing in its list, so that
## one is nearest the mooring post. What you dig grows back (or settles out of the gas again)
## a while after you've gone. "at" is where her rock lies; the further and deeper, the more crystals. Each has one
## strongbox ("finds") somebody cached there long ago, with "cache" in it: money and stores. That one never comes back.
const ISLANDS: Array[Dictionary] = [
	{"name": "Anvil Rock", "at": [-560.0, 64.0],
		"found": "A shelf of rock is floating here on the heat coming up under it, with an old mooring post at one end and iron showing in its side.",
		"salvage": [["ore", 540.0], ["crystal", 400.0], ["finds", 330.0], ["ore", 260.0], ["crystal", 110.0], ["ore", -40.0], ["ore", -170.0]],
		"cache": {"crowns": 80, "stores": {"part": 3, "pipe": 4}}},
	{"name": "the Lantern Rock", "at": [1080.0, 30.0],
		"found": "A rock is floating down here in the deep, glowing amber where crystals have grown out of it.",
		"salvage": [["crystal", 540.0], ["ore", 400.0], ["finds", 330.0], ["crystal", 260.0], ["crystal", 110.0], ["ore", -40.0], ["crystal", -170.0]],
		"cache": {"crowns": 150, "stores": {"part": 4, "drawing": 2, "instrument": 1}}},
]
## Seconds after you've flown off before an island's ore and crystals are back.
const ISLAND_REGROW := 240.0

## Each crate's worth, by good, as it comes out of a crate.
const CRATE_OF: Dictionary[String, int] = {"apples": 6, "bottles": 4, "fish": 4, "pumpkin": 1, "crystal": 2, "fire_ice": 5, "diamond": 20}
## What one and many of each good are called.
const GOOD_WORDS: Dictionary[String, Array] = {"apples": ["apple", "apples"], "bottles": ["bottle", "bottles"],
	"fish": ["fish", "fish"], "pumpkin": ["pumpkin", "pumpkins"], "crystal": ["crystal", "crystals"], "fire_ice": ["lump of fire ice", "lumps of fire ice"],
	"diamond": ["diamond", "diamonds"]}


## "6 apples", "a pumpkin".
static func goods(good: String, n: int) -> String:
	var w: Array = GOOD_WORDS.get(good, [good, good])
	return ("a %s" % w[0]) if n == 1 else "%d %s" % [n, w[1]]


## "apples", "pumpkins".
static func goods_word(good: String) -> String:
	return String(GOOD_WORDS.get(good, [good, good])[1])


## Who pays the most for a good, other than "but" (a raft's key, "city" or "kettle"): [their name, the price], or [].
static func best_buyer(good: String, but: String) -> Array:
	var best: Array = []
	var all: Array = [["city", "the chandler in Ember Reach", CITY_BUYS], ["kettle", "Odile at the Kettle", KETTLE_BUYS]]
	for r: Dictionary in RAFTS:
		all.append([r["key"], r["name"], r["buys"]])
	for row: Array in all:
		if row[0] != but and (row[2] as Dictionary).has(good) and (best.is_empty() or int(row[2][good]) > int(best[1])):
			best = [row[1], int(row[2][good])]
	return best


## How many times one price goes into another, in words: "twice", "three times", or "" if it's not much more.
static func times(more: int, less: int) -> String:
	var k: int = int(round(float(more) / maxf(1.0, float(less))))
	if k >= 10:
		return "ten times and more"
	return ["", "", "twice", "three times", "four times", "five times", "six times", "seven times", "eight times", "nine times"][k]


## A job from the board, made up fresh. "n" numbers it, and the ring is how far out it is.
static func make_job(n: int, ring: int, rng: RandomNumberGenerator) -> Dictionary:
	var r: Dictionary = RINGS[clampi(ring, 0, RINGS.size() - 1)]
	var side: float = 1.0 if ring == 0 or rng.randf() < 0.7 else -1.0
	var across: float = rng.randf_range(r["across"][0], r["across"][1])
	var at: Array = [62.0 + side * across, rng.randf_range(r["high"][0], r["high"][1])]
	var pay: int = int(round(rng.randf_range(r["pay"][0], r["pay"][1]) / 5.0)) * 5
	var name: String = "the " + WRECK_NAMES[rng.randi() % WRECK_NAMES.size()]
	var key: String = "g%d" % n
	if rng.randf() < 0.35 and ring > 0:
		# The yard always wants iron: a wreck full of junk, and any scrap will do.
		var want: int = 4 + ring * 2
		return {"key": key, "type": "bulk", "from": "the shipwright", "title": "Iron for the yard",
			"ask": "%s broke up out there with a hold full of iron. Bring me %d scrap off her, or off anywhere, and I'll pay %s." % ["The " + name.trim_prefix("the "), want, money(pay)],
			"give": {"scrap": want}, "pay": pay, "ring": ring,
			"wreck": {"name": name, "at": at, "found": "She's lying low in the water with her hold stove in, and it's all iron in there.",
				"log": "Ore barge %s. We were carrying iron up to Ember Reach when the bottom went out of the balloon." % name.trim_prefix("the ")},
			"salvage": [["junk", -150.0], ["junk", -75.0], ["junk", 0.0], ["junk", 50.0], ["junk", 100.0]],
			"thanks": "The shipwright weighed the scrap twice and paid you on the spot."}
	var p: Dictionary = PATRONS[rng.randi() % PATRONS.size()]
	var lost: String = p["lost"][rng.randi() % p["lost"].size()]
	var bits: Array = [name.trim_prefix("the "), lost, money(pay)]
	var order: Array = p["order"]
	var ask: String = String(p["says"]) % [bits[order[0]], bits[order[1]], bits[order[2]]]
	return {"key": key, "type": "fetch", "from": p["name"], "title": "A lost crate for %s" % p["short"],
		"ask": ask, "pay": pay, "ring": ring, "fetch": true, "short": p["short"],
		"wreck": {"name": name, "at": at, "found": "There's a sealed crate on her deck with %s's mark on it." % p["short"],
			"log": "Carrier %s. Our cargo was for %s at Ember Reach, and we didn't get it there." % [name.trim_prefix("the "), p["name"]]},
		"salvage": [["parcel", -150.0], ["junk", -70.0], ["junk", 20.0], ["junk", 96.0]],
		"thanks": "%s opened the crate on the spot, and counted %s into your hand." % [p["name"], money(pay)]}


# --- Wrecks with no job: found by flying, drifting down into the storm, gone if you leave them too long ---

## At most this many in the sky at once, one found every so often (seconds), and how long each lasts before it's
## sunk out of reach. They go down slowly all the while, but not while you're tied up to one.
const RANDOM_MAX := 2
const RANDOM_EVERY: Array[float] = [60.0, 120.0]
const RANDOM_LIFE: Array[float] = [240.0, 420.0]
const SINK_SPEED := 0.05
## How far off you see one on the scope without a sonar room, and with one.
const SEEN_BY_EYE := 70.0
const SEEN_BY_SONAR := 170.0
const GOODS: Array[String] = ["apples", "bottles", "fish", "pumpkin"]
const ROOMS_FOUND: Array[String] = ["cargo", "map", "sonar", "tank", "forge", "storm", "boiler", "filter"]
## The fittings a wreck can give, and how often a whole module on one is a fitting rather than a room.
const FITTINGS_FOUND: Array[String] = ["balloon", "burner", "plating", "scoop", "propeller"]
const FITTING_CHANCE := 0.4
const FOUND: Array[String] = [
	"She's settling slowly, and there's no one aboard.",
	"Her balloon's in rags and she's going down by the stern.",
	"She's listing hard, and her deck's still got cargo lashed to it.",
	"Her lamps are out and her lines are cut. Someone left her in a hurry.",
]
const LOGS: Array[String] = [
	"Trader %s. The burner went out in the swell and we couldn't light it again. We've taken the boat.",
	"Packet %s. Lost the bag to lightning. Whoever finds her, take what you can.",
	"Hauler %s. Too heavy, too low, too late. We cut the cargo loose and it wasn't enough.",
]


## How many rings out from the city a place is.
static func ring_at(x: float) -> int:
	var across: float = absf(x - 62.0)
	for i: int in range(RINGS.size() - 1, -1, -1):
		if across >= float(RINGS[i]["across"][0]):
			return i
	return 0


## A wreck with no job: junk and goods, and now and then a room still whole enough to cut free. Further out, the
## rooms are better.
static func make_random(x: float, height: float, rng: RandomNumberGenerator, richer: int = 0) -> Dictionary:
	var ring: int = mini(ring_at(x) + richer, RINGS.size() - 1)
	var name: String = "the " + WRECK_NAMES[rng.randi() % WRECK_NAMES.size()]
	var salvage: Array = []
	var spots: Array[float] = [-150.0, -70.0, 10.0, 90.0]
	# Further out they're bigger ships, with more left on them.
	for k: int in rng.randi() % (2 + ring):
		spots.append(spots[-1] + 80.0)
	var room: bool = rng.randf() < 0.3 + 0.1 * float(ring)
	for i: int in spots.size():
		if i == 0 and room:
			var cls: String = "d"
			var roll: float = rng.randf()
			if ring >= 3 and roll < 0.06:
				cls = "a"
			elif ring >= 3 and roll < 0.26:
				cls = "b"
			elif ring >= 2 and roll < 0.5:
				cls = "c"
			# Now and then it's a fitting off her deck instead of a room from below.
			var what: String = FITTINGS_FOUND[rng.randi() % FITTINGS_FOUND.size()] if rng.randf() < FITTING_CHANCE else ROOMS_FOUND[rng.randi() % ROOMS_FOUND.size()]
			salvage.append(["module", spots[i], what, cls])
		elif i > 0 and rng.randf() < 0.35:
			salvage.append([GOODS[rng.randi() % GOODS.size()], spots[i]])
		elif i > 0 or rng.randf() < 0.7:
			salvage.append(["junk", spots[i]])
	return {"name": name, "at": Vector2(x, height), "found": FOUND[rng.randi() % FOUND.size()],
		"log": LOGS[rng.randi() % LOGS.size()] % name.trim_prefix("the "), "salvage": salvage,
		"life": rng.randf_range(RANDOM_LIFE[0], RANDOM_LIFE[1])}


## What the yard charges you for something, now that you owe this much.
static func at_yard(price: int, debt: int) -> int:
	return price if debt > 0 else roundi(price * FRIEND)


static func money(n: int) -> String:
	return "%d %s" % [n, MONEY]


static func story(key: String) -> Dictionary:
	for j: Dictionary in STORY:
		if j["key"] == key:
			return j
	return {}
