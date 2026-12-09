extends RefCounted
## Small pictures that the ship, the crates and the screen all use: things in the stores, and the boiler.

const DARK := Color("231a26")
const COPPER := Color("b36a43")
const HOT := Color("ffb347")
const HOTTER := Color("ffe9a0")
## The boiler: how wide and tall it is.
const BOILER_SIZE := Vector2(68, 78)
## Where the fire shows in the boiler's picture, from the middle of its foot.
const BOILER_FIRE := Vector2(4.75, -19.0)
static var _boiler: Texture2D = null
## Picture art is drawn at the scale of the source picture (the player is 49 x 107 texels there) and goes in the world
## at this many texels to each world unit, so the game's sizes, speeds and checks don't change. At T.ZOOM_HOME (2.0),
## one texel is one screen pixel.
const TEXELS_PER_UNIT := 2.0


static var _rope: Texture2D = null


## A painted rope from a to b. It sags by "sag" in the middle and sways a little with "sway" (pass the time).
## Call it from a _draw(). It leaves the canvas's transform cleared.
static func rope(ci: CanvasItem, a: Vector2, b: Vector2, thick: float = 5.0, sag: float = 0.0, sway: float = 0.0) -> void:
	if _rope == null:
		_rope = load("res://pictures/props/rope.png")
	var tw: float = float(_rope.get_width())
	var th: float = float(_rope.get_height())
	var per: float = th / thick          # Texels of rope to each unit of length.
	var length: float = a.distance_to(b)
	if length < 1.0:
		return
	var mid: Vector2 = (a + b) * 0.5 + Vector2(sin(sway * 1.3) * minf(sag, 14.0) * 0.35, sag)
	var steps: int = 1 if sag == 0.0 else clampi(int(length / 14.0), 4, 28)
	var u: float = 0.0
	var from: Vector2 = a
	for k: int in steps:
		var q: float = float(k + 1) / float(steps)
		var to: Vector2 = a.lerp(mid, q).lerp(mid.lerp(b, q), q)
		var left: float = from.distance_to(to)
		var at: Vector2 = from
		var way: Vector2 = (to - from).normalized()
		# One stretch of texture at a time, so a long straight run doesn't smear a short piece of rope along it.
		while left > 0.01:
			var piece: float = minf(left, (tw - u) / per)
			ci.draw_set_transform(at, way.angle(), Vector2.ONE)
			ci.draw_texture_rect_region(_rope, Rect2(0.0, -thick * 0.5, piece + 0.6, thick), Rect2(u, 0.0, piece * per, th))
			at += way * piece
			left -= piece
			u += piece * per
			if u >= tw - 0.5:
				u = 0.0
		from = to
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A sprite for picture art, the right size in the world and with crisp pixels. Put its middle where it goes.
static func sprite(texture: Texture2D) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.texture = texture
	s.scale = Vector2.ONE / TEXELS_PER_UNIT
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return s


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
		"plans", "finds":
			draw_plans(ci, at, s)
		"drawing":
			# A rolled drawing.
			ci.draw_line(at + Vector2(-13, 6) * s, at + Vector2(13, -6) * s, DARK, 11.0 * s)
			ci.draw_line(at + Vector2(-12, 5.5) * s, at + Vector2(12, -5.5) * s, Color("6d9fd1"), 7.5 * s)
			ci.draw_circle(at + Vector2(12, -5.5) * s, 4.2 * s, Color("e8f1ff"))
			ci.draw_line(at + Vector2(-3, -3) * s, at + Vector2(3, 5) * s, Color("d9534a"), 2.5 * s)
		"sample":
			# A stoppered jar of air.
			ci.draw_rect(Rect2(at + Vector2(-8, -8) * s, Vector2(16, 20) * s), DARK)
			ci.draw_rect(Rect2(at + Vector2(-6, -6) * s, Vector2(12, 16) * s), Color("8fd6c8"))
			ci.draw_rect(Rect2(at + Vector2(-6, -6) * s, Vector2(4, 16) * s), Color("c9f2ea"))
			ci.draw_rect(Rect2(at + Vector2(-5, -13) * s, Vector2(10, 6) * s), Color("a8713f"))
		"instrument":
			# A brass dial.
			ci.draw_circle(at, 12.0 * s, DARK)
			ci.draw_circle(at, 10.0 * s, Color("c9a04e"))
			ci.draw_circle(at, 7.0 * s, Color("f3ead2"))
			ci.draw_line(at, at + Vector2(4, -5) * s, DARK, 1.8 * s)
		"tank":
			draw_upgrade_tank(ci, at, s)
		"propeller":
			draw_upgrade_propeller(ci, at, s)
		"plates":
			draw_upgrade_plates(ci, at, s)


