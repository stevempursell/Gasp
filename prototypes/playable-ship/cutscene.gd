extends Node2D
## The short scenes the game plays with its own ship, city and people: arriving at Ember Reach, your first look at a hot
## current, and your first wreck. main.gd's play_scene() starts one. While one's on, nothing can hurt you, the gauges are put
## away, and holding the back button skips it.

const Ship := preload("res://ship.gd")
const StormView := preload("res://storm_view.gd")
const World := preload("res://world.gd")
const Storm := preload("res://storm.gd")
const LINER := preload("res://pictures/liner.png")
## How big the great ferry is, and where in her picture she touches the pier. About a hundred people would fit along her rail.
const LINER_SIZE := 1.35
const LINER_TOUCH := Vector2(1790.0, 505.0)
## Where the plank comes off her bow, and where it lands on the pier.
const PLANK_TOP := Vector2(-140.0, -76.0)
const PLANK_FOOT := Vector2(112.0, 0.0)
const STROLL := 82.0
const SKIP_HOLD := 0.7

signal over(scene: String)

var game: Node2D
var on: bool = false
var called: String = ""
## The ship hangs where she is while you look at something else.
var holds: bool = false
## The talking runs by itself, for a film.
var auto: bool = false
var zoom: float = 1.0
var look: Vector2 = Vector2.ZERO
var black: float = 0.0
var night: float = 0.0
var bars: float = 0.0
var card: String = ""
var card_shown: float = 0.0
var skipping: float = 0.0
var hint: float = 0.0
var skipped: bool = false
## Which music it wants: "title" for the grand one, or "" for whatever's playing.
var tune: String = ""

var _cam_from: Array = []
var _cam_to: Array = []
var _cam_t: float = 1.0
var _cam_secs: float = 1.0
var _black_to: float = 0.0
var _black_rate: float = 1.0
var _night_to: float = 0.0
var _kid_to: float = NAN
var _kid_speed: float = STROLL
var _kid: Vector2 = Vector2.ZERO
var _on_plank: bool = false
var _liner: Node2D
var _liner_at: Vector2 = Vector2.ZERO
var _plank: float = 0.0
var _walkers: Array[Dictionary] = []
var _t: float = 0.0


func _ready() -> void:
	z_index = 5
	_liner = Node2D.new()
	_liner.z_as_relative = false
	_liner.z_index = 1
	_liner.visible = false
	_liner.draw.connect(_draw_liner)
	add_child(_liner)


## Plays one, and says when it's over. The game has to be somewhere that suits it.
func play(scene: String) -> void:
	if on:
		return
	on = true
	called = scene
	skipped = false
	skipping = 0.0
	hint = 5.0
	black = 0.0
	_black_to = 0.0
	night = 0.0
	_night_to = 0.0
	card = ""
	zoom = game._zoom
	look = game._look
	_cam_t = 1.0
	game.hands.let_go()
	game.hands.target = null
	match scene:
		"opening":
			await _opening()
		"current":
			await _current()
		"wreck":
			await _wreck()
	on = false
	holds = false
	tune = ""
	card = ""
	black = 0.0
	night = 0.0
	over.emit(scene)


# --- What a scene can do ---

func _pause(secs: float) -> void:
	var t: float = 0.0
	while t < secs and not skipped:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


## Moves the view. In no time at all, it's a cut.
func _cam(to: Vector2, z: float, secs: float = 0.0) -> void:
	if secs <= 0.0:
		look = to
		zoom = z
		_cam_t = 1.0
		return
	_cam_from = [look, zoom]
	_cam_to = [to, z]
	_cam_secs = secs
	_cam_t = 0.0


func _fade(to: float, secs: float) -> void:
	_black_to = to
	_black_rate = 1.0 / maxf(0.01, secs)
	await _pause(secs + 0.05)


## Somewhere along the pier, in the game's own measure.
func _pier(x: float, y: float = 0.0) -> Vector2:
	return game._city.position + Vector2(x, y)


func _put_kid(x: float, face: float) -> void:
	_kid = Vector2(x, 0.0)
	_kid_to = NAN
	_on_plank = false
	game.player.facing = face
	game.player.modulate.a = 1.0
	_place_kid(0.0)


func _walk(x: float, speed: float = STROLL) -> void:
	_kid_to = x
	_kid_speed = speed


