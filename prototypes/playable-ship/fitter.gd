extends Control
## The building screen, at the shipwright's yard. The rooms you've brought home in crates are on the shelf to unpack, you
## can move anything on her about, and buy balloons and things for the deck.
## Whatever you point at is tried on her straight away, so you see the hull close round it first. Nothing really
## changes until you're done. The game stops behind it.

const T := preload("res://tuning.gd")
const Design := preload("res://design.gd")
const View := preload("res://ship_view.gd")
const Modules := preload("res://modules.gd")
const Hud := preload("res://hud.gd")
const Stats := preload("res://stats.gd")
const CELL := View.CELL

## Her new layout (a Design), and what it costs: {"crowns", "scrap"}. Less than nothing is paid back to you.
signal finished(layout: RefCounted, bill: Dictionary)
signal closed

const INK := Color("1d1722")
const PAPER := Color("e6d6ae")
const GOLD := Color("ffd98a")
const RED := Color("e8907a")
const GREEN := Color("b8e6b0")
const SHELF := 178.0
const SIDE := 290.0

var crowns: int = 0
## What's still owed on the ship: the yard charges less once there's nothing.
var debt: int = 1
const Purse := preload("res://purse.gd")
const OpenSky := preload("res://open_sky.gd")


## What one of something on the shelf costs you today, in crowns.
func _asks(id: String) -> int:
	return OpenSky.at_yard(int(Design.PRICES[id][0]), debt)


var scrap: int = 0
var ok_word: String = "Enter"
var back_word: String = "Esc"
var note: String = ""
var was: RefCounted            # Her layout when you came in.
var base: RefCounted           # Her layout now, without what's in your hand.
var hand: Dictionary = {}      # {"what": "room", "part" or "balloon", "id", "new": just off the shelf, "crate": out of its crate}.
var crated: Array[String] = []  # The rooms still in their crates.
var _brought: Array[String] = []
var _crated_before: Array[String] = []
var spots: Array[Dictionary] = []   # What you can choose now: {"rect", "do", ...}.
var pick: int = 0
var _before: Dictionary = {}   # Her layout before you picked up what's in your hand.
var _shown: RefCounted
var _view: Node2D
var _over := Control.new()
var _font: Font
var _t: float = 0.0


func _ready() -> void:
	_font = ThemeDB.fallback_font
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_view = View.new()
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_view)
	add_child(_over)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.draw.connect(_draw_over)


## "rooms" are the ones waiting in their crates, such as ["cargo_d"]. With "room", that one's unpacked straight away.
func open(design: RefCounted, rooms: Array[String] = [], room: String = "") -> void:
	was = Design.new()
	was.become(design.copy())
	base = Design.new()
	base.become(design.copy())
	_brought = rooms.duplicate()
	crated = rooms.duplicate()
	hand = {}
	note = ""
	_frame = Rect2()
	visible = true
	if room in crated:
		_unpack(room)
	else:
		_changed(0)


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_ease_frame(delta)
		_over.queue_redraw()


func _draw() -> void:
	# Evening sky behind her, dimmed so she stands out.
	var sky: Texture2D = View.picture("sky/sky-1-far")
	var z: float = maxf(size.x / sky.get_width(), size.y / sky.get_height())
	var drawn: Vector2 = sky.get_size() * z
	draw_texture_rect(sky, Rect2((size - drawn) * 0.5, drawn), false, Color(0.5, 0.5, 0.58))
	# The cloud banks too, so it's the same painted sky as outside and not a flat colour.
	var banks: Texture2D = View.picture("sky/sky-4-side-banks")
	var bz: float = maxf(size.x / banks.get_width(), size.y / banks.get_height())
	var bd: Vector2 = banks.get_size() * bz
	draw_texture_rect(banks, Rect2((size - bd) * 0.5, bd), false, Color(0.5, 0.5, 0.58, 0.9))
	# The same brass-framed plate as every other menu, along the top and down the side.
	draw_style_box(Hud.plate(), Rect2(-20, -40, size.x + 40.0, 92 + 40.0))
	draw_style_box(Hud.plate(), Rect2(size.x - SIDE - 28.0, 86, SIDE + 26.0, size.y - SHELF - 88.0))


# --- Choosing ---

