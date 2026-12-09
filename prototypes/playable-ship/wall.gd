extends Control
## The blueprint wall at the forge: every card in three branches. Each says what it does and what it needs, with a
## tick for what you have. Cards nobody has found yet are a shape with a hint.
##
## Left, right, up and down move. Confirm works a card out if you have everything, and pins it if you don't, so the
## screen keeps count for you. Back closes it. The mouse works too.

const Tech := preload("res://tech.gd")
const Flight := preload("res://flight.gd")
const Crate := preload("res://crate.gd")

signal worked(key: String)
signal pinned(key: String)
signal closed

const INK := Color("1d1722")
const PAPER := Color("e6d6ae")
const BRASS := Color("c08a55")
const GOLD := Color("ffd98a")
const BLUE := Color("3d5f8a")
const CARD := Vector2(300, 150)
const GAP := 14.0

var flight: Flight
## Which card is picked: the branch, then how far down it.
var pick: Vector2i = Vector2i.ZERO
## What the hints at the bottom call the buttons.
var ok_word: String = "Enter"
var back_word: String = "Esc"
var note: String = ""
var _rects: Dictionary = {}
var _font: Font
var _t: float = 0.0


func _ready() -> void:
	_font = ThemeDB.fallback_font
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func column(branch: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in Tech.CARDS:
		if c["branch"] == branch:
			out.append(c)
	return out


func picked() -> Dictionary:
	var col: Array[Dictionary] = column(pick.x)
	return col[clampi(pick.y, 0, col.size() - 1)]


func move(by: Vector2i) -> void:
	pick.x = posmod(pick.x + by.x, Tech.BRANCHES.size())
	pick.y = clampi(pick.y + by.y, 0, column(pick.x).size() - 1)
	note = ""


## Confirm: work it out if you can, or pin it so the screen counts for you.
func choose() -> void:
	var c: Dictionary = picked()
	var key: String = c["key"]
	if c.get("hidden", false):
		note = "Nobody's found how to make this yet. %s" % c["hint"]
		return
	if Tech.done(flight, key):
		note = "%s is already worked out." % c["name"]
		return
	if Tech.work(flight, key):
		note = "%s is fitted." % c["name"] if c.get("fit", false) else "%s is on the build list now." % c["name"]
		worked.emit(key)
		return
	flight.pinned = "" if flight.pinned == key else key
	note = "It's pinned, and the screen will keep count for you." if flight.pinned == key else "Unpinned."
	pinned.emit(flight.pinned)


## The HUD passes every press here while the wall is up.
func take(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for at: Vector2i in _rects:
			if (_rects[at] as Rect2).has_point(event.position):
				if pick == at:
					choose()
				pick = at
				note = note if pick == at else ""
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion or event.is_echo() or not event.is_pressed():
		return
	if event.is_action("ui_left") or event.is_action("move_left"):
		move(Vector2i(-1, 0))
	elif event.is_action("ui_right") or event.is_action("move_right"):
		move(Vector2i(1, 0))
	elif event.is_action("ui_up") or event.is_action("climb_up"):
		move(Vector2i(0, -1))
	elif event.is_action("ui_down") or event.is_action("climb_down"):
		move(Vector2i(0, 1))
	elif event.is_action("ui_accept") or event.is_action("jump"):
		choose()
	elif event.is_action("ui_cancel") or event.is_action("grab") or event.is_action("pause"):
		closed.emit()
	get_viewport().set_input_as_handled()


func _words(text: String, at: Vector2, px: int, colour: Color, wide: float = -1.0) -> void:
	draw_multiline_string(_font, at + Vector2(0, _font.get_ascent(px)), text, HORIZONTAL_ALIGNMENT_LEFT, wide, px, -1, colour)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.07, 0.78))
	var cols: int = Tech.BRANCHES.size()
	var most: int = 0
	for b: int in cols:
		most = maxi(most, column(b).size())
	var board: Vector2 = Vector2(float(cols) * CARD.x + float(cols + 1) * GAP, 96.0 + float(most) * (CARD.y + GAP) + 70.0)
	var s: float = minf(1.0, minf(size.x / (board.x + 20.0), size.y / (board.y + 20.0)))
	var origin: Vector2 = (size - board * s) * 0.5
	draw_set_transform(origin, 0.0, Vector2.ONE * s)
	draw_rect(Rect2(Vector2.ZERO, board).grow(4.0), BRASS)
	draw_rect(Rect2(Vector2.ZERO, board), Color("2a2230"))
	_words("Blueprints", Vector2(GAP, 8.0), 26, GOLD)
	# What you've found so far.
	var x: float = 190.0
	for k: String in Tech.FINDINGS:
		Crate.draw_thing(self, k, Vector2(x + 12.0, 26.0), 0.75)
		_words("%d  %s" % [flight.stores.count[k], Tech.FINDINGS[k]], Vector2(x + 30.0, 15.0), 16, PAPER)
		x += 215.0
	_rects.clear()
	for b: int in cols:
		var cx: float = GAP + float(b) * (CARD.x + GAP)
		_words(Tech.BRANCHES[b], Vector2(cx + 4.0, 58.0), 20, GOLD)
		draw_line(Vector2(cx, 88.0), Vector2(cx + CARD.x, 88.0), BRASS, 2.0)
		var col: Array[Dictionary] = column(b)
		for i: int in col.size():
			var r: Rect2 = Rect2(Vector2(cx, 96.0 + float(i) * (CARD.y + GAP)), CARD)
			_rects[Vector2i(b, i)] = Rect2(origin + r.position * s, r.size * s)
			_draw_card(col[i], r, pick == Vector2i(b, i))
	var foot: String = note if note != "" else "%s: work it out, or pin it     %s: close" % [ok_word, back_word]
	_words(foot, Vector2(GAP, board.y - 44.0), 17, GOLD if note != "" else PAPER, board.x - GAP * 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_card(c: Dictionary, r: Rect2, on: bool) -> void:
	var key: String = c["key"]
	var hidden: bool = c.get("hidden", false)
	var got: bool = Tech.done(flight, key)
	var ready: bool = Tech.can_work(flight, key)
	if on:
		draw_rect(r.grow(4.0), GOLD if int(_t * 2.0) % 2 == 0 else BRASS)
	draw_rect(r.grow(1.5), INK)
	draw_rect(r, Color("231c2a") if hidden else (Color("3b5540") if got else BLUE.darkened(0.0 if ready else 0.35)))
	if hidden:
		_words("?", r.position + Vector2(18, 26), 54, Color(1, 1, 1, 0.22))
		_words("Not found yet", r.position + Vector2(74, 14), 17, Color(PAPER, 0.7))
		_words(String(c["hint"]), r.position + Vector2(74, 42), 14, Color(PAPER, 0.55), r.size.x - 86.0)
		return
	_words(String(c["name"]), r.position + Vector2(12, 8), 19, GOLD)
	if flight.pinned == key:
		draw_circle(r.position + Vector2(r.size.x - 16.0, 18.0), 7.0, Color("d9534a"))
		draw_circle(r.position + Vector2(r.size.x - 18.0, 16.0), 2.0, Color("ffb0a8"))
	_words(String(c["does"]), r.position + Vector2(12, 36), 14, PAPER, r.size.x - 24.0)
	if got:
		_words("Fitted" if c.get("fit", false) else "Worked out. Build it from the build list.", r.position + Vector2(12, r.size.y - 30.0), 15, Color("b8e6b0"))
		return
	var x: float = r.position.x + 12.0
	var y: float = r.end.y - 26.0
	var all: Dictionary = Tech.cost(c)
	for k: String in all:
		var have: int = int(flight.stores.count[k])
		var need: int = int(all[k])
		Crate.draw_thing(self, k, Vector2(x + 11.0, y + 2.0), 0.62)
		_words("%d/%d" % [mini(have, need), need], Vector2(x + 26.0, y - 9.0), 15, Color("b8e6b0") if have >= need else Color("f0a090"))
		x += 78.0
