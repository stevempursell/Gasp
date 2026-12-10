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
	{"key": "first_room", "after": 0, "mark": 2, "type": "module", "room": ["cargo", "d"], "from": "the shipwright", "title": "A hold of her own",
		"ask": "The Second Wind has two empty bays below deck, and a ship's no good without a hold. There's a coal barge down past the safe clouds with a patched-up hold still bolted into her. Cut it free, carry it home in your arms, and fit it in one of your bays. I've shown you how to cut a class D room loose.",
		"pay": 25, "wreck": {"name": "the Coal Pigeon", "at": [400.0, 66.0], "found": "She's a coal barge, and her hold is still bolted to her deck aft of the wheelhouse.",
			"log": "Coal barge Coal Pigeon. The hold's sound, it's the rest of her that went."},
		"salvage": [["module", -150.0, "cargo", "d"], ["junk", -40.0], ["junk", 40.0], ["junk", 100.0]],
		"thanks": "She's got a hold now, so anything you carry down there stays put in a storm."},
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
const ROOMS_FOUND: Array[String] = ["cargo", "map", "sonar", "tank", "forge", "storm", "boiler"]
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
static func make_random(x: float, height: float, rng: RandomNumberGenerator) -> Dictionary:
	var ring: int = ring_at(x)
	var name: String = "the " + WRECK_NAMES[rng.randi() % WRECK_NAMES.size()]
	var salvage: Array = []
	var spots: Array[float] = [-150.0, -70.0, 10.0, 90.0]
	var room: bool = rng.randf() < 0.3 + 0.1 * float(ring)
	for i: int in spots.size():
		if i == 0 and room:
			var cls: String = "d"
			var roll: float = rng.randf()
			if ring >= 3 and roll < 0.2:
				cls = "b"
			elif ring >= 2 and roll < 0.5:
				cls = "c"
			salvage.append(["module", spots[i], ROOMS_FOUND[rng.randi() % ROOMS_FOUND.size()], cls])
		elif i > 0 and rng.randf() < 0.35:
			salvage.append([GOODS[rng.randi() % GOODS.size()], spots[i]])
		elif i > 0 or rng.randf() < 0.7:
			salvage.append(["junk", spots[i]])
	return {"name": name, "at": Vector2(x, height), "found": FOUND[rng.randi() % FOUND.size()],
		"log": LOGS[rng.randi() % LOGS.size()] % name.trim_prefix("the "), "salvage": salvage,
		"life": rng.randf_range(RANDOM_LIFE[0], RANDOM_LIFE[1])}


static func money(n: int) -> String:
	return "%d %s" % [n, MONEY]


static func story(key: String) -> Dictionary:
	for j: Dictionary in STORY:
		if j["key"] == key:
			return j
	return {}
