extends RefCounted
## The pipe you lay yourself. It goes on the ship's one building grid (T.GRID), a cell at a time, so wherever you
## start, it lines up with every other pipe. Pieces run between the middles of two neighbouring cells. A piece is
## inside the ship if it's in the cabin or under the deck, where storms can't reach it. Everything here is in the
## ship's frame, with the deck at 0 and down positive.

const T := preload("res://tuning.gd")

## How long each piece is: one cell. Places are the middles of the cells, and the cells' edges are on the grid's lines,
## which run along the deck and down the middle of the ship.
const STEP := T.GRID
const ORIGIN := Vector2(T.GRID * 0.5, -T.GRID * 0.5)
## The grid covers this much of the ship, in cells.
static var LEFT := -24
static var RIGHT := 24
static var TOP := -17
static var BOTTOM := 8
## The four ways a piece can go.
## The cabin: under its roof, and left of its open side.
static var CABIN_RIGHT := -166.0
static var CABIN_CEILING := -156.0
## The tank, which pipe can start or end in.
static var TANK := Rect2(-154, -116, 84, 116)
const WAYS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
## Solid things pipe has to go around.
static var SOLID: Array[Rect2] = [
	Rect2(-30, 28, 200, 88),        # The iron keel
	Rect2(-520, -60, 74, 60),       # The workshop
	Rect2(-318, -52, 60, 52),       # The engine
]
## The hull below the deck, where pipe is inside.
static var HULL: PackedVector2Array = [
	Vector2(-534, 22), Vector2(520, 22), Vector2(505, 62), Vector2(440, 138),
	Vector2(340, 172), Vector2(-390, 172), Vector2(-480, 132), Vector2(-528, 70)]


## True on a ship whose pipe is built in: the boiler stands at a berth where pipe already ends, and nobody lays any.
## Laying your own pipe comes back with ships you build piece by piece.
static var PREBUILT := false


class Piece:
	var a: Vector2i
	var b: Vector2i
	var broken: bool = false
	## A valve you've built into it, and how far open it is, from 0 (shut) to 1 (wide open).
	var valve: bool = false
	var amount: float = 1.0
	## Shut means turned all the way closed. Setting it turns the valve all the way one way or the other.
	var shut: bool:
		get:
			return amount <= 0.01
		set(v):
			amount = 0.0 if v else 1.0

	func has(n: Vector2i) -> bool:
		return a == n or b == n

	func other(n: Vector2i) -> Vector2i:
		return b if a == n else a


var pieces: Array[Piece] = []
## The places inside the tank, and inside the boiler once it's built. Pipe can end there, but not go through.
var tank: Array[Vector2i] = []
var boiler: Array[Vector2i] = []
## Anything else that's been built, which pipe has to go around.
var built: Array[Rect2] = []


func _init() -> void:
	tank = places_in(TANK)


## Lays the ship's built-in pipe from the tank to each boiler berth, with one valve on each branch near its berth.
## "reachable" says whether somebody standing on the floor could turn a valve at a place.
func prelay(berths: Array[Vector2], size: Vector2, reachable: Callable) -> void:
	for feet: Vector2 in berths:
		var box: Rect2 = Rect2(feet - Vector2(size.x * 0.5, size.y), size)
		# Built-in pipe keeps inside the hull as far as it can, out of the way of the deck.
		var path: Array[Vector2i] = shortest(tank, places_in(box), 9.0)
		for i: int in path.size() - 1:
			if piece_between(path[i], path[i + 1]) == null:
				lay(path[i], path[i + 1])
		# The valve goes on the piece nearest the berth that you can reach from a floor, and that no other branch shares.
		for i: int in range(path.size() - 2, 0, -1):
			var v: Piece = piece_between(path[i - 1], path[i])
			var mid: Vector2 = (at(v.a) + at(v.b)) * 0.5
			if not v.valve and not box.grow(20.0).has_point(mid) and reachable.call(mid):
				v.valve = true
				v.amount = 1.0
				break


static func at(n: Vector2i) -> Vector2:
	return ORIGIN + Vector2(n) * STEP


## The closest place on the grid.
static func place_near(p: Vector2) -> Vector2i:
	return Vector2i(((p - ORIGIN) / STEP).round())


static func all_places() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(TOP, BOTTOM + 1):
		for x: int in range(LEFT, RIGHT + 1):
			out.append(Vector2i(x, y))
	return out


## In the cabin, or under the deck. Storms can't get at pipe there.
static func is_inside(p: Vector2) -> bool:
	if p.y >= 0.0:
		return Geometry2D.is_point_in_polygon(p, HULL) or p.y < 22.0
	return p.x < CABIN_RIGHT and p.y > CABIN_CEILING


static func piece_inside(a: Vector2i, b: Vector2i) -> bool:
	return is_inside((at(a) + at(b)) * 0.5)


func is_end(n: Vector2i) -> bool:
	return tank.has(n) or boiler.has(n)


## Whether pipe can go through this place: it's on the ship, and nothing solid is there.
func open(n: Vector2i) -> bool:
	if n.x < LEFT or n.x > RIGHT or n.y < TOP or n.y > BOTTOM:
		return false
	var p: Vector2 = at(n)
	# Under the deck, pipe stays inside the hull. It can go through the deck itself, which is above the hull's top.
	if p.y > 22.0 and not Geometry2D.is_point_in_polygon(p, HULL):
		return false
	for r: Rect2 in SOLID + built:
		if r.has_point(p):
			return false
	return not is_end(n)


