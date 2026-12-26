extends RefCounted
## The cities, as data. Ember Reach is the first and the only one with a mission office and a yard. Each of the others has
## one thing about it that no other place has. city.gd draws them all. Highstair and Cinder have paintings of their own
## (city.gd's STREETS), and until Elsewhere does it borrows Ember Reach's, washed with a colour ("tint").
##
## A city has one or more piers. Each is a street you can tie up at, and its "at" is the left end of it. A city with
## more than one has a hoist that lifts your ship between them. The piers go from the lowest up.

const Planet := preload("res://planet.gd")

## Each city:
##   name     what everybody calls it
##   piers    its streets, from the lowest up: "key", "at", "name" (for the plaque), "says" when you tie up, and "stalls"
##   tint     the wash over the painting: a borrowed one's colour, or the warmth of the fire in Cinder
##   flue     how many lengths of shaft hang under each street
##   word     what you hear about it first, on the pier at home
##   lies     where it is, for the map room
##   found    what you're told when you first see it
## Each stall stands at one of Ember Reach's ("spot"), and "does" is what main.gd's _on_stall() does with it.
const CITIES: Array[Dictionary] = [
	{"key": "ember", "name": "Ember Reach", "tint": Color.WHITE, "flue": 6, "piers": [
		{"key": "ember", "at": [62.0, 52.0], "name": "Ember Reach"}]},
	# The vertical one. Its streets are 30 apart, because that's how tall each painting is (city.gd's HIGH). Its bottom street is down in the storm and its top one is up in the sun.
	{"key": "highstair", "name": "Highstair", "tint": Color.WHITE, "flue": 0,
		"word": "Word on the pier is there's a city out west in the white, built straight up. They call it Highstair.",
		"lies": "Far out west in the Pale. Its lowest pier is down in the storm, on the far side.",
		"found": "That's Highstair! It goes up and up. We can't get in from this side, so go right under it and tie up at the bottom street.",
		"piers": [
			{"key": "high_low", "at": [-940.0, 6.0], "name": "Low Street",
				"says": "This is Low Street, the bottom of Highstair. There's a hoist here that takes the whole ship. Stay at the wheel and press up to ride it.",
				"stalls": [
					{"key": "high_low_market", "spot": "kettle", "name": "Glass market", "do": "Trade", "does": "market"},
					{"key": "high_low_fill", "spot": "fuel", "name": "Heat pump", "do": "Fill her tanks", "does": "fill"}]},
			{"key": "high_mid", "at": [-940.0, 36.0], "name": "Middle Street",
				"says": "Middle Street. They mend ships here, and the hoist goes both ways.",
				"stalls": [
					{"key": "high_mid_mend", "spot": "repair", "name": "Mender", "do": "Have her mended", "does": "mend"},
					{"key": "high_mid_fill", "spot": "fuel", "name": "Heat pump", "do": "Fill her tanks", "does": "fill"}]},
			{"key": "high_top", "at": [-940.0, 66.0], "name": "Sun Street",
				"says": "Sun Street, right at the top. They've got money up here and nobody to carry things up to them.",
				"stalls": [
					{"key": "high_top_market", "spot": "kettle", "name": "Sun market", "do": "Trade", "does": "market"}]}]},
	# The one where nobody would look. It floats exactly where a ship with no heat comes to rest.
	{"key": "cinder", "name": "Cinder", "tint": Color(1.4, 1.2, 1.02), "flue": 0,
		"word": "An old hand on the pier swears there's a city down in the fire, where the cold ships end up. Nobody believed it. They called it Cinder.",
		"lies": "In the fire, under the Rattles. Go down cold and you'll come to rest by the pier.",
		"found": "There are lamps down there, in the fire! That's a city. That's Cinder!",
		"piers": [
			{"key": "cinder", "at": [500.0, -90.0], "name": "Cinder",
				"says": "So this is Cinder. Everybody here came down cold and never bothered going back up. The heat's free, and they'll buy air.",
				"stalls": [
					{"key": "cinder_market", "spot": "kettle", "name": "Cold counter", "do": "Trade", "does": "market"},
					{"key": "cinder_fill", "spot": "fuel", "name": "The fire", "do": "Fill her heat tank", "does": "heat"},
					{"key": "cinder_mend", "spot": "repair", "name": "Smith", "do": "Have her mended", "does": "mend"}]}]},
	# The one that's never in the same place twice. "wanders" means its "at" is World.wander's.
	{"key": "elsewhere", "name": "Elsewhere", "tint": Color(0.78, 1.0, 0.84), "flue": 0, "wanders": true,
		"word": "There's a city that cut its own moorings, and it goes wherever the wind does. They call it Elsewhere.",
		"lies": "This is where somebody last saw it. It might have moved on.",
		"found": "That's Elsewhere! Quick, before it's somewhere else.",
		"piers": [
			{"key": "elsewhere", "at": [0.0, 0.0], "name": "Elsewhere",
				"says": "We've caught up with Elsewhere. Once we've gone it'll drift off again, so buy what you want while it's here.",
				"stalls": [
					{"key": "elsewhere_market", "spot": "kettle", "name": "Today's trade", "do": "Trade", "does": "market"},
					{"key": "elsewhere_fill", "spot": "fuel", "name": "Heat pump", "do": "Fill her tanks", "does": "fill"},
					{"key": "elsewhere_odd", "spot": "jobs", "name": "The odd stall", "do": "See what they've got", "does": "odd"}]}]},
]

