extends Control
## Prompts, the height chart, the speed, the beacon, warnings, damage, the menu and the end of the trip.

const Flight := preload("res://flight.gd")
const Ship := preload("res://ship.gd")
const T := preload("res://tuning.gd")
const Stores := preload("res://stores.gd")
const Art := preload("res://art.gd")
const Crate := preload("res://crate.gd")
const MenuPanel := preload("res://panel.gd")

signal restart_chosen
signal steady_chosen(on: bool)
signal sound_chosen(on: bool)

class Prompt:
	var at: Vector2
	var action: String
	var text: String
	var progress: float = -1.0

enum Device { KEYS, XBOX, PLAYSTATION }

const LABELS: Dictionary[String, Array] = {
	"left_right": ["A D", "Stick", "Stick"],
	"up_down": ["W S", "Stick", "Stick"],
	"down": ["S", "Stick", "Stick"],
	"up": ["W", "Stick", "Stick"],
	"move_all": ["W A S D", "Stick", "Stick"],
	"jump": ["Space", "A", "Cross"],
	"grab": ["E", "Y", "Triangle"],
	"labels": ["Alt", "X", "Square"],
	"build": ["B", "B", "Circle"],
	"zoom": ["Scroll", "D-pad", "D-pad"],
	"restart": ["R", "View", "Create"],
	"menu": ["Esc", "Menu", "Options"],
	"pause": ["P", "Menu", "Options"],
	"choose": ["W S", "D-pad", "D-pad"],
	"inventory": ["Tab", "LB", "L1"],
}
## Which way to push the stick. Its picture has an arrow for each one.
const STICK_WAYS: Dictionary[String, Array] = {
	"left_right": [Vector2.LEFT, Vector2.RIGHT], "up_down": [Vector2.UP, Vector2.DOWN], "down": [Vector2.DOWN], "up": [Vector2.UP],
	"move_all": [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN],
}
const INK := Color("1d1824")
const PAPER := Color("fff4dc")

## Every piece of text has at least this much room around it, and this much between it and the next one.
const SIDE := 16.0
const TOP := 10.0
const APART := 12.0

var device: Device = Device.KEYS
var prompts: Array[Prompt] = []
var flight: Flight
var at_wheel: bool = false
var holding: bool = false
## Seconds left of being well fed. A small sign shows while it lasts.
var fed: float = 0.0
## Where to show the prompt, above what's highlighted. Vector2.INF if nothing is.
var grab_at: Vector2 = Vector2.INF
## What's highlighted (just one): {"action", "name", "hold", "fill", "point"}. "name" is what the use key does, such
## as "Close valve", "hold" what holding it does, "fill" how far through a hold you are (-1 for none), and "point" the
## top of it on the screen.
var grab_items: Array[Dictionary] = []
## While Alt is held: the name of everything usable nearby, {"name", "point"}.
var labels: Array[Dictionary] = []
## "+3 scrap" and the like, rising from where they happened: {"at" on the ship, "words", "age"}.
var pops: Array[Dictionary] = []
## Turns a place on the ship into a place on the screen.
var to_screen: Callable
## The machine a panel is open beside, on the screen. The panel goes next to it.
var panel_near: Rect2 = Rect2()
## Where you are on the screen, so the line above what's in reach never covers you.
var grab_avoid: Rect2 = Rect2()
## Where that line was drawn, so the checks can see it never covers you.
var grab_box: Rect2 = Rect2()
var next_seen: bool = false
var goal: Vector2 = T.WRECK
var going: float = 0.0
var diving: float = 0.0
## The stores, shown for a moment when they change.
var stores: Stores = null
var _stores_left: float = 0.0
## The menu in the middle of the screen, for the forge, building, crates and the stores.
var panel: MenuPanel
## What's broken: what it is, what it's doing and where to go.
var cards: Array[Array] = []
## Rough patches off the screen: {"at": where on the screen, "seconds": how soon}.
var warnings: Array[Dictionary] = []
var show_beacon: bool = true
var beacon_at: Vector2 = Vector2.ZERO
var beacon_strength: float = 0.0
var steady: bool = false
var sound_on: bool = true

## The boxes and text drawn this frame. Boxes move out of each other's way, and the checks measure them.
var boxes: Array[Rect2] = []
var texts: Array[Rect2] = []
var box_of_text: Array[Rect2] = []

var _font: Font
var _message: String = ""
var _message_left: float = 0.0
var _alert_left: float = 0.0
var _message_age: float = 0.0
var _end_title: String = ""
var _end_lines: Array[String] = []
var _end_age: float = 0.0
var _flash: float = 0.0
var _t: float = 0.0
var _menu: PanelContainer
var _steady_button: Button
var _sound_button: Button
var _first_button: Button
var _menu_help: Label
## Where the end of the trip's pause button is, so the mouse can use it.
var pause_rect: Rect2 = Rect2()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_build_menu()
	panel = MenuPanel.new()
	add_child(panel)


## Words that rise from a place on the ship and fade, such as "+3 scrap" when a crate opens.
func pop(at: Vector2, words: Array[String]) -> void:
	pops.append({"at": at, "words": words, "age": 0.0})


## For something that needs a reaction now. Tips wait until it's gone.
func alert(text: String, seconds: float = 5.0) -> void:
	say(text, seconds)
	_alert_left = seconds - 1.0


func has_alert() -> bool:
	return _alert_left > 0.0


func say(text: String, seconds: float = 4.0) -> void:
	_message = text
	_message_left = seconds
	_message_age = 0.0


func new_run() -> void:
	_flash = 1.0
	pops.clear()
	_alert_left = 0.0
	_end_title = ""


func show_end(title: String, lines: Array[String]) -> void:
	_end_title = title
	_end_lines = lines
	_end_age = 0.0


func is_ended() -> bool:
	return _end_title != ""


func is_menu_open() -> bool:
	return _menu.visible


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4):
		var pad: String = Input.get_joy_name(event.device).to_lower()
		device = Device.XBOX
		for word: String in ["ps4", "ps5", "dualsense", "dualshock", "sony", "playstation"]:
			if pad.contains(word):
				device = Device.PLAYSTATION
	elif event is InputEventKey or event is InputEventMouseButton:
		device = Device.KEYS
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 6.0:
		device = Device.KEYS
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and pause_rect.has_point(click.position) and not _menu.visible:
		get_tree().paused = not get_tree().paused
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu"):
		if _menu.visible or not get_tree().paused:
			toggle_menu()
		else:
			get_tree().paused = false
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _menu.visible:
		toggle_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and not _menu.visible:
		# P stops and starts the game, wherever you are.
		get_tree().paused = not get_tree().paused
		get_viewport().set_input_as_handled()


func toggle_menu() -> void:
	_menu.visible = not _menu.visible
	get_tree().paused = _menu.visible
	if _menu.visible:
		_update_menu()
		_first_button.grab_focus()


func _build_menu() -> void:
	_menu = PanelContainer.new()
	_menu.visible = false
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(INK, 0.94)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(26)
	style.border_color = Color("c08a55")
	style.set_border_width_all(3)
	_menu.add_theme_stylebox_override("panel", style)
	add_child(_menu)
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	_menu.add_child(list)
	_first_button = _button(list, "Keep playing", toggle_menu)
	_button(list, "Start again", func() -> void:
		toggle_menu()
		restart_chosen.emit())
	_steady_button = _button(list, "", func() -> void: steady_chosen.emit(not steady))
	_sound_button = _button(list, "", func() -> void: sound_chosen.emit(not sound_on))
	_button(list, "Quit", func() -> void: get_tree().quit())
	_menu_help = Label.new()
	_menu_help.add_theme_font_size_override("font_size", 17)
	_menu_help.add_theme_color_override("font_color", Color("cfc3b4"))
	list.add_child(_menu_help)


