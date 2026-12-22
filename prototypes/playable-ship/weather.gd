extends Node2D
## Rain and lightning in the storm, embers down in the glowing bottom band, and streaks of wind that show which
## way you're going. The rain, embers and lightning are chunky pixel effects ported from Sprite Fusion's
## MIT-licensed pixel-art VFX, Copyright (c) 2026 Hugo Duprez (see docs/licenses.md).

const PixelFx := preload("res://effects/pixelfx.gd")
const PX := 3.0
const RAIN_SPEED: Array[float] = [760.0, 1050.0, 1450.0]
const RAIN_LEN: Array[float] = [3.0, 6.0, 12.0]
const RAIN_BODY: Array[Color] = [Color("38446e"), Color("5f74ab"), Color("6f86bd")]
const RAIN_HEAD: Array[Color] = [Color("56659a"), Color("9ab0e0"), Color("d6e5ff")]
const RAIN_COUNT: Array[int] = [110, 60, 18]
const HOT := Color("fff3a6")
const YELLOW := Color("ffe26b")
const ORANGE := Color("ff8a2a")
const DEEP_ORANGE := Color("f2561d")
const RED := Color("c9281f")
const ASH := Color("5a5160")

## How far into the glowing band at the very bottom you are, from 0 to 1.
var deep: float = 0.0
## How far into the dark under the fire you are. There's no rain down there, and no lightning.
var under: float = 0.0
## How hard it rains, snows and thunders in this stretch of sky (planet.gd's SKIES).
var rain: float = 1.0
var snow: float = 0.0
var thunder: float = 1.0
## Sent when a bolt comes down, with where across the screen it was (-1 to 1).
signal struck(across: float)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_bolt: float = 6.0
var _bolt: Array[Dictionary] = []
var _bolt_at: Vector2 = Vector2.ZERO
var _bolt_age: float = 10.0
const BOLT_LIFE := 0.5

var storm: float = 0.0
var rise: float = 0.0
var speed: float = 0.0

var _t: float = 0.0
var _moved: Vector2 = Vector2.ZERO


func _process(dt: float) -> void:
	_t += dt
	_moved += Vector2(-speed, rise) * dt * 95.0
	_bolt_age += dt
	if storm * (1.0 - under) > 0.3:
		_next_bolt -= dt * (0.5 + storm) * thunder
		if _next_bolt <= 0.0:
			_next_bolt = _rng.randf_range(4.0, 11.0)
			strike(_rng.randf_range(-0.9, 0.9))
	queue_redraw()


func _draw() -> void:
	# The wind blows the other way to you. If you climb, the streaks drop. If you fly right, they go left.
	var going: Vector2 = Vector2(-speed, rise)
	var strong: float = clampf((going.length() - 0.8) / 6.0, 0.0, 1.0)
	if strong > 0.0:
		var streak: Vector2 = going.normalized() * 80.0 * strong
		for i: int in 26:
			var far: float = 1.0 + fmod(float(i), 3.0) * 0.35
			var x: float = fposmod(float(i) * 197.3 + _moved.x * far, 1900.0) - 950.0
			var y: float = fposmod(float(i) * 331.7 + _moved.y * far, 1300.0) - 650.0
			draw_line(Vector2(x, y), Vector2(x, y) - streak, Color(1, 1, 1, 0.22 * strong), 2.5)
	if storm * rain * (1.0 - under) > 0.02:
		_draw_rain(minf(1.6, storm * 1.6 * rain) * (1.0 - under))
	if snow * (1.0 - under) > 0.02:
		_draw_snow(snow * (0.35 + 0.65 * minf(1.0, storm * 1.6)) * (1.0 - under))
	if _bolt_age < BOLT_LIFE:
		# A flash across the sky, then the bolt, which flickers once before it fades.
		var k: float = 1.0 - _bolt_age / BOLT_LIFE
		if _bolt_age > 0.1 and _bolt_age < 0.16:
			k *= 0.3
		draw_rect(Rect2(-1000, -700, 2000, 1400), Color(0.75, 0.86, 1.0, 0.16 * k * k))
		PixelFx.draw_bolt(self, _bolt, _bolt_at, PX, k)
	if deep > 0.02:
		_draw_embers(deep)


