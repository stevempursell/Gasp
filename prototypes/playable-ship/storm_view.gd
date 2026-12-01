extends Node2D
## Draws the weather and the wrecks around the ship. They stay level with the sky, so they look tilted
## from a leaning ship. Everything is drawn where it really is: if you can see it, you can hit it.

const T := preload("res://tuning.gd")
const Flight := preload("res://flight.gd")
const Storm := preload("res://storm.gd")
const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")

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

var _t: float = 0.0


func _process(dt: float) -> void:
	_t += dt
	queue_redraw()


## Where a place in the sky is from the ship, in pixels, with the sky the right way up.
static func offset_to(flight_now: Flight, place: Vector2) -> Vector2:
	return Vector2(place.x - flight_now.x, flight_now.height - place.y) * T.UNIT


## Where the boiler sits on the wreck (its bottom edge).
static func boiler_spot(flight_now: Flight) -> Vector2:
	return offset_to(flight_now, T.WRECK) + Vector2(-75, -14)


## Where a salvage crate sits on the wreck (its bottom edge).
static func salvage_spot(flight_now: Flight, i: int) -> Vector2:
	return offset_to(flight_now, T.WRECK) + Vector2(T.SALVAGE[i][1], -14)


func _draw() -> void:
	_draw_floor()
	for c: Storm.Current in flight.storm.currents:
		_draw_current(c)
	for p: Storm.Patch in flight.storm.patches:
		_draw_patch(p)
	_draw_next_far_away()
	var w: Vector2 = offset_to(flight, T.WRECK)
	if absf(w.x) < 4200.0 and absf(w.y) < 2800.0:
		draw_set_transform(w + Vector2(0, sin(_t * 0.7) * 4.0), sin(_t * 0.4) * 0.02, Vector2.ONE)
		_draw_wreck()
		if flight.boiler == Flight.Boiler.ON_WRECK:
			var pulse: float = fmod(_t * 0.6, 1.0)
			draw_arc(Vector2(-75, -52), 48.0 + 70.0 * pulse, 0.0, TAU, 32, Color(1, 0.96, 0.8, 1.0 - pulse), 5.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if flight.boiler == Flight.Boiler.ON_WRECK:
			Ship.draw_boiler(self, boiler_spot(flight), 0.0, false, 0.0, _t)
		for i: int in salvage_left:
			_draw_salvage(i)
	if show_winch_reach > 0.0:
		_draw_winch_reach()


# --- Hot currents: glowing ribbons of gas that flow, with bright streaks showing which way ---

func _draw_floor() -> void:
	var top: float = (flight.height - T.FLOOR_TOP) * T.UNIT
	if top > 2600.0:
		return
	for k: int in 4:
		var y: float = top + 70.0 * float(k)
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in 33:
			var px: float = -3200.0 + 200.0 * float(i)
			var world: float = px + flight.x * T.UNIT
			pts.append(Vector2(px, y + sin(world * 0.0021 + _t * 0.4 + float(k)) * 40.0))
		pts.append(Vector2(3200, y + 2600.0))
		pts.append(Vector2(-3200, y + 2600.0))
		draw_colored_polygon(pts, Color(1.0, 0.45 + 0.1 * float(k), 0.16, 0.16))


func _draw_current(c: Storm.Current) -> void:
	var middle: float = Storm.gap(flight.x, c.x)
	if absf(middle) > c.half + 85.0 or absf(flight.height - c.h) > 70.0:
		return
	var steps: int = 34
	var rich: float = clampf(c.heat / 5.8, 0.3, 1.0)
	for layer: int in 4:
		var wide: float = [1.5, 1.0, 0.66, 0.3][layer]
		# A strip of triangles, so the thin ends always draw properly.
		var pts: PackedVector2Array = PackedVector2Array()
		var order: PackedInt32Array = PackedInt32Array()
		for i: int in steps + 1:
			var along: float = lerpf(-c.half, c.half, float(i) / float(steps))
			var y: float = (flight.height - flight.storm.current_height(c, along)) * T.UNIT
			var t: float = flight.storm.current_thickness(c, along) * T.UNIT * wide
			t *= 1.0 + 0.07 * sin(along * 0.5 + _t * 1.8 + float(layer))
			var px: float = (middle + along) * T.UNIT
			pts.append(Vector2(px, y - t))
			pts.append(Vector2(px, y + t))
			if i > 0:
				order.append_array(PackedInt32Array([i * 2 - 2, i * 2 - 1, i * 2, i * 2 - 1, i * 2 + 1, i * 2]))
		var col: Color = [Color("c2452a"), Color("e8702e"), HOT, HOTTER][layer]
		col.a = [0.2, 0.36, 0.5, 0.62][layer] * lerpf(0.75, 1.1, rich)
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, pts, PackedColorArray([col]))
	# Streaks. Richer currents have more.
	var way: float = signf(c.drift)
	for k: int in int(10.0 + 18.0 * rich):
		var q: float = fmod(float(k) * 0.618 + _t * 0.07, 1.0)
		var along: float = lerpf(-c.half * 0.93, c.half * 0.93, q if way > 0.0 else 1.0 - q)
		var lane: float = sin(float(k) * 4.1) * 0.75
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in 5:
			var a: float = along - way * 0.9 * float(i)
			if absf(a) < c.half:
				var y: float = flight.storm.current_height(c, a) + lane * flight.storm.current_thickness(c, a)
				pts.append(Vector2(middle + a, flight.height - y) * Vector2(T.UNIT, T.UNIT))
		if pts.size() > 1:
			draw_polyline(pts, Color(HOTTER, 0.75 * sin(q * PI)), 5.0)
			draw_circle(pts[0], 7.0, Color(HOTTER, 0.9 * sin(q * PI)))