func _button(list: VBoxContainer, text: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(440, 50)
	b.add_theme_font_size_override("font_size", 22)
	b.mouse_entered.connect(b.grab_focus)
	var focus: StyleBoxFlat = StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("f2c230")
	focus.set_border_width_all(4)
	focus.set_corner_radius_all(6)
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(action)
	list.add_child(b)
	return b


func refresh_menu(new_steady: bool, new_sound: bool) -> void:
	steady = new_steady
	sound_on = new_sound
	_update_menu()


func _update_menu() -> void:
	_steady_button.text = "Steady view: " + ("on (the sky tips, not the ship)" if steady else "off")
	_sound_button.text = "Sound: " + ("on" if sound_on else "off")
	_menu_help.text = "%s  Grab what's lit up, or let go of it\n%s  Walk, and work whatever you're holding\n%s  Jump, or confirm while you're holding something\n%s  Build, or stop building\n%s  Zoom in and out at the wheel\n%s  Start again" % [
		word_for("grab"), "Left stick" if device != Device.KEYS else "W A S D", word_for("jump"), word_for("build"),
		"D-pad up and down" if device != Device.KEYS else "Scroll wheel", word_for("restart")]


func word_for(action: String) -> String:
	return LABELS[action][device]


func _process(dt: float) -> void:
	var real: float = dt / maxf(0.01, Engine.time_scale)
	_t += real
	if not get_tree().paused:
		_message_left = maxf(0.0, _message_left - real)
		_alert_left = maxf(0.0, _alert_left - real)
		_stores_left = maxf(0.0, _stores_left - real)
	_message_age += real
	_end_age += real
	_flash = maxf(0.0, _flash - real * 3.5)
	for p: Dictionary in pops:
		p["age"] = float(p["age"]) + real
	pops = pops.filter(func(p: Dictionary) -> bool: return float(p["age"]) < POP_TIME)
	queue_redraw()


func _draw() -> void:
	boxes.clear()
	texts.clear()
	box_of_text.clear()
	pause_rect = Rect2()
	if _end_title != "":
		_draw_end()
	else:
		_draw_height()
		if not _menu.visible:
			_draw_speed()
			_draw_fed()
			_draw_cards()
			if panel.is_open():
				# The menu goes in the middle, and everything else moves out of its way. Messages show inside it.
				_draw_panel()
			else:
				_draw_bar()
				_draw_message()
				if _stores_left > 0.0 and stores != null:
					draw_stores(stores, Vector2(8, size.y - 170.0))
			_draw_choice()
			_draw_beacon()
			for w: Dictionary in warnings:
				_draw_warning(w)
			# What's around you, then what's highlighted, then anything rising out of a crate. None of it covers you.
			boxes.append(grab_avoid)
			if not panel.is_open():
				_draw_labels()
			if grab_at != Vector2.INF and not panel.is_open():
				_draw_grab()
			_draw_pops()
			boxes.erase(grab_avoid)
	if get_tree().paused and not _menu.visible and not panel.is_open():
		# Stopped with P, or the pause button at the end of the trip.
		var words: String = "Paused. Press %s to carry on." % word_for("pause")
		var ps: Vector2 = _text_size(words, 22)
		var pb: Rect2 = Rect2(size.x * 0.5 - ps.x * 0.5 - SIDE, 96.0, ps.x + SIDE * 2.0, ps.y + TOP * 2.0)
		_round_box(pb, Color("f2c230"), 10)
		_text(words, pb.position + Vector2(SIDE, TOP), 22, INK, pb)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.95, 0.88, _flash * 0.85))
	if _menu.visible:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.1, 0.45))


func _round_box(r: Rect2, color: Color, radius: int = 8) -> void:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	draw_style_box(s, r)


# --- Text and boxes ---

func _text_size(text: String, font_size: int) -> Vector2:
	return Vector2(_text_width(text, font_size), _font.get_ascent(font_size) + _font.get_descent(font_size))


