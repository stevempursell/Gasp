extends Node2D
## The ship builder: pick a painted room, put it anywhere that joins onto her, and the hull closes round it.
## `-- --check` runs the checks. `-- --shot=<file> --ship=<0 to 3> [--hold=boiler_d] [--aboard]` takes a picture.

const Design := preload("res://design.gd")
const View := preload("res://ship_view.gd")
const CELL := View.CELL
const PAPER := Color("efe0bb")
const GOLD := Color("ffd98a")
const BAD := Color("ff9a80")
const GOOD := Color("bfe8b0")
const INK := Color("1d1418")
const WOOD := Color("35222a")
const EDGE := Color("7a5a3e")
const TRAY := 262.0                  # How much of the bottom of the screen the pieces take.
const SAVE := "user://ship.json"
const LADDER_X := 180.0              # Where in its cell a ladder is.

var ship := Design.new()
var view := View.new()
var sky := Node2D.new()
var over := Node2D.new()             # What's in your hand, drawn over her and moving with her.
var ui := Node2D.new()
var rank: int = 0                    # Which class of room the tray gives: 0 is D.
var held: Dictionary = {}            # {"what": "room", "part" or "balloon", "id"}. Empty hands are {}.
var cards: Array[Dictionary] = []    # The tray: {"rect", "what", "id"}.
var undo: Array[Dictionary] = []
var said: String = ""
var said_for: float = 0.0
var t: float = 0.0
var zoom_to: float = 1.0
var place_to := Vector2.ZERO
var font: Font
var testing: bool = false            # A check or a picture: leave the saved ship alone.
# Going aboard.
var aboard: bool = false
var at := Vector2.ZERO               # Your feet, in the ship's pixels.
var line: int = 0                    # Which floor you're on: 0 is the deck, 1 the floor of the first rooms.
var climbing: Vector2i = Design.NOWHERE
var facing: float = 1.0
var moving: bool = false


func _ready() -> void:
	font = ThemeDB.fallback_font
	add_child(sky)
	sky.draw.connect(_draw_sky)
	view.ship = ship
	add_child(view)
	view.add_child(over)
	over.draw.connect(_draw_over)
	add_child(ui)
	ui.draw.connect(_draw_ui)
	view.walker.draw.connect(_draw_you)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	testing = not args.is_empty()
	var shot: String = ""
	var start: int = -1
	for a: String in args:
		if a == "--check":
			_check()
			return
		if a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
		if a.begins_with("--ship="):
			start = int(a.trim_prefix("--ship="))
		if a.begins_with("--hold="):
			held = {"what": "room", "id": a.trim_prefix("--hold=")}
	if testing or not _load():
		ship.begin(maxi(0, start))
	_changed()
	_settle(1.0)
	if args.has("--aboard"):
		_go_aboard()
	_settle(1.0)
	if shot != "":
		for i: int in 8:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()


# --- Changing her ---

func _changed() -> void:
	ship.tidy()
	view.rebuild()
	view.move_child(over, -1)
	if not testing:
		_save()


## Where she should be on the screen: all of her while you build, and close in on you once you're aboard.
func _aim() -> void:
	var screen: Vector2 = get_viewport_rect().size
	if aboard:
		zoom_to = 1.0
		place_to = screen * Vector2(0.5, 0.62) - at.rotated(view.rotation)
		return
	var b: Rect2 = view.bounds()
	if held.get("what", "") == "room":           # Room to see the empty places all round her.
		b = b.merge(Rect2(view.left - CELL.x, 0, view.right - view.left + CELL.x * 2.0, minf(view.deep + CELL.y, (Design.DEEPEST + 1) * CELL.y)))
	var space := Rect2(40, 116, screen.x - 80.0, screen.y - TRAY - 146.0)
	zoom_to = minf(0.8, minf(space.size.x / b.size.x, space.size.y / b.size.y))
	place_to = space.get_center() - b.get_center() * zoom_to


func _settle(f: float) -> void:
	_aim()
	view.scale = view.scale.lerp(Vector2.ONE * zoom_to, f)
	view.position = view.position.lerp(place_to, f)


