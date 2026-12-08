extends Node2D
## The ship. The solid parts and the picture use the same measurements, so you stand on what you see.
## Heat, lift, damage and pipe come from flight.gd. This file shows them.

const T := preload("res://tuning.gd")
const Flight := preload("res://flight.gd")
const Crate := preload("res://crate.gd")
const Winch := preload("res://winch.gd")
const Art := preload("res://art.gd")
const Pipes := preload("res://pipes.gd")

const DECK_LEFT := -520.0
const DECK_RIGHT := 520.0
const DECK_THICK := 24.0
const UPPER_Y := -170.0
const UPPER_THICK := 14.0
const HATCH_LEFT := -236.0
const HATCH_RIGHT := -166.0
const LADDER_X := -201.0
## The hold: a small room under the deck, to the right of the iron keel. Its hatch is open to the sky, so the
## winch can reach in. You can walk across the grating over it, but crates fall through.
const HOLD := Rect2(192, 24, 200, 92)
const HOLD_FLOOR := 116.0
const HOLD_HATCH_LEFT := 204.0
const HOLD_HATCH_RIGHT := 304.0
## Each ladder: where it is, its top and its bottom. The first goes to the cabin roof, and the second to the hold.
const LADDERS: Array[Vector3] = [Vector3(LADDER_X, UPPER_Y, 0), Vector3(222, 0, HOLD_FLOOR)]
const HOLD_LADDER := 1
## What bumps into what. Players walk across the grating over the hold, but crates fall through it.
const L_WALL := 1
const L_GRATING := 2
const L_CRATE := 4
const L_PLAYER := 8
const L_BOILER := 16
const L_PLANK := 32
const L_IN_HOLD := 128   # A player in the hold. Nothing bumps into them there, so they can't get stuck.
const RAIL_H := 46.0
const BENCH := Rect2(-520, -60, 74, 60)
const DECK_AREA := Rect2(-536, -900, 1070, 930)
const LAMPS: Array[Vector2] = [Vector2(-250, -156), Vector2(20, -104), Vector2(440, -104), Vector2(350, 24)]

# Things you can use, by where you stand.
const CRANK_LEFT := Vector2(-296, UPPER_Y)
const CRANK_RIGHT := Vector2(330, 0)
const WORKBENCH := Vector2(-424, 0)
const VALVE_WORKSHOP := Vector2(-162, 0)
const HELM := Vector2(-16, 0)
const WINCH := Vector2(160, 0)
const SCOOP_HANDLE := Vector2(454, 0)
const TANK_AT := Vector2(-112, 0)
const ENGINE := Vector2(-288, 0)

# The beam the winch runs along.
const BEAM_Y := -318.0
const BEAM_LEFT := -450.0
const BEAM_END := 560.0
const HANG_Y := -190.0
const BOILER_SIZE := Art.BOILER_SIZE
const KEEL := Rect2(-30, 28, 200, 88)
const PROPELLER_AT := Vector2(-566, 86)

## Where each pipe bursts, and where you stand to mend each part. The boiler's pipe is wherever you laid it.
const PART_POINT: Dictionary[int, Vector2] = {
	Flight.Part.PIPE_LEFT: Vector2(-262, -96), Flight.Part.PIPE_RIGHT: Vector2(118, -92),
	Flight.Part.PIPE_SCOOP: Vector2(398, 136), Flight.Part.PIPE_WORKSHOP: Vector2(-394, 46),
	Flight.Part.BURNER_LEFT: Vector2(-296, -184), Flight.Part.BURNER_RIGHT: Vector2(330, -14),
	Flight.Part.PROPELLER: Vector2(-288, -58), Flight.Part.SCOOP: Vector2(454, -74),
}
const PART_STAND: Dictionary[int, Vector2] = {
	Flight.Part.PIPE_LEFT: Vector2(-262, 0), Flight.Part.PIPE_RIGHT: Vector2(118, 0),
	Flight.Part.PIPE_SCOOP: Vector2(398, 0), Flight.Part.PIPE_WORKSHOP: Vector2(-394, 0),
	Flight.Part.BURNER_LEFT: CRANK_LEFT, Flight.Part.BURNER_RIGHT: CRANK_RIGHT,
	Flight.Part.PROPELLER: ENGINE, Flight.Part.SCOOP: SCOOP_HANDLE,
}

const BALLOON_Y := -478.0

const DARK := Color("231a26")
const WOOD := Color("7c5238")
const WOOD_HI := Color("c08a55")
const COPPER := Color("b36a43")
const PAPER := Color("fff4dc")
const HOT := Color("ffb347")
const HOTTER := Color("ffe9a0")
## Whatever you're using right now turns teal: steering, cranking, a menu open on it, a crate you're carrying.
## At rest, everything has its own colours.
const USE := Color("4fe0c8")
const USE_PALE := Color("d2fff6")
## The stores' ledger, on the wall of the hold until the store room's built.
const LEDGER := Rect2(292, 40, 34, 50)

var flight: Flight
var lean: float = 0.0
## The trolley and the hook, part way between two physics steps.
var hook_from: Vector2 = Vector2.ZERO
var hook_at: Vector2 = Vector2.ZERO
var home_glow: float = 0.0
## While you're laying pipe: where its end is, and the next piece you'd lay or take up. {"end", "next", "fits", "take"}
var pipe_aim: Dictionary = {}
## The places pipe could start from, while you're choosing one. The one you'd choose is first.
var pipe_starts: Array[Vector2] = []
## Where you are, so a pole can reach the end of the pipe.
var pipe_held_by: Vector2 = Vector2.INF
var at_wheel: bool = false
var winch: Winch
## What the player would grab, or is holding: {"at", "size", "turn"}. Then what the hook would pick up.
var lit: Dictionary = {}
var is_held: bool = false
var hook_lit: Dictionary = {}
## What you're using now, such as "wheel", "bench" or "stores", or "". It's drawn in teal.
var using: String = ""
## The piece of pipe whose valve you're using, if it's one of those.
var using_piece: Pipes.Piece = null
## The outline of something you're about to put down: {"rect", "fits"}, or empty.
var outline: Dictionary = {}

var _t: float = 0.0
var _swing: float = 0.0
var _swing_v: float = 0.0
var _sway: float = 0.0
var _sway_v: float = 0.0
var _flow: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _prop_turn: float = 0.0
var _wheel_turn: float = 0.0
var _glow: GradientTexture2D
var _lights: Node2D
var _marks: Node2D
var _boiler_shape: CollisionShape2D
var _room_walls: Array[CollisionShape2D] = []


func _ready() -> void:
	_solid(Rect2(DECK_LEFT - 14, 0, HOLD_HATCH_LEFT - DECK_LEFT + 14, DECK_THICK), L_WALL)
	_solid(Rect2(HOLD_HATCH_RIGHT, 0, DECK_RIGHT - HOLD_HATCH_RIGHT, DECK_THICK), L_WALL)
	_solid(Rect2(HOLD.position.x - 12, DECK_THICK - 4, 12, HOLD.size.y + 18), L_WALL)
	_solid(Rect2(HOLD.end.x, DECK_THICK - 4, 12, HOLD.size.y + 18), L_WALL)
	_solid(Rect2(HOLD.position.x - 12, HOLD_FLOOR, HOLD.size.x + 24, 14), L_WALL)
	_solid(Rect2(HOLD_HATCH_LEFT - 2, 0, HOLD_HATCH_RIGHT - HOLD_HATCH_LEFT + 4, 8), L_PLANK)
	_solid(Rect2(DECK_LEFT - 14, UPPER_Y, 14, -UPPER_Y), 1)
	_solid(Rect2(DECK_LEFT, UPPER_Y, HATCH_LEFT - DECK_LEFT, UPPER_THICK), 1)
	_solid(Rect2(HATCH_LEFT, UPPER_Y, HATCH_RIGHT - HATCH_LEFT, UPPER_THICK), 2)
	_solid(Rect2(DECK_LEFT - 14, UPPER_Y - RAIL_H, 11, RAIL_H), 1)
	_solid(BENCH, 1)
	# You can walk in front of the boiler, but it stops crates.
	_boiler_shape = _solid(Rect2(Vector2.ZERO, BOILER_SIZE), 16)
	_boiler_shape.disabled = true
	# The store room's walls keep crates in, but you walk straight through them.
	for i: int in 2:
		var wall: CollisionShape2D = _solid(Rect2(Vector2.ZERO, Vector2(10, T.ROOM_SIZE.y)), L_BOILER)
		wall.disabled = true
		_room_walls.append(wall)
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
	# In front of everything on the ship, so it's never hidden.
	_marks = Node2D.new()
	_marks.z_index = 9
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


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