## Draws text with its top left corner at p, and remembers where it went.
func _text(text: String, p: Vector2, font_size: int, color: Color, box: Rect2) -> void:
	draw_string(_font, p + Vector2(0, _font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	texts.append(Rect2(p, _text_size(text, font_size)))
	box_of_text.append(box)


## Splits long text so it's never wider than this.
func _lines(text: String, font_size: int, widest: float) -> Array[String]:
	var out: Array[String] = []
	var line: String = ""
	for word: String in text.split(" "):
		var longer: String = word if line == "" else line + " " + word
		if _text_width(longer, font_size) > widest and line != "":
			out.append(line)
			line = word
		else:
			line = longer
	out.append(line)
	return out


## Keeps a box on the screen and moves it up or down until it isn't on top of another one. Then saves its place.
func _make_room(want: Rect2) -> Rect2:
	var r: Rect2 = want
	r.position = r.position.clamp(Vector2(8, 8), size - r.size - Vector2(8, 8))
	for way: float in [-1.0, 1.0]:
		var moved: Rect2 = r
		for i: int in 24:
			var hit: bool = false
			for other: Rect2 in boxes:
				if moved.grow(3.0).intersects(other):
					moved.position.y = other.position.y - moved.size.y - 4.0 if way < 0.0 else other.end.y + 4.0
					hit = true
			if not hit:
				break
		if moved.position.y >= 8.0 and moved.end.y <= size.y - 8.0:
			boxes.append(moved)
			return moved
	boxes.append(r)
	return r


# --- The height chart: where you are, and how high your heat could take you ---

const CHART := Rect2(18, 34, 58, 560)
const CHART_TOP := 122.0
const CHART_BOTTOM := -96.0


func _chart_y(height: float) -> float:
	return CHART.position.y + CHART.size.y * clampf(inverse_lerp(CHART_TOP, CHART_BOTTOM, height), 0.0, 1.0)


func _draw_height() -> void:
	_round_box(CHART.grow(6.0), Color(INK, 0.8), 14)
	boxes.append(Rect2(CHART.grow(6.0).position, Vector2(110, CHART.size.y + 12.0)))
	var bands: Array[Array] = [
		[CHART_TOP, 66.0, Color("4f86c6")], [66.0, T.STORM_TOP, Color("e7b7a6")],
		[T.STORM_TOP, -28.0, Color("5b4b78")], [-28.0, -66.0, Color("2e2746")], [-66.0, CHART_BOTTOM, Color("a8542c")]]
	for b: Array in bands:
		draw_rect(Rect2(CHART.position.x, _chart_y(b[0]), CHART.size.x, _chart_y(b[1]) - _chart_y(b[0])), b[2])
	var x: float = CHART.get_center().x
	Ship.draw_mark(self, "cloud", Vector2(x - 12.0, _chart_y(42.0)), 13.0, Color(1, 0.95, 0.9, 0.75))
	Ship.draw_mark(self, "cloud", Vector2(x + 12.0, _chart_y(58.0)), 11.0, Color(1, 0.95, 0.9, 0.75))
	Ship.draw_mark(self, "storm", Vector2(x, _chart_y(6.0)), 15.0, Color("ffe08a"))
	Ship.draw_mark(self, "storm", Vector2(x - 13.0, _chart_y(-40.0)), 14.0, Color("ffb05a"))
	Ship.draw_mark(self, "storm", Vector2(x + 13.0, _chart_y(-54.0)), 14.0, Color("ffb05a"))
	if show_beacon:
		_chart_goal("next" if next_seen else "wreck", goal.y)
	var right: float = CHART.end.x + 6.0
	var now_y: float = _chart_y(flight.height)
	# Where the ship will settle. It takes a moment to get there, so this shows what W and S are doing.
	var settle: float = flight.height_with(minf(flight.set_left + flight.set_right, flight.usable()))
	if absf(settle - flight.height) > 7.0:
		var to_y: float = _chart_y(settle)
		draw_dashed_line(Vector2(x, now_y), Vector2(x, to_y), INK, 6.0, 8.0)
		draw_dashed_line(Vector2(x, now_y), Vector2(x, to_y), Color("f2c230"), 3.0, 8.0)
		draw_line(Vector2(CHART.position.x, to_y), Vector2(CHART.end.x, to_y), INK, 7.0)
		draw_line(Vector2(CHART.position.x, to_y), Vector2(CHART.end.x, to_y), Color("f2c230"), 3.0)
		if at_wheel:
			var here_words: String = "You'll level off here"
			var hs: Vector2 = _text_size(here_words, 16)
			var hbox: Rect2 = _make_room(Rect2(Vector2(right + 52.0, to_y - hs.y * 0.5 - TOP), hs + Vector2(SIDE, TOP) * 2.0))
			_round_box(hbox, Color(INK, 0.72), 8)
			_text(here_words, hbox.position + Vector2(SIDE, TOP), 16, Color("f2c230"), hbox)
	# An outline of the ship shows how high your heat could take you. You need it level with the wreck.
	if show_beacon:
		var best: float = flight.reach(goal.x)
		var ghost_y: float = _chart_y(best)
		if absf(ghost_y - now_y) > 34.0:
			draw_dashed_line(Vector2(right + 24.0, now_y), Vector2(right + 24.0, ghost_y + (16.0 if ghost_y < now_y else -16.0)), Color(PAPER, 0.8), 2.5, 7.0)
		var p: Vector2 = Vector2(right + 24.0, ghost_y)
		draw_arc(p, 18.0, 0.0, TAU, 14, Color(INK, 0.8), 6.0)
		for k: int in 8:
			draw_arc(p, 18.0, TAU * float(k) / 8.0 + _t * 0.4, TAU * (float(k) + 0.55) / 8.0 + _t * 0.4, 4, PAPER, 2.5)
		Ship.draw_mark(self, "ship", p, 10.0, Color(PAPER, 0.7))
		if at_wheel:
			var enough: bool = best > goal.y
			var words: String = "Enough heat to reach the wreck" if enough else "Not enough heat to reach the wreck"
			if not enough and flight.how_many_broken() > 0 and flight.reach_if_fixed(goal.x) > goal.y:
				words = "Damage is wasting the heat you need"
			var s: Vector2 = _text_size(words, 16)
			var box: Rect2 = _make_room(Rect2(Vector2(p.x + 34.0, p.y - s.y * 0.5 - TOP), s + Vector2(SIDE, TOP) * 2.0))
			_round_box(box, Color(INK, 0.72), 8)
			_text(words, box.position + Vector2(SIDE, TOP), 16, PAPER, box)
	draw_colored_polygon(PackedVector2Array([
		Vector2(right - 4.0, now_y), Vector2(right + 8.0, now_y - 9.0), Vector2(right + 8.0, now_y + 9.0)]), Color("f2c230"))
	draw_circle(Vector2(right + 24.0, now_y), 18.0, INK)
	draw_circle(Vector2(right + 24.0, now_y), 15.5, Color("f2c230"))
	Ship.draw_mark(self, "ship", Vector2(right + 24.0, now_y), 10.5, INK)


func _chart_goal(mark: String, height: float) -> void:
	var p: Vector2 = Vector2(CHART.get_center().x, _chart_y(height))
	draw_circle(p, 16.0, INK)
	draw_circle(p, 13.5, PAPER)
	Ship.draw_mark(self, mark, p, 9.0, INK)


# --- Speed: the bar is how fast you're going, and the pointer is the speed you've set ---

## A small sign beside the height chart while you're well fed, with how long it has left. It blinks near the end.
func _draw_fed() -> void:
	if fed <= 0.0:
		return
	var words: String = "Well fed  %d:%02d" % [int(fed) / 60, int(fed) % 60]
	var s: Vector2 = _text_size(words, 17)
	var box: Rect2 = Rect2(144.0, 8.0, SIDE + 14.0 + APART + s.x + SIDE, TOP + s.y + TOP)
	boxes.append(box)
	var fading: bool = fed < 10.0 and fmod(_t, 0.8) < 0.3
	_round_box(box, Color(INK, 0.82), 12)
	draw_circle(box.position + Vector2(SIDE + 7.0, box.size.y * 0.5), 7.0, Color("e8842f") if not fading else Color("8a5a3a"))
	_text(words, box.position + Vector2(SIDE + 14.0 + APART, TOP), 17, PAPER if not fading else Color(PAPER, 0.5), box)


func _draw_speed() -> void:
	var words: String = "Stopped"
	if absf(flight.speed) > 0.25:
		words = "Going right" if flight.speed > 0.0 else "Going left"
		if absf(flight.set_speed) < 0.01:
			words = "Slowing to a stop"
		elif flight.propeller_power < 0.3:
			words = "Coasting"
	var s: Vector2 = _text_size(words, 18)
	var box: Rect2 = Rect2(size.x * 0.5 - 126.0, 8, 252, TOP + s.y + APART + 18.0 + TOP)
	boxes.append(box)
	_round_box(box, Color(INK, 0.82), 12)
	_text(words, Vector2(size.x * 0.5 - s.x * 0.5, box.position.y + TOP), 18, PAPER, box)
	var mid: Vector2 = Vector2(size.x * 0.5, box.end.y - TOP - 9.0)
	var half: float = 98.0
	_round_box(Rect2(mid - Vector2(half, 7), Vector2(half * 2.0, 14)), Color("4a4258"), 7)
	var end: float = half * clampf(flight.speed / (T.FULL_SPEED * (1.0 + T.WARM_SPEED) * (1.0 + T.CLEAR_AIR)), -1.0, 1.0)
	if absf(end) > 2.0:
		draw_rect(Rect2(mid + Vector2(minf(0.0, end), -7), Vector2(absf(end), 14)), Color("f2c230"))
		var way: float = signf(end)
		draw_colored_polygon(PackedVector2Array([
			mid + Vector2(end + way * 14.0, 0), mid + Vector2(end, -11), mid + Vector2(end, 11)]), Color("f2c230"))
	draw_line(mid + Vector2(0, -10), mid + Vector2(0, 10), PAPER, 3.0)
	var set_at: Vector2 = mid + Vector2(half * flight.set_speed, -8.0)
	draw_colored_polygon(PackedVector2Array([set_at, set_at + Vector2(-8, -12), set_at + Vector2(8, -12)]), PAPER)


# --- What's broken ---

func _draw_cards() -> void:
	var y: float = 8.0
	# Two is the most the storm can break at once. If there are ever more, the spanners still show where they are.
	for c: Array in cards.slice(0, 2):
		# What broke, and what it's doing. A spanner on the ship shows where it is.
		var rows: Array[String] = [c[0], c[1]]
		var sizes: Array[int] = [19, 16]
		var w: float = 0.0
		var h: float = TOP * 2.0 + APART
		for i: int in 2:
			w = maxf(w, _text_width(rows[i], sizes[i]))
			h += _text_size(rows[i], sizes[i]).y
		var box: Rect2 = Rect2(0, y, w + SIDE * 2.0 + 44.0, h)
		box.position.x = size.x - box.size.x - 8.0
		boxes.append(box)
		_round_box(box, Color("4a1f24", 0.93), 12)
		var mark: Vector2 = Vector2(box.position.x + 32.0, box.get_center().y)
		draw_circle(mark, 18.0, Color("f2c230"))
		Ship.draw_mark(self, "fix", mark, 11.0, INK)
		var ty: float = box.position.y + TOP
		for i: int in 2:
			_text(rows[i], Vector2(box.position.x + SIDE + 44.0, ty), sizes[i], Color("ffd98a") if i == 0 else PAPER, box)
			ty += _text_size(rows[i], sizes[i]).y + APART
		y = box.end.y + 8.0
	if cards.size() > 2:
		var more: String = "And %d more to fix" % (cards.size() - 2)
		var ms: Vector2 = _text_size(more, 16)
		var mbox: Rect2 = Rect2(size.x - ms.x - SIDE * 2.0 - 8.0, y, ms.x + SIDE * 2.0, ms.y + TOP * 2.0)
		boxes.append(mbox)
		_round_box(mbox, Color("4a1f24", 0.93), 12)
		_text(more, mbox.position + Vector2(SIDE, TOP), 16, PAPER, mbox)


# --- The beacon and warnings ---

## Where something is on the screen, or the closest point on the edge if it's off the screen. Leaves room for a label.
func _edge_point(at: Vector2, room: Vector2) -> Vector2:
	var mid: Vector2 = size * 0.5
	var limit: Vector2 = mid - room
	var off: Vector2 = at - mid
	var k: float = maxf(absf(off.x) / limit.x, absf(off.y) / limit.y)
	return at if k <= 1.0 else mid + off / k


func _arrow(tip: Vector2, way: Vector2, s: float, color: Color) -> void:
	var side: Vector2 = way.orthogonal()
	draw_colored_polygon(PackedVector2Array([tip + way * s, tip - way * s * 0.5 + side * s * 0.8, tip - way * s * 0.5 - side * s * 0.8]), color)


func _draw_beacon() -> void:
	if not show_beacon:
		return
	var words: String = "Wreck detected"
	var s: Vector2 = _text_size(words, 18)
	# An arrow, the words, then bars that fill up as you get closer. The next one shows its bigger tank too.
	var extra: float = 46.0 if next_seen else 0.0
	var box_size: Vector2 = Vector2(SIDE * 2.0 + 42.0 + s.x + APART + 52.0 + extra, maxf(s.y + TOP * 2.0, 64.0 if next_seen else 46.0))
	var on_screen: bool = Rect2(Vector2.ZERO, size).has_point(beacon_at)
	var want: Vector2 = _edge_point(beacon_at, box_size * 0.5 + Vector2(12, 84))
	if on_screen:
		want = beacon_at + Vector2(0, -150.0)
	var box: Rect2 = _make_room(Rect2(want - box_size * 0.5, box_size))
	var pulse: float = fmod(_t * lerpf(0.5, 1.6, beacon_strength), 1.0)
	_round_box(box.grow(2.0 + 8.0 * pulse), Color(PAPER, (1.0 - pulse) * 0.5), 18)
	_round_box(box, Color(INK, 0.92), 14)
	var middle: Vector2 = box.get_center()
	var way: Vector2 = (beacon_at - middle).normalized()
	_arrow(Vector2(box.position.x + SIDE + 15.0, middle.y), way, 17.0, Color("f2c230"))
	_text(words, Vector2(box.position.x + SIDE + 42.0, middle.y - s.y * 0.5), 18, PAPER, box)
	var bars: float = box.position.x + SIDE + 42.0 + s.x + APART
	for k: int in 4:
		var tall: float = 8.0 + 6.0 * float(k)
		var on: bool = beacon_strength > 0.04 + 0.24 * float(k)
		var bar: Rect2 = Rect2(bars + 13.0 * float(k), middle.y + 13.0 - tall, 9, tall)
		if on:
			draw_rect(bar, Color("f2c230"))
		else:
			draw_rect(bar, Color(PAPER, 0.45), false, 2.0)
	if next_seen:
		Ship.draw_tank(self, Vector2(box.end.x - SIDE - 17.0, middle.y + 27.0), Vector2(38, 52), 0.6, _t)


func _draw_warning(w: Dictionary) -> void:
	var words: String = "Rough patch"
	var s: Vector2 = _text_size(words, 18)
	var box_size: Vector2 = Vector2(SIDE * 2.0 + 88.0 + s.x, 50.0)
	var at: Vector2 = w["at"]
	var box: Rect2 = _make_room(Rect2(_edge_point(at, box_size * 0.5 + Vector2(12, 90)) - box_size * 0.5, box_size))
	var soon: bool = float(w["seconds"]) < 5.0
	var blink: float = 0.5 + 0.5 * sin(_t * (14.0 if soon else 6.0))
	_round_box(box.grow(4.0), Color("cfc6ff", 0.4 + 0.6 * blink), 16)
	_round_box(box, Color("1b1730"), 13)
	var middle: Vector2 = box.get_center()
	_arrow(Vector2(box.position.x + SIDE + 15.0, middle.y), (at - middle).normalized(), 17.0, PAPER)
	# The same spinning shape as the patch itself.
	var swirl: Vector2 = Vector2(box.position.x + SIDE + 58.0, middle.y)
	for arm: int in 3:
		var pts: PackedVector2Array = PackedVector2Array()
		for k: int in 10:
			var q: float = float(k) / 9.0
			pts.append(swirl + Vector2.from_angle(TAU * float(arm) / 3.0 + _t * 3.0 + q * 3.2) * 18.0 * q)
		draw_polyline(pts, Color("cfc6ff"), 3.5)
	_text(words, Vector2(box.position.x + SIDE + 88.0, middle.y - s.y * 0.5), 18, PAPER, box)


## Once there's somewhere new to go, this shows both choices. Whichever way you fly fills up.
func _draw_choice() -> void:
	if not next_seen or not at_wheel or _end_title != "":
		return
	var rows: Array[Array] = [["Head for the new wreck", going, "next"], ["Dive for more heat", diving, "storm"]]
	var x: float = size.x * 0.5 - 8.0
	var top: float = size.y - 250.0
	for i: int in 2:
		var s: Vector2 = _text_size(rows[i][0], 20)
		var box_size: Vector2 = Vector2(s.x + SIDE * 2.0 + 40.0, TOP + s.y + APART + 10.0 + TOP)
		var left: float = x - box_size.x if i == 0 else x + 16.0
		var box: Rect2 = Rect2(left, top, box_size.x, box_size.y)
		boxes.append(box)
		_round_box(box, Color(INK, 0.92), 13)
		Ship.draw_mark(self, rows[i][2], Vector2(box.position.x + SIDE + 13.0, box.position.y + TOP + s.y * 0.5), 12.0, Color("f2c230"))
		_text(rows[i][0], Vector2(box.position.x + SIDE + 40.0, box.position.y + TOP), 20, PAPER, box)
		var bar: Rect2 = Rect2(box.position.x + SIDE, box.end.y - TOP - 10.0, box.size.x - SIDE * 2.0, 10)
		_round_box(bar, Color("4a4258"), 5)
		var full: float = rows[i][1]
		if full > 0.02:
			_round_box(Rect2(bar.position, Vector2(bar.size.x * full, 10)), Color("f2c230"), 5)


func _draw_end() -> void:
	var fade: float = minf(1.0, _end_age * 1.6)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.1, 0.35 * fade))
	var title: Vector2 = _text_size(_end_title, 32)
	var line_size: Vector2 = _text_size("A", 20)
	var w: float = title.x
	for line: String in _end_lines:
		w = maxf(w, _text_width(line, 20))
	# Your tank beside the bigger one on the next wreck.
	var pictures: float = 130.0
	var h: float = 60.0 + title.y + 18.0 + pictures + 22.0 + float(_end_lines.size()) * (line_size.y + APART) + 14.0 + 32.0 + 28.0
	var box: Rect2 = Rect2((size - Vector2(w + 80.0, h)) * 0.5, Vector2(w + 80.0, h))
	_round_box(box, Color(INK, 0.95 * fade), 18)
	var x: float = size.x * 0.5
	var y: float = box.position.y + 60.0
	pause_rect = _draw_pause(Vector2(box.end.x - 8.0, box.position.y + 8.0), box)
	_text(_end_title, Vector2(x - title.x * 0.5, y), 32, Color("ffd98a", fade), box)
	y += title.y + 18.0 + pictures
	var mine: Vector2 = T.TANKS[flight.tank_kind]["size"]
	var theirs: Vector2 = T.TANKS[1]["size"]
	Ship.draw_tank(self, Vector2(x - 100.0, y), mine * 0.8, clampf(flight.tank / flight.tank_holds(), 0.0, 1.0), _t, fade)
	_arrow(Vector2(x - 8.0, y - 50.0), Vector2.RIGHT, 20.0, Color("f2c230", fade))
	Ship.draw_tank(self, Vector2(x + 100.0, y), theirs * 0.85, 0.6, _t, fade)
	y += 22.0
	for line: String in _end_lines:
		_text(line, Vector2(x - _text_width(line, 20) * 0.5, y), 20, Color(PAPER, fade), box)
		y += line_size.y + APART
	var words: String = "Start again"
	var total: float = _icon_width("restart") + 10.0 + _text_width(words, 20)
	var at: Vector2 = Vector2(x - total * 0.5, y + 14.0 + 16.0)
	_draw_icon("restart", at)
	_text(words, at + Vector2(_icon_width("restart") + 10.0, -line_size.y * 0.5), 20, PAPER, box)