func _walked(x: float, speed: float = STROLL) -> void:
	_walk(x, speed)
	while not is_nan(_kid_to) and not skipped:
		await get_tree().physics_frame


## In at a door, or out of one.
func _door(inside: bool) -> void:
	game._sounds.play("knock", 0.25, 0.7)
	var t: float = 0.0
	while t < 0.45 and not skipped:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		game.player.modulate.a = clampf(1.0 - t / 0.4 if inside else t / 0.4, 0.0, 1.0)
	game.player.modulate.a = 0.0 if inside else 1.0


## Somebody says their piece. "cues" are things that happen as they get to a line.
func _say(key: String, cues: Dictionary = {}) -> void:
	if skipped or not game.start_talk(key):
		return
	var hud: Control = game.hud
	var at: int = -1
	var left: float = 0.0
	while not skipped and not hud.dialogue.is_empty() and hud.dialogue["key"] == key:
		if int(hud.dialogue["at"]) != at:
			at = int(hud.dialogue["at"])
			left = 1.9 + String(hud.dialogue["lines"][at]).length() * 0.056
			if cues.has(at):
				(cues[at] as Callable).call()
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
		if auto and left <= 0.0 and not hud.dialogue.is_empty():
			hud.next_box()


func _act(yes: bool) -> void:
	var p: RigidBody2D = game.player
	p.acting = yes
	p.act_speed = 0.0
	p.freeze = yes
	p.modulate.a = 1.0


## Your little ship and everything on her, out of the way or back again.
func _show_ship(yes: bool) -> void:
	game.ship.visible = yes
	game.mate.visible = yes
	game._fx.visible = yes
	for c: Node2D in game.crates:
		c.visible = yes and not c.gone()


# --- Arriving at Ember Reach ---

func _opening() -> void:
	var city: Node2D = game._city
	tune = "title"
	bars = 1.0
	black = 1.0
	_black_to = 1.0
	_act(true)
	_show_ship(false)
	game.player.visible = false
	city.greta_waits = false
	_liner.visible = true
	_plank = 0.0
	_liner_at = Vector2(-3300.0, -420.0)
	_put_kid(-600.0, 1.0)
	_cam(_pier(-2500.0, -520.0), 0.34)
	await _pause(0.6)
	# She comes in out of the west with all her lamps lit.
	_fade(0.0, 2.4)
	_cam(_pier(-250.0, -330.0), 0.42, 13.0)
	game._sounds.play("bell", 0.7, 0.55)
	var t: float = 0.0
	var rung: bool = false
	while t < 14.0 and not skipped:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var k: float = clampf(t / 14.0, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - k, 3.0)
		_liner_at = Vector2(lerpf(-3300.0, 0.0, e), lerpf(-420.0, 0.0, smoothstep(0.0, 0.92, k)))
		if t > 9.0 and not rung:
			rung = true
			game._sounds.play("bell", 0.7, 0.55)
	_liner_at = Vector2.ZERO
	if not skipped:
		game._sounds.play("thump", 0.6, 0.5)
		game._sounds.play("creak", 0.6, 0.6)
	await _pause(1.2)
	# Everybody gets off, and he's the last.
	await _fade(1.0, 0.5)
	_cam(_pier(20.0, -120.0), 1.35)
	_plank = 1.0
	_walkers.assign([
		{"who": 17, "x": 40.0, "v": 62.0}, {"who": 9, "x": -62.0, "v": 58.0}, {"who": 15, "x": -132.0, "v": 60.0}])
	_kid = Vector2(PLANK_TOP.x - 6.0, 0.0)
	_on_plank = true
	_place_kid(0.0)
	_fade(0.0, 0.6)
	await _pause(2.6)
	game.player.visible = true
	_cam(_pier(90.0, -95.0), 1.8, 4.5)
	await _walked(150.0, 66.0)
	_on_plank = false
	await _pause(0.7)
	# He stops and looks up at it all.
	_cam(_pier(760.0, -330.0), 0.72, 4.5)
	await _pause(6.0)
	await _fade(1.0, 0.7)
	_walkers.clear()

	# In and out of everywhere that'll have him.
	_liner.visible = false
	_put_kid(290.0, -1.0)
	_cam(_pier(260.0, -90.0), 1.75)
	_fade(0.0, 0.6)
	await _walked(200.0)
	await _door(true)
	await _pause(1.3)
	game.player.facing = 1.0
	await _door(false)
	_cam(_pier(500.0, -90.0), 1.75, 4.2)
	await _walked(520.0, 100.0)
	# Greta's at work in her yard. He watches for a bit, and she sees him watching.
	await _pause(1.6)
	await _fade(1.0, 0.5)
	_put_kid(1240.0, 1.0)
	_cam(_pier(1330.0, -95.0), 1.75)
	_fade(0.0, 0.5)
	await _walked(1350.0)
	await _door(true)
	await _pause(1.4)
	await _door(false)
	_cam(_pier(1450.0, -95.0), 1.75, 3.2)
	await _walked(1428.0)
	await _pause(1.4)
	await _fade(1.0, 0.6)
	# The end of the day, and a room for the night.
	night = 1.0
	_night_to = 1.0
	_put_kid(1590.0, 1.0)
	_cam(_pier(1650.0, -95.0), 1.6)
	_fade(0.0, 0.7)
	await _walked(1697.0, 70.0)
	await _door(true)
	await _pause(1.2)
	await _fade(1.0, 1.2)
	card = "A few days later"
	await _pause(2.6)
	card = ""
	await _pause(0.5)

	# Greta, on the pier, with something to show him.
	_night_to = 0.0
	night = 0.0
	_show_ship(true)
	city.greta_waits = true
	_put_kid(430.0, -1.0)
	_cam(_pier(235.0, -88.0), 1.85)
	_fade(0.0, 0.8)
	await _walked(city.GANGWAY + 46.0)
	_face_greta(1.0)
	await _pause(0.4)
	await _say("greta_deal", {
		2: func() -> void:
			_face_greta(-1.0)
			_cam(Vector2(20.0, -150.0), 1.0, 1.8),
		4: func() -> void:
			_face_greta(1.0)
			_cam(_pier(200.0, -88.0), 2.0, 1.6)})
	_done_opening()


