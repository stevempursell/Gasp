extends RefCounted
## Where things can go. Crates, and everything you build, use this, so an outline that fits really fits.
## Everything here is in the ship's frame, with the deck at 0 and down positive.

const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")

## Controls, ladders and machines. Nothing can be put over these, so you can always reach them and climb.
const KEEP_CLEAR: Array[Rect2] = [
	Rect2(-520, -60, 74, 60),        # The workshop
	Rect2(-318, -52, 60, 52),        # The engine
	Rect2(-162, -124, 100, 124),     # The tank
	Rect2(-230, -170, 92, 170),      # The ladder to the cabin roof, its post and the workshop's valve
	Rect2(-240, -250, 80, 80),       # The top of that ladder
	Rect2(-48, -82, 64, 82),         # The wheel
	Rect2(134, -54, 52, 54),         # The winch
	Rect2(302, -110, 56, 110),       # The right crank
	Rect2(-324, -280, 56, 110),      # The left crank, on the cabin roof
	Rect2(432, -56, 44, 56),         # The scoop's handle
]

## The floors: how high each one is, and where it starts and ends.
const FLOORS: Array[Vector3] = [
	Vector3(0.0, Ship.DECK_LEFT, Ship.HOLD_HATCH_LEFT),
	Vector3(0.0, Ship.HOLD_HATCH_RIGHT, Ship.DECK_RIGHT),
	Vector3(Ship.UPPER_Y, Ship.DECK_LEFT, Ship.HATCH_RIGHT),
	Vector3(Ship.HOLD_FLOOR, Ship.HOLD.position.x, Ship.HOLD.end.x),
]
## How much room there is under the cabin roof.
const CABIN_CEILING := Ship.UPPER_Y + Ship.UPPER_THICK

## Why something doesn't fit, or "" if it does.
const OK := ""


## The floor you're standing on, from where your feet are.
static func floor_of(feet_y: float) -> float:
	if feet_y > 60.0:
		return Ship.HOLD_FLOOR
	if feet_y < -100.0:
		return Ship.UPPER_Y
	return 0.0


## A box this size, with the middle of its bottom edge here.
static func box(feet: Vector2, size: Vector2) -> Rect2:
	return Rect2(feet - Vector2(size.x * 0.5, size.y), size)


## Where a box would end up if it were let go here: on the deck, or down in the hold if it's over the hatch.
static func settle(feet: Vector2, size: Vector2) -> Vector2:
	var half: float = size.x * 0.5
	if feet.y == 0.0 and feet.x - half >= Ship.HOLD_HATCH_LEFT and feet.x + half <= Ship.HOLD_HATCH_RIGHT:
		return Vector2(feet.x, Ship.HOLD_FLOOR)
	return feet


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


## Finds the closest place near "want" that fits, looking a little to either side. Returns where its bottom
## edge would be, and why it doesn't fit if nothing nearby does.
static func near_spot(want: Vector2, size: Vector2, others: Array[Rect2]) -> Dictionary:
	var first: String = ""
	for step: float in [0.0, -6.0, 6.0, -12.0, 12.0, -18.0, 18.0]:
		var feet: Vector2 = settle(want + Vector2(step, 0.0), size)
		var why: String = why_not(box(feet, size), others)
		if step == 0.0:
			first = why
		if why == OK:
			return {"feet": feet, "why": OK}
	return {"feet": settle(want, size), "why": first}