func _text_width(text: String, font_size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _icon_width(action: String) -> float:
	if action == "":
		return 0.0
	var label: String = LABELS[action][device]
	if label == "Stick":
		return 42.0
	if label.length() == 1 or label in ["Cross", "Square", "Triangle", "Circle"]:
		return 30.0
	return _text_width(label, 16) + 16.0


func _draw_icon(action: String, p: Vector2) -> void:
	# p is the middle of the left edge.
	if action == "":
		return
	var label: String = LABELS[action][device]
	var w: float = _icon_width(action)
	var mid: Vector2 = p + Vector2(w * 0.5, 0)
	if label == "Stick":
		draw_circle(mid, 11.0, PAPER)
		draw_circle(mid, 8.5, INK)
		draw_circle(mid, 5.5, PAPER)
		for way: Vector2 in STICK_WAYS[action]:
			draw_colored_polygon(PackedVector2Array([mid + way * 21.0, mid + way * 14.0 + way.orthogonal() * 6.0, mid + way * 14.0 - way.orthogonal() * 6.0]), Color("f2c230"))
	elif device != Device.KEYS and w == 30.0:
		draw_circle(mid, 15.0, PAPER)
		draw_circle(mid, 13.0, INK)
		match label:
			"Cross":
				draw_line(mid - Vector2(6, 6), mid + Vector2(6, 6), PAPER, 2.5)
				draw_line(mid - Vector2(6, -6), mid + Vector2(6, -6), PAPER, 2.5)
			"Circle":
				draw_arc(mid, 7.0, 0.0, TAU, 20, PAPER, 2.5)
			"Square":
				draw_rect(Rect2(mid - Vector2(6, 6), Vector2(12, 12)), PAPER, false, 2.5)
			"Triangle":
				draw_polyline(PackedVector2Array([mid + Vector2(0, -8), mid + Vector2(7, 5), mid + Vector2(-7, 5), mid + Vector2(0, -8)]), PAPER, 2.5)
			_:
				_centered(label, mid, 18, PAPER)
	else:
		_round_box(Rect2(p.x, p.y - 15, w, 30), PAPER, 7)
		draw_line(Vector2(p.x + 5, p.y + 13), Vector2(p.x + w - 5, p.y + 13), Color("b7a68c"), 3.0)
		_centered(label, mid + Vector2(0, -1), 16, INK)


func _centered(text: String, mid: Vector2, font_size: int, color: Color) -> void:
	var w: float = _text_width(text, font_size)
	var y: float = (_font.get_ascent(font_size) - _font.get_descent(font_size)) * 0.5
	draw_string(_font, mid + Vector2(-w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## One prompt above what's highlighted: the use key and what it does, such as "E  Close valve". Above it, for a crate,
## what's inside, such as "Crate of apples (6)". Underneath, smaller, what holding it does instead. A bar fills while
## you hold, or shows how far open a valve is while you turn it. A thin line runs down to the thing, and the prompt
## never covers you.
func _draw_grab() -> void:
	var item: Dictionary = grab_items[0]
	var name_size: int = 18
	var hold_size: int = 14
	var title_size: int = 15
	var name: String = item["name"]
	var hold: String = item.get("hold", "")
	var title: String = item.get("title", "")
	var fill: float = item.get("fill", -1.0)
	var iw: float = _icon_width(item["action"])
	var name_h: float = _text_size(name, name_size).y
	var hold_h: float = _text_size(hold, hold_size).y if hold != "" else 0.0
	var title_h: float = _text_size(title, title_size).y if title != "" else 0.0
	var top_h: float = maxf(30.0, name_h)
	var w: float = SIDE * 2.0 + maxf(maxf(iw + APART + _text_width(name, name_size), _text_width(hold, hold_size) if hold != "" else 0.0),
		_text_width(title, title_size) if title != "" else 0.0)
	var h: float = TOP * 2.0 + top_h + (APART + hold_h if hold != "" else 0.0) + (title_h + APART if title != "" else 0.0)
	var want: Rect2 = Rect2(grab_at.x - w * 0.5, grab_at.y - h, w, h)
	if want.grow(6.0).intersects(grab_avoid):
		want.position.y = grab_avoid.position.y - h - 8.0
	var box: Rect2 = _make_room(want)
	grab_box = box
	var p: Vector2 = item["point"]
	if p.y - box.end.y > 10.0:
		draw_line(Vector2(box.get_center().x, box.end.y), p + Vector2(0, -4), Color(INK, 0.6), 5.0)
		draw_line(Vector2(box.get_center().x, box.end.y), p + Vector2(0, -4), Color("4fe0c8"), 2.0)
		draw_circle(p + Vector2(0, -4), 4.0, Color("4fe0c8"))
	_round_box(box.grow(2.0), Color("4fe0c8"), 14)
	_round_box(box, Color(INK, 0.95), 12)
	var y: float = box.position.y + TOP
	if title != "":
		_text(title, Vector2(box.position.x + SIDE, y), title_size, Color("ffd98a"), box)
		y += title_h + APART
	var mid: float = y + top_h * 0.5
	_draw_icon(item["action"], Vector2(box.position.x + SIDE, mid))
	_text(name, Vector2(box.position.x + SIDE + iw + APART, mid - name_h * 0.5), name_size, PAPER, box)
	if hold != "":
		_text(hold, Vector2(box.position.x + SIDE, y + top_h + APART), hold_size, Color("bfb3a3"), box)
	if fill >= 0.0:
		var bar: Rect2 = Rect2(box.position.x + SIDE, box.end.y - 7.0, box.size.x - SIDE * 2.0, 4.0)
		_round_box(bar, Color("3b3346"), 2)
		_round_box(Rect2(bar.position, Vector2(bar.size.x * clampf(fill, 0.0, 1.0), bar.size.y)), Color("4fe0c8"), 2)


## While Alt is held: the name of everything usable nearby, in a small tag above each one.
func _draw_labels() -> void:
	var size_px: int = 15
	for l: Dictionary in labels:
		var words: String = l["name"]
		var ts: Vector2 = _text_size(words, size_px)
		var p: Vector2 = l["point"]
		var want: Rect2 = Rect2(p.x - ts.x * 0.5 - SIDE, p.y - 8.0 - ts.y - TOP * 2.0, ts.x + SIDE * 2.0, ts.y + TOP * 2.0)
		if not Rect2(Vector2.ZERO, size).intersects(want):
			continue
		var box: Rect2 = _make_room(want)
		if p.y - box.end.y > 6.0:
			draw_line(Vector2(box.get_center().x, box.end.y), p, Color(PAPER, 0.5), 1.5)
		_round_box(box, Color(INK, 0.8), 9)
		_text(words, box.position + Vector2(SIDE, TOP), size_px, Color("ffd98a"), box)


const POP_TIME := 2.2


## "+3 scrap" and the like: they rise from the crate and fade.
func _draw_pops() -> void:
	if not to_screen.is_valid():
		return
	var size_px: int = 18
	for pop_item: Dictionary in pops:
		var age: float = pop_item["age"]
		var fade: float = clampf((POP_TIME - age) / 0.6, 0.0, 1.0)
		var base: Vector2 = to_screen.call(pop_item["at"]) + Vector2(0, -24.0 - 34.0 * (1.0 - exp(-age * 2.0)))
		var words: Array = pop_item["words"]
		var line_h: float = _text_size("A", size_px).y
		var w: float = 0.0
		for line: String in words:
			w = maxf(w, _text_width(line, size_px))
		var h: float = TOP * 2.0 + line_h * float(words.size()) + APART * float(words.size() - 1)
		var box: Rect2 = _make_room(Rect2(base.x - w * 0.5 - SIDE, base.y - h, w + SIDE * 2.0, h))
		_round_box(box, Color("2e6b4f", 0.9 * fade), 12)
		var y: float = box.position.y + TOP
		for line: String in words:
			_text(line, Vector2(box.get_center().x - _text_width(line, size_px) * 0.5, y), size_px, Color(Color("e9ffd9"), fade), box)
			y += line_h + APART


func _draw_message() -> void:
	if _message_left <= 0.0:
		return
	var fade: float = minf(1.0, _message_left * 3.0)
	var pop: float = 1.0 - exp(-_message_age * 12.0)
	var rows: Array[String] = _lines(_message, 22, size.x - 420.0)
	var w: float = 0.0
	for row: String in rows:
		w = maxf(w, _text_width(row, 22))
	var line_h: float = _text_size("A", 22).y
	var h: float = line_h * float(rows.size()) + APART * float(rows.size() - 1) + TOP * 2.0
	var box: Rect2 = Rect2(size.x * 0.5 - w * 0.5 - SIDE - 4.0, size.y - 70.0 - h, w + SIDE * 2.0 + 8.0, h)
	boxes.append(box)
	_round_box(box, Color(INK, 0.88 * fade * pop), 14)
	var y: float = box.position.y + TOP
	for row: String in rows:
		_text(row, Vector2(size.x * 0.5 - _text_width(row, 22) * 0.5, y), 22, Color(PAPER, fade * pop), box)
		y += line_h + APART


## What the controls do for whatever you're holding, in one line at the bottom. It's only there while you're
## holding something or building.
func _draw_bar() -> void:
	if prompts.is_empty():
		return
	var gap: float = 24.0
	var total: float = SIDE * 2.0 - gap
	for p: Prompt in prompts:
		total += gap + (_icon_width(p.action) + APART if p.action != "" else 0.0) + _text_width(p.text, 17)
	var text_h: float = _text_size("A", 17).y
	var box: Rect2 = Rect2(size.x * 0.5 - total * 0.5, size.y - 58.0, total, maxf(50.0, text_h + TOP * 2.0))
	box.position.x = clampf(box.position.x, 8.0, maxf(8.0, size.x - total - 8.0))
	boxes.append(box)
	_round_box(box, Color(INK, 0.88), 12)
	var y: float = box.get_center().y
	var x: float = box.position.x + SIDE
	for p: Prompt in prompts:
		var start: float = x
		if p.action != "":
			_draw_icon(p.action, Vector2(x, y))
			x += _icon_width(p.action) + APART
		_text(p.text, Vector2(x, y - text_h * 0.5), 17, PAPER if p.action != "" else Color("d9cbb8"), box)
		x += _text_width(p.text, 17)
		if p.progress >= 0.0:
			_round_box(Rect2(start, box.end.y - 8.0, (x - start) * clampf(p.progress, 0.0, 1.0), 5), Color("f2c230"), 2)
		x += gap


## Shows what's in the stores for a moment. The build list and the workshop show them too.
func show_stores(s: Stores, seconds: float = 3.0) -> void:
	stores = s
	_stores_left = seconds


## A row of pictures with how many there are. Only what's in the stores is shown. Returns its box.
func draw_stores(s: Stores, at: Vector2, title: String = "In the stores") -> Rect2:
	var kinds: Array[String] = []
	for k: String in Stores.KINDS:
		if s.count[k] > 0:
			kinds.append(k)
	var ts: Vector2 = _text_size(title, 16)
	var each: float = 74.0
	var w: float = maxf(ts.x, each * float(maxi(1, kinds.size())) - APART) + SIDE * 2.0
	var h: float = TOP + ts.y + APART + 30.0 + TOP
	var box: Rect2 = _make_room(Rect2(at, Vector2(w, h)))
	_round_box(box, Color(INK, 0.86), 12)
	_text(title, box.position + Vector2(SIDE, TOP), 16, Color("ffd98a"), box)
	var y: float = box.position.y + TOP + ts.y + APART + 15.0
	if kinds.is_empty():
		_text("Nothing", Vector2(box.position.x + SIDE, y - ts.y * 0.5), 16, PAPER, box)
	for i: int in kinds.size():
		var x: float = box.position.x + SIDE + each * float(i)
		Crate.draw_thing(self, kinds[i], Vector2(x + 16.0, y), 0.8)
		var n: String = "%d" % s.count[kinds[i]]
		_text(n, Vector2(x + 36.0, y - _text_size(n, 18).y * 0.5), 18, PAPER, box)
	return box




# --- The menu in the middle of the screen ---

const ROW_H := 46.0
const PICTURE := 38.0

## What each kind of thing in the stores is called, for the stores screen.
const STORE_NAMES: Dictionary[String, String] = {
	"scrap": "Scrap", "pipe": "Pipe", "part": "New parts", "boiler": "Boiler", "plans": "Store room plans"}


## The inventory screen, in the middle of the screen: three columns for what you're carrying, the stores and the hold.
## Up and down move through the things in the stores you can use, and each of those has a Use button. Plain boxes and
## text for now, so it's easy to restyle later.
func _draw_inventory() -> void:
	var rows: Array[Dictionary] = panel.rows
	var title_size: int = 20
	var head_size: int = 17
	var name_size: int = 18
	var line_size: int = 17
	var button_size: int = 15
	var gap: float = 40.0
	var heads: Array[String] = ["In your hands", "In the stores", "In the hold"]
	var hands_text: String = panel.info.get("hands", "Nothing")
	var hold: Array = panel.info.get("hold", [])
	var hold_lines: Array[String] = []
	for line: String in hold:
		hold_lines.append(line)
	if hold_lines.is_empty():
		hold_lines.append("Nothing")
	var ts: Vector2 = _text_size(panel.title, title_size)
	var head_h: float = _text_size("A", head_size).y
	var line_h: float = _text_size("A", line_size).y
	var name_h: float = _text_size("A", name_size).y
	var hands_w: float = maxf(_text_width(heads[0], head_size), _text_width(hands_text, line_size))
	var name_w: float = 0.0
	var count_w: float = 0.0
	for r: Dictionary in rows:
		name_w = maxf(name_w, _text_width(r["name"], name_size))
		if r.has("count"):
			count_w = maxf(count_w, _text_width("%d" % int(r["count"]), name_size))
	var button_w: float = 0.0
	for r: Dictionary in panel.rows:
		button_w = maxf(button_w, _text_width(r.get("button", ""), button_size) + SIDE * 2.0)
	var row_w: float = PICTURE + APART + name_w + (APART + count_w if count_w > 0.0 else 0.0) + 24.0 + button_w
	var stores_w: float = maxf(_text_width(heads[1], head_size), row_w)
	var hold_w: float = _text_width(heads[2], head_size)
	for line: String in hold_lines:
		hold_w = maxf(hold_w, _text_width(line, line_size))
	var footer: Array[Array] = [["choose", "Choose"], ["jump", "Use"], ["inventory", "Close"]]
	var columns_w: float = hands_w + gap + stores_w + gap + hold_w
	var w: float = maxf(maxf(columns_w, ts.x + APART + _pause_size().x), _hints_width(footer)) + SIDE * 2.0
	var hold_h: float = float(hold_lines.size()) * (line_h + APART) - APART
	var body_h: float = maxf(maxf(line_h, ROW_H * float(rows.size())), hold_h)
	var top_h: float = maxf(ts.y, 44.0)
	var message: Array[String] = []
	if _message_left > 0.0:
		message = _lines(_message, 16, w - SIDE * 2.0)
	var msg_h: float = float(message.size()) * (_text_size("A", 16).y + APART)
	var h: float = TOP + top_h + APART + head_h + APART + body_h + APART + msg_h + 34.0 + TOP
	var screen: Vector2 = get_viewport_rect().size
	var box: Rect2 = Rect2(((screen - Vector2(w, h)) * 0.5).round(), Vector2(w, h))
	boxes.append(box)
	panel.panel_rect = box
	if panel.paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.1, 0.4))
	_round_box(box.grow(3.0), Color("c08a55"), 17)
	_round_box(box, Color(INK, 0.95), 14)
	_text(panel.title, Vector2(box.position.x + SIDE, box.position.y + TOP + (top_h - ts.y) * 0.5), title_size, Color("ffd98a"), box)
	panel.pause_rect = _draw_pause(Vector2(box.end.x - 8.0, box.position.y + 8.0), box)
	var hx: float = box.position.x + SIDE
	var sx: float = hx + hands_w + gap
	var ox: float = sx + stores_w + gap
	var y: float = box.position.y + TOP + top_h + APART
	for i: int in 3:
		_text(heads[i], Vector2([hx, sx, ox][i], y), head_size, Color("cfc3b4"), box)
	y += head_h + APART
	# What you're carrying.
	_text(hands_text, Vector2(hx, y), line_size, PAPER, box)
	# The stores: a row each. The ones you can use can be chosen, and have a Use button.
	panel.row_rects.clear()
	var ry: float = y - 4.0
	for i: int in rows.size():
		var r: Dictionary = rows[i]
		var row: Rect2 = Rect2(sx - 8.0, ry, stores_w + 16.0, ROW_H - 4.0)
		panel.row_rects.append(row)
		var skip: bool = r.get("skip", false)
		if i == panel.pick and not skip:
			_round_box(row, Color("5b4a3a"), 10)
			draw_rect(row.grow(1.0), Color("f2c230"), false, 3.0)
		var mid: float = row.get_center().y
		if r.get("picture", "") != "":
			Crate.draw_thing(self, r["picture"], Vector2(sx + PICTURE * 0.5, mid), 0.85)
		elif r["key"] == "close":
			_arrow(Vector2(sx + PICTURE * 0.5 + 6.0, mid), Vector2.LEFT, 12.0, Color(PAPER, 0.7))
		var nx: float = sx + PICTURE + APART
		_text(r["name"], Vector2(nx, mid - name_h * 0.5), name_size, PAPER, box)
		if r.has("count"):
			_text("%d" % int(r["count"]), Vector2(nx + name_w + APART, mid - name_h * 0.5), name_size, Color("ffd98a"), box)
		if r.get("button", "") != "":
			var bh: float = _text_size("A", button_size).y + TOP * 2.0
			var b: Rect2 = Rect2(sx + stores_w - button_w, mid - bh * 0.5, button_w, bh)
			_round_box(b, Color("f2c230") if i == panel.pick else Color("3b3346"), 8)
			_text(r["button"], b.position + Vector2(SIDE, TOP), button_size, INK if i == panel.pick else PAPER, b)
		ry += ROW_H
	# The hold: a line for each crate down there, with what's in it.
	var oy: float = y
	for line: String in hold_lines:
		_text(line, Vector2(ox, oy), line_size, PAPER, box)
		oy += line_h + APART
	# Messages show inside it, under the columns.
	var my: float = y + body_h + APART
	for line: String in message:
		_text(line, Vector2(hx, my), 16, Color("ffd98a"), box)
		my += _text_size("A", 16).y + APART
	_draw_hints(footer, Vector2(box.position.x + SIDE, box.end.y - TOP - 17.0), box)
	if panel.paused:
		var words: String = "Paused"
		var ps: Vector2 = _text_size(words, 22)
		var pb: Rect2 = Rect2(box.get_center().x - ps.x * 0.5 - SIDE, box.position.y - ps.y - TOP * 2.0 - 12.0, ps.x + SIDE * 2.0, ps.y + TOP * 2.0)
		_round_box(pb, Color("f2c230"), 10)
		_text(words, pb.position + Vector2(SIDE, TOP), 22, INK, pb)


## The forge, the build list, a crate or the stores: rows to choose from, then anything else it shows. The game
## keeps running behind it, so it's see-through at the edges.
func _draw_panel() -> void:
	if panel.kind == "inventory":
		_draw_inventory()
		return
	var rows: Array[Dictionary] = panel.rows
	var title_size: int = 20
	var name_size: int = 18
	var small: int = 16
	var ts: Vector2 = _text_size(panel.title, title_size)
	var line_h: float = _text_size("A", name_size).y
	# How wide each part of a row is.
	var name_w: float = 0.0
	var needs_w: float = 0.0
	var note_w: float = 0.0
	for r: Dictionary in rows:
		name_w = maxf(name_w, _text_width(r["name"], name_size))
		needs_w = maxf(needs_w, _needs_width(r))
		if r.get("note", "") != "":
			note_w = maxf(note_w, _text_width(r["note"], small))
	var row_w: float = PICTURE + APART + name_w + (24.0 + needs_w if needs_w > 0.0 else 0.0) + (24.0 + note_w if note_w > 0.0 else 0.0)
	var pause_w: float = _pause_size().x
	var extra: Vector2 = _panel_extra_size()
	var footer: Array[Array] = [["choose", "Choose"], ["jump", "OK"], ["grab", "Close"]]
	var footer_w: float = _hints_width(footer)
	var message: Array[String] = []
	var w: float = maxf(maxf(row_w, ts.x + APART + pause_w), maxf(extra.x, footer_w)) + SIDE * 2.0
	if _message_left > 0.0:
		message = _lines(_message, small, w - SIDE * 2.0)
	var msg_h: float = 0.0
	if not message.is_empty():
		msg_h = float(message.size()) * _text_size("A", small).y + float(message.size() - 1) * APART + APART
	var h: float = TOP + maxf(ts.y, 44.0) + APART + ROW_H * float(rows.size()) + (APART + extra.y if extra.y > 0.0 else 0.0) + msg_h + APART + 34.0 + TOP
	var box: Rect2 = _panel_place(Vector2(w, h))
	boxes.append(box)
	panel.panel_rect = box
	if panel.paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.1, 0.4))
	_round_box(box.grow(3.0), Color("c08a55"), 17)
	_round_box(box, Color(INK, 0.95), 14)
	var head_h: float = maxf(ts.y, 44.0)
	_text(panel.title, Vector2(box.position.x + SIDE, box.position.y + TOP + (head_h - ts.y) * 0.5), title_size, Color("ffd98a"), box)
	panel.pause_rect = _draw_pause(Vector2(box.end.x - 8.0, box.position.y + 8.0), box)
	var ry: float = box.position.y + TOP + head_h + APART
	# The stores show what's in them first, with Close underneath.
	var extra_first: bool = panel.kind == "stores" and extra.y > 0.0
	if extra_first:
		_draw_panel_extra(Vector2(box.position.x + SIDE, ry), box)
		ry += extra.y + APART
	panel.row_rects.clear()
	for i: int in rows.size():
		var r: Dictionary = rows[i]
		var row: Rect2 = Rect2(box.position.x + 6.0, ry, box.size.x - 12.0, ROW_H - 4.0)
		panel.row_rects.append(row)
		var ready: bool = r.get("ready", true)
		if i == panel.pick:
			_round_box(row, Color("5b4a3a"), 10)
			draw_rect(row.grow(1.0), Color("f2c230"), false, 3.0)
		var mid: float = row.get_center().y
		var px: float = box.position.x + SIDE
		if r.get("picture", "") != "":
			Crate.draw_thing(self, r["picture"], Vector2(px + PICTURE * 0.5, mid), 0.85)
		elif r["key"] == "close":
			_arrow(Vector2(px + PICTURE * 0.5 + 6.0, mid), Vector2.LEFT, 12.0, Color(PAPER, 0.7))
		var fade: float = 1.0 if ready else 0.5
		var nx: float = px + PICTURE + APART
		_text(r["name"], Vector2(nx, mid - line_h * 0.5), name_size, Color(PAPER, fade), box)
		var cx: float = nx + name_w + 24.0
		if needs_w > 0.0:
			_draw_needs(r, Vector2(cx, mid), fade, box)
			cx += needs_w + 24.0
		if r.get("note", "") != "":
			var ns: Vector2 = _text_size(r["note"], small)
			_text(r["note"], Vector2(cx, mid - ns.y * 0.5), small, Color("ff9c8a") if not ready else Color("cfc3b4"), box)
		ry += ROW_H
	if extra.y > 0.0 and not extra_first:
		ry += APART - 4.0
		_draw_panel_extra(Vector2(box.position.x + SIDE, ry), box)
		ry += extra.y
	if not message.is_empty():
		ry += APART
		for line: String in message:
			_text(line, Vector2(box.position.x + SIDE, ry), small, Color("ffd98a"), box)
			ry += _text_size("A", small).y + APART
		ry -= APART
	_draw_hints(footer, Vector2(box.position.x + SIDE, box.end.y - TOP - 17.0), box)
	if panel.paused:
		var words: String = "Paused"
		var ps: Vector2 = _text_size(words, 22)
		var pb: Rect2 = Rect2(box.get_center().x - ps.x * 0.5 - SIDE, box.position.y - ps.y - TOP * 2.0 - 12.0, ps.x + SIDE * 2.0, ps.y + TOP * 2.0)
		boxes.append(grab_avoid)
		pb = _make_room(pb)
		boxes.erase(grab_avoid)
		_round_box(pb, Color("f2c230"), 10)
		_text(words, pb.position + Vector2(SIDE, TOP), 22, INK, pb)


