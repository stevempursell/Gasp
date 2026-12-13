extends RefCounted
## Your crowns, wherever they're shown: the painted coin, the number beside it that counts up or down when it changes,
## what you still owe, and "+55" or "-60" for a moment afterwards. One purse is shared by the HUD and every counter,
## so it always says the same thing.

const COIN: Texture2D = preload("res://pictures/hud/coin.png")
const INK := Color("1d1722")
const CREAM := Color("f6ead0")
const GOLD := Color("ffd98a")
const GREEN := Color("b8e6b0")
const RED := Color("ff9d86")
const SHOWS := 2.6               ## Seconds the change stays up.

var have: int = 0
var owed: int = 0
var shown: float = -1.0          ## The number on show, on its way to what you have. Less than 0 is not known yet.
var change: int = 0
var age: float = 99.0


## A new voyage or a loaded one: whatever's in it now was always there.
func forget() -> void:
	shown = -1.0
	change = 0
	age = 99.0


func follow(money: int, debt: int, dt: float) -> void:
	owed = debt
	if shown < 0.0:
		have = money
		shown = money
	if money != have:
		# Two sales in a row are one sum, but paying and being paid are never mixed together.
		change = (change if age < 1.0 and signi(change) == signi(money - have) else 0) + money - have
		have = money
		age = 0.0
	age += dt
	shown = move_toward(shown, have, maxf(12.0, absf(have - shown) * 5.0) * dt)


static func _wide(font: Font, text: String, px: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func coin(ci: CanvasItem, at: Vector2, r: float, strong: float = 1.0) -> void:
	ci.draw_texture_rect(COIN, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, strong))


## A coin and a number, with the middle of its right-hand end at "at" (or its left-hand end). Gives back how wide it is.
static func sum(ci: CanvasItem, font: Font, text: String, at: Vector2, px: int, colour: Color, from_left: bool = false) -> float:
	var r: float = px * 0.55
	var wide: float = r * 2.0 + 5.0 + _wide(font, text, px)
	var x: float = at.x if from_left else at.x - wide
	coin(ci, Vector2(x + r, at.y), r, colour.a)
	ci.draw_string(font, Vector2(x + r * 2.0 + 5.0, at.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)
	return wide


func _owed_words() -> String:
	return "%d owed" % owed if owed > 0 else ""


func size(font: Font) -> Vector2:
	var number: float = maxf(_wide(font, str(roundi(shown)), 25), _wide(font, str(have), 25))
	return Vector2(52.0 + number + (_wide(font, _owed_words(), 14) + 14.0 if owed > 0 else 0.0), 40.0)


## The whole purse on its plate, with its top left corner at "at". The change shows under it, or to its left.
func draw(ci: CanvasItem, font: Font, at: Vector2, beside: bool = false) -> void:
	var box := Rect2(at, size(font))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.09, 0.085, 0.11, 0.86)
	plate.border_color = Color("c08a55").lerp(GOLD, clampf(1.0 - age, 0.0, 1.0))
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(6)
	ci.draw_style_box(plate, box)
	var bump: float = 1.0 + 0.22 * exp(-age * 4.0) * absf(cos(age * 11.0))
	coin(ci, box.position + Vector2(22, 20), 14.0 * bump)
	var colour: Color = CREAM if age > 1.0 else (GOLD if change > 0 else RED)
	var base: float = 20.0 + (font.get_ascent(25) - font.get_descent(25)) * 0.5
	ci.draw_string(font, box.position + Vector2(42, base), str(roundi(shown)), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, colour)
	if owed > 0:
		ci.draw_string(font, Vector2(box.end.x - 10.0 - _wide(font, _owed_words(), 14), at.y + base), _owed_words(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(CREAM, 0.7))
	if age < SHOWS and change != 0:
		var words: String = "%s%d" % ["+" if change > 0 else "\u2212", absi(change)]
		var fade: float = clampf((SHOWS - age) / 0.5, 0.0, 1.0)
		var wide: float = _wide(font, words, 20) + 34.0
		var to: Vector2 = Vector2(at.x - wide - 10.0, at.y + 6.0) if beside else Vector2(at.x + 4.0, box.end.y + 6.0 + 8.0 * exp(-age * 6.0))
		ci.draw_rect(Rect2(to, Vector2(wide, 28)), Color(INK, 0.85 * fade))
		sum(ci, font, words, to + Vector2(5, 14), 20, Color(GREEN if change > 0 else RED, fade), true)
