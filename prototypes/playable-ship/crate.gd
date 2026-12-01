extends RigidBody2D
## One loose crate. It holds its place, trembles, breaks loose and slides.

const T := preload("res://tuning.gd")

signal thumped(crate: RigidBody2D, strength: float)
signal broke_loose(crate: RigidBody2D)

enum Kind { APPLES, HEN, BOTTLES, IRON, FISH, BOOKS, PUMPKIN }

const NAMES: Array[String] = ["apples", "hen", "bottles", "iron", "fish", "books", "pumpkin"]
const SIZES: Array[Vector2] = [
	Vector2(50, 46), Vector2(56, 50), Vector2(40, 42), Vector2(74, 60),
	Vector2(58, 40), Vector2(42, 40), Vector2(52, 52),
]
const WEIGHTS: Array[float] = [1.9, 1.8, 1.2, 5.0, 2.2, 1.3, 2.4]
## Seconds of trembling before each one gives way. Different, so they go one after another.
const HOLDS_FOR: Array[float] = [1.2, 2.2, 5.0, 7.0, 3.6, 2.8, 6.0]
const WOOD: Array[Color] = [
	Color("a8713f"), Color("b98a4c"), Color("7d8a6b"), Color("6b5a52"),
	Color("6d8794"), Color("9a5f4a"), Color("8f6a3c"),
]

var kind: Kind = Kind.APPLES
var size: Vector2 = Vector2(50, 50)
var loose: bool = false
var tied: bool = false
var lost: bool = false
var over_edge: bool = false
var held: bool = false
var targeted: bool = false
## How close it is to giving way, from 0 to 1.
var strain: float = 0.0
var supported: bool = false
## Counts down after the player bumps it. A bump from the player never sets a crate off.
var bumped: float = 0.0
var on_deck: bool = false
var floor_y: float = 0.0
var rings: PackedVector2Array = PackedVector2Array()
var tie_flash: float = 0.0
var lean_abs: float = 0.0
var art_time: float = 0.0

var _still: float = 0.0
## How it was moving just before the latest knock.
var before_hit: Vector2 = Vector2.ZERO

var _last_v: Vector2 = Vector2.ZERO
var _gravity: Vector2 = Vector2.DOWN
var _thump_wait: float = 0.3
var _mat: PhysicsMaterial = PhysicsMaterial.new()
var _fright: float = 0.0


func setup(new_kind: Kind, feet: Vector2) -> void:
	kind = new_kind
	size = SIZES[kind]
	mass = WEIGHTS[kind]
	position = feet - Vector2(0, size.y * 0.5)
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 10
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	_mat.friction = T.GRIP_HOLDING
	_mat.bounce = T.CRATE_BOUNCE
	physics_material_override = _mat
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	add_child(shape)
	z_index = 4


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	supported = false
	on_deck = false
	for i: int in state.get_contact_count():
		var body: CollisionObject2D = state.get_contact_collider_object(i) as CollisionObject2D
		if body != null and body.collision_layer == 8:
			bumped = 0.4
		if state.get_contact_local_normal(i).y < -0.7:
			supported = true
			if state.get_contact_collider_object(i) is StaticBody2D:
				on_deck = true
				floor_y = state.get_contact_local_position(i).y


