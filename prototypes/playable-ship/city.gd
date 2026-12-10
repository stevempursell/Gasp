extends Node2D
## Ember Reach: a city held aloft by lift engines and by the Deep Flue, a shaft that runs down into the storm further
## than anyone has dived. You stop beside its pier, throw the line and haul yourself in, and then its promenade is a
## floor you can walk on, under one great Breath Bubble. Its stalls are services: missions, repairs and fuel today,
## with shuttered ones waiting for more.
##
## The node's own middle is the left end of the pier, at the height you walk at.

const Ship := preload("res://ship.gd")
const Shield := preload("res://effects/shield.gd")

const NAME := "Ember Reach"
const FLUE := "the Deep Flue"
## Where it floats on the voyage (the left end of its pier).
const AT := Vector2(62.0, 52.0)
## How the painting sits round the pier's end, and how far along you can walk.
const PICTURE := Rect2(-12.9, -648.4, 1761.3, 983.0)
const QUAY_RIGHT := 1734.0
## The skyline behind: its foot is hidden by the waterfront, and it thins into haze at its edges.
const SKYLINE := Rect2(-700.0, -2640.0, 4500.0, 2512.0)
## The line reaches the pier from this far off the bow, and this far above or below.
const REACH := Vector2(1100.0, 420.0)
const BUBBLE := Rect2(-560.0, -1850.0, 2860.0, 2560.0)
## The upper districts, behind the street: where each copy of the painting stands, whether it is turned round, and how far back it looks.
const UPPER: Array[Dictionary] = [
	{"at": Rect2(330.0, -1560.0, 1300.0, 726.0), "flip": true, "shade": Color(0.6, 0.64, 0.74)},
	{"at": Rect2(175.0, -1150.0, 1585.0, 885.0), "flip": false, "shade": Color(0.8, 0.82, 0.88)},
]
## The pale far city behind is put away for now (Steve, 2026-12-09); the painting is kept.
const SHOW_SKYLINE := false

## Every stall along the promenade, left to right. "open" ones do something. The shut ones are room for services
## to come: each only needs its "open" set and something to do in main.gd's _on_city().
const SERVICES: Array[Dictionary] = [
	{"key": "jobs", "name": "Mission office", "x": 305.0, "open": true, "do": "Read the mission board", "sign": Vector2(304, -138), "px": 12, "wide": 107.0},
	{"key": "repair", "name": "Shipwright's yard", "x": 535.0, "open": true, "do": "Have her mended", "sign": Vector2(525, -146), "px": 9, "wide": 86.0},
	{"key": "fuel", "name": "Flue station", "x": 791.0, "open": true, "do": "Fill her tanks", "sign": Vector2(791, -188), "px": 11, "board": true},
	{"key": "chandler", "name": "Chandler", "x": 970.0, "open": false, "do": "Read the notice",
		"shut": "The chandler's shutter is down, and a chalked note says they'll trade stores again once the supply runs start."},
	{"key": "charts", "name": "Chart room", "x": 1060.0, "open": false, "do": "Read the notice", "sign": Vector2(1060, -120), "px": 7, "wide": 57.0,
		"shut": "The chart room is shut. A card on the shutter says the cartographer is away sounding the lower bands."},
	{"key": "outfitter", "name": "Outfitter", "x": 1150.0, "open": false, "do": "Read the notice",
		"shut": "The outfitter's shutter is down. Somebody has scratched 'back when there's iron' into the paint."},
	{"key": "kettle", "name": "The Kettle", "x": 1319.0, "open": false, "do": "Look in at the Kettle", "sign": Vector2(1299, -140), "px": 11, "wide": 76.0, "says": "The Kettle",
		"shut": "The Kettle's table is out, but Odile says there's nothing on the menu until somebody brings her fish."},
	{"key": "lodgings", "name": "Lodgings", "x": 1696.0, "open": false, "do": "Knock", "sign": Vector2(1695, -141), "px": 9, "wide": 72.0, "says": "Rooms to let",
		"shut": "A card in the window says rooms to let, ask within. You knock, and nobody comes yet."},
]

