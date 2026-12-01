extends Node2D
## The ship. The solid parts and the picture use the same measurements, so you stand on what you see.
## Heat, lift and weight come from flight.gd. This file shows them.

const T := preload("res://tuning.gd")
const Flight := preload("res://flight.gd")
const Crate := preload("res://crate.gd")

const DECK_LEFT := -520.0
const DECK_RIGHT := 520.0
const DECK_THICK := 24.0
const UPPER_Y := -170.0
const UPPER_THICK := 14.0
const HATCH_LEFT := -236.0
const HATCH_RIGHT := -166.0
const LADDER_X := -201.0
const RAIL_H := 46.0
const BENCH := Rect2(-520, -60, 74, 60)
const DECK_AREA := Rect2(-536, -900, 1070, 930)
const LAMPS: Array[Vector2] = [Vector2(-335, -156), Vector2(62, -104), Vector2(470, -104)]

# Things you can use, by where you stand.
const VALVE_LEFT := Vector2(-285, UPPER_Y)
const VALVE_RIGHT := Vector2(262, 0)
const VALVE_WORKSHOP := Vector2(-372, 0)
const HELM := Vector2(-70, 0)
const WINCH := Vector2(160, 0)

# The beam the boiler hangs from, and the places it can go.
const BEAM_Y := -318.0
const BEAM_LEFT := -450.0
const BEAM_END := 560.0
const HANG_Y := -190.0
const BOILER_SIZE := Vector2(68, 78)
const SPOTS: Array[Vector2] = [Vector2(-410, UPPER_Y), Vector2(55, 0), Vector2(410, 0)]

const TANK := Rect2(-330, 50, 640, 84)
const BALLOON_Y := -478.0

const DARK := Color("231a26")
const WOOD := Color("7c5238")
const WOOD_HI := Color("c08a55")
const COPPER := Color("b36a43")
const HOT := Color("ffb347")
const HOTTER := Color("ffe9a0")

var flight: Flight
var lean: float = 0.0
## Where the boiler's bottom edge is, in the ship's frame.
var boiler_at: Vector2 = Vector2.ZERO
var boiler_turn: float = 0.0
## The most heat you could have left when you reach the goal, if you pressed Rise now. -1 if you can't reach it.
var spare: float = -1.0
## Which picture marks the tank: "" for none, "wreck", "next" or "fix".
var tank_mark: String = ""
var home_glow: float = 0.0
var choosing_spot: int = -1

var _t: float = 0.0
var _swing: float = 0.0
var _swing_v: float = 0.0
var _sway: float = 0.0
var _sway_v: float = 0.0
var _flow: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _helm_turn: float = 0.0
var _glow: GradientTexture2D
var _lights: Node2D
var _boiler_shape: CollisionShape2D


func _ready() -> void:
	_solid(Rect2(DECK_LEFT - 14, 0, DECK_RIGHT - DECK_LEFT + 14, DECK_THICK), 1)
	_solid(Rect2(DECK_LEFT - 14, UPPER_Y, 14, -UPPER_Y), 1)
	_solid(Rect2(DECK_LEFT, UPPER_Y, HATCH_LEFT - DECK_LEFT, UPPER_THICK), 1)
	_solid(Rect2(HATCH_LEFT, UPPER_Y, HATCH_RIGHT - HATCH_LEFT, UPPER_THICK), 2)
	_solid(Rect2(DECK_LEFT - 14, UPPER_Y - RAIL_H, 11, RAIL_H), 1)
	_solid(BENCH, 1)
	# You can walk in front of the boiler, but it stops crates.
	_boiler_shape = _solid(Rect2(Vector2.ZERO, BOILER_SIZE), 16)
	_boiler_shape.disabled = true
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([Color(1, 0.86, 0.55, 0.75), Color(1, 0.66, 0.3, 0.25), Color(1, 0.5, 0.2, 0.0)])
	_glow = GradientTexture2D.new()
	_glow.gradient = grad
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 256
	_glow.height = 256
	_lights = Node2D.new()
	_lights.z_index = 8
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = mat
	_lights.draw.connect(_draw_lights)
	add_child(_lights)


func _solid(r: Rect2, layer: int) -> CollisionShape2D:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var mat: PhysicsMaterial = PhysicsMaterial.new()
	mat.friction = 1.0
	body.physics_material_override = mat
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	body.position = r.get_center()
	body.add_child(shape)
	add_child(body)
	return shape


## Makes the boiler solid to crates at its place, or not solid if there's no place.
func set_boiler_solid(spot: int) -> void:
	_boiler_shape.set_deferred("disabled", spot < 0)
	if spot >= 0:
		(_boiler_shape.get_parent() as Node2D).position = SPOTS[spot] - Vector2(0, BOILER_SIZE.y * 0.5)


## You can't tie a crate over the top of the ladder, so the way up can't be blocked for good.
static func over_hatch(x: float, half: float, floor_y: float) -> bool:
	return floor_y < -100.0 and x + half > HATCH_LEFT - 4.0 and x - half < HATCH_RIGHT + 4.0