func _keep() -> void:
	undo.append(ship.copy())
	if undo.size() > 60:
		undo.pop_front()


func _say(s: String) -> void:
	said = s
	said_for = 3.0


func _save() -> void:
	var d: Dictionary = {"rooms": [], "parts": [], "balloons": ship.balloons}
	for c: Vector2i in ship.rooms:
		d["rooms"].append([c.x, c.y, ship.rooms[c]])
	for col: int in ship.parts:
		d["parts"].append([col, ship.parts[col]])
	var f: FileAccess = FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


func _load() -> bool:
	if not FileAccess.file_exists(SAVE):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not d is Dictionary:
		return false
	for r: Array in d["rooms"]:
		ship.rooms[Vector2i(int(r[0]), int(r[1]))] = String(r[2])
	for p: Array in d["parts"]:
		ship.parts[int(p[0])] = String(p[1])
	for b: Dictionary in d["balloons"]:
		ship.balloons.append({"size": String(b["size"]), "at": float(b["at"])})
	return not ship.rooms.is_empty() and Design.sound(ship.rooms)


# --- The mouse ---

func _mouse() -> Vector2:
	return view.get_global_transform().affine_inverse() * get_global_mouse_position()


func _cell() -> Vector2i:
	return Vector2i((_mouse() / CELL).floor())


## A balloon's middle snaps to half a cell.
func _hang() -> float:
	return snappedf(_mouse().x / CELL.x, 0.5)


func _over_tray() -> bool:
	return ui.get_local_mouse_position().y > get_viewport_rect().size.y - TRAY


func _why_not() -> String:
	match String(held.get("what", "")):
		"room":
			return ship.no_room(_cell())
		"part":
			return ship.no_part(_cell().x)
		"balloon":
			return ship.no_balloon(held["id"], _hang())
	return ""


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and not aboard:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_click()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			if held.is_empty():
				_lift(false)
			else:
				held = {}
	if e is InputEventKey and e.pressed and not e.echo:
		_key(e)


func _key(e: InputEventKey) -> void:
	match e.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			_set_rank(e.keycode - KEY_1)
		KEY_Z:
			if e.ctrl_pressed and not undo.is_empty() and not aboard:
				ship.become(undo.pop_back())
				held = {}
				_changed()
		KEY_F1, KEY_F2, KEY_F3, KEY_F4:
			if not aboard:
				_keep()
				ship.begin(e.keycode - KEY_F1)
				held = {}
				_changed()
		KEY_T:
			if aboard:
				aboard = false
			else:
				_go_aboard()
		KEY_ESCAPE:
			held = {}
			aboard = false


func _set_rank(n: int) -> void:
	rank = n
	if held.get("what", "") == "room":
		held["id"] = String(held["id"]).left(-1) + Design.CLASSES[rank]


func _click() -> void:
	for c: Dictionary in cards:
		if Rect2(c["rect"]).has_point(ui.get_local_mouse_position()):
			if c["what"] == "rank":
				_set_rank(c["id"])
			else:
				held = {"what": c["what"], "id": String(c["id"]) + ("_" + Design.CLASSES[rank] if c["what"] == "room" else "")}
			return
	if _over_tray():
		return
	if held.is_empty():
		_lift(true)
		return
	var why: String = _why_not()
	if why != "":
		_say(why)
		return
	_keep()
	match String(held["what"]):
		"room":
			ship.rooms[_cell()] = held["id"]
		"part":
			ship.parts[_cell().x] = held["id"]
		"balloon":
			ship.balloons.append({"size": held["id"], "at": _hang()})
	if held.has("moved") or held["what"] != "room":       # A new room stays in hand, so you can lay several.
		held = {}
	_changed()


