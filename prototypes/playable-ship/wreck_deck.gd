extends Node2D
## The wreck once there's a line on it. It's hauled in beside the ship, and then it's a deck you can walk on:
## a gangplank joins the two, and its crates are real crates. Before that, the storm view draws it far off.

const Ship := preload("res://ship.gd")

## The wreck's deck, from its own middle. The deck's top is 14 above the middle.
const DECK_LEFT := -255.0
const DECK_RIGHT := 190.0
const PICTURE := Rect2(-309.0, -190.0, 559.5, 379.5)
## A floating island's painting, placed so its flat top is the same walkable deck.
const ISLAND_PICTURE := Rect2(-317.4, -162.2, 1004.6, 560.8)
## An island's top runs much further than a wreck's deck.
const ISLAND_DECK_RIGHT := 630.0
static var _island: Texture2D = null
const Wrecks := preload("res://wrecks.gd")

## The wreck this is, in the open sky: each has a shape of her own (wrecks.gd). Empty for the old one painting.
var place: Dictionary = {}:
	set(p):
		place = p
		if _view != null:
			_view.queue_free()
			_view = null
		island = p.get("island", false)
		if not p.is_empty() and not island:
			_view = Wrecks.view(p)
			add_child(_view)
var _view: Node2D = null

## Whether this is an island rather than a wreck.
var island: bool = false:
	set(on):
		island = on
		queue_redraw()

var docked: bool = false
var _picture: Texture2D
var _floors: Array[StaticBody2D] = []
var _mat: PhysicsMaterial = PhysicsMaterial.new()
var _t: float = 0.0


func _ready() -> void:
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_picture = load("res://pictures/wreck.png")
	_mat.friction = 1.0
	visible = false


## Where her deck ends, on the far side from your ship.
func deck_right() -> float:
	if island:
		return ISLAND_DECK_RIGHT
	return DECK_RIGHT if _view == null else Wrecks.deck_right(place)


func _process(dt: float) -> void:
	_t += dt
	if visible:
		queue_redraw()


## Alongside: the plank and the wreck's deck become one floor, level with the ship's deck.
func set_docked(on: bool) -> void:
	docked = on
	for b: StaticBody2D in _floors:
		b.queue_free()
	_floors.clear()
	Ship.open_below()
	queue_redraw()
	if not on:
		return
	var left: float = Ship.DECK_RIGHT - 4.0 - position.x
	var right: float = deck_right()
	if Wrecks.Horizon.here(place):
		_build_horizon(left)
		return
	if not place.is_empty() and Wrecks.deep(place):
		_build_deep(left, right)
		return
	var down: Dictionary = {} if place.is_empty() else Wrecks.below(place)
	if down.is_empty():
		_solid(Rect2(left, -14.0, right - left, 16.0), Ship.L_WALL)
		return
	# Her deck has a covered way down in it, and under that is a run of rooms you can walk the length of.
	var x: float = down["ladder"]
	_solid(Rect2(left, -14.0, x - 17.0 - left, 16.0), Ship.L_WALL)
	_solid(Rect2(x - 19.0, -14.0, 38.0, 8.0), Ship.L_PLANK | Ship.L_GRATING)
	_solid(Rect2(x + 17.0, -14.0, right - x - 17.0, 16.0), Ship.L_WALL)
	var rooms: Rect2 = Rect2(Wrecks.START, 2.0, Wrecks.ROOM * (Wrecks.layout(place).last() + 1), Wrecks.FLOOR_BELOW - 2.0)
	_solid(Rect2(rooms.position.x - 12.0, rooms.end.y, rooms.size.x + 24.0, 16.0), Ship.L_WALL)
	for side: float in [rooms.position.x - 10.0, rooms.end.x - 2.0]:
		_solid(Rect2(side, rooms.position.y, 12.0, rooms.size.y), Ship.L_WALL)
	Ship.open_below(Rect2(rooms.position + position, rooms.size), Vector3(x + position.x, 0.0, rooms.end.y + position.y))


