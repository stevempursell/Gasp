extends RefCounted
## A ship you lay out yourself: which rooms are where, what stands on deck and what holds her up. No drawing here.
## Rooms go on a grid. Row 0 is just under the deck, 1 and more are deeper, and -1 and less are built up on top.
## The only fixed things are the rules below: there is no list of ships or hulls.

## Each room's name and its weight in each class, from the game's modules.gd.
const ROOMS: Dictionary[String, Dictionary] = {
	"boiler": {"name": "Boiler room", "weight": [6.0, 7.0, 8.0, 9.0]},
	"tank": {"name": "Tank room", "weight": [7.0, 8.0, 9.0, 10.0]},
	"cargo": {"name": "Cargo hold", "weight": [4.0, 5.0, 6.0, 7.0], "space": [5, 7, 9, 12]},
	"forge": {"name": "Forge", "weight": [6.0, 7.0, 8.0, 9.0]},
	"filter": {"name": "Filter room", "weight": [5.0, 6.0, 7.0, 8.0]},
	"map": {"name": "Map room", "weight": [2.0, 2.5, 3.0, 3.5]},
	"sonar": {"name": "Sonar room", "weight": [3.0, 3.5, 4.0, 4.5]},
	"storm": {"name": "Storm battery", "weight": [5.0, 6.0, 7.0, 8.0]},
}
const CLASSES: Array[String] = ["d", "c", "b", "a"]
## What can stand on deck, or on a roof.
const PARTS: Dictionary[String, Dictionary] = {
	"wheelhouse": {"name": "Wheelhouse", "weight": 2.0},
	"tank": {"name": "Heat tank", "weight": 2.0},
	"bench": {"name": "Workbench", "weight": 1.5},
	"winch": {"name": "Winch", "weight": 1.0},
	"telescope": {"name": "Telescope", "weight": 0.5},
	"funnel": {"name": "Funnel", "weight": 1.0},
	"lantern": {"name": "Lantern", "weight": 0.5},
	"crates": {"name": "Crates", "weight": 1.0},
	"coil": {"name": "Rope", "weight": 0.5},
}
## Balloons: how much each lifts, and how wide it is in cells.
const BALLOONS: Dictionary[String, Dictionary] = {
	"small": {"name": "Small balloon", "lift": 18.0, "wide": 2.36},
	"medium": {"name": "Balloon", "lift": 42.0, "wide": 4.1},
	"large": {"name": "Big balloon", "lift": 90.0, "wide": 6.0},
}
const WIDEST := 10
const DEEPEST := 3
const HIGHEST := -3
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const NOWHERE := Vector2i(99, 99)

## Layouts to start from: rows going down, rows going up, what's on deck, and the balloons. They're made of the same
## pieces as anything you build.
const STARTS: Array[Array] = [
	["boiler_d,cargo_d", "", {0: "wheelhouse", 1: "tank"}, [["small", 1.0]]],
	["tank_d,boiler_d,cargo_d,forge_d|,filter_d,map_d,", "", {0: "wheelhouse", 1: "tank", 2: "bench", 3: "crates"}, [["medium", 2.0]]],
	["cargo_c,cargo_c,boiler_c,forge_c,cargo_c,cargo_c,tank_c", "map_b", {0: "wheelhouse", 1: "winch", 2: "tank", 3: "bench", 4: "funnel", 5: "crates", 6: "telescope"}, [["medium", 1.5], ["medium", 5.5]]],
	["cargo_b,boiler_a,tank_a,storm_b,filter_a|,forge_a,cargo_a,sonar_a|,,cargo_a", "map_a,sonar_b|map_b", {0: "telescope", 1: "lantern", 2: "wheelhouse", 3: "tank", 4: "funnel"}, [["large", 2.5]]],
]

var rooms: Dictionary[Vector2i, String] = {}      ## Cell to "boiler_d".
var parts: Dictionary[int, String] = {}           ## Column to what stands on top of it.
var balloons: Array[Dictionary] = []              ## {"size", "at"}: "at" is its middle, in cells from column 0's left.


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
	return ROOMS[bits[0]]["weight"][CLASSES.find(bits[1])]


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


## After a room goes: deck parts past her ends go too, and balloons move back over her.
func tidy() -> void:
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
	return w


func lift() -> float:
	var l: float = 0.0
	for b: Dictionary in balloons:
		l += float(BALLOONS[b["size"]]["lift"])
	return l


func space() -> int:
	var n: int = 0
	for c: Vector2i in rooms:
		if rooms[c].begins_with("cargo"):
			n += int(ROOMS["cargo"]["space"][CLASSES.find(rooms[c].right(1))])
	return n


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
	return {"rooms": rooms.duplicate(), "parts": parts.duplicate(), "balloons": balloons.duplicate(true)}


func become(d: Dictionary) -> void:
	rooms = d["rooms"].duplicate()
	parts = d["parts"].duplicate()
	balloons = d["balloons"].duplicate(true)


func begin(which: int) -> void:
	rooms.clear()
	parts.clear()
	balloons.clear()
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
