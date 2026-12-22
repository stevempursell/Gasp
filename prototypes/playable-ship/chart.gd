extends Control
## The chart in the logbook: the whole voyage seen from the side. The storm is the dark below, each place you've
## found is marked and named, the one you're heading for is ringed, and the little ship is you.

const T := preload("res://tuning.gd")
const World := preload("res://world.gd")
const Planet := preload("res://planet.gd")
const Cities := preload("res://cities.gd")

const PAPER := Color("e6d6ae")
const INK := Color("3a2c22")
const STORM := Color("4a4466")
const AMBER := Color("c9772e")
const ACROSS := Vector2(-80.0, 2330.0)
const HIGH := Vector2(-95.0, 135.0)

## Where the ship is: how far across, and how high.
var ship: Vector2 = Vector2.ZERO
## The stretches of sky you've been in, by key. The game keeps this up to date, and their names go on the paper.
static var been: Dictionary[String, bool] = {}
## The place being pointed at on the map room's screen, by its id. 0 is home, -1 none.
var look: int = -1
var _font: Font
## Kept here, because a picture nobody holds is thrown away before it reaches the screen.
var _paper: Texture2D


func _ready() -> void:
	_font = ThemeDB.fallback_font
	custom_minimum_size = Vector2(760, 210)
	clip_contents = true


## Where a place in the sky goes on the paper.
func spot(at: Vector2) -> Vector2:
	var x: float = remap(at.x, ACROSS.x, ACROSS.y, 14.0, size.x - 14.0)
	var y: float = remap(at.y, _low, HIGH.y, size.y - 12.0, 12.0)
	return Vector2(x, y)