func step(dt: float, gravity: Vector2) -> void:
	_gravity = gravity
	_thump_wait = maxf(0.0, _thump_wait - dt)
	bumped = maxf(0.0, bumped - dt)
	_fright = maxf(0.0, _fright - dt)
	lean_abs = absf(rad_to_deg(atan2(gravity.x, gravity.y)))
	if tied or lost:
		strain = 0.0
		_last_v = Vector2.ZERO
		before_hit = Vector2.ZERO
		return
	var speed: float = linear_velocity.length()
	var extra: float = lean_abs - T.SLIP_ANGLE
	if not loose:
		if extra > 0.0:
			strain += dt * (1.0 + extra * T.SLIP_HURRY) / HOLDS_FOR[kind]
		else:
			strain = maxf(0.0, strain - dt)
		if strain >= 1.0 or (absf(linear_velocity.x) > T.KNOCK_LOOSE and bumped <= 0.0):
			break_free()
	else:
		_still = _still + dt if speed < T.REGRIP_SPEED else 0.0
		if _still > T.REGRIP_TIME and extra < -1.0 and not held:
			loose = false
			strain = 0.0
			_mat.friction = T.GRIP_HOLDING
		elif supported:
			linear_velocity.x *= exp(-T.SLIDE_DRAG * dt)
	if speed > 170.0:
		_fright = 1.2
	# A sudden change in speed that gravity can't explain is a knock.
	var knock: float = (linear_velocity - _last_v - gravity * T.GRAVITY * dt).length()
	before_hit = _last_v
	_last_v = linear_velocity
	if knock > 70.0 and _thump_wait <= 0.0:
		_thump_wait = 0.11
		thumped.emit(self, clampf(knock * sqrt(mass) / 650.0, 0.08, 1.0))


func break_free() -> void:
	if loose:
		return
	loose = true
	_still = 0.0
	strain = 1.0
	_mat.friction = T.GRIP_SLIDING
	broke_loose.emit(self)


func hop(v: Vector2) -> void:
	if not tied and not lost:
		linear_velocity += v


func tie() -> void:
	tied = true
	held = false
	loose = false
	strain = 0.0
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	tie_flash = 0.5
	var half: float = 0.0
	for c: Vector2 in corners():
		half = maxf(half, absf((c - position).x))
	var left: float = maxf(position.x - half - 17.0, -516.0)
	var right: float = minf(position.x + half + 17.0, 517.0)
	rings = PackedVector2Array([Vector2(left, floor_y), Vector2(right, floor_y)])
	set_deferred("freeze", true)


func untie() -> void:
	tied = false
	rings = PackedVector2Array()
	_mat.friction = T.GRIP_HOLDING
	loose = false
	strain = 0.0
	_still = 0.0
	set_deferred("freeze", false)


func begin_haul() -> void:
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	freeze = true


func end_haul() -> void:
	freeze = false
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	linear_velocity = Vector2.ZERO
	linear_damp = 0.0
	over_edge = false
	rotation = 0.0
	loose = false
	strain = 0.0
	_still = 0.0
	_mat.friction = T.GRIP_HOLDING


func corners() -> PackedVector2Array:
	var h: Vector2 = size * 0.5
	var out: PackedVector2Array = PackedVector2Array()
	for c: Vector2 in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]:
		out.append(position + c.rotated(rotation))
	return out


## Closest point on the crate to somewhere else.
func closest(p: Vector2) -> Vector2:
	var l: Vector2 = (p - position).rotated(-rotation)
	l = l.clamp(-size * 0.5, size * 0.5)
	return position + l.rotated(rotation)


func trembling() -> bool:
	return not loose and not tied and not lost and strain > 0.02


func _process(dt: float) -> void:
	art_time += dt
	tie_flash = maxf(0.0, tie_flash - dt)
	queue_redraw()


