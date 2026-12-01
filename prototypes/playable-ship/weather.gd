extends Node2D
## Rain in the storm, and streaks of wind that show whether you're going up or down.

var storm: float = 0.0
var rise: float = 0.0

var _t: float = 0.0
var _fall: float = 0.0


func _process(dt: float) -> void:
	_t += dt
	_fall += rise * dt * 95.0
	queue_redraw()


func _draw() -> void:
	# As you climb, the streaks go down past you. As you sink, they go up.
	var speed: float = clampf((absf(rise) - 0.8) / 4.0, 0.0, 1.0)
	if speed > 0.0:
		for i: int in 26:
			var x: float = fposmod(float(i) * 197.3, 1900.0) - 950.0
			var y: float = fposmod(float(i) * 331.7 + _fall * (1.0 + fmod(float(i), 3.0) * 0.35), 1300.0) - 650.0
			draw_line(Vector2(x, y), Vector2(x, y + 70.0 * speed), Color(1, 1, 1, 0.20 * speed), 2.5)
	if storm > 0.02:
		for i: int in int(90.0 * minf(1.0, storm * 1.6)):
			var x: float = 1000.0 - fposmod(float(i) * 173.9 + _t * (820.0 + fmod(float(i), 5.0) * 60.0), 2000.0)
			var y: float = fposmod(float(i) * 277.1 + _t * 560.0, 1300.0) - 650.0
			draw_line(Vector2(x, y), Vector2(x + 34.0, y - 22.0), Color(0.75, 0.8, 1.0, 0.16 + 0.2 * storm), 1.8)
