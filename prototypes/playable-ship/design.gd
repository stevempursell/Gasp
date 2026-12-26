extends RefCounted
## A ship you lay out yourself: which rooms are where, what stands on deck and what holds her up. No drawing here.
## Rooms go on a grid. Row 0 is just under the deck, 1 and more are deeper, and -1 and less are built up on top.
## The only fixed things are the rules below: there is no list of ships or hulls.

const Modules := preload("res://modules.gd")
## What can stand on deck, or on a roof.
const PARTS: Dictionary[String, Dictionary] = {
	"wheelhouse": {"name": "Wheelhouse", "weight": 2.0},
	"tank": {"name": "Heat tank", "weight": 2.0},
	"bench": {"name": "Workbench", "weight": 1.5},
	"winch": {"name": "Scoop reel", "weight": 1.0},
	"telescope": {"name": "Telescope", "weight": 0.5, "sight": 15.0},
	"funnel": {"name": "Funnel", "weight": 1.0, "warm": 8.0},
	"lantern": {"name": "Lantern", "weight": 0.5, "sight": 5.0},
	"crates": {"name": "Crates", "weight": 1.0, "space": 2.0},
	"coil": {"name": "Rope", "weight": 0.5, "tough": 5.0},
	"sinker": {"name": "Sinking weight", "weight": 3.0},
	"sail": {"name": "Sail", "weight": 1.5},
}
## Every ship has one propeller. More go under it at the stern, one for each row of rooms below deck.
const PROPELLER: Dictionary = {"name": "Propeller", "weight": 2.0, "speed": 18.0}
## Balloons: how much each lifts, and how wide it is in cells.
const BALLOONS: Dictionary[String, Dictionary] = {
	"small": {"name": "Small balloon", "lift": 18.0, "wide": 2.36},
	"medium": {"name": "Balloon", "lift": 42.0, "wide": 4.1},
	"large": {"name": "Big balloon", "lift": 90.0, "wide": 6.0},
}
## What the shipwright asks for each, in crowns and scrap. She buys them back for half the crowns.
const PRICES: Dictionary[String, Array] = {
	"small": [60, 4], "medium": [120, 10], "large": [280, 24],
	"propeller": [70, 6], "bench": [40, 4], "winch": [60, 6], "telescope": [30, 0], "funnel": [20, 2], "lantern": [15, 0], "crates": [10, 0], "coil": [8, 0], "sinker": [160, 10], "sail": [140, 8],
}
## What the shipwright hasn't got yet. Cinder's sinking weight and Elsewhere's sail are here until you've earned one (main.gd's chapters).
static var LOCKED: Array[String] = []
## What you can do with the ones that do more than change her numbers.
const WORTH: Dictionary[String, String] = {
	"bench": "You can make things at it.", "winch": "It lets the scoop down on a long line, so you can reach gas below you.",
	"sinker": "It takes her down through the fire at the bottom of the storm. Come to rest in the fire, then press down again to let it out.",
	"sail": "Let it out up in the fast winds, six thousand feet or so, and they'll carry her right across the sky.",
}
## What she has one of and can't do without, and what she can only have one of.
const MUST_HAVE: Array[String] = ["wheelhouse", "tank"]
const ONLY_ONE: Array[String] = ["bench", "winch", "sinker", "sail"]
const WIDEST := 10
const DEEPEST := 3
const HIGHEST := -3
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const NOWHERE := Vector2i(99, 99)

## The ship a new voyage starts in: a boiler room and a map room side by side, a wheelhouse, a heat tank and a small
## balloon. Rows going down, rows going up, what's on deck, and the balloons.
const STARTS: Array[Array] = [
	["boiler_d,map_d", "", {0: "wheelhouse", 1: "tank"}, [["small", 1.0]]],
	["tank_d,boiler_d,cargo_d,forge_d|,filter_d,map_d,", "", {0: "wheelhouse", 1: "tank", 2: "bench", 3: "winch"}, [["medium", 2.0]]],
	["cargo_c,cargo_c,boiler_c,forge_c,cargo_c,cargo_c,tank_c", "map_b", {0: "wheelhouse", 1: "coil", 2: "tank", 3: "bench", 4: "funnel", 5: "crates", 6: "winch"}, [["medium", 1.5], ["medium", 5.5]]],
	["cargo_b,boiler_a,tank_a,storm_b,filter_a|,forge_a,cargo_a,sonar_a|,,cargo_a", "map_a,sonar_b|map_b", {0: "telescope", 1: "lantern", 2: "wheelhouse", 3: "tank", 4: "winch"}, [["large", 2.5]]],
]