func _process(dt: float) -> void:
	_t += dt
	# Lamps and balloons try to hang straight, but take a moment to catch up.
	var h: float = minf(dt, 0.05) / 4.0
	for i: int in 4:
		_swing_v += ((-lean - _swing) * 30.0 - _swing_v * 1.3 - flight.lean_v * 2.0) * h
		_swing += _swing_v * h
		_sway_v += ((-lean - _sway) * 5.0 - _sway_v * 1.5) * h
		_sway += _sway_v * h
	_flow[0] += flight.flow_left * dt * 9.0
	_flow[1] += flight.flow_right * dt * 9.0
	_flow[2] += flight.flow_workshop * dt * 22.0
	_flow[3] += flight.flow_scoop * dt * 9.0
	_helm_turn = lerpf(_helm_turn, 1.0 if flight.diving else -1.0, 1.0 - exp(-12.0 * dt))
	queue_redraw()
	_lights.queue_redraw()


func swing() -> float:
	return _swing


func _lamp_end(i: int) -> Vector2:
	var a: float = _swing * (1.0 + 0.1 * float(i)) + sin(_t * 1.3 + float(i)) * 0.03
	return LAMPS[i] + Vector2(0, 30).rotated(a)


func _light(at: Vector2, r: float, color: Color) -> void:
	_lights.draw_texture_rect(_glow, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, color)


func _draw_lights() -> void:
	var dark_boost: float = 1.0 + flight.in_storm() * 0.9
	for i: int in LAMPS.size():
		var r: float = (150.0 if i == 0 else 110.0) * (1.0 + 0.8 * home_glow) * (1.0 + sin(_t * 9.0 + float(i) * 4.0) * 0.02)
		_light(_lamp_end(i), r, Color(1, 1, 1, (0.4 + 0.45 * home_glow) * dark_boost))
	var full: float = flight.tank / T.TANK_FULL
	if full > 0.02:
		var mid: Vector2 = Vector2(TANK.position.x + TANK.size.x * full * 0.5, TANK.get_center().y)
		var size: Vector2 = Vector2(TANK.size.x * full + 120.0, 250.0)
		_lights.draw_texture_rect(_glow, Rect2(mid - size * 0.5, size), false, Color(1, 0.8, 0.6, 0.35 * dark_boost))
	for s: float in [-1.0, 1.0]:
		var heat: float = (flight.left if s < 0.0 else flight.right) / T.BALLOON_FULL
		_light(_balloon_at(s) + Vector2(0, 70), 130.0, Color(1, 0.8, 0.6, heat * heat * 0.5))
	if flight.flow_workshop > 0.01:
		_light(BENCH.get_center(), 130.0, Color(1, 0.7, 0.5, 0.8 + 0.2 * sin(_t * 17.0)))
		_light(boiler_at + Vector2(0, -35), 95.0, Color(1, 0.8, 0.6, 0.5 + 0.4 * sin(_t * 23.0)))
	if flight.fixed:
		_light(boiler_at + Vector2(0, -35), 250.0, Color(1, 0.85, 0.6, home_glow * (0.85 + 0.08 * sin(_t * 5.0))))
		for i: int in 14:
			_light(_fairy_light(i), 26.0, Color(1, 0.9, 0.7, home_glow * (0.7 + 0.3 * sin(_t * 2.0 + float(i)))))


func _box(r: Rect2, col: Color, edge: float = 2.0) -> void:
	draw_rect(r.grow(edge), DARK)
	draw_rect(r, col)


func _beam(a: Vector2, b: Vector2, col: Color, w: float, edge: float = 3.0) -> void:
	draw_line(a, b, DARK, w + edge)
	draw_line(a, b, col, w)


func _planks(r: Rect2, col: Color, gap: float, line: Color) -> void:
	draw_rect(r, col)
	var x: float = r.position.x + gap
	var i: int = 0
	while x < r.end.x:
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), line, 1.5)
		if i % 3 == 0:
			draw_rect(Rect2(x - gap, r.position.y, gap, r.size.y), Color(1, 1, 1, 0.04))
		x += gap
		i += 1


func _draw() -> void:
	for s: float in [-1.0, 1.0]:
		for k: float in [0.35, 1.0]:
			var foot: Vector2 = Vector2(s * (500.0 if k > 0.5 else 130.0), BEAM_Y if k < 0.5 else (UPPER_Y if s < 0.0 else -4.0))
			_beam(_balloon_at(s) + Vector2(s * 120.0 * (k - 0.6), 90.0).rotated(_sway * 0.5), foot, Color("a88a66"), 1.4, 2.0)
	_draw_hull()
	_draw_scoop()
	_draw_tank()
	_draw_cabin()
	_draw_ladder()
	_box(Rect2(-171, UPPER_Y, 6, -UPPER_Y), WOOD)
	_draw_back_rail()
	_draw_crane()
	_draw_pipes()
	for s: float in [-1.0, 1.0]:
		_draw_balloon(s)
	_draw_spots()
	if flight.boiler != Flight.Boiler.ON_WRECK:
		_draw_hung_boiler()
	_draw_solid_wood()
	_draw_gap()
	_draw_bench()
	_draw_helm()
	_draw_winch()
	_draw_valve(VALVE_LEFT, flight.open_left)
	_draw_valve(VALVE_RIGHT, flight.open_right)
	_draw_valve(VALVE_WORKSHOP, flight.open_workshop)
	for i: int in LAMPS.size():
		var p: Vector2 = _lamp_end(i)
		draw_line(LAMPS[i], p, DARK, 2.5)
		draw_circle(p, 10.0, DARK)
		draw_circle(p, 7.5, Color("b99b62").lerp(Color("ffdf8f"), 0.4 + 0.6 * home_glow))
		draw_circle(p, 4.0, Color("fff8e0"))
		var up: Vector2 = (LAMPS[i] - p).normalized()
		draw_line(p + up * 9.0 - up.orthogonal() * 8.0, p + up * 9.0 + up.orthogonal() * 8.0, DARK, 4.0)


