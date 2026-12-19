extends Control
## The rafts' job board. Each card is somebody asking for something, in their own words, with what they'll give.
## Up and down move. Confirm takes a job, or hands it in once you have what they asked for. Back closes it.
## Away from a raft you can read it but not take or hand in.

const Jobs := preload("res://jobs.gd")
const Flight := preload("res://flight.gd")

const Purse := preload("res://purse.gd")
## Your crowns, shared with the HUD.
var wallet: Purse = null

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
		note = "You'd have to be at a raft or at Ember Reach to do that."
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
	elif event.is_action("ui_accept") or event.is_action("jump") or event.is_action("grab"):
		choose()
	elif event.is_action("ui_cancel") or event.is_action("pause"):
		closed.emit()
	get_viewport().set_input_as_handled()


func _words(text: String, at: Vector2, px: int, colour: Color, wide: float = -1.0) -> void:
	draw_multiline_string(_font, at + Vector2(0, _font.get_ascent(px)), text, HORIZONTAL_ALIGNMENT_LEFT, wide, px, -1, colour)


## How tall some words are once they're wrapped to a width.
func _tall(text: String, px: int, wide: float) -> float:
	return _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide, px).y


## The words cut short with "…" so they fit on one line.
func _fit(text: String, px: int, wide: float) -> String:
	if _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= wide:
		return text
	var out: String = text
	while out.length() > 1 and _font.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
		out = out.left(-1)
	return out.strip_edges().trim_suffix(",") + "…"


## Whose face goes on a job, from who's asking, or "" for nobody we've drawn.
static func face_of(j: Dictionary) -> String:
	const People := preload("res://people.gd")
	var who: String = String(j.get("from", "")).to_lower()
	if who.contains("shipwright"):
		return "greta"
	for key: String in People.PEOPLE:
		if who.contains(key) or who.contains(String(People.PEOPLE[key]["name"]).to_lower()):
			return key
	return ""


## What a job wants of you, in a few words: what's left once you've taken it, all of it before you have.
func goal(j: Dictionary, st: int) -> String:
	var words: String = Jobs.missing(flight, j["key"])
	if st == Jobs.NEW:
		var give: Dictionary = j.get("give", {})
		for k: String in give:
			var re: RegEx = RegEx.create_from_string("\\d+ more %s" % Jobs.WORDS[k])
			words = re.sub(words, "%d %s" % [int(give[k]), Jobs.WORDS[k]])
		if words == "" and not give.is_empty():
			var bits: PackedStringArray = PackedStringArray()
			for k: String in give:
				bits.append("%d %s" % [int(give[k]), Jobs.WORDS[k]])
			words = "bring " + " and ".join(bits)
	if st == Jobs.DONE:
		return "Done, and they haven't forgotten it."
	if words == "":
		return "You've got what they asked for. Hand it in." if st == Jobs.TAKEN else ""
	words = words.left(1).to_upper() + words.substr(1)
	return ("Still to do: " + words[0].to_lower() + words.substr(1)) if st == Jobs.TAKEN else words


const ROW := 66.0
const FACE := 48.0
const TEXT_X := 74.0