## A deep wreck: her deck, then a floor under each deck of rooms with a hole where the next ladder goes down, walls at
## her ends, and a stuck door wherever one hasn't been forced yet.
func _build_deep(left: float, right: float) -> void:
	var tops: Array[float] = [-14.0]
	for row: int in Wrecks.DEEP_ROWS:
		tops.append(Wrecks.floor_of(row))
	var ladders: Array[Vector3] = []
	for line: int in tops.size():
		var y: float = tops[line]
		var from: float = left if line == 0 else Wrecks.START
		var to: float = right if line == 0 else Wrecks.START + Wrecks.ROOM * Wrecks.DEEP_WIDE
		if line < Wrecks.DEEP_ROWS:
			var x: float = Wrecks.deep_ladder_x(line)
			_solid(Rect2(from, y, x - 17.0 - from, 16.0), Ship.L_WALL)
			_solid(Rect2(x - 19.0, y, 38.0, 8.0), Ship.L_PLANK | Ship.L_GRATING)
			_solid(Rect2(x + 17.0, y, to - x - 17.0, 16.0), Ship.L_WALL)
			ladders.append(Vector3(x + position.x, y + position.y, tops[line + 1] + position.y))
		else:
			_solid(Rect2(from, y, to - from, 16.0), Ship.L_WALL)
	var rooms: Rect2 = Rect2(Wrecks.START, 2.0, Wrecks.ROOM * Wrecks.DEEP_WIDE, tops[-1] - 2.0)
	for side: float in [rooms.position.x - 10.0, rooms.end.x - 2.0]:
		_solid(Rect2(side, rooms.position.y, 12.0, rooms.size.y), Ship.L_WALL)
	_door_bodies.clear()
	var doors: Array[Dictionary] = Wrecks.deep_doors()
	for i: int in doors.size():
		if i in place.get("forced", []):
			continue
		var d: Dictionary = doors[i]
		var floor_y: float = Wrecks.floor_of(int(d["row"]))
		_solid(Rect2(float(d["x"]) - 6.0, floor_y - Wrecks.DECK_HIGH + 16.0, 12.0, Wrecks.DECK_HIGH - 16.0), Ship.L_WALL)
		_door_bodies[i] = _floors[-1]
	# The deck's ladder top is level with your own deck; the rest are where each floor is.
	ladders[0].y = 0.0
	var first: Vector3 = ladders.pop_front()
	Ship.open_below(Rect2(rooms.position + position, rooms.size), first, ladders)


## The Pneuma Horizon (horizon.gd): one floor from the plank through the cabin and along her deck, then two decks of rooms under it.
func _build_horizon(left: float) -> void:
	const H := Wrecks.Horizon
	var tops: Array[float] = [H.FLOOR]
	for row: int in H.ROOMS.size():
		tops.append(H.floor_of(row))
	var wide: float = H.ROOM.x * H.ROOMS[0].size()
	var ladders: Array[Vector3] = []
	for line: int in tops.size():
		var y: float = tops[line]
		var from: float = left if line == 0 else H.BELOW
		var to: float = H.DECK_END if line == 0 else H.BELOW + wide
		if line == H.ROOMS.size():
			_solid(Rect2(from, y, to - from, 16.0), Ship.L_WALL)
			continue
		var x: float = H.ladder_x(line)
		_solid(Rect2(from, y, x - 17.0 - from, 16.0), Ship.L_WALL)
		_solid(Rect2(x - 19.0, y, 38.0, 8.0), Ship.L_PLANK | Ship.L_GRATING)
		_solid(Rect2(x + 17.0, y, to - x - 17.0, 16.0), Ship.L_WALL)
		ladders.append(Vector3(x + position.x, y + position.y, tops[line + 1] + position.y))
	var rooms: Rect2 = Rect2(H.BELOW, 2.0, wide, tops[-1] - 2.0)
	for side: float in [rooms.position.x - 10.0, rooms.end.x - 2.0]:
		_solid(Rect2(side, rooms.position.y, 12.0, rooms.size.y), Ship.L_WALL)
	# Her raised bow stops you at the far end of the deck.
	_solid(Rect2(H.DECK_END, H.FLOOR - 90.0, 12.0, 100.0), Ship.L_WALL)
	ladders[0].y = 0.0
	var first: Vector3 = ladders.pop_front()
	Ship.open_below(Rect2(rooms.position + position, rooms.size), first, ladders)


## The stuck doors still shut, by number, and their bodies.
var _door_bodies: Dictionary[int, StaticBody2D] = {}


## Where each stuck door that's still shut is, for the hands: number to the middle of the door, on the ship.
func shut_doors() -> Dictionary[int, Vector2]:
	var out: Dictionary[int, Vector2] = {}
	var doors: Array[Dictionary] = Wrecks.deep_doors()
	for i: int in _door_bodies:
		out[i] = position + Vector2(float(doors[i]["x"]), Wrecks.floor_of(int(doors[i]["row"])) - 40.0)
	return out


## You've forced a door: it swings open and stays open, even if you have to come back for another go.
func force(i: int) -> void:
	if not _door_bodies.has(i):
		return
	var b: StaticBody2D = _door_bodies[i]
	_door_bodies.erase(i)
	_floors.erase(b)
	b.queue_free()
	if not place.has("forced"):
		place["forced"] = []
	(place["forced"] as Array).append(i)
	queue_redraw()


func _solid(r: Rect2, layer: int) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.physics_material_override = _mat
	body.position = r.get_center()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = r.size
	body.add_child(shape)
	add_child(body)
	_floors.append(body)