# --- Rough patches: dark, spinning knots of cloud with jagged edges and lightning ---

func _draw_patch(p: Storm.Patch) -> void:
	var at: Vector2 = Vector2(Storm.gap(flight.x, p.x), flight.height - p.h) * T.UNIT
	if absf(at.x) > 3400.0 or absf(at.y) > 2300.0:
		return
	var r: float = p.r * T.UNIT
	var near: float = clampf(1.0 - (at.length() - r - 500.0) / 900.0, 0.0, 1.0)
	# A dark thunderhead, with lumps of cloud going round it. Its pale rim is where it starts to hit you.
	for layer: int in 3:
		var grow: float = [9.0, 0.0, 0.0][layer]
		var col: Color = [Color("a99ce8"), Color("2a2344"), Color("14102a")][layer]
		var out: float = [0.76, 0.76, 0.45][layer]
		draw_circle(at, r * out + grow, col)
		for k: int in 11:
			var a: float = TAU * float(k) / 11.0 + _t * (0.5 if layer < 2 else 0.9)
			var lump: float = r * (0.2 + 0.05 * sin(float(k) * 2.7 + p.phase))
			draw_circle(at + Vector2.from_angle(a) * r * (0.78 if layer < 2 else 0.42), lump + grow, col)
	for arm: int in 3:
		var curl: PackedVector2Array = PackedVector2Array()
		for k: int in 16:
			var q: float = float(k) / 15.0
			curl.append(at + Vector2.from_angle(TAU * float(arm) / 3.0 + _t * 1.7 + q * 3.4) * r * (0.08 + 0.8 * q))
		draw_polyline(curl, Color("cfc6ff", 0.75), 9.0)
	# Lightning. It flickers more when you're close.
	for k: int in 3:
		var beat: float = fmod(_t * (0.8 + near) + float(k) * 0.37 + p.phase, 1.0)
		if beat > 0.28:
			continue
		var a: float = floorf(_t * (0.8 + near) + float(k) * 0.37 + p.phase) * 2.1 + float(k) * 2.0
		var bolt: PackedVector2Array = PackedVector2Array()
		for i: int in 6:
			var q: float = 0.15 + 0.95 * float(i) / 5.0
			bolt.append(at + Vector2.from_angle(a + (0.16 if i % 2 == 0 else -0.16)) * r * q)
		draw_polyline(bolt, Color("fff6c8", 1.0 - beat * 3.0), 8.0)


# --- The wrecks ---

## Shows where the wreck needs to be. The marks turn solid when you're close enough and slow enough.
func _draw_winch_reach() -> void:
	var r: Rect2 = Flight.WINCH_REACH
	var a: float = show_winch_reach * (1.0 if wreck_ready else 0.8)
	var col: Color = Color(PAPER, a)
	for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var in_x: float = signf(r.get_center().x - corner.x)
		var in_y: float = signf(r.get_center().y - corner.y)
		for d: Vector2 in [Vector2(in_x, 0), Vector2(0, in_y)]:
			draw_line(corner, corner + d * 120.0, Color(DARK, a * 0.8), 26.0)
			draw_line(corner, corner + d * 120.0, col, 15.0)
	if wreck_ready:
		var ring: Vector2 = boiler_spot(flight) + Vector2(0, -39)
		draw_arc(ring, 84.0, 0.0, TAU, 32, col, 9.0)


## The same crates you bring aboard.
func _draw_salvage(i: int) -> void:
	var kind: int = Crate.Kind.PIPE + T.SALVAGE[i][0]
	var size: Vector2 = Crate.SIZES[kind]
	Crate.draw_box(self, kind, T.SALVAGE[i][2], salvage_spot(flight, i) - Vector2(0, size.y * 0.5), 0.0)


func _tint(c: Color, m: Color) -> Color:
	return Color(c.r, c.g, c.b, c.a * m.a)


func _draw_wreck() -> void:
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
	var away: Vector2 = offset_to(flight, T.NEXT_WRECK)
	var at: Vector2 = Vector2(clampf(away.x * 0.05, -900.0, 620.0), -440.0 + clampf(away.y * 0.08, -60.0, 160.0))
	draw_set_transform(at + Vector2(0, sin(_t * 0.6) * 5.0), -0.04, Vector2(0.95, 0.95))
	var m: Color = Color(1, 1, 1, clear)
	var body: PackedVector2Array = PackedVector2Array([
		Vector2(-190, -20), Vector2(-120, -20), Vector2(-120, -150), Vector2(-85, -190), Vector2(-50, -150),
		Vector2(-50, -20), Vector2(170, -20), Vector2(130, 60), Vector2(-140, 60)])
	var edge: PackedVector2Array = body.duplicate()
	edge.append(body[0])
	draw_colored_polygon(body, _tint(Color("4f6580"), m))
	draw_polyline(edge, _tint(DARK, m), 5.0)
	for p: Vector2 in [Vector2(-85, -140), Vector2(-85, -100), Vector2(-85, -60), Vector2(-90, 15), Vector2(-30, 20), Vector2(40, 20)]:
		var on: float = 0.65 + 0.35 * sin(_t * 1.7 + p.x + p.y)
		draw_rect(Rect2(p - Vector2(8, 10), Vector2(16, 20)), _tint(Color("ffe9a0") * Color(1, 1, 1, on), m))
	var size: Vector2 = T.TANKS[1]["size"]
	Ship.draw_tank(self, Vector2(60, -18), size, 0.55, _t, clear)
	var pulse: float = fmod(_t * 0.6, 1.0)
	draw_arc(Vector2(60, -18.0 - size.y * 0.5), 95.0 + 60.0 * pulse, 0.0, TAU, 32, Color(1, 0.96, 0.8, (1.0 - pulse) * clear), 5.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
