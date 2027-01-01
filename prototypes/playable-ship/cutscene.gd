extends Node2D
## The short scenes the game plays with its own ship, city and people: arriving at Ember Reach, your first look at a hot
## current, your first wreck, and the first time you tie up at each of the other cities. main.gd's play_scene() starts one. While one's on, nothing can hurt you, the gauges are put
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
## The ferry's passengers (art/travellers/make_travellers.py), and where they are on her decks: the stretch of deck they walk, in the
## painting's own pixels, how high their feet are in it, how fast they go, and how far through they start. No speed means they stand and look out.
const TRAVELLERS: Array[Texture2D] = [
	preload("res://pictures/city/traveller_0_walk.png"), preload("res://pictures/city/traveller_1_walk.png"),
	preload("res://pictures/city/traveller_2_walk.png"), preload("res://pictures/city/traveller_3_walk.png"),
	preload("res://pictures/city/traveller_4_walk.png"), preload("res://pictures/city/traveller_5_walk.png"),
	preload("res://pictures/city/traveller_6_walk.png"), preload("res://pictures/city/traveller_7_walk.png")]
const ON_DECK: Array[Dictionary] = [
	{"who": 7, "from": 300.0, "to": 300.0, "y": 446.0, "v": 0.0, "at": 0.00, "face": -1.0},
	{"who": 3, "from": 335.0, "to": 335.0, "y": 444.0, "v": 0.0, "at": 0.00, "face": 1.0},
	{"who": 0, "from": 470.0, "to": 780.0, "y": 497.0, "v": 26.0, "at": 0.20},
	{"who": 1, "from": 700.0, "to": 700.0, "y": 497.0, "v": 0.0, "at": 0.00, "face": 1.0},
	{"who": 5, "from": 480.0, "to": 600.0, "y": 497.0, "v": 34.0, "at": 0.70},
	{"who": 4, "from": 735.0, "to": 735.0, "y": 497.0, "v": 0.0, "at": 0.00, "face": -1.0},
	{"who": 3, "from": 895.0, "to": 1040.0, "y": 440.0, "v": 24.0, "at": 0.10},
	{"who": 6, "from": 1010.0, "to": 1010.0, "y": 440.0, "v": 0.0, "at": 0.00, "face": 1.0},
	{"who": 1, "from": 975.0, "to": 975.0, "y": 440.0, "v": 0.0, "at": 0.00, "face": -1.0},
	{"who": 4, "from": 1140.0, "to": 1450.0, "y": 497.0, "v": 22.0, "at": 0.65},
	{"who": 6, "from": 1330.0, "to": 1470.0, "y": 497.0, "v": 46.0, "at": 0.30},
	{"who": 7, "from": 1220.0, "to": 1400.0, "y": 497.0, "v": 28.0, "at": 0.15},
	{"who": 5, "from": 1175.0, "to": 1175.0, "y": 497.0, "v": 0.0, "at": 0.00, "face": -1.0},
	{"who": 2, "from": 1560.0, "to": 1660.0, "y": 436.0, "v": 24.0, "at": 0.35},
	{"who": 0, "from": 1706.0, "to": 1706.0, "y": 436.0, "v": 0.0, "at": 0.00, "face": 1.0},
	{"who": 3, "from": 1682.0, "to": 1682.0, "y": 436.0, "v": 0.0, "at": 0.00, "face": -1.0}]
## How far below the pier's end she is when she's in the middle of the screen, out on her own.
const LINER_MIDDLE := Vector2(-1134.0, -207.0)
const CLOUDS := preload("res://sky/clouds.gdshader")