func _draw() -> void:
	var h: Vector2 = size * 0.5
	var shake: Vector2 = Vector2.ZERO
	var rock: float = 0.0
	if trembling():
		var a: float = 0.3 + 0.7 * strain
		shake = Vector2(sin(art_time * 61.0 + float(kind)), 0.0) * a * 1.8
		rock = sin(art_time * 47.0 + float(kind) * 2.0) * a * 0.035
	draw_set_transform(shake, rock, Vector2.ONE)
	var wood: Color = WOOD[kind]
	var dark: Color = Color("2a1d22")
	draw_rect(Rect2(-h - Vector2.ONE * 1.5, size + Vector2.ONE * 3.0), dark)
	draw_rect(Rect2(-h, size), wood.darkened(0.45))
	_draw_contents(h)
	# Slats in front, with gaps so you can see what's inside.
	var slat: float = size.y * 0.2
	for i: int in 3:
		var y: float = -h.y + (size.y - slat) * float(i) * 0.5
		if i == 1:
			continue
		draw_rect(Rect2(-h.x, y, size.x, slat), wood)
		draw_line(Vector2(-h.x, y + 1.0), Vector2(h.x, y + 1.0), wood.lightened(0.3), 2.0)
		draw_line(Vector2(-h.x, y + slat), Vector2(h.x, y + slat), dark, 1.5)
	for sx: float in [-1.0, 1.0]:
		var x: float = -h.x if sx < 0.0 else h.x - 9.0
		draw_rect(Rect2(x, -h.y, 9.0, size.y), wood.lightened(0.08))
		draw_line(Vector2(x + (9.0 if sx < 0.0 else 0.0), -h.y), Vector2(x + (9.0 if sx < 0.0 else 0.0), h.y), dark, 1.5)
		for sy: float in [-1.0, 1.0]:
			draw_circle(Vector2(sx * (h.x - 4.5), sy * (h.y - 5.0)), 1.7, dark)
	if kind == Kind.IRON:
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var c: Vector2 = Vector2(sx * h.x, sy * h.y)
				draw_colored_polygon(PackedVector2Array([c, c - Vector2(sx * 20, 0), c - Vector2(0, sy * 20)]), Color("8d97a3"))
	if targeted and not tied:
		_draw_brackets(h + Vector2.ONE * 5.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if tied and rings.size() == 2:
		_draw_ropes()


func _draw_contents(h: Vector2) -> void:
	if kind == Kind.HEN:
		var scared: bool = _fright > 0.0 or trembling()
		var bob: float = sin(art_time * (19.0 if scared else 2.2)) * (2.2 if scared else 0.8)
		draw_hen_head(self, Vector2(2.0 + (sin(art_time * 0.9) * 5.0), bob), 1.0, scared)
	else:
		draw_symbol(self, kind, Vector2.ZERO, minf(h.x, h.y) * 0.62)


func _draw_brackets(h: Vector2) -> void:
	var c: Color = Color("fff4cf")
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var p: Vector2 = Vector2(sx * h.x, sy * h.y)
			draw_line(p, p - Vector2(sx * 11.0, 0), c, 3.0)
			draw_line(p, p - Vector2(0, sy * 11.0), c, 3.0)


func _draw_ropes() -> void:
	var pts: PackedVector2Array = corners()
	pts.append_array(rings)
	var hull: PackedVector2Array = Geometry2D.convex_hull(pts)
	var strain: float = clampf(lean_abs / 18.0, 0.0, 1.0)
	var hum: Vector2 = Vector2(sin(art_time * 70.0), cos(art_time * 63.0)) * strain * 0.9
	var grow: float = 1.0 + tie_flash * 0.5
	for i: int in hull.size() - 1:
		var a: Vector2 = hull[i]
		var b: Vector2 = hull[i + 1]
		if absf(a.y - floor_y) < 3.0 and absf(b.y - floor_y) < 3.0:
			continue
		var la: Vector2 = (a - position).rotated(-rotation) + hum
		var lb: Vector2 = (b - position).rotated(-rotation) - hum
		draw_line(la, lb, Color("3a2a1c"), 7.0 * grow)
		draw_line(la, lb, Color("f0d9a0"), 4.0 * grow)
		var n: int = int(la.distance_to(lb) / 8.0)
		for k: int in n:
			var m: Vector2 = la.lerp(lb, (float(k) + 0.5) / float(n))
			var d: Vector2 = (lb - la).normalized()
			draw_line(m - d * 2.0 + d.orthogonal() * 2.0, m + d * 2.0 - d.orthogonal() * 2.0, Color("a3814d"), 1.5)
	for r: Vector2 in rings:
		var l: Vector2 = (r - position).rotated(-rotation)
		draw_arc(l, 5.0, 0.0, TAU, 14, Color("2a1d22"), 5.0)
		draw_arc(l, 5.0, 0.0, TAU, 14, Color("c9d1d6"), 2.5)


static func draw_hen_head(ci: CanvasItem, p: Vector2, s: float, scared: bool) -> void:
	ci.draw_circle(p + Vector2(0, 7) * s, 11.0 * s, Color("f7efe2"))
	ci.draw_circle(p + Vector2(1, -3) * s, 7.5 * s, Color("fffaf0"))
	for i: int in 3:
		ci.draw_circle(p + Vector2(-4.0 + float(i) * 4.0, -10.5 + absf(float(i) - 1.0)) * s, 2.8 * s, Color("d8433b"))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(7, -5) * s, p + Vector2(14, -2) * s, p + Vector2(7, 0) * s]), Color("f2a33a"))
	var eye: float = 3.4 if scared else 1.8
	ci.draw_circle(p + Vector2(3.5, -4.5) * s, eye * s, Color("ffffff") if scared else Color("241a20"))
	if scared:
		ci.draw_circle(p + Vector2(4.0, -4.5) * s, 1.3 * s, Color("241a20"))