## However it ended, this is how things stand afterwards.
func _done_opening() -> void:
	game._told["talk_greta_deal"] = true
	if not game.hud.dialogue.is_empty() and game.hud.dialogue["key"] == "greta_deal":
		game.hud.end_talk()
	_walkers.clear()
	_liner.visible = false
	_plank = 0.0
	_show_ship(true)
	game._city.greta_waits = true
	game.player.visible = true
	_put_kid(game._city.GANGWAY + 46.0, -1.0)
	_act(false)


func _face_greta(way: float) -> void:
	for f: Dictionary in game._city._folk:
		if f.get("stands", "") == "greta":
			f["face"] = way


# --- Your first look at a hot current ---

func _current() -> void:
	holds = true
	bars = 1.0
	var f: RefCounted = game.flight
	var best: Vector2 = Vector2.INF
	for c: Storm.Current in f.storm.currents:
		var to: Vector2 = StormView.offset_to(f, Vector2(f.x + Storm.gap(f.x, c.x), c.h))
		if best == Vector2.INF or to.length() < best.length():
			best = to
	if best == Vector2.INF:
		return
	var was: Array = [look, zoom]
	_cam(best * 0.5, 0.26, 2.6)
	await _pause(3.0)
	_cam(best, 0.5, 2.4)
	await _pause(3.6)
	_cam(was[0], was[1], 2.0)
	await _pause(2.0)


# --- Your first wreck ---

func _wreck() -> void:
	holds = true
	bars = 1.0
	_act(true)
	_kid = Vector2.INF
	var was: Array = [look, zoom]
	var there: Vector2 = Vector2.INF
	for c: Node2D in game._wreck_crates:
		if is_instance_valid(c) and not c.gone() and (there == Vector2.INF or game._wreck_crates[c] == World.key_crate()):
			there = c.position
	if there == Vector2.INF:
		there = Ship.DOCK
	_cam(Vector2(Ship.DOCK.x, -60.0), 0.72, 2.6)
	await _pause(3.2)
	_cam(there + Vector2(0, -50.0), 1.9, 2.6)
	await _pause(4.0)
	_cam(was[0], was[1], 1.8)
	await _pause(1.8)
	_act(false)


# --- Every frame ---

func _place_kid(speed: float) -> void:
	if _kid == Vector2.INF:
		return
	var y: float = 0.0
	if _on_plank:
		y = lerpf(PLANK_TOP.y, 0.0, clampf(inverse_lerp(PLANK_TOP.x, PLANK_FOOT.x, _kid.x), 0.0, 1.0))
	var p: RigidBody2D = game.player
	p.position = _pier(_kid.x, y - p.HALF)
	p.act_speed = speed