## The lift engines under the keel and the top of the Deep Flue, for their glow.
const ENGINES: Array[Vector2] = [Vector2(331.0, 104.0), Vector2(465.0, 117.0), Vector2(594.0, 126.0),
	Vector2(1196.0, 126.0), Vector2(1325.0, 117.0), Vector2(1440.0, 104.0)]
const FLUE_AT := Vector2(890.0, 160.0)

var docked: bool = false
## How close the ship's bow is, for the line drawn to it while you haul in.
var grappled: bool = false
var _picture: Texture2D
var _skyline: Texture2D
var _upper: Texture2D
var _people: Array[Texture2D] = []
var _folk: Array[Dictionary] = []
var _body: StaticBody2D
var _shape: CollisionShape2D
var _bubble: Node2D
var _glow: Node2D
var _t: float = 0.0
var _font: Font


static func service(key: String) -> Dictionary:
	for s: Dictionary in SERVICES:
		if s["key"] == key:
			return s
	return {}


func _ready() -> void:
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_font = ThemeDB.fallback_font
	if ResourceLoader.exists("res://pictures/city/city.png"):
		_picture = load("res://pictures/city/city.png")
	if ResourceLoader.exists("res://pictures/city/skyline.png"):
		_skyline = load("res://pictures/city/skyline.png")
	if ResourceLoader.exists("res://pictures/city/upper.png"):
		_upper = load("res://pictures/city/upper.png")
	for i: int in 8:
		var path: String = "res://pictures/city/person_%d.png" % i
		if ResourceLoader.exists(path):
			_people.append(load(path))
	_body = StaticBody2D.new()
	_body.collision_layer = Ship.L_WALL
	_body.collision_mask = 0
	var mat: PhysicsMaterial = PhysicsMaterial.new()
	mat.friction = 1.0
	_body.physics_material_override = mat
	_shape = CollisionShape2D.new()
	_shape.shape = RectangleShape2D.new()
	_shape.disabled = true
	_body.add_child(_shape)
	add_child(_body)
	# The glow of the engines and the Flue is added light, over the painting.
	_glow = Node2D.new()
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	_bubble = Shield.new()
	_bubble.size = BUBBLE.size
	# Fine and faint, so up close it is a shimmer over the street and not a pattern across it.
	_bubble.pixel = 2.0
	_bubble.modulate = Color(1, 1, 1, 0.22)
	_bubble.position = BUBBLE.get_center()
	add_child(_bubble)
	_people_out()
	visible = false


## Who is out on the promenade: some stand at their stalls, and the rest stroll up and down it.
func _people_out() -> void:
	_folk.clear()
	if _people.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	# The harbourmaster, the shipwright and the engineer keep to their own stalls.
	for i: int in 3:
		_folk.append({"who": i, "x": float(SERVICES[i]["x"]) + 38.0, "home": float(SERVICES[i]["x"]) + 38.0, "roam": 14.0, "v": 0.0, "wait": rng.randf_range(1.0, 4.0), "face": -1.0})
	for i: int in range(3, _people.size()):
		var x: float = rng.randf_range(236.0, QUAY_RIGHT - 60.0)
		_folk.append({"who": i, "x": x, "home": x, "roam": rng.randf_range(260.0, 700.0), "v": 0.0, "wait": rng.randf_range(0.0, 5.0), "face": 1.0})
	# A few more of the same faces further along, so the place feels lived in.
	for i: int in [4, 7, 3, 6]:
		if i < _people.size():
			var x2: float = rng.randf_range(500.0, QUAY_RIGHT - 80.0)
			_folk.append({"who": i, "x": x2, "home": x2, "roam": rng.randf_range(200.0, 600.0), "v": 0.0, "wait": rng.randf_range(0.0, 6.0), "face": -1.0})