## Makes what's been built solid to crates. The boiler stops them, and the store room's walls keep them in.
func refresh_built() -> void:
	_boiler_shape.set_deferred("disabled", not flight.boiler_built)
	if flight.boiler_built:
		(_boiler_shape.get_parent() as Node2D).position = boiler_box().get_center()
	for i: int in 2:
		_room_walls[i].set_deferred("disabled", not flight.room_built)
		if flight.room_built:
			var r: Rect2 = room_box()
			(_room_walls[i].get_parent() as Node2D).position = Vector2(r.position.x + 5.0 if i == 0 else r.end.x - 5.0, r.get_center().y)


func boiler_box() -> Rect2:
	return Rect2(flight.boiler_at - Vector2(BOILER_SIZE.x * 0.5, BOILER_SIZE.y), BOILER_SIZE)


func room_box() -> Rect2:
	return Rect2(flight.room_at - Vector2(T.ROOM_SIZE.x * 0.5, T.ROOM_SIZE.y), T.ROOM_SIZE)


## On the ship, above it, or in the hold.
static func aboard(p: Vector2) -> bool:
	return DECK_AREA.has_point(p) or HOLD.grow(14.0).has_point(p)


static func in_hold(p: Vector2) -> bool:
	return p.y > 14.0 and HOLD.grow(14.0).has_point(p)


## You can't tie a crate over the top of the ladder, so the way up can't be blocked for good.
static func over_hatch(x: float, half: float, floor_y: float) -> bool:
	return floor_y < -100.0 and x + half > HATCH_LEFT - 4.0 and x - half < HATCH_RIGHT + 4.0


# --- Where things are ---

## Where you stand to reach something. You reach anything above the cabin roof from the roof, and the rest from
## the deck.
static func stand_for(at: Vector2) -> Vector2:
	var from_roof: bool = at.y < UPPER_Y and at.x < HATCH_LEFT
	return Vector2(clampf(at.x, -430.0, 490.0), UPPER_Y if from_roof else 0.0)


## Where the stores' ledger is: in the store room once it's built, or on the wall of the hold.
func stores_spot() -> Rect2:
	if flight.room_built:
		return Rect2(flight.room_at + Vector2(-20, -50), Vector2(40, 50))
	return LEDGER


func part_point(part: int) -> Vector2:
	if part == Flight.Part.PIPE_BOILER:
		var p: Pipes.Piece = flight.broken_pipe()
		return (Pipes.at(p.a) + Pipes.at(p.b)) * 0.5 if p != null else flight.boiler_at
	return PART_POINT[part]


func part_stand(part: int) -> Vector2:
	if part == Flight.Part.PIPE_BOILER:
		return stand_for(part_point(part))
	return PART_STAND[part]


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
	_flow[2] += flight.flow_workshop * dt * 14.0
	_flow[3] += flight.flow_scoop * dt * 10.0
	_flow[4] += flight.flow_propeller * dt * 40.0
	_flow[5] += minf(30.0, flight.flow_boiler * 12.0) * dt
	var power: float = flight.set_speed * flight.propeller_power * (T.BROKEN_PROPELLER if flight.broken(Flight.Part.PROPELLER) else 1.0)
	_prop_turn += power * dt * 22.0
	_wheel_turn = lerpf(_wheel_turn, flight.set_speed * 2.6, 1.0 - exp(-12.0 * dt))
	queue_redraw()
	_lights.queue_redraw()
	_marks.queue_redraw()


func tank_size() -> Vector2:
	return T.TANKS[flight.tank_kind]["size"]


func tank_top() -> Vector2:
	return TANK_AT + Vector2(0, -tank_size().y)


## Where the scoop is, in the ship's frame.
func scoop_point() -> Vector2:
	return flight.scoop_offset().rotated(-lean)


func _lamp_end(i: int) -> Vector2:
	var a: float = _swing * (1.0 + 0.1 * float(i)) + sin(_t * 1.3 + float(i)) * 0.03
	return LAMPS[i] + Vector2(0, 30).rotated(a)


func _light(at: Vector2, r: float, color: Color) -> void:
	_lights.draw_texture_rect(_glow, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, color)


func _draw_lights() -> void:
	var dark_boost: float = 1.0 + flight.in_storm() * 0.9
	for i: int in LAMPS.size():
		var r: float = (150.0 if i == 0 else 110.0) * (1.0 + 0.8 * home_glow) * (1.0 + sin(_t * 9.0 + float(i) * 4.0) * 0.02)
		_light(_lamp_end(i), r, Color(1, 1, 1, (0.35 + 0.2 * home_glow) * dark_boost))
	var full: float = flight.tank / flight.tank_holds()
	if full > 0.02:
		_light(TANK_AT + Vector2(0, -tank_size().y * (0.1 + 0.4 * full)), 90.0 + 120.0 * full, Color(1, 0.8, 0.6, (0.3 + 0.35 * full) * dark_boost))
	for s: float in [-1.0, 1.0]:
		var heat: float = fullness(s)
		_light(_balloon_at(s) + Vector2(0, 70), 130.0, Color(1, 0.8, 0.6, heat * heat * 0.5))
		var flame: float = clampf((flight.flow_left if s < 0.0 else flight.flow_right) / T.BURNER_SPEED, 0.0, 1.0)
		_light(Vector2(s * T.BALLOON_X, BEAM_Y - 24.0), 60.0 + 70.0 * flame, Color(1, 0.8, 0.5, 0.3 + 0.6 * flame))
	if flight.flow_scoop > 0.05:
		_light(scoop_point(), 130.0 + 14.0 * flight.flow_scoop, Color(1, 0.8, 0.5, 0.75 + 0.1 * sin(_t * 13.0)))
	for p: int in flight.leaks.size():
		if flight.leaks[p] > 0.02:
			_light(part_point(p), 110.0, Color(1, 0.75, 0.45, 0.7 + 0.2 * sin(_t * 19.0)))
	if flight.flow_workshop > 0.01:
		_light(BENCH.get_center(), 130.0, Color(1, 0.7, 0.5, 0.8 + 0.2 * sin(_t * 17.0)))
	if flight.warmth > 0.01:
		_light(flight.boiler_at + Vector2(0, -35), 250.0, Color(1, 0.85, 0.6, home_glow * (0.85 + 0.08 * sin(_t * 5.0))))
		for i: int in 14:
			_light(_fairy_light(i), 26.0, Color(1, 0.9, 0.7, home_glow * (0.7 + 0.3 * sin(_t * 2.0 + float(i)))))


## Teal while you're using this, and its own colour the rest of the time.
func _trim(key: String, own: Color) -> Color:
	return USE if using == key else own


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
	_draw_propeller()
	_draw_hull()
	_draw_cabin()
	_draw_rungs(LADDERS[0])
	_box(Rect2(-171, UPPER_Y, 6, -UPPER_Y), WOOD)
	_draw_back_rail()
	_draw_crane()
	if flight.room_built:
		_draw_room(room_box())
	_draw_pipes()
	_draw_laid()
	for s: float in [-1.0, 1.0]:
		_draw_burner(s)
		_draw_balloon(s)
	_draw_tank()
	_draw_engine()
	if flight.boiler_built:
		Art.draw_boiler(self, flight.boiler_at, 0.0, flight.warmth > 0.05, flight.warmth, _t)
		_draw_boiler_door()
	_draw_solid_wood()
	_draw_hold_hatch()
	_draw_hook()
	_draw_gap()
	_draw_scoop()
	_draw_bench()
	_draw_helm()
	_draw_winch()
	_draw_crank(CRANK_LEFT, flight.set_left, flight.left)
	_draw_crank(CRANK_RIGHT, flight.set_right, flight.right)
	_draw_valve(VALVE_WORKSHOP, flight.workshop_amount)
	_draw_scoop_handle()
	_draw_damage()
	for i: int in LAMPS.size():
		var p: Vector2 = _lamp_end(i)
		draw_line(LAMPS[i], p, DARK, 2.5)
		draw_circle(p, 10.0, DARK)
		draw_circle(p, 7.5, Color("b99b62").lerp(Color("ffdf8f"), 0.4 + 0.6 * home_glow))
		draw_circle(p, 4.0, Color("fff8e0"))
		var up: Vector2 = (LAMPS[i] - p).normalized()
		draw_line(p + up * 9.0 - up.orthogonal() * 8.0, p + up * 9.0 + up.orthogonal() * 8.0, DARK, 4.0)


