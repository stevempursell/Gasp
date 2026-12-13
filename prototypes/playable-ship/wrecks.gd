extends RefCounted
## What each wreck in the open sky looks like. She's laid out from the same rooms as your ship, so some are little
## packets and some are long haulers with holds two deep. It's all worked out from her name, her number and what's
## aboard, so she's the same every time you see her and there's nothing more to save.

const Design := preload("res://design.gd")
const View := preload("res://ship_view.gd")

## The game draws ships at half the size their pieces are painted.
const SCALE := 0.5
const ROOM := 110.0
## Where her rooms start, from her middle, and where her deck's top is.
const START := -200.0
const FLOOR := -14.0
## What she was for, which says what rooms she had.
const TRADES: Array[Array] = [
	["cargo", "cargo", "cargo", "boiler"],
	["boiler", "map", "cargo", "tank"],
	["sonar", "map", "tank", "boiler"],
	["forge", "cargo", "boiler", "storm"],
]


## How far along her deck the last thing stands.
static func _last(p: Dictionary) -> float:
	var far: float = -150.0
	for row: Array in p["salvage"]:
		far = maxf(far, float(row[1]))
	return far


static func layout(p: Dictionary) -> Design:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(p["name"])) + int(p.get("id", 0)) * 7919
	var d := Design.new()
	d.balloons.clear()
	var far: float = _last(p)
	var wide: int = maxi(3, ceili((far + 30.0 - START) / ROOM))
	# She can be longer than what's on her needs, which leaves space for a room on deck at the far end.
	wide += rng.randi() % (3 if wide == 3 else 2)
	var trade: Array = TRADES[rng.randi() % TRADES.size()]
	for col: int in wide:
		d.rooms[Vector2i(col, 0)] = _room(trade, rng)
	# Some have a second row of rooms, and a few of those a third. Each row sits under the one above.
	var from: int = 0
	var to: int = wide
	for row: int in [1, 2]:
		if rng.randf() > (0.6 if row == 1 else 0.35) or to - from < 2:
			break
		from += rng.randi() % 2
		to = maxi(from + 1, to - rng.randi() % 3)
		for col: int in range(from, to):
			d.rooms[Vector2i(col, row)] = _room(trade, rng)
	# And some have a room up on deck at the far end, where there's nothing in the way of it.
	if far < START + ROOM * (wide - 1) - 10.0 and rng.randf() < 0.6:
		d.rooms[Vector2i(wide - 1, -1)] = _room(trade, rng)
	return d


static func _room(trade: Array, rng: RandomNumberGenerator) -> String:
	return "%s_%s" % [trade[rng.randi() % trade.size()], "dddcc"[rng.randi() % 5]]


## Where her deck ends, from her middle.
static func deck_right(p: Dictionary) -> float:
	return START + ROOM * (layout(p).last() + 1) + 60.0


## A view of her, to stand at her middle.
static func view(p: Dictionary) -> Node2D:
	var v := View.new()
	v.ship = layout(p)
	v.ruin = 1 + absi(hash(String(p["name"])) + int(p.get("id", 0))) % 1000
	v.scale = Vector2.ONE * SCALE
	v.position = Vector2(START, FLOOR + View.STAND * SCALE)
	var holder := Node2D.new()
	holder.show_behind_parent = true
	holder.add_child(v)
	v.rebuild()
	return holder
