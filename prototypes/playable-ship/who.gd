extends Control
## Who's who, the logbook's second page. A row of faces along the top, only of people you've met, and the card of the one
## you've picked: their portrait, what they're like, the thing they're never without, and everything they've told you.
## Left and right pick somebody, up and down scroll what they've said. Back goes to the front of the logbook.

const People := preload("res://people.gd")
const Hud := preload("res://hud.gd")

signal closed

const PAGE := Vector2(1280.0, 800.0)
const BOX := Rect2(548.0, 128.0, 700.0, 616.0)
const GOLD := Color("ffd98a")
const PAPER := Color("fff4dc")
const BRASS := Color("c08a55")
const INK := Color("482f20")

## Who you've met, in the order you met them, and what they've said: {"who", "text"} in the order it was said.
var met: Array[String] = []
var heard: Array[Dictionary] = []
## The ones whose card has something on it you haven't seen.
var fresh: Dictionary[String, bool] = {}
var pick: int = 0
var left_word: String = "A D"
var up_word: String = "W S"
var back_word: String = "E"
var _rects: Array[Rect2] = []
var _scroll: float = 0.0
var _most: float = 0.0
var _font: Font
var _cog: Texture2D = preload("res://pictures/hud/cog.png")


func _ready() -> void:
	_font = ThemeDB.fallback_font
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func open() -> void:
	# It opens on whoever spoke last, if you haven't read it.
	for i: int in range(heard.size() - 1, -1, -1):
		if fresh.has(heard[i]["who"]):
			pick = met.find(heard[i]["who"])
			break
	pick = clampi(pick, 0, maxi(0, met.size() - 1))
	_turn(pick)
	visible = true


func _turn(to: int) -> void:
	pick = clampi(to, 0, met.size() - 1)
	fresh.erase(met[pick])
	_scroll = 0.0