## What the markets take and sell, each with its price for one. Elsewhere's are made up afresh each time it moves.
## "air" is what they pay for ten seconds of good air out of your oxygen tank.
const MARKETS: Dictionary[String, Dictionary] = {
	"high_low_market": {"name": "Glass market", "buys": {"fish": 5, "fire_ice": 14}, "sells": {"bottles": 1, "crystal": 6},
		"line": "\"Glass is cheap down here because we blow it down here. It's the carrying it up that costs.\""},
	"high_top_market": {"name": "Sun market", "buys": {"crystal": 13, "bottles": 5, "pumpkin": 12, "apples": 3}, "sells": {},
		"line": "\"Did you bring it all the way up? Oh, you took the hoist. Well, we'll still pay you for it.\""},
	"cinder_market": {"name": "Cold counter", "buys": {"apples": 6, "pumpkin": 20, "fish": 7}, "sells": {"fire_ice": 5}, "air": 6,
		"line": "\"Is that an apple? Is that a real apple? Everybody, come and look at this.\""},
	"elsewhere_market": {"name": "Today's trade", "buys": {}, "sells": {},
		"line": "\"We won't want this tomorrow and we won't have that. Today, though, you're in luck.\""},
}
## The most air Cinder has bottles for, in tens of seconds. They empty as people breathe it, one ten each time the rafts restock.
const AIR_BOTTLES := 10
## What a fill costs anywhere but home.
const FILL_PRICE := 15

# --- Elsewhere ---

## How far across and how high it can be, and how far it keeps from anywhere it's been before, and from everything else.
const WANDER_X: Array[float] = [-780.0, 1080.0]
## No higher, or its towers would be up in the fast winds (planet.gd).
const WANDER_Y: Array[float] = [38.0, 52.0]
const WANDER_AGAIN := 60.0
const WANDER_CLEAR := 70.0
## And how far from home, so it's never on the way out of the harbour.
const WANDER_HOME := 230.0
## It only moves while you're further off than this, so you never see it jump.
const WANDER_UNSEEN := 260.0
## Seconds before it moves on if you never get there. Hearing about it starts the wait again, so the word's good for a while.
const WANDER_WAIT := 600.0
## What it might be buying and selling: the good, then the least and most it pays or asks.
const WANDER_BUYS: Dictionary[String, Array] = {"apples": [4, 7], "bottles": [5, 8], "fish": [6, 9], "pumpkin": [16, 24], "crystal": [14, 20], "fire_ice": [16, 24]}
const WANDER_SELLS: Dictionary[String, Array] = {"apples": [1, 1], "bottles": [1, 1], "fish": [1, 2], "pumpkin": [3, 5], "crystal": [3, 5], "fire_ice": [4, 7]}
## The one odd thing it has each time: a crated room, and what it asks for each class.
const ODD_ROOMS: Array[String] = ["cargo", "map", "sonar", "tank", "forge", "storm", "filter"]
const ODD_PRICES: Dictionary[String, int] = {"c": 130, "b": 260}


static func city(key: String) -> Dictionary:
	for c: Dictionary in CITIES:
		if c["key"] == key:
			return c
	return {}


## The city a pier belongs to.
static func city_of(street: String) -> Dictionary:
	for c: Dictionary in CITIES:
		for p: Dictionary in c["piers"]:
			if p["key"] == street:
				return c
	return {}


static func pier(key: String) -> Dictionary:
	for c: Dictionary in CITIES:
		for p: Dictionary in c["piers"]:
			if p["key"] == key:
				return p
	return {}