## Where a panel goes: beside the machine it's for, level with it, on the side away from you. If you're standing on
## that side, it goes past you. It never covers you or anything else on the screen, and it stays on the screen.
func _panel_place(s: Vector2) -> Rect2:
	var near: Rect2 = panel_near if panel_near.size != Vector2.ZERO else grab_avoid
	var lowest: Vector2 = Vector2(CHART.end.x + 20.0, 60.0)
	var highest: Vector2 = size - s - Vector2(8, 8)
	var keep_off: Array[Rect2] = [grab_avoid.grow(10.0)]
	for b: Rect2 in boxes:
		keep_off.append(b.grow(6.0))
	var both: Rect2 = near.merge(grab_avoid)
	var first: float = -1.0 if near.get_center().x < grab_avoid.get_center().x else 1.0
	var tries: Array[Rect2] = []
	for way: float in [first, -first]:
		var x: float = both.end.x + 24.0 if way > 0.0 else both.position.x - 24.0 - s.x
		for k: int in 61:
			var dy: float = 16.0 * float((k + 1) / 2) * (-1.0 if k % 2 == 1 else 1.0)
			tries.append(Rect2(Vector2(x, near.get_center().y - s.y * 0.5 + dy), s))
	for strict: bool in [true, false]:
		for r: Rect2 in tries:
			var c: Rect2 = Rect2(r.position.clamp(lowest, highest), s)
			if strict and (absf(c.position.x - r.position.x) > 4.0 or c.position.y > near.end.y or c.end.y < near.position.y):
				continue
			var hit: bool = false
			for k: Rect2 in keep_off:
				if c.intersects(k):
					hit = true
					break
			if not hit:
				return c
	return Rect2(tries[0].position.clamp(lowest, highest), s)