func _fairy_light(i: int) -> Vector2:
	var k: float = fmod(float(i), 7.0) / 6.0
	var from: float = -250.0 if i < 7 else 10.0
	return Vector2(from + k * 240.0, BEAM_Y + 14.0 + sin(k * PI) * 26.0)


# --- Balloons: they swell and glow with heat, and sag without it ---

func _balloon_at(s: float) -> Vector2:
	var heat: float = (flight.left if s < 0.0 else flight.right) / T.BALLOON_FULL
	var middle: Vector2 = Vector2(0, BALLOON_Y).rotated(_sway * 0.35)
	return middle + Vector2(s * T.BALLOON_X, (1.0 - heat) * 34.0 + sin(_t * 0.8 + s) * 4.0)


func _balloon_point(t: float, across: float, heat: float) -> Vector2:
	# t goes from the bottom (0) to the top (PI). A cold balloon is thin, with a droopy skirt.
	var r: float = 128.0
	var width: float = lerpf(0.42, 1.18, heat) * sin(t)
	width += (1.0 - heat) * 0.2 * sin(t * 2.0) * -1.0
	var y: float = cos(t) * lerpf(0.92, 1.0, heat)
	var ripple: float = (1.0 - heat) * 0.05 * sin(t * 9.0 + _t * 2.2)
	width = maxf(width + ripple * sin(t), 0.14 * sin(t))
	return Vector2(width * across, y) * r