## Hot gas in the air. The scoop, leaks, the vent, the propeller and the balloons all use this, so it always
## looks like the same stuff. Pass where it starts and where it ends up.
func _gas(from: Vector2, to: Vector2, amount: float, spread: float, size: float = 7.0, hurry: float = 1.2, seed_by: float = 0.0) -> void:
	var puffs: int = clampi(int(ceilf(amount * 7.0)), 0, 16)
	if amount < 0.004:
		return
	var across: Vector2 = (to - from).normalized().orthogonal()
	for k: int in puffs:
		var q: float = fmod(_t * hurry + float(k) / float(puffs) + seed_by, 1.0)
		var side: float = sin(float(k) * 2.4 + seed_by * 9.0) * spread * q + sin(_t * 5.0 + float(k)) * 5.0 * q
		var p: Vector2 = from.lerp(to, q) + across * side
		var r: float = size * (0.5 + q * 1.2)
		draw_circle(p, r, Color(HOT.lerp(Color("d9622f"), q), (1.0 - q) * 0.65))
		draw_circle(p, r * 0.5, Color(HOTTER, (1.0 - q) * 0.9))


func _fairy_light(i: int) -> Vector2:
	var k: float = fmod(float(i), 7.0) / 6.0
	var from: float = -250.0 if i < 7 else 10.0
	return Vector2(from + k * 240.0, BEAM_Y + 14.0 + sin(k * PI) * 26.0)


# --- Balloons and burners: they swell and glow with heat, and sag without it ---

func fullness(s: float) -> float:
	return clampf((flight.left if s < 0.0 else flight.right) / (T.BALLOON_FULL * 0.86), 0.0, 1.1)


func _balloon_at(s: float) -> Vector2:
	var middle: Vector2 = Vector2(0, BALLOON_Y).rotated(_sway * 0.35)
	return middle + Vector2(s * T.BALLOON_X, (1.0 - fullness(s)) * 34.0 + sin(_t * 0.8 + s) * 4.0)


func _draw_burner(s: float) -> void:
	var at: Vector2 = Vector2(s * T.BALLOON_X, BEAM_Y - 6.0)
	var broken: bool = flight.broken(Flight.Part.BURNER_LEFT if s < 0.0 else Flight.Part.BURNER_RIGHT)
	var flow: float = flight.flow_left if s < 0.0 else flight.flow_right
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-24, -14), at + Vector2(24, -14), at + Vector2(13, 6), at + Vector2(-13, 6)]), DARK)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-20, -12), at + Vector2(20, -12), at + Vector2(10, 3), at + Vector2(-10, 3)]), Color("8d97a3"))
	if broken:
		# It coughs out flames and sooty gas that never reach the balloon.
		var waste: float = flight.waste_left if s < 0.0 else flight.waste_right
		_gas(at + Vector2(-20, -8), at + Vector2(-150, -70), clampf(waste * 1.2, 0.0, 2.0), 40.0, 11.0, 1.8, 0.2)
		_gas(at + Vector2(20, -8), at + Vector2(150, -70), clampf(waste * 1.2, 0.0, 2.0), 40.0, 11.0, 1.8, 0.7)
		flow *= 0.5 + 0.5 * sin(_t * 31.0)
	# A small flame keeps going. It roars when heat goes up, and the gas comes back down when it drains.
	var tall: float = 14.0 + 46.0 * clampf(flow / T.BURNER_SPEED, 0.0, 1.0) + 4.0 * sin(_t * 23.0 + s)
	if (flight.left if s < 0.0 else flight.right) < 0.3 and flow <= 0.01:
		return
	for k: int in 3:
		var w: float = 13.0 - 4.0 * float(k)
		var t: float = tall * (1.0 - 0.28 * float(k))
		draw_colored_polygon(PackedVector2Array([
			at + Vector2(-w, -14), at + Vector2(w, -14), at + Vector2(sin(_t * 17.0 + s) * 3.0, -14 - t)]), [Color("d9622f"), HOT, HOTTER][k])
	if flow < -0.05:
		_gas(at + Vector2(0, -60), at + Vector2(0, -4), -flow * 0.2, 12.0, 6.0, 1.6)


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
	var heat: float = minf(1.0, fullness(s))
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
		# A strip of triangles, because a nearly empty panel is too thin to draw as one shape.
		var strip: PackedVector2Array = PackedVector2Array()
		var order: PackedInt32Array = PackedInt32Array()
		for j: int in 17:
			strip.append(_balloon_point(PI * float(j) / 16.0, a, heat))
			strip.append(_balloon_point(PI * float(j) / 16.0, b, heat))
			if j > 0:
				order.append_array(PackedInt32Array([j * 2 - 2, j * 2 - 1, j * 2, j * 2 - 1, j * 2 + 1, j * 2]))
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, strip, PackedColorArray([col]))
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
	# Heat drifting off as it cools. There's more of it up high, where the air's colder.
	var cooling: float = flight.cooling_left if s < 0.0 else flight.cooling_right
	var top: Vector2 = at + Vector2(0, -118).rotated(_sway * 0.4)
	var up: Vector2 = Vector2.UP.rotated(-lean)
	_gas(top, top + up * (40.0 + 160.0 * cooling), cooling * 2.0, 34.0, 5.0, 0.5, s)


# --- The hull, the propeller and the engine ---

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
	_draw_hold()
	# The iron keel under the middle of the deck. Pipe has to go around it.
	_box(KEEL, Color("4d5563"), 3.0)
	for k: int in 6:
		for y: float in [KEEL.position.y + 9.0, KEEL.end.y - 9.0]:
			draw_circle(Vector2(KEEL.position.x + 18.0 + 33.0 * float(k), y), 2.6, DARK)
	draw_line(KEEL.position + Vector2(6, 4), Vector2(KEEL.end.x - 6, KEEL.position.y + 4), Color("6d7686"), 3.0)


func _draw_hold() -> void:
	var wall: Color = Color("3a2f3c").lerp(Color("5a3c36"), home_glow)
	_box(HOLD.grow(6.0), WOOD.darkened(0.15), 3.0)
	_planks(HOLD, wall, 25.0, wall.darkened(0.3))
	# Daylight comes down through the hatch.
	draw_colored_polygon(PackedVector2Array([
		Vector2(HOLD_HATCH_LEFT, HOLD.position.y), Vector2(HOLD_HATCH_RIGHT, HOLD.position.y),
		Vector2(HOLD_HATCH_RIGHT + 24, HOLD.end.y), Vector2(HOLD_HATCH_LEFT - 8, HOLD.end.y)]), Color(1, 0.94, 0.8, 0.13))
	# A net on the wall, and a floor you can see.
	for k: int in 3:
		var x: float = 352.0 + 14.0 * float(k)
		draw_line(Vector2(x, 34), Vector2(x - 14.0, 66), Color("a3814d", 0.5), 1.5)
		draw_line(Vector2(x - 14.0, 34), Vector2(x, 66), Color("a3814d", 0.5), 1.5)
	draw_line(Vector2(HOLD.position.x, HOLD_FLOOR), Vector2(HOLD.end.x, HOLD_FLOOR), WOOD_HI, 4.0)
	_draw_rungs(LADDERS[HOLD_LADDER])
	if not flight.room_built:
		_draw_ledger(LEDGER)


