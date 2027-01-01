extends Node2D
## Draws the weather and the wrecks around the ship. They stay level with the sky, so they look tilted
## from a leaning ship. Everything is drawn where it really is: if you can see it, you can hit it.

const T := preload("res://tuning.gd")
const World := preload("res://world.gd")
const Flight := preload("res://flight.gd")
const Storm := preload("res://storm.gd")
const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")
const WreckDeck := preload("res://wreck_deck.gd")
const Art := preload("res://art.gd")

const DARK := Color("231a26")
const HOT := Color("ffb347")
const HOTTER := Color("ffe9a0")
const PAPER := Color("fff4dc")

var flight: Flight
var next_seen: float = 0.0
## Shows how close the wreck needs to be for the winch.
var show_winch_reach: float = 0.0
var wreck_ready: bool = false
var salvage_left: Array[int] = []
## Once there's a line on the wreck, the game draws it beside the ship instead.
const PixelFx := preload("res://effects/pixelfx.gd")
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var hide_wreck: bool = false
## A strike on the ship: where it came from in the sky, and how long it has left on screen.
var _strike_from: Vector2 = Vector2.ZERO
var _strike_left: float = 0.0
var _strike_seed: float = 0.0

var _t: float = 0.0


## The glow at the bottom, the hot currents and the rough patches each have a shader, so each is its own layer,
## drawn behind the wrecks.
var _glow: Node2D
var _vapor: Node2D
var _heads: Node2D
var _airs: Node2D
## The air on its grid (air_grid.gd), as soft fog, and the picture of it the fog is drawn from.
var _gas: Node2D
var _gas_picture: ImageTexture = null
var _gas_wait: float = 0.0


func _ready() -> void:
	_glow = _layer(preload("res://sky/embers.gdshader"), _draw_embers)
	_vapor = _layer(preload("res://sky/vapor.gdshader"), _draw_currents)
	_heads = _layer(preload("res://sky/thunderhead.gdshader"), _draw_patches)
	_airs = _layer(preload("res://sky/pocket.gdshader"), _draw_pocket_clouds)
	_gas = _layer(preload("res://sky/gas.gdshader"), _draw_gas)
	_gas.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_gas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _layer(shader: Shader, draws: Callable) -> Node2D:
	var n: Node2D = Node2D.new()
	n.show_behind_parent = true
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	n.material = mat
	n.draw.connect(draws)
	add_child(n)
	return n


## Shows a bolt from that place in the sky to the ship.
## Where the bolt lands, from the ship in pixels, when it isn't her it hits.
var _strike_to: Vector2 = Vector2.INF


func strike(from: Vector2, to: Vector2 = Vector2.INF) -> void:
	_strike_from = from
	_strike_to = to
	_strike_left = 0.32
	_strike_seed = randf() * 100.0


func _process(dt: float) -> void:
	_t += dt
	_strike_left = maxf(0.0, _strike_left - dt)
	queue_redraw()
	for n: Node2D in [_glow, _vapor, _heads, _airs, _gas]:
		(n.material as ShaderMaterial).set_shader_parameter("t", _t)
		n.queue_redraw()


## Where a place in the sky is from the ship, in pixels, with the sky the right way up.
static func offset_to(flight_now: Flight, place: Vector2) -> Vector2:
	return Vector2(place.x - flight_now.x, flight_now.height - place.y) * T.UNIT


## The open sky's wrecks, by their number: each has a shape of her own, put together once and then moved about.
const Wrecks := preload("res://wrecks.gd")
var _wrecks: Dictionary[int, Node2D] = {}


func _place_wrecks() -> void:
	var seen: Dictionary[int, bool] = {}
	if World.open:
		for p: Dictionary in World.live:
			var id: int = int(p["id"])
			var at: Vector2 = offset_to(flight, p["at"])
			if p.get("island", false) or absf(at.x) > 4200.0 or absf(at.y) > 2800.0:
				continue
			seen[id] = true
			var cut: int = Wrecks.Horizon.taken(p) if Wrecks.Horizon.here(p) else int(Wrecks.below(p).get("cut", false))
			if _wrecks.has(id) and _wrecks[id].get_meta("cut") != cut:
				_wrecks[id].queue_free()
				_wrecks.erase(id)
			if not _wrecks.has(id):
				_wrecks[id] = Wrecks.view(p)
				_wrecks[id].set_meta("cut", cut)
				add_child(_wrecks[id])
			var mine: bool = id == World.target
			var off: float = 0.0 if mine else float(id)
			_wrecks[id].visible = not (mine and hide_wreck)
			_wrecks[id].position = at + Vector2(0, sin(_t * 0.7 + off) * 4.0)
			_wrecks[id].rotation = sin(_t * 0.4 + off) * 0.02
	for id: int in _wrecks.keys():
		if not seen.has(id):
			_wrecks[id].queue_free()
			_wrecks.erase(id)


## Where the boiler's crate sits on the wreck (its bottom edge).
static func boiler_spot(flight_now: Flight) -> Vector2:
	if not World.is_wreck():
		return offset_to(flight_now, World.at())
	# The Pneuma Horizon has no crate to aim for. The line goes to her stern.
	if Wrecks.Horizon.here(World.place()):
		return offset_to(flight_now, World.at()) + Vector2(0.0, -14.0)
	return salvage_spot(flight_now, World.key_crate())


## Where a salvage crate sits on the wreck (its bottom edge).
static func salvage_spot(flight_now: Flight, i: int) -> Vector2:
	return offset_to(flight_now, World.at()) + Vector2(World.salvage()[i][1], -14)