func _draw_balloon(s: float) -> void:
	var heat: float = clampf((flight.left if s < 0.0 else flight.right) / T.BALLOON_FULL, 0.0, 1.0)
	var at: Vector2 = _balloon_at(s)
	_beam(Vector2(s * T.BALLOON_X, BEAM_Y), at + Vector2(0, 118).rotated(_sway * 0.4), COPPER, 5.0)
	draw_set_transform(at, _sway * 0.4, Vector2.ONE)
	var edge: PackedVector2Array = PackedVector2Array()
	for j: int in 25:
		edge.append(_balloon_point(PI * float(j) / 24.0, 1.0, heat))
	for j: int in range(1, 25):
		edge.append(_balloon_point(PI * float(24 - j) / 24.0, -1.0, heat))
	for k: int in 6:
		var a: float = -1.0 + float(k) / 3.0
		var b: float = a + 1.0 / 3.0
		var panel: PackedVector2Array = PackedVector2Array()
		for j: int in 17:
			panel.append(_balloon_point(PI * float(j) / 16.0, a, heat))
		for j: int in range(1, 16):
			panel.append(_balloon_point(PI * float(16 - j) / 16.0, b, heat))
		var col: Color = Color("b8553d") if k % 2 == 0 else Color("e0ad6a")
		col = col.darkened(0.34 - 0.06 * float(k)).lerp(Color("6f6a7a"), (1.0 - heat) * 0.45)
		draw_colored_polygon(panel, col)
		draw_polyline(panel, Color(0.2, 0.1, 0.16, 0.5), 1.5)
	draw_polyline(edge, DARK, 4.0)
	if heat < 0.6:
		for k: int in 3:
			var y: float = 10.0 + 24.0 * float(k)
			var w: float = 26.0 * (1.0 - heat)
			draw_arc(Vector2(0, y - 20.0), w, 0.5, PI - 0.5, 10, Color(0.15, 0.08, 0.14, 0.6), 2.5)
	draw_rect(Rect2(20 * s - 14, 30, 28, 24), Color("d9c49a"))
	for k: int in 3:
		var x: float = 20.0 * s - 10.0 + 10.0 * float(k)
		draw_line(Vector2(x, 27), Vector2(x, 33), DARK, 2.0)
		draw_line(Vector2(x, 51), Vector2(x, 57), DARK, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- The hull, the tank and the scoop ---

func _draw_hull() -> void:
	var hull: PackedVector2Array = PackedVector2Array([
		Vector2(-534, 22), Vector2(520, 22), Vector2(505, 62), Vector2(440, 138),
		Vector2(340, 172), Vector2(-390, 172), Vector2(-480, 132), Vector2(-528, 70)])
	draw_colored_polygon(hull, Color("5f4150"))
	for k: int in 3:
		var y: float = 58.0 + float(k) * 38.0
		draw_line(Vector2(-520 + k * 34, y), Vector2(500 - k * 42, y), Color("46303f"), 2.0)
	for p: Rect2 in [Rect2(-506, 62, 54, 34), Rect2(-440, 112, 44, 30), Rect2(360, 124, 34, 24)]:
		_box(p, Color("8a7468"), 1.5)
		for c: Vector2 in [p.position, Vector2(p.end.x, p.position.y), p.end, Vector2(p.position.x, p.end.y)]:
			draw_circle(c.lerp(p.get_center(), 0.2), 1.8, DARK)
	var edge: PackedVector2Array = hull.duplicate()
	edge.append(hull[0])
	draw_polyline(edge, DARK, 4.0)


func _draw_scoop() -> void:
	var pipe: PackedVector2Array = PackedVector2Array([Vector2(310, 92), Vector2(400, 92), Vector2(470, 92)])
	_draw_pipe(pipe, _flow[3], flight.flow_scoop, true, -1.0)
	var big: bool = flight.fixed and flight.spot == Flight.Spot.SCOOP
	var w: float = 52.0 if big else 34.0
	var mouth: PackedVector2Array = PackedVector2Array([
		Vector2(462, 82), Vector2(548, 92 - w), Vector2(560, 92), Vector2(548, 92 + w), Vector2(462, 102)])
	var edge: PackedVector2Array = mouth.duplicate()
	edge.append(mouth[0])
	draw_colored_polygon(mouth, Color("a5783e") if not big else Color("e0a45a"))
	draw_polyline(edge, DARK, 4.0)
	for k: int in 3:
		var y: float = 92.0 - w * 0.6 + w * 0.6 * float(k)
		draw_line(Vector2(540, y), Vector2(500, lerpf(92.0, y, 0.5)), DARK, 2.0)
	# Hot cloud going in. The more it catches, the more you see.
	var puffs: int = int(clampf(flight.flow_scoop * 1.6, 0.0, 12.0)) + (1 if flight.flow_scoop > 0.05 else 0)
	for k: int in puffs:
		var q: float = fmod(_t * 1.4 + float(k) * 0.37, 1.0)
		var from: Vector2 = Vector2(700, 92 + sin(float(k) * 2.4) * 110.0)
		var p: Vector2 = from.lerp(Vector2(540, 92 + sin(float(k) * 2.4) * w * 0.6), q)
		draw_circle(p, 4.0 + 5.0 * (1.0 - q), Color(HOT.lerp(HOTTER, q), 0.25 + 0.6 * q))


func _draw_tank() -> void:
	var full: float = clampf(flight.tank / T.TANK_FULL, 0.0, 1.0)
	_box(TANK.grow(5.0), Color("8c97a6"), 3.0)
	draw_rect(TANK, Color("241b2b"))
	var level: float = TANK.size.x * full
	if level > 1.0:
		draw_rect(Rect2(TANK.position, Vector2(level, TANK.size.y)), Color("d9622f"))
		for k: int in int(level / 26.0) + 1:
			var x: float = fmod(float(k) * 26.0 + _t * 14.0, maxf(1.0, level))
			var y: float = TANK.get_center().y + sin(_t * 1.7 + float(k) * 1.9) * 28.0
			var r: float = 9.0 + 5.0 * sin(_t * 2.1 + float(k))
			draw_circle(TANK.position + Vector2(clampf(x, r, maxf(r, level - r)), y - TANK.position.y), r, Color(HOT, 0.55))
		draw_rect(Rect2(TANK.position + Vector2(level - 4.0, 0), Vector2(4, TANK.size.y)), HOTTER)
	# The flag shows how much of this heat is already spoken for. Anything past it is yours to spend.
	if tank_mark != "":
		var used: float = flight.tank - spare if spare >= 0.0 else -1.0
		if tank_mark == "fix":
			used = flight.repair_left()
		if used >= 0.0:
			var x: float = TANK.position.x + TANK.size.x * clampf(used / T.TANK_FULL, 0.0, 1.0)
			draw_line(Vector2(x, TANK.position.y - 4.0), Vector2(x, TANK.end.y + 6.0), DARK, 6.0)
			draw_line(Vector2(x, TANK.position.y - 4.0), Vector2(x, TANK.end.y + 6.0), Color("fff4dc"), 3.0)
			draw_circle(Vector2(x, TANK.end.y + 16.0), 16.0, DARK)
			draw_circle(Vector2(x, TANK.end.y + 16.0), 13.5, Color("fff4dc"))
			draw_mark(self, tank_mark, Vector2(x, TANK.end.y + 16.0), 9.0, DARK)
			if level > x - TANK.position.x + 4.0:
				var extra: Rect2 = Rect2(x + 2.0, TANK.position.y, TANK.position.x + level - x - 2.0, TANK.size.y)
				draw_rect(extra, Color(HOTTER, 0.4 + 0.12 * sin(_t * 4.0)))
	for k: int in 5:
		var x: float = TANK.position.x + TANK.size.x * float(k) / 4.0
		draw_line(Vector2(x, TANK.position.y - 4.0), Vector2(x, TANK.end.y + 4.0), Color("5b6472"), 5.0)
	draw_rect(Rect2(TANK.position + Vector2(8, 8), Vector2(TANK.size.x - 16, 7)), Color(1, 1, 1, 0.16))


## Small pictures used on the tank and the height chart.
static func draw_mark(ci: CanvasItem, mark: String, p: Vector2, s: float, col: Color) -> void:
	match mark:
		"wreck", "next":
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-1.0, 0.1) * s, p + Vector2(1.0, -0.15) * s, p + Vector2(0.6, 0.8) * s, p + Vector2(-0.5, 0.8) * s]), col)
			ci.draw_line(p + Vector2(0.1, 0.0) * s, p + Vector2(-0.15, -1.0) * s, col, 0.22 * s)
			if mark == "next":
				ci.draw_colored_polygon(PackedVector2Array([
					p + Vector2(-0.15, -1.0) * s, p + Vector2(0.75, -0.65) * s, p + Vector2(-0.05, -0.35) * s]), col)
		"fix":
			ci.draw_line(p + Vector2(-0.7, 0.7) * s, p + Vector2(0.35, -0.35) * s, col, 0.42 * s)
			ci.draw_arc(p + Vector2(0.45, -0.45) * s, 0.42 * s, -0.2, PI + 1.2, 12, col, 0.32 * s)
		"storm":
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(0.3, -1.0) * s, p + Vector2(-0.55, 0.2) * s, p + Vector2(-0.02, 0.2) * s]), col)
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(0.55, -0.2) * s, p + Vector2(-0.3, 1.0) * s, p + Vector2(0.0, -0.2) * s]), col)
		"cloud":
			for c: Vector3 in [Vector3(-0.55, 0.2, 0.42), Vector3(0.0, -0.1, 0.58), Vector3(0.55, 0.2, 0.42)]:
				ci.draw_circle(p + Vector2(c.x, c.y) * s, c.z * s, col)
		"ship":
			ci.draw_circle(p + Vector2(0, -0.4) * s, 0.62 * s, col)
			for x: float in [-0.45, 0.45]:
				ci.draw_line(p + Vector2(x, -0.1) * s, p + Vector2(x * 0.8, 0.65) * s, col, 0.14 * s)
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-0.7, 0.6) * s, p + Vector2(0.7, 0.6) * s, p + Vector2(0.45, 1.05) * s, p + Vector2(-0.45, 1.05) * s]), col)