func _changed(to: int = 0) -> void:
	_place()
	_find_spots()
	pick = clampi(to, 0, maxi(0, spots.size() - 1))
	if hand.get("what", "") == "room":
		# Below deck and toward the bow is the likeliest place for it.
		for i: int in spots.size():
			if spots[i]["do"] == "room" and spots[i]["at"] == Vector2i(base.last() + 1, 0):
				pick = i
	_try()
	queue_redraw()


## The part of the yard that's on screen. It's chosen when you come in, with space left round her for the places you could
## build, and then it stays put, so picking things up and putting them down never moves her. If you build right up to its
## edge it eases back a little, and it doesn't come in again until the next time you open the screen.
var _frame := Rect2()
var _frame_to := Rect2()


## Everywhere she is, and everywhere the next room or a big balloon could go. "spare" is how many rooms' width to leave at
## each end.
func _needs_seen(spare: float) -> Rect2:
	var b: Rect2 = _view.bounds()
	var top: float = minf(b.position.y, base.top(base.first()) * CELL.y - CELL.y)
	for at: float in [base.first() as float, base.last() + 1.0]:
		top = minf(top, _view.balloon_rect("large", at).position.y)
	var low: float = maxf(b.end.y, minf(_view.deep + CELL.y, (Design.DEEPEST + 1) * CELL.y))
	var left: float = minf(b.position.x, _view.left - CELL.x * spare)
	var right: float = maxf(b.end.x, _view.right + CELL.x * spare)
	return Rect2(left, top, right - left, low - top)


func _place() -> void:
	_view.ship = base
	_view.measure()
	if not _frame.has_area():
		_frame = _needs_seen(1.6)
		_frame_to = _frame
	elif not _frame_to.encloses(_needs_seen(1.0)):
		# Room for a couple more while it's at it, so a ship that's growing doesn't keep edging away from you.
		var more: Rect2 = _needs_seen(2.5)
		more.size.y = minf(more.size.y + CELL.y, maxf(more.size.y, (Design.DEEPEST + 1) * CELL.y - more.position.y))
		_frame_to = _frame_to.merge(more)
	_look_at_frame()


func _look_at_frame() -> void:
	var space := Rect2(30, 92, size.x - 50.0 - SIDE, size.y - 92.0 - SHELF - 20.0)
	var z: float = minf(0.75, minf(space.size.x / _frame.size.x, space.size.y / _frame.size.y))
	_view.scale = Vector2.ONE * z
	_view.position = space.get_center() - _frame.get_center() * z


## Eases back to the bigger frame. What you can point at moves with her.
func _ease_frame(delta: float) -> void:
	if _frame.is_equal_approx(_frame_to):
		return
	var k: float = 1.0 - exp(-3.0 * delta)
	_frame = Rect2(_frame.position.lerp(_frame_to.position, k), _frame.size.lerp(_frame_to.size, k))
	if _frame.position.distance_to(_frame_to.position) + _frame.size.distance_to(_frame_to.size) < 1.0:
		_frame = _frame_to
	_look_at_frame()
	_view.ship = base
	_view.measure()
	_find_spots()
	_view.ship = _shown
	_view.measure()


func _on_screen(r: Rect2) -> Rect2:
	return Rect2(_view.position + r.position * _view.scale.x, r.size * _view.scale.x)


func _cell(c: Vector2i) -> Rect2:
	return _on_screen(Rect2(Vector2(c) * CELL, CELL))


func _over_column(col: int) -> Rect2:
	return _on_screen(Rect2(col * CELL.x, base.top(col) * CELL.y - 230.0, CELL.x, 225.0))


