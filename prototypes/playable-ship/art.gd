extends RefCounted
## Small pictures that the ship, the crates and the screen all use: things in the stores, and the boiler.

const DARK := Color("231a26")
const COPPER := Color("b36a43")
const HOT := Color("ffb347")
const HOTTER := Color("ffe9a0")
## The boiler: how wide and tall it is.
const BOILER_SIZE := Vector2(68, 78)


## Something in the stores, with its middle at "at".
static func draw_thing(ci: CanvasItem, what: String, at: Vector2, s: float) -> void:
	match what:
		"pipe":
			draw_item(ci, 0, at, s)
		"part":
			draw_item(ci, 1, at, s)
		"scrap":
			draw_scrap(ci, at, s)
		"boiler":
			draw_boiler(ci, at + Vector2(0, 17) * s, 0.0, false, 1.0, 0.0, s * 0.44)
		"plans":
			draw_plans(ci, at, s)


## Bent bits of metal.
static func draw_scrap(ci: CanvasItem, at: Vector2, s: float) -> void:
	for p: Vector3 in [Vector3(-7, 5, 0.4), Vector3(7, 6, -0.6), Vector3(0, -5, 1.2)]:
		var pts: PackedVector2Array = PackedVector2Array()
		var inner: PackedVector2Array = PackedVector2Array()
		for k: int in 5:
			var d: Vector2 = Vector2.from_angle(p.z + TAU * float(k) / 5.0) * (1.0 if k % 2 == 0 else 0.6)
			pts.append(at + (Vector2(p.x, p.y) + d * 10.0) * s)
			inner.append(at + (Vector2(p.x, p.y) + d * 7.0) * s)
		ci.draw_colored_polygon(pts, DARK)
		ci.draw_colored_polygon(inner, Color("8d97a3").lerp(Color("b36a43"), 0.25 + 0.2 * p.z))


## A rolled-out plan, with lines on it.
static func draw_plans(ci: CanvasItem, at: Vector2, s: float) -> void:
	ci.draw_rect(Rect2(at + Vector2(-15, -11) * s, Vector2(30, 22) * s), DARK)
	ci.draw_rect(Rect2(at + Vector2(-13, -9) * s, Vector2(26, 18) * s), Color("6d9fd1"))
	ci.draw_rect(Rect2(at + Vector2(-8, -5) * s, Vector2(12, 10) * s), Color("e8f1ff"), false, 1.5 * s)
	ci.draw_line(at + Vector2(6, -5) * s, at + Vector2(10, -5) * s, Color("e8f1ff"), 1.5 * s)
	ci.draw_line(at + Vector2(6, 0) * s, at + Vector2(10, 0) * s, Color("e8f1ff"), 1.5 * s)
	ci.draw_circle(at + Vector2(-15, -11) * s, 3.0 * s, Color("d9c49a"))


## A piece of pipe, or a new part (a cog).
static func draw_item(ci: CanvasItem, what: int, at: Vector2, s: float) -> void:
	if what == 0:
		ci.draw_line(at + Vector2(-19, 0) * s, at + Vector2(19, 0) * s, DARK, 11.0 * s)
		ci.draw_line(at + Vector2(-17, 0) * s, at + Vector2(17, 0) * s, COPPER.lightened(0.15), 7.0 * s)
		for x: float in [-15.0, 15.0]:
			ci.draw_line(at + Vector2(x, -6) * s, at + Vector2(x, 6) * s, Color("ffd98a"), 4.0 * s)
		return
	for k: int in 8:
		var d: Vector2 = Vector2.from_angle(TAU * float(k) / 8.0)
		ci.draw_line(at, at + d * 16.0 * s, DARK, 7.0 * s)
	ci.draw_circle(at, 12.0 * s, DARK)
	ci.draw_circle(at, 9.5 * s, Color("ffd98a"))
	ci.draw_circle(at, 4.0 * s, DARK)


static func draw_boiler(ci: CanvasItem, at: Vector2, turn: float, is_fixed: bool, mended: float, t: float, s: float = 1.0) -> void:
	ci.draw_set_transform(at, turn, Vector2.ONE * s)
	var h: Vector2 = BOILER_SIZE
	var shell: Color = Color("7a6a68").lerp(Color("d58a50"), 1.0 if is_fixed else clampf(mended, 0.0, 1.0) * 0.7)
	for x: float in [-24.0, 18.0]:
		ci.draw_rect(Rect2(x, -8, 7, 8), DARK)
	ci.draw_rect(Rect2(-h.x * 0.5 - 3, -h.y + 5, h.x + 6, h.y - 10), DARK)
	ci.draw_circle(Vector2(0, -h.y + 14), 27.0, DARK)
	ci.draw_circle(Vector2(0, -h.y + 14), 24.0, shell.lightened(0.08))
	ci.draw_rect(Rect2(-h.x * 0.5, -h.y + 14, h.x, h.y - 22), shell)
	ci.draw_rect(Rect2(-h.x * 0.5 + 5, -h.y + 16, 8, h.y - 28), shell.lightened(0.25))
	for y: float in [-h.y + 20.0, -15.0]:
		ci.draw_line(Vector2(-h.x * 0.5, y), Vector2(h.x * 0.5, y), DARK, 3.0)
		for k: int in 5:
			ci.draw_circle(Vector2(-26 + 13 * k, y + 5), 1.7, DARK)
	ci.draw_circle(Vector2(2, -34), 16.0, DARK)
	if is_fixed:
		ci.draw_circle(Vector2(2, -34), 13.0, HOT)
		ci.draw_circle(Vector2(2, -32 + sin(t * 11.0)), 8.0, HOTTER)
	else:
		ci.draw_circle(Vector2(2, -34), 13.0, Color("2d2231"))
		# Cracks close as it's mended.
		if mended < 0.95:
			var crack: PackedVector2Array = PackedVector2Array([
				Vector2(30, -62), Vector2(20, -54), Vector2(24, -46), Vector2(17, -38), Vector2(22, -28), Vector2(14, -20)])
			ci.draw_polyline(crack.slice(0, 2 + int((1.0 - mended) * 4.0)), DARK, 4.0)
	for k: int in 3:
		ci.draw_line(Vector2(-6 + 8 * k, -46), Vector2(-6 + 8 * k, -22), DARK, 2.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