func take(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed:
		if click.button_index == MOUSE_BUTTON_LEFT:
			for i: int in _rects.size():
				if _rects[i].has_point(click.position):
					_turn(i)
		elif click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_scroll += 40.0 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -40.0
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		return
	if not event.is_echo():
		if event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
			_turn(pick - 1)
		elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
			_turn(pick + 1)
		elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("grab") or event.is_action_pressed("menu"):
			closed.emit()
	get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not visible:
		return
	_scroll = clampf(_scroll + Input.get_axis("climb_up", "climb_down") * 420.0 * dt / maxf(0.01, Engine.time_scale), 0.0, _most)
	queue_redraw()


## A wrapped piece of writing. Returns how tall it came out.
func _words(text: String, at: Vector2, px: int, colour: Color, wide: float = -1.0, how: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> float:
	draw_multiline_string(_font, at + Vector2(0, _font.get_ascent(px)), text, how, wide, px, -1, colour)
	return _font.get_multiline_string_size(text, how, wide, px).y


func _draw() -> void:
	var back: Texture2D = People.pic("behind")
	var cover: float = maxf(size.x / back.get_width(), size.y / back.get_height())
	draw_texture_rect(back, Rect2((size - Vector2(back.get_size()) * cover) * 0.5, Vector2(back.get_size()) * cover), false)
	_rects.clear()
	var s: float = minf(size.x / PAGE.x, size.y / PAGE.y)
	var origin: Vector2 = (size - PAGE * s) * 0.5
	draw_set_transform(origin, 0.0, Vector2.ONE * s)
	var who: String = met[pick]
	var p: Dictionary = People.PEOPLE[who]

	# Everybody you've met.
	_words("Who's who", Vector2(32.0, 34.0), 28, GOLD)
	var step: float = minf(92.0, 1000.0 / float(met.size()))
	var x: float = 250.0
	for i: int in met.size():
		var c: Vector2 = Vector2(x, 62.0)
		var tall: float = 88.0 if i == pick else 72.0
		var dim: Color = Color.WHITE if i == pick else Color(0.66, 0.66, 0.72)
		draw_texture_rect(_cog, Rect2(c - Vector2(tall, tall) * 0.5, Vector2(tall, tall)), false, dim)
		var f: float = tall * 0.62
		draw_texture_rect(People.face(met[i]), Rect2(c - Vector2(f, f) * 0.5, Vector2(f, f)), false, dim)
		if fresh.has(met[i]):
			draw_circle(c + Vector2(tall, -tall) * 0.34, 7.0, Color("1d1722"))
			draw_circle(c + Vector2(tall, -tall) * 0.34, 5.0, GOLD)
		_rects.append(Rect2(origin + (c - Vector2(step * 0.5, 46.0)) * s, Vector2(step, 92.0) * s))
		x += step

	# Them.
	var pic: Texture2D = People.portrait(who)
	var k: float = minf(650.0 / pic.get_height(), 520.0 / pic.get_width())
	var big: Vector2 = Vector2(pic.get_size()) * k
	if who == "robot":
		# He's a small thing, so he hangs in the air and isn't blown up as big as a person.
		big *= 0.5
		draw_texture_rect(pic, Rect2(Vector2(280.0, 430.0) - big * 0.5, big), false)
	else:
		draw_texture_rect(pic, Rect2(Vector2(280.0 - big.x * 0.5, PAGE.y - big.y), big), false)

	# Their card.
	draw_style_box(Hud.plate(), BOX)
	var mid: float = BOX.get_center().x
	var inner: float = BOX.position.x + 42.0
	var wide: float = BOX.size.x - 84.0
	_words(p["name"], Vector2(inner, BOX.position.y + 24.0), 38, GOLD, wide, HORIZONTAL_ALIGNMENT_CENTER)
	_words(p["job"], Vector2(inner, BOX.position.y + 68.0), 20, PAPER, wide, HORIZONTAL_ALIGNMENT_CENTER)
	var y: float = BOX.position.y + 104.0
	_rule(y, inner, wide, mid)
	y += 16.0
	var thing: Texture2D = People.thing(who)
	var about: float = wide if thing == null else wide - 212.0
	var high: float = _words(p["about"], Vector2(inner, y), 18, PAPER, about)
	if thing != null:
		var scrap: Rect2 = Rect2(inner + wide - 190.0, y + 2.0, 190.0, 164.0)
		draw_texture_rect(People.pic("scrap"), scrap, false)
		var room: Vector2 = Vector2(150.0, 108.0)
		var fit: float = minf(room.x / thing.get_width(), room.y / thing.get_height())
		var at: Vector2 = Vector2(thing.get_size()) * fit
		draw_texture_rect(thing, Rect2(Vector2(scrap.get_center().x, scrap.position.y + 14.0 + room.y * 0.5) - at * 0.5, at), false)
		_words(p["thing"], Vector2(scrap.position.x, scrap.end.y - 34.0), 15, INK, scrap.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		high = maxf(high, 168.0)
	y += high + 12.0
	for row: Array in [["Good at: ", p["good"]], ["Afraid of: ", p["bad"]]]:
		_words(row[0], Vector2(inner, y), 18, GOLD)
		_words(row[1], Vector2(inner + _font.get_string_size(row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, y), 18, PAPER)
		y += 25.0
	y += 14.0
	_rule(y, inner, wide, mid)
	y += 12.0
	_draw_told(who, Rect2(inner, y, wide, BOX.end.y - 30.0 - y))

	_words("%s: somebody else     %s: scroll     %s: back to the logbook" % [left_word, up_word, back_word] if _most > 0.0 else "%s: somebody else     %s: back to the logbook" % [left_word, back_word],
		Vector2(BOX.position.x, 758.0), 16, PAPER, BOX.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _rule(y: float, x: float, wide: float, mid: float) -> void:
	draw_line(Vector2(x, y), Vector2(x + wide, y), Color(BRASS, 0.7), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(mid - 6.0, y), Vector2(mid, y - 6.0), Vector2(mid + 6.0, y), Vector2(mid, y + 6.0)]), GOLD)


## What they've told you, newest first. Only whole lines are drawn, so nothing runs over the edge of the card.
func _draw_told(who: String, r: Rect2) -> void:
	var rows: Array[String] = []
	for i: int in range(heard.size() - 1, -1, -1):
		if heard[i]["who"] == who:
			if not rows.is_empty():
				rows.append("")
			rows.append_array(_wrapped(String(heard[i]["text"]), 17, r.size.x - 16.0))
	if rows.is_empty():
		_words("He points at what's broken and shouts when there's danger. That's about all you'll get out of him." if who == "robot" else "They haven't told you anything yet.", r.position, 17, Color(PAPER, 0.7), r.size.x)
		_most = 0.0
		return
	_words("What they've told you", r.position, 18, GOLD)
	var top: float = r.position.y + 30.0
	var high: float = r.end.y - top
	var line: float = 23.0
	var total: float = 0.0
	for row: String in rows:
		total += line if row != "" else 9.0
	_most = maxf(0.0, total - high)
	var y: float = top - minf(_scroll, _most)
	for row: String in rows:
		if row != "" and y >= top - 1.0 and y + line <= r.end.y + 1.0:
			_words(row, Vector2(r.position.x, y), 17, PAPER)
		y += line if row != "" else 9.0
	if _most > 0.0:
		var bar: float = high * high / total
		draw_rect(Rect2(r.end.x - 4.0, top, 4.0, high), Color(BRASS, 0.25))
		draw_rect(Rect2(r.end.x - 4.0, top + (high - bar) * minf(_scroll, _most) / _most, 4.0, bar), BRASS)


func _wrapped(text: String, px: int, widest: float) -> Array[String]:
	var out: Array[String] = []
	var line: String = ""
	for word: String in text.split(" "):
		var longer: String = word if line == "" else line + " " + word
		if line != "" and _font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > widest:
			out.append(line)
			line = word
		else:
			line = longer
	out.append(line)
	return out