func _find_spots() -> void:
	spots.clear()
	match String(hand.get("what", "")):
		"room":
			for y: int in range(Design.HIGHEST, Design.DEEPEST + 1):
				for x: int in range(base.first() - 1, base.last() + 2):
					var c := Vector2i(x, y)
					if base.no_room(c) == "":
						spots.append({"rect": _cell(c), "do": "room", "at": c})
			# Or it can change places with one she has, which is in your hand then.
			for c: Vector2i in base.cells():
				spots.append({"rect": _cell(c), "do": "room", "at": c, "swap": true})
		"part":
			for col: int in range(base.first(), base.last() + 1):
				if not base.parts.has(col):
					spots.append({"rect": _over_column(col), "do": "part", "at": col})
		"balloon":
			var wide: float = float(Design.BALLOONS[hand["id"]]["wide"])
			for half: int in range(base.first() * 2, base.last() * 2 + 3):
				if base.no_balloon(hand["id"], half * 0.5) == "":
					var r: Rect2 = _view.balloon_rect(hand["id"], half * 0.5)
					r.position.x += r.size.x * 0.5 - CELL.x * 0.25
					r.size.x = CELL.x * 0.5
					spots.append({"rect": _on_screen(r), "do": "balloon", "at": half * 0.5})
		_:
			for c: Vector2i in base.cells():
				spots.append({"rect": _cell(c), "do": "take_room", "at": c})
			for col: int in base.parts:
				spots.append({"rect": _over_column(col), "do": "take_part", "at": col})
			if base.propellers > 1:
				for p: Vector2 in _view.propellers_at():
					spots.append({"rect": _on_screen(Rect2(p - Vector2(90, 70), Vector2(80, 140))), "do": "take_propeller"})
			for i: int in base.balloons.size():
				spots.append({"rect": _on_screen(_view.balloon_rect(base.balloons[i]["size"], base.balloons[i]["at"])), "do": "take_balloon", "at": i})
	_find_shelf()


func _find_shelf() -> void:
	var end := Rect2(size.x - 196.0, size.y - SHELF + 40.0, 170, 92)
	if not hand.is_empty():
		if not String(hand["id"]) in Design.MUST_HAVE:
			spots.append({"rect": end, "do": "off"})
		return
	var all: Array[String] = _on_shelf()
	for i: int in all.size():
		spots.append({"rect": _card(i), "do": "unpack" if i < crated.size() else "buy", "id": all[i]})
	spots.append({"rect": end, "do": "done"})


func _card(i: int) -> Rect2:
	var wide: float = minf(132.0, (size.x - 240.0) / maxf(1.0, _on_shelf().size()))
	return Rect2(24.0 + wide * i, size.y - SHELF + 34.0, wide - 8.0, 106)


## The crates you brought come first, then what the yard sells.
func _on_shelf() -> Array[String]:
	var out: Array[String] = crated.duplicate()
	for id: String in Design.PRICES:
		if not id in Design.LOCKED:
			out.append(id)
	return out


static func _kind(id: String) -> String:
	return "propeller" if id == "propeller" else "balloon" if Design.BALLOONS.has(id) else ("part" if Design.PARTS.has(id) else "room")


static func _name(id: String) -> String:
	match _kind(id):
		"balloon":
			return String(Design.BALLOONS[id]["name"])
		"part":
			return String(Design.PARTS[id]["name"])
		"propeller":
			return "Propeller"
	return _upper(Modules.named(id.get_slice("_", 0), id.get_slice("_", 1)))