func _draw() -> void:
	_place_wrecks()
	_draw_bolts()
	_draw_strike()
	_draw_next_far_away()
	var w: Vector2 = offset_to(flight, World.at())
	_draw_pockets()
	_draw_rafts()
	_draw_other_wrecks()
	if World.open and not World.is_wreck():
		pass
	elif not World.is_wreck():
		_draw_flagship(w)
		_draw_light(w)
	elif not World.at_station() and not hide_wreck and absf(w.x) < 4200.0 and absf(w.y) < 2800.0:
		draw_set_transform(w + Vector2(0, sin(_t * 0.7) * 4.0), sin(_t * 0.4) * 0.02, Vector2.ONE)
		_draw_wreck(World.open and World.place().get("island", false))
		if salvage_left.has(World.key_crate()):
			var pulse: float = fmod(_t * 0.6, 1.0)
			draw_arc(Vector2(World.salvage()[World.key_crate()][1], -59), 48.0 + 70.0 * pulse, 0.0, TAU, 40, Color(0.91, 0.72, 0.31, (1.0 - pulse) * 0.9), 3.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for i: int in salvage_left:
			_draw_salvage(i)
	if show_winch_reach > 0.0:
		_draw_winch_reach()
	_draw_streams()
	_draw_gems()
	_draw_winds()
	_draw_chase()
	_draw_night()
	_draw_lamp()


# --- Hot currents: rivers of glowing gas inside the storm. A shader paints them, so they fray into the cloud ---

func _draw_embers() -> void:
	var top: float = (flight.height - T.FLOOR_TOP) * T.UNIT
	if top > 2600.0:
		return
	var from: float = top - 240.0
	var pts: PackedVector2Array = PackedVector2Array([Vector2(-3200, from), Vector2(3200, from), Vector2(3200, top + 2600.0), Vector2(-3200, top + 2600.0)])
	var uvs: PackedVector2Array = PackedVector2Array()
	for q: Vector2 in pts:
		uvs.append(Vector2(q.x / T.UNIT + flight.x, (q.y - top) / T.UNIT))
	RenderingServer.canvas_item_add_triangle_array(_glow.get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]), pts, PackedColorArray([Color.WHITE]), uvs)


# --- The fast winds: long pale streaks racing along inside each one, so you can see it from under it too ---

const WIND_SPAN := 150.0
const WIND_RUNS := 34.0          # How fast the streaks go, in units a second.

func _draw_winds() -> void:
	if not World.open:
		return
	var puff: Texture2D = preload("res://ship.gd").soft_puff()
	for w: Dictionary in Planet.WINDS:
		var low: float = float(w["from"])
		var high: float = float(w["to"])
		if flight.height < low - 45.0 or flight.height > high + 45.0:
			continue
		for i: int in 54:
			var a: float = float(hash(i * 7 + 1) % 1000) / 1000.0
			var b: float = float(hash(i * 7 + 2) % 1000) / 1000.0
			var c: float = float(hash(i * 7 + 3) % 1000) / 1000.0
			var across: float = fposmod(a * WIND_SPAN + float(w["way"]) * WIND_RUNS * (0.7 + 0.6 * c) * _t - flight.x * (0.8 + 0.4 * c), WIND_SPAN) - WIND_SPAN * 0.5
			var up: float = lerpf(low + 0.8, high - 0.8, b) + 0.5 * sin(_t * 1.3 + a * 9.0)
			var at: Vector2 = Vector2(across, flight.height - up) * T.UNIT
			var long: float = lerpf(6.0, 17.0, c) * T.UNIT
			var thick: float = lerpf(7.0, 20.0, a)
			var faint: float = (0.16 + 0.26 * c) * clampf(minf(up - low, high - up) / 3.0, 0.25, 1.0)
			draw_texture_rect(puff, Rect2(at - Vector2(long, thick) * 0.5, Vector2(long, thick)), false, Color(0.93, 0.97, 1.0, faint))
			draw_texture_rect(puff, Rect2(at - Vector2(long * 0.4, 2.5), Vector2(long * 0.8, 5.0)), false, Color(1.0, 1.0, 1.0, faint * 1.6))


# --- The kite from Elsewhere, and Captain Vender after it (chase.gd) ---

## The race while it's on, or null.
var chase: RefCounted = null
const KITE_PIC := preload("res://pictures/things/kite.png")
const BOW_PIC := preload("res://pictures/things/kite_bow.png")
const VENDER_PIC := preload("res://pictures/vender_ship.png")
const VENDER_SIZE := Vector2(900.0, 582.0)

## The night the storm opens (night.gd), or null.
var night: RefCounted = null

## The clouds down both sides of the way to the core, two deep, each a thunderhead that's stopped where it was.
var _knot: Storm.Patch = Storm.Patch.new()

func _draw_shaft() -> void:
	if night == null or night.hush < 0.05:
		return
	const STEP := 13.0
	var top: int = int(ceil(minf(night.START + 12.0, flight.height + 60.0) / STEP))
	for i: int in range(top, int(floor((flight.height - 60.0) / STEP)) - 1, -1):
		var h: float = float(i) * STEP
		var light: float = Planet.core(h)
		if light > 0.75:
			continue
		for side: float in [-1.0, 1.0]:
			for row: int in 2:
				var odd: float = float(hash(i * 5 + row * 3 + int(side)) % 1000) / 1000.0
				_knot.r = (15.0 + 5.0 * odd + 9.0 * float(row)) * smoothstep(0.0, 1.0, night.hush) * (1.0 - light)
				_knot.x = night.centre(h) + side * (night.half(h) + 13.0 + 15.0 + 5.0 * odd + 24.0 * float(row))
				_knot.h = h + (odd - 0.5) * 6.0
				_knot.phase = odd * 40.0
				_draw_patch(_knot)


## It shutting behind you on the way out: cloud right across, boiling up from the bottom, with lightning in it.
func _draw_shutting() -> void:
	if night == null or night.stage != "climb" or flight.height - night.shut_to > 70.0:
		return
	for row: int in range(3, -1, -1):
		var h: float = night.shut_to - 11.0 - 13.0 * float(row)
		for col: int in range(-2, 3):
			var odd: float = float(hash(row * 11 + col * 3) % 1000) / 1000.0
			_knot.r = 17.0 + 5.0 * odd
			_knot.x = night.centre(h) + float(col) * 15.0 + sin(_t * 1.3 + odd * 9.0) * 1.5
			_knot.h = h + sin(_t * 2.1 + odd * 20.0) * 2.0
			_knot.phase = odd * 40.0 + _t * 0.6
			_draw_patch(_knot)


## The lightning in it.
func _draw_shut_light() -> void:
	if night == null or night.stage != "climb" or flight.height - night.shut_to > 70.0:
		return
	var lit: float = maxf(0.0, sin(_t * 7.0) * sin(_t * 2.3 + 1.0) - 0.35)
	if lit > 0.0:
		var puff: Texture2D = preload("res://ship.gd").soft_puff()
		var at: Vector2 = offset_to(flight, Vector2(night.centre(night.shut_to) + sin(floorf(_t * 2.0) * 4.7) * 18.0, night.shut_to - 9.0))
		draw_texture_rect(puff, Rect2(at - Vector2(520, 330), Vector2(1040, 660)), false, Color(0.86, 0.90, 1.0, lit * 0.8))