func piece_between(a: Vector2i, b: Vector2i) -> Piece:
	for p: Piece in pieces:
		if p.has(a) and p.has(b):
			return p
	return null


func pieces_at(n: Vector2i) -> Array[Piece]:
	var out: Array[Piece] = []
	for p: Piece in pieces:
		if p.has(n):
			out.append(p)
	return out


## Why a piece can't go from a to b, or "" if it can. Pipe can start or end inside the tank or the boiler, but
## it can't go through them, or through anything solid.
func why_not(a: Vector2i, b: Vector2i) -> String:
	if piece_between(a, b) != null:
		return "There's pipe there already."
	if not open(b) and not is_end(b):
		return "Something's in the way."
	if is_end(a) and is_end(b):
		return "Something's in the way."
	return ""


func lay(a: Vector2i, b: Vector2i) -> void:
	var p: Piece = Piece.new()
	p.a = a
	p.b = b
	pieces.append(p)


func take_up(p: Piece) -> void:
	pieces.erase(p)


## Whether the tank and the boiler are joined by pipe. If "whole_only", broken pieces don't count. If
## "open_only", pieces with a shut valve don't either, so heat can only get through the open ones.
func joined(whole_only: bool = false, open_only: bool = false) -> bool:
	if tank.is_empty() or boiler.is_empty():
		return false
	var seen: Dictionary[Vector2i, bool] = {}
	var todo: Array[Vector2i] = tank.duplicate()
	for n: Vector2i in todo:
		seen[n] = true
	while not todo.is_empty():
		var n: Vector2i = todo.pop_back()
		if boiler.has(n):
			return true
		for p: Piece in pieces_at(n):
			if whole_only and p.broken or open_only and p.valve and p.shut:
				continue
			var m: Vector2i = p.other(n)
			if not seen.has(m):
				seen[m] = true
				todo.append(m)
	return false


## How far open the way from the tank to the boiler is, from 0 to 1: the best way through, where each way is only
## as open as its most closed valve. 1 with no valves, and 0 if they aren't joined.
func throttle() -> float:
	if tank.is_empty() or boiler.is_empty():
		return 0.0
	var best: Dictionary[Vector2i, float] = {}
	var todo: Array[Vector2i] = tank.duplicate()
	for n: Vector2i in todo:
		best[n] = 1.0
	var out: float = 0.0
	while not todo.is_empty():
		var n: Vector2i = todo.pop_back()
		var here: float = best[n]
		if boiler.has(n):
			out = maxf(out, here)
			continue
		for p: Piece in pieces_at(n):
			var through: float = minf(here, p.amount if p.valve else 1.0)
			if through <= 0.01:
				continue
			var m: Vector2i = p.other(n)
			if through > best.get(m, 0.0) + 0.0001:
				best[m] = through
				todo.append(m)
	return out


## The shortest way to lay pipe from one set of places to another, around anything solid. Pieces outside cost
## "outside_cost" each, so a higher number prefers going inside. Returns the places along the way, or [].
func shortest(from: Array[Vector2i], to: Array[Vector2i], outside_cost: float = 1.0) -> Array[Vector2i]:
	var cost: Dictionary[Vector2i, float] = {}
	var back: Dictionary[Vector2i, Vector2i] = {}
	var goal: Dictionary[Vector2i, bool] = {}
	var start: Dictionary[Vector2i, bool] = {}
	for n: Vector2i in to:
		goal[n] = true
	# A heap of [cost, place], cheapest first, so even the fine grid is quick.
	var heap: Array[Array] = []
	for n: Vector2i in from:
		start[n] = true
		cost[n] = 0.0
		_push(heap, [0.0, n])
	var best: Vector2i = Vector2i(9999, 9999)
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var n: Vector2i = top[1]
		if float(top[0]) > cost[n] + 0.0001:
			continue
		if goal.has(n):
			best = n
			break
		if not start.has(n) and is_end(n):
			continue
		for w: Vector2i in WAYS:
			var m: Vector2i = n + w
			if not goal.has(m) and not open(m):
				continue
			var c: float = cost[n] + (1.0 if piece_inside(n, m) else outside_cost)
			if not cost.has(m) or c < cost[m] - 0.0001:
				cost[m] = c
				back[m] = n
				_push(heap, [c, m])
	if best == Vector2i(9999, 9999):
		return []
	var path: Array[Vector2i] = [best]
	while back.has(path[0]):
		path.push_front(back[path[0]])
	return path


static func _push(heap: Array[Array], item: Array) -> void:
	heap.append(item)
	var i: int = heap.size() - 1
	while i > 0:
		var up: int = (i - 1) >> 1
		if float(heap[up][0]) <= float(heap[i][0]):
			break
		var t: Array = heap[up]
		heap[up] = heap[i]
		heap[i] = t
		i = up


static func _pop(heap: Array[Array]) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i: int = 0
	while true:
		var l: int = i * 2 + 1
		var r: int = l + 1
		var s: int = i
		if l < heap.size() and float(heap[l][0]) < float(heap[s][0]):
			s = l
		if r < heap.size() and float(heap[r][0]) < float(heap[s][0]):
			s = r
		if s == i:
			break
		var t: Array = heap[s]
		heap[s] = heap[i]
		heap[i] = t
		i = s
	return top


## The places inside a box, such as the boiler.
static func places_in(r: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for n: Vector2i in all_places():
		if r.grow(-2.0).has_point(at(n)):
			out.append(n)
	return out