# --- Pipes ---

func _draw_pipe(pts: PackedVector2Array, phase: float, flow: float, open: bool, way: float = 1.0) -> void:
	draw_polyline(pts, DARK, 12.0)
	draw_polyline(pts, COPPER if open else Color("5d5560"), 8.0)
	if absf(flow) < 0.02:
		return
	# Bright beads show which way heat is going.
	var total: float = 0.0
	for i: int in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var strength: float = clampf(0.45 + absf(flow) * 0.2, 0.0, 1.0)
	var d: float = fposmod(phase * 9.0 * way, 30.0)
	while d < total:
		var walk: float = d
		for i: int in pts.size() - 1:
			var part: float = pts[i].distance_to(pts[i + 1])
			if walk <= part:
				draw_circle(pts[i].lerp(pts[i + 1], walk / part), 4.4, Color(HOTTER, strength))
				break
			walk -= part
		d += 30.0


func _draw_pipes() -> void:
	draw_line(Vector2(0, 46), Vector2(0, 34), DARK, 14.0)
	draw_line(Vector2(0, 46), Vector2(0, 34), COPPER, 9.0)
	_draw_pipe(PackedVector2Array([Vector2(0, 34), Vector2(-262, 34), Vector2(-262, BEAM_Y)]), _flow[0], flight.flow_left, flight.open_left)
	_draw_pipe(PackedVector2Array([Vector2(0, 34), Vector2(262, 34), Vector2(262, BEAM_Y)]), _flow[1], flight.flow_right, flight.open_right)
	_draw_pipe(PackedVector2Array([Vector2(-262, 34), Vector2(-394, 34), Vector2(-394, -34), Vector2(-446, -34)]), _flow[2], flight.flow_workshop, flight.open_workshop)
	if flight.boiler == Flight.Boiler.PLACED:
		var to: Vector2 = SPOTS[flight.spot]
		var run: PackedVector2Array = PackedVector2Array([Vector2(-470, -60), Vector2(-470, -190), Vector2(to.x - 30.0, -190)])
		if flight.spot != Flight.Spot.ROOF:
			run = PackedVector2Array([Vector2(-446, -12), Vector2(-410, -12), Vector2(-410, 12), Vector2(to.x, 12), Vector2(to.x, -8)])
		_draw_pipe(run, _flow[2], flight.flow_workshop, flight.open_workshop or flight.fixed)