## The lamp on the Pneuma Horizon's mast. It lights up the haze a long way off, so there's a glow at the edge of the sky on her side.
func _draw_lamp() -> void:
	if not World.open:
		return
	for p: Dictionary in World.live:
		if not Wrecks.Horizon.here(p):
			continue
		var lit: float = Planet.core(flight.height)
		var at: Vector2 = offset_to(flight, p["at"]) + Wrecks.Horizon.LAMP
		if lit < 0.05:
			return
		var puff: Texture2D = preload("res://ship.gd").soft_puff()
		var beat: float = 0.92 + 0.08 * sin(_t * 1.1)
		for k: int in 4:
			var r: float = (260.0 + 330.0 * float(k)) * beat
			draw_texture_rect(puff, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.72, 0.34, 0.30 * lit))
		# Too far off to see her, there's only the light coming through.
		var far: float = smoothstep(1500.0, 2300.0, absf(at.x))
		if far > 0.0:
			var edge: Vector2 = Vector2(signf(at.x) * 1250.0, clampf(at.y, -360.0, 360.0))
			for k: int in 3:
				var r2: float = (150.0 + 190.0 * float(k)) * beat
				draw_texture_rect(puff, Rect2(edge - Vector2(r2, r2), Vector2(r2, r2) * 2.0), false, Color(1.0, 0.70, 0.30, 0.34 * lit * far))