## The next street up (1) or down (-1) from a pier, or "".
static func next_pier(key: String, way: int) -> String:
	var piers: Array = city_of(key).get("piers", [])
	for i: int in piers.size():
		if piers[i]["key"] == key and i + way >= 0 and i + way < piers.size():
			return piers[i + way]["key"]
	return ""


## The beacon's number for a city, well clear of the rafts' (world.gd). And back again.
static func target_of(key: String) -> int:
	for i: int in CITIES.size():
		if CITIES[i]["key"] == key:
			return -100 - i
	return 0


static func by_target(id: int) -> Dictionary:
	var i: int = -100 - id
	return CITIES[i] if i > 0 and i < CITIES.size() else {}


## The ground a city takes up, from its left end: how far across, and how far below and above the pier.
const WIDE := 66.0
const UNDER := 14.0
const OVER := 50.0


## Moves a wreck's spot out from inside a city, off to whichever side is nearer, so she's never put where you can't get to her.
static func clear_of(at: Vector2) -> Vector2:
	for c: Dictionary in CITIES:
		if c["key"] == "ember" or c.get("wanders", false):
			continue
		for p: Dictionary in c["piers"]:
			var x: float = float(p["at"][0])
			var y: float = float(p["at"][1])
			if at.x > x - 55.0 and at.x < x + WIDE + 45.0 and at.y > y - UNDER - 12.0 and at.y < y + OVER + 12.0:
				at.x = x - 56.0 if at.x < x + WIDE * 0.5 else x + WIDE + 46.0
	return at


## Somewhere new for Elsewhere, with new trade. "was" is World.wander as it stands (or {}), "keep_off" is everywhere it
## mustn't be on top of, and "ship" is you.
static func wander(was: Dictionary, keep_off: Array[Vector2], ship: Vector2, rng: RandomNumberGenerator) -> Dictionary:
	var been: Array = (was.get("been", []) as Array).duplicate()
	var best: Vector2 = Vector2.INF
	var best_room: float = -INF
	for i: int in 300:
		var at: Vector2 = Vector2(rng.randf_range(WANDER_X[0], WANDER_X[1]), rng.randf_range(WANDER_Y[0], WANDER_Y[1]))
		var room: float = minf(0.0, at.distance_to(ship) - WANDER_UNSEEN)
		if absf(at.x - float(CITIES[0]["piers"][0]["at"][0])) < WANDER_HOME:
			continue
		for k: Vector2 in keep_off:
			# It's wide, so measure from the nearest part of it, and only what's near its own height is in the way.
			var gap: float = maxf(maxf(at.x - k.x, k.x - at.x - WIDE), 0.0)
			if k.y > at.y - UNDER - 25.0 and k.y < at.y + OVER + 20.0:
				# This matters far more than going back near an old spot, or it'd have to move off again straight away.
				room = minf(room, (gap - WANDER_CLEAR) * 40.0)
		for b: Variant in been:
			room = minf(room, (at.distance_to(Vector2(float(b[0]), float(b[1]))) - WANDER_AGAIN) * 4.0)
		if room > best_room:
			best_room = room
			best = at
		if room >= 0.0:
			break
	been.append([best.x, best.y])
	var out: Dictionary = {"at": [best.x, best.y], "been": been, "wait": WANDER_WAIT, "met": false, "buys": {}, "sells": {}}
	if was.has("known"):
		out["known"] = was["known"]
	var goods: Array = WANDER_BUYS.keys()
	for i: int in goods.size():
		var j: int = rng.randi_range(i, goods.size() - 1)
		var swap: Variant = goods[i]
		goods[i] = goods[j]
		goods[j] = swap
	# Never the same good both ways.
	for i: int in 4:
		var row: Array = (WANDER_BUYS if i < 2 else WANDER_SELLS)[goods[i]]
		out["buys" if i < 2 else "sells"][goods[i]] = rng.randi_range(int(row[0]), int(row[1]))
	var cls: String = "b" if rng.randf() < 0.35 else "c"
	out["odd"] = {"room": ODD_ROOMS[rng.randi() % ODD_ROOMS.size()], "class": cls, "price": ODD_PRICES[cls]}
	return out


## Where somewhere is, in words: "over the Sours, high up".
static func whereabouts(at: Vector2) -> String:
	var s: Dictionary = Planet.SKIES[Planet.sky_index(at.x)]
	var over: String = String(s["name"])
	over = "over " + over.replace("The ", "the ") if over != "" else ("not far east of home" if at.x > 62.0 else "not far west of home")
	return "%s, %s" % [over, "high up" if at.y > 68.0 else "low over the cloud"]