func _process(dt: float) -> void:
	_t += dt
	if not visible:
		return
	for f: Dictionary in _folk:
		f["wait"] = float(f["wait"]) - dt
		if float(f["wait"]) <= 0.0:
			if float(f["v"]) != 0.0:
				# Stops for a while, to talk or look at something.
				f["v"] = 0.0
				f["wait"] = 1.5 + fmod(absf(float(f["x"])) * 0.37 + _t, 4.0)
			else:
				var to: float = float(f["home"]) + float(f["roam"]) * sin(_t * 0.31 + float(f["home"]))
				to = clampf(to, 215.0, QUAY_RIGHT - 30.0)
				f["v"] = signf(to - float(f["x"])) * (26.0 if int(f["who"]) != 5 else 44.0)
				f["face"] = signf(float(f["v"])) if float(f["v"]) != 0.0 else float(f["face"])
				f["wait"] = absf(to - float(f["x"])) / maxf(1.0, absf(float(f["v"])))
		f["x"] = float(f["x"]) + float(f["v"]) * dt
	queue_redraw()
	_glow.queue_redraw()


## Alongside: the pier and the promenade become one floor, level with the ship's deck.
func set_docked(on: bool) -> void:
	docked = on
	if on:
		var left: float = Ship.DECK_RIGHT - 4.0 - position.x
		var floor_rect: Rect2 = Rect2(left, 0.0, QUAY_RIGHT - left, 16.0)
		(_shape.shape as RectangleShape2D).size = floor_rect.size
		_body.position = floor_rect.get_center()
	_shape.set_deferred("disabled", not on)
	queue_redraw()