func _draw() -> void:
	# The line to the wreck: from the crane's beam on a ship that has one, and otherwise from the coil at the bow.
	var crane: Vector2 = (Vector2(Ship.BEAM_END, Ship.BEAM_Y) if Ship.HAS_CRANE else Ship.LINE_AT + Vector2(6.0, -10.0)) - position
	var cleat: Vector2 = Vector2(DECK_LEFT + 20.0, -20.0)
	var sag: Vector2 = (crane + cleat) * 0.5 + Vector2(0, 30.0 if docked else 8.0)
	var rope: PackedVector2Array = PackedVector2Array()
	for k: int in 13:
		var q: float = float(k) / 12.0
		rope.append(crane.lerp(sag, q).lerp(sag.lerp(cleat, q), q))
	# Once the plank is down its rope rail does the job, so a ship without a crane coils the line again.
	if Ship.HAS_CRANE or not docked:
		for k: int in rope.size() - 1:
			preload("res://art.gd").rope(self, rope[k], rope[k + 1], 5.0)
	if island:
		if _island == null:
			_island = load("res://pictures/island.png")
		draw_texture_rect(_island, ISLAND_PICTURE, false)
	elif _view == null and _picture != null:
		draw_texture_rect(_picture, PICTURE, false)
	if not place.is_empty() and Wrecks.deep(place) and not island:
		_draw_deep()
	if not docked:
		return
	# The gangplank: boards from the ship's bow to the wreck's deck, with a rope rail.
	# It starts where the ship's bow gate, folded down, ends.
	var a: Vector2 = Vector2(Ship.DECK_RIGHT + Ship.GATE_LEN - 14.0 - position.x, -14.0)
	var b: Vector2 = Vector2(DECK_LEFT + 30.0, -14.0)
	draw_line(a + Vector2(0, 5), b + Vector2(0, 5), Color("2a1d22"), 12.0)
	draw_line(a + Vector2(0, 4), b + Vector2(0, 4), Color("8a6a4a"), 8.0)
	draw_line(a + Vector2(0, 1.5), b + Vector2(0, 1.5), Color("b08a5e"), 2.5)
	var n: int = int(absf(b.x - a.x) / 26.0)
	for k: int in n + 1:
		var x: float = lerpf(a.x, b.x, float(k) / float(maxi(n, 1)))
		draw_line(Vector2(x, 0), Vector2(x, 9), Color("2a1d22", 0.7), 1.5)
	for post: Vector2 in [a + Vector2(6, 0), b - Vector2(6, 0)]:
		draw_line(post + Vector2(0, 4), post + Vector2(0, -34), Color("2a1d22"), 6.0)
		draw_line(post + Vector2(0, 4), post + Vector2(0, -33), Color("7a5a40"), 3.0)
	var rail: PackedVector2Array = PackedVector2Array()
	for k: int in 11:
		var q2: float = float(k) / 10.0
		rail.append(Vector2(lerpf(a.x + 6.0, b.x - 6.0, q2), -47.0 + 12.0 * sin(q2 * PI) + sin(_t * 1.3 + q2 * 4.0) * 1.2))
	draw_polyline(rail, Color("2a1d22"), 4.0)
	draw_polyline(rail, Color("b89a6a"), 2.0)


## A deep wreck's ladders, one down from each deck, and her doors: shut, or hanging open where you forced them.
func _draw_deep() -> void:
	const View := preload("res://ship_view.gd")
	var ladder: Texture2D = View.part_picture("ladder")
	var shut: Texture2D = View.part_picture("door_shut")
	var forced: Texture2D = View.part_picture("door_forced")
	var top: float = -14.0
	for row: int in Wrecks.DEEP_ROWS:
		var x: float = Wrecks.deep_ladder_x(row)
		var from: float = top - (34.0 if row == 0 else 4.0)
		draw_texture_rect(ladder, Rect2(x - 11.0, from, 22.0, Wrecks.floor_of(row) - from), false)
		top = Wrecks.floor_of(row)
	var doors: Array[Dictionary] = Wrecks.deep_doors()
	var open: Array = place.get("forced", [])
	for i: int in doors.size():
		var x2: float = float(doors[i]["x"])
		var floor_y: float = Wrecks.floor_of(int(doors[i]["row"]))
		var high: float = Wrecks.DECK_HIGH - 18.0
		if i in open:
			var w: float = forced.get_width() * high / forced.get_height()
			draw_texture_rect(forced, Rect2(x2 - w * 0.3, floor_y - high, w, high), false)
		else:
			var w2: float = shut.get_width() * high / shut.get_height()
			draw_texture_rect(shut, Rect2(x2 - w2 * 0.5, floor_y - high, w2, high), false)