## How tall a job's row is: one line of what to do, and the one you're on opens to show what they said.
func _row_tall(j: Dictionary, open: bool) -> float:
	if not open:
		return ROW
	var gifts: String = Jobs.reward_words(j, false)
	return ROW + _tall("\"%s\"" % j["ask"], 14, CARD.x - TEXT_X - 16.0) + 10.0 + (22.0 if gifts != "" else 0.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.07, 0.78))
	var jobs: Array[Dictionary] = Jobs.listed(flight)
	var n: int = jobs.size()
	var rows: float = 0.0
	for i: int in n:
		rows += _row_tall(jobs[i], i == pick) + GAP
	var board: Vector2 = Vector2(CARD.x + GAP * 2.0, 64.0 + rows + 44.0)
	var s: float = minf(1.0, minf(size.x / (board.x + 20.0), size.y / (board.y + 20.0)))
	var origin: Vector2 = (size - board * s) * 0.5
	draw_set_transform(origin, 0.0, Vector2.ONE * s)
	draw_style_box(preload("res://hud.gd").plate(), Rect2(Vector2.ZERO, board).grow(14.0))
	_words("Jobs for the rafts" if raft == "" else "Jobs at %s" % raft, Vector2(GAP, 8.0), 26, GOLD)
	if wallet != null and wallet.shown >= 0.0:
		wallet.draw(self, _font, Vector2(board.x - GAP - 4.0 - wallet.size(_font).x, 8.0), true)
	var known: String = "Nobody up here knows you yet." if flight.standing == 0 else ("You've done one job so far." if flight.standing == 1 else "You've done %d jobs, and people talk about you." % flight.standing)
	_words(known, Vector2(GAP, 40.0), 15, Color(PAPER, 0.8))
	_rects.clear()
	var y: float = 64.0
	for i: int in n:
		var j: Dictionary = jobs[i]
		var open: bool = i == pick
		var r: Rect2 = Rect2(Vector2(GAP, y), Vector2(CARD.x, _row_tall(j, open)))
		y += r.size.y + GAP
		_rects.append(Rect2(origin + r.position * s, r.size * s))
		var st: int = Jobs.state(flight, j["key"])
		if open:
			draw_rect(r.grow(4.0), GOLD if int(_t * 2.0) % 2 == 0 else BRASS)
		draw_rect(r.grow(1.5), INK)
		draw_rect(r, Color("3b5540") if st == Jobs.DONE else (Color("5a4a2e") if st == Jobs.TAKEN else Color("3a3346")))
		# Who's asking.
		var who: String = face_of(j)
		var face_at: Rect2 = Rect2(r.position + Vector2(12.0, (ROW - FACE) * 0.5), Vector2(FACE, FACE))
		if who != "":
			draw_circle(face_at.get_center(), FACE * 0.5 + 2.0, BRASS)
			draw_texture_rect(preload("res://people.gd").face(who), face_at, false)
		else:
			draw_circle(face_at.get_center(), FACE * 0.5, Color(INK, 0.6))
		# The job, who it's for, and what it pays.
		var pay: int = int(j.get("pay", 0))
		var room: float = CARD.x - TEXT_X - (86.0 if pay > 0 else 16.0)
		var title: String = _fit(String(j["title"]), 19, room)
		var at: Vector2 = r.position + Vector2(TEXT_X, 8.0)
		_words(title, at, 19, GOLD)
		var title_w: float = _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var from: String = String(preload("res://people.gd").PEOPLE[who]["says"]) if who != "" else String(j.get("short", j.get("from", "")))
		if from != "" and not title.contains(from) and title_w + 16.0 < room:
			_words(_fit(from, 14, room - title_w - 16.0), at + Vector2(title_w + 12.0, 4.0), 14, Color(PAPER, 0.6))
		if pay > 0:
			Purse.sum(self, _font, str(pay), r.position + Vector2(r.size.x - 14.0, 20.0), 23, Color(Purse.CREAM, 0.5) if st == Jobs.DONE else Purse.GOLD)
		var tag: String = "Taken" if st == Jobs.TAKEN else ("Done" if st == Jobs.DONE else "")
		if tag != "":
			var tw: float = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var tr: Rect2 = Rect2(r.position + Vector2(r.size.x - 14.0 - tw - 12.0, 42.0), Vector2(tw + 12.0, 18.0))
			draw_rect(tr, Color(INK, 0.7))
			_words(tag, tr.position + Vector2(6.0, 1.0), 13, Color("b8e6b0") if st == Jobs.DONE else GOLD)
		var aim: String = goal(j, st)
		var aim_colour: Color = Color("b8e6b0") if st != Jobs.NEW else Color(PAPER, 0.9)
		var aim_room: float = CARD.x - TEXT_X - (90.0 if tag != "" else 16.0)
		_words(_fit(aim, 15, aim_room), r.position + Vector2(TEXT_X, 37.0), 15, aim_colour)
		if not open:
			continue
		# The one you're on: what they said, in their own words, and anything they're giving besides the money.
		var said_at: Vector2 = r.position + Vector2(TEXT_X, ROW + 2.0)
		var wide: float = CARD.x - TEXT_X - 16.0
		draw_line(said_at - Vector2(0, 5.0), said_at + Vector2(wide, -5.0), Color(BRASS, 0.5), 1.0)
		_words("\"%s\"" % j["ask"], said_at, 14, Color(PAPER, 0.75), wide)
		var gifts: String = Jobs.reward_words(j, false)
		if gifts != "":
			_words("They'll give you %s%s." % [gifts, " as well" if pay > 0 else ""], said_at + Vector2(0, _tall("\"%s\"" % j["ask"], 14, wide) + 6.0), 14, GOLD)
	var hint: String = "%s: take a job, or hand it in     %s: close" % [ok_word, back_word]
	_words(note if note != "" else hint, Vector2(GAP, board.y - 34.0), 16, GOLD if note != "" else PAPER, board.x - GAP * 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