## The stores' ledger: a board with a list pinned to it. Use it to see what's in the stores.
func _draw_ledger(r: Rect2) -> void:
	draw_rect(r.grow(3.0), DARK)
	draw_rect(r, _trim("stores", WOOD_HI))
	var page: Rect2 = r.grow(-5.0)
	draw_rect(page, PAPER)
	var y: float = page.position.y + 8.0
	while y < page.end.y - 4.0:
		draw_line(Vector2(page.position.x + 4.0, y), Vector2(page.end.x - 4.0, y), Color(DARK, 0.45), 2.0)
		y += 8.0
	draw_circle(Vector2(r.get_center().x, r.position.y + 2.0), 4.0, DARK)


## The hatch, with an open grating over it. You can walk on it, and see and drop things through it.
func _draw_hold_hatch() -> void:
	draw_rect(Rect2(HOLD_HATCH_LEFT, -2, HOLD_HATCH_RIGHT - HOLD_HATCH_LEFT, DECK_THICK + 4), Color("241b28"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(HOLD_HATCH_LEFT, 0), Vector2(HOLD_HATCH_RIGHT, 0), Vector2(HOLD_HATCH_RIGHT, DECK_THICK + 2),
		Vector2(HOLD_HATCH_LEFT, DECK_THICK + 2)]), Color(1, 0.94, 0.8, 0.13))
	for x: float in [LADDERS[HOLD_LADDER].x - 13.0, LADDERS[HOLD_LADDER].x + 13.0]:
		_beam(Vector2(x, DECK_THICK + 4), Vector2(x, -30), WOOD_HI, 4.0)
	_beam(Vector2(LADDERS[HOLD_LADDER].x - 13, -14), Vector2(LADDERS[HOLD_LADDER].x + 13, -14), WOOD_HI.lightened(0.15), 3.0)
	draw_rect(Rect2(HOLD_HATCH_LEFT, 0, HOLD_HATCH_RIGHT - HOLD_HATCH_LEFT, 5).grow(1.0), Color(DARK, 0.6))
	var x: float = HOLD_HATCH_LEFT + 4.0
	while x < HOLD_HATCH_RIGHT - 4.0:
		draw_rect(Rect2(x, 0, 5, 5), WOOD_HI.darkened(0.15))
		x += 12.0
	draw_line(Vector2(HOLD_HATCH_LEFT, 1), Vector2(HOLD_HATCH_RIGHT, 1), WOOD_HI, 2.0)


func _draw_rungs(l: Vector3) -> void:
	for x: float in [l.x - 13.0, l.x + 13.0]:
		_beam(Vector2(x, l.z), Vector2(x, l.y - 34), WOOD_HI, 4.0)
	var y: float = l.z - 12.0
	while y > l.y - 30.0:
		_beam(Vector2(l.x - 13, y), Vector2(l.x + 13, y), WOOD_HI.lightened(0.15), 3.0)
		y -= 18.0


func _draw_propeller() -> void:
	var p: Vector2 = PROPELLER_AT
	var power: float = flight.flow_propeller / T.PROPELLER_USE   # More than 1 when it's broken.
	var way: float = -signf(flight.set_speed)
	_gas(p + Vector2(way * 12.0, 0), p + Vector2(way * (60.0 + 130.0 * power), 0), power * 1.3, 34.0, 6.0, 1.7, 0.3)
	_beam(Vector2(-520, p.y), p, Color("8d97a3"), 8.0)
	var broken: bool = flight.broken(Flight.Part.PROPELLER)
	for k: int in 3:
		var a: float = _prop_turn + TAU * float(k) / 3.0
		var tip: float = cos(a) * 62.0
		if broken and k == 1:
			tip *= 0.4
		var w: float = 5.0 + 6.0 * absf(sin(a))
		_beam(p, p + Vector2(0, tip), WOOD_HI if sin(a) > 0.0 else WOOD, w, 4.0)
	draw_circle(p, 11.0, DARK)
	draw_circle(p, 8.0, Color("c9a25a"))


func _draw_engine() -> void:
	var r: Rect2 = Rect2(ENGINE.x - 30, -52, 60, 52)
	_box(r, Color("6b7f78"))
	var c: Vector2 = ENGINE + Vector2(0, -28)
	draw_circle(c, 19.0, DARK)
	draw_circle(c, 15.5, Color("c9a25a"))
	for k: int in 6:
		var d: Vector2 = Vector2.from_angle(_prop_turn + TAU * float(k) / 6.0)
		draw_line(c + d * 6.0, c + d * 15.0, DARK, 3.5)
	draw_circle(c, 4.0, DARK)


# --- The scoop: a wide mouth on a hose ---

