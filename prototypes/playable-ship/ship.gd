extends Node2D
## The ship. The solid parts and the picture use the same measurements, so you stand on what you see.

const T := preload("res://tuning.gd")

const DECK_LEFT := -520.0
const DECK_RIGHT := 520.0
const DECK_THICK := 24.0
const UPPER_Y := -170.0
const UPPER_THICK := 14.0
const HATCH_LEFT := -236.0
const HATCH_RIGHT := -166.0
const LADDER_X := -201.0
const RAIL_H := 46.0
const MACHINE := Rect2(-520, -60, 74, 60)
const LEVER := Vector2(-408, 0)
const BALL_Y := 104.0
const DECK_AREA := Rect2(-536, -900, 1070, 930)
const LAMPS: Array[Vector2] = [Vector2(-330, -156), Vector2(62, -104), Vector2(392, -104)]

const DARK := Color("231a26")
const WOOD := Color("7c5238")
const WOOD_HI := Color("c08a55")

var ballast_x: float = 0.0
var lever_angle: float = 0.0
var lean: float = 0.0
var lean_v: float = 0.0
var gap_alarm: float = 0.0

var _t: float = 0.0
var _swing: float = 0.0
var _swing_v: float = 0.0
var _sway: float = 0.0
var _sway_v: float = 0.0
var _jolt: float = 0.0
var _glow: GradientTexture2D
var _lights: Node2D


func _ready() -> void:
	_solid(Rect2(DECK_LEFT - 14, 0, DECK_RIGHT - DECK_LEFT + 14, DECK_THICK), 1)
	_solid(Rect2(DECK_LEFT - 14, UPPER_Y, 14, -UPPER_Y), 1)
	_solid(Rect2(DECK_LEFT, UPPER_Y, HATCH_LEFT - DECK_LEFT, UPPER_THICK), 1)
	_solid(Rect2(HATCH_LEFT, UPPER_Y, HATCH_RIGHT - HATCH_LEFT, UPPER_THICK), 2)
	_solid(Rect2(DECK_LEFT - 14, UPPER_Y - RAIL_H, 11, RAIL_H), 1)
	_solid(MACHINE, 1)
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


func _solid(r: Rect2, layer: int) -> void:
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


## You can't tie a crate over the top of the ladder, so the way up can't be blocked for good.
static func over_hatch(x: float, half: float, floor_y: float) -> bool:
	return floor_y < -100.0 and x + half > HATCH_LEFT - 4.0 and x - half < HATCH_RIGHT + 4.0


func jolt(amount: float) -> void:
	_jolt = maxf(_jolt, amount)
	_swing_v += amount * 3.0 * signf(ballast_x + 0.01)


func _process(dt: float) -> void:
	_t += dt
	_jolt = maxf(0.0, _jolt - dt * 2.5)
	# Lamps and balloons try to hang straight, but take a moment to catch up.
	var h: float = minf(dt, 0.05) / 4.0
	for i: int in 4:
		_swing_v += ((-lean - _swing) * 30.0 - _swing_v * 1.3 - lean_v * 2.0) * h
		_swing += _swing_v * h
		_sway_v += ((-lean - _sway) * 5.0 - _sway_v * 1.5) * h
		_sway += _sway_v * h
	queue_redraw()
	_lights.queue_redraw()


func _lamp_end(i: int) -> Vector2:
	var a: float = _swing * (1.0 + 0.1 * float(i)) + sin(_t * 1.3 + float(i)) * 0.03
	return LAMPS[i] + Vector2(0, 30).rotated(a)


