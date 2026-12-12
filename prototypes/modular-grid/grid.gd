extends RefCounted
## The rules of a ship built on a grid of cells, with nothing drawn: which layouts are allowed, how she leans,
## which rooms the weather can reach, and how far each room is from the wheel. A grey-box test of the "fully
## modular ships" proposal (stage 2). It shares nothing with the playable ship.

## A cell is today's bay: 110 by 100 units.
const CELL := Vector2(110, 100)

## Each room: its name, what it weighs (class D weights from the game's modules.gd), and its colour here.
const ROOMS: Dictionary = {
	"boiler": {"name": "Boiler", "weight": 6.0, "colour": Color("a8552a")},
	"tank": {"name": "Tank", "weight": 7.0, "colour": Color("5f8ea0")},
	"cargo": {"name": "Cargo", "weight": 4.0, "colour": Color("9a7045")},
	"forge": {"name": "Forge", "weight": 6.0, "colour": Color("8a4a36")},
	"filter": {"name": "Filter", "weight": 5.0, "colour": Color("6f8f4a")},
	"map": {"name": "Map", "weight": 2.0, "colour": Color("b9aa94")},
}
## Frames: the cells each has, as (column, row), row 0 just under the deck. How much her balloon lifts.
const FRAMES: Array[Dictionary] = [
	{"name": "The test frame (4 over 2)", "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(1, 1), Vector2i(2, 1)], "lift": 46.0},
	{"name": "A hauler (5 in a row)", "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)], "lift": 40.0},
	{"name": "A diver (2 wide, 3 deep)", "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2)], "lift": 46.0},
]
const MAX_LEAN := 12.0        # Degrees.
const LEAN_WEIGHT := 9.0      # How much off-centre weight leans her most of the way.
const CRATE_WEIGHT := 1.0
const TANK_FULL_WEIGHT := 4.0 # What a full tank's gas adds.
const BALLOON_ROOM := 0.5     # How far her balloon can move from the middle, in cells. Too little to hide bad balance.
const HEAT_BARE := 60.0       # The heat she carries with no tank room, and what each tank room adds.
const HEAT_TANK := 25.0

var frame: int = 0
## What's in each cell: a room's key, or "" for bare hull.
var rooms: Dictionary[Vector2i, String] = {}
## Cells with a ladder up to the level above (the deck, for row 0).
var ladders: Dictionary[Vector2i, bool] = {}
## Which column her balloon hangs over, in cells from the left. Halves are allowed.
var balloon: float = 1.5
## How full each tank room is, from 0 to 1, and how many crates each cargo hold has.
var fill: Dictionary[Vector2i, float] = {}
var crates: Dictionary[Vector2i, int] = {}


func cells() -> Array:
	return FRAMES[frame]["cells"]


func has_cell(c: Vector2i) -> bool:
	return cells().has(c)


func columns() -> int:
	var n: int = 0
	for c: Vector2i in cells():
		n = maxi(n, c.x + 1)
	return n


func clear() -> void:
	rooms.clear(); ladders.clear(); fill.clear(); crates.clear()
	for c: Vector2i in cells():
		rooms[c] = ""
	balloon = (columns() - 1) * 0.5


func room_at(c: Vector2i) -> String:
	return rooms.get(c, "")


func put(c: Vector2i, room: String) -> void:
	rooms[c] = room
	fill.erase(c); crates.erase(c)
	if room == "tank":
		fill[c] = 1.0
	if room == "cargo":
		crates[c] = 3


## What a cell weighs with everything in it.
func weight_at(c: Vector2i) -> float:
	var r: String = room_at(c)
	if r == "":
		return 0.0
	return float(ROOMS[r]["weight"]) + fill.get(c, 0.0) * TANK_FULL_WEIGHT + crates.get(c, 0) * CRATE_WEIGHT


func weight() -> float:
	var w: float = 0.0
	for c: Vector2i in cells():
		w += weight_at(c)
	return w


## How she'll lean, in degrees. Positive is the bow (right) down. Weight pulls its own side down; the balloon
## lifts where it hangs, so moving it toward the heavy side levels her.
func lean() -> float:
	var moment: float = 0.0
	for c: Vector2i in cells():
		moment += weight_at(c) * (float(c.x) - balloon)
	return MAX_LEAN * tanh(moment / LEAN_WEIGHT)


## The sides of a cell that face the weather: "left", "right" and "bottom". The deck covers the top.
func exposed(c: Vector2i) -> Array[String]:
	var out: Array[String] = []
	if not has_cell(c + Vector2i.LEFT):
		out.append("left")
	if not has_cell(c + Vector2i.RIGHT):
		out.append("right")
	if not has_cell(c + Vector2i.DOWN):
		out.append("bottom")
	return out


## Every (cell, side) the weather can hit, in a fixed order.
func faces() -> Array:
	var out: Array = []
	for c: Vector2i in cells():
		for side: String in exposed(c):
			out.append([c, side])
	return out


## How many steps each cell is from the deck: one for each doorway or ladder on the way. Cells you can't walk to
## are left out. A cell in row 0 is reached by its own ladder; any cell is reached from a neighbour in its row
## (through the doorway), from the cell below by that cell's ladder, or from the cell above by its own ladder.
func steps() -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	var queue: Array[Vector2i] = []
	for c: Vector2i in cells():
		if c.y == 0 and ladders.get(c, false):
			out[c] = 1
			queue.append(c)
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		var next: Array[Vector2i] = [c + Vector2i.LEFT, c + Vector2i.RIGHT]
		if ladders.get(c, false) and c.y > 0:
			next.append(c + Vector2i.UP)
		if ladders.get(c + Vector2i.DOWN, false):
			next.append(c + Vector2i.DOWN)
		for n: Vector2i in next:
			if has_cell(n) and not out.has(n):
				out[n] = out[c] + 1
				queue.append(n)
	return out


## The pulls against hiding everything inside. Each kind of room wants a place, and the wants clash.

## A boiler or a map room on a side wall: the boiler has a vent there, the map room a window.
func on_side(c: Vector2i) -> bool:
	var e: Array[String] = exposed(c)
	return e.has("left") or e.has("right")


## A filter with nothing under it draws fresh air in through the bottom of the hull.
func on_bottom(c: Vector2i) -> bool:
	return exposed(c).has("bottom")


## Rooms joined to a forge are plated: each takes one strike before it breaks. A forge doesn't plate itself.
func plated(c: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if room_at(c + d) == "forge":
			return room_at(c) != ""
	return false


func balloon_least() -> float:
	return maxf(0.0, (columns() - 1) * 0.5 - BALLOON_ROOM)


func balloon_most() -> float:
	return minf(columns() - 1.0, (columns() - 1) * 0.5 + BALLOON_ROOM)


## The heat she sets out with.
func heat_full() -> float:
	var h: float = HEAT_BARE
	for c: Vector2i in cells():
		if room_at(c) == "tank":
			h += HEAT_TANK
	return h


## How a room's place suits it, in a word or two, and whether that's good. Empty if its place makes no odds.
func suits(c: Vector2i) -> Array:
	match room_at(c):
		"boiler":
			return ["vented", true] if on_side(c) else ["no vent", false]
		"map":
			return ["has a window", true] if on_side(c) else ["no window", false]
		"filter":
			if not filter_joined(c):
				return ["not joined", false]
			return ["fresh air", true] if on_bottom(c) else ["stale air", false]
	return []


## A filter room only works joined to a tank room: beside it, above it or below it.
func filter_joined(c: Vector2i) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if room_at(c + d) == "tank":
			return true
	return false


## What stops her launching, in plain words. Empty means she can go.
func problems() -> Array[String]:
	var out: Array[String] = []
	var reach: Dictionary[Vector2i, int] = steps()
	for c: Vector2i in cells():
		if room_at(c) != "" and not reach.has(c):
			out.append("The %s can't be reached. Add a ladder." % String(ROOMS[room_at(c)]["name"]).to_lower())
	if weight() > float(FRAMES[frame]["lift"]):
		out.append("She's too heavy for her balloon. Take a room out.")
	var boilers: int = 0
	for c: Vector2i in cells():
		if room_at(c) == "boiler":
			boilers += 1
	if boilers == 0:
		out.append("She has no boiler room.")
	return out


## Things worth knowing that don't stop her.
func warnings() -> Array[String]:
	var out: Array[String] = []
	for c: Vector2i in cells():
		if room_at(c) == "filter" and not filter_joined(c):
			out.append("The filter isn't joined to a tank room, so it won't run.")
		if room_at(c) == "boiler" and not on_side(c):
			out.append("The boiler has no side wall to vent through, so it'll burn more heat.")
	if absf(lean()) > 4.0:
		out.append("She'll lean to the %s and stray off her course. Move some weight." % ("bow" if lean() > 0.0 else "stern"))
	return out
