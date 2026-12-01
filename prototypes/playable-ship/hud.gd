extends Control
## Prompts, the height chart, short messages, the menu and the end of the trip.

const Flight := preload("res://flight.gd")
const Ship := preload("res://ship.gd")
const T := preload("res://tuning.gd")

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
	"move": ["A D", "Stick", "Stick"],
	"climb": ["W", "Up", "Up"],
	"jump": ["Space", "A", "Cross"],
	"grab": ["LMB", "RT", "R2"],
	"tie": ["RMB", "X", "Square"],
	"use": ["E", "Y", "Triangle"],
	"other": ["Q", "B", "Circle"],
	"restart": ["R", "View", "Create"],
	"menu": ["Esc", "Menu", "Options"],
}
const INK := Color("1d1824")
const PAPER := Color("fff4dc")

var device: Device = Device.KEYS
var prompts: Array[Prompt] = []
var flight: Flight
var next_seen: bool = false
var steady: bool = false
var sound_on: bool = true

var _font: Font
var _message: String = ""
var _message_left: float = 0.0
var _message_age: float = 0.0
var _help_left: float = 24.0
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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_build_menu()


func say(text: String, seconds: float = 4.0) -> void:
	_message = text
	_message_left = seconds
	_message_age = 0.0


func new_run() -> void:
	_flash = 1.0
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
	if event.is_action_pressed("menu"):
		toggle_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _menu.visible:
		toggle_menu()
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
	list.add_theme_constant_override("separation", 10)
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
	_menu_help.text = "%s  Use      %s  Other choice      %s  Jump\n%s  Grab cargo (hold)      %s  Tie it down (hold)\n%s  Move      Up and down  Climb" % [
		word_for("use"), word_for("other"), word_for("jump"), word_for("grab"), word_for("tie"), word_for("move")]


func word_for(action: String) -> String:
	var w: String = LABELS[action][device]
	if w == "LMB":
		return "Left mouse"
	return "Right mouse" if w == "RMB" else w


func _process(dt: float) -> void:
	var real: float = dt / maxf(0.01, Engine.time_scale)
	_t += real
	if not get_tree().paused:
		_message_left = maxf(0.0, _message_left - real)
		_help_left = maxf(0.0, _help_left - real)
	_message_age += real
	_end_age += real
	_flash = maxf(0.0, _flash - real * 3.5)
	queue_redraw()


func _draw() -> void:
	_draw_height()
	if _end_title != "":
		_draw_end()
	elif not _menu.visible:
		for p: Prompt in prompts:
			_draw_prompt(p)
		_draw_message()
		_draw_help()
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


# --- The height chart: where you are, and where Rise would take you ---

const CHART := Rect2(18, 34, 58, 600)
const CHART_TOP := 116.0
const CHART_BOTTOM := -66.0


func _chart_y(height: float) -> float:
	return CHART.position.y + CHART.size.y * clampf(inverse_lerp(CHART_TOP, CHART_BOTTOM, height), 0.0, 1.0)