static func _upper(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


## Her layout with what's in your hand put at a spot, or null if it leaves something with nowhere to stand.
func _with(spot: Dictionary) -> RefCounted:
	var d: RefCounted = Design.new()
	d.become(base.copy())
	match String(spot.get("do", "")):
		"room":
			d.rooms[spot["at"]] = hand["id"]
		"part":
			d.parts[spot["at"]] = hand["id"]
		"balloon":
			d.balloons.append({"size": hand["id"], "at": spot["at"]})
	return d if d.settle() else null


## Shows her with what you're pointing at tried on.
func _try() -> void:
	_shown = null
	if not spots.is_empty():
		_shown = _with(spots[pick])
	if _shown == null:
		_shown = base
	_view.ship = _shown
	_view.rebuild()


## What you'd pay for how she is now, or get back for what's come off. Rooms that come off are broken up for scrap.
func bill_for(d: RefCounted) -> Dictionary:
	var out: Dictionary = {"crowns": 0, "scrap": 0, "unpacked": _unpacked()}
	var count: Dictionary = {}
	# A room out of a crate was yours already, so breaking one up gives its scrap whichever it was.
	for id: String in out["unpacked"]:
		count[id] = int(count.get(id, 0)) - 1
	for pair: Array in [[was, -1], [d, 1]]:
		for id: String in (pair[0].rooms.values() + pair[0].parts.values()):
			count[id] = int(count.get(id, 0)) + int(pair[1])
		for b: Dictionary in pair[0].balloons:
			count[b["size"]] = int(count.get(b["size"], 0)) + int(pair[1])
		count["propeller"] = int(count.get("propeller", 0)) + pair[0].propellers * int(pair[1])
	for id: String in count:
		var n: int = count[id]
		if _kind(id) == "room":
			if n < 0:
				out["scrap"] += n * Modules.scrap_of(id.get_slice("_", 0), id.get_slice("_", 1))
		elif Design.PRICES.has(id):
			out["crowns"] += n * _asks(id) if n > 0 else floori(n * int(Design.PRICES[id][0]) * 0.5)
			out["scrap"] += n * int(Design.PRICES[id][1]) if n > 0 else 0
	return out


## The rooms that have come out of their crates.
func _unpacked() -> Array[String]:
	var out: Array[String] = _brought.duplicate()
	for id: String in crated:
		out.erase(id)
	return out


## Why she can't be left like this, or "".
func _wrong(d: RefCounted) -> String:
	var needs: Array[String] = d.must()
	return "" if needs.is_empty() else needs[0]


func choose() -> void:
	if spots.is_empty():
		return
	var s: Dictionary = spots[pick]
	note = ""
	match String(s["do"]):
		"room", "part", "balloon":
			var d: RefCounted = _with(s)
			if d == null:
				note = "There'd be nowhere left on deck for everything that stands there."
				return
			if s.get("swap", false):
				hand = {"what": "room", "id": base.rooms[s["at"]], "new": false, "swapped": true}
				base = d
				_changed()
				return
			base = d
			hand = {}
			_changed(spots.size())
		"off":
			if hand.get("new", false):
				_put_back()
				return
			var d: RefCounted = Design.new()
			d.become(base.copy())
			if not d.settle():
				note = "There'd be nowhere left on deck for everything that stands there."
				return
			base = d
			hand = {}
			_changed(0)
		"take_room":
			note = base.no_take(s["at"])
			if note == "":
				_take("room", base.rooms[s["at"]])
				base.rooms.erase(s["at"])
				_changed()
		"take_part":
			_take("part", base.parts[s["at"]])
			base.parts.erase(s["at"])
			_changed()
		"take_balloon":
			_take("balloon", base.balloons[s["at"]]["size"])
			base.balloons.remove_at(s["at"])
			_changed()
		"take_propeller":
			_take("propeller", "propeller")
			base.propellers -= 1
			_changed()
		"buy":
			_buy(String(s["id"]))
		"unpack":
			_unpack(String(s["id"]))
		"done":
			note = _wrong(base)
			var b: Dictionary = bill_for(base)
			if note == "" and (int(b["crowns"]) > crowns or int(b["scrap"]) > scrap):
				note = "You can't pay for all that yet."
			if note == "":
				finished.emit(base, b)


func _take(what: String, id: String, bought: bool = false) -> void:
	_before = base.copy()
	_crated_before = crated.duplicate()
	hand = {"what": what, "id": id, "new": bought}


## Opens a crate, and the room's in your hand.
func _unpack(id: String) -> void:
	_take("room", id, true)
	hand["crate"] = true
	crated.erase(id)
	_changed()


func _buy(id: String) -> void:
	if id in Design.ONLY_ONE and base.parts.values().has(id):
		note = "She has one already."
		return
	var b: Dictionary = bill_for(base)
	if int(b["crowns"]) + _asks(id) > crowns or int(b["scrap"]) + int(Design.PRICES[id][1]) > scrap:
		note = "You can't afford that yet."
		return
	if id == "propeller":
		# There's only one place for it, so on it goes.
		if base.propellers >= base.most_propellers():
			note = "She has as many as her stern has space for. Another row of rooms below would make space for one more."
			return
		base.propellers += 1
		_changed(pick)
		return
	_take(_kind(id), id, true)
	_changed()
	# Off the shelf, with nowhere to go: back it goes, and she says why.
	if spots.size() <= 1:
		note = "There's no space for it. Take a balloon down first, or make her longer." if _kind(id) == "balloon" else "There's no space left on deck."
		_put_back(true)


func _put_back(keep_note: bool = false) -> void:
	base.become(_before)
	crated = _crated_before.duplicate()
	hand = {}
	if not keep_note:
		note = ""
	_changed()


func take(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event is InputEventMouse:
		var at: int = _spot_at(event.position)
		if event is InputEventMouseMotion:
			if at >= 0 and at != pick:
				pick = at
				note = ""
				_try()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT and at >= 0:
				pick = at
				choose()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_back()
		return
	if event.is_echo() or not event.is_pressed():
		return
	for d: Array in [["ui_left", "move_left", Vector2.LEFT], ["ui_right", "move_right", Vector2.RIGHT], ["ui_up", "climb_up", Vector2.UP], ["ui_down", "climb_down", Vector2.DOWN]]:
		if event.is_action(d[0]) or event.is_action(d[1]):
			_step(d[2])
			return
	if event.is_action("ui_accept") or event.is_action("jump") or event.is_action("grab"):
		choose()
	elif event.is_action("ui_cancel") or event.is_action("pause"):
		_back()


func _back() -> void:
	if not hand.is_empty():
		_put_back()
	else:
		closed.emit()


## The smallest thing under a point, so a room in front of a balloon is still easy to pick.
func _spot_at(p: Vector2) -> int:
	var best: int = -1
	for i: int in spots.size():
		var r: Rect2 = spots[i]["rect"]
		if r.has_point(p) and (best < 0 or r.get_area() < (spots[best]["rect"] as Rect2).get_area()):
			best = i
	return best


## The nearest spot that way.
func _step(way: Vector2) -> void:
	if spots.is_empty():
		return
	var from: Vector2 = (spots[pick]["rect"] as Rect2).get_center()
	var best: int = -1
	var least: float = INF
	for i: int in spots.size():
		var to: Vector2 = (spots[i]["rect"] as Rect2).get_center() - from
		var along: float = to.dot(way)
		if i == pick or along < 4.0:
			continue
		var far: float = along + absf(to.dot(way.orthogonal())) * 2.5
		if far < least:
			least = far
			best = i
	if best >= 0:
		pick = best
		note = ""
		_try()


# --- Drawing ---

func _words(text: String, at: Vector2, px: int, colour: Color, wide: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_over.draw_multiline_string(_font, at + Vector2(0, _font.get_ascent(px)), text, align, wide, px, -1, colour)


func _price(id: String) -> String:
	var p: Array = Design.PRICES[id]
	return "%d crowns" % _asks(id) + (", %d scrap" % p[1] if int(p[1]) > 0 else "")


## What something is and what it does for her: "Class D boiler room. Weight +6, Speed +17%, Heat kept +60%."
func _tell(id: String) -> String:
	var worth: String = String(Design.WORTH.get(id, ""))
	return "%s. %s.%s" % [_name(id), Stats.words(id), " " + worth if worth != "" else ""]


## A line about what you're pointing at.
func _about() -> String:
	if note != "":
		return note
	if spots.is_empty():
		return "There's nowhere on her it can go."
	var s: Dictionary = spots[pick]
	match String(s["do"]):
		"room":
			if s.get("swap", false):
				var old: String = base.rooms[s["at"]]
				return "Change it for the %s here, which you can then put somewhere else or break up." % Modules.named(old.get_slice("_", 0), old.get_slice("_", 1))
			return "Build it on here."
		"part":
			return "Stand it here."
		"balloon":
			return "Hang it here."
		"take_room":
			var id: String = base.rooms[s["at"]]
			return _tell(id)
		"take_part":
			return _tell(base.parts[s["at"]])
		"take_propeller":
			return _tell("propeller")
		"take_balloon":
			return _tell(base.balloons[s["at"]]["size"])
		"buy":
			return "%s It costs %s." % [_tell(s["id"]), _price(s["id"])]
		"unpack":
			var r: String = s["id"]
			return _tell(r) + " Unpack it to choose where it goes."
		"off":
			if hand.get("crate", false):
				return "Leave it in its crate for now."
			if hand.get("new", false):
				return "Put it back on the shelf."
			return "Take it off her. %s" % ("The room breaks up into scrap." if hand["what"] == "room" else "The yard gives you half what it cost.")
		"done":
			return "Leave her like this."
	return ""


func _draw_over() -> void:
	if not visible or base == null:
		return
	var title: String = "Shipwright's yard" if hand.get("what", "") != "room" else "Where should the %s go?" % Modules.named(String(hand["id"]).get_slice("_", 0), String(hand["id"]).get_slice("_", 1))
	_words(title, Vector2(28, 10), 26, GOLD)
	_words(_about(), Vector2(28, 45), 17, RED if note != "" else PAPER, size.x - SIDE - 60.0)
	_draw_weight(Vector2(size.x - SIDE, 16))
	# Her numbers as she'd be, with what's changed since you came in.
	var now: Dictionary = Stats.total(_shown)
	var then: Dictionary = Stats.total(was)
	var change: Dictionary = {}
	for k: String in now:
		change[k] = now[k] - then[k]
	Stats.draw(_over, _font, Vector2(size.x - SIDE, 110), SIDE - 30.0, now, change, minf(30.0, (size.y - SHELF - 136.0) / 13.0))
	for i: int in spots.size():
		var s: Dictionary = spots[i]
		if s["do"] in ["buy", "unpack", "done", "off"]:
			continue
		var r: Rect2 = (s["rect"] as Rect2).grow(-2.0)
		if s["do"] == "balloon":
			# The balloon itself shows where it would hang.
			_over.draw_circle(Vector2(r.get_center().x, r.position.y - 12.0), 7.0 if i == pick else 4.0, Color(GOLD, 1.0 if i == pick else 0.6))
		elif i == pick:
			_over.draw_rect(r, Color(GOLD, 0.65 + 0.35 * sin(_t * 5.0)), false, 4.0)
		elif not hand.is_empty() and not s.get("swap", false):
			_over.draw_rect(r, Color(GOLD, 0.10))
			_over.draw_rect(r, Color(GOLD, 0.55), false, 2.0)
	_draw_shelf()


## What she weighs against what her balloons lift.
func _draw_weight(at: Vector2) -> void:
	var w: float = _shown.weight()
	var l: float = maxf(_shown.lift(), 0.1)
	var part: float = w / l
	var colour: Color = RED if part > 1.0 else (GOLD if part > T.EASY_LOAD else GREEN)
	_words("Too heavy to fly" if part > 1.0 else ("Heavy, so her heat goes faster" if part > T.EASY_LOAD else "Weight on her balloons"), at, 15, colour)
	var bar := Rect2(at + Vector2(0, 24), Vector2(270, 14))
	_over.draw_rect(bar.grow(2.0), INK)
	_over.draw_rect(bar, Color("3a3346"))
	_over.draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(part, 1.0), bar.size.y)), colour)