func _draw_valve(at: Vector2, open: bool) -> void:
	# Open: the handle follows the pipe. Shut: it crosses the pipe, with a cross above it.
	var p: Vector2 = at + Vector2(0, -42)
	_beam(at, p, Color("8d97a3"), 5.0)
	draw_circle(p, 15.0, DARK)
	draw_circle(p, 12.0, Color("d4453c") if not open else Color("7fb069"))
	var d: Vector2 = Vector2(0, 21) if open else Vector2(21, 0)
	_beam(p - d, p + d, Color("f3ead2"), 6.0, 4.0)
	if not open:
		for k: float in [-1.0, 1.0]:
			draw_line(p + Vector2(-6, -28 - 6 * k), p + Vector2(6, -28 + 6 * k), DARK, 6.0)
			draw_line(p + Vector2(-6, -28 - 6 * k), p + Vector2(6, -28 + 6 * k), Color("fff4dc"), 3.0)


# --- Rooms ---

func _draw_cabin() -> void:
	var wall: Color = Color("3f3746").lerp(Color("6a4238"), home_glow)
	_planks(Rect2(DECK_LEFT, UPPER_Y + UPPER_THICK, 354, -UPPER_Y - UPPER_THICK), wall, 26.0, wall.darkened(0.3))
	_box(Rect2(-318, -122, 40, 46), Color("7fb0cf").lerp(Color("ffd98a"), home_glow * 0.6), 4.0)
	draw_line(Vector2(-298, -122), Vector2(-298, -76), DARK, 3.0)
	for s: float in [-1.0, 1.0]:
		var x: float = -298.0 + s * 24.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 8, -130), Vector2(x + 8, -130), Vector2(x + 8 + s * 4, -74), Vector2(x - 5 + s * 4, -74)]), Color("8f5a4f").lerp(Color("d4453c"), home_glow))
	# A hanging pointer: another way to see the lean, and it works in the steady view too.
	var p: Vector2 = Vector2(-344, -100)
	draw_circle(p, 17.0, DARK)
	draw_circle(p, 14.5, Color("e8dcc0"))
	for k: int in range(-2, 3):
		var d: Vector2 = Vector2.DOWN.rotated(deg_to_rad(float(k) * 12.0))
		draw_line(p + d * 10.0, p + d * 13.0, DARK, 2.5 if k == 0 else 1.0)
	draw_line(p, p + Vector2(0, 11).rotated(_swing), Color("c0392f"), 3.0)
	# A hammock.
	var a: Vector2 = Vector2(-515, -128)
	var b: Vector2 = Vector2(-405, -134)
	var mid: Vector2 = (a + b) * 0.5 + Vector2(0, 34).rotated(_swing * 0.8)
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in 15:
		pts.append(a.bezier_interpolate(a.lerp(mid, 0.9), b.lerp(mid, 0.9), b, float(k) / 14.0))
	draw_polyline(pts, DARK, 12.0)
	draw_polyline(pts, Color("cfa46a"), 8.0)
	draw_polyline(pts.slice(2, 13), Color("b5543c"), 3.0)


func _draw_ladder() -> void:
	for x: float in [LADDER_X - 13.0, LADDER_X + 13.0]:
		_beam(Vector2(x, 0), Vector2(x, UPPER_Y - 34), WOOD_HI, 4.0)
	var y: float = -12.0
	while y > UPPER_Y - 30.0:
		_beam(Vector2(LADDER_X - 13, y), Vector2(LADDER_X + 13, y), WOOD_HI.lightened(0.15), 3.0)
		y -= 18.0


func _draw_back_rail() -> void:
	# This runs along the back of the open deck, behind everything, so nothing hits it.
	var x: float = -140.0
	while x < 480.0:
		draw_line(Vector2(x, 0), Vector2(x, -44), Color("4b3542"), 4.0)
		x += 52.0
	draw_line(Vector2(-165, -44), Vector2(470, -44), Color("5d4350"), 5.0)
	draw_line(Vector2(-165, -24), Vector2(440, -24), Color("4b3542"), 3.0)
	for i: int in [1, 2]:
		var post: float = LAMPS[i].x - 16.0
		_beam(Vector2(post, 0), Vector2(post, LAMPS[i].y - 8.0), WOOD_HI.darkened(0.3), 5.0)
		draw_line(Vector2(post, LAMPS[i].y - 3.0), LAMPS[i] + Vector2(2, -3), DARK, 5.0)


func _draw_crane() -> void:
	for x: float in [-230.0, 130.0, 300.0]:
		_beam(Vector2(x, UPPER_Y if x < 0.0 else 0.0), Vector2(x, BEAM_Y), WOOD.darkened(0.1), 7.0)
	_beam(Vector2(300, -230), Vector2(470, BEAM_Y), WOOD.darkened(0.1), 6.0)
	_beam(Vector2(BEAM_LEFT, BEAM_Y), Vector2(BEAM_END + 25.0, BEAM_Y), Color("8c97a6"), 9.0)
	for i: int in 2:
		var pts: PackedVector2Array = PackedVector2Array()
		for k: int in 7:
			pts.append(_fairy_light(i * 7 + k))
		draw_polyline(pts, DARK, 1.5)
	for i: int in 14:
		draw_circle(_fairy_light(i), 4.0, Color("6b6470").lerp(Color("ffe28f"), home_glow))


