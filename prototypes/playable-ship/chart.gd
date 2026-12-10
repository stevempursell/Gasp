extends Control
## The chart in the logbook: the whole voyage seen from the side. The storm is the dark below, each place you've
## found is marked and named, the one you're heading for is ringed, and the little ship is you.

const T := preload("res://tuning.gd")
const World := preload("res://world.gd")

const PAPER := Color("e6d6ae")
const INK := Color("3a2c22")
const STORM := Color("4a4466")
const AMBER := Color("c9772e")
const ACROSS := Vector2(-80.0, 2330.0)
const HIGH := Vector2(-95.0, 135.0)

## Where the ship is: how far across, and how high.
var ship: Vector2 = Vector2.ZERO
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
	var y: float = remap(at.y, HIGH.x, HIGH.y, size.y - 12.0, 12.0)
	return Vector2(x, y)


func _draw() -> void:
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


func _words(text: String, at: Vector2, font_size: int, colour: Color) -> void:
	draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(PAPER, 0.85))
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