var rooms: Dictionary[Vector2i, String] = {}      ## Cell to "boiler_d".
var parts: Dictionary[int, String] = {}           ## Column to what stands on top of it.
var propellers: int = 1                           ## How many she has at her stern.
var balloons: Array[Dictionary] = []              ## {"size", "at"}: "at" is its middle, in cells from column 0's left.
var called: String = ""                           ## The name you gave her, such as "The Marigold", or "" until you do.


func first() -> int:
	var n: int = 99
	for c: Vector2i in rooms:
		n = mini(n, c.x)
	return n


func last() -> int:
	var n: int = -99
	for c: Vector2i in rooms:
		n = maxi(n, c.x)
	return n


## The line a column's top is at: 0 is the deck, -1 the roof of one room built on it.
func top(col: int) -> int:
	var line: int = 0
	while rooms.has(Vector2i(col, line - 1)):
		line -= 1
	return line


static func weigh(room: String) -> float:
	var bits: PackedStringArray = room.split("_")
	return Modules.weight_of(bits[0], bits[1])


## Whether a set of cells makes one ship: all joined, with a room just under the deck, and nothing built on thin air.
static func sound(cells: Dictionary) -> bool:
	if cells.is_empty():
		return true
	var start: Vector2i = cells.keys()[0]
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in SIDES:
			if cells.has(c + d) and not seen.has(c + d):
				seen[c + d] = true
				queue.append(c + d)
	if seen.size() < cells.size():
		return false
	var below: bool = false
	for c: Vector2i in cells:
		if c.y < -1 and not cells.has(c + Vector2i.DOWN):
			return false
		below = below or c.y == 0
	return below


## Why a room can't go in a cell, or "" if it can.
func no_room(c: Vector2i) -> String:
	if rooms.has(c):
		return "There's a room there already."
	if c.y > DEEPEST:
		return "That's as deep as she goes."
	if c.y < HIGHEST:
		return "That's as high as she goes."
	if not rooms.is_empty() and maxi(last(), c.x) - mini(first(), c.x) >= WIDEST:
		return "That's as long as she goes."
	var after: Dictionary = {c: true}
	for k: Vector2i in rooms:
		after[k] = true
	if not sound(after):
		return "It needs a room under it." if c.y < -1 else "It has to join onto another room."
	return ""


## Why a room can't come out, or "" if it can.
func no_take(c: Vector2i) -> String:
	var after: Dictionary = {}
	for k: Vector2i in rooms:
		if k != c:
			after[k] = true
	if after.is_empty():
		return "She needs at least one room."
	return "" if sound(after) else "Other rooms are held on by that one."


func no_part(col: int) -> String:
	if rooms.is_empty() or col < first() or col > last():
		return "It has to stand on her deck."
	return "Something's standing there already." if parts.has(col) else ""


func no_balloon(size: String, at: float) -> String:
	if rooms.is_empty() or at < first() or at > last() + 1:
		return "It has to hang over her."
	for b: Dictionary in balloons:
		if absf(float(b["at"]) - at) < (float(BALLOONS[size]["wide"]) + float(BALLOONS[b["size"]]["wide"])) * 0.48:
			return "It would rub against the other balloon."
	return ""


## How many propellers there's space for at the stern.
func most_propellers() -> int:
	var deep: int = 0
	for c: Vector2i in rooms:
		deep = maxi(deep, c.y)
	return deep + 1


## After a room goes: deck parts past her ends go too, and balloons move back over her.
func tidy() -> void:
	propellers = clampi(propellers, 1, most_propellers())
	for col: int in parts.keys():
		if col < first() or col > last():
			parts.erase(col)
	for b: Dictionary in balloons:
		b["at"] = clampf(float(b["at"]), first(), last() + 1)


