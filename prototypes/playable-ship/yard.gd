extends Control
## The shipwright's counter at the city. It's a short list of what she'll do for you (pay off the debt, sell you
## repair parts, mend the ship), and the build menu for a set of ship plans: a picture of the ship, what she needs
## against what you have, how she compares, a Build button that stays grey until you can afford her, and a warning
## that your ship now will be broken up for her. The game stops behind it.

const Marks := preload("res://marks.gd")
const Flight := preload("res://flight.gd")
const Hud := preload("res://hud.gd")

## The row the player chose: its "do" word.
signal chosen(what: String)
signal closed

const INK := Color("1d1722")
const PAPER := Color("e6d6ae")
const BRASS := Color("c08a55")
const GOLD := Color("ffd98a")
const GREEN := Color("b8e6b0")
const RED := Color("e8907a")
const ROW := Vector2(700, 70)
const GAP := 12.0

var flight: Flight
var title: String = "Shipwright's yard"
var line: String = ""
const Purse := preload("res://purse.gd")
## Your crowns, shared with the HUD.
var wallet: Purse = null
## Each row: {"title", "words", "ready", "do"}, and if there's money in it "price": what it costs you, or less than
## nothing for what you're paid. "per" goes under the price, such as "a crate".
var rows: Array[Dictionary] = []
## The ship the build menu is for, or 0 for the list.
var plans: int = 0
## For the build menu: [name, have, need] for each material.
var needs: Array = []
var pick: int = 0
var ok_word: String = "Enter"
var back_word: String = "Esc"
var note: String = ""
var _rects: Array[Rect2] = []
var _font: Font
var _t: float = 0.0
var _picture: Texture2D


func _ready() -> void:
	_font = ThemeDB.fallback_font
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func show_plans(mark: int, what_needs: Array) -> void:
	plans = mark
	needs = what_needs
	pick = 1
	note = ""
	_picture = load(String(Marks.ABOUT[mark]["picture"])) as Texture2D


func can_build() -> bool:
	for row: Array in needs:
		if int(row[1]) < int(row[2]):
			return false
	return true


func _count() -> int:
	return 2 if plans > 0 else rows.size()


func choose() -> void:
	if plans > 0:
		if pick == 1:
			closed.emit()
		elif can_build():
			chosen.emit("build")
		else:
			note = "You don't have what she needs yet. The plans will keep."
		return
	if pick >= rows.size():
		return
	var r: Dictionary = rows[pick]
	if not bool(r["ready"]):
		note = String(r.get("why", "Not now."))
		return
	chosen.emit(String(r["do"]))


func take(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i: int in _rects.size():
			if _rects[i].has_point(event.position):
				pick = i
				choose()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion or event.is_echo() or not event.is_pressed():
		return
	var back: StringName = &"move_left" if plans > 0 else &"climb_up"
	var on: StringName = &"move_right" if plans > 0 else &"climb_down"
	if event.is_action("ui_up") or event.is_action("ui_left") or event.is_action(back):
		pick = maxi(0, pick - 1)
		note = ""
	elif event.is_action("ui_down") or event.is_action("ui_right") or event.is_action(on):
		pick = mini(_count() - 1, pick + 1)
		note = ""
	elif event.is_action("ui_accept") or event.is_action("jump"):
		choose()
	elif event.is_action("ui_cancel") or event.is_action("grab") or event.is_action("pause"):
		closed.emit()
	get_viewport().set_input_as_handled()


func _words(text: String, at: Vector2, px: int, colour: Color, wide: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_multiline_string(_font, at + Vector2(0, _font.get_ascent(px)), text, align, wide, px, -1, colour)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.07, 0.78))
	_rects.clear()
	if plans > 0:
		_draw_plans()
	else:
		_draw_rows()


func _fit(board: Vector2) -> Vector2:
	var s: float = minf(1.0, minf(size.x / (board.x + 40.0), size.y / (board.y + 40.0)))
	var origin: Vector2 = (size - board * s) * 0.5
	draw_set_transform(origin, 0.0, Vector2.ONE * s)
	draw_style_box(Hud.plate(), Rect2(Vector2.ZERO, board).grow(14.0))
	return origin