func _draw_shelf() -> void:
	_over.draw_style_box(Hud.plate(), Rect2(-20, size.y - SHELF - 6.0, size.x + 40.0, SHELF + 40.0))
	# What's in your hand is still yours, or still to pay for.
	var all: RefCounted = base
	if not hand.is_empty():
		all = Design.new()
		all.become(base.copy())
		if hand["what"] == "balloon":
			all.balloons.append({"size": hand["id"], "at": 0.0})
		elif hand["what"] == "propeller":
			all.propellers += 1
		elif hand["what"] == "part":
			all.parts[999] = hand["id"]
		else:
			all.rooms[Design.NOWHERE] = hand["id"]
	var b: Dictionary = bill_for(all)
	var left_c: int = crowns - int(b["crowns"])
	var left_s: int = scrap - int(b["scrap"])
	# What you'll have left once this is paid for, with the coin and the cog the prices use.
	var y: float = size.y - SHELF + 19.0
	var x: float = 30.0
	for bit: Array in [["You'll have", 0], [str(left_c), 1, left_c], [str(left_s), 2, left_s], ["left", 0]]:
		if int(bit[1]) == 0:
			_words(bit[0], Vector2(x, y - 10.0), 15, Color(PAPER, 0.85))
			x += _font.get_string_size(bit[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 10.0
		else:
			x += _sum(bit[0], Vector2(x, y), 24, Purse.CREAM if int(bit[2]) >= 0 else Purse.RED, int(bit[1]) == 2) + 14.0
	_words("%s: %s     %s: %s" % [ok_word, "pick up" if hand.is_empty() else "put down", back_word, "leave her as she was" if hand.is_empty() else "put it back"], Vector2(size.x - 430.0, size.y - SHELF + 10.0), 15, Color(PAPER, 0.8), 400.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if not hand.is_empty():
		var shelf: Array[String] = _on_shelf()
		for i: int in shelf.size():
			_draw_card(shelf[i], _card(i), 0.35)
	for i: int in spots.size():
		var s: Dictionary = spots[i]
		var r: Rect2 = s["rect"]
		if not s["do"] in ["buy", "unpack", "done", "off"]:
			continue
		if i == pick:
			_over.draw_rect(r.grow(3.0), GOLD if int(_t * 2.0) % 2 == 0 else Color("c08a55"))
		if s["do"] == "buy":
			var can: bool = left_c >= _asks(s["id"]) and left_s >= int(Design.PRICES[s["id"]][1])
			_draw_card(s["id"], r, 1.0 if can else 0.5, left_c, left_s)
		elif s["do"] == "unpack":
			_draw_card(s["id"], r, 1.0)
		else:
			_over.draw_style_box(_plank(i == pick), r)
			var what: String = "Done" if s["do"] == "done" else ("Leave it crated" if hand.get("crate", false) else "Put it back" if hand.get("new", false) else "Break it up" if hand["what"] == "room" else "Sell it")
			_words(what, r.position + Vector2(0, r.size.y * 0.5 - 14.0), 20, PAPER, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)


## The walnut plank every menu button is painted on.
func _plank(lit: bool) -> StyleBox:
	var sb := StyleBoxTexture.new()
	sb.texture = preload("res://pictures/hud/button.png")
	sb.set_texture_margin_all(16.0)
	sb.modulate_color = Color(1.12, 1.06, 0.96) if lit else Color(0.86, 0.86, 0.9)
	return sb


## A coin or a cog, and a number, from its left-hand end. Gives back how wide it is.
func _sum(text: String, at: Vector2, px: int, colour: Color, scrapped: bool = false) -> float:
	if not scrapped:
		return Purse.sum(_over, _font, text, at, px, colour, true)
	var high: float = px * 1.1
	_over.draw_texture_rect(preload("res://pictures/hud/gear.png"), Rect2(at - Vector2(0, high * 0.5), Vector2(high, high)), false, Color(1, 1, 1, colour.a))
	_over.draw_string(_font, at + Vector2(high + 5.0, (_font.get_ascent(px) - _font.get_descent(px)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)
	return high + 5.0 + _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## What a card costs, along its bottom: crowns, and scrap if it takes any, in red for whichever you haven't enough of.
func _draw_cost(id: String, r: Rect2, y: float, strong: float, have_c: int, have_s: int) -> void:
	var sums: Array = [[_asks(id), have_c, false]]
	if int(Design.PRICES[id][1]) > 0:
		sums.append([int(Design.PRICES[id][1]), have_s, true])
	var px: int = 15 if r.size.x >= 84.0 else 13
	var wide: float = 0.0
	# Two long prices side by side get smaller letters before they're stacked, since stacked they crowd the name.
	for smaller: int in [px, 12]:
		px = smaller
		wide = 8.0 * (sums.size() - 1)
		for s: Array in sums:
			wide += px * 1.1 + 5.0 + _font.get_string_size(str(s[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if wide <= r.size.x - 4.0:
			break
	var stacked: bool = wide > r.size.x - 4.0
	var x: float = r.position.x + (r.size.x - wide) * 0.5
	for i: int in sums.size():
		var s: Array = sums[i]
		var short: bool = int(s[0]) > int(s[1])
		var at: Vector2 = Vector2(r.position.x + 12.0, y + 17.0 * i - 8.0 * (sums.size() - 1)) if stacked else Vector2(x, y)
		x += _sum(str(s[0]), at, px, Purse.RED if short else Color(GOLD, strong), s[2]) + 8.0


func _draw_card(id: String, r: Rect2, strong: float, have_c: int = 99999, have_s: int = 99999) -> void:
	_over.draw_rect(r, Color("3a3346"))
	var room: bool = _kind(id) == "room"
	var pic: Texture2D = View.picture("rooms/" + id) if room else View.part_picture(("balloon_" if _kind(id) == "balloon" else "") + id)
	var space := Rect2(r.position + Vector2(8, 6), Vector2(r.size.x - 16.0, 58))
	var z: float = minf(space.size.x / pic.get_width(), space.size.y / pic.get_height())
	var drawn: Vector2 = pic.get_size() * z
	_over.draw_texture_rect(pic, Rect2(space.get_center() - drawn * 0.5, drawn), false, Color(1, 1, 1, strong))
	if r.size.x < 84.0:
		# On a crowded shelf there's no space for names, and pointing at something tells you what it is up top.
		if room:
			_words("Class\n%s" % id.get_slice("_", 1).to_upper(), r.position + Vector2(0, 66), 13, Color(GOLD, strong), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_draw_cost(id, r, r.position.y + 84.0, strong, have_c, have_s)
		return
	_words(String(Modules.info(id.get_slice("_", 0))["name"]) if room else _name(id), r.position + Vector2(0, 64), 13, Color(PAPER, strong), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if room:
		_words("Class %s" % id.get_slice("_", 1).to_upper(), r.position + Vector2(0, 84), 13, Color(GOLD, strong), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_draw_cost(id, r, r.position.y + 93.0, strong, have_c, have_s)