func _draw_scoop() -> void:
	var base: Vector2 = Flight.SCOOP_ANCHOR
	var end: Vector2 = scoop_point()
	var out: float = flight.scoop_out
	var down: Vector2 = Vector2.DOWN.rotated(-lean)
	if out < 0.03:
		end = base + down * 14.0
	var hose: PackedVector2Array = PackedVector2Array()
	var bend: Vector2 = base.lerp(end, 0.5) + Vector2(sin(_t * 1.6) * 10.0, 0) * out
	for k: int in 13:
		var q: float = float(k) / 12.0
		hose.append(base.lerp(bend, q).lerp(bend.lerp(end, q), q))
	_draw_pipe(hose, _flow[3], flight.flow_scoop, out > 0.02, -1.0)
	for k: int in range(1, 12):
		var along: Vector2 = (hose[k + 1] - hose[k - 1]).normalized().orthogonal()
		draw_line(hose[k] - along * 6.0, hose[k] + along * 6.0, DARK, 2.0)
	var ok: bool = not flight.broken(Flight.Part.SCOOP)
	var big: float = 1.35 if flight.warmth > 0.0 and flight.near_scoop else 1.0
	var wide: float = lerpf(20.0, 46.0, minf(1.0, out * 2.0)) * big
	if flight.scoop_shut:
		wide = 15.0
	# The gas swirls in from all around.
	if flight.flow_scoop > 0.02:
		for k: int in clampi(int(4.0 + flight.flow_scoop * 4.0), 0, 26):
			var q: float = fmod(_t * 1.1 + float(k) * 0.618, 1.0)
			var a: float = float(k) * 2.4 + q * 3.2
			var p: Vector2 = end + down * 30.0 + Vector2.from_angle(a) * lerpf(210.0, 8.0, q) * Vector2(1.0, 0.6)
			draw_circle(p, lerpf(14.0, 5.0, q), Color(HOT.lerp(HOTTER, q), 0.1 + 0.75 * q))
	draw_set_transform(end, -lean, Vector2.ONE)
	var mouth: PackedVector2Array = PackedVector2Array([
		Vector2(-10, -6), Vector2(10, -6), Vector2(wide, 40), Vector2(-wide, 40)])
	if not ok:
		mouth = PackedVector2Array([Vector2(-10, -6), Vector2(10, -6), Vector2(wide * 0.4, 18), Vector2(wide * 0.9, 34), Vector2(-wide, 24)])
	var edge: PackedVector2Array = mouth.duplicate()
	edge.append(mouth[0])
	draw_colored_polygon(mouth, Color("e0a45a") if big > 1.0 else Color("b5813f"))
	draw_polyline(edge, DARK, 4.0)
	if ok:
		for k: int in 3:
			draw_line(Vector2(0, 2), Vector2((float(k) - 1.0) * wide * 0.6, 38), DARK, 2.0)
	if flight.scoop_shut:
		# Shut tight, with a big cross so you can tell from far away.
		for s: float in [-1.0, 1.0]:
			draw_line(Vector2(-20 * s, 46), Vector2(20 * s, 86), DARK, 13.0)
			draw_line(Vector2(-20 * s, 46), Vector2(20 * s, 86), PAPER, 7.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_scoop_handle() -> void:
	var c: Vector2 = SCOOP_HANDLE + Vector2(0, -34)
	_box(Rect2(SCOOP_HANDLE.x - 17, -18, 34, 18), Color("8d97a3"))
	draw_line(c, Vector2(SCOOP_HANDLE.x, 24), DARK, 5.0)
	draw_circle(c, 18.0, DARK)
	draw_circle(c, 14.5, _trim("scoop", COPPER.lightened(0.15)))
	draw_circle(c, 10.0, COPPER)
	for k: int in 2:
		draw_arc(c, 4.0 + 3.0 * float(k), 0.0, TAU, 16, DARK, 1.5)
	var arm: Vector2 = Vector2(22, 0).rotated(flight.scoop_out * 14.0)
	_beam(c, c + arm, Color("c9d1d6"), 4.0)
	draw_circle(c + arm, 5.5, Color("d4453c"))


# --- The tank: everything comes in and goes out from here ---

func _draw_tank() -> void:
	var size: Vector2 = tank_size()
	var full: float = clampf(flight.tank / flight.tank_holds(), 0.0, 1.0)
	draw_tank(self, TANK_AT, size, full, _t)
	# The vent on top. It only opens when there's no room left.
	var top: Vector2 = TANK_AT + Vector2(0, -size.y)
	var venting: bool = flight.flow_vent > 0.02
	_box(Rect2(top + Vector2(22, -12), Vector2(12, 12)), Color("8d97a3"), 1.5)
	_beam(top + Vector2(20, -14), top + Vector2(38, -14 if not venting else -26), COPPER, 4.0)
	if venting:
		var up: Vector2 = Vector2.UP.rotated(-lean)
		_gas(top + Vector2(28, -18), top + Vector2(28, -18) + up * 190.0, clampf(flight.flow_vent * 0.5, 0.5, 2.0), 40.0, 9.0, 1.5)


## A tank, with its bottom edge at "at". The next wreck's tank uses this too.
static func draw_tank(ci: CanvasItem, at: Vector2, size: Vector2, full: float, t: float, alpha: float = 1.0) -> void:
	var r: float = size.x * 0.5
	var feet: float = 10.0
	var body: Rect2 = Rect2(at.x - r, at.y - size.y, size.x, size.y - feet)
	for x: float in [-0.7, 0.5]:
		ci.draw_rect(Rect2(at.x + x * r, at.y - feet - 4.0, 8, feet + 4.0), Color(DARK, alpha))
	var shell: PackedVector2Array = _capsule(body.grow(6.0), r * 0.7)
	var glass: PackedVector2Array = _capsule(body, r * 0.62)
	ci.draw_colored_polygon(shell, Color(DARK, alpha))
	ci.draw_colored_polygon(_capsule(body.grow(3.0), r * 0.66), Color(Color("9aa5b3"), alpha))
	ci.draw_colored_polygon(glass, Color(Color("241b2b"), alpha))
	var level: float = body.size.y * full
	if level > 2.0:
		var surface: float = body.end.y - level
		var liquid: PackedVector2Array = PackedVector2Array()
		for k: int in 9:
			var wx: float = body.position.x - 2.0 + (body.size.x + 4.0) * float(k) / 8.0
			liquid.append(Vector2(wx, surface + sin(t * 2.2 + wx * 0.08) * 1.5))
		liquid.append(body.end + Vector2(2, 2))
		liquid.append(Vector2(body.position.x - 2.0, body.end.y + 2.0))
		for filled: PackedVector2Array in Geometry2D.intersect_polygons(glass, liquid):
			ci.draw_colored_polygon(filled, Color(Color("d9622f"), alpha))
		# Swirls of hot gas, going round and round.
		for k: int in int(6.0 + 16.0 * full):
			var a: float = t * (0.9 + 0.12 * fmod(float(k), 5.0)) + float(k) * 2.4
			var q: float = fmod(float(k) * 0.618, 1.0)
			var size_now: float = 5.0 + 5.0 * (0.5 + 0.5 * sin(a))
			var y: float = body.end.y - 10.0 - maxf(0.0, level - 20.0) * q + sin(a * 0.7) * 3.0
			var edge_room: float = r - 14.0
			ci.draw_circle(Vector2(at.x + cos(a) * edge_room, y), minf(size_now, level * 0.4), Color(HOT.lerp(HOTTER, 0.5 + 0.5 * sin(a)), (0.35 + 0.35 * sin(a)) * alpha + 0.1 * alpha))
		ci.draw_line(Vector2(body.position.x + 5.0, surface), Vector2(body.end.x - 5.0, surface), Color(HOTTER, alpha), 3.0)
	for k: int in [1, 2, 3]:
		var y: float = body.position.y + body.size.y * float(k) / 4.0
		ci.draw_line(Vector2(body.position.x, y), Vector2(body.position.x + 13.0, y), Color(PAPER, 0.8 * alpha), 2.5)
	ci.draw_line(Vector2(at.x - r * 0.62, body.position.y + r * 0.6), Vector2(at.x - r * 0.62, body.end.y - r * 0.6), Color(1, 1, 1, 0.2 * alpha), 6.0)


static func _capsule(b: Rect2, corner: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var corners: Array[Vector2] = [
		Vector2(b.end.x - corner, b.end.y - corner), Vector2(b.position.x + corner, b.end.y - corner),
		Vector2(b.position.x + corner, b.position.y + corner), Vector2(b.end.x - corner, b.position.y + corner)]
	for i: int in 4:
		for k: int in 6:
			pts.append(corners[i] + Vector2.from_angle(PI * 0.5 * (float(i) + float(k) / 5.0)) * corner)
	return pts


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


func _whole(part: Flight.Part) -> bool:
	return not flight.broken(part)


func _draw_pipes() -> void:
	# The pipes from the bottom of the tank. They sit below the deck, then come up to what they feed.
	draw_line(TANK_AT + Vector2(0, -6), TANK_AT + Vector2(0, 60), DARK, 18.0)
	draw_line(TANK_AT + Vector2(0, -6), TANK_AT + Vector2(0, 58), COPPER, 13.0)
	_draw_pipe(PackedVector2Array([Vector2(-112, 34), Vector2(-262, 34), Vector2(-262, BEAM_Y)]), _flow[0], flight.flow_left, _whole(Flight.Part.PIPE_LEFT))
	_draw_pipe(PackedVector2Array([Vector2(-112, 34), Vector2(118, 34), Vector2(118, BEAM_Y + 22.0), Vector2(262, BEAM_Y + 22.0), Vector2(262, BEAM_Y)]), _flow[1], flight.flow_right, _whole(Flight.Part.PIPE_RIGHT))
	_draw_pipe(PackedVector2Array([Vector2(-112, 48), Vector2(-394, 48), Vector2(-394, -34), Vector2(-446, -34)]), _flow[2], flight.flow_workshop, flight.open_workshop and _whole(Flight.Part.PIPE_WORKSHOP))
	_draw_pipe(PackedVector2Array([Vector2(-112, 58), Vector2(-304, 58), Vector2(-304, -10)]), _flow[4], flight.flow_propeller * 3.0, true)
	_draw_pipe(PackedVector2Array([Flight.SCOOP_ANCHOR, Vector2(432, 137), Vector2(-70, 137), Vector2(-70, -14)]), _flow[3], flight.flow_scoop_pipe, _whole(Flight.Part.PIPE_SCOOP))
	for p: Vector2 in [Vector2(-112, 34), Vector2(-262, 34), Vector2(118, 34), Vector2(-394, 48), Vector2(-304, 58), Flight.SCOOP_ANCHOR]:
		draw_circle(p, 9.0, DARK)
		draw_circle(p, 6.5, COPPER.lightened(0.2))


## A crank with a dial. The needle is where it's set, and the filled part is how hot the balloon is now.
func _draw_crank(at: Vector2, setting: float, now: float) -> void:
	_beam(at, at + Vector2(0, -50), Color("8d97a3"), 7.0)
	var c: Vector2 = at + Vector2(0, -40)
	var turn: float = setting * 0.7
	draw_circle(c, 19.0, DARK)
	draw_arc(c, 15.0, 0.0, TAU, 20, _trim("crank_left" if at == CRANK_LEFT else "crank_right", Color("d4453c")), 5.0)
	for k: int in 4:
		var d: Vector2 = Vector2.from_angle(turn + TAU * float(k) / 4.0)
		draw_line(c, c + d * 14.0, Color("f3ead2"), 3.0)
	_beam(c + Vector2.from_angle(turn) * 15.0, c + Vector2.from_angle(turn) * 15.0 + Vector2(0, -9), Color("c9d1d6"), 4.0)
	var dial: Vector2 = at + Vector2(0, -82)
	draw_circle(dial, 24.0, DARK)
	draw_circle(dial, 21.0, PAPER)
	var from: float = PI * 0.8
	var all: float = PI * 1.4
	draw_arc(dial, 15.0, from, from + all, 20, Color("cbbfa8"), 7.0)
	if now > 0.4:
		draw_arc(dial, 15.0, from, from + all * clampf(now / T.BALLOON_FULL, 0.0, 1.0), 20, Color("d9622f"), 7.0)
	var needle: Vector2 = Vector2.from_angle(from + all * setting / T.BALLOON_FULL)
	draw_line(dial, dial + needle * 20.0, DARK, 3.5)
	draw_circle(dial, 4.0, DARK)


# --- Damage ---

func _draw_damage() -> void:
	for p: int in Flight.Part.size():
		var state: int = flight.parts[p]
		if state == Flight.State.FINE:
			continue
		if p == Flight.Part.PIPE_BOILER and flight.broken_pipe() == null:
			continue
		var at: Vector2 = part_point(p)
		if flight.leaks[p] > 0.004:
			var strong: float = clampf(0.3 + flight.leaks[p] * 0.6, 0.3, 2.0)
			for a: float in [-0.5, 2.5, 0.7, -2.2]:
				_gas(at, at + Vector2.from_angle(a + sin(_t * 3.0 + a) * 0.15) * (150.0 + 70.0 * strong), strong * 1.6, 38.0, 14.0, 1.9, a)
		# A jagged break.
		var star: PackedVector2Array = PackedVector2Array()
		for k: int in 12:
			star.append(at + Vector2.from_angle(TAU * float(k) / 12.0 + 0.2) * (20.0 if k % 2 == 0 else 9.0))
		draw_colored_polygon(star, DARK)
		star.append(star[0])
		draw_polyline(star, HOTTER, 2.0)
	# A bouncing spanner over each broken thing. It's bigger at the wheel, so you can see it from further away.
	for p: int in Flight.Part.size():
		if flight.parts[p] == Flight.State.BROKEN:
			var big: float = 1.9 if at_wheel else 1.0
			var mark: Vector2 = part_point(p) + Vector2(0, -46.0 * big - 6.0 * absf(sin(_t * 4.0)))
			draw_colored_polygon(PackedVector2Array([
				mark + Vector2(-9, 14) * big, mark + Vector2(9, 14) * big, mark + Vector2(0, 30) * big]), DARK)
			draw_circle(mark, 21.0 * big, DARK)
			draw_circle(mark, 18.0 * big, Color("f2c230"))
			draw_mark(self, "fix", mark, 11.0 * big, DARK)


## A hand wheel on the pipe. Its spokes turn as you open or shut it, and its middle glows as hot as it's open. Wide
## open, the bar follows the pipe; shut, it crosses it, with a cross above.
func _draw_valve(at: Vector2, amount: float) -> void:
	var p: Vector2 = at + Vector2(0, -42)
	_beam(at, p, Color("8d97a3"), 5.0)
	_hand_wheel(p, Vector2.DOWN, amount, using == "valve", 17.0)
	if amount <= 0.01:
		for k: float in [-1.0, 1.0]:
			draw_line(p + Vector2(-6, -28 - 6 * k), p + Vector2(6, -28 + 6 * k), DARK, 6.0)
			draw_line(p + Vector2(-6, -28 - 6 * k), p + Vector2(6, -28 + 6 * k), Color("fff4dc"), 3.0)


## A valve's hand wheel: a rim, spokes that turn with how far open it is, and a bar that swings from across the pipe
## (shut) to along it (open).
func _hand_wheel(m: Vector2, along: Vector2, amount: float, active: bool, r: float) -> void:
	draw_circle(m, r, DARK)
	draw_arc(m, r - 3.0, 0.0, TAU, 22, USE if active else Color("c9a25a"), 4.0)
	draw_circle(m, r - 7.0, Color("5d5560").lerp(HOT, clampf(amount, 0.0, 1.0)))
	var spin: float = amount * PI * 1.5
	for k: int in 3:
		var spoke: Vector2 = Vector2.from_angle(spin + TAU * float(k) / 3.0) * (r - 4.0)
		draw_line(m, m + spoke, Color("c9a25a", 0.8), 2.0)
	var d: Vector2 = along.normalized()
	var h: Vector2 = d.orthogonal().rotated(-PI * 0.5 * clampf(amount, 0.0, 1.0)) * (r + 2.0)
	_beam(m - h, m + h, Color("f3ead2"), 5.0, 3.0)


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
	for x: float in [-230.0, 138.0, 316.0]:
		_beam(Vector2(x, UPPER_Y if x < 0.0 else 0.0), Vector2(x, BEAM_Y), WOOD.darkened(0.1), 7.0)
	_beam(Vector2(316, -230), Vector2(480, BEAM_Y), WOOD.darkened(0.1), 6.0)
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
	draw_rect(Rect2(BENCH.position, Vector2(BENCH.size.x, 10)), _trim("bench", Color("7f9ba3")))
	var fire: Vector2 = BENCH.position + Vector2(26, 35)
	if using == "bench":
		draw_circle(fire, 19.0, USE)
	draw_circle(fire, 17.0, DARK)
	draw_circle(fire, 13.0, Color("ffb347") if working else Color("5b3a3a"))
	for k: int in 3:
		draw_line(fire + Vector2(-8 + k * 8, -11), fire + Vector2(-8 + k * 8, 11), DARK, 2.5)
	# The forge: an anvil, with metal on it that glows while it's smelting.
	var anvil: Vector2 = BENCH.position + Vector2(57, 40)
	draw_colored_polygon(PackedVector2Array([anvil + Vector2(-13, -9), anvil + Vector2(13, -9), anvil + Vector2(8, -3),
		anvil + Vector2(5, 10), anvil + Vector2(-5, 10), anvil + Vector2(-8, -3)]), DARK)
	if working:
		var glow: float = 0.6 + 0.4 * sin(_t * 9.0)
		draw_rect(Rect2(anvil + Vector2(-9, -15), Vector2(18, 6)), HOT.lerp(HOTTER, glow))
		for k: int in 5:
			var q: float = fmod(_t * 2.6 + float(k) * 0.2, 1.0)
			draw_circle(fire + Vector2(sin(float(k) * 7.0) * 26.0 * q, -14.0 - 34.0 * q), 2.6 * (1.0 - q) + 0.8, HOTTER)
	var scared: bool = flight.rough > 0.0 or flight.in_storm() > 0.5 or absf(lean) > 0.2
	var bob: float = sin(_t * (17.0 if scared else 2.0)) * (1.6 if scared else 0.7)
	var nest: Vector2 = BENCH.position + Vector2(52, -4)
	draw_line(nest + Vector2(-17, 0), nest + Vector2(17, 0), DARK, 9.0)
	draw_line(nest + Vector2(-16, 0), nest + Vector2(16, 0), Color("d9b25f"), 6.0)
	Crate.draw_hen_head(self, nest + Vector2(0, -13 + bob), 0.8, scared)
	# What's still to make. The first one fills up as it's made.
	for i: int in flight.queue.size():
		var at: Vector2 = Vector2(-330 + 36.0 * float(i), -140.0)
		draw_circle(at, 17.0, DARK)
		draw_circle(at, 14.5, Color("5b6472"))
		if i == 0:
			draw_arc(at, 12.0, -PI * 0.5, -PI * 0.5 + TAU * flight.made / flight.cost_of(flight.queue[0]), 24, HOT, 5.0)
		Art.draw_item(self, flight.queue[i], at, 0.6)


func _draw_helm() -> void:
	# The wheel turns with the speed you've set: left for left, right for right, and straight up when stopped.
	_box(Rect2(HELM.x - 9, -32, 18, 32), WOOD)
	var c: Vector2 = HELM + Vector2(0, -46)
	draw_circle(c, 25.0, DARK)
	draw_arc(c, 20.0, 0.0, TAU, 28, _trim("wheel", WOOD_HI), 6.0)
	for k: int in 8:
		var d: Vector2 = Vector2.from_angle(_wheel_turn + TAU * float(k) / 8.0 - PI * 0.5)
		draw_line(c + d * 4.0, c + d * 32.0, DARK, 6.0)
		draw_line(c + d * 4.0, c + d * 30.0, Color("f2c230") if k == 0 else WOOD_HI, 3.5)
	draw_circle(c, 6.0, DARK)
	draw_circle(c, 4.0, Color("c9a25a"))


func _draw_winch() -> void:
	var turn: float = hook_from.x / 22.0 + hook_from.distance_to(hook_at) / 22.0
	_box(Rect2(WINCH.x - 20, -16, 40, 16), Color("8d97a3"))
	var c: Vector2 = WINCH + Vector2(0, -30)
	draw_circle(c, 20.0, DARK)
	draw_circle(c, 16.5, _trim("winch", Color("c9a25a")))
	draw_circle(c, 7.0, DARK)
	var arm: Vector2 = Vector2(22, 0).rotated(turn)
	_beam(c, c + arm, Color("c9d1d6"), 4.0)
	draw_circle(c + arm, 5.5, Color("d4453c"))


# --- The boiler ---

## The trolley, the boom it rides out on, and the hook on its rope.
func _draw_hook() -> void:
	var trolley: Vector2 = hook_from
	if trolley.x > BEAM_END:
		# The boom slides out of the end of the beam, and tips up to reach higher.
		var base: Vector2 = Vector2(BEAM_END - 70.0, BEAM_Y)
		_beam(base, trolley, Color("c9a25a"), 8.0)
		var steps: int = int(base.distance_to(trolley) / 46.0)
		for k: int in steps:
			var a: Vector2 = base.lerp(trolley, float(k) / float(steps))
			draw_line(a + Vector2(0, -4), a.lerp(trolley, 0.5 / float(steps)) + Vector2(0, 4), DARK, 2.0)
		draw_line(Vector2(BEAM_END - 120.0, BEAM_Y - 70.0), trolley, DARK, 2.5)
		_beam(Vector2(BEAM_END - 120.0, BEAM_Y), Vector2(BEAM_END - 120.0, BEAM_Y - 72.0), WOOD, 6.0)
	# The rope goes from the winch up to the beam, along to the trolley, and down to the hook.
	draw_line(WINCH + Vector2(-12, -38), Vector2(WINCH.x - 12.0, BEAM_Y), Color("8a6f4c"), 2.0)
	_beam(trolley, hook_at, Color("f0d9a0"), 3.0)
	_box(Rect2(trolley - Vector2(15, 10), Vector2(30, 20)), Color("c9a25a"))
	draw_circle(hook_at, 8.0, DARK)
	draw_circle(hook_at, 5.5, Color("c9d1d6"))
	if not winch.is_loaded():
		for wide: float in [9.0, 4.5]:
			var col: Color = DARK if wide > 5.0 else Color("f2c230")
			draw_line(hook_at, hook_at + Vector2(0, 14), col, wide)
			draw_arc(hook_at + Vector2(-9, 15), 9.0, -0.3, PI * 0.95, 12, col, wide)


# --- What you'd grab. The shape shows it, as well as the colour. ---

func _draw_marks() -> void:
	if not outline.is_empty():
		var r: Rect2 = outline["rect"]
		_draw_outline(r, outline["fits"])
		if outline.has("tip"):
			_draw_tip(Vector2(r.get_center().x, r.position.y - 22.0), outline["tip"])
	_draw_pipe_aim()
	# Only what you're using is marked. What's in reach just has its key above it.
	if not lit.is_empty() and is_held:
		_draw_held(lit)
	if not hook_lit.is_empty():
		_draw_lit(hook_lit)


## Thick corners that breathe in and out, around a soft glow. Only one thing ever has them.
func _draw_lit(what: Dictionary) -> void:
	var half: Vector2 = (what["size"] as Vector2) * 0.5 + Vector2.ONE * (7.0 + 3.0 * sin(_t * 7.0))
	_marks.draw_set_transform(what["at"], what["turn"], Vector2.ONE)
	var r: Rect2 = Rect2(-half, half * 2.0)
	for k: int in 3:
		_marks.draw_rect(r.grow(-2.0 - 3.0 * float(k)), Color(USE, 0.1))
	var arm: Vector2 = Vector2(minf(20.0, half.x * 0.6), minf(20.0, half.y * 0.6))
	for pass_number: int in 2:
		var col: Color = DARK if pass_number == 0 else USE_PALE
		var wide: float = 10.0 if pass_number == 0 else 5.0
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var p: Vector2 = Vector2(sx, sy) * half
				_marks.draw_polyline(PackedVector2Array([p - Vector2(sx * arm.x, 0), p, p - Vector2(0, sy * arm.y)]), col, wide, true)
	_marks.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## What you're holding has a thin, steady line all the way round it.
func _draw_held(what: Dictionary) -> void:
	var half: Vector2 = (what["size"] as Vector2) * 0.5 + Vector2.ONE * 4.0
	_marks.draw_set_transform(what["at"], what["turn"], Vector2.ONE)
	_marks.draw_rect(Rect2(-half, half * 2.0), Color(DARK, 0.7), false, 5.0)
	_marks.draw_rect(Rect2(-half, half * 2.0), USE, false, 2.5)
	_marks.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)



# --- What you build ---

## The space each thing that's been built takes up. Crates can't go there, and nor can anything else you build.
## Crates can go inside the store room, so only its walls count for them.
func built_boxes(for_crates: bool = true) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if flight.boiler_built:
		out.append(boiler_box())
	if flight.room_built:
		var r: Rect2 = room_box()
		if for_crates:
			out.append(Rect2(r.position, Vector2(10, r.size.y)))
			out.append(Rect2(r.end.x - 10.0, r.position.y, 10, r.size.y))
		else:
			out.append(r)
	return out


## Whether a place on the pipe gets a collar: an open end, a bend, a join, or every third cell of a straight run.
func _collar_at(n: Vector2i) -> bool:
	var here: Array[Pipes.Piece] = flight.pipes.pieces_at(n)
	if here.size() != 2:
		return true
	var a: Vector2i = here[0].other(n) - n
	var b: Vector2i = here[1].other(n) - n
	if a != -b:
		return true
	return posmod(n.x if a.y == 0 else n.y, 3) == 0


## The pipe you've laid. Broken pieces spray, and heat moves along them once the boiler's connected.
func _draw_laid() -> void:
	var lit_up: bool = flight.connected()
	for p: Pipes.Piece in flight.pipes.pieces:
		var a: Vector2 = Pipes.at(p.a)
		var b: Vector2 = Pipes.at(p.b)
		_draw_pipe(PackedVector2Array([a, b]), _flow[5], minf(2.5, flight.flow_boiler * 4.0) if lit_up else 0.0, not p.broken)
		if not p.broken:
			# A brass stripe, so pipe you've laid stands out from the ship's own.
			draw_line(a, b, Color("e8b86a", 0.9), 3.0)
		# A collar at the ends, at bends and joins, and every third cell along a straight run, and a band on some of
		# the pieces that are inside, so you can tell them apart. Pipe looks the same as when pieces were longer.
		for n: Vector2i in [p.a, p.b]:
			if _collar_at(n):
				var e: Vector2 = Pipes.at(n)
				draw_circle(e, 8.0, DARK)
				draw_circle(e, 5.5, Color("c9a25a"))
		if p.valve:
			_draw_pipe_valve((a + b) * 0.5, b - a, p.amount, using == "pipe_valve" and using_piece == p)
		elif Pipes.piece_inside(p.a, p.b) and posmod(mini(p.a.x, p.b.x) + mini(p.a.y, p.b.y), 3) == 1:
			var m: Vector2 = (a + b) * 0.5
			var across: Vector2 = (b - a).normalized().orthogonal() * 8.0
			draw_line(m - across, m + across, DARK, 6.0)
			draw_line(m - across, m + across, Color("8d97a3"), 3.0)


## A valve you've built into your pipe. Wide open, its bar runs along the pipe; shut, it crosses it.
func _draw_pipe_valve(m: Vector2, along: Vector2, amount: float, active: bool) -> void:
	_hand_wheel(m, along, amount, active, 15.0)


## The boiler's fire door. Open, it takes heat from the pipe; shut, it doesn't, and slowly goes cold.
func _draw_boiler_door() -> void:
	var c: Vector2 = boiler_door()
	if using == "boiler":
		draw_arc(c, 18.5, 0.0, TAU, 24, USE, 4.0)
	if not flight.boiler_door_open:
		draw_circle(c, 15.0, Color("5d5560"))
		draw_line(c + Vector2(-12, 0), c + Vector2(12, 0), DARK, 4.0)
		draw_circle(c + Vector2(9, 0), 3.0, Color("f3ead2"))


func boiler_door() -> Vector2:
	return flight.boiler_at + Vector2(2, -34)


## A small room with a roof, shelves and an open front. Crates inside can't slide out.
func _draw_room(r: Rect2) -> void:
	var wall: Color = Color("4a3a44").lerp(Color("6a4238"), home_glow)
	_planks(Rect2(r.position + Vector2(8, 10), r.size - Vector2(16, 10)), wall, 22.0, wall.darkened(0.3))
	for k: int in 2:
		var y: float = r.position.y + 34.0 + 30.0 * float(k)
		_beam(Vector2(r.position.x + 12.0, y), Vector2(r.end.x - 12.0, y), WOOD_HI.darkened(0.2), 3.0, 2.0)
	for x: float in [r.position.x + 5.0, r.end.x - 5.0]:
		_beam(Vector2(x, r.end.y), Vector2(x, r.position.y + 8.0), WOOD_HI, 8.0)
	draw_colored_polygon(PackedVector2Array([
		r.position + Vector2(-10, 12), Vector2(r.end.x + 10.0, r.position.y + 12.0),
		Vector2(r.end.x - 6.0, r.position.y - 6.0), r.position + Vector2(6, -6)]), DARK)
	draw_colored_polygon(PackedVector2Array([
		r.position + Vector2(-6, 9), Vector2(r.end.x + 6.0, r.position.y + 9.0),
		Vector2(r.end.x - 8.0, r.position.y - 3.0), r.position + Vector2(8, -3)]), Color("8f5a4f"))
	# The desk, with the ledger open on it.
	var desk: Rect2 = stores_spot()
	_box(Rect2(desk.position + Vector2(0, 18), Vector2(desk.size.x, 8)), _trim("stores", WOOD_HI), 2.0)
	for x: float in [desk.position.x + 4.0, desk.end.x - 8.0]:
		_box(Rect2(x, desk.position.y + 26.0, 4, desk.size.y - 26.0), WOOD_HI, 1.5)
	_box(Rect2(desk.position + Vector2(5, 6), Vector2(desk.size.x - 10.0, 12)), PAPER, 2.0)
	draw_line(desk.position + Vector2(desk.size.x * 0.5, 6), desk.position + Vector2(desk.size.x * 0.5, 18), DARK, 2.0)


## Where something will go. If it fits, it has a bright, steady edge and a tick. If it doesn't, the edge is
## broken, with a cross in the middle, so you can tell without the colours.
func _draw_outline(r: Rect2, fits: bool) -> void:
	var edge: Color = Color("fff4cf") if fits else Color("ff8a7a")
	_marks.draw_rect(r, Color(edge, 0.16 + 0.06 * sin(_t * 6.0)))
	var corners: PackedVector2Array = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
	_marks.draw_polyline(corners, Color(DARK, 0.7), 6.0)
	var c: Vector2 = r.get_center()
	if fits:
		_marks.draw_polyline(corners, edge, 3.0)
		var tick: PackedVector2Array = PackedVector2Array([c + Vector2(-9, 0), c + Vector2(-2, 7), c + Vector2(10, -7)])
		_marks.draw_polyline(tick, DARK, 7.0)
		_marks.draw_polyline(tick, edge, 3.5)
	else:
		for i: int in 4:
			_marks.draw_dashed_line(corners[i], corners[i + 1], edge, 3.0, 7.0)
		_cross(c, edge)


func _cross(c: Vector2, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		_marks.draw_line(c + Vector2(-9, -9 * s), c + Vector2(9, 9 * s), DARK, 7.0)
		_marks.draw_line(c + Vector2(-9, -9 * s), c + Vector2(9, 9 * s), col, 3.5)


## Which way something you're about to build will tip the ship: a little beam that leans, with the heavy end down.
func _draw_tip(under: Vector2, tip: float) -> void:
	var lean: float = clampf(tip, -1.0, 1.0) * 0.35
	var half: Vector2 = Vector2(30, 0).rotated(lean)
	_marks.draw_line(under - half, under + half, DARK, 9.0)
	_marks.draw_line(under - half, under + half, Color("fff4cf"), 4.0)
	_marks.draw_colored_polygon(PackedVector2Array([under + Vector2(-7, 12), under + Vector2(7, 12), under + Vector2(0, 2)]), Color("fff4cf"))
	if absf(tip) > 0.15:
		var low: Vector2 = under + half * signf(tip)
		_marks.draw_circle(low, 7.0, DARK)
		_marks.draw_circle(low, 4.5, Color("f2c230"))


## While you're laying pipe: the next piece, or the one you'd take up, and a pole from your hands to the end.
func _draw_pipe_aim() -> void:
	for i: int in pipe_starts.size():
		var p: Vector2 = pipe_starts[i]
		var r: float = (16.0 if i == 0 else 10.0) + 2.0 * sin(_t * 6.0)
		_marks.draw_arc(p, r, 0.0, TAU, 20, DARK, 7.0 if i == 0 else 5.0)
		_marks.draw_arc(p, r, 0.0, TAU, 20, Color("fff4cf", 1.0 if i == 0 else 0.55), 3.5 if i == 0 else 2.5)
	if pipe_aim.is_empty():
		return
	var end: Vector2 = pipe_aim["end"]
	if pipe_held_by != Vector2.INF and pipe_held_by.distance_to(end) > 40.0:
		_marks.draw_line(pipe_held_by, end, DARK, 5.0)
		_marks.draw_line(pipe_held_by, end, Color("c9d1d6"), 2.5)
	_marks.draw_circle(end, 11.0, DARK)
	_marks.draw_circle(end, 8.0 + 1.5 * sin(_t * 5.0), HOT)
	if not pipe_aim.has("next"):
		return
	var next: Vector2 = pipe_aim["next"]
	var fits: bool = pipe_aim["fits"]
	var col: Color = Color("fff4cf") if fits else Color("ff8a7a")
	if pipe_aim.get("take", false):
		# Taking a piece up: it's crossed through, with an arrow pointing back.
		_marks.draw_line(end, next, Color(DARK, 0.7), 16.0)
		_marks.draw_dashed_line(end, next, col, 5.0, 9.0)
		_arrow_mark(end.lerp(next, 0.6), (next - end).normalized(), col)
		return
	var from: Vector2 = end.move_toward(next, 9.0)
	var to: Vector2 = next.move_toward(end, 4.0)
	_marks.draw_line(from, to, Color(DARK, 0.7), 16.0)
	if fits:
		_marks.draw_line(from, to, Color(col, 0.35 + 0.15 * sin(_t * 7.0)), 10.0)
		_marks.draw_line(from, to, col, 3.0)
		_marks.draw_circle(next, 7.0, DARK)
		_marks.draw_circle(next, 4.5, col)
	else:
		_marks.draw_dashed_line(from, to, col, 4.0, 8.0)
		_cross(end.lerp(next, 0.5), col)


func _arrow_mark(at: Vector2, way: Vector2, col: Color) -> void:
	var side: Vector2 = way.orthogonal() * 10.0
	var pts: PackedVector2Array = PackedVector2Array([at + way * 12.0, at + side, at - side])
	_marks.draw_colored_polygon(pts, DARK)
	_marks.draw_colored_polygon(PackedVector2Array([at + way * 8.0, at + side * 0.6, at - side * 0.6]), col)