const T := preload("res://tuning.gd")
## The tops of the clouds she goes down through, close to you: how high each lies, which painting it is, how big, and how fast it goes by.
const DECKS: Array[Dictionary] = [
	{"at": 78.0, "art": "banks", "size": Vector2(4200, 1150), "speed": 1.5, "start": 300.0},
	{"at": 52.0, "art": "banks", "size": Vector2(5200, 1050), "speed": 1.9, "start": 1500.0},
	{"at": 26.0, "art": "banks", "size": Vector2(4600, 1000), "speed": 2.3, "start": 2600.0},
	{"at": 9.0, "art": "towers", "size": Vector2(5200, 1900), "speed": 1.6, "start": 900.0},
]
## The wide view of the cloud sea, from the back to the front. "at" is how far under the middle of the screen each one's top edge is,
## and the ones in "front" pass between you and her. Each goes from its first colour on the left to its second on the right, around "turns".
const VISTA: Array[Dictionary] = [
	{"at": -80.0, "art": "towers", "size": Vector2(2500, 560), "speed": 0.10, "start": 700.0, "left": "gold", "right": "storm", "turns": 120.0, "hazy": 0.34, "front": false},
	{"at": 50.0, "art": "banks", "size": Vector2(2300, 430), "speed": 0.18, "start": 300.0, "left": "rose", "right": "blue", "turns": -60.0, "hazy": 0.20, "front": false},
	{"at": 70.0, "art": "towers", "size": Vector2(2300, 600), "speed": 0.28, "start": 1250.0, "left": "blue", "right": "storm", "turns": 260.0, "hazy": 0.06, "front": false},
	{"at": 165.0, "art": "banks", "size": Vector2(2500, 460), "speed": 0.50, "start": 900.0, "left": "gold", "right": "blue", "turns": -160.0, "hazy": 0.0, "front": true},
	{"at": 265.0, "art": "banks", "size": Vector2(3300, 640), "speed": 0.85, "start": 2300.0, "left": "rose", "right": "storm", "turns": 220.0, "hazy": 0.0, "front": true},
]
const VISTA_SHADES: Dictionary[String, Array] = {
	"gold": [Color("8b6a78"), Color("c98663"), Color("eca964"), Color("fdd999")],
	"rose": [Color("5d4d78"), Color("9a6b86"), Color("cf9090"), Color("f3c3ae")],
	"blue": [Color("2b4670"), Color("3d7098"), Color("56a0ba"), Color("98d6de")],
	"storm": [Color("1c2146"), Color("343566"), Color("50508a"), Color("8582b8")],
}
const DECK_RISE := 34.0          # Pixels a cloud top goes up the screen for every unit she sinks.
const SKIP_HOLD := 0.7

## Each city's name, made of what the city's made of (art/city_names/make_names.py): where its middle goes on the screen, and how
## much of the width it takes. "comes" is how it arrives.
const NAMES: Dictionary[String, Dictionary] = {
	"highstair": {"art": preload("res://pictures/city/names/highstair.png"), "at": Vector2(0.315, 0.40), "wide": 0.55, "comes": "climbs"},
	"cinder": {"art": preload("res://pictures/city/names/cinder.png"), "at": Vector2(0.5, 0.79), "wide": 0.46, "comes": "flares"},
	"elsewhere": {"art": preload("res://pictures/city/names/elsewhere.png"), "at": Vector2(0.5, 0.20), "wide": 0.60, "comes": "drifts"},
}

signal over(scene: String)

var game: Node2D
var on: bool = false
## For looking at the end of the opening by itself.
var only_talk: bool = false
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

## Out on her own, far from Ember Reach, and where she is in the sky.
var aloft: bool = false
var fly_x: float = 0.0
var fly_h: float = 92.0
var name_shown: float = 0.0
## Which city's name is up, or "" for the game's own, and how long it's been there.
var name_of: String = ""
var name_age: float = 0.0
## In a tall city the sky changes as the view climbs it, and in one that drifts it goes by.
var climbs: bool = false
var slide: float = 0.0
var _slides: float = 0.0
var _staged: Array[Dictionary] = []
## Whether people talk large, with their whole painting up. How far in they've come, how long they've been there, and how long this line has.
var grand: bool = false
var grand_in: float = 0.0
var grand_age: float = 0.0
var grand_line: float = 0.0
var _grand_at: int = -1
var behind: CanvasLayer
var _name_to: float = 0.0
## How far up the screen the credits at the end have gone, from 0 to 1, or less than 0 when they're not showing.
var roll: float = -1.0
## What's being said as part of the scene. Anything else waits until it's over.
var saying: String = ""
var _near: CanvasLayer
var _decks: Array[ColorRect] = []
var _near_show: float = 1.0
## How far the view's gone from being beside her to seeing the whole cloud sea.
var _wide: float = 0.0
var _far_clouds: Node2D
var _vista: Array[ColorRect] = []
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
## Whether her passengers are still on deck.
var _aboard: bool = true
var _walkers: Array[Dictionary] = []
var _t: float = 0.0