## A simple picture for each crate. The screen at the top uses the same ones.
static func draw_symbol(ci: CanvasItem, k: int, p: Vector2, s: float) -> void:
	match k:
		Kind.APPLES:
			ci.draw_circle(p + Vector2(-0.5, 0.15) * s, 0.5 * s, Color("c63d35"))
			ci.draw_circle(p + Vector2(0.5, 0.15) * s, 0.5 * s, Color("dd5a3d"))
			ci.draw_line(p + Vector2(0.5, -0.3) * s, p + Vector2(0.75, -0.75) * s, Color("6fae58"), 0.22 * s)
			ci.draw_line(p + Vector2(-0.5, -0.3) * s, p + Vector2(-0.3, -0.75) * s, Color("6fae58"), 0.22 * s)
		Kind.HEN:
			draw_hen_head(ci, p, s / 17.0, false)
		Kind.BOTTLES:
			for x: float in [-0.5, 0.5]:
				ci.draw_rect(Rect2(p + Vector2(x - 0.32, -0.25) * s, Vector2(0.64, 1.1) * s), Color("58c4b4"))
				ci.draw_rect(Rect2(p + Vector2(x - 0.13, -0.85) * s, Vector2(0.26, 0.65) * s), Color("8fe3d3"))
		Kind.IRON:
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-1.2, -0.6) * s, p + Vector2(0.95, -0.6) * s, p + Vector2(0.75, -0.1) * s,
				p + Vector2(0.28, 0.02) * s, p + Vector2(0.32, 0.4) * s, p + Vector2(0.75, 0.75) * s,
				p + Vector2(-0.75, 0.75) * s, p + Vector2(-0.32, 0.4) * s, p + Vector2(-0.28, 0.02) * s,
				p + Vector2(-0.7, -0.15) * s]), Color("b7c2cf"))
		Kind.FISH:
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-0.9, 0.0) * s, p + Vector2(-0.3, -0.55) * s, p + Vector2(0.5, -0.45) * s,
				p + Vector2(1.05, 0.0) * s, p + Vector2(0.5, 0.45) * s, p + Vector2(-0.3, 0.55) * s]), Color("a9d5e8"))
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-0.75, 0.0) * s, p + Vector2(-1.5, -0.6) * s, p + Vector2(-1.5, 0.6) * s]), Color("7fb4cf"))
			ci.draw_circle(p + Vector2(0.6, -0.1) * s, 0.12 * s, Color("241a20"))
		Kind.BOOKS:
			ci.draw_rect(Rect2(p + Vector2(-0.8, -0.75) * s, Vector2(0.45, 1.5) * s), Color("e0b54b"))
			ci.draw_rect(Rect2(p + Vector2(-0.28, -0.6) * s, Vector2(0.45, 1.35) * s), Color("7aa7d9"))
			ci.draw_rect(Rect2(p + Vector2(0.25, -0.8) * s, Vector2(0.5, 1.55) * s), Color("e8e0cf"))
		Kind.PUMPKIN:
			for x: float in [-0.45, 0.45, 0.0]:
				ci.draw_circle(p + Vector2(x, 0.12) * s, 0.62 * s, Color("e8842f") if x != 0.0 else Color("f5a04a"))
			ci.draw_line(p + Vector2(0, -0.45) * s, p + Vector2(0.15, -0.95) * s, Color("5f8f4a"), 0.24 * s)