func _draw_lights() -> void:
	for i: int in LAMPS.size():
		var r: float = (190.0 if i == 0 else 135.0) * (1.0 + sin(_t * 9.0 + float(i) * 4.0) * 0.015)
		var at: Rect2 = Rect2(_lamp_end(i) - Vector2(r, r), Vector2(r, r) * 2.0)
		_lights.draw_texture_rect(_glow, at, false, Color(1, 1, 1, 0.6))
	var fire: Rect2 = Rect2(MACHINE.get_center() - Vector2(76, 60), Vector2(130, 130))
	_lights.draw_texture_rect(_glow, fire, false, Color(1, 0.7, 0.5, 0.5 + 0.15 * sin(_t * 6.0)))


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
		for k: float in [0.25, 1.0]:
			var top: Vector2 = _balloon_at(s) + Vector2(s * 150.0 * (k - 0.6), 150.0).rotated(_sway * 0.5)
			var foot: Vector2 = Vector2(125.0 if k < 1.0 else 470.0, -4.0)
			if s < 0.0:
				foot = Vector2(-252.0 if k < 1.0 else -500.0, UPPER_Y)
			_beam(top, foot, Color("a88a66"), 1.4, 2.0)
		_draw_balloon(s)
	_draw_hull()
	_draw_cabin()
	_draw_ladder()
	_box(Rect2(-171, UPPER_Y, 6, -UPPER_Y), WOOD)
	_draw_back_rail()
	_draw_solid_wood()
	_draw_good_rail()
	_draw_gap()
	_draw_machine()
	_draw_lever()
	for i: int in LAMPS.size():
		var p: Vector2 = _lamp_end(i)
		draw_line(LAMPS[i], p, DARK, 2.5)
		draw_circle(p, 10.0, DARK)
		draw_circle(p, 7.5, Color("ffdf8f"))
		draw_circle(p, 4.0, Color("fff8e0"))
		var up: Vector2 = (LAMPS[i] - p).normalized()
		draw_line(p + up * 9.0 - up.orthogonal() * 8.0, p + up * 9.0 + up.orthogonal() * 8.0, DARK, 4.0)


func _balloon_at(s: float) -> Vector2:
	var middle: Vector2 = Vector2(0, -500).rotated(_sway * 0.55)
	return middle + Vector2(s * 262.0, sin(_t * 0.8 + s) * 5.0).rotated(_sway * 0.4)