func _ready() -> void:
	z_index = 5
	_liner = Node2D.new()
	_liner.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_liner.z_as_relative = false
	_liner.z_index = 1
	_liner.visible = false
	_liner.draw.connect(_draw_liner)
	add_child(_liner)
	_far_clouds = Node2D.new()
	_far_clouds.visible = false
	behind.add_child(_far_clouds)
	_near = CanvasLayer.new()
	_near.layer = 2
	_near.visible = false
	add_child(_near)
	for d: Dictionary in DECKS:
		var rect: ColorRect = ColorRect.new()
		rect.size = Vector2(5200, (d["size"] as Vector2).y)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = CLOUDS
		mat.set_shader_parameter("size", d["size"])
		mat.set_shader_parameter("warm_to", 2500.0)
		mat.set_shader_parameter("mixed", 900.0)
		mat.set_shader_parameter("fades_at", 0.8)
		rect.material = mat
		_near.add_child(rect)
		_decks.append(rect)
	for d: Dictionary in VISTA:
		var rect: ColorRect = ColorRect.new()
		rect.size = Vector2(5200, (d["size"] as Vector2).y)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = CLOUDS
		mat.set_shader_parameter("size", d["size"])
		mat.set_shader_parameter("warm_to", 2600.0 + float(d["turns"]))
		mat.set_shader_parameter("mixed", 500.0)
		mat.set_shader_parameter("hazy", d["hazy"])
		mat.set_shader_parameter("fades_at", 0.7)
		mat.set_shader_parameter("warm", PackedColorArray(VISTA_SHADES[d["left"]]))
		mat.set_shader_parameter("cool", PackedColorArray(VISTA_SHADES[d["right"]]))
		rect.material = mat
		(_near if d["front"] else _far_clouds).add_child(rect)
		_vista.append(rect)


# --- Out on her own, far from the city ---

func in_storm() -> float:
	return clampf((T.STORM_TOP - fly_h) / T.STORM_DEPTH, 0.0, 1.0)


## The sky's only painted so wide, so it stops shrinking before its edges would show.
func sky_zoom() -> float:
	return maxf(zoom, 0.36)


## The close clouds take the colours the rest of the sky has just been given.
func match_sky(sky: Node2D) -> void:
	var middle: Vector2 = get_viewport_rect().size * 0.5
	var k: float = middle.y / 400.0
	var shown: Dictionary[String, ShaderMaterial] = {}
	for l: Variant in sky.layers:
		if l.rect != null and l.info["name"] in ["towers", "banks"]:
			shown[l.info["art"]] = l.mat
	for i: int in DECKS.size():
		var d: Dictionary = DECKS[i]
		var from: ShaderMaterial = shown[d["art"]]
		var mat: ShaderMaterial = _decks[i].material
		for key: String in ["art", "cool", "warm", "haze", "flash", "daylight"]:
			mat.set_shader_parameter(key, from.get_shader_parameter(key))
		var y: float = (fly_h - float(d["at"])) * DECK_RISE
		var tall: float = _decks[i].size.y
		_decks[i].scale = Vector2(k, k)
		_decks[i].position = middle + Vector2(-2600.0, y - tall * 0.25) * k
		_decks[i].visible = sky.ready_to_show and _near_show > 0.01 and absf(y) < tall + 500.0
		mat.set_shader_parameter("scroll", float(d["start"]) + fly_x * T.UNIT * float(d["speed"]) * 0.4)
		mat.set_shader_parameter("show", _near_show)
	sky.posed = _wide
	sky.posed_at = Vector2(130.0, 95.0) * k
	sky.posed_size = 410.0 * k
	for i: int in VISTA.size():
		var d: Dictionary = VISTA[i]
		var mat: ShaderMaterial = _vista[i].material
		# They draw in from all round as the view goes back, the near ones the most.
		var big: float = k * lerpf(2.2 + float(d["speed"]) * 2.0, 1.0, _wide)
		_vista[i].visible = sky.ready_to_show and _wide > 0.01
		_vista[i].scale = Vector2(big, big)
		_vista[i].position = middle + Vector2(-2600.0, float(d["at"])) * big
		var from: ShaderMaterial = shown[d["art"]]
		for key: String in ["art", "haze", "flash"]:
			mat.set_shader_parameter(key, from.get_shader_parameter(key))
		mat.set_shader_parameter("scroll", float(d["start"]) + fly_x * T.UNIT * float(d["speed"]) * 0.2)
		mat.set_shader_parameter("show", smoothstep(0.05, 0.6, _wide))