func _draw_rows() -> void:
	var n: int = rows.size()
	# A longer opening line pushes the rows down, so it's never cut off.
	var said: float = _font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, ROW.x, 15).y if line != "" else 0.0
	var head: float = 75.0 + maxf(0.0, said - 22.0)
	var board: Vector2 = Vector2(ROW.x + GAP * 2.0, head + float(n) * (ROW.y + GAP) + 70.0)
	var s: float = minf(1.0, minf(size.x / (board.x + 40.0), size.y / (board.y + 40.0)))
	var origin: Vector2 = _fit(board)
	_words(title, Vector2(GAP, 4.0), 26, GOLD)
	if wallet != null and wallet.shown >= 0.0:
		wallet.draw(self, _font, Vector2(board.x - GAP - 4.0 - wallet.size(_font).x, 3.0), true)
	_words(line, Vector2(GAP, 47.0), 15, Color(PAPER, 0.85), board.x - GAP * 2.0)
	for i: int in n:
		var r: Dictionary = rows[i]
		var box: Rect2 = Rect2(Vector2(GAP, head + float(i) * (ROW.y + GAP)), ROW)
		_rects.append(Rect2(origin + box.position * s, box.size * s))
		if pick == i:
			draw_rect(box.grow(4.0), GOLD if int(_t * 2.0) % 2 == 0 else BRASS)
		draw_rect(box.grow(1.5), INK)
		var ready: bool = bool(r["ready"])
		draw_rect(box, Color("3a3346") if ready else Color("2a2632"))
		_words(String(r["title"]), box.position + Vector2(12, 6), 18, GOLD if ready else Color(GOLD, 0.45))
		_words(String(r["words"]), box.position + Vector2(12, 32), 14, Color(PAPER, 0.9 if ready else 0.5), box.size.x - (150.0 if r.has("price") else 24.0))
		if r.has("price"):
			_price(r, box, ready)
	var hint: String = "%s: choose     %s: close" % [ok_word, back_word]
	_words(note if note != "" else hint, Vector2(GAP, board.y - 56.0), 16, GOLD if note != "" else PAPER, board.x - GAP * 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## What a row costs or pays, at its right-hand end: a coin and the number. Red with what you're short by if you can't
## pay it, and green with a plus for money coming to you.
func _price(r: Dictionary, box: Rect2, ready: bool) -> void:
	var n: int = int(r["price"])
	var short: int = n - (wallet.have if wallet != null else n)
	var under: String = String(r.get("per", ""))
	var colour: Color = Color(Purse.GREEN, 1.0 if ready else 0.5) if n < 0 else Purse.CREAM
	if n > 0 and short > 0:
		colour = RED
		under = "%d short" % short
	elif n > 0 and not ready:
		colour.a = 0.5
	var x: float = box.end.x - 14.0
	Purse.sum(self, _font, ("+%d" % -n) if n < 0 else str(n), Vector2(x, box.get_center().y - (9.0 if under != "" else 0.0)), 23, colour)
	if under != "":
		_words(under, Vector2(x - 130.0, box.get_center().y + 8.0), 13, Color(colour, minf(colour.a, 0.85)), 130.0, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_plans() -> void:
	var about: Dictionary = Marks.ABOUT[plans]
	var was: Dictionary = Marks.ABOUT.get(Marks.fitted, {})
	var board: Vector2 = Vector2(980.0, 640.0)
	var s: float = minf(1.0, minf(size.x / (board.x + 40.0), size.y / (board.y + 40.0)))
	var origin: Vector2 = _fit(board)
	_words("Ship plans: the %s" % Marks.name_of(plans), Vector2(GAP + 8.0, 10.0), 28, GOLD)
	# Her picture, on blueprint paper.
	var paper: Rect2 = Rect2(Vector2(GAP + 8.0, 56.0), Vector2(470.0, 330.0))
	draw_rect(paper.grow(2.0), INK)
	draw_rect(paper, Color("24415e"))
	for k: int in 12:
		var x: float = paper.position.x + paper.size.x * float(k) / 12.0
		draw_line(Vector2(x, paper.position.y), Vector2(x, paper.end.y), Color(0.75, 0.86, 1.0, 0.08), 1.0)
	for k: int in 8:
		var y: float = paper.position.y + paper.size.y * float(k) / 8.0
		draw_line(Vector2(paper.position.x, y), Vector2(paper.end.x, y), Color(0.75, 0.86, 1.0, 0.08), 1.0)
	if _picture != null:
		var pic: Vector2 = Vector2(_picture.get_size())
		var fit: float = minf((paper.size.x - 30.0) / pic.x, (paper.size.y - 30.0) / pic.y)
		var at: Vector2 = paper.get_center() - pic * fit * 0.5 + Vector2(0, sin(_t * 0.8) * 3.0)
		draw_texture_rect(_picture, Rect2(at, pic * fit), false)
	# How she compares.
	var x0: float = paper.end.x + 24.0
	var wide: float = board.x - x0 - GAP - 8.0
	var y: float = 56.0
	for row: Array in [["Carrying", "lift"], ["Speed", "speed"], ["Toughness", "tough"], ["Rooms", "rooms"], ["Best rooms", "class"]]:
		_words(String(row[0]), Vector2(x0, y), 15, Color(GOLD, 0.85))
		_words(String(about[row[1]]), Vector2(x0 + 110.0, y), 15, PAPER, wide - 110.0)
		y += 46.0
	# What she needs, against what you have.
	y = paper.end.y + 20.0
	_words("She needs", Vector2(GAP + 8.0, y), 18, GOLD)
	var cx: float = GAP + 140.0
	for row: Array in needs:
		var ok: bool = int(row[1]) >= int(row[2])
		_words("%s %d of %d" % [String(row[0]).capitalize(), mini(int(row[1]), int(row[2])), int(row[2])], Vector2(cx, y + 2.0), 17, GREEN if ok else RED)
		cx += 200.0
	# The warning, in red, with what you'd get back.
	y += 40.0
	var back: int = int(was.get("scrap_back", 0))
	var warn: String = "This will scrap your current ship. The %s is broken up for %d scrap, and everything aboard her comes across." % [Marks.name_of(Marks.fitted), back]
	# Her rooms: the good ones come across, and the patched ones go with the hull.
	var good: int = 0
	var poor: int = 0
	for r: Dictionary in flight.rooms:
		if not r.is_empty():
			if String(r["class"]) in ["b", "a"]:
				good += 1
			else:
				poor += 1
	var tall: float = 46.0
	if good + poor > 0:
		tall = 66.0
		if good == 0:
			warn += " Her %s scrapped with her." % ("room is" if poor == 1 else "%d rooms are" % poor)
		else:
			warn += " Her class B and A rooms come across if there's a bay for them%s." % ("" if poor == 0 else ", and the other %s scrapped" % ("one is" if poor == 1 else "%d are" % poor))
	draw_rect(Rect2(Vector2(GAP + 8.0, y - 4.0), Vector2(board.x - GAP * 2.0 - 16.0, tall)), Color(0.45, 0.12, 0.1, 0.35))
	_words(warn, Vector2(GAP + 18.0, y + 2.0), 16, RED, board.x - GAP * 2.0 - 36.0)
	# Build and Cancel.
	y += tall + 24.0
	var ready: bool = can_build()
	var buttons: Array = [["Build her", ready], ["Cancel", true]]
	for i: int in 2:
		var b: Rect2 = Rect2(Vector2(board.x * 0.5 - 250.0 + float(i) * 260.0, y), Vector2(240.0, 54.0))
		_rects.append(Rect2(origin + b.position * s, b.size * s))
		if pick == i:
			draw_rect(b.grow(4.0), GOLD if int(_t * 2.0) % 2 == 0 else BRASS)
		draw_rect(b.grow(1.5), INK)
		var on: bool = bool(buttons[i][1])
		draw_rect(b, Color("4f6b3e") if i == 0 and on else (Color("2a2632") if i == 0 else Color("3a3346")))
		_words(String(buttons[i][0]), b.position + Vector2(0, 14.0), 22, GOLD if on else Color(PAPER, 0.35), b.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if note != "":
		_words(note, Vector2(GAP + 8.0, board.y - 40.0), 16, GOLD, board.x - GAP * 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
