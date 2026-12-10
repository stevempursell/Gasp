extends Control
## The rafts' job board. Each card is somebody asking for something, in their own words, with what they'll give.
## Up and down move. Confirm takes a job, or hands it in once you have what they asked for. Back closes it.
## Away from a raft you can read it but not take or hand in.

const Jobs := preload("res://jobs.gd")
const Flight := preload("res://flight.gd")

signal handed_in(key: String)
signal taken(key: String)
signal closed

const INK := Color("1d1722")
const PAPER := Color("e6d6ae")
const BRASS := Color("c08a55")
const GOLD := Color("ffd98a")
const CARD := Vector2(700, 118)
const GAP := 12.0

var flight: Flight
var at_raft: bool = false
var raft: String = ""
var pick: int = 0
var ok_word: String = "Enter"
var back_word: String = "Esc"
var note: String = ""
var _rects: Array[Rect2] = []
var _font: Font
var _t: float = 0.0


func _ready() -> void:
	_font = ThemeDB.fallback_font
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func choose() -> void:
	var j: Dictionary = Jobs.listed(flight)[pick]
	var key: String = j["key"]
	var st: int = Jobs.state(flight, key)
	if st == Jobs.DONE:
		note = "That one's done, and they haven't forgotten it."
		return
	if not at_raft:
		note = "You'd have to be beside one of the rafts to do that."
		return
	if st == Jobs.NEW:
		Jobs.take(flight, key)
		note = "You've told %s you'll do it." % j["from"]
		taken.emit(key)
		return
	if Jobs.hand_in(flight, key):
		note = String(j["thanks"])
		handed_in.emit(key)
		return
	note = "%s is still waiting on %s." % [j["from"], Jobs.missing(flight, key)]


func take(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i: int in _rects.size():
			if _rects[i].has_point(event.position):
				if pick == i:
					choose()
				pick = i
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion or event.is_echo() or not event.is_pressed():
		return
	if event.is_action("ui_up") or event.is_action("climb_up"):
		pick = maxi(0, pick - 1)
		note = ""
	elif event.is_action("ui_down") or event.is_action("climb_down"):
		pick = mini(Jobs.listed(flight).size() - 1, pick + 1)
		note = ""
	elif event.is_action("ui_accept") or event.is_action("jump"):
		choose()
	elif event.is_action("ui_cancel") or event.is_action("grab") or event.is_action("pause"):
		closed.emit()
	get_viewport().set_input_as_handled()


func _words(text: String, at: Vector2, px: int, colour: Color, wide: float = -1.0) -> void:
	draw_multiline_string(_font, at + Vector2(0, _font.get_ascent(px)), text, HORIZONTAL_ALIGNMENT_LEFT, wide, px, -1, colour)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.07, 0.78))
	var n: int = Jobs.listed(flight).size()
	var board: Vector2 = Vector2(CARD.x + GAP * 2.0, 64.0 + float(n) * (CARD.y + GAP) + 78.0)
	var s: float = minf(1.0, minf(size.x / (board.x + 20.0), size.y / (board.y + 20.0)))
	var origin: Vector2 = (size - board * s) * 0.5
	draw_set_transform(origin, 0.0, Vector2.ONE * s)
	draw_rect(Rect2(Vector2.ZERO, board).grow(4.0), BRASS)
	draw_rect(Rect2(Vector2.ZERO, board), Color("2a2230"))
	_words("Jobs for the rafts" if raft == "" else "Jobs at %s" % raft, Vector2(GAP, 8.0), 26, GOLD)
	var known: String = "Nobody on the rafts knows you yet." if flight.standing == 0 else ("You've done one job for the rafts." if flight.standing == 1 else "You've done %d jobs for the rafts, and they talk about you." % flight.standing)
	_words(known, Vector2(GAP, 40.0), 15, Color(PAPER, 0.8))
	_rects.clear()
	for i: int in n:
		var j: Dictionary = Jobs.listed(flight)[i]
		var r: Rect2 = Rect2(Vector2(GAP, 64.0 + float(i) * (CARD.y + GAP)), CARD)
		_rects.append(Rect2(origin + r.position * s, r.size * s))
		var st: int = Jobs.state(flight, j["key"])
		if pick == i:
			draw_rect(r.grow(4.0), GOLD if int(_t * 2.0) % 2 == 0 else BRASS)
		draw_rect(r.grow(1.5), INK)
		draw_rect(r, Color("3b5540") if st == Jobs.DONE else (Color("5a4a2e") if st == Jobs.TAKEN else Color("3a3346")))
		_words("%s, from %s" % [j["title"], j["from"]], r.position + Vector2(12, 6), 18, GOLD)
		_words("\"%s\"" % j["ask"], r.position + Vector2(12, 30), 14, PAPER, r.size.x - 24.0)
		var foot: String = "Done." if st == Jobs.DONE else "They'll give you %s." % Jobs.reward_words(j)
		if st == Jobs.TAKEN:
			var need: String = Jobs.missing(flight, j["key"])
			foot = ("You have what they asked for. " if need == "" else "You still need %s. " % need) + foot
		_words(foot, r.position + Vector2(12, r.size.y - 24.0), 14, Color("b8e6b0") if st != Jobs.NEW else Color(PAPER, 0.75))
	var hint: String = "%s: take a job, or hand it in     %s: close" % [ok_word, back_word]
	_words(note if note != "" else hint, Vector2(GAP, board.y - 66.0), 16, GOLD if note != "" else PAPER, board.x - GAP * 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