func _set_aloft(yes: bool) -> void:
	aloft = yes
	_near.visible = yes
	_far_clouds.visible = yes
	if not yes:
		_wide = 0.0
		game._sky.posed = 0.0
	game._view.visible = not yes
	game._city.visible = not yes
	if yes:
		_liner_at = -_pier(0.0) - LINER_MIDDLE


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
		"highstair":
			await _highstair()
		"cinder":
			await _cinder()
		"elsewhere":
			await _elsewhere()
		"homecoming":
			await _homecoming()
	_set_aloft(false)
	roll = -1.0
	grand = false
	on = false
	holds = false
	name_shown = 0.0
	_name_to = 0.0
	name_of = ""
	climbs = false
	slide = 0.0
	_slides = 0.0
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
	saying = key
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
	saying = ""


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
	grand = true
	bars = 1.0
	black = 1.0
	_black_to = 1.0
	_act(true)
	_show_ship(false)
	game.player.visible = false
	city.greta_waits = false
	_liner.visible = true
	_plank = 0.0
	_put_kid(-600.0, 1.0)
	if only_talk:
		_liner.visible = false
		await _meet_greta()
		_done_opening()
		return
	await _voyage()
	_liner_at = Vector2(-3300.0, -420.0)
	_cam(_pier(-1500.0, -470.0), 0.34)
	await _pause(0.4)
	# She comes in out of the west with all her lamps lit.
	_fade(0.0, 1.4)
	_cam(_pier(-250.0, -330.0), 0.42, 10.0)
	game._sounds.play("bell", 0.7, 0.55)
	var t: float = 0.0
	var rung: bool = false
	while t < 11.0 and not skipped:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var k: float = clampf(t / 11.0, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - k, 3.0)
		_liner_at = Vector2(lerpf(-3300.0, 0.0, e), lerpf(-420.0, 0.0, smoothstep(0.0, 0.92, k)))
		if t > 7.0 and not rung:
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
	_aboard = false
	_walkers.assign([
		{"who": 4, "x": 40.0, "v": 62.0}, {"who": 2, "x": -62.0, "v": 58.0}, {"who": 0, "x": -132.0, "v": 60.0}])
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

	await _meet_greta()
	_done_opening()


## Greta, on the pier, with something to show him.
func _meet_greta() -> void:
	var city: Node2D = game._city
	game.player.visible = true
	_night_to = 0.0
	night = 0.0
	_show_ship(true)
	city.greta_waits = true
	_put_kid(430.0, -1.0)
	# Everything sits up and to the right, clear of Greta's painting and her words.
	_cam(_pier(188.0, -34.0), 1.85)
	_fade(0.0, 0.8)
	await _walked(city.GANGWAY + 46.0)
	_face_greta(1.0)
	await _pause(0.4)
	await _say("greta_deal", {
		2: func() -> void:
			_face_greta(-1.0)
			_cam(Vector2(-115.0, -36.0), 1.0, 1.8),
		4: func() -> void:
			_face_greta(1.0)
			_cam(_pier(182.0, -32.0), 2.1, 1.6)})


## The way down, before any of that. She sinks through the high clouds and the blue ones into a storm, and then you see how small
## she is in the middle of it all.
func _voyage() -> void:
	fly_x = 0.0
	fly_h = 92.0
	_near_show = 1.0
	_set_aloft(true)
	# Close in on her bow, up in the high clouds, and then back until you can see all of her.
	_cam(Vector2(1120.0, -60.0), 0.95)
	await _pause(0.5)
	_fade(0.0, 2.0)
	_cam(Vector2(-20.0, -50.0), 0.42, 8.0)
	await _fly(8.5, 92.0, 62.0, 30.0)
	_cam(Vector2(-120.0, 10.0), 0.38, 6.0)
	await _fly(5.0, 62.0, 37.0, 38.0)
	if not skipped:
		game._sounds.play("thunder", 0.5, 0.8)
	_cam(Vector2(40.0, -60.0), 0.50, 6.0)
	await _fly(2.6, 37.0, 22.0, 36.0)
	if not skipped:
		game._flash = 1.0
		game._sounds.play("thunder", 0.8, 0.7)
	await _fly(2.8, 22.0, 20.0, 34.0)
	# She stays down in the cloud sea, and the view goes back until there's a whole country of cloud round her and Hesper behind it.
	var from: float = zoom
	var at: Vector2 = -look * zoom
	_cam_t = 1.0
	await _fly(6.5, 20.0, 43.0, 26.0, func(k: float) -> void:
		var e: float = smoothstep(0.0, 1.0, k)
		_near_show = 1.0 - smoothstep(0.1, 0.55, k)
		_wide = e
		_far_off(from * pow(0.105 / from, e), at.lerp(Vector2(-250.0, 145.0), e)))
	await _fly(9.5, 43.0, 43.0, 22.0, func(k: float) -> void:
		_name_to = 1.0 if k > 0.2 else 0.0
		_far_off(0.105, Vector2(-250.0 + 290.0 * k, 145.0 - 12.0 * k)))
	_name_to = 0.0
	await _fade(1.0, 1.0)
	name_shown = 0.0
	_set_aloft(false)