func _draw_height() -> void:
	_round_box(CHART.grow(6.0), Color(INK, 0.8), 14)
	var bands: Array[Array] = [
		[CHART_TOP, 66.0, Color("4f86c6")], [66.0, T.STORM_TOP, Color("e7b7a6")],
		[T.STORM_TOP, -15.0, Color("5b4b78")], [-15.0, CHART_BOTTOM, Color("2e2746")]]
	for b: Array in bands:
		draw_rect(Rect2(CHART.position.x, _chart_y(b[0]), CHART.size.x, _chart_y(b[1]) - _chart_y(b[0])), b[2])
	var x: float = CHART.get_center().x
	Ship.draw_mark(self, "cloud", Vector2(x - 12.0, _chart_y(42.0)), 13.0, Color(1, 0.95, 0.9, 0.75))
	Ship.draw_mark(self, "cloud", Vector2(x + 12.0, _chart_y(58.0)), 11.0, Color(1, 0.95, 0.9, 0.75))
	Ship.draw_mark(self, "storm", Vector2(x, _chart_y(6.0)), 15.0, Color("ffe08a"))
	Ship.draw_mark(self, "storm", Vector2(x - 13.0, _chart_y(-34.0)), 14.0, Color("ffb05a"))
	Ship.draw_mark(self, "storm", Vector2(x + 13.0, _chart_y(-46.0)), 14.0, Color("ffb05a"))
	_chart_goal("wreck", T.WRECK_HEIGHT, flight.boiler == Flight.Boiler.ON_WRECK)
	if next_seen:
		_chart_goal("next", T.NEXT_WRECK_HEIGHT, true)
	# An outline of the ship shows how high Rise would take you.
	var right: float = CHART.end.x + 6.0
	var now_y: float = _chart_y(flight.height)
	if not flight.diving and absf(flight.reach - flight.height) < 2.5:
		pass
	else:
		var ghost_y: float = _chart_y(flight.reach)
		var ends: float = ghost_y + (16.0 if ghost_y < now_y else -16.0)
		draw_dashed_line(Vector2(right + 24.0, now_y), Vector2(right + 24.0, ends), Color(PAPER, 0.8), 2.5, 7.0)
		var p: Vector2 = Vector2(right + 24.0, ghost_y)
		draw_arc(p, 18.0, 0.0, TAU, 14, Color(INK, 0.8), 6.0)
		for k: int in 8:
			draw_arc(p, 18.0, TAU * float(k) / 8.0 + _t * 0.4, TAU * (float(k) + 0.55) / 8.0 + _t * 0.4, 4, PAPER, 2.5)
		Ship.draw_mark(self, "ship", p, 10.0, Color(PAPER, 0.7))
		var words: String = "If you rise now" if flight.diving else "Where you're heading"
		if flight.open_left != flight.open_right:
			words += ", with one balloon shut off"
		elif not flight.open_left:
			words += ", with both balloons shut off"
		_round_box(Rect2(p.x + 25.0, p.y - 14.0, _text_width(words, 16) + 16.0, 28.0), Color(INK, 0.72), 8)
		draw_string(_font, Vector2(p.x + 33.0, p.y + 6.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
	draw_colored_polygon(PackedVector2Array([
		Vector2(right - 4.0, now_y), Vector2(right + 8.0, now_y - 9.0), Vector2(right + 8.0, now_y + 9.0)]), Color("f2c230"))
	draw_circle(Vector2(right + 24.0, now_y), 18.0, INK)
	draw_circle(Vector2(right + 24.0, now_y), 15.5, Color("f2c230"))
	Ship.draw_mark(self, "ship", Vector2(right + 24.0, now_y), 10.5, INK)


func _chart_goal(mark: String, height: float, bright: bool) -> void:
	var p: Vector2 = Vector2(CHART.get_center().x, _chart_y(height))
	var a: float = 1.0 if bright else 0.35
	draw_circle(p, 16.0, Color(INK, a))
	draw_circle(p, 13.5, Color(PAPER, a))
	Ship.draw_mark(self, mark, p, 9.0, Color(INK, a))


func _draw_end() -> void:
	var fade: float = minf(1.0, _end_age * 1.6)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.1, 0.35 * fade))
	var w: float = _text_width(_end_title, 32)
	for line: String in _end_lines:
		w = maxf(w, _text_width(line, 20))
	var h: float = 150.0 + 34.0 * float(_end_lines.size())
	var box: Rect2 = Rect2((size - Vector2(w + 80.0, h)) * 0.5, Vector2(w + 80.0, h))
	_round_box(box, Color(INK, 0.93 * fade), 18)
	var y: float = box.position.y + 46.0
	_centered(_end_title, Vector2(size.x * 0.5, y), 32, Color("ffd98a", fade))
	y += 54.0
	for line: String in _end_lines:
		_centered(line, Vector2(size.x * 0.5, y), 20, Color(PAPER, fade))
		y += 34.0
	var words: String = "Start again"
	var total: float = _icon_width("restart") + 10.0 + _text_width(words, 20)
	var at: Vector2 = Vector2((size.x - total) * 0.5, y + 12.0)
	_draw_icon("restart", at)
	draw_string(_font, at + Vector2(_icon_width("restart") + 10.0, 7.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PAPER)


func _text_width(text: String, font_size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _icon_width(action: String) -> float:
	var label: String = LABELS[action][device]
	if label in ["LMB", "RMB"]:
		return 24.0
	if label.length() == 1 or label in ["Cross", "Square", "Triangle", "Circle"]:
		return 30.0
	return _text_width(label, 16) + 16.0


func _draw_icon(action: String, p: Vector2) -> void:
	# p is the middle of the left edge.
	var label: String = LABELS[action][device]
	var w: float = _icon_width(action)
	var mid: Vector2 = p + Vector2(w * 0.5, 0)
	if label in ["LMB", "RMB"]:
		_round_box(Rect2(p.x, p.y - 16, 24, 32), PAPER, 11)
		var left: bool = label == "LMB"
		var half: Rect2 = Rect2(p.x + (2.0 if left else 13.0), p.y - 14.0, 9.0, 14.0)
		_round_box(half, Color("d4453c"), 4)
		draw_line(Vector2(mid.x, p.y - 15), Vector2(mid.x, p.y + 1), INK, 1.5)
		draw_line(Vector2(p.x + 1, p.y + 1), Vector2(p.x + 23, p.y + 1), INK, 1.5)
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


func _draw_prompt(p: Prompt) -> void:
	var iw: float = _icon_width(p.action)
	var tw: float = _text_width(p.text, 18)
	var w: float = iw + tw + 26.0
	var mid: Vector2 = p.at.clamp(Vector2(w * 0.5 + 135.0, 60.0), size - Vector2(w * 0.5 + 10.0, 110.0))
	var r: Rect2 = Rect2(mid - Vector2(w * 0.5, 20), Vector2(w, 40))
	_round_box(r, Color(INK, 0.85), 12)
	if p.progress >= 0.0:
		_round_box(Rect2(r.position + Vector2(4, 33), Vector2((w - 8.0) * clampf(p.progress, 0.0, 1.0), 6)), Color("f2c230"), 3)
	_draw_icon(p.action, Vector2(r.position.x + 8.0, mid.y))
	draw_string(_font, Vector2(r.position.x + iw + 16.0, mid.y + 6.5), p.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)


func _draw_message() -> void:
	if _message_left <= 0.0:
		return
	var fade: float = minf(1.0, _message_left * 3.0)
	var pop: float = 1.0 - exp(-_message_age * 12.0)
	var w: float = _text_width(_message, 25) + 44.0
	var mid: Vector2 = Vector2(size.x * 0.5, size.y - 104.0 + (1.0 - pop) * 26.0)
	_round_box(Rect2(mid - Vector2(w * 0.5, 25), Vector2(w, 50)), Color(INK, 0.85 * fade), 14)
	_centered(_message, mid, 25, Color(PAPER, fade))


func _draw_help() -> void:
	var items: Array[String] = ["restart", "menu"]
	if _help_left > 0.0:
		items = ["move", "climb", "jump", "use", "grab", "tie", "restart", "menu"]
	var words: Dictionary[String, String] = {
		"move": "Move", "climb": "Climb", "jump": "Jump", "grab": "Grab (hold)", "tie": "Tie (hold)",
		"use": "Use", "restart": "Start again", "menu": "Menu"}
	var total: float = 0.0
	for a: String in items:
		total += _icon_width(a) + _text_width(words[a], 16) + 28.0
	var x: float = size.x - total - 12.0
	_round_box(Rect2(x - 12.0, size.y - 54.0, total + 8.0, 42.0), Color(INK, 0.6), 12)
	for a: String in items:
		_draw_icon(a, Vector2(x, size.y - 33.0))
		x += _icon_width(a) + 7.0
		draw_string(_font, Vector2(x, size.y - 27.0), words[a], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAPER)
		x += _text_width(words[a], 16) + 21.0