func _draw_solid_wood() -> void:
	var wall: Rect2 = Rect2(DECK_LEFT - 14, UPPER_Y, 14, -UPPER_Y + DECK_THICK)
	_box(wall, WOOD)
	for k: int in 5:
		var y: float = UPPER_Y + 34.0 * float(k + 1)
		draw_line(Vector2(wall.position.x, y), Vector2(wall.end.x, y), DARK, 1.5)
	var upper: Rect2 = Rect2(DECK_LEFT - 14, UPPER_Y, HATCH_LEFT - DECK_LEFT + 14, UPPER_THICK)
	var deck: Rect2 = Rect2(DECK_LEFT - 14, 0, DECK_RIGHT - DECK_LEFT + 14, DECK_THICK)
	for r: Rect2 in [upper, deck]:
		draw_rect(r.grow(2.0), DARK)
		_planks(r, WOOD, 41.0, DARK)
		draw_line(r.position + Vector2(0, 1.5), Vector2(r.end.x, r.position.y + 1.5), WOOD_HI, 3.0)
	# The grating at the top of the ladder.
	draw_rect(Rect2(HATCH_LEFT, UPPER_Y, HATCH_RIGHT - HATCH_LEFT, UPPER_THICK).grow(2.0), DARK)
	for k: int in 7:
		draw_rect(Rect2(HATCH_LEFT + 2.0 + 10.0 * float(k), UPPER_Y, 6.0, UPPER_THICK), WOOD_HI)
	# The railing on the cabin roof. It's solid.
	var x: float = DECK_LEFT - 14.0
	_box(Rect2(x, UPPER_Y - RAIL_H, 11, RAIL_H), WOOD_HI)
	_box(Rect2(x - 2, UPPER_Y - RAIL_H - 4, 15, 5), WOOD_HI.lightened(0.2))


func _draw_gap() -> void:
	# A snapped rail and a rag in the wind.
	_beam(Vector2(470, -44), Vector2(495, -29), WOOD_HI, 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(492, -34), Vector2(504, -30), Vector2(495, -21)]), WOOD_HI.lightened(0.3))
	_beam(Vector2(490, 0), Vector2(490, -30), WOOD_HI.darkened(0.2), 5.0)
	# The stripes mark the edge by their shape as well as their colour.
	for k: int in 5:
		var sx: float = DECK_RIGHT - 80.0 + float(k) * 16.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx, 19), Vector2(sx + 8, 19), Vector2(sx + 14, 6), Vector2(sx + 6, 6)]), Color("f3d35a"))
	var rag: PackedVector2Array = PackedVector2Array()
	for k: int in 6:
		var q: float = float(k) / 5.0
		rag.append(Vector2(490 - 34.0 * q, -34 + sin(_t * 8.0 - q * 5.0) * 6.0 * q))
	draw_polyline(rag, DARK, 10.0)
	draw_polyline(rag, Color("e2573f"), 7.0)


func _draw_bench() -> void:
	# The workshop: a stove, tools, and the hen, who likes the warm spot on top.
	var working: bool = flight.flow_workshop > 0.01
	_box(BENCH, Color("56707a"))
	draw_rect(Rect2(BENCH.position, Vector2(BENCH.size.x, 10)), Color("7f9ba3"))
	var fire: Vector2 = BENCH.position + Vector2(26, 35)
	draw_circle(fire, 17.0, DARK)
	draw_circle(fire, 13.0, Color("ffb347") if working else Color("5b3a3a"))
	for k: int in 3:
		draw_line(fire + Vector2(-8 + k * 8, -11), fire + Vector2(-8 + k * 8, 11), DARK, 2.5)
	draw_mark(self, "fix", BENCH.position + Vector2(57, 34), 13.0, Color("e8dcc0"))
	if working:
		for k: int in 5:
			var q: float = fmod(_t * 2.6 + float(k) * 0.2, 1.0)
			draw_circle(fire + Vector2(sin(float(k) * 7.0) * 26.0 * q, -14.0 - 34.0 * q), 2.6 * (1.0 - q) + 0.8, HOTTER)
	var scared: bool = flight.in_storm() > 0.12 or absf(lean) > 0.2
	var bob: float = sin(_t * (17.0 if scared else 2.0)) * (1.6 if scared else 0.7)
	var nest: Vector2 = BENCH.position + Vector2(52, -4)
	draw_line(nest + Vector2(-17, 0), nest + Vector2(17, 0), DARK, 9.0)
	draw_line(nest + Vector2(-16, 0), nest + Vector2(16, 0), Color("d9b25f"), 6.0)
	Crate.draw_hen_head(self, nest + Vector2(0, -13 + bob), 0.8, scared)


func _draw_helm() -> void:
	# Up for Rise, down for Dive.
	_box(Rect2(HELM.x - 17, -40, 34, 40), WOOD)
	draw_colored_polygon(PackedVector2Array([HELM + Vector2(0, -35), HELM + Vector2(9, -24), HELM + Vector2(-9, -24)]), Color("9fd3ef") if not flight.diving else Color("5d5560"))
	draw_colored_polygon(PackedVector2Array([HELM + Vector2(0, -5), HELM + Vector2(9, -16), HELM + Vector2(-9, -16)]), HOT if flight.diving else Color("5d5560"))
	var base: Vector2 = HELM + Vector2(17, -22)
	var top: Vector2 = base + Vector2(30, 0).rotated(_helm_turn * 0.85)
	_beam(base, top, Color("c9d1d6"), 5.0, 4.0)
	draw_circle(top, 9.5, DARK)
	draw_circle(top, 7.0, Color("d4453c"))