## Sets the view so that she's at a place on the screen, measured from its middle.
func _far_off(z: float, at: Vector2) -> void:
	zoom = z
	look = -at * (get_viewport_rect().size.y / 800.0) / z


## She flies on for a bit, from one height to another. "also" gets how far through it is.
func _fly(secs: float, from: float, to: float, speed: float, also: Callable = Callable()) -> void:
	var t: float = 0.0
	while t < secs and not skipped:
		await get_tree().process_frame
		var dt: float = get_process_delta_time()
		t += dt
		fly_x += speed * dt
		fly_h = lerpf(from, to, clampf(t / secs, 0.0, 1.0))
		if also.is_valid():
			also.call(clampf(t / secs, 0.0, 1.0))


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


# --- The first time you tie up at a city ---

## How far up the view is from the ship, in the sky's own measure.
func up() -> float:
	return -look.y / T.UNIT if on and climbs else 0.0


func storm_at(h: float) -> float:
	return clampf((T.STORM_TOP - h) / T.STORM_DEPTH, 0.0, 1.0)


## Somewhere along one of the city's streets.
func _on_street(pier: String, x: float, y: float = 0.0) -> Vector2:
	return game._piers[pier].position + Vector2(x, y)


## Puts somebody where the scene wants them, and walks them along if "v" isn't 0. They go back to their own business afterwards.
func _stage(pier: String, who: int, x: float, face: float, v: float = 0.0) -> void:
	var city: Node2D = game._piers[pier]
	var f: Dictionary = city.person(who)
	if f.is_empty():
		return
	_staged.append({"f": f, "was": f.duplicate(), "city": city})
	city.staged = true
	f["x"] = x
	f["home"] = x
	f["roam"] = 0.0
	f["face"] = face
	f["v"] = v
	f["wait"] = 60.0


func _unstage() -> void:
	for s: Dictionary in _staged:
		(s["f"] as Dictionary).merge(s["was"], true)
		s["city"].staged = false
	_staged.clear()


## Every one of these starts and ends in the dark, so the view can go anywhere in between.
func _city_begins() -> Array:
	holds = true
	_act(true)
	_kid = Vector2.INF
	var was: Array = [look, zoom]
	await _fade(1.0, 0.5)
	bars = 1.0
	return was


## The view's gone back until you can see all of it. The name comes up, and you're left to look.
func _city_ends(city: String, was: Array) -> void:
	name_of = city
	name_age = 0.0
	_name_to = 1.0
	await _pause(5.2)
	_name_to = 0.0
	await _fade(1.0, 0.8)
	_unstage()
	name_shown = 0.0
	climbs = false
	_slides = 0.0
	slide = 0.0
	_cam(was[0], was[1])
	if not skipped:
		await _fade(0.0, 0.5)
	_act(false)