func _physics_process(dt: float) -> void:
	if not on:
		bars = maxf(0.0, bars - dt * 2.0)
		return
	var speed: float = 0.0
	if not is_nan(_kid_to):
		var way: float = signf(_kid_to - _kid.x)
		game.player.facing = way if way != 0.0 else game.player.facing
		_kid.x = move_toward(_kid.x, _kid_to, _kid_speed * dt)
		speed = way * _kid_speed
		if is_equal_approx(_kid.x, _kid_to):
			_kid_to = NAN
			speed = 0.0
	if game.player.acting:
		_place_kid(speed)
	for w: Dictionary in _walkers:
		w["x"] = float(w["x"]) + float(w["v"]) * dt


func _process(dt: float) -> void:
	_t += dt
	if not on:
		return
	if _cam_t < 1.0:
		_cam_t = minf(1.0, _cam_t + dt / _cam_secs)
		var e: float = _cam_t * _cam_t * _cam_t * (_cam_t * (_cam_t * 6.0 - 15.0) + 10.0)
		look = (_cam_from[0] as Vector2).lerp(_cam_to[0], e)
		zoom = float(_cam_from[1]) * pow(float(_cam_to[1]) / float(_cam_from[1]), e)
	black = move_toward(black, _black_to, dt * _black_rate)
	night = move_toward(night, _night_to, dt)
	card_shown = move_toward(card_shown, 1.0 if card != "" else 0.0, dt * 2.0)
	hint = maxf(0.0, hint - dt)
	if Input.is_action_pressed("ui_cancel"):
		hint = 2.0
		skipping += dt / SKIP_HOLD
		if skipping >= 1.0:
			skipped = true
	else:
		skipping = 0.0
	_liner.position = _pier(0.0) + _liner_at + Vector2(0.0, sin(_t * 0.8) * 5.0 * clampf(-_liner_at.x / 300.0, 0.0, 1.0))
	_liner.queue_redraw()
	queue_redraw()


func _draw_liner() -> void:
	var size: Vector2 = LINER.get_size() * LINER_SIZE
	_liner.draw_texture_rect(LINER, Rect2(Vector2(-15.0, 0.0) - LINER_TOUCH * LINER_SIZE, size), false)


func _draw() -> void:
	if not on or not _liner.visible:
		return
	if _plank > 0.0:
		var a: Vector2 = _pier(PLANK_TOP.x, PLANK_TOP.y)
		var b: Vector2 = _pier(PLANK_FOOT.x, PLANK_FOOT.y)
		draw_line(a + Vector2(0, 5), b + Vector2(0, 5), Color("2a1d22"), 12.0)
		draw_line(a + Vector2(0, 4), b + Vector2(0, 4), Color("8a6a4a"), 8.0)
		draw_line(a + Vector2(0, 1.5), b + Vector2(0, 1.5), Color("b08a5e"), 2.5)
		for i: int in 5:
			var foot: Vector2 = a.lerp(b, 0.04 + 0.23 * float(i))
			draw_line(foot + Vector2(0, 4), foot + Vector2(0, -34), Color("2a1d22"), 6.0)
			draw_line(foot + Vector2(0, 4), foot + Vector2(0, -33), Color("7a5a40"), 3.0)
			if i < 4:
				var next: Vector2 = a.lerp(b, 0.27 + 0.23 * float(i))
				var mid: Vector2 = (foot + next) * 0.5 + Vector2(0, -24.0)
				draw_polyline(PackedVector2Array([foot + Vector2(0, -32), mid, next + Vector2(0, -32)]), Color("2a1d22"), 4.0)
				draw_polyline(PackedVector2Array([foot + Vector2(0, -32), mid, next + Vector2(0, -32)]), Color("b89a6a"), 2.0)
	for w: Dictionary in _walkers:
		var x: float = w["x"]
		if x < PLANK_TOP.x:
			continue
		var y: float = lerpf(PLANK_TOP.y, 0.0, clampf(inverse_lerp(PLANK_TOP.x, PLANK_FOOT.x, x), 0.0, 1.0))
		game._city.draw_walker(self, int(w["who"]), _pier(x, y), 1.0, x)