## Takes what's under the mouse: into your hand, or off her altogether.
func _lift(into_hand: bool) -> void:
	if _over_tray():
		return
	var m: Vector2 = _mouse()
	var c: Vector2i = _cell()
	var got: Dictionary = {}
	if ship.rooms.has(c):
		var why: String = ship.no_take(c)
		if why != "":
			_say(why)
			return
		_keep()
		got = {"what": "room", "id": ship.rooms[c], "moved": true}
		ship.rooms.erase(c)
	elif ship.parts.has(c.x) and m.y < ship.top(c.x) * CELL.y and m.y > ship.top(c.x) * CELL.y - 300.0:
		_keep()
		got = {"what": "part", "id": ship.parts[c.x], "moved": true}
		ship.parts.erase(c.x)
	else:
		for i: int in ship.balloons.size():
			if view.balloon_rect(ship.balloons[i]["size"], ship.balloons[i]["at"]).has_point(m):
				_keep()
				got = {"what": "balloon", "id": ship.balloons[i]["size"], "moved": true}
				ship.balloons.remove_at(i)
				break
	if got.is_empty():
		return
	held = got if into_hand else {}
	_changed()


# --- Aboard ---

func _go_aboard() -> void:
	aboard = true
	held = {}
	line = 0
	climbing = Design.NOWHERE
	at = Vector2((ship.first() + 0.5) * CELL.x, _floor(ship.first(), 0))


func _floor(col: int, l: int) -> float:
	return l * CELL.y - (10.0 if ship.rooms.has(Vector2i(col, l - 1)) else 22.0)


func _walk(dt: float, go: Vector2) -> void:
	moving = false
	if climbing != Design.NOWHERE:
		at.y += go.y * 300.0 * dt
		moving = go.y != 0.0
		var up: float = _floor(climbing.x, climbing.y)
		var down: float = _floor(climbing.x, climbing.y + 1)
		if at.y <= up or at.y >= down:
			line = climbing.y if at.y <= up else climbing.y + 1
			at.y = clampf(at.y, up, down)
			climbing = Design.NOWHERE
		return
	var col: int = clampi(floori(at.x / CELL.x), ship.first(), ship.last())
	if go.y != 0.0:
		var c := Vector2i(col, line - 1 if go.y < 0.0 else line)
		if ship.ladders().has(c) and absf(at.x - (c.x * CELL.x + LADDER_X)) < 46.0:
			climbing = c
			at.x = c.x * CELL.x + LADDER_X
			return
	if go.x != 0.0:
		facing = signf(go.x)
		var x: float = at.x + go.x * 330.0 * dt
		var to: int = floori((x + facing * 22.0) / CELL.x)
		var past: bool = line == 0 and ((to < ship.first() and x > view.left - 100.0) or (to > ship.last() and x < view.right + 100.0))
		if past or ship.stands(to, line):
			at.x = x
			moving = true
	col = clampi(floori(at.x / CELL.x), ship.first(), ship.last())
	at.y = move_toward(at.y, _floor(col, line), 120.0 * dt)


func _down(a: Key, b: Key) -> float:
	return 1.0 if Input.is_key_pressed(a) or Input.is_key_pressed(b) else 0.0


func _process(dt: float) -> void:
	t += dt
	said_for -= dt
	_lay_tray()
	_settle(1.0 - exp(-dt * 7.0))
	# She only leans once you're aboard, so building stays level.
	var lean: float = deg_to_rad(ship.lean()) + sin(t * 0.7) * 0.006 if aboard else 0.0
	view.rotation = lerp_angle(view.rotation, lean, 1.0 - exp(-dt * 2.0))
	if aboard:
		_walk(dt, Vector2(_down(KEY_D, KEY_RIGHT) - _down(KEY_A, KEY_LEFT), _down(KEY_S, KEY_DOWN) - _down(KEY_W, KEY_UP)))
	for n: Node2D in [view.walker, over, ui, sky]:
		n.queue_redraw()


# --- Drawing ---

func _draw_sky() -> void:
	var s: Vector2 = get_viewport_rect().size
	var tex: Texture2D = View.picture("sky-1-far")
	var k: float = maxf(s.x / tex.get_width(), s.y / tex.get_height())
	sky.draw_texture_rect(tex, Rect2((s - tex.get_size() * k) * 0.5, tex.get_size() * k), false)