func weight() -> float:
	var w: float = 0.0
	for c: Vector2i in rooms:
		w += weigh(rooms[c])
	for col: int in parts:
		w += float(PARTS[parts[col]]["weight"])
	return w + (propellers - 1) * float(PROPELLER["weight"])


func lift() -> float:
	var l: float = 0.0
	for b: Dictionary in balloons:
		l += float(BALLOONS[b["size"]]["lift"])
	return l


## How far she leans, in degrees, from how far her weight's middle is from her balloons' middle. Positive is bow down.
func lean() -> float:
	if balloons.is_empty() or rooms.is_empty():
		return 0.0
	var w: float = 0.0
	var b: float = 0.0
	for c: Vector2i in rooms:
		w += weigh(rooms[c]) * (c.x + 0.5)
	for col: int in parts:
		w += float(PARTS[parts[col]]["weight"]) * (col + 0.5)
	for q: Dictionary in balloons:
		b += float(BALLOONS[q["size"]]["lift"]) * float(q["at"])
	return 12.0 * tanh((w / weight() - b / lift()) * 0.55)


func has_room(kind: String) -> bool:
	for c: Vector2i in rooms:
		if rooms[c].begins_with(kind + "_"):
			return true
	return false


## What she still needs before she can fly.
func needs() -> Array[String]:
	var out: Array[String] = []
	if not has_room("boiler"):
		out.append("She needs a boiler room.")
	if not parts.values().has("wheelhouse"):
		out.append("She needs a wheelhouse to steer from.")
	if balloons.is_empty():
		out.append("She needs a balloon.")
	elif weight() > lift():
		out.append("She's too heavy. Add a balloon, or take something off.")
	if absf(lean()) > 5.0:
		out.append("She leans to the %s. Move some weight or a balloon." % ("bow" if lean() > 0.0 else "stern"))
	return out


## Why she can't leave the yard like this: the first of these is what you're told.
func must() -> Array[String]:
	var out: Array[String] = []
	if not has_room("boiler"):
		out.append("She needs a boiler room.")
	for kind: String in MUST_HAVE:
		if not parts.values().has(kind):
			out.append("She needs a %s." % String(PARTS[kind]["name"]).to_lower())
	if balloons.is_empty():
		out.append("She needs a balloon.")
	elif weight() > lift():
		out.append("She can't lift that much. She needs a bigger balloon, or another one.")
	return out


## After rooms have moved: what stood past her new ends is carried to the nearest free space on deck, and her balloons
## are brought back over her. False if there's something with nowhere left to stand.
func settle() -> bool:
	for col: int in parts.keys():
		if col >= first() and col <= last():
			continue
		var best: int = NOWHERE.x
		for to: int in range(first(), last() + 1):
			if not parts.has(to) and absi(to - col) < absi(best - col):
				best = to
		if best == NOWHERE.x:
			return false
		parts[best] = parts[col]
		parts.erase(col)
	tidy()
	return true


## The ladders put themselves in: as few as reach every room, and every roof with something on it. A ladder in a cell
## goes from its floor up to the next one.
func ladders() -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	if rooms.is_empty():
		return out
	# Rooms side by side are one run: you can walk from end to end of it.
	var run_of: Dictionary[Vector2i, int] = {}
	var runs: Array[Array] = []
	for y: int in range(HIGHEST, DEEPEST + 1):
		for x: int in range(first(), last() + 1):
			var c := Vector2i(x, y)
			if not rooms.has(c):
				continue
			if run_of.has(c + Vector2i.LEFT):
				run_of[c] = run_of[c + Vector2i.LEFT]
			else:
				run_of[c] = runs.size()
				runs.append([])
			runs[run_of[c]].append(c)
	var seen: Dictionary[int, bool] = {}
	var queue: Array[int] = []
	for i: int in runs.size():
		var y: int = runs[i][0].y
		if y == 0:
			out[_middle(runs[i], runs[i])] = true      # Up to the deck.
		if y == 0 or y == -1:                          # The first rooms built up are on the deck already.
			seen[i] = true
			queue.append(i)
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for d: int in [1, -1]:
			var shared: Dictionary[int, Array] = {}
			for c: Vector2i in runs[i]:
				var n: Vector2i = c + Vector2i(0, d)
				if run_of.has(n) and not seen.has(run_of[n]):
					if not shared.has(run_of[n]):
						shared[run_of[n]] = []
					shared[run_of[n]].append(n if d == 1 else c)
			for j: int in shared:
				out[_middle(shared[j], runs[i])] = true
				seen[j] = true
				queue.append(j)
	for col: int in parts:
		if top(col) < 0:
			out[Vector2i(col, top(col))] = true
	return out