## One long climb, from the ice at the bottom to the gardens in the sun.
func _highstair() -> void:
	var was: Array = await _city_begins()
	climbs = true
	_stage("high_low", 15, 262.0, 1.0)
	_stage("high_low", 13, 356.0, -1.0)
	_stage("high_low", 7, 640.0, -1.0, -30.0)
	_stage("high_low", 8, 760.0, -1.0)
	_stage("high_mid", 10, 300.0, 1.0, 26.0)
	_stage("high_mid", 16, 520.0, -1.0)
	_stage("high_mid", 5, 640.0, 1.0)
	_stage("high_top", 17, 975.0, 1.0)
	_stage("high_top", 13, 905.0, 1.0)
	_stage("high_top", 10, 700.0, 1.0, 22.0)
	_stage("high_top", 8, 560.0, -1.0)
	_cam(_on_street("high_low", 250.0, -75.0), 1.9)
	_fade(0.0, 0.8)
	_cam(_on_street("high_low", 400.0, -85.0), 1.75, 5.0)
	await _pause(4.6)
	if not skipped:
		game._sounds.play("whoosh", 0.3, 0.5)
	_cam(_on_street("high_mid", 470.0, -120.0), 1.35, 4.4)
	await _pause(5.4)
	_cam(_on_street("high_top", 930.0, -105.0), 1.6, 5.0)
	await _pause(7.2)
	_cam(_on_street("high_mid", -560.0, -145.0), 0.235, 4.6)
	await _pause(3.9)
	await _city_ends("highstair", was)


## A town made of ships that came down cold, all of it round one fire, and the lightning that leaves it alone.
func _cinder() -> void:
	var was: Array = await _city_begins()
	_stage("cinder", 10, 408.0, 1.0)
	_stage("cinder", 5, 438.0, 1.0)
	_stage("cinder", 7, 540.0, -1.0)
	_stage("cinder", 8, 640.0, 1.0, 14.0)
	_stage("cinder", 9, 730.0, -1.0)
	game._needle_wait = 30.0
	_cam(_on_street("cinder", 190.0, 55.0), 1.75)
	_fade(0.0, 0.8)
	_cam(_on_street("cinder", 640.0, 60.0), 1.75, 5.4)
	await _pause(4.9)
	_cam(_on_street("cinder", 476.0, -62.0), 2.2, 3.2)
	await _pause(6.0)
	_cam(_on_street("cinder", 480.0, -610.0), 1.05, 3.0)
	await _pause(2.9)
	_strike()
	await _pause(1.7)
	_cam(_on_street("cinder", 490.0, -150.0), 0.54, 3.6)
	await _pause(3.3)
	_strike()
	await _city_ends("cinder", was)


func _strike() -> void:
	if not skipped:
		game._needle_struck(World.pier_at("cinder") + Vector2(-22.0, 62.0))


## The ropes were cut years ago, and it's been going wherever the wind does ever since.
func _elsewhere() -> void:
	var was: Array = await _city_begins()
	_slides = 26.0
	_stage("elsewhere", 5, 690.0, 1.0)
	_stage("elsewhere", 1, 815.0, 1.0)
	_stage("elsewhere", 16, 440.0, 1.0)
	_stage("elsewhere", 7, 560.0, 1.0, 22.0)
	_stage("elsewhere", 8, 1000.0, -1.0)
	_cam(_on_street("elsewhere", 20.0, 40.0), 2.1)
	_fade(0.0, 0.8)
	_cam(_on_street("elsewhere", 95.0, 30.0), 1.9, 5.0)
	await _pause(4.6)
	await _fade(1.0, 0.4)
	_cam(_on_street("elsewhere", 430.0, -85.0), 1.7)
	_fade(0.0, 0.5)
	_cam(_on_street("elsewhere", 1010.0, -85.0), 1.6, 7.0)
	await _pause(6.6)
	_cam(_on_street("elsewhere", 640.0, -350.0), 0.40, 4.6)
	await _pause(4.0)
	await _city_ends("elsewhere", was)


# --- Every frame ---

# --- Home, with his mum and dad ---

const Horizon := preload("res://horizon.gd")
const ROLL_TAKES := 36.0
## Everything they say, so it's been said if you skip it.
const HOME_TALKS: Array[String] = ["artimus_ship", "gesta_ship", "nora_here", "gesta_hello", "nora_cross", "gesta_right", "nora_right", "artimus_hello", "nora_kettle", "nora_ansel"]


