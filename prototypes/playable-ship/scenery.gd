extends Node2D
## The two wrecks. They stay level with the sky, so they look tilted from a leaning ship.
## The closer you are to a wreck's height, the bigger it looks.

const T := preload("res://tuning.gd")
const Flight := preload("res://flight.gd")
const Ship := preload("res://ship.gd")

const DARK := Color("231a26")

var flight: Flight
var next_seen: float = 0.0

var _t: float = 0.0


func _process(dt: float) -> void:
	_t += dt
	queue_redraw()


static func wreck_at(height: float) -> Vector2:
	var up: float = T.WRECK_HEIGHT - height
	return Vector2(770.0 - absf(up) * 4.0, -150.0 - up * 10.0)


static func wreck_scale(height: float) -> float:
	return clampf(1.0 - absf(T.WRECK_HEIGHT - height) / 60.0, 0.35, 1.0)


## Where the boiler sits on the wreck (its bottom edge), with the sky the right way up.
static func boiler_spot(height: float) -> Vector2:
	return wreck_at(height) + Vector2(-75, -14) * wreck_scale(height)


func _draw() -> void:
	var haze: float = clampf(1.0 - flight.in_storm() * 6.0, 0.0, 1.0)
	if haze > 0.0:
		var s: float = wreck_scale(flight.height)
		var fade: float = haze * clampf(s + 0.15, 0.6, 1.0)
		draw_set_transform(wreck_at(flight.height) + Vector2(0, sin(_t * 0.7) * 4.0), sin(_t * 0.4) * 0.02, Vector2(s, s))
		_draw_wreck(Color(1, 1, 1, fade))
		if flight.boiler == Flight.Boiler.ON_WRECK:
			# Its rings make it easier to notice from far below.
			var pulse: float = fmod(_t * 0.6, 1.0)
			draw_arc(Vector2(-75, -52), 48.0 + 50.0 * pulse, 0.0, TAU, 32, Color(1, 0.96, 0.8, (1.0 - pulse) * fade), 4.0)
	if next_seen > 0.0:
		var up: float = T.NEXT_WRECK_HEIGHT - flight.height
		# It sits in the gap between the balloons, where it's easy to see.
		var s2: float = clampf(0.82 - absf(up) / 50.0, 0.4, 0.82)
		draw_set_transform(Vector2(0.0, -375.0 - clampf(up, -6.0, 14.0) * 6.0 + sin(_t * 0.6) * 5.0), -0.04, Vector2(s2, s2))
		_draw_next(next_seen * haze)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if flight.boiler == Flight.Boiler.ON_WRECK and haze > 0.0:
		var b: float = wreck_scale(flight.height)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if b > 0.85:
			Ship.draw_boiler(self, boiler_spot(flight.height), 0.0, false, 0.0, _t)


func _tint(c: Color, m: Color) -> Color:
	return Color(c.r, c.g, c.b, c.a * m.a)


func _draw_wreck(m: Color) -> void:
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


func _draw_next(a: float) -> void:
	var m: Color = Color(1, 1, 1, a)
	# Bigger and stranger, with a tall tower and some lights still on.
	var body: PackedVector2Array = PackedVector2Array([
		Vector2(-150, -20), Vector2(-60, -20), Vector2(-60, -150), Vector2(-25, -190), Vector2(10, -150), Vector2(10, -20),
		Vector2(150, -20), Vector2(110, 60), Vector2(-100, 60)])
	var edge: PackedVector2Array = body.duplicate()
	edge.append(body[0])
	draw_colored_polygon(body, _tint(Color("4f6580"), m))
	draw_polyline(edge, _tint(DARK, m), 5.0)
	draw_circle(Vector2(90, -62), 44.0, _tint(DARK, m))
	draw_circle(Vector2(90, -62), 39.0, _tint(Color("b9e3ea"), m))
	draw_arc(Vector2(90, -62), 26.0, 3.4, 4.6, 10, _tint(Color("ffffff"), m), 5.0)
	for p: Vector2 in [Vector2(-25, -140), Vector2(-25, -100), Vector2(-25, -60), Vector2(-90, 15), Vector2(-30, 20), Vector2(40, 20)]:
		var on: float = 0.65 + 0.35 * sin(_t * 1.7 + p.x + p.y)
		draw_rect(Rect2(p - Vector2(8, 10), Vector2(16, 20)), _tint(Color("ffe9a0") * Color(1, 1, 1, on), m))
	draw_line(Vector2(-25, -190), Vector2(-25, -235), _tint(DARK, m), 4.0)
	var pulse: float = fmod(_t * 0.7, 1.0)
	draw_arc(Vector2(-25, -238), 6.0 + 34.0 * pulse, 0.0, TAU, 24, Color(1, 0.96, 0.8, (1.0 - pulse) * a), 3.0)