func _draw() -> void:
	# The rest of the city climbs away behind the waterfront, far taller and wider than it, pale with distance.
	if _skyline != null:
		if SHOW_SKYLINE:
			draw_texture_rect(_skyline, SKYLINE, false)
	if _upper != null:
		for u: Dictionary in UPPER:
			var at: Rect2 = u["at"]
			if u["flip"]:
				draw_set_transform(Vector2(at.position.x * 2.0 + at.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect(_upper, at, false, u["shade"])
			draw_set_transform(Vector2.ZERO)
	if _picture != null:
		# The Flue carries on down out of sight: an iron shaft with a lit slit, darkening as it goes.
		var top: float = 250.0
		for n: int in 24:
			var shade: float = pow(0.9, float(n))
			var y: float = top + float(n) * 120.0
			draw_rect(Rect2(FLUE_AT.x - 86.0, y, 172.0, 121.0), Color(0.2 * shade, 0.12 * shade, 0.11 * shade))
			draw_rect(Rect2(FLUE_AT.x - 86.0, y, 12.0, 121.0), Color(0.11 * shade, 0.07 * shade, 0.07 * shade))
			draw_rect(Rect2(FLUE_AT.x + 74.0, y, 12.0, 121.0), Color(0.11 * shade, 0.07 * shade, 0.07 * shade))
			draw_rect(Rect2(FLUE_AT.x - 13.0, y, 26.0, 121.0), Color(0.85 * shade, 0.2 * shade, 0.1 * shade))
			draw_rect(Rect2(FLUE_AT.x - 4.0, y, 8.0, 121.0), Color(1.0 * shade, 0.45 * shade, 0.2 * shade))
			draw_rect(Rect2(FLUE_AT.x - 95.0, y + 96.0, 190.0, 18.0), Color(0.14 * shade, 0.09 * shade, 0.08 * shade))
		draw_texture_rect(_picture, PICTURE, false)
	_draw_signs()
	_draw_people()
	if grappled or docked:
		_draw_gangway()


## Each stall's name, lettered onto the board the painting hangs over it. A stall with no painted board gets one drawn.
func _draw_signs() -> void:
	for s: Dictionary in SERVICES:
		if not s.has("sign"):
			continue
		var name: String = String(s.get("says", s["name"] if s["open"] else "Opening soon"))
		var px: int = int(s["px"])
		var at: Vector2 = s["sign"]
		var w: float = float(s.get("wide", _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 16.0))
		if s.get("board", false):
			var box: Rect2 = Rect2(at.x - w * 0.5, at.y - float(px) * 0.9, w, float(px) * 1.8)
			draw_rect(box.grow(2.0), Color("2a1d22"))
			draw_rect(box, Color("7a5234"))
			draw_rect(Rect2(box.position, Vector2(box.size.x, 2.0)), Color("9a6c45"))
		var base: Vector2 = Vector2(at.x - w * 0.5, at.y + float(px) * 0.36)
		draw_string(_font, base + Vector2(0, 1), name, HORIZONTAL_ALIGNMENT_CENTER, w, px, Color("2a1d22"))
		draw_string(_font, base, name, HORIZONTAL_ALIGNMENT_CENTER, w, px, Color("f2dfb0"))


func _draw_people() -> void:
	for f: Dictionary in _folk:
		var tex: Texture2D = _people[int(f["who"])]
		var k: float = 0.178
		var size: Vector2 = Vector2(tex.get_width(), tex.get_height()) * k
		var walking: bool = float(f["v"]) != 0.0
		# A walker rocks from foot to foot, and somebody standing just breathes.
		var step: float = sin(_t * 9.0 + float(f["home"])) if walking else 0.0
		var bob: float = -absf(step) * 2.2 if walking else sin(_t * 1.6 + float(f["home"])) * 0.6
		var at: Vector2 = Vector2(float(f["x"]), bob)
		draw_set_transform(at, step * 0.045, Vector2(float(f["face"]), 1.0))
		draw_texture_rect(tex, Rect2(-size.x * 0.5, -size.y, size.x, size.y), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Boards from the ship's bow to the pier, with a rope rail, and the line you hauled in on.
func _draw_gangway() -> void:
	var a: Vector2 = Vector2(Ship.DECK_RIGHT + 20.0 - position.x, -position.y)
	var b: Vector2 = Vector2(34.0, 0.0)
	if not docked:
		var rope: PackedVector2Array = PackedVector2Array()
		var sag: Vector2 = (a + b) * 0.5 + Vector2(0, 40.0)
		for i: int in 13:
			var q: float = float(i) / 12.0
			rope.append(a.lerp(sag, q).lerp(sag.lerp(b, q), q))
		draw_polyline(rope, Color("2a1d22"), 5.0)
		draw_polyline(rope, Color("b89a6a"), 2.5)
		return
	draw_line(a + Vector2(0, 5), b + Vector2(0, 5), Color("2a1d22"), 12.0)
	draw_line(a + Vector2(0, 4), b + Vector2(0, 4), Color("8a6a4a"), 8.0)
	draw_line(a + Vector2(0, 1.5), b + Vector2(0, 1.5), Color("b08a5e"), 2.5)
	var n: int = int(absf(b.x - a.x) / 26.0)
	for i: int in n + 1:
		var x: float = lerpf(a.x, b.x, float(i) / float(maxi(n, 1)))
		draw_line(Vector2(x, 0), Vector2(x, 9), Color("2a1d22", 0.7), 1.5)
	for post: Vector2 in [a + Vector2(6, 0), b - Vector2(6, 0)]:
		draw_line(post + Vector2(0, 4), post + Vector2(0, -34), Color("2a1d22"), 6.0)
		draw_line(post + Vector2(0, 4), post + Vector2(0, -33), Color("7a5a40"), 3.0)
	var rail: PackedVector2Array = PackedVector2Array()
	for i: int in 11:
		var q2: float = float(i) / 10.0
		rail.append(Vector2(lerpf(a.x + 6.0, b.x - 6.0, q2), -47.0 + 12.0 * sin(q2 * PI) + sin(_t * 1.3 + q2 * 4.0) * 1.2))
	draw_polyline(rail, Color("2a1d22"), 4.0)
	draw_polyline(rail, Color("b89a6a"), 2.0)


## The engines flicker, and the Flue breathes: a slow pulse of red light from far below.
func _draw_glow() -> void:
	for i: int in ENGINES.size():
		var flick: float = 0.75 + 0.25 * sin(_t * 17.0 + float(i) * 2.1) * sin(_t * 7.3 + float(i))
		for r: int in 5:
			var q: float = float(r) / 4.0
			_glow.draw_circle(ENGINES[i] + Vector2(0, 40.0 + 90.0 * q), 70.0 - 34.0 * q, Color(1.0, 0.55, 0.25, 0.05 * flick))
	var breath: float = 0.5 + 0.5 * sin(_t * 0.7)
	for r: int in 9:
		var q2: float = float(r) / 8.0
		_glow.draw_circle(FLUE_AT + Vector2(0, 60.0 + 900.0 * q2), 150.0 + 220.0 * q2, Color(1.0, 0.25, 0.08, (0.02 + 0.05 * breath) * (0.4 + 0.6 * q2)))