## His gran's come back to the planet she said she'd never come back to. It isn't mended, but she puts the kettle on.
func _homecoming() -> void:
	holds = true
	_act(true)
	_kid = Vector2.INF
	var was: Array = [look, zoom]
	await _fade(1.0, 0.7)
	bars = 1.0
	# The three of them are still aboard yours, and his gran's on her way down.
	game._kin.position = game._city.position
	game._kin.visible = true
	Horizon.aboard = false
	Horizon.folk_at = {"gesta": -168.0, "artimus": -232.0, "nora": 2160.0}
	Horizon.folk_to = Horizon.folk_at.duplicate()
	Horizon.folk_face = {"gesta": 1.0, "artimus": 1.0, "nora": -1.0}
	_put_kid(-96.0, 1.0)
	# The street gives them some room. Marlow does too (city.gd).
	for f: Dictionary in game._city._folk:
		if not f.has("stands"):
			_stage("ember", int(f["who"]), maxf(float(f["x"]), 640.0 + float(f["who"]) * 31.0), -1.0)
	game._city.staged = true
	await _lands()
	await _say("artimus_ship")
	await _fade(1.0, 0.4)
	# She's come most of the way along the street to them by now.
	Horizon.folk_at["nora"] = 660.0
	Horizon.folk_to["nora"] = 336.0
	_cam(_pier(40.0, -40.0), 1.8)
	await _fade(0.0, 0.5)
	await _say("gesta_ship")
	_cam(_pier(226.0, -14.0), 2.5, 3.4)
	await _pause(1.0)
	Horizon.folk_to["gesta"] = 226.0
	Horizon.folk_to["artimus"] = 136.0
	await _walked(182.0)
	await _all_there()
	await _say("nora_here")
	await _pause(0.6)
	await _say("gesta_hello")
	await _pause(0.5)
	await _say("nora_cross", {1: func() -> void:
		_cam(_pier(240.0, -12.0), 2.9, 2.4)
		Horizon.folk_to["nora"] = 272.0})
	await _say("gesta_right")
	await _say("nora_right")
	_cam(_pier(206.0, -14.0), 2.6, 1.4)
	await _say("artimus_hello")
	await _say("nora_kettle")
	# The two of them go on ahead, and she stops for him.
	Horizon.folk_to["gesta"] = 1160.0
	Horizon.folk_to["artimus"] = 1096.0
	await _pause(2.2)
	await _say("nora_ansel")
	await _pause(0.5)
	Horizon.folk_to["nora"] = 1030.0
	_walk(960.0, Horizon.WALKS)
	_cam(_pier(1040.0, -500.0), 0.41, 8.0)
	await _pause(4.0)
	tune = "title"
	name_of = ""
	_name_to = 1.0
	await _pause(5.0)
	_name_to = 0.0
	await _pause(1.4)
	roll = 0.0
	while roll < 1.0 and not skipped:
		await get_tree().physics_frame
		roll = minf(1.0, roll + get_physics_process_delta_time() / ROLL_TAKES)
	await _fade(1.0, 1.0)
	# And then it's just the city, with them in it.
	roll = -1.0
	_unstage()
	game._city.staged = false
	roar = 0.0
	game._city.lander.rest()
	for key: String in HOME_TALKS:
		game._told["talk_" + key] = true
		if not game.hud.dialogue.is_empty() and game.hud.dialogue["key"] == key:
			game.hud.end_talk()
	Horizon.go_home()
	_put_kid(262.0, 1.0)
	_cam(was[0], was[1])
	if not skipped:
		await _fade(0.0, 0.8)
	_act(false)


## How far up she starts, how long she takes to come down, and how loud her rockets are, for main.gd.
const LANDS_FROM := 1500.0
const LANDS_IN := 7.0
var roar: float = 0.0


