extends RefCounted
## Where things you build can go, so an outline that fits really fits. Crates don't use this: you let go of them and
## they land wherever they fall.
## Everything here is in the ship's frame, with the deck at 0 and down positive.

const T := preload("res://tuning.gd")
const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")

## Controls, ladders and machines. Nothing can be put over these, so you can always reach them and climb.
static var KEEP_CLEAR: Array[Rect2] = [
	Rect2(-432, -60, 74, 60),        # The workbench
	Rect2(-292, -52, 60, 52),        # The engine
	Rect2(-234, -124, 170, 124),     # The tank and the workshop's valve
	Rect2(-64, -170, 70, 170),       # The ladder up to the wheelhouse
	Rect2(-64, -250, 70, 82),        # The top of that ladder
	Rect2(-64, 0, 70, 170),          # The ladder down into the hold
	Rect2(-156, -260, 72, 92),       # The wheel
	Rect2(-243, -278, 56, 110),      # The left crank, in the wheelhouse
	Rect2(22, -66, 48, 66),          # The Breath Bubble machine
	Rect2(74, -54, 52, 54),          # The winch
	Rect2(242, -110, 56, 110),       # The right crank
	Rect2(288, -58, 62, 58),         # The scoop's handle
	Rect2(100, 98, 34, 69),          # The stores ledger, in the hold
]

## The floors: how high each one is, and where it starts and ends.
static var FLOORS: Array[Vector3] = [
	Vector3(0.0, Ship.DECK_LEFT, Ship.HOLD_HATCH_LEFT),
	Vector3(0.0, Ship.HOLD_HATCH_RIGHT, Ship.DECK_RIGHT),
	Vector3(Ship.UPPER_Y, Ship.UPPER_LEFT, Ship.HATCH_LEFT),
	Vector3(Ship.HOLD_FLOOR, Ship.HOLD.position.x, Ship.HOLD.end.x),
]
## How much room there is under the cabin roof.
static var CABIN_CEILING: float = Ship.UPPER_Y + Ship.UPPER_THICK

## Why something doesn't fit, or "" if it does.
const OK := ""


## The floor you're standing on, from where your feet are.
static func floor_of(feet_y: float) -> float:
	if Ship.BUILT != null:
		return roundf(feet_y / 100.0) * 100.0
	if feet_y > 60.0:
		return Ship.HOLD_FLOOR
	if feet_y < -100.0:
		return Ship.UPPER_Y
	return 0.0


## A box this size, with the middle of its bottom edge here.
static func box(feet: Vector2, size: Vector2) -> Rect2:
	return Rect2(feet - Vector2(size.x * 0.5, size.y), size)


## Whether a box fits with its bottom edge on a floor. "others" are the other boxes already there.
static func why_not(r: Rect2, others: Array[Rect2]) -> String:
	var on: bool = false
	for f: Vector3 in FLOORS:
		if absf(r.end.y - f.x) < 0.5 and r.position.x >= f.y - 0.5 and r.end.x <= f.z + 0.5:
			on = true
	if not on:
		return "There's nothing solid under it there."
	if r.end.y == 0.0 and r.position.x < Ship.HATCH_RIGHT and r.position.y < CABIN_CEILING:
		return "It's too tall to go under the cabin roof."
	for k: Rect2 in KEEP_CLEAR:
		if k.grow(-1.0).intersects(r):
			return "It would be in the way there."
	for o: Rect2 in others:
		if o.grow(1.0).intersects(r):
			return "There's something in the way."
	return OK


## The boxes of every crate that's resting on the ship, except this one.
static func crate_boxes(crates: Array[Crate], except: Crate = null) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c: Crate in crates:
		if c == except or c.gone() or c.carried or c.hung or c.over_edge:
			continue
		var half: Vector2 = Vector2.ZERO
		for p: Vector2 in c.corners():
			half = half.max((p - c.position).abs())
		out.append(Rect2(c.position - half, half * 2.0))
	return out




## The nearest line of the ship's building grid. Everything you build lines up on it: its left edge sits on a line.
static func snap(x: float) -> float:
	return roundf(x / T.GRID) * T.GRID