func _draw_balloon(s: float) -> void:
	var breathe: float = 1.0 + sin(_t * 1.1 + s * 2.0) * 0.012
	var r: float = 183.0
	var fit: Transform2D = Transform2D(_sway * 0.6, Vector2(1.3 * breathe, 1.0 / breathe), 0.0, _balloon_at(s))
	draw_set_transform_matrix(fit)
	draw_circle(Vector2.ZERO, r + 4.0, DARK)
	draw_circle(Vector2.ZERO, r, Color("8f3f3a"))
	# Panels, brighter towards the sun.
	for k: int in 6:
		var a: float = -1.0 + float(k) / 3.0
		var b: float = a + 1.0 / 3.0
		var panel: PackedVector2Array = PackedVector2Array()
		for j: int in 17:
			var t: float = lerpf(0.0, PI, float(j) / 16.0)
			panel.append(Vector2(sin(t) * a, cos(t)) * r)
		for j: int in range(1, 16):
			var t: float = lerpf(PI, 0.0, float(j) / 16.0)
			panel.append(Vector2(sin(t) * b, cos(t)) * r)
		var col: Color = Color("b8553d") if k % 2 == 0 else Color("e0ad6a")
		draw_colored_polygon(panel, col.darkened(0.32 - 0.06 * float(k)))
		draw_polyline(panel, Color(0.2, 0.1, 0.16, 0.5), 1.5)
	draw_rect(Rect2(34 * s - 22, 92, 44, 36), Color("d9c49a"))
	for k: int in 4:
		var x: float = 34.0 * s - 20.0 + 13.0 * float(k)
		draw_line(Vector2(x, 88), Vector2(x, 96), DARK, 2.0)
		draw_line(Vector2(x, 124), Vector2(x, 132), DARK, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_hull() -> void:
	var hull: PackedVector2Array = PackedVector2Array([
		Vector2(-534, 22), Vector2(520, 22), Vector2(505, 62), Vector2(440, 138),
		Vector2(340, 172), Vector2(-390, 172), Vector2(-480, 132), Vector2(-528, 70)])
	draw_colored_polygon(hull, Color("5f4150"))
	for k: int in 3:
		var y: float = 58.0 + float(k) * 38.0
		draw_line(Vector2(-520 + k * 34, y), Vector2(500 - k * 42, y), Color("46303f"), 2.0)
	for p: Rect2 in [Rect2(438, 40, 48, 38), Rect2(-506, 62, 54, 34), Rect2(420, 92, 34, 28)]:
		_box(p, Color("8a7468"), 1.5)
		for c: Vector2 in [p.position, Vector2(p.end.x, p.position.y), p.end, Vector2(p.position.x, p.end.y)]:
			draw_circle(c.lerp(p.get_center(), 0.2), 1.8, DARK)
	var edge: PackedVector2Array = hull.duplicate()
	edge.append(hull[0])
	draw_polyline(edge, DARK, 4.0)
	# The cutaway where the big weight rolls.
	var w: Rect2 = Rect2(-T.BALLAST_REACH - 60.0, 40, T.BALLAST_REACH * 2.0 + 120.0, 112)
	_box(w, Color("2d2231"), 4.0)
	var x: float = w.position.x + 58.0
	while x < w.end.x:
		draw_line(Vector2(x, w.position.y), Vector2(x, w.end.y), Color("3f3044"), 8.0)
		x += 78.0
	draw_rect(Rect2(w.position.x, BALL_Y + 38.0, w.size.x, 10.0), Color("8c97a6"))
	draw_line(Vector2(w.position.x, BALL_Y + 38.0), Vector2(w.end.x, BALL_Y + 38.0), Color("d6dde4"), 2.0)
	for s: float in [-1.0, 1.0]:
		var bx: float = s * (T.BALLAST_REACH + 48.0)
		_box(Rect2(bx - 10, BALL_Y - 34, 20, 72), Color("a5783e"))
		for k: int in 3:
			draw_line(Vector2(bx - 9, BALL_Y - 26 + 24 * k), Vector2(bx + 9, BALL_Y - 14 + 24 * k), DARK, 4.0)
	# Where the weight sits when the ship is level.
	draw_colored_polygon(PackedVector2Array([Vector2(-9, 152), Vector2(9, 152), Vector2(0, 141)]), Color("f0d9a0"))
	var b: Vector2 = Vector2(ballast_x, BALL_Y + sin(_t * 80.0) * _jolt * 2.0)
	var turn: float = ballast_x / 36.0
	draw_circle(b, 38.0, DARK)
	draw_circle(b, 35.0, Color("6d7889"))
	draw_circle(b + Vector2(-8, -9), 20.0, Color("8592a3"))
	draw_arc(b, 25.0, 0.0, TAU, 40, Color("4d5666"), 3.0)
	for k: int in 6:
		draw_circle(b + Vector2(25, 0).rotated(turn + TAU * float(k) / 6.0), 4.0, DARK)
	for k: int in 2:
		var arm: Vector2 = Vector2(11, 0).rotated(turn + PI * 0.5 * float(k))
		draw_line(b - arm, b + arm, DARK, 5.0)


func _draw_cabin() -> void:
	_planks(Rect2(DECK_LEFT, UPPER_Y + UPPER_THICK, 354, -UPPER_Y - UPPER_THICK), Color("4d3640"), 26.0, Color("38262f"))
	_box(Rect2(-300, -122, 60, 46), Color("7fb0cf"), 4.0)
	draw_circle(Vector2(-262, -91), 12.0, Color("d8e6ee"))
	draw_circle(Vector2(-250, -86), 8.0, Color("d8e6ee"))
	draw_line(Vector2(-270, -122), Vector2(-270, -76), DARK, 3.0)
	# A hanging pointer: another way to see the lean, and it works in the steady view too.
	var p: Vector2 = Vector2(-364, -108)
	draw_circle(p, 25.0, DARK)
	draw_circle(p, 22.0, Color("e8dcc0"))
	for k: int in range(-2, 3):
		var d: Vector2 = Vector2.DOWN.rotated(deg_to_rad(float(k) * 12.0))
		draw_line(p + d * 15.0, p + d * 20.0, DARK, 3.0 if k == 0 else 1.5)
	draw_line(p, p + Vector2(0, 17).rotated(_swing), Color("c0392f"), 3.5)
	draw_circle(p, 4.0, DARK)
	# A hammock.
	var a: Vector2 = Vector2(-515, -118)
	var b: Vector2 = Vector2(-405, -126)
	var mid: Vector2 = (a + b) * 0.5 + Vector2(0, 44).rotated(_swing * 0.8)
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


func _draw_good_rail() -> void:
	var x: float = DECK_LEFT - 14.0
	_box(Rect2(x, UPPER_Y - RAIL_H, 11, RAIL_H), WOOD_HI)
	_box(Rect2(x - 2, UPPER_Y - RAIL_H - 4, 15, 5), WOOD_HI.lightened(0.2))


func _draw_gap() -> void:
	# A snapped rail, a hanging board and a rag in the wind.
	_beam(Vector2(470, -44), Vector2(495, -29), WOOD_HI, 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(492, -34), Vector2(504, -30), Vector2(495, -21)]), WOOD_HI.lightened(0.3))
	_beam(Vector2(470, 0), Vector2(470, -46), WOOD_HI.darkened(0.2), 5.0)
	var hinge: Vector2 = Vector2(DECK_RIGHT + 2, 12)
	_beam(hinge, hinge + Vector2(0, 46).rotated(_swing * 1.2 + 0.1), WOOD_HI, 5.0)
	# The stripes mark the edge by their shape as well as their colour.
	for k: int in 5:
		var sx: float = DECK_RIGHT - 80.0 + float(k) * 16.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx, 19), Vector2(sx + 8, 19), Vector2(sx + 14, 6), Vector2(sx + 6, 6)]), Color("f3d35a"))
	var rag: PackedVector2Array = PackedVector2Array()
	for k: int in 6:
		var q: float = float(k) / 5.0
		rag.append(Vector2(470 - 34.0 * q, -50 + sin(_t * 8.0 - q * 5.0) * 6.0 * q))
	draw_polyline(rag, DARK, 11.0)
	draw_polyline(rag, Color("e2573f"), 8.0)
	if gap_alarm > 0.0:
		var glow: Color = Color(1, 0.95, 0.75, gap_alarm * (0.6 + 0.4 * sin(_t * 14.0)))
		for k: int in 3:
			var ax: float = DECK_RIGHT + 14.0 + float(k) * 15.0 + 4.0 * sin(_t * 14.0)
			draw_polyline(PackedVector2Array([Vector2(ax, -40), Vector2(ax + 11, -28), Vector2(ax, -16)]), glow, 5.0)