## The air going down the middle, which is where you want to be.
func _draw_draught() -> void:
	if night == null or night.hush < 0.5 or not night.stage in ["open", "race", "climb"]:
		return
	var puff: Texture2D = preload("res://ship.gd").soft_puff()
	const TALL := 80.0
	var way: float = -1.0 if night.stage == "climb" else 1.0
	for i: int in 46:
		var a: float = float(hash(i * 7 + 1) % 1000) / 1000.0
		var b: float = float(hash(i * 7 + 2) % 1000) / 1000.0
		var c: float = float(hash(i * 7 + 3) % 1000) / 1000.0
		var h: float = flight.height + fposmod(a * TALL - way * _t * lerpf(16.0, 26.0, c) - flight.height, TALL) - TALL * 0.5
		if h > night.START + 8.0 or h < night.FINISH - 6.0:
			continue
		var long: float = lerpf(3.0, 7.0, c)
		var from: Vector2 = Vector2(night.centre(h + long) + (b - 0.5) * 13.0, h + long)
		var to: Vector2 = Vector2(night.centre(h) + (b - 0.5) * 13.0, h)
		var mid: Vector2 = offset_to(flight, (from + to) * 0.5)
		var along: Vector2 = (to - from) * Vector2(1.0, -1.0)
		var faint: float = (0.22 + 0.25 * c) * clampf((TALL * 0.5 - absf(h - flight.height)) / 10.0, 0.0, 1.0)
		draw_set_transform(mid, along.angle(), Vector2.ONE)
		draw_texture_rect(puff, Rect2(-long * T.UNIT * 0.5, -8.0, long * T.UNIT, 16.0), false, Color(0.93, 0.97, 1.0, faint))
		draw_texture_rect(puff, Rect2(-long * T.UNIT * 0.4, -1.5, long * T.UNIT * 0.8, 3.0), false, Color(1.0, 1.0, 1.0, faint * 1.5))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_night() -> void:
	_draw_draught()
	_draw_shut_light()
	if night == null or night.vender == Vector2.INF:
		return
	var v: Vector2 = offset_to(flight, night.vender)
	if absf(v.y) < 2800.0:
		var list: float = -0.10 if night.crippled else 0.0
		if night.crippled:
			# Smoke, where his propeller was.
			var smoke: Texture2D = preload("res://ship.gd").soft_puff()
			for i: int in 22:
				var age: float = fposmod(_t * 0.16 + float(i) / 22.0, 1.0)
				var big: float = lerpf(70.0, 290.0, age)
				var puff_at: Vector2 = v + Vector2(VENDER_SIZE.x * 0.44 + 170.0 * age, 120.0 - 330.0 * age + sin(age * 9.0 + float(i)) * 14.0)
				draw_texture_rect(smoke, Rect2(puff_at - Vector2(big, big) * 0.5, Vector2(big, big)), false, Color(0.13, 0.10, 0.14, (1.0 - age) * minf(1.0, age * 8.0)))
		draw_set_transform(v + Vector2(0, sin(_t * 0.8) * 7.0), list + sin(_t * 0.6) * 0.012, Vector2(-1.0, 1.0))
		draw_texture_rect(VENDER_PIC, Rect2(-VENDER_SIZE * 0.5, VENDER_SIZE), false, FAR)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_chase() -> void:
	if chase == null:
		return
	if chase.vender != Vector2.INF:
		# Where he is in the race is where his bow is.
		var v: Vector2 = offset_to(flight, chase.vender) - Vector2(VENDER_SIZE.x * 0.5 * chase.way, 0.0)
		if absf(v.x) < 4200.0 and absf(v.y) < 2800.0:
			draw_set_transform(v + Vector2(0, sin(_t * 0.8) * 7.0), -0.02 * chase.way + sin(_t * 0.6) * 0.012, Vector2(chase.way, 1.0))
			draw_texture_rect(VENDER_PIC, Rect2(-VENDER_SIZE * 0.5, VENDER_SIZE), false, FAR)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var k: Vector2 = offset_to(flight, chase.at)
	if absf(k.x) > 4200.0 or absf(k.y) > 2800.0:
		return
	var turn: float = chase.way * 0.55 + sin(_t * 2.6) * 0.2
	var foot: Vector2 = k + Vector2(0, 20.0).rotated(turn)
	# Its tail streams out behind it.
	var last: Vector2 = foot
	for i: int in chase.tail * 4:
		var far: float = float(i + 1) * 5.5
		var p: Vector2 = foot + Vector2(-chase.way * far * 0.94, 6.0 + far * 0.18 + sin(_t * 7.0 - far * 0.09) * minf(9.0, far * 0.16))
		draw_line(last, p, Color("3a2430"), 2.0)
		if i % 4 == 3:
			draw_set_transform(p, (p - last).angle(), Vector2.ONE * 0.62)
			draw_texture(BOW_PIC, -BOW_PIC.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		last = p
	# A warm glow behind it, that closes in on it as you get hold of it.
	var got: float = clampf(chase.held / chase.HOLD, 0.0, 1.0)
	var puff: Texture2D = preload("res://ship.gd").soft_puff()
	draw_texture_rect(puff, Rect2(k - Vector2(70, 70), Vector2(140, 140)), false, Color(1.0, 0.88, 0.55, 0.28 + 0.5 * got))
	draw_set_transform(k, turn, Vector2.ONE * 0.32)
	draw_texture(KITE_PIC, -KITE_PIC.get_size() * 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- Under the fire: lumps of burning ice falling in streams through the dark ---

const Planet := preload("res://planet.gd")
const STONE_FALL := 15.0         # Units a second.
const STONE_SPAN := 80.0         # The pattern of stones repeats this often on the way down.
static var _stones: Array[Texture2D] = []
## Where each stone is in its stream: how far down the pattern, how far across, and how near it is.
static var _strewn: Array[Vector3] = []

func _draw_streams() -> void:
	if flight.storm.hush > 0.9:
		return
	if flight.height > Planet.STREAM_TOP + 55.0:
		return
	if _stones.is_empty():
		for i: int in 3:
			_stones.append(load("res://pictures/things/fire_ice_%d.png" % (i + 1)))
		_strew()
	for s: Storm.Stream in flight.storm.streams:
		var across: float = Storm.gap(flight.x, s.x)
		if absf(across) > s.half + 75.0:
			continue
		# A faint shaft of light where they're thickest, so you can see one coming.
		var from: float = minf(flight.height + 45.0, Planet.STREAM_TOP)
		var glow: PackedVector2Array = PackedVector2Array()
		var tints: PackedColorArray = PackedColorArray()
		var order: PackedInt32Array = PackedInt32Array()
		const STEPS := 14
		for k: int in STEPS + 1:
			var h: float = lerpf(from, flight.height - 45.0, float(k) / float(STEPS))
			var mid: float = across + flight.storm.stream_bend(s, h)
			var a: float = 0.13 * s.rich * clampf((Planet.STREAM_TOP - h) / 14.0, 0.0, 1.0) * (1.0 - Planet.core(h))
			for side: float in [-1.0, 0.0, 1.0]:
				glow.append(Vector2(mid + side * s.half, flight.height - h) * T.UNIT)
				tints.append(Color(0.42, 0.72, 1.0, a if side == 0.0 else 0.0))
			if k > 0:
				var n: int = k * 3
				order.append_array(PackedInt32Array([n - 3, n - 2, n, n - 2, n + 1, n, n - 2, n - 1, n + 1, n - 1, n + 2, n + 1]))
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, glow, tints)
		var many: int = mini(_strewn.size(), int(120.0 * s.rich * s.half / 9.0))
		for i: int in many:
			var near: float = _strewn[i].z
			var fall: float = flight.storm.time * STONE_FALL * lerpf(0.65, 1.15, near)
			var h: float = flight.height - 40.0 + fposmod(_strewn[i].x * STONE_SPAN - fall - flight.height, STONE_SPAN)
			var fade: float = clampf((Planet.STREAM_TOP - h) / 8.0, 0.0, 1.0) * (1.0 - Planet.core(h))
			if fade <= 0.0:
				continue
			# Thickest in the middle.
			var off: float = _strewn[i].y * s.half
			var at: Vector2 = Vector2(across + flight.storm.stream_bend(s, h) + off, flight.height - h) * T.UNIT
			var big: float = lerpf(16.0, 54.0, near * near)
			var stone: Texture2D = _stones[i % 3]
			var tall: float = big * float(stone.get_height()) / float(stone.get_width())
			# They rock as they fall, with their flames streaming up behind them, and the flames light them.
			var burn: float = 1.25 + 0.25 * sin(_t * 9.0 + float(i) * 2.4)
			var lit: float = fade * lerpf(0.5, 1.0, near)
			draw_set_transform(at, sin(_t * (1.0 + near) + float(i)) * 0.25, Vector2.ONE)
			draw_texture_rect(Ship.soft_puff(), Rect2(-big * 1.3, -big * 1.7, big * 2.6, big * 2.6), false, Color(0.35, 0.5, 1.0, 0.16 * lit * burn))
			draw_texture_rect(stone, Rect2(-big * 0.5, big * 0.5 - tall, big, tall), false, Color(burn * 1.35, burn * 1.25, burn * 0.95, lit))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _strew() -> void:
	if not _strewn.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in 300:
		_strewn.append(Vector3(rng.randf(), rng.randf() + rng.randf() - 1.0, rng.randf()))


# --- At the core: diamonds, coming down slowly and turning over as they fall ---

const GEMS := 170
const GEM_FALL := 4.5            # Units a second.
const GEM_WIDE := 110.0          # The pattern of them repeats this far along.
static var _gems: Array[Texture2D] = []

func _draw_gems() -> void:
	if Planet.core(flight.height - 30.0) <= 0.0:
		return
	if _gems.is_empty():
		for i: int in 3:
			_gems.append(load("res://pictures/things/diamond_%d.png" % (i + 1)))
	_strew()
	for i: int in GEMS:
		var near: float = _strewn[i].z
		var h: float = flight.height - 40.0 + fposmod(_strewn[i].x * STONE_SPAN - flight.storm.time * GEM_FALL * lerpf(0.6, 1.3, near) - flight.height, STONE_SPAN)
		var fade: float = Planet.core(h)
		if fade <= 0.0:
			continue
		var along: float = fposmod(_strewn[(i * 7 + 3) % _strewn.size()].x * GEM_WIDE - flight.x, GEM_WIDE) - GEM_WIDE * 0.5
		var big: float = lerpf(8.0, 19.0, near * near)
		var gem: Texture2D = _gems[i % 3]
		var tall: float = big * float(gem.get_height()) / float(gem.get_width())
		var turn: float = _t * lerpf(0.5, 1.3, near) + float(i) * 1.7
		# Each one flashes as it comes round to the light.
		var flash: float = pow(maxf(0.0, sin(turn * 2.0)), 12.0)
		var shade: float = lerpf(0.86, 1.0, near) + 0.5 * flash
		draw_set_transform(Vector2(along, flight.height - h) * T.UNIT, sin(turn * 0.6) * 0.7, Vector2(0.45 + 0.55 * absf(cos(turn)), 1.0))
		draw_texture_rect(gem, Rect2(-big * 0.5, -tall * 0.5, big, tall), false, Color(shade, shade, shade, fade * lerpf(0.55, 1.0, near)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_currents() -> void:
	for c: Storm.Current in flight.storm.currents:
		_draw_current(c)


func _draw_current(c: Storm.Current) -> void:
	var middle: float = Storm.gap(flight.x, c.x)
	if absf(middle) > c.half + 85.0 or absf(flight.height - c.h) > 70.0:
		return
	var steps: int = 48
	var rich: float = clampf(c.heat / 5.8, 0.3, 1.0)
	# One wide strip. The shader is told how thick the current really is at each point, and fades out from there.
	var pts: PackedVector2Array = PackedVector2Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var order: PackedInt32Array = PackedInt32Array()
	for i: int in steps + 1:
		var along: float = lerpf(-c.half, c.half, float(i) / float(steps))
		var y: float = (flight.height - flight.storm.current_height(c, along)) * T.UNIT
		var thick: float = flight.storm.current_thickness(c, along)
		var reach: float = thick * 2.6 + 1.5
		var px: float = (middle + along) * T.UNIT
		var info: Color = Color(rich, 0.5 + 0.5 * signf(c.drift), thick / 16.0, 1.0)
		pts.append(Vector2(px, y - reach * T.UNIT))
		pts.append(Vector2(px, y + reach * T.UNIT))
		uvs.append(Vector2(along + c.phase * 37.0, -reach))
		uvs.append(Vector2(along + c.phase * 37.0, reach))
		cols.append(info)
		cols.append(info)
		if i > 0:
			order.append_array(PackedInt32Array([i * 2 - 2, i * 2 - 1, i * 2, i * 2 - 1, i * 2 + 1, i * 2]))
	RenderingServer.canvas_item_add_triangle_array(_vapor.get_canvas_item(), order, pts, cols, uvs)


# --- Rough patches: dark knots of cloud that turn slowly, lit from inside by lightning ---

func _draw_patches() -> void:
	_draw_shaft()
	_draw_shutting()
	for p: Storm.Patch in flight.storm.patches:
		_draw_patch(p)


## How bright a patch's lightning is right now, and which way each bolt points.
func _lightning(p: Storm.Patch, near: float) -> Array[Vector2]:
	var bolts: Array[Vector2] = []
	for k: int in 3:
		var beat: float = fmod(_t * (0.8 + near) + float(k) * 0.37 + p.phase, 1.0)
		if beat <= 0.28:
			bolts.append(Vector2(floorf(_t * (0.8 + near) + float(k) * 0.37 + p.phase) * 2.1 + float(k) * 2.0, 1.0 - beat * 3.0))
	return bolts


func _patch_at(p: Storm.Patch) -> Vector2:
	return Vector2(Storm.gap(flight.x, p.x), flight.height - p.h) * T.UNIT


func _draw_patch(p: Storm.Patch) -> void:
	var at: Vector2 = _patch_at(p)
	if absf(at.x) > 3400.0 or absf(at.y) > 2300.0:
		return
	var r: float = p.r * T.UNIT
	var near: float = clampf(1.0 - (at.length() - r - 500.0) / 900.0, 0.0, 1.0)
	var flash: float = 0.0
	for b: Vector2 in _lightning(p, near):
		flash = maxf(flash, b.y)
	var wide: float = 1.4
	var pts: PackedVector2Array = PackedVector2Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		pts.append(at + corner * r * wide)
		uvs.append(corner * wide)
	var info: Color = Color(fmod(p.phase * 0.137, 1.0), near, flash, 1.0)
	RenderingServer.canvas_item_add_triangle_array(_heads.get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]), pts, PackedColorArray([info, info, info, info]), uvs)


## The bolt that hits the ship, and the static before it. Both are Sprite Fusion's pixel lightning, the same as the
## bolts in the sky (effects/pixelfx.gd).
func _draw_strike() -> void:
	const PX := 3.0
	if flight.charge > 0.3:
		# Small arcs snapping round the rigging, more of them and longer as the charge builds.
		var live: float = (flight.charge - 0.3) / 0.7
		var tick: int = int(_t * 16.0)
		for k: int in 1 + int(live * 5.0):
			if PixelFx.rnd(tick, k) > 0.25 + 0.6 * live:
				continue
			_rng.seed = tick * 31 + k
			var a: Vector2 = Vector2(lerpf(-300.0, 300.0, PixelFx.rnd(tick, k + 20)), lerpf(-360.0, -60.0, PixelFx.rnd(tick, k + 40)))
			var b: Vector2 = a + Vector2.from_angle(PixelFx.rnd(tick, k + 60) * TAU) * (30.0 + 70.0 * live)
			PixelFx.draw_bolt(self, PixelFx.bolt(_rng, a / PX, b / PX, 0.4, 0.2, 0.5), Vector2.ZERO, PX, 0.4)
	if _strike_left <= 0.0:
		return
	var from: Vector2 = Vector2(Storm.gap(flight.x, _strike_from.x), flight.height - _strike_from.y) * T.UNIT
	var k: float = _strike_left / 0.32
	if _strike_left > 0.16 and _strike_left < 0.21:
		k *= 0.3
	_rng.seed = int(_strike_seed * 1000.0)
	# With a rod fitted the bolt goes to its tip. Without one it lands amidships.
	var to: Vector2 = Vector2(0, -220)
	if flight.fitted.has("rod") and Ship.ROD_AT.x < 80000.0:
		to = Ship.ROD_AT + Vector2(0, -168.0 * Ship.PROP_SCALE)
	if _strike_to != Vector2.INF:
		to = _strike_to
	PixelFx.draw_bolt(self, PixelFx.bolt(_rng, from / PX, to / PX, 0.22, 0.5), Vector2.ZERO, PX, k)


## Thin, forked lightning inside each patch. It flickers more when you're close.
func _draw_bolts() -> void:
	for p: Storm.Patch in flight.storm.patches:
		var at: Vector2 = _patch_at(p)
		if absf(at.x) > 3400.0 or absf(at.y) > 2300.0:
			continue
		var r: float = p.r * T.UNIT
		var near: float = clampf(1.0 - (at.length() - r - 500.0) / 900.0, 0.0, 1.0)
		for b: Vector2 in _lightning(p, near):
			var bolt: PackedVector2Array = PackedVector2Array()
			for i: int in 9:
				var q: float = 0.08 + 0.72 * float(i) / 8.0
				var kink: float = sin(b.x * 7.3 + float(i) * 2.4) * 0.22 + sin(b.x * 3.1 + float(i) * 5.7) * 0.12
				bolt.append(at + Vector2.from_angle(b.x + kink * (1.0 - q * 0.5)) * r * q)
			draw_polyline(bolt, Color("b9b4ff", 0.22 * b.y), 16.0)
			draw_polyline(bolt, Color("fffbe6", b.y), 3.0)
			var fork: PackedVector2Array = PackedVector2Array([bolt[4], bolt[4] + Vector2.from_angle(b.x + 0.7) * r * 0.16, bolt[4] + Vector2.from_angle(b.x + 0.45) * r * 0.3])
			draw_polyline(fork, Color("fffbe6", b.y * 0.8), 2.0)


# --- The wrecks ---

## Shows where the wreck needs to be. The marks turn solid when you're close enough and slow enough.
func _draw_winch_reach() -> void:
	var r: Rect2 = Flight.WINCH_REACH
	var a: float = show_winch_reach * (1.0 if wreck_ready else 0.8)
	var col: Color = Color(Color("e9b84e") if wreck_ready else Color("efe3c6"), a * (1.0 if wreck_ready else 0.7))
	for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var in_x: float = signf(r.get_center().x - corner.x)
		var in_y: float = signf(r.get_center().y - corner.y)
		for d: Vector2 in [Vector2(in_x, 0), Vector2(0, in_y)]:
			draw_line(corner - d * 5.0, corner + d * 78.0, Color(DARK, a * 0.6), 11.0)
			draw_line(corner - d * 2.5, corner + d * 75.0, col, 5.0)
	if wreck_ready:
		var ring: Vector2 = boiler_spot(flight) + Vector2(0, -45)
		draw_arc(ring, 84.0, 0.0, TAU, 48, Color(DARK, a * 0.5), 8.0)
		draw_arc(ring, 84.0, 0.0, TAU, 48, col, 3.5)


## The same crates you bring aboard.
func _draw_salvage(i: int) -> void:
	_draw_left(World.place() if World.open else {}, World.salvage()[i], i, offset_to(flight, World.at()))


## One thing left on a wreck whose middle is at "at". A room that's still part of her is drawn with her instead.
func _draw_left(p: Dictionary, row: Array, i: int, at: Vector2) -> void:
	if Wrecks.Horizon.here(p):
		return
	var spot: Vector2 = at + Vector2(float(row[1]), -14.0)
	var below: Dictionary = Wrecks.below(p)
	if below.get("i", -1) == i:
		if not below["cut"]:
			return
		spot = at + Vector2(float(below["x"]), Wrecks.FLOOR_BELOW)
	var kind: int = Crate.Kind.get(String(row[0]).to_upper())
	var size: Vector2 = Crate.size_for(kind, _module_tag(row))
	Crate.draw_box(self, kind, int(Crate.INSIDE.get(kind, {}).get("scrap", 0)), spot - Vector2(0, size.y * 0.5), 0.0, false, false, _module_tag(row))


## A module's tag from its row on a wreck: ["module", where, room, class], bolted in until it's been cut.
static func _module_tag(row: Array) -> String:
	if row.size() < 4:
		return ""
	return preload("res://modules.gd").tag(String(row[2]), String(row[3]), not (row.size() > 4 and String(row[4]) == "cut"))


func _tint(c: Color, m: Color) -> Color:
	return Color(c.r, c.g, c.b, c.a * m.a)


static var _wreck_picture: Texture2D = null
static var _raft_picture: Texture2D = null
static var _flagship_picture: Texture2D = null


## Where the flagship's masthead lamp hangs from the place you stop at, so your ship lies beside her and not across her.
const FLAGSHIP_OFF := Vector2(900.0, -70.0)


## The flagship Ardent Lamp, moored at the bottom of the storm. The Deep Light is the lamp at her masthead.
func _draw_flagship(light: Vector2) -> void:
	if _flagship_picture == null and ResourceLoader.exists("res://pictures/flagship.png"):
		_flagship_picture = load("res://pictures/flagship.png")
	if _flagship_picture == null or absf(light.x) > 4200.0 or absf(light.y) > 2800.0:
		return
	draw_set_transform(light + FLAGSHIP_OFF + Vector2(0, sin(_t * 0.5) * 4.0), sin(_t * 0.3) * 0.01, Vector2.ONE)
	draw_texture_rect(_flagship_picture, Rect2(-454.0, -58.0, 900.0, 611.0), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
## Things moored behind your ship are a little paler and bluer than she is, so she stands in front of them.
const FAR := Color(0.84, 0.87, 0.95)
## Where the rafts moor beside the Deep Light once they've come down, from the light, in pixels.
const RAFT_HOME: Array[Vector2] = [Vector2(-760, -150), Vector2(-1380, -30)]


## The rafts: families moored together in the calm air. Each floats where it is until you've told it to come down.
## After that it has cast off, and it's waiting beside the Deep Light.
## The painted part of each pocket, on its own shader layer.
func _draw_pocket_clouds() -> void:
	if flight.storm.grid != null:
		return   # The grid draws the sweet air itself.
	for k: Storm.Pocket in flight.storm.pockets:
		var c: Vector2 = Vector2(Storm.gap(flight.x, k.x), flight.height - k.h) * T.UNIT
		var r: float = k.r * T.UNIT
		if absf(c.x) > 3400.0 + r or absf(c.y) > 2400.0 + r:
			continue
		var pts: PackedVector2Array = PackedVector2Array()
		var uvs: PackedVector2Array = PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			pts.append(c + corner * r * 1.5)
			uvs.append(corner * 1.5)
		var info: Color = Color(fmod(k.phase * 0.137, 1.0), clampf(k.air / 18.0, 0.0, 1.0), 0.0, 1.0)
		RenderingServer.canvas_item_add_triangle_array(_airs.get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]), pts, PackedColorArray([info, info, info, info]), uvs)