## A bolt of lightning comes down, this far across the screen (-1 to 1).
func strike(across: float) -> void:
	var top: Vector2 = Vector2.ZERO
	var end: Vector2 = Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(120.0, 230.0))
	_bolt = PixelFx.bolt(_rng, top, end)
	_bolt_at = Vector2(across * 600.0, -get_viewport_rect().size.y * 0.5 / maxf(global_scale.y, 0.01) - 10.0)
	_bolt_age = 0.0
	struck.emit(across)


## Rain in three depths: far and fine, then nearer, longer and brighter. Each drop has a pale head.
func _draw_rain(amount: float) -> void:
	var way: Vector2 = Vector2(-0.22 - speed * 0.03, 1.0).normalized()
	for layer: int in 3:
		var length: float = RAIN_LEN[layer]
		for i: int in int(float(RAIN_COUNT[layer]) * amount):
			var n: int = i + layer * 1000
			var fall: float = _t * RAIN_SPEED[layer] * 0.62 * (0.9 + 0.2 * PixelFx.rnd(n, 1))
			var x: float = fposmod(PixelFx.rnd(n, 2) * 2200.0 + way.x * fall + _moved.x * 0.15, 2200.0) - 1100.0
			var y: float = fposmod(PixelFx.rnd(n, 3) * 1400.0 + way.y * fall, 1400.0) - 700.0
			for s: int in int(length):
				var p: Vector2 = ((Vector2(x, y) - way * float(s) * PX) / PX).floor() * PX
				draw_rect(Rect2(p, Vector2(PX, PX)), RAIN_HEAD[layer] if float(s) < length * 0.4 else RAIN_BODY[layer])


## Snow: soft flakes in three depths, drifting down and to and fro. A little falls in the clear sky too.
func _draw_snow(amount: float) -> void:
	for i: int in int(260.0 * amount):
		var depth: int = i % 3
		var near: float = 0.5 + 0.25 * float(depth)
		var fall: float = _t * (60.0 + 45.0 * float(depth)) * (0.85 + 0.3 * PixelFx.rnd(i, 21))
		var sway: float = sin(_t * 0.9 + float(i) * 1.7) * 22.0
		var x: float = fposmod(hash(i * 3 + 1) % 2200 + sway + _moved.x * near - _t * 26.0, 2200.0) - 1100.0
		var y: float = fposmod(hash(i * 3 + 2) % 1400 + fall + _moved.y * near, 1400.0) - 700.0
		var p: Vector2 = (Vector2(x, y) / PX).floor() * PX
		var big: float = PX * (1.0 if depth < 2 else 2.0)
		draw_rect(Rect2(p, Vector2(big, big)), Color(0.92, 0.96, 1.0, 0.35 + 0.22 * float(depth)))


## Embers rising out of the glowing bottom: sparks that wander up and go out, bigger cinders, a little ash, and
## the glowing clouds below do the rest.
func _draw_embers(amount: float) -> void:
	var low: float = get_viewport_rect().size.y * 0.5 / maxf(global_scale.y, 0.01)
	for i: int in int(170.0 * amount):
		var life: float = 2.2 + 2.0 * PixelFx.rnd(i, 4)
		var turn: float = _t / life + PixelFx.rnd(i, 5)
		var k: float = 1.0 - fposmod(turn, 1.0)
		var n: int = i + int(turn) * 131
		var x: float = PixelFx.rnd(n, 6) * 2100.0 - 1050.0 + sin(_t * 2.3 + float(i)) * 26.0 * (1.0 - k) + _moved.x * 0.0
		var y: float = low + 10.0 - (1.0 - k) * (low * 0.9 + low * 1.1 * PixelFx.rnd(n, 7))
		var p: Vector2 = (Vector2(x, y) / PX).floor() * PX
		var big: bool = i % 7 == 0
		if i % 19 == 0:
			draw_rect(Rect2(p, Vector2(PX, PX)), Color(ASH, minf(1.0, k * 3.0)))
			continue
		var hot: float = k * (0.65 + 0.35 * PixelFx.noise(_t * 9.0 + float(i), 2))
		var core: Color = HOT if hot > 0.55 else (YELLOW if hot > 0.35 else ORANGE)
		var rim: Color = ORANGE if hot > 0.45 else DEEP_ORANGE
		var a: float = minf(1.0, k * 3.0) * minf(1.0, (1.0 - k) * 8.0)
		if big:
			for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				draw_rect(Rect2(p + d * PX, Vector2(PX, PX)), Color(rim, a))
		draw_rect(Rect2(p, Vector2(PX, PX)), Color(core if big or hot > 0.3 else rim, a))