func _draw() -> void:
	# The paper goes on down as far as anything on it: a wreck lying under the fire, or you.
	_low = HIGH.x
	if World.open:
		_low = minf(_low, ship.y - 14.0)
		for p: Dictionary in _known():
			_low = minf(_low, float(p["at"].y) - 14.0)
		for t: Dictionary in World.known_cities():
			_low = minf(_low, (World.city_place(t)["at"] as Vector2).y - 22.0)
	# The painted chart: cream paper above, the storm washed in below. It's placed so the wash's edge sits on the storm's top.
	var storm_y: float = spot(Vector2(0, T.STORM_TOP)).y
	if _paper == null and ResourceLoader.exists("res://pictures/hud/chart.png"):
		_paper = load("res://pictures/hud/chart.png")
	if _paper != null:
		var paper: Texture2D = _paper
		var h: float = maxf((size.y - storm_y) / 0.28, size.x / 2.357) + 6.0
		var w: float = h * 2.357
		draw_texture_rect(paper, Rect2((size.x - w) * 0.5, storm_y - h * 0.72, w, h), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		draw_rect(Rect2(0.0, storm_y, size.x, size.y - storm_y), Color(STORM, 0.9))
	draw_rect(Rect2(Vector2.ZERO, size), INK, false, 3.0)
	draw_string(_font, Vector2(20.0, size.y - 14.0), "the storm", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)
	if World.open:
		_draw_open()
		return
	_words("clear sky", Vector2(20.0, 24.0), 13, Color(INK, 0.6))
	# The way from place to place, as far as you know it.
	var known: int = mini(World.index, World.PLACES.size() - 1)
	var last: Vector2 = spot(Vector2(0.0, 50.0))
	for i: int in known + 1:
		var p: Vector2 = spot(World.PLACES[i]["at"])
		draw_dashed_line(last, p, Color(INK, 0.55), 1.5, 6.0)
		last = p
	for i: int in known + 1:
		var place: Dictionary = World.PLACES[i]
		var p: Vector2 = spot(place["at"])
		var here: bool = i == World.index and not World.ended
		if here:
			draw_arc(p, 9.0, 0.0, TAU, 20, AMBER, 2.0)
			draw_circle(p, 4.0, AMBER)
		else:
			draw_circle(p, 4.5, INK)
			draw_line(p + Vector2(-6, -6), p + Vector2(6, 6), INK, 1.5)
			draw_line(p + Vector2(-6, 6), p + Vector2(6, -6), INK, 1.5)
		var name: String = place["name"]
		var w: float = _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var under: bool = i % 2 == 1
		var at: Vector2 = Vector2(clampf(p.x - w * 0.5, 8.0, size.x - w - 8.0), p.y + (24.0 if under else -14.0))
		_words(name, at, 14, AMBER.darkened(0.25) if here else INK)
	# Side wrecks you've been to, and the one you're at.
	for i: int in World.SIDES.size():
		if not World.sides_done.has(i) and World.detour != i:
			continue
		var sp: Vector2 = spot(World.SIDES[i]["at"])
		if World.detour == i:
			draw_arc(sp, 7.0, 0.0, TAU, 16, AMBER, 2.0)
		draw_circle(sp, 3.0, Color(INK, 0.75))
		_words(String(World.SIDES[i]["name"]), sp + Vector2(8.0, 4.0), 12, Color(INK, 0.75))
	if known + 1 < World.PLACES.size() and not World.ended:
		_words("?", last + Vector2(60.0, 6.0), 18, Color(INK, 0.5))
	# You.
	var me: Vector2 = spot(ship)
	draw_colored_polygon(PackedVector2Array([me + Vector2(-9, -2), me + Vector2(9, -2), me + Vector2(5, 4), me + Vector2(-6, 4)]), INK)
	draw_circle(me + Vector2(-1, -8), 5.5, INK)
	draw_circle(me + Vector2(-1, -8), 3.5, Color("c94a3a"))


## The open sky: the city in the middle, the wrecks your jobs have put out there, and you. The paper is centred on
## the city, and as wide as the furthest wreck needs.
var _low: float = HIGH.x
var _mid: float = 0.0
var _half: float = 700.0


## How far off you can see a wreck nobody's told you about. The game keeps this up to date.
static var sight: float = 70.0

## What goes on the paper: everywhere but the wrecks you haven't seen. The map room lists the same ones.
func _known() -> Array[Dictionary]:
	return World.live.filter(func(p: Dictionary) -> bool: return not p.get("random", false) or (p["at"] as Vector2).distance_to(ship) < sight or int(p["id"]) == World.target)


func _sky_spot(at: Vector2) -> Vector2:
	var x: float = remap(at.x, _mid - _half, _mid + _half, 14.0, size.x - 14.0)
	var y: float = remap(at.y, _low, HIGH.y, size.y - 12.0, 12.0)
	return Vector2(x, y)


func _wide(text: String) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x


func _draw_open() -> void:
	_mid = World.HOME["at"].x
	_half = 600.0
	for p: Dictionary in _known():
		_half = maxf(_half, absf(float(p["at"].x) - _mid) + 120.0)
	for t: Dictionary in World.known_cities():
		_half = maxf(_half, absf((World.city_place(t)["at"] as Vector2).x - _mid) + 90.0)
	_half = maxf(_half, absf(ship.x - _mid) + 80.0)
	# The names of the skies you've been in, along the foot of the paper, with a dotted line where one gives way to the next.
	var from: float = -INF
	for s: Dictionary in Planet.SKIES:
		var a: float = maxf(from, _mid - _half)
		var b: float = minf(float(s["to"]), _mid + _half)
		from = float(s["to"])
		if not been.has(s["key"]) or b <= a:
			continue
		var ax: float = _sky_spot(Vector2(a, 0)).x
		var bx: float = _sky_spot(Vector2(b, 0)).x
		for edge: float in [ax, bx]:
			if edge > 16.0 and edge < size.x - 16.0:
				draw_dashed_line(Vector2(edge, 6.0), Vector2(edge, size.y - 6.0), Color(INK, 0.3), 1.2, 4.0)
		# Just "Rattles" on the paper: there isn't space for every "The". A narrow one's name goes on two lines.
		var short: String = String(s["name"]).trim_prefix("The ")
		var lines: PackedStringArray = PackedStringArray([short])
		if _wide(short) > bx - ax - 4.0:
			lines = short.split(" ")
		for k: int in lines.size():
			var w: float = _wide(lines[k])
			if w <= bx - ax:
				draw_string(_font, Vector2(clampf((ax + bx - w) * 0.5, 8.0, size.x - w - 8.0), 17.0 + 13.0 * float(k)), lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(INK, 0.7))
	var home: Vector2 = _sky_spot(World.HOME["at"])
	draw_rect(Rect2(home + Vector2(-10, -6), Vector2(20, 10)), INK)
	draw_rect(Rect2(home + Vector2(-6, -16), Vector2(4, 10)), INK)
	draw_rect(Rect2(home + Vector2(2, -20), Vector2(4, 14)), INK)
	_words(String(World.HOME["name"]), home + Vector2(-34.0, 22.0), 14, AMBER.darkened(0.25) if World.target == 0 else INK)
	if look == 0:
		draw_arc(home + Vector2(0, -5), 18.0, 0.0, TAU, 28, Color("b0302a"), 2.5)
	for t: Dictionary in World.known_cities():
		var id: int = Cities.target_of(t["key"])
		var ink: Color = AMBER.darkened(0.25) if World.target == id else INK
		var foot: Vector2 = Vector2.ZERO
		for i: int in (t["piers"] as Array).size():
			# One little town for each of its streets, one over another.
			var tp: Vector2 = _sky_spot(World.city_place(t)["at"] if i == 0 else World.pier_at(t["piers"][i]["key"]))
			if i == 0:
				foot = tp
			else:
				draw_line(tp, foot, ink, 2.0)
			draw_rect(Rect2(tp + Vector2(-7, -4), Vector2(14, 7)), ink)
			draw_rect(Rect2(tp + Vector2(-4, -11), Vector2(3, 7)), ink)
			draw_rect(Rect2(tp + Vector2(2, -13), Vector2(3, 9)), ink)
		if look == id:
			draw_arc(foot + Vector2(0, -4), 15.0, 0.0, TAU, 28, Color("b0302a"), 2.5)
		var called: String = String(t["name"]) + ("?" if t.get("wanders", false) else "")
		var tw: float = _font.get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_words(called, Vector2(clampf(foot.x - tw * 0.5, 8.0, size.x - tw - 8.0), minf(foot.y + 17.0, size.y - 6.0)), 14, ink)
	for p: Dictionary in _known():
		var sp: Vector2 = _sky_spot(p["at"])
		if look == int(p["id"]):
			draw_arc(sp, 14.0, 0.0, TAU, 28, Color("b0302a"), 2.5)
		var here: bool = int(p["id"]) == World.target
		draw_dashed_line(home, sp, Color(INK, 0.35), 1.2, 5.0)
		if here:
			draw_arc(sp, 9.0, 0.0, TAU, 20, AMBER, 2.0)
			draw_circle(sp, 4.0, AMBER)
		else:
			draw_circle(sp, 4.5, INK)
		var name: String = String(p["name"])
		var w: float = _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_words(name, Vector2(clampf(sp.x - w * 0.5, 8.0, size.x - w - 8.0), sp.y - 14.0), 14, AMBER.darkened(0.25) if here else INK)
	var me: Vector2 = _sky_spot(ship)
	draw_colored_polygon(PackedVector2Array([me + Vector2(-9, -2), me + Vector2(9, -2), me + Vector2(5, 4), me + Vector2(-6, 4)]), INK)
	draw_circle(me + Vector2(-1, -8), 5.5, INK)
	draw_circle(me + Vector2(-1, -8), 3.5, Color("c94a3a"))


func _words(text: String, at: Vector2, font_size: int, colour: Color) -> void:
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(PAPER, 0.85))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