func _draw_you() -> void:
	if not aboard:
		return
	var n: String = "walk-%d" % (int(t * 10.0) % 6 + 1) if moving else "idle-%d" % (int(t * 6.0) % 8 + 1)
	var tex: Texture2D = View.picture("player/" + n)
	view.walker.draw_set_transform(at, 0.0, Vector2(facing, 1.0))
	view.walker.draw_texture(tex, Vector2(-tex.get_width() * 0.5, -tex.get_height()))


func _draw_over() -> void:
	if aboard:
		return
	if held.is_empty():
		if not _over_tray() and ship.rooms.has(_cell()):
			over.draw_rect(Rect2(Vector2(_cell()) * CELL + Vector2(6, 10), CELL - Vector2(12, 8)), GOLD, false, 5.0)
		return
	if held["what"] == "room":
		# Everywhere it could go.
		for y: int in range(Design.HIGHEST, Design.DEEPEST + 1):
			for x: int in range(ship.first() - 1, ship.last() + 2):
				if ship.no_room(Vector2i(x, y)) == "":
					var r := Rect2(Vector2(x, y) * CELL + Vector2(14, 14), CELL - Vector2(28, 28))
					over.draw_rect(r, Color(GOLD, 0.14))
					over.draw_rect(r, Color(GOLD, 0.6 + 0.2 * sin(t * 4.0)), false, 4.0)
	if _over_tray():
		return
	var tint: Color = Color(1, 1, 1, 0.85) if _why_not() == "" else Color(1.0, 0.5, 0.45, 0.6)
	match String(held["what"]):
		"room":
			over.draw_texture(View.picture("rooms/" + String(held["id"])), Vector2(_cell()) * CELL, tint)
		"part":
			var col: int = _cell().x
			View.draw_part(over, held["id"], col, ship.top(col), tint)
		"balloon":
			over.draw_texture(View.part_picture("balloon_" + String(held["id"])), view.balloon_rect(held["id"], _hang()).position, tint)


