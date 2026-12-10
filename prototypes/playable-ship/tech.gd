extends RefCounted
## The blueprints: what you can work out at the forge from what you find on wrecks.
##
## Wrecks give findings of three kinds (ship drawings, air samples, instruments). A blueprint needs a few findings
## of the right kinds, and some need materials too. No wreck is worth exactly one blueprint, so which ones you work
## out first is your choice. Cards marked "hidden" are things nobody has found out how to make yet: the wall shows
## them as a shape with a hint.

const Flight := preload("res://flight.gd")

const BRANCHES: Array[String] = ["Ship", "Air", "Instruments"]
## What each kind of finding is called.
const FINDINGS: Dictionary[String, String] = {"drawing": "Ship drawings", "sample": "Air samples", "instrument": "Instruments"}
const WORDS: Dictionary[String, String] = {"drawing": "ship drawings", "sample": "air samples", "instrument": "instruments",
	"scrap": "scrap", "part": "repair parts", "pipe": "pipe"}

## Each card: its key, which branch, its name, one line on what it does, the findings it uses up, the materials it
## uses up, and "fit" when working it out fits it there and then (the rest go on the build list).
const CARDS: Array[Dictionary] = [
	{"key": "tank", "branch": 0, "name": "Bigger tank", "does": "It holds more than twice the heat, so you can dive longer and climb higher.",
		"finds": {"drawing": 2}, "needs": {"scrap": 4}, "fit": true},
	{"key": "propeller", "branch": 0, "name": "Brass propeller", "does": "The ship is faster and uses less heat to get there.",
		"finds": {"drawing": 2, "instrument": 1}, "needs": {"part": 1}, "fit": true},
	{"key": "plates", "branch": 0, "name": "Hull plates", "does": "Rough weather has a much harder time breaking things.",
		"finds": {"drawing": 3}, "needs": {"scrap": 6}, "fit": true},
	{"key": "battery", "branch": 0, "name": "Storm battery", "does": "Lightning caught by the rod is kept as heat in the tank. It needs the lightning rod.",
		"finds": {"drawing": 1, "instrument": 2}, "needs": {"part": 2}, "fit": true, "after": "rod"},
	{"key": "hull", "branch": 0, "hidden": true, "hint": "A wreck towed home whole could be bolted on."},
	{"key": "bubble", "branch": 1, "name": "Breath Bubble", "does": "It keeps a bubble of good air round the ship while there's heat, and it needs the boiler.",
		"finds": {"sample": 1}, "needs": {}, "fit": false},
	{"key": "scoop", "branch": 1, "name": "Wide-mouth scoop", "does": "It gathers half as much again from every current and every pocket of air, so dives are shorter.",
		"finds": {"sample": 1, "drawing": 1}, "needs": {"part": 1}, "fit": true},
	{"key": "helmet", "branch": 1, "name": "Diving helmet", "does": "It carries its own air, so you can stay outside more than twice as long.",
		"finds": {"sample": 2, "instrument": 1}, "needs": {"part": 1}, "fit": true},
	{"key": "still", "branch": 1, "hidden": true, "hint": "Somebody in the convoy knew how to make air from the storm."},
	{"key": "sonar", "branch": 2, "name": "Sonar set", "does": "It makes the scope show wrecks and rough weather.",
		"finds": {"instrument": 2}, "needs": {}, "fit": false},
	{"key": "chart", "branch": 2, "name": "Chart instruments", "does": "It adds a chart of the whole voyage to the logbook.",
		"finds": {"instrument": 2, "drawing": 1}, "needs": {}, "fit": false},
	{"key": "rod", "branch": 2, "name": "Lightning rod", "does": "Lightning runs down it and off the keel, so a strike does the ship no harm.",
		"finds": {"instrument": 1, "drawing": 1}, "needs": {"scrap": 4}, "fit": true},
	{"key": "signal", "branch": 2, "name": "Signal lamp", "does": "It can flash a message to the rafts from your bridge, for when you have news worth sending.",
		"finds": {"instrument": 1, "drawing": 1}, "needs": {"part": 1}, "fit": true},
]


static func card(key: String) -> Dictionary:
	for c: Dictionary in CARDS:
		if c["key"] == key:
			return c
	return {}


## Everything the card uses up, findings and materials together.
static func cost(c: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	out.merge(c.get("finds", {}))
	out.merge(c.get("needs", {}))
	return out


static func done(f: Flight, key: String) -> bool:
	return f.known.has(key)


static func can_work(f: Flight, key: String) -> bool:
	var c: Dictionary = card(key)
	if c.is_empty() or c.get("hidden", false) or done(f, key):
		return false
	if c.has("after") and not done(f, String(c["after"])):
		return false
	var all: Dictionary = cost(c)
	for k: String in all:
		if not f.stores.has(k, int(all[k])):
			return false
	return true


## Works the card out: uses up what it costs. Fitted cards are fitted at once.
static func work(f: Flight, key: String) -> bool:
	if not can_work(f, key):
		return false
	var c: Dictionary = card(key)
	var all: Dictionary = cost(c)
	for k: String in all:
		f.stores.take(k, int(all[k]))
	f.known[key] = true
	if c.get("fit", false):
		f.fit_upgrade(key)
	if f.pinned == key:
		f.pinned = ""
	return true


## What the screen says about the card you've pinned, such as "Pinned: Hull plates. 2 of 3 ship drawings, 4 of 6 scrap."
static func pin_line(f: Flight) -> String:
	var c: Dictionary = card(f.pinned)
	if c.is_empty() or done(f, f.pinned):
		return ""
	var bits: PackedStringArray = PackedStringArray()
	var all: Dictionary = cost(c)
	for k: String in all:
		bits.append("%d of %d %s" % [mini(int(f.stores.count[k]), int(all[k])), int(all[k]), WORDS[k]])
	if can_work(f, f.pinned):
		return "You have everything for the %s now, so you can work it out at the forge." % String(c["name"]).to_lower()
	return "For the %s you have %s." % [String(c["name"]).to_lower(), ", ".join(bits)]
