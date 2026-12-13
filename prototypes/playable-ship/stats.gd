extends RefCounted
## What the ship you build can do, as one set of numbers. She starts with a little of each, and every room, balloon,
## propeller and thing on deck adds to them or takes from them. The flying, the tanks, the hold and the screens all read
## these, so what a screen says about a room is what it really does.
##
## A room's numbers are in modules.gd, one for each class, under the same names as here. The rest are in design.gd.

const Modules := preload("res://modules.gd")
const Design := preload("res://design.gd")

## In the order they're shown. "base" is what she has with nothing on her. "quiet" ones are only shown once she has some.
const LIST: Array[Dictionary] = [
	{"id": "lift", "name": "Lift", "base": 0.0},
	{"id": "weight", "name": "Weight", "base": 0.0, "less": true},
	{"id": "speed", "name": "Speed", "base": 100.0, "unit": "%"},
	{"id": "heat", "name": "Heat tank", "base": 60.0},
	{"id": "warm", "name": "Heat kept", "base": 0.0, "unit": "%"},
	{"id": "air", "name": "Oxygen", "base": 300.0, "unit": "s"},
	{"id": "space", "name": "Hold", "base": 6.0},
	{"id": "sight", "name": "Sight", "base": 70.0},
	{"id": "tough", "name": "Toughness", "base": 100.0, "unit": "%"},
	{"id": "rate", "name": "Air scrubbed", "base": 0.0, "quiet": true, "fine": true},
	{"id": "foul", "name": "Foul air tank", "base": 0.0, "quiet": true},
	{"id": "ember", "name": "Ember tank", "base": 0.0, "quiet": true},
	{"id": "strike", "name": "Heat from lightning", "base": 0.0, "quiet": true},
]
## Everything that has weight slows her, by this much of her speed for each bit of it.
const DRAG := 0.5
const SLOWEST := 45.0
const GREEN := Color("b8e6b0")
const RED := Color("e8907a")
const PAPER := Color("e6d6ae")


## What one thing adds: a room ("boiler_d"), a balloon, a propeller or something for the deck.
static func of(id: String) -> Dictionary:
	var out: Dictionary = {}
	var row: Dictionary = {}
	var cls: int = -1
	if Design.BALLOONS.has(id):
		row = Design.BALLOONS[id]
	elif id == "propeller":
		row = Design.PROPELLER
	elif Design.PARTS.has(id):
		row = Design.PARTS[id]
	else:
		row = Modules.ROOMS.get(id.get_slice("_", 0), {})
		cls = maxi(0, Modules.class_index(id.get_slice("_", 1)))
	for s: Dictionary in LIST:
		var k: String = s["id"]
		if row.has(k):
			out[k] = float(row[k][cls]) if cls >= 0 else float(row[k])
	out["speed"] = float(out.get("speed", 0.0)) - DRAG * float(out.get("weight", 0.0))
	for k: String in out.keys():
		if absf(out[k]) < 0.01:
			out.erase(k)
	return out


## What all of her adds up to, over what she has with nothing on her.
static func adds(design: RefCounted) -> Dictionary:
	var out: Dictionary = {}
	for s: Dictionary in LIST:
		out[s["id"]] = 0.0
	var all: Array = design.rooms.values() + design.parts.values()
	for b: Dictionary in design.balloons:
		all.append(b["size"])
	# The propeller she comes with is part of her. The others add to it.
	for i: int in design.propellers - 1:
		all.append("propeller")
	for id: String in all:
		var each: Dictionary = of(id)
		for k: String in each:
			out[k] += each[k]
	out["speed"] = maxf(out["speed"], SLOWEST - 100.0)
	out["warm"] = minf(out["warm"], 100.0)
	return out


## Her numbers as they're shown.
static func total(design: RefCounted) -> Dictionary:
	var out: Dictionary = adds(design)
	for s: Dictionary in LIST:
		out[s["id"]] += float(s["base"])
	return out


static func base(id: String) -> float:
	for s: Dictionary in LIST:
		if s["id"] == id:
			return float(s["base"])
	return 0.0


static func _number(s: Dictionary, n: float, signed: bool = false) -> String:
	var text: String = "%.1f" % absf(n) if s.get("fine", false) else str(int(round(absf(n))))
	if signed:
		text = ("+" if n > 0.0 else "-") + text
	elif n < 0.0:
		text = "-" + text
	return text + String(s.get("unit", ""))


## "Weight +6, Speed +17%, Heat kept +60%", for a line about something.
static func words(id: String) -> String:
	var each: Dictionary = of(id)
	var bits: PackedStringArray = PackedStringArray()
	for s: Dictionary in LIST:
		if each.has(s["id"]) and (absf(each[s["id"]]) >= 0.5 or s.get("fine", false)):
			bits.append("%s %s" % [s["name"], _number(s, each[s["id"]], true)])
	return ", ".join(bits)


## The list itself, the same on every screen: each number, and beside it how it changes. "change" is green when it's
## better for her and red when it's worse. Returns how tall it came out.
static func draw(ci: CanvasItem, font: Font, at: Vector2, wide: float, now: Dictionary, change: Dictionary, step: float = 24.0) -> float:
	var y: float = at.y
	for s: Dictionary in LIST:
		var k: String = s["id"]
		var diff: float = float(change.get(k, 0.0))
		if s.get("quiet", false) and float(now[k]) < 0.01 and absf(diff) < 0.01:
			continue
		var line: float = y + font.get_ascent(15)
		ci.draw_string(font, Vector2(at.x, line), s["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(PAPER, 0.8))
		ci.draw_string(font, Vector2(at.x + wide - 112.0, line), _number(s, now[k]), HORIZONTAL_ALIGNMENT_RIGHT, 56.0, 15, PAPER)
		if absf(diff) >= (0.05 if s.get("fine", false) else 0.5):
			var good: bool = (diff > 0.0) != bool(s.get("less", false))
			ci.draw_string(font, Vector2(at.x + wide - 52.0, line), _number(s, diff, true), HORIZONTAL_ALIGNMENT_RIGHT, 52.0, 15, GREEN if good else RED)
		y += step
	return y - at.y