## Oxygen pockets: a pale, soft bloom in the cloud with bubbles of good air rising through it.
func _draw_pockets() -> void:
	for k: Storm.Pocket in flight.storm.pockets:
		var c: Vector2 = Vector2(Storm.gap(flight.x, k.x), flight.height - k.h) * T.UNIT
		var r: float = k.r * T.UNIT
		if absf(c.x) > 3400.0 + r or absf(c.y) > 2400.0 + r:
			continue
		var rich: float = clampf(k.air / 18.0, 0.4, 1.0)
		# Bubbles of good air rising through it and bursting at the top: Sprite Fusion's bubbles (effects/pixelfx.gd).
		for b: int in 22:
			var s1: float = PixelFx.rnd(b, int(k.phase * 10.0))
			var s2: float = PixelFx.rnd(b, int(k.phase * 10.0) + 50)
			var size: float = 0.6 + 2.8 * s2 * s2
			var life: float = fposmod(_t * (0.09 + 0.05 * size / 3.4) + s1 * 7.0, 1.15)
			var bx: float = (s1 * 2.0 - 1.0) * r * 0.7
			var half: float = sqrt(maxf(0.0, 1.0 - pow(bx / r, 2.0))) * r * 0.85
			var top: Vector2 = c + Vector2(bx, -half)
			if life > 1.0:
				PixelFx.pop(self, top, size, 3.0, (life - 1.0) / 0.15)
				continue
			var sway: float = sin(_t * (4.0 + 2.0 / size) * 0.5 + float(b)) * (1.0 + size * 1.6) * 3.0
			var at: Vector2 = c + Vector2(bx + sway, half - 2.0 * half * life)
			PixelFx.bubble(self, at, size + 0.6 * life, 3.0, minf(1.0, life * 6.0))