## A tall copper tank with bands and a glass strip.
static func draw_upgrade_tank(ci: CanvasItem, at: Vector2, s: float) -> void:
	ci.draw_rect(Rect2(at + Vector2(-12, -17) * s, Vector2(24, 34) * s), DARK)
	ci.draw_rect(Rect2(at + Vector2(-10, -15) * s, Vector2(20, 30) * s), COPPER)
	ci.draw_rect(Rect2(at + Vector2(-3, -11) * s, Vector2(6, 22) * s), HOT)
	ci.draw_rect(Rect2(at + Vector2(-3, -11) * s, Vector2(6, 8) * s), DARK.lightened(0.15))
	for y: float in [-9.0, 9.0]:
		ci.draw_line(at + Vector2(-12, y) * s, at + Vector2(12, y) * s, Color("ffd98a"), 2.5 * s)


## Three brass blades on a hub.
static func draw_upgrade_propeller(ci: CanvasItem, at: Vector2, s: float) -> void:
	for k: int in 3:
		var d: Vector2 = Vector2.from_angle(TAU * float(k) / 3.0 - 0.5)
		var side: Vector2 = d.orthogonal()
		var blade: PackedVector2Array = PackedVector2Array([at, at + (d * 17.0 + side * 6.0) * s, at + d * 19.0 * s, at + (d * 12.0 - side * 4.0) * s])
		ci.draw_colored_polygon(blade, Color("e0b04a"))
		blade.append(at)
		ci.draw_polyline(blade, DARK, 2.0 * s)
	ci.draw_circle(at, 5.5 * s, DARK)
	ci.draw_circle(at, 3.5 * s, Color("ffd98a"))


## A stack of riveted iron plates.
static func draw_upgrade_plates(ci: CanvasItem, at: Vector2, s: float) -> void:
	for k: int in 3:
		var p: Vector2 = at + Vector2(-15 + 3 * k, 5 - 8 * k) * s
		ci.draw_rect(Rect2(p, Vector2(28, 9) * s), DARK)
		ci.draw_rect(Rect2(p + Vector2(1.5, 1.5) * s, Vector2(25, 6) * s), Color("8d97a3").darkened(0.1 * float(2 - k)))
		for x: float in [4.0, 24.0]:
			ci.draw_circle(p + Vector2(x, 4.5) * s, 1.3 * s, DARK)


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
	# The picture stands on "at", in the middle. Cold, it's dull and its fire is out.
	if _boiler == null:
		_boiler = load("res://pictures/boiler.png")
	ci.draw_set_transform(at, turn, Vector2.ONE * s)
	var size: Vector2 = _boiler.get_size() / TEXELS_PER_UNIT
	var lit: float = 1.0 if is_fixed else clampf(mended, 0.0, 1.0) * 0.5
	var box: Rect2 = Rect2(Vector2(-size.x * 0.5, -size.y), size)
	ci.draw_texture_rect(_boiler, box, false, Color(0.62, 0.62, 0.74).lerp(Color.WHITE, lit))
	if is_fixed:
		var glow: Color = HOTTER
		glow.a = 0.16 + 0.1 * sin(t * 11.0)
		ci.draw_rect(Rect2(BOILER_FIRE - Vector2(7, 7), Vector2(14, 14)), glow)
	else:
		ci.draw_rect(Rect2(BOILER_FIRE - Vector2(7.5, 7.5), Vector2(15, 15)), Color(0.12, 0.09, 0.13, 0.82))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