static func _middle(from: Array, whole: Array) -> Vector2i:
	var mid: float = (whole[0].x + whole[-1].x) * 0.5
	var best: Vector2i = from[0]
	for c: Vector2i in from:
		if absf(c.x - mid) < absf(best.x - mid):
			best = c
	return best


## Whether you can stand on a line in a column: a room's floor, the deck or a roof.
func stands(col: int, line: int) -> bool:
	if rooms.is_empty() or col < first() or col > last():
		return false
	return rooms.has(Vector2i(col, line - 1)) or line == top(col)


func copy() -> Dictionary:
	return {"rooms": rooms.duplicate(), "parts": parts.duplicate(), "balloons": balloons.duplicate(true), "propellers": propellers, "called": called}


func become(d: Dictionary) -> void:
	rooms = d["rooms"].duplicate()
	parts = d["parts"].duplicate()
	balloons = d["balloons"].duplicate(true)
	propellers = int(d.get("propellers", 1))
	called = String(d.get("called", ""))


func begin(which: int) -> void:
	called = ""
	rooms.clear()
	parts.clear()
	balloons.clear()
	propellers = 1
	var s: Array = STARTS[clampi(which, 0, STARTS.size() - 1)]
	for up: int in 2:
		var rows: PackedStringArray = String(s[up]).split("|")
		for y: int in rows.size():
			var row: PackedStringArray = rows[y].split(",")
			for x: int in row.size():
				if row[x] != "":
					rooms[Vector2i(x, -1 - y if up else y)] = row[x]
	for col: int in s[2]:
		parts[col] = s[2][col]
	for b: Array in s[3]:
		balloons.append({"size": b[0], "at": b[1]})


## Her rooms in a fixed order, top row first, stern to bow. The game's list of rooms is in this order too.
func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(rooms.keys())
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


## The rooms as the game keeps them: {"room", "class"} each, in the order of cells().
func room_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Vector2i in cells():
		out.append({"room": rooms[c].get_slice("_", 0), "class": rooms[c].get_slice("_", 1)})
	return out


## The column a kind of deck part stands in, or NOWHERE.x.
func column_of(kind: String) -> int:
	for col: int in parts:
		if parts[col] == kind:
			return col
	return NOWHERE.x


func parts_weight() -> float:
	var w: float = (propellers - 1) * float(PROPELLER["weight"])
	for col: int in parts:
		w += float(PARTS[parts[col]]["weight"])
	return w


const NAME_LONG := 22                              ## The most letters a name can have.

func to_save() -> Dictionary:
	var r: Array = []
	for c: Vector2i in cells():
		r.append([c.x, c.y, rooms[c]])
	var p: Array = []
	for col: int in parts:
		p.append([col, parts[col]])
	return {"rooms": r, "parts": p, "balloons": balloons.duplicate(true), "propellers": propellers, "called": called}


## Reads a saved layout. One that isn't a ship (a damaged save) is refused, and she's left as she was.
func from_save(d: Dictionary) -> bool:
	var r: Dictionary[Vector2i, String] = {}
	for row: Variant in d.get("rooms", []):
		if Modules.ROOMS.has(String(row[2]).get_slice("_", 0)) and Modules.CLASSES.has(String(row[2]).get_slice("_", 1)):
			r[Vector2i(int(row[0]), int(row[1]))] = String(row[2])
	if r.is_empty() or not sound(r):
		return false
	rooms = r
	parts.clear()
	for row: Variant in d.get("parts", []):
		if PARTS.has(String(row[1])):
			parts[int(row[0])] = String(row[1])
	balloons.clear()
	for b: Variant in d.get("balloons", []):
		if BALLOONS.has(String(b["size"])):
			balloons.append({"size": String(b["size"]), "at": float(b["at"])})
	propellers = int(d.get("propellers", 1))
	called = String(d.get("called", "")).left(NAME_LONG)
	tidy()
	return true
