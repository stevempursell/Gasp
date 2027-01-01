extends Node2D
## Dust, splinters, steam and sparks.

const Ship := preload("res://ship.gd")

class Bit:
	var p: Vector2
	var v: Vector2
	var life: float
	var full: float
	var size: float
	var color: Color
	var fall: float
	var shape: int

var gravity_dir: Vector2 = Vector2.DOWN
var _bits: Array[Bit] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _t: float = 0.0


func _ready() -> void:
	z_index = 7


func clear() -> void:
	_bits.clear()


func dust(at: Vector2, amount: int, strength: float, color: Color = Color("e8d5b5")) -> void:
	for i: int in amount:
		var v: Vector2 = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-0.8, 0.0)) * 130.0 * strength
		_add(at + Vector2(_rng.randf_range(-8, 8), 0), v, _rng.randf_range(0.25, 0.6), _rng.randf_range(2.5, 6.0) * strength + 1.0, color, -0.02, 0)


func splinters(at: Vector2, amount: int, color: Color) -> void:
	for i: int in amount:
		var v: Vector2 = Vector2.from_angle(_rng.randf_range(-PI, 0.0)) * _rng.randf_range(90, 300)
		_add(at, v, _rng.randf_range(0.4, 0.9), _rng.randf_range(3, 7), color, 0.7, 1)


func poof(at: Vector2) -> void:
	for i: int in 16:
		var v: Vector2 = Vector2.from_angle(_rng.randf_range(0, TAU)) * _rng.randf_range(30, 170)
		_add(at, v, _rng.randf_range(0.6, 1.2), _rng.randf_range(10, 24), Color("fff2ea"), 0.0, 0)


## Dust and steam blown out flat along a deck by something big coming down on it. "way" is which way it goes: -1 or 1.
func billow(at: Vector2, way: float, strength: float) -> void:
	var v: Vector2 = Vector2(way * _rng.randf_range(260, 620), _rng.randf_range(-70, -5)) * strength
	_add(at + Vector2(_rng.randf_range(-16, 16), _rng.randf_range(-10, 0)), v, _rng.randf_range(0.8, 1.8), _rng.randf_range(24, 52) * strength,
		Color(0.96, 0.92, 0.89, _rng.randf_range(0.5, 0.85) * strength), -0.01, 0)


## Sparkles: little four-pointed twinkles that drift up, for when something's been mended.
func sparkle(at: Vector2, amount: int = 14) -> void:
	for i: int in amount:
		var v: Vector2 = Vector2.from_angle(_rng.randf_range(0, TAU)) * _rng.randf_range(20, 110) + Vector2(0, -40)
		_add(at + Vector2(_rng.randf_range(-22, 22), _rng.randf_range(-22, 22)), v, _rng.randf_range(0.5, 1.1), _rng.randf_range(1.0, 2.0),
			[Color("ffffff"), Color("fff3a6"), Color("7ff3ff")][i % 3], -0.03, 2)


func steam(at: Vector2) -> void:
	_add(at, gravity_dir * -70.0 + Vector2(_rng.randf_range(-22, 6), 0), _rng.randf_range(1.0, 1.9), _rng.randf_range(7, 13), Color("fff6ee"), -0.05, 0)


func _add(p: Vector2, v: Vector2, life: float, size: float, color: Color, fall: float, shape: int) -> void:
	if _bits.size() > 240:
		return
	var b: Bit = Bit.new()
	b.p = p
	b.v = v
	b.life = life
	b.full = life
	b.size = size
	b.color = color
	b.fall = fall
	b.shape = shape
	_bits.append(b)


func _process(dt: float) -> void:
	_t += dt
	var i: int = _bits.size() - 1
	while i >= 0:
		var b: Bit = _bits[i]
		b.life -= dt
		if b.life <= 0.0:
			_bits.remove_at(i)
		else:
			b.v += gravity_dir * 1400.0 * b.fall * dt
			b.v *= exp(-dt * (0.6 if b.shape == 1 else 2.6))
			b.p += b.v * dt
		i -= 1
	queue_redraw()


func _draw() -> void:
	for b: Bit in _bits:
		var k: float = b.life / b.full
		var c: Color = Color(b.color, b.color.a * minf(1.0, k * 1.6) * (0.75 if b.shape == 0 else 1.0))
		if b.shape == 2:
			# A twinkle in chunky pixels: a cross that swells and shrinks as it fades.
			var px: float = 1.5
			var arm: float = floorf(b.size * (0.5 + sin(k * PI) * 1.5))
			var q: Vector2 = (b.p / px).floor() * px
			draw_rect(Rect2(q - Vector2(arm * px, 0), Vector2((arm * 2.0 + 1.0) * px, px)), c)
			draw_rect(Rect2(q - Vector2(0, arm * px), Vector2(px, (arm * 2.0 + 1.0) * px)), c)
			draw_rect(Rect2(q, Vector2(px, px)), Color(1, 1, 1, c.a))
		elif b.shape == 0:
			var r: float = b.size * (1.5 - k * 0.6) * 1.5
			draw_texture_rect(Ship.soft_puff(), Rect2(b.p - Vector2(r, r), Vector2(r, r) * 2.0), false, c)
		else:
			var turn: float = b.full * 40.0 + _t * (9.0 if b.shape == 1 else 4.0)
			var d: Vector2 = Vector2.from_angle(turn) * b.size
			draw_line(b.p - d, b.p + d, c, 3.0 if b.shape == 1 else 4.5)