## How wide the pictures of what a row needs are: a picture and a number for each, then dots for heat.
func _needs_width(r: Dictionary) -> float:
	var needs: Dictionary = r.get("needs", {})
	var w: float = 0.0
	for k: String in needs:
		w += 32.0 + _text_width("%d" % int(needs[k]), 18) + APART
	var heat: int = r.get("heat", 0)
	if heat > 0:
		w += 14.0 * float(heat)
	elif w > 0.0:
		w -= APART
	return w


func _draw_needs(r: Dictionary, left_mid: Vector2, fade: float, box: Rect2) -> void:
	var x: float = left_mid.x
	var needs: Dictionary = r.get("needs", {})
	for k: String in needs:
		Crate.draw_thing(self, k, Vector2(x + 14.0, left_mid.y), 0.7)
		var n: String = "%d" % int(needs[k])
		var ns: Vector2 = _text_size(n, 18)
		_text(n, Vector2(x + 32.0, left_mid.y - ns.y * 0.5), 18, Color(PAPER, fade), box)
		x += 32.0 + ns.x + APART
	for k: int in r.get("heat", 0):
		draw_circle(Vector2(x + 6.0 + 14.0 * float(k), left_mid.y), 5.0, Color("ffb347", fade))


## The forge shows what it's making, and the build list and forge show the stores. The stores screen shows
## everything in the stores, bigger.
func _panel_extra_size() -> Vector2:
	match panel.kind:
		"forge":
			if flight.queue.is_empty():
				return Vector2(_stores_strip_width(), 48.0)
			var status: String = _forge_status()
			return Vector2(maxf(_text_width(status, 17) + 44.0 * 4.0 + APART, _stores_strip_width()), 44.0 + APART + 48.0)
		"build":
			return Vector2(_stores_strip_width(), 48.0)
		"stores":
			var kinds: Array[String] = _stores_kinds()
			var w: float = _text_width(_stores_words(), 17)
			for k: String in kinds:
				w = maxf(w, 56.0 + _text_width(STORE_NAMES[k], 20) + APART + _text_width("%d" % flight.stores.count[k], 20))
			return Vector2(maxf(w, 360.0), maxf(1.0, float(kinds.size())) * 46.0 + APART + _text_size("A", 17).y)
	return Vector2.ZERO


