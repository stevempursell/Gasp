extends RefCounted
## What each wreck in the open sky looks like. She's laid out from the same rooms as your ship, so some are little
## packets and some are long haulers with holds two deep. It's all worked out from her name, her number and what's
## aboard, so she's the same every time you see her and there's nothing more to save.

const Design := preload("res://design.gd")
const View := preload("res://ship_view.gd")
const Modules := preload("res://modules.gd")
const Ship := preload("res://ship.gd")
const Horizon := preload("res://horizon.gd")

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


## The floor of her first row of rooms, from her middle.
const FLOOR_BELOW := FLOOR + (View.CELL.y + View.STAND) * SCALE


## The room on her that's still whole, if there is one: you go down to it by a ladder and cut it out of her. It has
## "i" (its place in her salvage), "ladder" and "x" (from her middle), "col", "id" and whether it's been "cut".
## Fittings stand on deck instead, and so does everything on the older ships, which can't send anyone below on a wreck.
static func below(p: Dictionary) -> Dictionary:
	if Ship.BUILT == null or p.is_empty() or p.get("island", false) or Horizon.here(p):
		return {}
	var salvage: Array = p["salvage"]
	for i: int in salvage.size():
		var row: Array = salvage[i]
		if String(row[0]) != "module" or Modules.is_fitting(String(row[2])):
			continue
		# The ladder's where you come aboard, and the room's next door to it.
		var col: int = floori((float(row[1]) - START) / ROOM)
		col = col - 1 if col > 0 else col + 1
		return {"i": i, "ladder": float(row[1]), "col": col, "x": START + (col + 0.5) * ROOM,
			"id": "%s_%s" % [row[2], row[3]], "cut": row.size() > 4 and String(row[4]) == "cut"}
	return {}


## How far along her deck the last thing stands.
static func _last(p: Dictionary) -> float:
	var far: float = -150.0
	for row: Array in p["salvage"]:
		far = maxf(far, float(row[1]))
	return far


# --- Deep wrecks: decks of rooms one under another, that you climb right down through ---

## How many rooms across and how many decks down a deep wreck is.
const DEEP_WIDE := 5
const DEEP_ROWS := 3
## How tall each of her decks is.
const DECK_HIGH := View.CELL.y * SCALE
## The rooms on each deck of a deep wreck, top first. The bottom one ends in the map room.
const DEEP_ROOMS: Array[Array] = [
	["cargo_d", "cargo_c", "boiler_d", "cargo_d", "storm_d"],
	["tank_d", "cargo_d", "cargo_c", "forge_d", "cargo_d"],
	["cargo_c", "boiler_c", "cargo_d", "sonar_d", "map_c"],
]
## On each deck, the walls between rooms where a door's stuck shut, counted from her first room.
const DEEP_DOORS: Array[Array] = [[2, 4], [1, 3], [2, 4]]


## Whether you go right down into her rather than only along her deck.
static func deep(p: Dictionary) -> bool:
	return p.get("deep", false)


## The floor of one of her decks below, from her middle: 0 is the first one down.
static func floor_of(row: int) -> float:
	return FLOOR_BELOW + row * DECK_HIGH


## Where the ladder down onto each deck is, from her middle. They're at alternate ends, so you cross every deck.
static func deep_ladder_x(row: int) -> float:
	return START + ROOM * (0.35 if row % 2 == 0 else DEEP_WIDE - 0.35)


## Her stuck doors: "x" from her middle and "row".
static func deep_doors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: int in DEEP_ROWS:
		for k: int in DEEP_DOORS[row]:
			out.append({"x": START + k * ROOM, "row": row})
	return out


static func layout(p: Dictionary) -> Design:
	if deep(p):
		var dd := Design.new()
		dd.balloons.clear()
		for row: int in DEEP_ROWS:
			for col: int in DEEP_WIDE:
				dd.rooms[Vector2i(col, row)] = DEEP_ROOMS[row][col]
		return dd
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
	var whole: Dictionary = below(p)
	if not whole.is_empty():
		d.rooms[Vector2i(int(whole["col"]), 0)] = String(whole["id"])
	return d


static func _room(trade: Array, rng: RandomNumberGenerator) -> String:
	return "%s_%s" % [trade[rng.randi() % trade.size()], "dddcc"[rng.randi() % 5]]


## Where her deck ends, from her middle.
static func deck_right(p: Dictionary) -> float:
	if Horizon.here(p):
		return Horizon.DECK_END
	return START + ROOM * (layout(p).last() + 1) + 60.0


## A view of her, to stand at her middle.
static func view(p: Dictionary) -> Node2D:
	if Horizon.here(p):
		return Horizon.view(p)
	var v := View.new()
	v.ship = layout(p)
	v.ruin = 1 + absi(hash(String(p["name"])) + int(p.get("id", 0))) % 1000
	var whole: Dictionary = below(p)
	if not whole.is_empty():
		v.whole = Vector2i(int(whole["col"]), 0)
		v.cut_out = whole["cut"]
		v.way_down = (float(whole["ladder"]) - START) / SCALE
	v.scale = Vector2.ONE * SCALE
	v.position = Vector2(START, FLOOR + View.STAND * SCALE)
	var holder := Node2D.new()
	holder.show_behind_parent = true
	holder.add_child(v)
	v.rebuild()
	return holder
