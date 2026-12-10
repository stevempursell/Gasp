extends RefCounted
## The open sky. A new voyage starts tied up at the city, in a ship bought on credit, and the work comes from the
## mission office's board: a patron wants a crate fetched from a wreck, or the yard wants scrap. Taking a job puts
## its wreck in the sky, and it stays there until the job's done. Jobs pay money, money pays off the debt and buys
## repair parts, and one job leads to the plans for a bigger ship. See docs/progression-proposal.md.
##
## Everything here is data, so jobs, patrons, wrecks and prices can change without touching the game's code.

## What the money is called. A stand-in until the setting is chosen.
const MONEY := "crowns"
## What the First Gasp cost, on credit from the shipwright.
const DEBT := 300
## What a repair part costs in the city.
const PART_PRICE := 15
## What the shipwright charges to mend one break.
const MEND_PRICE := 25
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
	{"across": [320.0, 520.0], "high": [55.0, 80.0], "pay": [55, 75]},
	{"across": [520.0, 820.0], "high": [30.0, 60.0], "pay": [75, 100]},
	{"across": [800.0, 1200.0], "high": [5.0, 40.0], "pay": [100, 140]},
]

## The jobs that are always there in time, because the game's growth hangs on them. "after" is how many jobs must be
## done before it's on the board. Its wreck is fixed, so it's the same for everyone.
const STORY: Array[Dictionary] = [
	{"key": "yard_plans", "after": 2, "type": "plans", "from": "the shipwright", "title": "Plans for a bigger ship",
		"ask": "A yard tender called the Long Shot went down below the safe clouds with the plans for a ship I've always wanted to build. She's called the Second Wind. Bring the plans home, and scrap enough for her frame, and I'll build her for you on my slip.",
		"pay": 30, "wreck": {"name": "the Long Shot", "at": [610.0, 58.0], "found": "She's a yard tender, and there's a long crate of plans lashed amidships.",
			"log": "Yard tender Long Shot. We were taking the Second Wind's plans down to the convoy's yard when the gas went. If you're from Ember Reach, the shipwright will know what to do with them."},
		"salvage": [["ship_plans", -140.0], ["junk", -50.0], ["junk", 30.0], ["junk", 100.0]], "plans": 2,
		"thanks": "The shipwright's already got the plans. Bring them ashore when you're tied up, and the scrap for her frame, and she'll build the Second Wind for you."},
]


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
			"ask": "The %s broke up out there with a hold full of iron. Bring me %d scrap off her, or off anywhere, and I'll pay %s." % [name, want, money(pay)],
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


static func money(n: int) -> String:
	return "%d %s" % [n, MONEY]


static func story(key: String) -> Dictionary:
	for j: Dictionary in STORY:
		if j["key"] == key:
			return j
	return {}