func _draw_panel_extra(at: Vector2, box: Rect2) -> void:
	match panel.kind:
		"forge":
			# With nothing being made, there's just what's in the stores.
			if flight.queue.is_empty():
				_draw_stores_strip(at, box)
				return
			# What's still to make. The first one fills up as it's made.
			var mid: float = at.y + 22.0
			for i: int in flight.queue.size():
				var c: Vector2 = Vector2(at.x + 20.0 + 44.0 * float(i), mid)
				draw_circle(c, 19.0, Color("2b2533"))
				if i == 0:
					draw_arc(c, 15.0, -PI * 0.5, -PI * 0.5 + TAU * flight.made / flight.cost_of(flight.queue[0]), 24, Color("ffb347"), 5.0)
				Art.draw_item(self, flight.queue[i], c, 0.62)
			var status: String = _forge_status()
			var sx: float = at.x + 44.0 * float(maxi(1, flight.queue.size())) + APART
			_text(status, Vector2(sx, mid - _text_size(status, 17).y * 0.5), 17, Color("cfc3b4"), box)
			_draw_stores_strip(Vector2(at.x, at.y + 44.0 + APART), box)
		"build":
			_draw_stores_strip(at, box)
		"stores":
			var kinds: Array[String] = _stores_kinds()
			var y: float = at.y
			if kinds.is_empty():
				_text("Nothing yet", Vector2(at.x, y + 23.0 - _text_size("A", 20).y * 0.5), 20, PAPER, box)
				y += 46.0
			for k: String in kinds:
				var mid: float = y + 23.0
				Crate.draw_thing(self, k, Vector2(at.x + 22.0, mid), 0.9)
				var name: String = STORE_NAMES[k]
				_text(name, Vector2(at.x + 56.0, mid - _text_size(name, 20).y * 0.5), 20, PAPER, box)
				var n: String = "%d" % flight.stores.count[k]
				_text(n, Vector2(at.x + 56.0 + _text_width(name, 20) + APART, mid - _text_size(n, 20).y * 0.5), 20, Color("ffd98a"), box)
				y += 46.0
			_text(_stores_words(), Vector2(at.x, y + APART), 17, Color("cfc3b4"), box)