func _text(p: Vector2, s: String, size: int = 19, col: Color = PAPER, wide: float = -1.0, how: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	ui.draw_string_outline(font, p, s, how, wide, size, 6, Color(INK, 0.8))
	ui.draw_string(font, p, s, how, wide, size, col)


## Lays the pieces out along the bottom of the screen: rooms on top, then what goes on deck and over it.
func _lay_tray() -> void:
	var s: Vector2 = get_viewport_rect().size
	var top: float = s.y - TRAY
	cards.clear()
	for i: int in Design.CLASSES.size():
		cards.append({"rect": Rect2(30.0, top + 22.0 + i * 31.0, 96, 28), "what": "rank", "id": i, "name": "Class " + Design.CLASSES[i].to_upper()})
	var x: float = 136.0
	var wide: float = (s.x - x - 30.0) / Design.ROOMS.size() - 8.0
	for k: String in Design.ROOMS:
		cards.append({"rect": Rect2(x, top + 22.0, wide, 122), "what": "room", "id": k, "name": Design.ROOMS[k]["name"],
			"picture": "rooms/%s_%s" % [k, Design.CLASSES[rank]], "note": "Weighs %s" % String.num(Design.ROOMS[k]["weight"][rank], 1)})
		x += wide + 8.0
	x = 30.0
	wide = (s.x - 60.0) / (Design.PARTS.size() + Design.BALLOONS.size()) - 8.0
	for k: String in Design.PARTS:
		cards.append({"rect": Rect2(x, top + 152.0, wide, 100), "what": "part", "id": k, "name": Design.PARTS[k]["name"],
			"picture": "parts/" + k, "note": "Weighs %s" % String.num(Design.PARTS[k]["weight"], 1)})
		x += wide + 8.0
	for k: String in Design.BALLOONS:
		cards.append({"rect": Rect2(x, top + 152.0, wide, 100), "what": "balloon", "id": k, "name": Design.BALLOONS[k]["name"],
			"picture": "parts/balloon_" + k, "note": "Lifts %d" % int(Design.BALLOONS[k]["lift"])})
		x += wide + 8.0


func _draw_card(c: Dictionary) -> void:
	var r: Rect2 = c["rect"]
	if c["what"] == "rank":
		ui.draw_rect(r, Color("5a3d2c") if rank == c["id"] else WOOD)
		ui.draw_rect(r, GOLD if rank == c["id"] else EDGE, false, 2.0)
		_text(r.position + Vector2(0, 20), c["name"], 15, PAPER, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var mine: bool = held.get("what", "") == c["what"] and String(held.get("id", "")).begins_with(c["id"])
	var hot: bool = r.has_point(ui.get_local_mouse_position())
	ui.draw_rect(r, WOOD)
	ui.draw_rect(r, GOLD if mine else (PAPER if hot else EDGE), false, 3.0)
	var tex: Texture2D = View.picture(c["picture"])
	var box := Rect2(r.position + Vector2(5, 5), r.size - Vector2(10, 30))
	var k: float = minf(box.size.x / tex.get_width(), box.size.y / tex.get_height())
	ui.draw_texture_rect(tex, Rect2(box.get_center() - tex.get_size() * k * 0.5, tex.get_size() * k), false)
	_text(Vector2(r.position.x + 4.0, r.end.y - 8.0), c["name"], 15, PAPER, r.size.x - 8.0, HORIZONTAL_ALIGNMENT_CENTER)
	if hot:
		_text(r.position + Vector2(8, 22), c["note"], 15, GOLD)


func _draw_ui() -> void:
	var s: Vector2 = get_viewport_rect().size
	if aboard:
		_text(Vector2(30, 46), "Aboard", 30, GOLD)
		_text(Vector2(30, 76), "A and D walk, W and S climb a ladder. T goes back to building.")
		return
	_text(Vector2(30, 46), "Build her", 30, GOLD)
	_text(Vector2(30, 76), "Click a piece, then click where it goes. Click a fitted one to move it, or right-click to take it off.")
	_text(Vector2(30, 102), "1 to 4 pick the rooms' class. Ctrl+Z undoes. F1 to F4 load a ship to start from. T goes aboard.")
	var x: float = s.x - 660.0
	var count: String = "1 room" if ship.rooms.size() == 1 else "%d rooms" % ship.rooms.size()
	_text(Vector2(x, 46), "She weighs %s and can lift %d" % [String.num(ship.weight(), 1), int(ship.lift())], 22,
		BAD if ship.weight() > ship.lift() else GOOD, 630, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(Vector2(x, 76), "%s, and space for %d cargo" % [count, ship.space()], 19, PAPER, 630, HORIZONTAL_ALIGNMENT_RIGHT)
	var needs: Array[String] = ship.needs()
	if needs.is_empty():
		_text(Vector2(x, 102), "She'll fly.", 19, GOOD, 630, HORIZONTAL_ALIGNMENT_RIGHT)
	for i: int in needs.size():
		_text(Vector2(x, 102 + i * 26), needs[i], 19, BAD, 630, HORIZONTAL_ALIGNMENT_RIGHT)
	var top: float = s.y - TRAY
	ui.draw_rect(Rect2(0, top, s.x, TRAY), Color("22161c"))
	ui.draw_rect(Rect2(0, top - 4.0, s.x, 6), EDGE)
	for c: Dictionary in cards:
		_draw_card(c)
	if said_for > 0.0:
		_text(Vector2(0, top - 30.0), said, 24, BAD, s.x, HORIZONTAL_ALIGNMENT_CENTER)


# --- Checks ---

var _n: int = 0
var _failed: int = 0


func _ok(what: String, good: bool) -> void:
	_n += 1
	if not good:
		_failed += 1
		print("FAILED: ", what)


## Every room under the deck is inside her hull.
func _covered() -> bool:
	for c: Vector2i in ship.rooms:
		if c.y >= 0:
			for x: float in [c.x * CELL.x, (c.x + 1) * CELL.x]:
				if view.keel_y(x) < (c.y + 1) * CELL.y + 6.0:
					return false
	return true


## Every room can be walked to from the deck, by her ladders.
func _reached() -> bool:
	var lad: Dictionary[Vector2i, bool] = ship.ladders()
	var seen: Dictionary[Vector2i, bool] = {}
	var queue: Array[Vector2i] = []
	for col: int in range(ship.first(), ship.last() + 1):
		if ship.stands(col, 0):
			seen[Vector2i(col, 0)] = true
			queue.append(Vector2i(col, 0))
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		var next: Array[Vector2i] = [p + Vector2i.LEFT, p + Vector2i.RIGHT]
		if lad.has(p + Vector2i.UP):
			next.append(p + Vector2i.UP)
		if lad.has(p):
			next.append(p + Vector2i.DOWN)
		for q: Vector2i in next:
			if ship.stands(q.x, q.y) and not seen.has(q):
				seen[q] = true
				queue.append(q)
	for c: Vector2i in ship.rooms:
		if not seen.has(c + Vector2i.DOWN):
			return false
	return true


func _point(p: Vector2, button: MouseButton = MOUSE_BUTTON_NONE) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	Input.parse_input_event(m)
	Input.flush_buffered_events()
	await get_tree().process_frame
	if button != MOUSE_BUTTON_NONE:
		for down: bool in [true, false]:
			var b := InputEventMouseButton.new()
			b.button_index = button
			b.pressed = down
			b.position = p
			b.global_position = p
			Input.parse_input_event(b)
		Input.flush_buffered_events()
	await get_tree().process_frame


func _on_screen(c: Vector2i) -> Vector2:
	_settle(1.0)
	return view.get_global_transform() * ((Vector2(c) + Vector2(0.5, 0.5)) * CELL)


func _card_at(what: String, id: String) -> Vector2:
	for c: Dictionary in cards:
		if c["what"] == what and str(c["id"]) == id:
			return Rect2(c["rect"]).get_center()
	return Vector2.ZERO


## The real thing, clicked: pick up pieces from the tray, fit them, move one, take one off, and undo.
func _check_mouse() -> void:
	get_window().size = Vector2i(1920, 1080)
	ship.begin(0)
	held = {}
	_changed()
	await get_tree().process_frame
	await get_tree().process_frame
	await _point(_card_at("room", "forge"), MOUSE_BUTTON_LEFT)
	_ok("clicking a card picks it up", held.get("id", "") == "forge_d")
	await _point(_on_screen(Vector2i(0, 1)), MOUSE_BUTTON_LEFT)
	_ok("clicking under her fits a room there", ship.rooms.get(Vector2i(0, 1), "") == "forge_d")
	await _point(_on_screen(Vector2i(-1, 0)), MOUSE_BUTTON_LEFT)
	_ok("and another at her stern with the same hand", ship.rooms.get(Vector2i(-1, 0), "") == "forge_d")
	await _point(_on_screen(Vector2i(4, 2)), MOUSE_BUTTON_LEFT)
	_ok("but not out in the sky", ship.rooms.size() == 4 and said != "")
	await _point(_on_screen(Vector2i(4, 2)), MOUSE_BUTTON_RIGHT)
	_ok("right-click empties your hand", held.is_empty())
	await _point(_on_screen(Vector2i(0, 1)), MOUSE_BUTTON_LEFT)
	_ok("clicking a fitted room lifts it", held.get("id", "") == "forge_d" and not ship.rooms.has(Vector2i(0, 1)))
	await _point(_on_screen(Vector2i(1, -1)), MOUSE_BUTTON_LEFT)
	_ok("and it goes down on her deck", ship.rooms.get(Vector2i(1, -1), "") == "forge_d" and held.is_empty())
	await _point(_on_screen(Vector2i(-1, 0)), MOUSE_BUTTON_RIGHT)
	_ok("right-click takes a room off", not ship.rooms.has(Vector2i(-1, 0)))
	var k := InputEventKey.new()
	k.keycode = KEY_Z
	k.ctrl_pressed = true
	k.pressed = true
	_key(k)
	_ok("undo puts it back", ship.rooms.has(Vector2i(-1, 0)))
	await _point(_card_at("part", "lantern"), MOUSE_BUTTON_LEFT)
	await _point(_on_screen(Vector2i(-1, -1)), MOUSE_BUTTON_LEFT)
	_ok("a lantern goes on her deck", ship.parts.get(-1, "") == "lantern")
	ship.balloons.clear()
	_changed()
	await _point(_card_at("balloon", "medium"), MOUSE_BUTTON_LEFT)
	await _point(_on_screen(Vector2i(0, -2)), MOUSE_BUTTON_LEFT)
	_ok("a balloon goes over her", ship.balloons.size() == 1)


func _check() -> void:
	for i: int in Design.STARTS.size():
		ship.begin(i)
		view.rebuild()
		_ok("starting ship %d is sound" % i, Design.sound(ship.rooms))
		_ok("starting ship %d can fly: %s" % [i, ship.needs()], ship.needs().is_empty())
		_ok("starting ship %d's rooms are inside her hull" % i, _covered())
		_ok("starting ship %d can be walked all through" % i, _reached())
	ship.begin(0)
	_ok("a room can't float free", ship.no_room(Vector2i(5, 0)) != "")
	_ok("a room can go beside her", ship.no_room(Vector2i(2, 0)) == "")
	_ok("a room can go under her", ship.no_room(Vector2i(1, 1)) == "")
	_ok("a room can go on her deck", ship.no_room(Vector2i(0, -1)) == "")
	_ok("a second floor needs a first", ship.no_room(Vector2i(0, -2)) != "")
	_ok("balloons can't overlap", ship.no_balloon("small", 1.5) != "")
	_ok("two things can't stand in one place", ship.no_part(0) != "")
	ship.rooms[Vector2i(2, 0)] = "map_d"
	_ok("a room that holds another on can't go", ship.no_take(Vector2i(1, 0)) != "")
	_ok("an end room can go", ship.no_take(Vector2i(2, 0)) == "")
	# Walking: down the ladder from the deck and back up.
	ship.begin(0)
	view.rebuild()
	_go_aboard()
	var c: Vector2i = ship.ladders().keys()[0]
	at.x = c.x * CELL.x + LADDER_X
	for i: int in 200:
		_walk(0.02, Vector2(0, 1))
	_ok("you can climb down into her", line == 1)
	for i: int in 200:
		_walk(0.02, Vector2(0, -1))
	_ok("and back up on deck", line == 0)
	aboard = false
	await _check_mouse()
	# A lot of ships built at random.
	var pick := RandomNumberGenerator.new()
	pick.seed = 5
	var kinds: Array[String] = Design.ROOMS.keys()
	var bad: Dictionary[String, int] = {"sound": 0, "inside their hulls": 0, "walkable": 0}
	var most: int = 0
	for i: int in 400:
		ship.begin(0)
		ship.parts.clear()
		for k: int in pick.randi_range(1, 60):
			var p := Vector2i(pick.randi_range(ship.first() - 1, ship.last() + 1), pick.randi_range(Design.HIGHEST, Design.DEEPEST))
			if ship.rooms.has(p):
				if pick.randf() < 0.3 and ship.no_take(p) == "":
					ship.rooms.erase(p)
			elif ship.no_room(p) == "":
				ship.rooms[p] = kinds[pick.randi() % kinds.size()] + "_d"
		view.rebuild()
		most = maxi(most, ship.rooms.size())
		bad["sound"] += int(not Design.sound(ship.rooms))
		bad["inside their hulls"] += int(not _covered())
		bad["walkable"] += int(not _reached())
	for k: String in bad:
		_ok("400 random ships are %s (%d aren't)" % [k, bad[k]], bad[k] == 0)
	print("%d checks, %d failed. The biggest random ship had %d rooms." % [_n, _failed, most])
	get_tree().quit(_failed)
