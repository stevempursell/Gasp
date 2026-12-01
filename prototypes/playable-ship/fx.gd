extends Node2D
## Dust, splinters, feathers, and the hen flying home.

const Crate := preload("res://crate.gd")
const PERCH := Vector2(-528, -222)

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
var _hen: float = -1.0
var _hen_from: Vector2 = Vector2.ZERO
var _t: float = 0.0


func _ready() -> void:
	z_index = 7


func clear() -> void:
	_bits.clear()
	_hen = -1.0


func hen_flies_home(from: Vector2) -> void:
	_hen = 0.0
	_hen_from = from


func dust(at: Vector2, amount: int, strength: float, color: Color = Color("e8d5b5")) -> void:
	for i: int in amount:
		var v: Vector2 = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-0.8, 0.0)) * 130.0 * strength
		_add(at + Vector2(_rng.randf_range(-8, 8), 0), v, _rng.randf_range(0.25, 0.6), _rng.randf_range(2.5, 6.0) * strength + 1.0, color, -0.02, 0)


func splinters(at: Vector2, amount: int, color: Color) -> void:
	for i: int in amount:
		var v: Vector2 = Vector2.from_angle(_rng.randf_range(-PI, 0.0)) * _rng.randf_range(90, 300)
		_add(at, v, _rng.randf_range(0.4, 0.9), _rng.randf_range(3, 7), color, 0.7, 1)


func feathers(at: Vector2, amount: int) -> void:
	for i: int in amount:
		var v: Vector2 = Vector2.from_angle(_rng.randf_range(-PI, 0.0)) * _rng.randf_range(40, 170)
		_add(at, v, _rng.randf_range(0.9, 1.8), _rng.randf_range(4, 7), Color("fffaf0"), 0.07, 2)


func poof(at: Vector2) -> void:
	for i: int in 16:
		var v: Vector2 = Vector2.from_angle(_rng.randf_range(0, TAU)) * _rng.randf_range(30, 170)
		_add(at, v, _rng.randf_range(0.6, 1.2), _rng.randf_range(10, 24), Color("fff2ea"), 0.0, 0)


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
	if _hen >= 0.0 and _hen < 1.0:
		var before: float = _hen
		_hen = minf(1.0, _hen + dt / 2.4)
		if int(before * 12.0) != int(_hen * 12.0):
			feathers(_hen_at(), 1)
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


func _hen_at() -> Vector2:
	return _hen_from.bezier_interpolate(Vector2(760, -100), Vector2(-100, -520), PERCH, smoothstep(0.0, 1.0, _hen))


func _draw() -> void:
	for b: Bit in _bits:
		var k: float = b.life / b.full
		var c: Color = Color(b.color, minf(1.0, k * 1.6) * (0.75 if b.shape == 0 else 1.0))
		if b.shape == 0:
			draw_circle(b.p, b.size * (1.5 - k * 0.6), c)
		else:
			var turn: float = b.full * 40.0 + _t * (9.0 if b.shape == 1 else 4.0)
			var d: Vector2 = Vector2.from_angle(turn) * b.size
			draw_line(b.p - d, b.p + d, c, 3.0 if b.shape == 1 else 4.5)
	if _hen >= 0.0:
		var p: Vector2 = _hen_at()
		var flying: bool = _hen < 1.0
		var flap: float = sin(_t * 34.0) * 13.0 if flying else 5.0
		if flying:
			draw_line(p + Vector2(0, 6), p + Vector2(-14, 4 - flap), Color("e6dac8"), 8.0)
		Crate.draw_hen_head(self, p, 1.0, flying)
		draw_line(p + Vector2(-2, 8), p + Vector2(-15, 8 - flap * 0.6), Color("e6dac8"), 7.0)