func _draw_rafts() -> void:
	if _raft_picture == null and ResourceLoader.exists("res://pictures/raft.png"):
		_raft_picture = load("res://pictures/raft.png")
	if _raft_picture == null:
		return
	if World.open:
		# In the open sky each raft floats where it's moored, just off your bow when you stop at it.
		var n: int = 0
		for r: Dictionary in preload("res://open_sky.gd").RAFTS:
			var spot: Vector2 = offset_to(flight, Vector2(r["at"][0], r["at"][1])) + Vector2(maxf(400.0, Ship.DECK_RIGHT + 380.0), 20)
			n += 1
			if absf(spot.x) > 4200.0 or absf(spot.y) > 2800.0:
				continue
			var flip: float = -1.0 if r.get("flip", false) else 1.0
			draw_set_transform(spot + Vector2(0, sin(_t * 0.6 + float(n) * 2.0) * 5.0), sin(_t * 0.35 + float(n)) * 0.015, Vector2(flip, 1.0))
			draw_texture_rect(_raft_picture, Rect2(-330.0, -262.0, 660.0, 412.0), false, FAR)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var rafts: Array[int] = World.stations()
	for n: int in rafts.size():
		# A raft floats off your bow when you stop beside it, not behind your own ship.
		var at: Vector2 = offset_to(flight, World.SIDES[rafts[n]]["at"]) + Vector2(maxf(400.0, Ship.DECK_RIGHT + 380.0), 20)
		if World.told.has(rafts[n]):
			at = offset_to(flight, World.PLACES[World.PLACES.size() - 1]["at"]) + RAFT_HOME[n % RAFT_HOME.size()]
		if absf(at.x) > 4200.0 or absf(at.y) > 2800.0:
			continue
		draw_set_transform(at + Vector2(0, sin(_t * 0.6 + float(n) * 2.0) * 5.0), sin(_t * 0.35 + float(n)) * 0.015, Vector2.ONE)
		draw_texture_rect(_raft_picture, Rect2(-330.0, -262.0, 660.0, 412.0), false, FAR)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)