func _stores_kinds() -> Array[String]:
	var kinds: Array[String] = []
	for k: String in Stores.KINDS:
		if flight.stores.count[k] > 0:
			kinds.append(k)
	return kinds


func _stores_words() -> String:
	return "It all counts at the middle of the ship, so it never tips it."


func _forge_status() -> String:
	if not flight.open_workshop:
		return "Waiting: the forge's valve is shut"
	if flight.tank < 0.3:
		return "Waiting for heat in the tank"
	return "Working"


## A row of what's in the stores: a picture and how many of each.
func _stores_strip_width() -> float:
	var w: float = _text_width("In the stores", 17) + APART
	for k: String in _stores_kinds():
		w += 32.0 + _text_width("%d" % flight.stores.count[k], 18) + APART + 6.0
	return w


func _draw_stores_strip(at: Vector2, box: Rect2) -> void:
	var mid: float = at.y + 24.0
	var words: String = "In the stores"
	_text(words, Vector2(at.x, mid - _text_size(words, 17).y * 0.5), 17, Color("cfc3b4"), box)
	var x: float = at.x + _text_width(words, 17) + APART
	var kinds: Array[String] = _stores_kinds()
	if kinds.is_empty():
		_text("nothing", Vector2(x, mid - _text_size("A", 17).y * 0.5), 17, PAPER, box)
	for k: String in kinds:
		Crate.draw_thing(self, k, Vector2(x + 14.0, mid), 0.7)
		var n: String = "%d" % flight.stores.count[k]
		_text(n, Vector2(x + 32.0, mid - _text_size(n, 18).y * 0.5), 18, PAPER, box)
		x += 32.0 + _text_width(n, 18) + APART + 6.0


## A short row of buttons and what they do, such as at the bottom of the menu.
func _hints_width(hints: Array[Array]) -> float:
	var w: float = 0.0
	for hint: Array in hints:
		w += _icon_width(hint[0]) + 8.0 + _text_width(hint[1], 17) + 22.0
	return w - 22.0


func _draw_hints(hints: Array[Array], left_mid: Vector2, box: Rect2) -> void:
	var x: float = left_mid.x
	var th: float = _text_size("A", 17).y
	for hint: Array in hints:
		_draw_icon(hint[0], Vector2(x, left_mid.y))
		x += _icon_width(hint[0]) + 8.0
		_text(hint[1], Vector2(x, left_mid.y - th * 0.5), 17, Color("d9cbb8"), box)
		x += _text_width(hint[1], 17) + 22.0


## The pause button that sits in the corner of the menu, the stores and the end of the trip. It works with the
## mouse, P, or the controller's Menu or Options button. Returns where it is.
func _pause_size() -> Vector2:
	var words: String = "Resume" if get_tree().paused else "Pause"
	return Vector2(SIDE + 24.0 + APART + _icon_width("pause") + 8.0 + _text_width(words, 17) + SIDE, 44.0)


func _draw_pause(top_right: Vector2, _within: Rect2) -> Rect2:
	var paused: bool = get_tree().paused
	var words: String = "Resume" if paused else "Pause"
	var s: Vector2 = _pause_size()
	var r: Rect2 = Rect2(top_right - Vector2(s.x, 0), s)
	var hover: bool = r.has_point(get_local_mouse_position())
	_round_box(r, Color("f2c230") if hover else Color("3b3346"), 10)
	draw_rect(r, Color("f2c230"), false, 2.0)
	var mid: Vector2 = Vector2(r.position.x + SIDE + 12.0, r.get_center().y)
	var col: Color = INK if hover else PAPER
	if paused:
		draw_colored_polygon(PackedVector2Array([mid + Vector2(-7, -9), mid + Vector2(9, 0), mid + Vector2(-7, 9)]), col)
	else:
		draw_rect(Rect2(mid + Vector2(-8, -9), Vector2(5, 18)), col)
		draw_rect(Rect2(mid + Vector2(3, -9), Vector2(5, 18)), col)
	var ix: float = r.position.x + SIDE + 24.0 + APART
	_draw_icon("pause", Vector2(ix, r.get_center().y))
	var tx: float = ix + _icon_width("pause") + 8.0
	_text(words, Vector2(tx, r.get_center().y - _text_size(words, 17).y * 0.5), 17, col, r)
	return r