## Gran's ship comes straight down on her rockets, slower and slower, and stands on the pad.
func _lands() -> void:
	var she: Node2D = game._city.lander
	she.rest()
	she.here = true
	she.up = LANDS_FROM
	she.fire = 0.9
	she.ladder = 0.0
	# Nobody's out of her yet.
	Horizon.folk_at["nora"] = -9000.0
	Horizon.folk_to["nora"] = -9000.0
	_cam(_pier(2010.0, -370.0), 0.62)
	_fade(0.0, 1.0)
	_cam(_pier(2110.0, -330.0), 0.74, LANDS_IN)
	var t: float = 0.0
	var puff: float = 0.0
	while t < LANDS_IN and not skipped:
		await get_tree().physics_frame
		var dt: float = get_physics_process_delta_time()
		t += dt
		var left: float = 1.0 - clampf(t / LANDS_IN, 0.0, 1.0)
		she.up = LANDS_FROM * lerpf(left, left * left, 0.95)
		# She burns hardest near the end, where she's nearly stopped.
		she.fire = lerpf(0.72, 1.0, smoothstep(700.0, 60.0, she.up))
		roar = lerpf(0.35, 1.0, smoothstep(1200.0, 0.0, she.up))
		puff -= dt
		if she.up < 330.0 and puff <= 0.0:
			puff = 0.04
			for side: float in [-1.0, 1.0]:
				game._fx.billow(_pier(she.AT.x + side * randf_range(10.0, 60.0), -4.0), side, lerpf(1.0, 0.45, she.up / 330.0))
	she.up = 0.0
	if skipped:
		return
	game._sounds.play("boom", 0.7, 0.8)
	game._sounds.play("clang", 0.35, 0.5)
	for side: float in [-1.0, 1.0]:
		for i: int in 7:
			game._fx.billow(_pier(she.AT.x + side * 165.0, -2.0), side if i % 2 == 0 else -side, 0.7)
	t = 0.0
	while t < 1.5 and not skipped:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		she.fire = maxf(0.0, 1.0 - t / 0.35)
		roar = maxf(0.0, 1.0 - t / 0.8)
		she.give = 12.0 * exp(-t * 4.5) * sin(t * 9.0)
	she.give = 0.0
	game._sounds.play("rattle" if game._sounds.recorded("rattle") > 0 else "rope", 0.4, 0.9)
	t = 0.0
	while t < 0.8 and not skipped:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		she.ladder = smoothstep(0.0, 0.8, t)
	if not skipped:
		game._sounds.play("clunk", 0.5, 0.9)
	await _pause(0.5)


func _all_there() -> void:
	while not skipped and not Horizon.all_there():
		await get_tree().physics_frame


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
	if called == "homecoming":
		Horizon.walk(dt, INF)
		game._kin.queue_redraw()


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
	name_shown = move_toward(name_shown, _name_to, dt * 0.8)
	name_age += dt
	slide += _slides * dt
	var said: Dictionary = game.hud.dialogue
	if grand and not said.is_empty():
		grand_in = minf(1.0, grand_in + dt * 1.8)
		grand_age = minf(4.0, grand_age + dt * 0.25)
		grand_line += dt
		if int(said["at"]) != _grand_at:
			_grand_at = int(said["at"])
			grand_line = 0.0
	else:
		grand_in = 0.0
		grand_age = 0.0
		_grand_at = -1
	hint = maxf(0.0, hint - dt)
	if Input.is_action_pressed("ui_cancel"):
		hint = 2.0
		skipping += dt / SKIP_HOLD
		if skipping >= 1.0:
			skipped = true
	else:
		skipping = 0.0
	_liner.position = _pier(0.0) + _liner_at + Vector2(0.0, sin(_t * 0.8) * 5.0 * (3.0 if aloft else clampf(-_liner_at.x / 300.0, 0.0, 1.0)))
	_liner.queue_redraw()
	queue_redraw()


func _draw_liner() -> void:
	# People first, so her rails and rigging are in front of them.
	if _aboard:
		for d: Dictionary in ON_DECK:
			var long: float = (float(d["to"]) - float(d["from"])) * LINER_SIZE
			var x: float = 0.0
			var face: float = d.get("face", 1.0)
			var along: float = 11.0 * face
			if long > 0.0:
				# There, a look over the side, back again, and another look.
				var walk: float = long / float(d["v"])
				var t: float = fposmod(_t + float(d["at"]) * (walk + 3.0) * 2.0, (walk + 3.0) * 2.0)
				face = 1.0 if t < walk + 3.0 else -1.0
				var k: float = fmod(t, walk + 3.0) / walk
				x = long * (minf(k, 1.0) if face > 0.0 else 1.0 - minf(k, 1.0))
				along = x if k < 1.0 else 11.0 * face
			var at: Vector2 = Vector2(-15.0 + x, 0.0) + (Vector2(d["from"], d["y"]) - LINER_TOUCH) * LINER_SIZE
			_draw_traveller(_liner, int(d["who"]), at, face, along)
	var size: Vector2 = LINER.get_size() * LINER_SIZE
	_liner.draw_texture_rect(LINER, Rect2(Vector2(-15.0, 0.0) - LINER_TOUCH * LINER_SIZE, size), false)


func _draw_traveller(onto: Node2D, who: int, at: Vector2, face: float, along: float) -> void:
	game._city.draw_steps(onto, TRAVELLERS[who], float(TRAVELLERS[who].get_height()) * 0.178, at, face, along)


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
		_draw_traveller(self, int(w["who"]), _pier(x, y), 1.0, x)