## The open sky's other wrecks, the ones the beacon isn't on: each where she lies, with her crates still on deck.
func _draw_other_wrecks() -> void:
	if not World.open:
		return
	for p: Dictionary in World.live:
		if int(p["id"]) == World.target:
			continue
		var at: Vector2 = offset_to(flight, p["at"])
		if absf(at.x) > 4200.0 or absf(at.y) > 2800.0:
			continue
		draw_set_transform(at + Vector2(0, sin(_t * 0.7 + float(p["id"])) * 4.0), sin(_t * 0.4 + float(p["id"])) * 0.02, Vector2.ONE)
		_draw_wreck(p.get("island", false))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for i: Variant in p["left"]:
			_draw_left(p, p["salvage"][int(i)], int(i), at)


func _draw_wreck(island: bool = false) -> void:
	if island:
		if WreckDeck._island == null:
			WreckDeck._island = load("res://pictures/island.png")
		draw_texture_rect(WreckDeck._island, WreckDeck.ISLAND_PICTURE, false)
		return
	if World.open:
		return   # _place_wrecks has her.
	if _wreck_picture == null and ResourceLoader.exists("res://pictures/wreck.png"):
		_wreck_picture = load("res://pictures/wreck.png")
	if _wreck_picture != null:
		# The painted wreck. Its deck sits where the salvage crates stand.
		draw_texture_rect(_wreck_picture, Rect2(-309.0, -190.0, 559.5, 379.5), false)
		return
	var m: Color = Color.WHITE
	var hull: PackedVector2Array = PackedVector2Array([
		Vector2(-170, -14), Vector2(120, -14), Vector2(160, -60), Vector2(190, -50), Vector2(150, 60),
		Vector2(60, 100), Vector2(-60, 92), Vector2(-130, 50)])
	var edge: PackedVector2Array = hull.duplicate()
	edge.append(hull[0])
	draw_line(Vector2(40, -14), Vector2(10, -190), _tint(DARK, m), 12.0)
	draw_line(Vector2(40, -14), Vector2(10, -190), _tint(Color("7a6257"), m), 7.0)
	draw_line(Vector2(10, -190), Vector2(95, -120), _tint(DARK, m), 8.0)
	draw_line(Vector2(10, -190), Vector2(95, -120), _tint(Color("7a6257"), m), 4.0)
	# What's left of its balloon
	var rag: PackedVector2Array = PackedVector2Array([
		Vector2(-60, -240), Vector2(10, -275), Vector2(80, -245), Vector2(70, -190 + sin(_t * 2.0) * 6.0),
		Vector2(40, -215), Vector2(15, -180 + sin(_t * 2.4) * 8.0), Vector2(-25, -212)])
	draw_colored_polygon(rag, _tint(Color("6f7f94"), m))
	var rag_edge: PackedVector2Array = rag.duplicate()
	rag_edge.append(rag[0])
	draw_polyline(rag_edge, _tint(DARK, m), 4.0)
	draw_colored_polygon(hull, _tint(Color("6a5a63"), m))
	draw_polyline(edge, _tint(DARK, m), 5.0)
	for h: Vector3 in [Vector3(-60, 35, 20), Vector3(40, 40, 26), Vector3(105, 5, 14)]:
		draw_circle(Vector2(h.x, h.y), h.z, _tint(Color("2d2231"), m))
	for k: int in 3:
		draw_line(Vector2(-120 + 70 * k, 0), Vector2(-100 + 60 * k, 60), _tint(Color("4b3d48"), m), 3.0)