func _draw_machine() -> void:
	var m: Rect2 = MACHINE
	_box(m, Color("56707a"))
	draw_rect(Rect2(m.position, Vector2(m.size.x, 10)), Color("7f9ba3"))
	draw_circle(m.position + Vector2(24, 35), 17.0, DARK)
	draw_circle(m.position + Vector2(24, 35), 13.0, Color("ef9340"))
	for k: int in 3:
		draw_line(m.position + Vector2(16 + k * 8, 24), m.position + Vector2(16 + k * 8, 46), DARK, 2.5)
	# This gear turns with the weight.
	var g: Vector2 = m.position + Vector2(57, 38)
	var turn: float = ballast_x / 18.0
	for k: int in 8:
		draw_circle(g + Vector2(12, 0).rotated(turn + TAU * float(k) / 8.0), 3.5, DARK)
	draw_circle(g, 12.0, DARK)
	draw_circle(g, 9.5, Color("c9a25a"))
	draw_line(g - Vector2(8, 0).rotated(turn), g + Vector2(8, 0).rotated(turn), DARK, 3.0)


func _draw_lever() -> void:
	_box(Rect2(LEVER.x - 19, -14, 38, 14), Color("8d97a3"))
	var base: Vector2 = Vector2(LEVER.x, -10)
	var top: Vector2 = base + Vector2(0, -44).rotated(lever_angle)
	_beam(base, top, Color("c9d1d6"), 5.0, 4.0)
	draw_circle(top, 10.5, DARK)
	draw_circle(top, 8.0, Color("d4453c"))
	draw_circle(top + Vector2(-2.5, -2.5), 2.6, Color("ff9c86"))
