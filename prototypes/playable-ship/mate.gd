extends Node2D
## P4.RR.0T, the little robot aboard your ship. He floats behind your shoulder and never leaves her: when you step off he
## waits by the bow. He says what matters in a bubble the HUD draws beside him (hud.gd), and if something's broken he goes
## to it and shines his lamp on it until it's mended. In a black cloud he keeps close and lights your way. main.gd tells him where you are and what's broken.

## How wide it's drawn, in the ship's own measurements.
const WIDE := 30.0
const LAMP := Color("8ff0e4")
const ALARM := Color("ffa13d")
## In the dark he won't go further from you than this to show you something: his is the only light you have.
const STAYS := 220.0

## Where you are, which way you face, and whether there's a low ceiling over you.
var you: Vector2 = Vector2.ZERO
var facing: float = 1.0
var low_ceiling: bool = false
## What it has to show you, or Vector2.INF.
var show_at: Vector2 = Vector2.INF
## Something to look towards when it's with you: -1 left, 1 right, 0 for whichever way you're looking.
var look: float = 0.0
## The HUD's bubble is up, so it's talking.
var talking: bool = false
## How dark it is round you while you're on your feet, 0 to 1: he keeps close and shines his lamp on you.
var dark: float = 0.0
var sounds: Node

var showing: bool = false        # It's with the thing now, not with you.
var _wait: float = 0.0           # A moment before he goes over to it.
var _mood: String = "calm"
var _mood_left: float = 0.0
var _t: float = 0.0
var _blink: float = 2.0
var _chirps: int = 0
var _chirp_wait: float = 0.0
var _side: float = 1.0
var _speed: Vector2 = Vector2.ZERO
var _faces: Dictionary[String, Texture2D] = {}
var _glow: Texture2D
var _light := Node2D.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 11
	# In front of the rigging and the rails, so it's never lost behind a rope.
	z_index = 30
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for name: String in ["calm", "blink", "happy", "alarm"]:
		_faces[name] = load("res://pictures/mate/%s.png" % name)
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	var round := GradientTexture2D.new()
	round.gradient = fade
	round.fill = GradientTexture2D.FILL_RADIAL
	round.fill_from = Vector2(0.5, 0.5)
	round.fill_to = Vector2(1.0, 0.5)
	round.width = 64
	round.height = 64
	_glow = round
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	_light.draw.connect(_draw_light)
	add_child(_light)


## Straight to your side, for a new voyage or when you've been moved.
func come() -> void:
	showing = false
	_wait = 1.0
	position = _by_you()
	_speed = Vector2.ZERO


## It's about to say something, or would if it weren't muted: a chirp or two and a look to go with it.
func speak(mood: String, quiet: bool = false) -> void:
	_mood = mood
	_mood_left = 3.0 if mood != "calm" else 0.0
	_chirps = 0 if quiet else (2 if mood == "alarm" else 1)
	_chirp_wait = 0.0


func _by_you() -> Vector2:
	return you + Vector2(-facing * lerpf(58.0, 46.0, dark), -30.0 if low_ceiling else -56.0)


func _process(dt: float) -> void:
	_t += dt
	_mood_left = maxf(0.0, _mood_left - dt)
	_blink -= dt
	if _blink < -0.13:
		_blink = _rng.randf_range(1.8, 5.0)
	# He goes over to whatever's broken and stays by it.
	if show_at == Vector2.INF or (dark > 0.3 and you.distance_to(show_at) > STAYS):
		showing = false
		_wait = 0.8
	else:
		_wait -= dt
		showing = _wait <= 0.0
	var to: Vector2 = _by_you()
	if showing:
		var from_left: float = 1.0 if you.x < show_at.x else -1.0
		to = show_at + Vector2(-from_left * 46.0, -30.0)
		_side = from_left
	elif look != 0.0:
		_side = look
	else:
		_side = facing
	to += Vector2(sin(_t * 0.7) * 2.0, sin(_t * 1.4) * 2.5)
	if position.distance_to(to) > 1500.0:
		position = to
	var was: Vector2 = position
	position = position.lerp(to, 1.0 - exp(-(2.4 if showing else 2.8) * dt))
	if dt > 0.0:
		_speed = _speed.lerp((position - was) / dt, 1.0 - exp(-8.0 * dt))
	rotation = clampf(_speed.x / 900.0, -0.3, 0.3) + (sin(_t * 21.0) * 0.06 if _chirp_wait > 0.0 or _chirps > 0 else 0.0)
	_chirp_wait = maxf(0.0, _chirp_wait - dt)
	if _chirps > 0 and _chirp_wait <= 0.0:
		_chirps -= 1
		_chirp_wait = _rng.randf_range(0.08, 0.17)
		if sounds != null:
			var high: float = {"alarm": 1.35, "happy": 1.15}.get(_mood if _mood_left > 0.0 else "calm", 1.0)
			sounds.play("chirp", 0.14, high * _rng.randf_range(0.8, 1.3))
	queue_redraw()
	_light.queue_redraw()


func face() -> String:
	if _mood_left > 0.0 and _mood != "calm":
		return _mood
	return "blink" if _blink < 0.0 else "calm"


func _eye() -> Vector2:
	return Vector2(_side * WIDE * 0.2, WIDE * 0.06)


func _draw() -> void:
	var tex: Texture2D = _faces[face()]
	var tall: float = WIDE * tex.get_height() / tex.get_width()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_side, 1.0))
	draw_texture_rect(tex, Rect2(-WIDE * 0.5, -tall * 0.5, WIDE, tall), false)
	draw_set_transform(Vector2.ZERO)


## The shine of its eye, and its lamp when it's showing you something.
func _draw_light() -> void:
	var now: String = face()
	if now != "blink":
		var pulse: float = 0.5 + 0.5 * sin(_t * (14.0 if now == "alarm" else 3.0))
		var wide: float = WIDE * (1.5 if now == "alarm" else 0.95)
		_light.draw_texture_rect(_glow, Rect2(_eye() - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, Color(ALARM if now == "alarm" else LAMP, 0.32 + 0.25 * pulse))
	if not showing or show_at == Vector2.INF:
		if dark > 0.01:
			_shine(to_local(you + Vector2(facing * 14.0, 4.0)), dark * 0.38, 30.0)
		return
	var there: Vector2 = to_local(show_at)
	if there.length() > 130.0:
		return
	var on: float = clampf((130.0 - there.length()) / 50.0, 0.0, 1.0) * (0.85 + 0.15 * sin(_t * 5.0))
	_shine(there, on, 22.0)


## His lamp's beam from his eye to somewhere, and the pool of light where it lands.
func _shine(there: Vector2, on: float, wide: float) -> void:
	var across: Vector2 = (there - _eye()).normalized().orthogonal()
	_light.draw_polygon(PackedVector2Array([_eye() + across * 2.5, there + across * wide, there - across * wide, _eye() - across * 2.5]),
		PackedColorArray([Color(LAMP, 0.75 * on), Color(LAMP, 0.18 * on), Color(LAMP, 0.18 * on), Color(LAMP, 0.75 * on)]))
	_light.draw_texture_rect(_glow, Rect2(there - Vector2.ONE * 48.0, Vector2.ONE * 96.0), false, Color(LAMP, 0.85 * on))
