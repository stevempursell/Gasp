extends RefCounted
## Work from the other cities: something, or somebody, to take from one to another. You take it on at the city's market and it's handed
## over by itself once you tie up in the right street. Each one is a different way of flying.
##
##   at       the street whose market has it ("stall" is which market)
##   to       the streets it might be for (cities.gd's piers)
##   cargo    what it is, in a few words
##   spoils   what harms it: "rough" for rough air, "no_air" for having nothing to breathe, or "" for nothing
##   asks     how it's put the first time, and then every time after
##   is_now   how it's keeping, for what to do next: good, not so good, and bad
##   there    what happens when it arrives, in the same three
##   rides    somebody who travels in the cabin: which of the street's painted people, one after another
##   says     what a rider says on the way

const Cities := preload("res://cities.gd")

const ERRANDS: Array[Dictionary] = [
	{"key": "glass", "at": "high_low", "stall": "high_low_market", "to": ["ember"], "from": "The glassblowers", "short": "the glassblowers",
		"title": "Glass for Ember Reach", "do": "Take a crate of glass", "cargo": "crate of glass", "pay": 150, "spoils": "rough",
		"asks": ["\"It's lamp glass, for Ember Reach. The last ship took it through a storm and delivered a crate of sand. Keep out of rough air.\"",
			"\"They want more lamp glass at Ember Reach. You know how it goes by now. Stay out of the rough air.\""],
		"is_now": ["The glass hasn't got a crack in it.", "Some of the glass has cracked.", "Most of the glass is broken."],
		"there": ["They held every piece up to the light and couldn't find a crack.", "Some of it's cracked, so they've paid you for the rest.",
			"They tipped it out and it was mostly splinters. They've paid you half."]},
	{"key": "ride", "at": "cinder", "stall": "cinder_market", "to": ["ember"], "from": "Somebody in Cinder", "short": "your passenger",
		"title": "A ride home", "do": "Take somebody home", "cargo": "passenger", "pay": 140, "spoils": "no_air", "rides": [1, 15],
		"asks": ["\"I ran out of heat eleven years ago and I've been meaning to go home ever since. I'd be breathing your oxygen, though, so is there enough for two?\"",
			"\"You got the last one home, so now I want to go too. Have you got enough oxygen for both of us?\""],
		"is_now": ["Your passenger's breathing your oxygen too.", "Your passenger's had to go without air for a bit.", "Your passenger's gone a funny colour."],
		"there": ["They stood on the pier for a while and just looked at everything. Then they paid you.", "They're a bit light-headed, but they're home. They've paid you most of it.",
			"They had to be helped down the gangway. They've paid you half, which seems fair."],
		"says": {"off": "Goodbye, Cinder! Did I leave the stove on? I suppose it doesn't matter down there.", "sky": "Look, there's the sky! I'd got used to it being orange.",
			"near": "Is that it? It's got so big. I hope somebody remembers me.", "no_air": "I don't like to complain, but is there any air in here?"}},
	{"key": "parcel", "at": "elsewhere", "stall": "elsewhere_market", "to": ["high_top", "cinder", "ember"], "from": "Somebody in Elsewhere", "short": "Elsewhere",
		"title": "A parcel for next door", "do": "Take a parcel", "cargo": "parcel", "pay": 130, "spoils": "",
		"asks": ["\"This is for the people next door. They were next door when I wrapped it, anyway. They got off, and now they live in %s.\"",
			"\"Another one of the neighbours has got off without their post. They're in %s now, if you're going.\""],
		"is_now": ["You've got the parcel."],
		"there": ["They'd given up on that parcel. It's a jumper, and it doesn't fit any more, but they've put it on anyway.", "", ""]},
]
## What they pay for it as it was, not so good, and bad, and how well it's kept (from 1 to 0) for each.
const PAYS: Array[float] = [1.0, 0.75, 0.5]
const IS: Array[float] = [0.7, 0.3]
## Seconds in the worst of a rough patch to break a whole crate of glass, and with nothing to breathe before a passenger's in a bad way.
const ROUGH_BREAKS := 14.0
const NO_AIR_LASTS := 90.0


static func errand(key: String) -> Dictionary:
	for e: Dictionary in ERRANDS:
		if e["key"] == key:
			return e
	return {}


## Where it's for. Elsewhere's changes each time the city moves. "shut" is any street you couldn't get to.
static func bound_for(e: Dictionary, wander: Dictionary, shut: Array = []) -> String:
	var to: Array = (e["to"] as Array).filter(func(p: String) -> bool: return not p in shut)
	return to[0] if to.size() == 1 else to[posmod(hash(str(wander.get("at", []))), to.size())]


## A street, as you'd say it: the city, and which street if it's got more than one.
static func street(pier: String) -> String:
	var town: Dictionary = Cities.city_of(pier)
	return String(town["name"]) if (town["piers"] as Array).size() == 1 else "%s in %s" % [Cities.pier(pier)["name"], town["name"]]


## One of them made into a job. "n" numbers it, and "done" is how many times you've done it before.
static func make(e: Dictionary, n: int, done: int, to: String) -> Dictionary:
	var ask: String = e["asks"][mini(done, e["asks"].size() - 1)]
	var j: Dictionary = {"key": "%s%d" % [e["key"], n], "type": "errand", "errand": e["key"], "city": to, "carry": e["cargo"], "from": e["from"], "short": e["short"],
		"title": e["title"], "ask": ask % street(to) if ask.contains("%s") else ask, "thanks": e["there"][0], "pay": e["pay"]}
	if e.has("rides"):
		j["rides"] = int(e["rides"][done % e["rides"].size()])
	return j


## How it is: 0 good, 1 not so good, 2 bad.
static func how(kept: float) -> int:
	return 0 if kept >= IS[0] else 1 if kept >= IS[1] else 2