func _draw_winch() -> void:
	var turn: float = boiler_at.x / 22.0 + boiler_at.y / 22.0
	_box(Rect2(WINCH.x - 20, -16, 40, 16), Color("8d97a3"))
	var c: Vector2 = WINCH + Vector2(0, -30)
	draw_circle(c, 20.0, DARK)
	draw_circle(c, 16.5, Color("c9a25a"))
	draw_circle(c, 7.0, DARK)
	var arm: Vector2 = Vector2(22, 0).rotated(turn)
	_beam(c, c + arm, Color("c9d1d6"), 4.0)
	draw_circle(c + arm, 5.5, Color("d4453c"))


# --- The boiler ---

func _draw_spots() -> void:
	if flight.boiler == Flight.Boiler.ON_WRECK or flight.boiler == Flight.Boiler.PLACED:
		return
	for i: int in SPOTS.size():
		var r: Rect2 = Rect2(SPOTS[i] - Vector2(BOILER_SIZE.x * 0.5, BOILER_SIZE.y), BOILER_SIZE)
		var a: float = 0.9 if i == choosing_spot else 0.45 + 0.1 * sin(_t * 4.0)
		draw_rect(r, Color(1, 0.96, 0.8, a * 0.25))
		draw_dashed_line(r.position, Vector2(r.end.x, r.position.y), Color(1, 0.96, 0.8, a), 3.0, 8.0)
		draw_dashed_line(r.position, Vector2(r.position.x, r.end.y), Color(1, 0.96, 0.8, a), 3.0, 8.0)
		draw_dashed_line(r.end, Vector2(r.end.x, r.position.y), Color(1, 0.96, 0.8, a), 3.0, 8.0)


func _draw_hung_boiler() -> void:
	var placed: bool = flight.boiler == Flight.Boiler.PLACED and boiler_at.distance_to(SPOTS[flight.spot]) < 1.0
	if not placed:
		var hook: Vector2 = Vector2(clampf(boiler_at.x, BEAM_LEFT, BEAM_END), BEAM_Y)
		var lug: Vector2 = boiler_at + Vector2(0, -BOILER_SIZE.y).rotated(boiler_turn)
		_beam(hook, lug, Color("f0d9a0"), 3.0)
		_box(Rect2(hook.x - 15, BEAM_Y - 10, 30, 20), Color("c9a25a"))
	draw_boiler(self, boiler_at, boiler_turn, flight.fixed, flight.repair / flight.repair_cost(), _t)


static func draw_boiler(ci: CanvasItem, at: Vector2, turn: float, is_fixed: bool, mended: float, t: float) -> void:
	ci.draw_set_transform(at, turn, Vector2.ONE)
	var h: Vector2 = BOILER_SIZE
	var shell: Color = Color("7a6a68").lerp(Color("d58a50"), 1.0 if is_fixed else clampf(mended, 0.0, 1.0) * 0.7)
	for x: float in [-24.0, 18.0]:
		ci.draw_rect(Rect2(x, -8, 7, 8), DARK)
	ci.draw_rect(Rect2(-h.x * 0.5 - 3, -h.y + 5, h.x + 6, h.y - 10), DARK)
	ci.draw_circle(Vector2(0, -h.y + 14), 27.0, DARK)
	ci.draw_circle(Vector2(0, -h.y + 14), 24.0, shell.lightened(0.08))
	ci.draw_rect(Rect2(-h.x * 0.5, -h.y + 14, h.x, h.y - 22), shell)
	ci.draw_rect(Rect2(-h.x * 0.5 + 5, -h.y + 16, 8, h.y - 28), shell.lightened(0.25))
	for y: float in [-h.y + 20.0, -15.0]:
		ci.draw_line(Vector2(-h.x * 0.5, y), Vector2(h.x * 0.5, y), DARK, 3.0)
		for k: int in 5:
			ci.draw_circle(Vector2(-26 + 13 * k, y + 5), 1.7, DARK)
	ci.draw_circle(Vector2(2, -34), 16.0, DARK)
	if is_fixed:
		ci.draw_circle(Vector2(2, -34), 13.0, HOT)
		ci.draw_circle(Vector2(2, -32 + sin(t * 11.0)), 8.0, HOTTER)
	else:
		ci.draw_circle(Vector2(2, -34), 13.0, Color("2d2231"))
		# Cracks close as it's mended.
		if mended < 0.95:
			var crack: PackedVector2Array = PackedVector2Array([
				Vector2(30, -62), Vector2(20, -54), Vector2(24, -46), Vector2(17, -38), Vector2(22, -28), Vector2(14, -20)])
			ci.draw_polyline(crack.slice(0, 2 + int((1.0 - mended) * 4.0)), DARK, 4.0)
	for k: int in 3:
		ci.draw_line(Vector2(-6 + 8 * k, -46), Vector2(-6 + 8 * k, -22), DARK, 2.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
