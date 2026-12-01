extends Node2D
## Rain in the storm, and streaks of wind that show which way you're going.

var storm: float = 0.0
var rise: float = 0.0
var speed: float = 0.0

var _t: float = 0.0
var _moved: Vector2 = Vector2.ZERO


func _process(dt: float) -> void:
	_t += dt
	_moved += Vector2(-speed, rise) * dt * 95.0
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
	if storm > 0.02:
		for i: int in int(70.0 * minf(1.0, storm * 1.6)):
			var x: float = 1000.0 - fposmod(float(i) * 173.9 + _t * (820.0 + fmod(float(i), 5.0) * 60.0), 2000.0)
			var y: float = fposmod(float(i) * 277.1 + _t * 560.0, 1300.0) - 650.0
			draw_line(Vector2(x, y), Vector2(x + 34.0, y - 22.0), Color(0.75, 0.8, 1.0, 0.12 + 0.15 * storm), 1.8)