## The next wreck is a long way off, so it only shows as a small shape in the sky. Its tank is what you notice.
## It sits where the beacon points: up and to the right.
func _draw_next_far_away() -> void:
	var clear: float = next_seen * clampf(1.0 - flight.in_storm() * 5.0, 0.0, 1.0)
	if clear <= 0.0:
		return
	var away: Vector2 = offset_to(flight, World.next_at())
	var at: Vector2 = Vector2(clampf(away.x * 0.05, -900.0, 620.0), -440.0 + clampf(away.y * 0.2, -60.0, 420.0))
	if World.next_place()["kind"] == World.LIGHT:
		var glow: float = 0.75 + 0.25 * sin(_t * 1.3)
		for k: int in 5:
			draw_circle(at + Vector2(0, 240), 150.0 - 26.0 * float(k), Color(1.0, 0.78, 0.45, 0.09 * clear * glow))
		return
	# A long way off she's the painted wreck, small and hazed by the air between, with one lamp still winking.
	if _wreck_picture == null and ResourceLoader.exists("res://pictures/wreck.png"):
		_wreck_picture = load("res://pictures/wreck.png")
	draw_set_transform(at + Vector2(0, sin(_t * 0.6) * 5.0), -0.04, Vector2(0.62, 0.62))
	if _wreck_picture != null:
		draw_texture_rect(_wreck_picture, Rect2(-309.0, -190.0, 559.5, 379.5), false, Color(0.72, 0.80, 0.94, 0.82 * clear))
	var wink: float = 0.5 + 0.5 * sin(_t * 1.7)
	var lamp: Texture2D = Ship.soft_puff()
	draw_texture_rect(lamp, Rect2(Vector2(60, -70) - Vector2(46, 46), Vector2(92, 92)), false, Color(1.0, 0.86, 0.55, (0.25 + 0.45 * wink) * clear))
	draw_texture_rect(lamp, Rect2(Vector2(60, -70) - Vector2(14, 14), Vector2(28, 28)), false, Color(1.0, 0.96, 0.82, (0.5 + 0.5 * wink) * clear))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The Deep Light: a warm glow at the bottom of the storm, with a ship moored in it. You only have to reach it.
func _draw_light(w: Vector2) -> void:
	if absf(w.x) > 5200.0 or absf(w.y) > 3600.0:
		return
	var glow: float = 0.8 + 0.2 * sin(_t * 1.1)
	if _flagship_picture != null:
		# The painted flagship carries the lamp, so only its light is added, where her masthead is.
		var lamp: Vector2 = w + FLAGSHIP_OFF + Vector2(0, sin(_t * 0.5) * 4.0)
		for k: int in 7:
			draw_circle(lamp, 760.0 - 100.0 * float(k), Color(1.0, 0.74, 0.4, 0.07 * glow))
		draw_circle(lamp, 64.0 + 8.0 * sin(_t * 2.0), Color(1.0, 0.8, 0.45, 0.3))
		draw_circle(lamp, 34.0 + 5.0 * sin(_t * 2.0), Color(1.0, 0.86, 0.55, 0.5))
		draw_circle(lamp, 15.0, Color(1.0, 0.97, 0.85, 0.95))
		return
	for k: int in 7:
		draw_circle(w, 760.0 - 100.0 * float(k), Color(1.0, 0.74, 0.4, 0.07 * glow))
	draw_set_transform(w + Vector2(0, sin(_t * 0.5) * 6.0), 0.0, Vector2(1.5, 1.5))
	var body: PackedVector2Array = PackedVector2Array([
		Vector2(-230, -20), Vector2(210, -20), Vector2(170, 70), Vector2(-180, 70)])
	var edge: PackedVector2Array = body.duplicate()
	edge.append(body[0])
	draw_colored_polygon(body, Color("5a4a52"))
	draw_polyline(edge, DARK, 5.0)
	for bx: float in [-140.0, 0.0, 140.0]:
		draw_line(Vector2(bx, -20), Vector2(bx, -150), DARK, 5.0)
		draw_circle(Vector2(bx, -210), 74.0, DARK)
		draw_circle(Vector2(bx, -210), 69.0, Color("d9b98a"))
	for p: Vector2 in [Vector2(-150, 20), Vector2(-90, 20), Vector2(-30, 20), Vector2(30, 20), Vector2(90, 20), Vector2(150, 20)]:
		draw_rect(Rect2(p - Vector2(9, 12), Vector2(18, 24)), Color("ffe9a0", 0.7 + 0.3 * sin(_t * 1.7 + p.x)))
	# Her lamp, at the masthead.
	draw_line(Vector2(0, -280), Vector2(0, -350), DARK, 6.0)
	draw_circle(Vector2(0, -366), 26.0 + 4.0 * sin(_t * 2.0), Color("ffe9a0", 0.5))
	draw_circle(Vector2(0, -366), 14.0, Color("fff6d8"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The air on its grid: one picture of the whole storm's width, drawn three times side by side so it wraps.
func _draw_gas() -> void:
	var grid: RefCounted = flight.storm.grid
	if grid == null:
		return
	_gas_wait -= get_process_delta_time()
	if _gas_picture == null or _gas_wait <= 0.0:
		_gas_wait = 0.2
		var img: Image = grid.image()
		if _gas_picture == null:
			_gas_picture = ImageTexture.create_from_image(img)
			(_gas.material as ShaderMaterial).set_shader_parameter("cells", Vector2(img.get_width(), img.get_height()))
		else:
			_gas_picture.update(img)
	(_gas.material as ShaderMaterial).set_shader_parameter("foul", flight.storm.sky("foul", flight.x))
	var width: float = T.STORM_WIDTH
	var start: float = flight.x - fposmod(flight.x, width)
	var top: float = grid.BOTTOM + grid.CELL_H * float(grid.ROWS)
	for k: float in [-1.0, 0.0, 1.0]:
		var corner: Vector2 = offset_to(flight, Vector2(start + k * width, top))
		_gas.draw_texture_rect(_gas_picture, Rect2(corner, Vector2(width, grid.CELL_H * float(grid.ROWS)) * T.UNIT), false)

