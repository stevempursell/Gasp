extends Control
## Prompts, the height chart, the speed, the beacon, warnings, damage, the menu and the end of the trip.

const Flight := preload("res://flight.gd")
const Ship := preload("res://ship.gd")
const T := preload("res://tuning.gd")
const Settings := preload("res://settings.gd")
const Board := preload("res://board.gd")
const Wall := preload("res://wall.gd")
const Yard := preload("res://yard.gd")
const OpenSky := preload("res://open_sky.gd")
const Chart := preload("res://chart.gd")
const World := preload("res://world.gd")
const Stores := preload("res://stores.gd")
const Art := preload("res://art.gd")
const Credits := preload("res://credits.gd")
const Crate := preload("res://crate.gd")
const MenuPanel := preload("res://panel.gd")

signal restart_chosen
signal steady_chosen(on: bool)
signal continue_chosen
signal new_voyage_chosen
## Save, then go back to the title screen.
signal title_chosen
## Save, then close the game.
signal quit_chosen
signal end_closed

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
	"grab": ["E", "X", "Square"],
	"back": ["Esc", "B", "Circle"],
	"labels": ["Alt", "LT", "L2"],
	"build": ["B", "Y", "Triangle"],
	"mend": ["E", "X", "Square"],
	"zoom": ["Scroll", "D-pad", "D-pad"],
	"restart": ["R", "View", "Create"],
	"menu": ["Esc", "Menu", "Options"],
	"pause": ["P", "Menu", "Options"],
	"choose": ["W S", "D-pad", "D-pad"],
	"inventory": ["Tab", "LB", "L1"],
	"logbook": ["L", "RB", "R1"],
	"objective": ["O", "Pad >", "Pad >"],
	"next": ["Q", "Pad <", "Pad <"],
}
## Which way to push the stick. Its picture has an arrow for each one.
const STICK_WAYS: Dictionary[String, Array] = {
	"left_right": [Vector2.LEFT, Vector2.RIGHT], "up_down": [Vector2.UP, Vector2.DOWN], "down": [Vector2.DOWN], "up": [Vector2.UP],
	"move_all": [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN],
}
const INK := Color("1a2230")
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
## The break you could mend from here: {"point", "fill", "ready", "needs", "count"}. Empty when there's none.
var mend_item: Dictionary = {}
## What the next ship still needs, in one short line under the stores, or "". It glows once you have it all.
var goal_line: String = ""
## Money and debt in the open sky, as [have, owed], or [] on the fixed route.
var purse: Array = []
## How full the hold is in the open sky, as [used, space] in crates, or [].
var hold: Array = []
## The oxygen tank, from 0 to 1, or -1 on a ship with none; and where the scoop's valve points (0 heat, 1 oxygen).
var air_tank: float = -1.0
var air_tank_filling: bool = false
## In the open sky, the heat it'd take to get her home from here as a share of her tank, or -1 out of the open sky.
## It's a pale mark on the heat bar.
var home_heat: float = -1.0
var air_stale: bool = false
var scoop_to: int = -1
## The nearest oxygen pocket from the ship (across, up), or INF.
var pocket: Vector2 = Vector2.INF
var goal_ready: bool = false


## The oxygen tank: the blue bar under the heat, with a dot at whichever one the scoop is feeding.
func _draw_air_tank() -> void:
	var col: Color = Color("5fa8d8") if not air_stale else Color("b9c7a0")
	if air_tank < 0.3:
		col = col.lerp(Color("ff8f7a"), 0.5 + 0.5 * sin(_t * 6.0))
	_fill_gauge(OXYGEN, air_tank, col)
	_bar_label("Oxygen", OXYGEN)
	if air_tank_filling:
		draw_rect(OXYGEN.grow(-4.0), Color(Color("d8f4ff"), 0.4 + 0.4 * sin(_t * 8.0)), false, 1.5)
	if scoop_to >= 0:
		var dot: Vector2 = Vector2(OXYGEN.end.x + 7.0, (OXYGEN if scoop_to == 1 else _heat_bar()).get_center().y)
		draw_circle(dot, 4.5, INK)
		draw_circle(dot, 3.0, Color("9fe6ff") if scoop_to == 1 else AMBER)


## A bar's name, small, at its left end inside it.
func _bar_label(words: String, bar: Rect2) -> void:
	var fs: int = 12
	var at: Vector2 = Vector2(bar.position.x + bar.size.y * 1.05, _base(bar.get_center().y, fs))
	draw_string_outline(_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(INK, 0.85))
	draw_string(_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, CREAM)


## The next ship, and what she still needs, tucked under the stores in the top corner.
func _goal_box() -> Rect2:
	var ws: Vector2 = _text_size(goal_line, 15)
	return Rect2(SUPPLIES.position.x + 18.0, SUPPLIES.end.y - 4.0, ws.x + 50.0, 32.0)


## Where the panel at the top left ends, so what goes under it clears it.
func _bars_end() -> float:
	return SUPPLIES.end.y + 4.0


func _draw_goal() -> void:
	var box: Rect2 = _goal_box()
	_frame(box, 0.28)
	var col: Color = AMBER if goal_ready else CREAM
	var lift: float = (sin(_t * 4.0) * 1.2) if goal_ready else 0.0
	_piece("diamond", Vector2(box.position.x + 20.0, box.get_center().y + lift), 19.0)
	draw_string(_font, Vector2(box.position.x + 36.0, _base(box.get_center().y, 15)), goal_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)


## Your crowns, under the panel at the top: a coin, what you have, and what you still owe on the ship.
const Purse := preload("res://purse.gd")
var wallet: Purse = Purse.new()


## The money and the hold sit side by side under the stores, on plates of the same size, lined up with the panel's
## right-hand end.
func _pair_wide() -> float:
	wallet.px = 17
	var w: float = maxf(wallet.size(_font).x, _text_width(_hold_words(), 15) + 50.0)
	wallet.px = 25
	return w


func _purse_box() -> Rect2:
	var y: float = (_goal_box().end.y + 6.0) if goal_line != "" else _bars_end()
	var w: float = _pair_wide()
	return Rect2(Vector2(SUPPLIES.end.x - w * 2.0 - 6.0, y), Vector2(w, 32.0))


func _draw_purse() -> void:
	var box: Rect2 = _purse_box()
	# Other counters share the purse at full size.
	wallet.px = 17
	wallet.min_wide = box.size.x
	wallet.draw(self, _font, box.position)
	wallet.px = 25
	wallet.min_wide = 0.0


## The hold, with a crate, beside the money: how many crates' worth is aboard, of how many she carries. It turns
## amber when she's full, and red when she's too full to cast off.
func _hold_box() -> Rect2:
	var p: Rect2 = _purse_box()
	return Rect2(p.end.x + 6.0, p.position.y, p.size.x, 32.0)


func _hold_words() -> String:
	return "Hold %s of %s" % [_halves(float(hold[0])), _halves(float(hold[1]))]


## 3, 2½, ½.
static func _halves(n: float) -> String:
	var h: int = int(round(n * 2.0))
	if h == 1:
		return "½"
	return str(h / 2) + ("½" if h % 2 == 1 else "")


func _draw_hold() -> void:
	var box: Rect2 = _hold_box()
	var used: float = float(hold[0])
	var space: float = float(hold[1])
	var over: bool = used > space + 0.01
	var full: bool = used >= space - 0.24
	_frame(box, 0.28)
	if over:
		draw_rect(box.grow(-5.0), Color(0.5, 0.1, 0.08, 0.5))
	var left: float = box.position.x + (box.size.x - _text_width(_hold_words(), 15) - 50.0) * 0.5
	var c: Vector2 = Vector2(left + 20.0, box.get_center().y)
	if ResourceLoader.exists("res://pictures/props/crate.png"):
		draw_texture_rect(_crate_icon(), Rect2(c - Vector2(9, 8), Vector2(18, 16)), false)
	var col: Color = Color("e8a39a") if over else (AMBER if full else CREAM)
	draw_string(_font, Vector2(left + 35.0, _base(box.get_center().y, 15)), _hold_words(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)


var _crate_tex: Texture2D = null


func _crate_icon() -> Texture2D:
	if _crate_tex == null:
		_crate_tex = load("res://pictures/props/crate.png")
	return _crate_tex


## The mend key, floating over the break itself. It fills as you hold it. Greyed, with what's missing, if you can't yet.
func _draw_mend() -> void:
	var iw: float = _icon_width("mend")
	var ready: bool = mend_item["ready"]
	var fill: float = mend_item.get("fill", -1.0)
	var p: Vector2 = (mend_item["point"] as Vector2) + Vector2(0, -30.0 + sin(_t * 3.0) * 3.0)
	draw_set_transform(p, 0.0, Vector2.ONE * 0.8)
	_draw_icon("mend", Vector2(-iw * 0.5, 0.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var box: Rect2 = Rect2(p.x - iw * 0.4 - 3.0, p.y - 17.0, iw * 0.8 + 6.0, 34.0)
	boxes.append(box)  # So his bubble, which comes later, keeps off it.
	if not ready:
		draw_rect(box, Color(0.1, 0.08, 0.12, 0.55))
		var words: String = "Repair part" if mend_item["needs"] == "part" else "Pipe"
		var ws: Vector2 = _text_size(words, 13)
		_round_box(Rect2(p.x - ws.x * 0.5 - 5.0, box.end.y + 2.0, ws.x + 10.0, ws.y + 4.0), Color("3b3346", 0.9), 3)
		draw_string(_font, Vector2(p.x - ws.x * 0.5, box.end.y + 4.0 + _font.get_ascent(13)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("e8a39a"))
	elif fill >= 0.0:
		var bar: Rect2 = Rect2(box.position.x, box.end.y - 2.0, box.size.x, 5.0)
		_round_box(bar, Color("3b3346"), 2)
		_round_box(Rect2(bar.position, Vector2(bar.size.x * clampf(fill, 0.0, 1.0), bar.size.y)), Color("e6b85c"), 2)


## While Alt is held: the name of everything usable nearby, {"name", "point"}.
var labels: Array[Dictionary] = []
## "+3 scrap" and the like, rising from where they happened: {"at" on the ship, "words", "age"}.
var pops: Array[Dictionary] = []
## Turns a place on the ship into a place on the screen.
var to_screen: Callable
## The back button out on deck: puts down what you carry, or stops what you're doing. True if there was something.
var back_held: Callable
## The machine a panel is open beside, on the screen. The panel goes next to it.
var panel_near: Rect2 = Rect2()
## Where you are on the screen, so the line above what's in reach never covers you.
var grab_avoid: Rect2 = Rect2()
## Where that line was drawn, so the checks can see it never covers you.
var grab_box: Rect2 = Rect2()
## The screen stays clear: just the key, small, over what you can use. Holding Alt (the look-around key) brings back
## the words: what the key does, and the line of controls for what you're holding.
var tidy: bool = true
var next_seen: bool = false
## The first new beacon is showing, and flying one way or the other picks what you do next.
var choosing: bool = false
## What the beacon's box says, and what the next place gives you (its picture goes in the box).
var beacon_words: String = "Wreck detected"
var beacon_gives: String = "tank"
var goal: Vector2 = World.at()
## A side wreck the sonar has picked up, or INF.
var echo: Vector2 = Vector2.INF
## The rafts you can trade with, in the open sky: green triangles on the scope.
var rafts: Array[Vector2] = []
## The floating islands: small stone-grey diamonds on the scope.
var islands: Array[Vector2] = []
## Where the city is, for the scope. Off the scope until the game says.
var haven: Vector2 = Vector2.INF
## The other cities you know of, for the scope.
var towns: Array[Vector2] = []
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
## The mask's air, whether to show it, and how dark the screen is after blacking out.
var air: float = 1.0
var air_shown: bool = false
var blackout: float = 0.0
## A lightning strike whites the screen for a moment; and how charged the ship is, from 0 to 1.
var flash: float = 0.0
## The new ship's name across the sky when she's just been built, with a line under it.
var _christen: String = ""
var _christen_under: String = ""
var _christen_age: float = 99.0
const CHRISTEN_TIME := 6.5
var charge: float = 0.0
var air_outside: bool = false
## Where your air is coming from, under the dial.
var air_from: String = "Cabin air"
## How whole the ship is, from 0 to 1.
var integrity: float = 1.0
var show_beacon: bool = true
var beacon_at: Vector2 = Vector2.ZERO
var beacon_strength: float = 0.0
var steady: bool = false
## The player's settings. main.gd hands them over before the HUD is built.
var settings: Settings = Settings.new()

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
var _first_button: Button
var _quit_button: Button
var _quit_asked: bool = false
## Where the end of the trip's pause button is, so the mouse can use it.
var pause_rect: Rect2 = Rect2()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	process_priority = 10
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_build_menu()
	_build_title()
	_build_settings()
	_build_controls()
	_build_naming()
	_build_logbook()
	panel = MenuPanel.new()
	add_child(panel)


## Words that rise from a place on the ship and fade, such as "+3 scrap" when a crate opens.
func pop(at: Vector2, words: Array[String]) -> void:
	pops.append({"at": at, "words": words, "age": 0.0})


## For something that needs a reaction now. Tips wait until it's gone.
func alert(text: String, seconds: float = 5.0) -> void:
	say(text, seconds, "danger")
	_alert_left = seconds - 1.0


func has_alert() -> bool:
	return _alert_left > 0.0


# --- What you're told ---
#
# The ways of being told something:
#   no(...)               You can't do that: a few words beside the thing, and a shake.
#   tell(...)             The answer to something you just used, like the sonar: the same, without the shake.
#   say(..., "done")      You just did that. You saw it happen, so it's only kept, not shown.
#   say(...)              News, tips and the long version of a warning. It goes in the logbook, or inside an open menu.
#   robot(...)            P4.RR.0T says it out loud, in his own bubble beside him. Steve agreed a short list of things he
#                         says (2026-12-13), all in main.gd through _pipe_up(...). Ask before adding one.
#   robot_shows(...)      He's showing you how something works, or answering you. All of those are in guide.gd.
#   talk(...)             One of the people talks, in the big box with a face in it (people.gd). What they say is kept on
#                         their card in the logbook. Nobody else uses that box.

## The robot's about to speak: "calm", "happy" or "alarm", and whether it's been asked not to say this one out loud.
signal spoke(mood: String, quiet: bool)
## You tried something that can't be done.
signal refused

const TALK_PX := 17
const TALK_WIDE := 470.0
const KEPT := 12
## How long something can wait for him to say it before it's old news.
const STALE := 12.0
## He leaves this long between one thing and the next, unless it's danger, so he's never chattering away.
const HUSH := 5.0
var _hush: float = 0.0
## A character talking in the big box: {"key": which talk, "who", "lines": what's said, "at": which of them is up, "radio"},
## or {} for nobody.
var dialogue: Dictionary = {}
var _talks: Array[Dictionary] = []
var _box_left: float = 0.0
var _who: Control
signal talk_over(key: String)
## What an open menu has to say about what you just did in it.
var _reply: String = ""
var _reply_left: float = 0.0
## You're off the ship and he isn't, so he only shouts if you're in danger. The rest is in the logbook.
var away: bool = false

## Where the robot is on the screen.
var mate_at: Vector2 = Vector2.INF
## What it has said lately, newest last, for the logbook.
var said: Array[String] = []
var _shown: String = ""
var _shown_how: String = ""
var _waiting: Array[Dictionary] = []
var _said_clock: float = 0.0
var _no: String = ""
var _no_left: float = 0.0
var _no_age: float = 0.0
## It's an answer, not a refusal, so it doesn't shake and isn't red.
var _no_calm: bool = false


func say(text: String, _seconds: float = 4.0, how: String = "news") -> void:
	_message = text
	if how == "done" or text == "":
		return
	if said.is_empty() or said[-1] != text:
		said.append(text)
		if said.size() > KEPT:
			said.pop_front()
	if panel != null and panel.is_open():
		_reply = text
		_reply_left = clampf(1.4 + text.length() * 0.055, 2.4, 8.0)
	if how == "danger":
		# His eye goes amber, whether or not he has anything to say about it.
		spoke.emit("alarm", true)


## P4.RR.0T says something short in his bubble. Danger goes first. Returns whether he said it, or will.
func robot(text: String, danger: bool = false) -> bool:
	if settings.talk >= (2 if danger else 1) or away and not danger:
		return false
	var line: Dictionary = {"text": text, "how": "danger" if danger else "news", "by": _said_clock + STALE}
	if danger:
		var busy: bool = is_talking() and _shown_how == "danger"
		if is_talking() and not busy:
			# Whatever he was in the middle of, he says again afterwards.
			_waiting.push_front({"text": _shown, "how": _shown_how, "by": _said_clock + STALE * 2.0})
		var after: int = 0
		while after < _waiting.size() and _waiting[after]["how"] == "danger":
			after += 1
		_waiting.insert(after, line)
		if not busy:
			_next_said()
	else:
		_waiting.append(line)
		if not is_talking() and _christen_age >= CHRISTEN_TIME:
			_next_said()
	return true


## You pressed the button to ask him what to do.
signal robot_asked


## He says this now, even from the ship to the pier, and whatever he's been told about speaking up. Only danger goes before it.
func robot_shows(text: String) -> void:
	if is_talking() and _shown_how == "danger":
		return
	_shown = text
	_shown_how = "news"
	_message_left = clampf(1.8 + text.length() * 0.06, 3.5, 13.0)
	_hush = _message_left + HUSH
	_message_age = 0.0
	spoke.emit("calm", false)


## You've done it, so he needn't finish.
func hush_robot(text: String) -> void:
	if _shown == text:
		_message_left = minf(_message_left, 0.25)


# --- Characters talking, in the big box ---

## Somebody says something: the lines go up one box at a time, after anybody who's already talking. Over the radio each
## box goes by itself once there's been time to read it. Face to face it waits for you.
func talk(key: String, who: String, lines: Array[String], radio: bool, aboard: bool = false) -> void:
	note_talk(who, lines)
	_talks.append({"key": key, "who": who, "lines": lines, "at": 0, "radio": radio, "aboard": aboard})
	if dialogue.is_empty():
		_next_talk()


## Puts what somebody says on their card without them saying it out loud.
func note_talk(who: String, lines: Array[String]) -> void:
	if not _who.met.has(who):
		_who.met.append(who)
	_who.heard.append({"who": who, "text": " ".join(lines)})
	_who.fresh[who] = true


func _next_talk() -> void:
	dialogue = {} if _talks.is_empty() else _talks.pop_front()
	_box_left = _box_time()


func _box_time() -> float:
	return 0.0 if dialogue.is_empty() else clampf(2.2 + String(dialogue["lines"][dialogue["at"]]).length() * 0.06, 3.5, 9.0)


## The next box, or the end of the talk.
func next_box() -> void:
	dialogue["at"] = int(dialogue["at"]) + 1
	if int(dialogue["at"]) >= dialogue["lines"].size():
		end_talk()
	else:
		_box_left = _box_time()


func end_talk() -> void:
	if dialogue.is_empty():
		return
	var key: String = dialogue["key"]
	_next_talk()
	talk_over.emit(key)


## Nobody talks over a warning, a menu or a new ship's name, and the radio doesn't reach you on a wreck. The box steps
## aside and comes back afterwards with its whole time to run.
func talk_held() -> bool:
	if scene != null and scene.on and not dialogue.is_empty() and dialogue["key"] != scene.saying:
		# Whoever was on the radio waits until the scene's over.
		return true
	return is_talking() or has_alert() or panel.is_open() or _christen_age < CHRISTEN_TIME or not dialogue.is_empty() and dialogue["radio"] and away


## Stops everybody on the radio, or everybody in the street, when you've gone where they can't reach you. What they said is
## on their cards.
func leave_talks(radio: bool) -> void:
	_talks = _talks.filter(func(t: Dictionary) -> bool: return bool(t["radio"]) != radio)
	if not dialogue.is_empty() and bool(dialogue["radio"]) == radio:
		end_talk()


func forget_talks() -> void:
	dialogue = {}
	_talks.clear()
	_who.met = ["robot"] as Array[String]
	_who.heard.clear()
	_who.fresh.clear()
	_who.pick = 0


func talks_to_save() -> Dictionary:
	return {"met": _who.met, "heard": _who.heard, "fresh": _who.fresh.keys()}


func talks_from_save(d: Dictionary) -> void:
	forget_talks()
	for who: Variant in d.get("met", []):
		if People.PEOPLE.has(String(who)) and not _who.met.has(String(who)):
			_who.met.append(String(who))
	for row: Variant in d.get("heard", []):
		if _who.met.has(String(row["who"])):
			_who.heard.append({"who": String(row["who"]), "text": String(row["text"])})
	for who: Variant in d.get("fresh", []):
		_who.fresh[String(who)] = true


## You can't do that: a few words by the thing you tried, or over your head.
func no(text: String) -> void:
	_message = text
	_no = text
	_no_left = clampf(1.0 + text.length() * 0.05, 1.8, 4.5)
	_no_age = 0.0
	_no_calm = false
	refused.emit()


## The answer to something you just used: a few words by it, for as long as they take to read.
func tell(text: String) -> void:
	_message = text
	_no = text
	_no_left = clampf(1.4 + text.length() * 0.055, 2.4, 9.0)
	_no_age = 0.0
	_no_calm = true
	if said.is_empty() or said[-1] != text:
		said.append(text)
		if said.size() > KEPT:
			said.pop_front()


func _next_said() -> void:
	_waiting = _waiting.filter(func(w: Dictionary) -> bool: return float(w["by"]) >= _said_clock)
	# He doesn't interrupt anybody unless it's danger.
	if _waiting.is_empty() or (_hush > 0.0 or not dialogue.is_empty()) and _waiting[0]["how"] != "danger":
		_shown = ""
		return
	var next: Dictionary = _waiting.pop_front()
	_shown = next["text"]
	_shown_how = next["how"]
	_message_left = clampf(1.6 + _shown.length() * 0.055, 3.0, 8.0)
	_hush = _message_left + HUSH
	_message_age = 0.0
	spoke.emit("alarm" if _shown_how == "danger" else "calm", false)


func is_talking() -> bool:
	return _message_left > 0.0 and _shown != ""


## The words for a menu that's open, which shows them inside itself.
func _words_now() -> String:
	if _no_left > 0.0:
		return _no
	if _reply_left > 0.0:
		return _reply
	return _shown if _message_left > 0.0 else ""


## A bubble beside the robot. It keeps clear of you and of everything else on the screen.
func _draw_talk() -> void:
	if not is_talking() or mate_at == Vector2.INF:
		return
	var fade: float = minf(1.0, _message_left * 4.0) * (1.0 - exp(-_message_age * 14.0))
	_bubble(_shown, mate_at, TALK_WIDE, Color("ffa13d") if _shown_how == "danger" else Color(0.61, 0.54, 0.42), fade)


func _bubble(text: String, whose: Vector2, wide: float, edge: Color, fade: float) -> void:
	var rows: Array[String] = _lines(text, TALK_PX, wide)
	var w: float = 0.0
	for row: String in rows:
		w = maxf(w, _text_width(row, TALK_PX))
	var line_h: float = _text_size("A", TALK_PX).y
	var h: float = (line_h + 1.0) * float(rows.size()) - 1.0 + TOP * 2.0
	w += SIDE * 2.0
	var from: Vector2 = whose.clamp(Vector2(20, 20), size - Vector2(20, 20)).round()
	var box: Rect2 = _make_room(Rect2(from.x - w * 0.5, from.y - 34.0 - h, w, h))
	# The tail, down or up to whoever it is.
	var below: bool = from.y > box.get_center().y
	var foot: Vector2 = Vector2(clampf(from.x, box.position.x + 22.0, box.end.x - 22.0), box.end.y - 1.0 if below else box.position.y + 1.0)
	var tip: Vector2 = foot + (from - foot).limit_length(16.0)
	if absf(from.y - foot.y) > 14.0:
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-11, 0), tip + (tip - foot).normalized() * 4.0, foot + Vector2(11, 0)]), Color(edge, 0.94 * fade))
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = Color(0.11, 0.13, 0.19, 0.94 * fade)
	s.border_color = Color(edge, 0.94 * fade)
	s.set_border_width_all(2)
	s.set_corner_radius_all(9)
	draw_style_box(s, box)
	if absf(from.y - foot.y) > 14.0:
		# The same navy as the bubble, over its brass edge, so the tail's part of it.
		var back: Vector2 = Vector2(0, -2.0 if below else 2.0)
		draw_colored_polygon(PackedVector2Array([foot + back + Vector2(-8, 0), tip, foot + back + Vector2(8, 0)]), Color(s.bg_color, fade))
	var y: float = box.position.y + TOP
	# The whole bubble is one piece of text, as far as keeping things apart goes.
	texts.append(Rect2(box.position + Vector2(SIDE, TOP), box.size - Vector2(SIDE, TOP) * 2.0))
	box_of_text.append(box)
	for row: String in rows:
		draw_string(_font, Vector2(box.position.x + SIDE, y + _font.get_ascent(TALK_PX)), row, HORIZONTAL_ALIGNMENT_LEFT, -1, TALK_PX, Color(PAPER, fade))
		y += line_h + 1.0


# --- People in the street, as you walk past (passers.gd) ---

const PASSER_WIDE := 330.0
## What somebody's saying, and where the top of their head is on the screen.
var passer: String = ""
var passer_at: Vector2 = Vector2.INF
var _passer_left: float = 0.0
var _passer_age: float = 0.0


## They say it, and it's kept with everything else that's been said. Returns how long it's up for.
func passer_says(text: String) -> float:
	passer = text
	_passer_left = clampf(1.8 + text.length() * 0.06, 3.5, 9.0)
	_passer_age = 0.0
	said.append(text)
	if said.size() > KEPT:
		said.pop_front()
	return _passer_left


## You've walked off, or somebody with more to say has started.
func hush_passer() -> void:
	_passer_left = minf(_passer_left, 0.25)


func _draw_passer() -> void:
	if passer != "" and passer_at != Vector2.INF and not is_talking() and dialogue.is_empty():
		_bubble(passer, passer_at, PASSER_WIDE, Color(0.61, 0.54, 0.42), minf(1.0, _passer_left * 4.0) * (1.0 - exp(-_passer_age * 14.0)))


## Somebody talking: their picture in a cog, their name, and what they say. The box is only there while they're talking.
const TALK_BOX := Vector2(600.0, 104.0)
## Where the box is while somebody's talking, so the tags for what's broken can keep off it. Empty when nobody is.
var _talk_at: Rect2 = Rect2()


func _draw_dialogue() -> void:
	_talk_at = Rect2()
	if dialogue.is_empty() or talk_held():
		return
	var at: int = dialogue["at"]
	var rows: Array[String] = _lines(dialogue["lines"][at], 18, 440.0)
	var line_h: float = _text_size("A", 18).y
	var name_h: float = _text_size("A", 19).y
	var tall: float = maxf(TALK_BOX.y, 30.0 + name_h + 2.0 + line_h * float(rows.size()))
	# It stands over the controls line when that's up, and over everything else along the bottom.
	var foot: float = size.y - (68.0 if not prompts.is_empty() else 14.0)
	var box: Rect2 = _make_room(Rect2(size.x * 0.5 - TALK_BOX.x * 0.5 + 24.0, foot - tall, TALK_BOX.x, tall))
	_talk_at = box
	_frame(box, 0.45)
	# The face looks out of a cog that sits across the left end of the box.
	var c: Vector2 = Vector2(box.position.x + 58.0, box.get_center().y)
	_piece("cog", c, 112.0)
	draw_texture_rect(People.face(dialogue["who"]), Rect2(c - Vector2(34.0, 34.0), Vector2(68.0, 68.0)), false)
	var x: float = box.position.x + 126.0
	var y: float = box.get_center().y - (name_h + 2.0 + line_h * float(rows.size())) * 0.5
	# The whole box is one piece of text, as far as keeping things apart goes.
	texts.append(Rect2(Vector2(x, y), Vector2(box.end.x - 20.0 - x, box.end.y - 14.0 - y)))
	box_of_text.append(box)
	var called: String = People.PEOPLE[dialogue["who"]]["says"]
	draw_string(_font, Vector2(x, y + _font.get_ascent(19)), called, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, AMBER)
	if dialogue["radio"] and not dialogue.get("aboard", false):
		draw_string(_font, Vector2(x + _text_width(called, 19) + 10.0, y + _font.get_ascent(19)), "on the radio", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(PAPER, 0.65))
	# The key for the next box, at the end of the name's line.
	var word: String = "next" if at + 1 < dialogue["lines"].size() else "done"
	var key_w: float = _icon_width("next") * 0.8
	var right: float = box.end.x - 24.0 - _text_width(word, 15)
	draw_string(_font, Vector2(right, y + _font.get_ascent(19)), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(PAPER, 0.8))
	draw_set_transform(Vector2(right - 7.0 - key_w, y + name_h * 0.5), 0.0, Vector2.ONE * 0.8)
	_draw_icon("next", Vector2.ZERO)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	y += name_h + 2.0
	for row: String in rows:
		draw_string(_font, Vector2(x, y + _font.get_ascent(18)), row, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
		y += line_h


## "The tank's full": beside what you tried, with a shake of the head.
func _draw_no() -> void:
	if _no_left <= 0.0:
		return
	var fade: float = minf(1.0, _no_left * 4.0)
	var rows: Array[String] = _lines(_no, 16, 320.0)
	var w: float = 0.0
	for row: String in rows:
		w = maxf(w, _text_width(row, 16))
	var line_h: float = _text_size("A", 16).y
	var h: float = (line_h + 5.0) * float(rows.size()) - 5.0 + TOP * 2.0
	w += SIDE * 2.0
	var at: Vector2 = grab_at if grab_at != Vector2.INF else Vector2(grab_avoid.get_center().x, grab_avoid.position.y - 8.0)
	var box: Rect2 = _make_room(Rect2(at.x - w * 0.5, at.y - h - 6.0, w, h))
	if _no_calm:
		_round_box(box, Color(0.10, 0.13, 0.18, 0.92 * fade), 6)
	else:
		box.position.x += sin(_no_age * 46.0) * 7.0 * exp(-_no_age * 8.0)
		_round_box(box, Color(0.27, 0.12, 0.11, 0.9 * fade), 6)
	texts.append(Rect2(box.position + Vector2(SIDE, TOP), box.size - Vector2(SIDE, TOP) * 2.0))
	box_of_text.append(box)
	var y: float = box.position.y + TOP
	for row: String in rows:
		draw_string(_font, Vector2(box.get_center().x - _text_width(row, 16) * 0.5, y + _font.get_ascent(16)), row, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(PAPER if _no_calm else Color("ffd9c9"), fade))
		y += line_h + 5.0


## Which gauges to draw the eye to, and for how much longer: "heat", "oxygen" or "hull".
var _warned: Dictionary[String, float] = {}


func warn(gauge: String, seconds: float = 8.0) -> void:
	_warned[gauge] = seconds


func _draw_warned() -> void:
	for gauge: String in _warned:
		if _warned[gauge] > 0.0 and (gauge != "oxygen" or air_tank >= 0.0):
			var beat: float = 0.5 + 0.5 * sin(_t * 9.0)
			var col: Color = Color(1.0, 0.45, 0.3, (0.35 + 0.65 * beat) * minf(1.0, _warned[gauge]))
			if gauge == "hull":
				draw_arc(_hull_at(), HULL_MEDAL * 0.5 + 3.0 + 2.0 * beat, 0.0, TAU, 56, col, 3.0)
			else:
				draw_rect((OXYGEN if gauge == "oxygen" else _heat_bar()).grow(1.0 + 2.0 * beat), col, false, 3.0)


func new_run() -> void:
	_flash = 1.0
	pops.clear()
	wallet.forget()
	_waiting.clear()
	_hush = 0.0
	said.clear()
	_shown = ""
	_message_left = 0.0
	_no_left = 0.0
	passer = ""
	_passer_left = 0.0
	_reply_left = 0.0
	_warned.clear()
	_alert_left = 0.0
	_end_title = ""


func show_end(title: String, lines: Array[String]) -> void:
	_end_title = title
	_end_lines = lines
	_end_age = 0.0


func is_ended() -> bool:
	return _end_title != ""


func is_title() -> bool:
	return _title.visible


func is_menu_open() -> bool:
	return _menu.visible or _title.visible or _logbook.visible or _controls.visible or _settings_panel.visible or _naming.visible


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
	if _naming.visible:
		if event.is_action_pressed("ui_cancel"):
			_close_naming("")
			get_viewport().set_input_as_handled()
		return
	if wall != null and wall.visible:
		wall.take(event)
		return
	if board != null and board.visible:
		board.take(event)
		return
	if yard != null and yard.visible:
		yard.take(event)
		return
	if room_screen != null and room_screen.visible:
		room_screen.take(event)
		return
	if fitter != null and fitter.visible:
		fitter.take(event)
		return
	if _rebinding != "":
		# The next key pressed is the new one. Esc, or B on a controller, leaves it as it was.
		var key: InputEventKey = event as InputEventKey
		if key != null and key.pressed and not key.echo:
			if key.physical_keycode != KEY_ESCAPE:
				settings.set_key(_rebinding, key.physical_keycode)
			_rebinding = ""
			_fill_controls()
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and event.is_pressed():
			_rebinding = ""
			_fill_controls()
			get_viewport().set_input_as_handled()
		return
	if _controls.visible:
		_fill_controls()
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
			_close_controls()
			get_viewport().set_input_as_handled()
		return
	if _settings_panel.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
			_close_settings()
			get_viewport().set_input_as_handled()
		return
	if _title.visible:
		return
	if scene != null and scene.on:
		if (event.is_action_pressed("next") or event.is_action_pressed("jump") or event.is_action_pressed("grab")) and not event.is_echo() and not dialogue.is_empty():
			next_box()
		get_viewport().set_input_as_handled()
		return
	if _who.visible:
		if event.is_action_pressed("logbook"):
			_who.visible = false
			toggle_logbook()
			get_viewport().set_input_as_handled()
		else:
			_who.take(event)
		return
	if _logbook.visible:
		if not event.is_echo() and (event.is_action_pressed("move_right") or event.is_action_pressed("ui_right")):
			_show_who()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("logbook") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
			toggle_logbook()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("logbook") and not _menu.visible and not get_tree().paused and _end_title == "":
		toggle_logbook()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("next") and dialogue.is_empty() and passer != "" and _passer_age > 0.3 and not get_tree().paused:
		hush_passer()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("next") and not dialogue.is_empty() and not talk_held() and not get_tree().paused:
		next_box()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("next") and not event.is_echo() and dialogue.is_empty() and passer == "" and not is_menu_open() and not _menu.visible and not get_tree().paused and _end_title == "":
		robot_asked.emit()
		get_viewport().set_input_as_handled()
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and pause_rect.has_point(click.position) and not _menu.visible:
		get_tree().paused = not get_tree().paused
		get_viewport().set_input_as_handled()
	elif (event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel")) and not _menu.visible and not get_tree().paused \
			and back_held.is_valid() and back_held.call():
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
		_quit_asked = false
		_quit_button.text = "Quit to desktop"
		_first_button.grab_focus()


func _build_menu() -> void:
	_theme_buttons()
	_menu = PanelContainer.new()
	_menu.visible = false
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style: StyleBox = plate(30.0)
	_menu.add_theme_stylebox_override("panel", style)
	add_child(_menu)
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	_menu.add_child(list)
	_label(list, "Paused", 28, Color("e8cf9a"))
	_first_button = _button(list, "Resume", toggle_menu)
	_button(list, "Logbook", func() -> void:
		toggle_menu()
		toggle_logbook())
	_button(list, "Jobs", func() -> void:
		toggle_menu()
		jobs_asked.emit())
	_button(list, "Settings", func() -> void: show_settings("menu"))
	_button(list, "Save and quit to title", func() -> void:
		toggle_menu()
		title_chosen.emit())
	_quit_button = _button(list, "Quit to desktop", _on_quit_pressed)


## Every button in every menu is the same painted walnut plank: brighter under the pointer, darker when pressed.
func _theme_buttons() -> void:
	if not ResourceLoader.exists("res://pictures/hud/button.png"):
		return
	var t: Theme = Theme.new()
	var tex: Texture2D = load("res://pictures/hud/button.png")
	for state: Array in [["normal", Color(0.86, 0.86, 0.9)], ["hover", Color(1.12, 1.06, 0.96)], ["pressed", Color(0.7, 0.68, 0.7)], ["disabled", Color(0.5, 0.5, 0.56, 0.7)]]:
		var sb: StyleBoxTexture = StyleBoxTexture.new()
		sb.texture = tex
		sb.set_texture_margin_all(16.0)
		sb.modulate_color = state[1]
		sb.set_content_margin_all(8.0)
		sb.content_margin_left = 16.0
		sb.content_margin_right = 16.0
		t.set_stylebox(String(state[0]), "Button", sb)
		# The same plank with less air above and below, for long lists that have to fit the screen.
		var slim: StyleBoxTexture = sb.duplicate()
		slim.content_margin_top = 3.0
		slim.content_margin_bottom = 3.0
		t.set_stylebox(String(state[0]), "SlimButton", slim)
	t.set_type_variation("SlimButton", "Button")
	t.set_color("font_color", "Button", Color("f2e6c8"))
	t.set_color("font_hover_color", "Button", Color("fff6dc"))
	t.set_color("font_focus_color", "Button", Color("fff6dc"))
	t.set_color("font_pressed_color", "Button", Color("e9b84e"))
	theme = t


func _button(list: VBoxContainer, text: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(440, 50)
	b.add_theme_font_size_override("font_size", 22)
	b.mouse_entered.connect(b.grab_focus)
	var focus: StyleBoxFlat = StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("e9b84e")
	focus.set_border_width_all(4)
	focus.set_corner_radius_all(6)
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(action)
	list.add_child(b)
	return b


# --- Settings: the window, the sound, the steady view, and the way through to the controls. ---

var _settings_panel: PanelContainer
var _settings_from: String = ""
var _setting_rows: Dictionary[String, Button] = {}
const SETTING_NAMES: Dictionary[String, String] = {
	"window_mode": "Window", "size": "Window size", "vsync": "VSync", "fps": "Frame rate limit",
	"master": "Master volume", "music": "Music volume", "effects": "Effects volume", "ambience": "Wind and weather volume", "steady": "Steady view", "talk": "P4.RR.0T", "hints": "Hints"}


func _menu_box() -> PanelContainer:
	var box: PanelContainer = PanelContainer.new()
	box.visible = false
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style: StyleBox = plate(28.0)
	box.add_theme_stylebox_override("panel", style)
	add_child(box)
	return box


func _build_settings() -> void:
	_settings_panel = _menu_box()
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	_settings_panel.add_child(list)
	_label(list, "Settings", 28, Color("e8cf9a"))
	for group: Array in [["Display", ["window_mode", "size", "vsync", "fps"]], ["Sound", ["master", "music", "effects", "ambience"]], ["Game", ["steady", "talk", "hints"]]]:
		var head: Label = _label(list, group[0], 17, Color("e9b84e"))
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		for key: String in group[1]:
			var b: Button = _button(list, "", func() -> void: _change_setting(key, 1))
			b.custom_minimum_size = Vector2(560, 34)
			b.theme_type_variation = "SlimButton"
			b.add_theme_font_size_override("font_size", 19)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			# Left and right change it too, like a slider.
			b.gui_input.connect(func(event: InputEvent) -> void:
				for way: int in [-1, 1]:
					if event.is_action_pressed("ui_left" if way < 0 else "ui_right", true):
						_change_setting(key, way)
						b.accept_event())
			_setting_rows[key] = b
	var head2: Label = _label(list, "Controls", 17, Color("e9b84e"))
	head2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var c: Button = _button(list, "Controls and key bindings…", func() -> void: show_controls())
	c.custom_minimum_size = Vector2(560, 34)
	c.theme_type_variation = "SlimButton"
	c.add_theme_font_size_override("font_size", 19)
	c.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label(list, "Left and right change a setting. Changes are kept straight away.", 15, Color("a99c8c"))
	var back: Button = _button(list, "Back", _close_settings)
	back.custom_minimum_size = Vector2(560, 42)


## Opens the settings. "from" is where Back goes: "menu" or "title".
func show_settings(from: String) -> void:
	_settings_from = from
	if from == "menu":
		_menu.visible = false
	_fill_settings()
	_settings_panel.visible = true
	_setting_rows["window_mode"].grab_focus()


func _close_settings() -> void:
	_settings_panel.visible = false
	if _settings_from == "menu":
		_menu.visible = true
		_first_button.grab_focus()
	else:
		_title_page(_title_main)


static func _bar(v: float) -> String:
	var n: int = int(round(v * 10.0))
	return "%s%s  %d%%" % ["■".repeat(n), "□".repeat(10 - n), n * 10]


func _fill_settings() -> void:
	var words: Dictionary[String, String] = {
		"window_mode": Settings.WINDOW_MODES[settings.window_mode],
		"size": "%d × %d" % [Settings.SIZES[settings.size].x, Settings.SIZES[settings.size].y] if settings.window_mode == 0 else "the whole screen",
		"vsync": "on" if settings.vsync else "off",
		"fps": "%d a second" % settings.fps if settings.fps > 0 else "no limit",
		"master": _bar(settings.master), "music": _bar(settings.music), "effects": _bar(settings.effects), "ambience": _bar(settings.ambience),
		"steady": "on (the sky tips, not the ship)" if settings.steady else "off (the ship tips)",
		"talk": Settings.TALK[settings.talk],
		"hints": "on (P4.RR.0T shows you how things work)" if settings.hints else "off (you can still ask him)"}
	for key: String in _setting_rows:
		_setting_rows[key].text = "  %s:   ‹ %s ›" % [SETTING_NAMES[key], words[key]]
	_setting_rows["size"].disabled = settings.window_mode != 0


func _change_setting(key: String, way: int) -> void:
	match key:
		"window_mode":
			settings.window_mode = wrapi(settings.window_mode + way, 0, Settings.WINDOW_MODES.size())
		"size":
			settings.size = wrapi(settings.size + way, 0, Settings.SIZES.size())
		"vsync":
			settings.vsync = not settings.vsync
		"fps":
			settings.fps = Settings.FPS[wrapi(Settings.FPS.find(settings.fps) + way, 0, Settings.FPS.size())]
		"master", "music", "effects", "ambience":
			settings.set(key, clampf(round((float(settings.get(key)) + 0.1 * float(way)) * 10.0) / 10.0, 0.0, 1.0))
		"steady":
			steady_chosen.emit(not settings.steady)
		"talk":
			settings.talk = wrapi(settings.talk + way, 0, Settings.TALK.size())
		"hints":
			settings.hints = not settings.hints
	if key in ["window_mode", "size", "vsync", "fps"]:
		settings.apply_display()
	else:
		settings.apply_sound()
	settings.save_file()
	_fill_settings()


# --- The controls screen: every button, for keyboard and mouse and for a controller, side by side. Choose a key to
# change it. ---

## What you do, the action whose key can be changed ("" if it can't), the keys if they're fixed, then the controller
## (Xbox names, PlayStation names).
const CONTROL_ROWS: Array[Array] = [
	["Walk left", "move_left", "", "Left stick", "Left stick"],
	["Walk right", "move_right", "", "Left stick", "Left stick"],
	["Climb up. At the wheel or a crank: push it up", "climb_up", "", "Left stick", "Left stick"],
	["Climb down. At the wheel or a crank: push it down", "climb_down", "", "Left stick", "Left stick"],
	["Use what's lit up. At something: cast off, hook, fit, put down, or step away", "grab", "", "X", "Square"],
	["Hold use: unpack a crate, turn a valve, mend what's broken", "", "Hold E", "Hold X", "Hold Square"],
	["Jump, or step off the wheel, a crank or the winch", "jump", "", "A", "Cross"],
	["Back: put down what you carry, cancel building", "", "Esc", "B", "Circle"],
	["Next thing somebody has to say, or ask P4.RR.0T what to do", "next", "", "D-pad left", "D-pad left"],
	["Open the build list, or stop building", "build", "", "Y", "Triangle"],
	["Stores, and what you're carrying", "inventory", "", "LB", "L1"],
	["Logbook", "logbook", "", "RB", "R1"],
	["Hold to name everything nearby", "labels", "", "LT", "L2"],
	["Pause", "pause", "", "Menu", "Options"],
	["Menu", "", "Esc", "Menu", "Options"],
	["Zoom in and out", "", "Scroll wheel", "D-pad up and down", "D-pad up and down"],
	["Point at something in reach and click to use it", "", "Mouse", "", ""],
]

var _controls: PanelContainer
var _controls_back: Button
var _controls_keys: Array[Control] = []
var _controls_pads: Array[Label] = []
var _controls_heads: Array[Label] = []
var _rebinding: String = ""


func _build_controls() -> void:
	_controls = _menu_box()
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	_controls.add_child(list)
	_label(list, "Controls", 26, Color("e8cf9a"))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 2)
	list.add_child(grid)
	for head: String in ["", "Keyboard and mouse", "Controller"]:
		var h: Label = Label.new()
		h.text = head
		h.add_theme_font_size_override("font_size", 18)
		grid.add_child(h)
		_controls_heads.append(h)
	for row: Array in CONTROL_ROWS:
		var what: Label = Label.new()
		what.text = row[0]
		what.add_theme_font_size_override("font_size", 17)
		what.add_theme_color_override("font_color", Color("cfc3b4"))
		grid.add_child(what)
		var action: String = row[1]
		if action != "":
			var b: Button = Button.new()
			b.custom_minimum_size = Vector2(190, 26)
			b.theme_type_variation = "SlimButton"
			b.add_theme_font_size_override("font_size", 15)
			b.mouse_entered.connect(b.grab_focus)
			var focus: StyleBoxFlat = StyleBoxFlat.new()
			focus.draw_center = false
			focus.border_color = Color("e9b84e")
			focus.set_border_width_all(3)
			focus.set_corner_radius_all(5)
			b.add_theme_stylebox_override("focus", focus)
			b.pressed.connect(func() -> void:
				_rebinding = action
				_fill_controls())
			grid.add_child(b)
			_controls_keys.append(b)
		else:
			var k: Label = Label.new()
			k.text = row[2]
			k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			# As tall as a key you can change, so every row sits at the same spacing.
			k.custom_minimum_size = Vector2(190, 26)
			k.add_theme_font_size_override("font_size", 15)
			grid.add_child(k)
			_controls_keys.append(k)
		var pad: Label = Label.new()
		pad.add_theme_font_size_override("font_size", 17)
		grid.add_child(pad)
		_controls_pads.append(pad)
	var note: Label = _label(list, "Choose a key to change it, then press the new one. The arrow keys always walk and climb too.\nThe game follows whichever you touched last. A controller's buttons can be changed in Steam.", 15, Color("a99c8c"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	list.add_child(foot)
	var reset: Button = Button.new()
	reset.text = "Reset keys"
	reset.custom_minimum_size = Vector2(200, 40)
	reset.add_theme_font_size_override("font_size", 19)
	reset.mouse_entered.connect(reset.grab_focus)
	reset.pressed.connect(func() -> void:
		settings.reset_keys()
		_fill_controls())
	foot.add_child(reset)
	_controls_back = Button.new()
	_controls_back.text = "Back"
	_controls_back.custom_minimum_size = Vector2(200, 40)
	_controls_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_back.add_theme_font_size_override("font_size", 19)
	_controls_back.mouse_entered.connect(_controls_back.grab_focus)
	_controls_back.pressed.connect(_close_controls)
	foot.add_child(_controls_back)


# --- Naming her: a box at the shipwright's yard to type a name in, or have one suggested ---

signal ship_named(called: String)   ## "" if you backed out.
var _naming: PanelContainer
var _name_edit: LineEdit
var _name_idea: int = -1
const NAME_IDEAS: Array[String] = ["The Marigold", "The Copper Gull", "The Late Supper", "The Thimble", "The Borrowed Hour",
	"The Lucky Rivet", "The Nightjar", "The Small Mercy", "The Plain Jane", "The Good Enough", "The Second Helping", "The Ember Moth"]


func _build_naming() -> void:
	_naming = _menu_box()
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	_naming.add_child(list)
	_label(list, "Name your ship", 28, Color("e8cf9a"))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 22
	_name_edit.custom_minimum_size = Vector2(440, 50)
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_edit.placeholder_text = "Type her name"
	_name_edit.add_theme_font_size_override("font_size", 24)
	_name_edit.add_theme_color_override("font_color", Color("f2e6c8"))
	_name_edit.add_theme_color_override("font_placeholder_color", Color("8c8296"))
	_name_edit.add_theme_color_override("caret_color", Color("e9b84e"))
	for state: Array in [["normal", Color("c08a55"), 2], ["focus", Color("e9b84e"), 3]]:
		var slate: StyleBoxFlat = StyleBoxFlat.new()
		slate.bg_color = Color("3a3346")
		slate.border_color = state[1]
		slate.set_border_width_all(int(state[2]))
		slate.set_corner_radius_all(5)
		slate.set_content_margin_all(8.0)
		_name_edit.add_theme_stylebox_override(String(state[0]), slate)
	_name_edit.text_submitted.connect(func(_text: String) -> void: _close_naming(_name_edit.text))
	list.add_child(_name_edit)
	_button(list, "Suggest one", func() -> void:
		_name_idea = (_name_idea + 1) % NAME_IDEAS.size()
		_name_edit.text = NAME_IDEAS[_name_idea]
		_name_edit.caret_column = _name_edit.text.length())
	_button(list, "That's her name", func() -> void: _close_naming(_name_edit.text))
	_button(list, "Back", func() -> void: _close_naming(""))


## Asks for her name, starting from the one she has.
func show_naming(now: String) -> void:
	_name_edit.text = now
	_name_edit.caret_column = now.length()
	_naming.visible = true
	get_tree().paused = true
	_name_edit.grab_focus()


func _close_naming(called: String) -> void:
	_naming.visible = false
	ship_named.emit(called.strip_edges())


## Shows the controls, over the settings.
func show_controls() -> void:
	_settings_panel.visible = false
	_rebinding = ""
	_fill_controls()
	_controls.visible = true
	_controls_back.grab_focus()


func _close_controls() -> void:
	_controls.visible = false
	_rebinding = ""
	_fill_settings()
	_settings_panel.visible = true
	_setting_rows["window_mode"].grab_focus()


## The column for what you're using now is bright, and the controller's buttons take its own names.
func _fill_controls() -> void:
	var pad: bool = device != Device.KEYS
	var bright: Color = Color("f3ead2")
	var dim: Color = Color("8f8578")
	_controls_heads[1].add_theme_color_override("font_color", dim if pad else Color("e9b84e"))
	_controls_heads[2].add_theme_color_override("font_color", Color("e9b84e") if pad else dim)
	_controls_heads[2].text = "PlayStation controller" if device == Device.PLAYSTATION else "Controller"
	for i: int in CONTROL_ROWS.size():
		var action: String = CONTROL_ROWS[i][1]
		if action != "":
			(_controls_keys[i] as Button).text = "Press a key…" if _rebinding == action else settings.key_name(action)
		else:
			(_controls_keys[i] as Label).add_theme_color_override("font_color", dim if pad else bright)
		_controls_pads[i].text = CONTROL_ROWS[i][4 if device == Device.PLAYSTATION else 3]
		_controls_pads[i].add_theme_color_override("font_color", bright if pad else dim)


## Quitting saves the voyage first, and asks once.
func _on_quit_pressed() -> void:
	if not _quit_asked:
		_quit_asked = true
		_quit_button.text = "Save and quit? Press again"
		return
	quit_chosen.emit()


func word_for(action: String) -> String:
	# Mending is holding the use key.
	if action == "mend":
		action = "grab"
	if device != Device.KEYS:
		return LABELS[action][device]
	# The keyboard's names follow whatever the keys are set to.
	match action:
		"left_right":
			return "%s %s" % [settings.key_name("move_left"), settings.key_name("move_right")]
		"up_down", "choose":
			return "%s %s" % [settings.key_name("climb_up"), settings.key_name("climb_down")]
		"down":
			return settings.key_name("climb_down")
		"up":
			return settings.key_name("climb_up")
		"move_all":
			return "%s %s %s %s" % [settings.key_name("climb_up"), settings.key_name("move_left"), settings.key_name("climb_down"), settings.key_name("move_right")]
	if settings.keys.has(action):
		return settings.key_name(action)
	return LABELS[action][device]


func _process(dt: float) -> void:
	_scroll_credits(dt)
	flash = maxf(0.0, flash - dt * 3.5)
	var real: float = dt / maxf(0.01, Engine.time_scale)
	_christen_age += real
	if not get_tree().paused:
		_objective_open = maxf(0.0, _objective_open - real)
		if InputMap.has_action("objective") and Input.is_action_just_pressed("objective"):
			_objective_pinned = not _objective_pinned
			if not _objective_pinned:
				_objective_open = 0.0
	_t += real
	if not purse.is_empty() and flight != null:
		# The game's stopped behind the counters, so this is kept up to date here.
		wallet.follow(flight.money, flight.debt, real)
	if not get_tree().paused:
		# A message that arrives while a new ship's name is up waits its turn.
		if _christen_age >= CHRISTEN_TIME:
			if dialogue.is_empty():
				# What he's waiting to say doesn't get old while somebody else is talking.
				_said_clock += real
			elif talk_held():
				_box_left = _box_time()
			elif dialogue["radio"]:
				_box_left -= real
				if _box_left <= 0.0:
					next_box()
			_hush = maxf(0.0, _hush - real)
			if away:
				# You've stepped off, so whatever he was in the middle of can wait.
				_waiting = _waiting.filter(func(w: Dictionary) -> bool: return w["how"] == "danger")
				if _shown_how != "danger":
					_message_left = minf(_message_left, 0.3)
			_message_left = maxf(0.0, _message_left - real)
			if _message_left <= 0.0:
				_next_said()
		_no_left = maxf(0.0, _no_left - real)
		_passer_age += real
		_passer_left = maxf(0.0, _passer_left - real)
		if _passer_left <= 0.0:
			passer = ""
		_reply_left = maxf(0.0, _reply_left - real)
		for gauge: String in _warned:
			_warned[gauge] = maxf(0.0, _warned[gauge] - real)
		_alert_left = maxf(0.0, _alert_left - real)
		_stores_left = maxf(0.0, _stores_left - real)
	_message_age += real
	_no_age += real
	_end_age += real
	_process_logbook(real)
	if _title.visible:
		_title_motes.queue_redraw()
	_flash = maxf(0.0, _flash - real * 3.5)
	for p: Dictionary in pops:
		p["age"] = float(p["age"]) + real
	pops = pops.filter(func(p: Dictionary) -> bool: return float(p["age"]) < POP_TIME)
	queue_redraw()


## The short scenes (cutscene.gd). While one's on, there's nothing up here but its bars, its fades and what people say.
var scene: Node2D = null


func _draw_scene() -> void:
	if scene.night > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.16, 0.5 * scene.night))
	if scene.black > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.015, 0.03, scene.black))
	if scene.name_shown > 0.0 and scene.name_of != "":
		_draw_city_name()
	elif scene.name_shown > 0.0:
		var name_art: Texture2D = load("res://pictures/brand/name.png")
		var wide: float = minf(size.x * 0.56, size.y * 0.9) * (0.96 + 0.04 * scene.name_shown)
		var tall: float = wide * name_art.get_height() / name_art.get_width()
		draw_texture_rect(name_art, Rect2(size * Vector2(0.5, 0.36) - Vector2(wide, tall) * 0.5, Vector2(wide, tall)), false, Color(1, 1, 1, scene.name_shown))
	if scene.roll >= 0.0:
		_draw_roll()
	_draw_bars()
	if scene.card_shown > 0.0 and scene.card != "":
		_centered(scene.card, size * 0.5, 34, Color(Color("e8cf9a"), scene.card_shown))
	if scene.grand:
		_draw_grand_talk()
	else:
		_draw_dialogue()
	if scene.hint > 0.0:
		var words: String = "Hold to skip"
		var wide: float = _icon_width("back") + 8.0 + _text_width(words, 15)
		var at: Vector2 = Vector2(size.x - 24.0 - wide, 24.0)
		_draw_icon("back", at)
		var from: Vector2 = at + Vector2(_icon_width("back") + 8.0, 5.0)
		draw_string(_font, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(PAPER, 0.85 * minf(1.0, scene.hint)))
		draw_rect(Rect2(from + Vector2(0, 6.0), Vector2(_text_width(words, 15) * minf(1.0, scene.skipping), 2.0)), Color("e8cf9a"))


## The credits at the end of the story, going up over the city.
func _draw_roll() -> void:
	const ROW := 31.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.08, 0.58 * smoothstep(0.0, 0.05, scene.roll)))
	var y: float = lerpf(size.y + 30.0, -ROW * Credits.ROLL.size() - 30.0, scene.roll)
	for i: int in Credits.ROLL.size():
		var row: String = Credits.ROLL[i]
		var at: float = y + ROW * float(i)
		if row == "" or at < -40.0 or at > size.y + 40.0:
			continue
		var big: bool = row.begins_with("#")
		_centered(row.trim_prefix("#"), Vector2(size.x * 0.5, at), 30 if big else 18, Color("f0dcae") if big else Color(PAPER, 0.85))


## A city's name across the view of it, made of what it's made of. Highstair's goes up a letter at a time, Cinder's flares up out of the
## dark, and Elsewhere's blows in and doesn't stop.
func _draw_city_name() -> void:
	var about: Dictionary = scene.NAMES[scene.name_of]
	var art: Texture2D = about["art"]
	var wide: float = minf(size.x * float(about["wide"]), size.y * float(about["wide"]) * 1.9)
	var box: Vector2 = Vector2(wide, wide * art.get_height() / art.get_width())
	var at: Vector2 = size * (about["at"] as Vector2)
	var t: float = scene.name_age
	var gone: float = scene.name_shown if t > 2.0 else 1.0
	match String(about["comes"]):
		"climbs":
			const STRIPS := 48
			for i: int in STRIPS:
				var q: float = float(i) / STRIPS
				var there: float = clampf((t - q * 1.8) / 0.45, 0.0, 1.0)
				if there > 0.0:
					var part: Rect2 = Rect2(Vector2(q, 0.0) * box, Vector2(box.x / STRIPS, box.y))
					draw_texture_rect_region(art, Rect2(at - box * 0.5 + part.position + Vector2(0.0, 26.0 * pow(1.0 - there, 2.0)), part.size), Rect2(Vector2(q * art.get_width(), 0.0), Vector2(float(art.get_width()) / STRIPS, art.get_height())), Color(1, 1, 1, there * gone))
		"flares":
			var hot: float = maxf(0.0, 1.0 - t / 1.3)
			var big: Vector2 = box * (1.0 + 0.05 * hot)
			var glow: float = 1.0 + 1.5 * hot + 0.05 * sin(t * 5.1) + 0.04 * sin(t * 13.0)
			draw_texture_rect(art, Rect2(at - big * 0.5, big), false, Color(glow, glow * (1.0 - 0.12 * hot), glow * (1.0 - 0.25 * hot), minf(1.0, t * 5.0) * gone))
		"drifts":
			var come: float = 1.0 - pow(1.0 - clampf(t / 2.0, 0.0, 1.0), 3.0)
			draw_set_transform(at + Vector2(size.x * (-0.9 * (1.0 - come) + 0.012 * (t - 2.5)), sin(t * 1.1) * 5.0), sin(t * 0.8) * 0.012, Vector2.ONE)
			draw_texture_rect(art, Rect2(-box * 0.5, box), false, Color(1, 1, 1, gone))
			draw_set_transform(Vector2.ZERO)


## Talking in the opening: whoever it is stands at the bottom left, painted in full, with their words large beside them.
## Everywhere else, people talk out of the cog (_draw_dialogue).
func _draw_grand_talk() -> void:
	_talk_at = Rect2()
	if dialogue.is_empty() or talk_held():
		return
	var k: float = minf(size.y / 800.0, size.x / 1280.0)
	var come: float = 1.0 - pow(1.0 - scene.grand_in, 3.0)
	var who: Texture2D = People.portrait(dialogue["who"])
	var tall: float = 560.0 * k * (1.0 + 0.012 * scene.grand_age)
	var wide: float = tall * who.get_width() / who.get_height()
	var figure: Rect2 = Rect2(lerpf(-wide, 8.0 * k, come), size.y - tall, wide, tall)
	var words: int = int(34.0 * k)
	var name_size: int = int(30.0 * k)
	while words > 18 and _lines(dialogue["lines"][dialogue["at"]], words, size.x - (404.0 + 118.0 + 38.0) * k).size() > 3:
		words -= 1
	# Always room for three lines, so it never jumps about between them.
	var line_h: float = _text_size("A", words).y
	var box_h: float = 20.0 * k + _text_size("A", name_size).y + 2.0 * k + line_h * 3.0 + 26.0 * k
	var box: Rect2 = Rect2(372.0 * k, size.y - box_h - 20.0 * k, size.x - 404.0 * k, box_h)
	_talk_at = box
	_frame(box, 0.62 * k, come)
	draw_texture_rect(who, figure, false, Color(1, 1, 1, come))
	var x: float = box.position.x + 118.0 * k
	var right: float = box.end.x - 38.0 * k
	var rows: Array[String] = _lines(dialogue["lines"][dialogue["at"]], words, right - x)
	var y: float = box.position.y + 20.0 * k
	draw_string(_font, Vector2(x, y + _font.get_ascent(name_size)), People.PEOPLE[dialogue["who"]]["says"], HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, Color(AMBER, come))
	var word: String = "next" if int(dialogue["at"]) + 1 < dialogue["lines"].size() else "done"
	var from: float = right - _text_width(word, 18)
	draw_string(_font, Vector2(from, y + _font.get_ascent(name_size)), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(PAPER, 0.75 * come))
	_draw_icon("next", Vector2(from - 8.0 - _icon_width("next"), _base(y + _font.get_ascent(name_size) * 0.68, 18) - _font.get_ascent(18) * 0.5))
	y += _text_size("A", name_size).y + 2.0 * k
	texts.append(Rect2(Vector2(x, y), Vector2(right - x, line_h * float(rows.size()))))
	box_of_text.append(box)
	for row: String in rows:
		draw_string(_font, Vector2(x, y + _font.get_ascent(words)), row, HORIZONTAL_ALIGNMENT_LEFT, -1, words, Color(PAPER, come * minf(1.0, scene.grand_line * 4.0)))
		y += line_h


func _draw_bars() -> void:
	var tall: float = size.y * 0.075 * scene.bars
	draw_rect(Rect2(0, 0, size.x, tall), Color(0.02, 0.015, 0.03))
	draw_rect(Rect2(0, size.y - tall, size.x, tall), Color(0.02, 0.015, 0.03))


func _draw() -> void:
	boxes.clear()
	texts.clear()
	box_of_text.clear()
	pause_rect = Rect2()
	if _title.visible:
		return
	if scene != null and scene.on:
		_draw_scene()
		return
	if blackout > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.02, clampf(blackout / 1.2, 0.0, 1.0)))
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.9, 0.92, 1.0, 0.55 * flash * flash))
	if air_shown and air < 0.3:
		# Short of air, the world closes in.
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.06, 0.45 * (1.0 - air / 0.3) * (0.8 + 0.2 * sin(_t * 9.0))))
	if _christen_age < CHRISTEN_TIME:
		_draw_christen()
	if _end_title != "":
		_draw_end()
	else:
		_draw_height()
		_draw_vitals()
		if not _menu.visible:
			_draw_speed()
			_draw_fed()
			_draw_cards()
			if panel.is_open():
				# The menu goes in the middle, and everything else moves out of its way. Messages show inside it.
				_draw_panel()
			else:
				if not tidy or not labels.is_empty():
					_draw_bar()
				if _stores_left > 0.0 and stores != null and _christen_age >= CHRISTEN_TIME:
					draw_stores(stores, Vector2(232, size.y - 170.0))
			_draw_choice()
			_draw_beacon()
			# What's around you, then what's highlighted, then anything rising out of a crate. None of it covers you.
			boxes.append(grab_avoid)
			if not panel.is_open():
				_draw_labels()
			if not mend_item.is_empty() and not panel.is_open():
				_draw_mend()
			if goal_line != "" and not panel.is_open():
				_draw_goal()
			if not purse.is_empty() and not panel.is_open():
				_draw_purse()
				if not hold.is_empty():
					_draw_hold()
			if air_tank >= 0.0 and not panel.is_open():
				_draw_air_tank()
			if grab_at != Vector2.INF and not panel.is_open():
				if tidy and labels.is_empty():
					_draw_key()
				else:
					_draw_grab()
			_draw_pops()
			if not panel.is_open():
				_draw_no()
				if _christen_age >= CHRISTEN_TIME:
					_draw_talk()
					_draw_passer()
					_draw_dialogue()
			_draw_warned()
			boxes.erase(grab_avoid)
	if get_tree().paused and not is_menu_open() and not panel.is_open() and not (wall != null and wall.visible) and not (board != null and board.visible) and not (yard != null and yard.visible) and not (fitter != null and fitter.visible) and not (room_screen != null and room_screen.visible):
		# Stopped with P, or the pause button at the end of the trip.
		var words: String = "Paused. Press %s to carry on." % word_for("pause")
		var ps: Vector2 = _text_size(words, 22)
		var pb: Rect2 = Rect2(size.x * 0.5 - ps.x * 0.5 - SIDE, 96.0, ps.x + SIDE * 2.0, ps.y + TOP * 2.0)
		_round_box(pb, Color(0.09, 0.085, 0.11, 0.94), 6)
		_text(words, pb.position + Vector2(SIDE, TOP), 22, Color("e8cf9a"), pb)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.95, 0.88, _flash * 0.85))
	if _menu.visible:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.1, 0.45))
	if _logbook.visible:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.07, 0.78))


## Every menu sits on the same painted plate: dark navy board in a riveted brass frame, like the rest of the HUD.
## "inside" is how far the contents keep clear of the frame.
static func plate(inside: float = 26.0) -> StyleBox:
	if not ResourceLoader.exists("res://pictures/hud/panel.png"):
		var flat: StyleBoxFlat = StyleBoxFlat.new()
		flat.bg_color = Color(0.09, 0.085, 0.11, 0.94)
		flat.border_color = Color("c08a55")
		flat.set_border_width_all(3)
		flat.set_content_margin_all(inside)
		return flat
	var s: StyleBoxTexture = StyleBoxTexture.new()
	s.texture = load("res://pictures/hud/panel.png")
	s.set_texture_margin_all(48.0)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.set_content_margin_all(inside)
	return s


func _panel_frame(r: Rect2) -> void:
	draw_style_box(plate(), r.grow(6.0))


## Every menu is at least this wide, so they all read as the same thing.
const PANEL_W := 470.0


func _round_box(r: Rect2, color: Color, radius: int = 5) -> void:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = color
	# Panels are navy plates with a thin brass edge and only slightly rounded corners, as on the title screen.
	s.set_corner_radius_all(mini(radius, 6))
	if color.get_luminance() < 0.2 and color.a > 0.75 and r.size.y > 20.0:
		s.border_color = Color(0.61, 0.54, 0.42, color.a)
		s.set_border_width_all(2)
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


# --- The instruments: small brass readouts round the edge, so the sky stays the picture ---

const BRASS := Color("a8946e")
const BRASS_DARK := Color("54463a")
const GLASS := Color("202a2c")
const CREAM := Color("efe3c6")
const RUST := Color("9a4a36")
const AMBER := Color("e9b84e")
## The scope comes with the Sonar set. Until it's built there's no dial, only words.
var scope_unlocked: bool = true


static var _pics: Dictionary = {}
## How many jars of sampled air are aboard. Nothing fills it yet: that comes with scooping air types.
var air_samples: int = 0


func _pic(what: String) -> Texture2D:
	if not _pics.has(what):
		_pics[what] = load("res://pictures/hud/%s.png" % what)
	return _pics[what]


## A painted piece, centred on a point and this tall.
func _piece(what: String, c: Vector2, tall: float, tint: Color = Color.WHITE) -> Rect2:
	var tex: Texture2D = _pic(what)
	var s: Vector2 = Vector2(tall * float(tex.get_width()) / float(tex.get_height()), tall)
	var r: Rect2 = Rect2(c - s * 0.5, s)
	draw_texture_rect(tex, r, false, tint)
	return r


## A painted piece stretched sideways: its ends keep their shape and only the middle stretches.
func _stretched(what: String, r: Rect2, left: float, right: float) -> void:
	var tex: Texture2D = _pic(what)
	var w: float = float(tex.get_width())
	var h: float = float(tex.get_height())
	var k: float = r.size.y / h
	draw_texture_rect_region(tex, Rect2(r.position, Vector2(left * k, r.size.y)), Rect2(0, 0, left, h))
	draw_texture_rect_region(tex, Rect2(r.position.x + left * k, r.position.y, r.size.x - (left + right) * k, r.size.y), Rect2(left, 0, w - left - right, h))
	draw_texture_rect_region(tex, Rect2(r.end.x - right * k, r.position.y, right * k, r.size.y), Rect2(w - right, 0, right, h))


## The brass frame with the dark glass in it that everything on the screen sits in. "k" is how big its corners are.
func _frame(r: Rect2, k: float = 0.4, fade: float = 1.0) -> void:
	if _frame_style == null:
		_frame_style = StyleBoxTexture.new()
		_frame_style.texture = _pic("frame")
		_frame_style.set_texture_margin_all(58.0)
	_frame_style.modulate_color = Color(1, 1, 1, fade)
	draw_set_transform(r.position, 0.0, Vector2(k, k))
	draw_style_box(_frame_style, Rect2(Vector2.ZERO, r.size / k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _frame_style: StyleBoxTexture = null


## Where text of this size sits, so it's level with a line through its middle.
func _base(mid: float, font_size: int) -> float:
	return mid + (_font.get_ascent(font_size) - _font.get_descent(font_size)) * 0.5


## A brass tube lying on its side, filled this far.
func _fill_gauge(r: Rect2, full: float, col: Color) -> void:
	_stretched("gauge", r, 34.0, 34.0)
	var bar: Rect2 = r.grow_individual(-r.size.y * 0.56, -r.size.y * 0.25, -r.size.y * 0.56, -r.size.y * 0.25)
	var w: float = bar.size.x * clampf(full, 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(w, bar.size.y)), col)
	draw_rect(Rect2(bar.position, Vector2(w, bar.size.y * 0.32)), Color(1, 1, 1, 0.22))
	draw_rect(Rect2(bar.position + Vector2(0, bar.size.y * 0.75), Vector2(w, bar.size.y * 0.25)), Color(0, 0, 0, 0.2))


## The space a piece of frameless text keeps to itself.
func _own_room(text: String, p: Vector2, font_size: int) -> Rect2:
	return Rect2(p, _text_size(text, font_size)).grow_individual(16, 10, 16, 10).intersection(Rect2(Vector2.ZERO, size).grow(1.0))


## Words straight on the sky, with a dark edge so they read over any cloud.
func _sky_text(text: String, p: Vector2, font_size: int, color: Color, box: Rect2) -> void:
	var base: Vector2 = p + Vector2(0, _font.get_ascent(font_size))
	draw_string_outline(_font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(INK, 0.8 * color.a))
	# It has no frame, so the room it needs is its own.
	_text(text, p, font_size, color, _own_room(text, p, font_size))


## Your own air and the ship's hull, bottom left, as two big brass dials. The first one's name plate says where your
## air is coming from.
const DIAL := 116.0


## The two dials in the bottom corner are the person: the air you're breathing and your health. The ship's own
## gauges are all in the top corner.
const VITAL := DIAL * 0.5
## Your health, 0 to 1. Nothing hurts you yet, so it stays full until that's built.
var health: float = 1.0


func _air_at() -> Vector2:
	return Vector2(66.0, size.y - 66.0)


func _health_at() -> Vector2:
	return Vector2(178.0, size.y - 66.0)


## The hull's medal sits where the flame used to, at the head of the ship's gauges.
const HULL_MEDAL := 70.0


func _hull_at() -> Vector2:
	return Vector2(47.0, 45.0)


func _draw_vitals() -> void:
	boxes.append(Rect2(12.0, size.y - 104.0, 232.0, 96.0))
	var low: bool = air_shown and air < 0.3
	var air_col: Color = Color("5cc0c4") if not low else Color("e0705a").lerp(CREAM, 0.5 + 0.5 * sin(_t * 9.0))
	_dial(_air_at(), air, air_col, "", air_from, VITAL, "mask")
	var hurt: bool = health < 0.3
	var health_col: Color = Color("c8483c") if not hurt else Color("e0705a").lerp(CREAM, 0.5 + 0.5 * sin(_t * 9.0))
	_dial(_health_at(), health, health_col, "", "Health", VITAL, "heart")


## The hull, as a medal at the top left: how much of her is whole.
func _draw_hull_medal() -> void:
	var hull_col: Color = Color("e08a35") if integrity > 0.5 else Color("d2603f").lerp(CREAM, 0.25 + 0.25 * sin(_t * 6.0))
	_dial(_hull_at(), integrity, hull_col, "%d%%" % roundi(clampf(integrity, 0.0, 1.0) * 100.0), "", HULL_MEDAL)


func _dial(c: Vector2, full: float, col: Color, inside: String, under: String, across: float = DIAL, icon: String = "") -> void:
	_piece("ring", c, across)
	var k: float = clampf(full, 0.0, 1.0)
	var mid: float = across * 0.332
	var wide: float = across * 0.076
	if k > 0.005:
		draw_arc(c, mid, -PI * 0.5, -PI * 0.5 + TAU * k, 64, col, wide)
		draw_arc(c, mid + wide * 0.3, -PI * 0.5, -PI * 0.5 + TAU * k, 64, Color(1, 1, 1, 0.22), maxf(1.0, across / 58.0))
	if icon != "":
		_piece(icon, c, across * 0.5)
	if inside != "":
		_centered(inside, c, roundi(across * 0.19), INK)
	if under == "":
		return
	var fs: int = 15 if across >= DIAL else 13
	var w: float = _text_width(under, fs) + 26.0
	var plate_box: Rect2 = Rect2(maxf(6.0, c.x - w * 0.5), c.y + across * 0.5 - 6.0, w, 24.0 if fs < 15 else 27.0)
	_stretched("nameplate", plate_box, 40.0, 40.0)
	_centered(under, plate_box.get_center(), fs, CREAM)


# --- The depth tube: blue is clear sky, red is deep in the storm ---

const CHART := Rect2(43, 262, 18, 330)
## One step of height in feet, counted up from the deepest the storm goes.
const FEET := 20.0
const CHART_TOP := 122.0
const Planet := preload("res://planet.gd")
## The bottom of the glass. It goes on down once she has a weight that can take her under the fire.
var CHART_BOTTOM: float:
	get:
		return Planet.GROUND - 5.0 if Flight.HAS_SINKER else -96.0


func _chart_y(height: float) -> float:
	return CHART.position.y + CHART.size.y * clampf(inverse_lerp(CHART_TOP, CHART_BOTTOM, height), 0.0, 1.0)


func _depth_colour(height: float) -> Color:
	var stops: Array[Array] = [
		[CHART_TOP, Color("7da7cc")], [66.0, Color("a9c4d8")], [T.STORM_TOP, Color("ead9b6")],
		[-28.0, Color("d49a76")], [-66.0, Color("b5503a")], [-96.0, Color("8c2c22")], [-124.0, Color("262a44")], [-180.0, Color("10121f")]]
	for i: int in stops.size() - 1:
		if height >= float(stops[i + 1][0]):
			return (stops[i][1] as Color).lerp(stops[i + 1][1], inverse_lerp(float(stops[i][0]), float(stops[i + 1][0]), height))
	return stops[-1][1]


func _draw_height() -> void:
	boxes.append(Rect2(CHART.position - Vector2(33, 104), Vector2(80, CHART.size.y + 122.0)))
	# The bars and the goal line are drawn later, and the labels beside the tube must keep clear of them.
	boxes.append(SUPPLIES.grow(2.0))
	if goal_line != "":
		boxes.append(_goal_box().grow(3.0))
	if not purse.is_empty():
		boxes.append(_purse_box().grow(3.0))
		if not hold.is_empty():
			boxes.append(_hold_box().grow(3.0))
	# The glass, coloured by how deep it is, then the brass tube over it.
	for i: int in 33:
		var at_y: float = CHART.position.y + 10.0 * float(i)
		draw_rect(Rect2(CHART.position.x, at_y, CHART.size.x, 10.5), _depth_colour(lerpf(CHART_TOP, CHART_BOTTOM, (float(i) + 0.5) / 33.0)))
	draw_rect(Rect2(CHART.position, Vector2(4.0, CHART.size.y)), Color(1, 1, 1, 0.22))
	var tube: Texture2D = _pic("depth_tube")
	var k: float = 33.0 / float(tube.get_width())
	var cap: float = 70.0
	var tx: float = CHART.get_center().x - 16.5
	var tall: float = float(tube.get_height())
	var around: float = float(tube.get_width())
	draw_texture_rect_region(tube, Rect2(tx, CHART.position.y - 8.0, 33.0, cap * k), Rect2(0, 0, around, cap))
	draw_texture_rect_region(tube, Rect2(tx, CHART.position.y - 8.0 + cap * k, 33.0, CHART.size.y + 12.0 - cap * k * 2.0 + 6.0), Rect2(0, cap, around, tall - cap * 2.0 - 20.0))
	draw_texture_rect_region(tube, Rect2(tx, CHART.end.y + 10.0 - cap * k, 33.0, (cap + 20.0) * k), Rect2(0, tall - cap - 20.0, around, cap + 20.0))
	# How high you are, on the plate at the top.
	var head: Rect2 = _piece("depth_head", Vector2(CHART.get_center().x, CHART.position.y - 48.0), 108.0)
	var feet: float = maxf(0.0, (flight.height - Planet.GROUND + 5.0) * FEET)
	_centered("%.1fk" % (feet / 1000.0), head.position + Vector2(head.size.x * 0.5, 56.0), 18, CREAM)
	_centered("ft", head.position + Vector2(head.size.x * 0.5, 77.0), 13, CREAM)
	var right: float = CHART.end.x + 5.0
	var now_y: float = _chart_y(flight.height)
	if show_beacon:
		# A small red flag marks how deep the wreck is.
		var gy: float = _chart_y(goal.y)
		_piece("flag", Vector2(right + 9.0, gy - 9.0), 24.0)
	# A little flame shows how high your heat could take you. You need it level with the flag.
	if show_beacon:
		var best: float = flight.reach(goal.x)
		var ghost_y: float = _chart_y(best)
		var p: Vector2 = Vector2(right + 2.0, ghost_y)
		draw_line(Vector2(CHART.position.x - 3.0, ghost_y), Vector2(right, ghost_y), INK, 4.0)
		draw_line(Vector2(CHART.position.x - 3.0, ghost_y), Vector2(right, ghost_y), Color("e88a2c"), 2.0)
		_piece("flame_medal", p + Vector2(13.0, 0.0), 24.0)
		if at_wheel:
			var enough: bool = best > goal.y
			var words: String = ("Enough heat to reach " if enough else "Not enough heat to reach ") + ("the city" if World.open and (World.target == 0 or World.target <= -100) else "the place on Josie's chart" if World.open and World.target == World.NIGHT else "the kite" if World.open and World.target == World.KITE else "the raft" if World.open and World.target < 0 else "the wreck")
			if not enough and flight.how_many_broken() > 0 and flight.reach_if_fixed(goal.x) > goal.y:
				words = "Damage is wasting the heat you need"
			var s: Vector2 = _text_size(words, 14)
			var box: Rect2 = _make_room(Rect2(Vector2(p.x + 28.0, p.y - s.y * 0.5 - 4.0), s + Vector2(16, 8)))
			draw_rect(box, Color(INK, 0.5))
			_text(words, box.position + Vector2(8, 4), 14, CREAM, _own_room(words, box.position + Vector2(8, 4), 14))
	# The ship: a brass pointer with a line across the glass.
	draw_line(Vector2(CHART.position.x - 5.0, now_y), Vector2(right, now_y), INK, 5.0)
	draw_line(Vector2(CHART.position.x - 5.0, now_y), Vector2(right, now_y), CREAM, 2.0)
	_piece("left", Vector2(right + 9.0, now_y), 22.0, Color(1.3, 1.2, 0.85))


# --- Heat and stores, top left ---

## The panel at the top left: the heat, the oxygen, and what's in the hold that you reach for most.
const SUPPLIES := Rect2(40, 14, 440, 62)
const OXYGEN := Rect2(80, 45, 204, 24)


func _heat_bar() -> Rect2:
	return Rect2(80, 21, 204, 24) if air_tank >= 0.0 else Rect2(80, 31, 204, 28)


func _draw_fed() -> void:
	var box: Rect2 = SUPPLIES
	boxes.append(box)
	_frame(box, 0.36)
	_draw_hull_medal()
	var gauge: Rect2 = _heat_bar()
	var k: float = clampf(flight.tank / maxf(flight.tank_holds(), 0.001), 0.0, 1.0)
	_fill_gauge(gauge, k, Color("e88a2c"))
	_bar_label("Heat", gauge)
	var bar: Rect2 = gauge.grow_individual(-gauge.size.y * 0.56, -gauge.size.y * 0.25, -gauge.size.y * 0.56, -gauge.size.y * 0.25)
	if home_heat > 0.0:
		# The heat she needs to get home: below it the bar goes red.
		var hx: float = bar.position.x + bar.size.x * clampf(home_heat, 0.0, 1.0)
		if k < home_heat:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), Color("d2603f", 0.55 + 0.3 * sin(_t * 5.0)))
		draw_line(Vector2(hx, bar.position.y - 4.0), Vector2(hx, bar.end.y + 4.0), INK, 4.0)
		draw_line(Vector2(hx, bar.position.y - 4.0), Vector2(hx, bar.end.y + 4.0), CREAM, 2.0)
		# A little roof over it: home.
		draw_colored_polygon(PackedVector2Array([Vector2(hx - 5.0, bar.position.y - 3.0), Vector2(hx, bar.position.y - 8.0), Vector2(hx + 5.0, bar.position.y - 3.0)]), CREAM)
	# What's in the hold that you reach for most: scrap, food and jars of air.
	var st: Stores = flight.stores
	var food: int = st.count["apples"] + st.count["fish"] + st.count["pumpkin"]
	var x: float = 296.0
	for item: Array in [["gear", st.count["scrap"], 27.0], ["tin", food, 27.0], ["canister", air_samples, 29.0]]:
		# A thin line between one and the next.
		draw_line(Vector2(x, 25.0), Vector2(x, 65.0), Color(INK, 0.9), 3.0)
		draw_line(Vector2(x, 25.0), Vector2(x, 65.0), Color(BRASS, 0.7), 1.0)
		var got: Rect2 = _piece(String(item[0]), Vector2(x + 20.0, 45.0), float(item[2]))
		draw_string(_font, Vector2(got.end.x + 5.0, _base(45.0, 19)), str(item[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, CREAM)
		x += 60.0
	if fed > 0.0:
		var fading: bool = fed < 10.0 and fmod(_t, 0.8) < 0.3
		var fed_words: String = "Well fed  %d:%02d" % [int(fed) / 60, int(fed) % 60]
		_sky_text(fed_words, Vector2(SUPPLIES.end.x + 14.0, 35.0), 15, Color(CREAM, 0.5 if fading else 1.0), box)


# --- Speed: a slim slot. The fill is how fast you're going, and the handle is the speed you've set ---

func _draw_speed() -> void:
	var words: String = "Stopped"
	if absf(flight.speed) > 0.25:
		words = "Going right" if flight.speed > 0.0 else "Going left"
		if absf(flight.set_speed) < 0.01:
			words = "Slowing to a stop"
		elif flight.propeller_power < 0.3:
			words = "Coasting"
	if absf(flight.wind) > 5.0:
		words = "Riding the wind east" if flight.wind > 0.0 else "Riding the wind west"
	var mid: Vector2 = Vector2(size.x * 0.5, 28.0)
	var half: float = 76.0
	var s: Vector2 = _text_size(words, 15)
	var box: Rect2 = Rect2(mid.x - half - 24.0, 12, half * 2.0 + 48.0, 60.0)
	boxes.append(box)
	_stretched("gauge", Rect2(mid - Vector2(98, 14.5), Vector2(196, 29)), 34.0, 34.0)
	var end: float = half * clampf(flight.speed / (T.FULL_SPEED * (1.0 + T.WARM_SPEED) * (1.0 + T.CLEAR_AIR)), -1.0, 1.0)
	if absf(end) > 2.0:
		draw_rect(Rect2(mid + Vector2(minf(0.0, end), -6), Vector2(absf(end), 12)), Color(AMBER, 0.9))
	# What the wind adds is a paler strip along the top of that.
	var blown: float = half * clampf(flight.wind / 13.0, -1.0, 1.0)
	if absf(blown) > 8.0:
		draw_rect(Rect2(mid + Vector2(minf(0.0, blown), -6), Vector2(absf(blown), 4)), Color("cfeaff", 0.95))
	draw_line(mid + Vector2(0, -5), mid + Vector2(0, 5), Color(CREAM, 0.6), 1.5)
	for way: float in [-1.0, 1.0]:
		var lit: bool = signf(flight.set_speed) == way and absf(flight.set_speed) > 0.01
		_piece("left" if way < 0.0 else "right", mid + Vector2(way * 109.0, 0), 16.0, Color(1.35, 1.25, 0.9) if lit else Color.WHITE)
	_piece("handle", Vector2(mid.x + half * flight.set_speed, mid.y), 30.0)
	var plate_box: Rect2 = Rect2(mid.x - s.x * 0.5 - 15.0, 44.0, s.x + 30.0, 26.0)
	_stretched("nameplate", plate_box, 40.0, 40.0)
	_centered(words, plate_box.get_center(), 15, CREAM)


# --- What's broken: small rust tags, bottom right ---

func _draw_cards() -> void:
	var y: float = size.y - 14.0
	var shown: Array[Array] = cards.slice(0, 2)
	if cards.size() > 2:
		shown.append(["And %d more to fix" % (cards.size() - 2), ""])
	for c: Array in shown:
		var title: String = c[0]
		var note: String = c[1]
		var ts: Vector2 = _text_size(title, 16)
		var ns: Vector2 = _text_size(note, 13) if note != "" else Vector2.ZERO
		var h: float = ts.y + (ns.y + 12.0 if note != "" else 0.0) + 20.0
		var w: float = maxf(ts.x, ns.x) + h * 0.62 + 34.0 + 16.0
		var box: Rect2 = Rect2(size.x - w - 12.0, y - h, w, h)
		# Somebody talking on a narrow screen reaches this far across, so the tags stack up from the top of their box.
		if _talk_at.has_area() and box.intersects(_talk_at.grow(6.0)):
			box.position.y = _talk_at.position.y - 8.0 - h
		boxes.append(box)
		_stretched("tag", box, 70.0, 30.0)
		var l: float = box.position.x + h * 0.62
		_piece("spanner", Vector2(l + 11.0, box.get_center().y), 22.0)
		_text(title, Vector2(l + 30.0, box.position.y + 10.0), 16, CREAM, box)
		if note != "":
			_text(note, Vector2(l + 30.0, box.position.y + 10.0 + ts.y + 12.0), 13, Color("f3cdb4"), box)
		y = box.position.y - 6.0


# --- The scope and warnings ---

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


## The scope, top right. Your ship is the middle. The arrow from the middle is where you're heading, and it's longer
## the faster you go. The amber dot is the wreck, with a marker on the rim so you can steer by it at a glance.
## Pale dots are rough patches coming. Under it, one line says what you're doing.
func _draw_beacon() -> void:
	var c: Vector2 = Vector2(size.x - 90.0, 88.0)
	var r: float = 62.0
	var line_y: float = 14.0
	if scope_unlocked:
		line_y = c.y + 84.0
		var box: Rect2 = Rect2(c - Vector2(80.0, 80.0), Vector2(162.0, 160.0))
		boxes.append(box)
		_piece("compass", c, 156.0)
		_centered("N", c + Vector2(0.0, -64.5), 15, INK)
		# The sweep goes round, trailing a fading wedge.
		var sweep: float = _t * 1.6
		for k: int in 10:
			draw_line(c, c + Vector2.from_angle(sweep - 0.06 * float(k)) * (r - 3.0), Color(CREAM, 0.22 * (1.0 - float(k) / 10.0)), 2.5)
		for w: Dictionary in warnings:
			var wway: Vector2 = ((w["at"] as Vector2) - size * 0.5).normalized()
			var wp: Vector2 = c + wway * r * 0.74
			draw_circle(wp, 5.5, Color("cfc6ff", 0.25 + 0.2 * sin(_t * 8.0)))
			draw_circle(wp, 2.8, Color("cfc6ff"))
		if pocket.is_finite():
			# A pale blue ring for the nearest oxygen pocket, brighter while the scoop is set to oxygen.
			var pd: float = pocket.length()
			var pp: Vector2 = c + (Vector2(pocket.x, -pocket.y) / maxf(pd, 0.01)) * (r - 9.0) * pd / (pd + 30.0)
			var keen: float = 1.0 if scoop_to == 1 or (air_tank >= 0.0 and air_tank < 0.3) else 0.55
			draw_arc(pp, 4.5 + 1.2 * sin(_t * 3.0), 0.0, TAU, 16, Color("9fe6ff", keen), 2.0)
			draw_circle(pp, 1.6, Color("e8fbff", keen))
		if echo.is_finite():
			# A fainter, cooler blip for a wreck off the route.
			var eoff: Vector2 = Vector2(echo.x - flight.x, flight.height - echo.y)
			var ed: float = eoff.length()
			var ep: Vector2 = c + (eoff / maxf(ed, 0.01)) * (r - 9.0) * ed / (ed + 30.0)
			draw_arc(ep, 5.0, 0.0, TAU, 16, Color("9fd8e0", 0.35 + 0.25 * sin(_t * 2.2)), 1.5)
			draw_circle(ep, 2.4, Color("9fd8e0"))
		for raft: Vector2 in rafts:
			# A small green triangle for each raft you can trade with.
			var roff: Vector2 = Vector2(raft.x - flight.x, flight.height - raft.y)
			var rd: float = roff.length()
			var rp: Vector2 = c + (roff / maxf(rd, 0.01)) * (r - 9.0) * rd / (rd + 30.0)
			draw_colored_polygon(PackedVector2Array([rp + Vector2(0, -6), rp + Vector2(6, 4.5), rp + Vector2(-6, 4.5)]), INK)
			draw_colored_polygon(PackedVector2Array([rp + Vector2(0, -4), rp + Vector2(4, 3), rp + Vector2(-4, 3)]), Color("a8d98a"))
		for isle: Vector2 in islands:
			var ioff: Vector2 = Vector2(isle.x - flight.x, flight.height - isle.y)
			var idist: float = ioff.length()
			var ip: Vector2 = c + (ioff / maxf(idist, 0.01)) * (r - 9.0) * idist / (idist + 30.0)
			draw_colored_polygon(PackedVector2Array([ip + Vector2(0, -6), ip + Vector2(6, 0), ip + Vector2(0, 6), ip + Vector2(-6, 0)]), INK)
			draw_colored_polygon(PackedVector2Array([ip + Vector2(0, -4), ip + Vector2(4, 0), ip + Vector2(0, 4), ip + Vector2(-4, 0)]), Color("c9b48e"))
		for town: Vector2 in towns:
			# The other cities are squares like home's, but cool instead of warm.
			var toff: Vector2 = Vector2(town.x - flight.x, flight.height - town.y)
			var td: float = toff.length()
			var tp: Vector2 = c + (toff / maxf(td, 0.01)) * (r - 9.0) * td / (td + 30.0)
			draw_rect(Rect2(tp - Vector2(4.5, 4.5), Vector2(9, 9)), INK)
			draw_rect(Rect2(tp - Vector2(3, 3), Vector2(6, 6)), Color("9fd0ff"))
		if haven.is_finite():
			# A steady warm square for the city: always there to come home to.
			var hoff: Vector2 = Vector2(haven.x - flight.x, flight.height - haven.y)
			var hd: float = hoff.length()
			var hp: Vector2 = c + (hoff / maxf(hd, 0.01)) * (r - 9.0) * hd / (hd + 30.0)
			draw_rect(Rect2(hp - Vector2(4.5, 4.5), Vector2(9, 9)), INK)
			draw_rect(Rect2(hp - Vector2(3, 3), Vector2(6, 6)), Color("ff9a5a"))
			draw_rect(Rect2(hp - Vector2(1, 1), Vector2(2, 2)), Color("fff2cf"))
		if show_beacon:
			var off: Vector2 = Vector2(goal.x - flight.x, flight.height - goal.y)
			var d: float = off.length()
			var way: Vector2 = off / d if d > 0.01 else Vector2.ZERO
			var bp: Vector2 = c + way * (r - 9.0) * d / (d + 30.0)
			var pulse: float = fmod(_t * lerpf(0.5, 1.6, beacon_strength), 1.0)
			draw_arc(bp, 4.0 + 9.0 * pulse, 0.0, TAU, 20, Color(AMBER, (1.0 - pulse) * 0.7), 1.5)
			draw_circle(bp, 6.0, Color(AMBER, 0.3))
			draw_circle(bp, 3.4, Color("ffd98a"))
			if d > 30.0:
				# The marker on the rim: steer towards it.
				var rim: Vector2 = c + way * (r + 4.0)
				_arrow(rim, way, 8.0, INK)
				_arrow(rim, way, 6.0, AMBER)
		# The ship in the middle, and which way and how fast it's going.
		var going_way: Vector2 = Vector2(
			clampf(flight.speed / (T.FULL_SPEED * (1.0 + T.WARM_SPEED) * (1.0 + T.CLEAR_AIR)), -1.0, 1.0),
			clampf(-flight.climb_speed / 6.0, -1.0, 1.0))
		var fast: float = minf(going_way.length(), 1.0)
		if fast > 0.04:
			var head: Vector2 = c + going_way.normalized() * (7.0 + (r * 0.6 - 7.0) * fast)
			draw_line(c, head, INK, 5.0)
			draw_line(c, head, CREAM, 2.5)
			_arrow(head, going_way.normalized(), 6.5, CREAM)
		draw_circle(c, 4.5, INK)
		draw_circle(c, 3.0, CREAM)
		# How strong the wreck's signal is.
		if show_beacon:
			for k: int in 4:
				var tall: float = 5.0 + 4.0 * float(k)
				var on: bool = beacon_strength > 0.04 + 0.24 * float(k)
				var bar: Rect2 = Rect2(size.x - 34.0 + 6.0 * float(k), 28.0 - tall, 4, tall)
				draw_rect(bar.grow(1.0), Color(INK, 0.7))
				draw_rect(bar, AMBER if on else Color(CREAM, 0.35))
	# One line of what you're doing, or what the scope has found.
	var words: String = objective if objective != "" else (beacon_words if show_beacon else "")
	if not scope_unlocked and show_beacon and words != "":
		# No scope yet, so plain words say which way its light is.
		var off: Vector2 = Vector2(goal.x - flight.x, goal.y - flight.height)
		var side: String = "ahead" if off.x > 25.0 else ("behind you" if off.x < -25.0 else "")
		var up: String = "higher up" if off.y > 8.0 else ("lower down" if off.y < -8.0 else "")
		var where: String = " and ".join([side, up].filter(func(w: String) -> bool: return w != ""))
		words += " Its light is %s." % (where if where != "" else "right here")
	if words == "":
		return
	# What to do next opens by itself when it changes, then tucks away behind a "!" until you ask for it.
	var key: String = objective if objective != "" else beacon_words
	if key != _objective_key:
		_objective_key = key
		_objective_open = OBJECTIVE_TIME
	if panel.is_open() or (_objective_open <= 0.0 and not _objective_pinned and pin == ""):
		var card: Rect2 = Rect2(size.x - 12.0 - 76.0, line_y, 76.0, 38.0)
		boxes.append(card)
		_frame(card, 0.3)
		_piece("diamond", card.position + Vector2(24.0, 19.0), 20.0)
		_centered("!", card.position + Vector2(50.0, 19.0), 22, CREAM)
		if not scope_unlocked and show_beacon:
			# With no scope, the way to the wreck's light stays up in a few words.
			var off2: Vector2 = Vector2(goal.x - flight.x, goal.y - flight.height)
			var bits: Array[String] = []
			if absf(off2.x) > 25.0:
				bits.append("ahead" if off2.x > 0.0 else "behind")
			if absf(off2.y) > 8.0:
				bits.append("higher" if off2.y > 0.0 else "lower")
			var short: String = "Beacon: " + (", ".join(bits) if not bits.is_empty() else "right here")
			var sw: float = _text_width(short, 14)
			var sp: Vector2 = Vector2(card.position.x - 10.0 - sw, line_y + 13.0)
			_sky_text(short, sp, 14, CREAM, Rect2(sp, Vector2(sw, 18.0)))
		return
	# The first sentence says what's up, beside a diamond. The rest says what to do about it, beside the key to press.
	var split: int = words.find(". ")
	var parts: Array[Dictionary] = []
	if split > 0:
		parts.append({"text": words.substr(0, split + 1), "key": ""})
		words = words.substr(split + 2)
	parts.append({"text": words, "key": "grab" if not parts.is_empty() and (words.to_lower().contains("press %s" % word_for("grab").to_lower()) or words.to_lower().contains("tap %s" % word_for("grab").to_lower())) else ""})
	if pin != "":
		parts.append({"text": pin, "key": ""})
	const PX := 16
	var line_h: float = _text_size("A", PX).y
	var tall: float = 22.0
	var widest: float = 0.0
	for part: Dictionary in parts:
		part["rows"] = _lines(part["text"], PX, 250.0)
		for row: String in part["rows"]:
			widest = maxf(widest, _text_width(row, PX))
		part["tall"] = maxf(line_h * float(part["rows"].size()), 32.0 if part["key"] != "" else 0.0)
		tall += float(part["tall"])
	tall += 12.0 * float(parts.size() - 1)
	var card: Rect2 = Rect2(size.x - 12.0 - widest - 74.0, line_y, widest + 74.0, tall)
	boxes.append(card)
	texts.append(Rect2(card.position + Vector2(SIDE, TOP), card.size - Vector2(SIDE, TOP) * 2.0))
	box_of_text.append(card)
	_frame(card, 0.34)
	var y: float = card.position.y + 11.0
	for i: int in parts.size():
		var part: Dictionary = parts[i]
		var mid: float = y + float(part["tall"]) * 0.5
		if part["key"] != "":
			_draw_icon(part["key"], Vector2(card.position.x + 30.0 - _icon_width(part["key"]) * 0.5, mid))
		else:
			_piece("diamond", Vector2(card.position.x + 30.0, y + line_h * 0.5), 20.0)
		var row_y: float = mid - line_h * float(part["rows"].size()) * 0.5
		for row: String in part["rows"]:
			draw_string(_font, Vector2(card.position.x + 54.0, row_y + _font.get_ascent(PX)), row, HORIZONTAL_ALIGNMENT_LEFT, -1, PX, CREAM)
			row_y += line_h
		y += float(part["tall"]) + 12.0
		if i < parts.size() - 1:
			draw_line(Vector2(card.position.x + 18.0, y - 6.0), Vector2(card.end.x - 18.0, y - 6.0), Color(BRASS, 0.35), 1.0)


func _draw_choice() -> void:
	if not choosing or not at_wheel or _end_title != "":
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
		Ship.draw_mark(self, rows[i][2], Vector2(box.position.x + SIDE + 13.0, box.position.y + TOP + s.y * 0.5), 12.0, Color("e9b84e"))
		_text(rows[i][0], Vector2(box.position.x + SIDE + 40.0, box.position.y + TOP), 20, PAPER, box)
		var bar: Rect2 = Rect2(box.position.x + SIDE, box.end.y - TOP - 10.0, box.size.x - SIDE * 2.0, 10)
		_round_box(bar, Color("4a4258"), 5)
		var full: float = rows[i][1]
		if full > 0.02:
			_round_box(Rect2(bar.position, Vector2(bar.size.x * full, 10)), Color("e9b84e"), 5)


func _draw_end() -> void:
	var fade: float = minf(1.0, _end_age * 1.6)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.1, 0.35 * fade))
	var title: Vector2 = _text_size(_end_title, 32)
	var line_size: Vector2 = _text_size("A", 20)
	var w: float = title.x
	for line: String in _end_lines:
		w = maxf(w, _text_width(line, 20))
	# Your tank beside the bigger one on the next wreck.
	var pictures: float = 130.0 if end_pictures else 0.0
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
	if end_pictures:
		Ship.draw_tank(self, Vector2(x - 100.0, y), mine * 0.8, clampf(flight.tank / flight.tank_holds(), 0.0, 1.0), _t, fade)
		_arrow(Vector2(x - 8.0, y - 50.0), Vector2.RIGHT, 20.0, Color("f2c230", fade))
		Ship.draw_tank(self, Vector2(x + 100.0, y), theirs * 0.85, 0.6, _t, fade)
	y += 22.0
	for line: String in _end_lines:
		_text(line, Vector2(x - _text_width(line, 20) * 0.5, y), 20, Color(PAPER, fade), box)
		y += line_size.y + APART
	var words: String = "Carry on" if end_carries_on else "Start again"
	var key: String = "jump" if end_carries_on else "restart"
	var total: float = _icon_width(key) + 10.0 + _text_width(words, 20)
	var at: Vector2 = Vector2(x - total * 0.5, y + 14.0 + 16.0)
	_draw_icon(key, at)
	_text(words, at + Vector2(_icon_width(key) + 10.0, -line_size.y * 0.5), 20, PAPER, box)


func _text_width(text: String, font_size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _icon_width(action: String) -> float:
	if action == "":
		return 0.0
	var label: String = word_for(action)
	if label == "Stick":
		return 42.0
	if label.length() == 1 or label in ["Cross", "Square", "Triangle", "Circle"]:
		return 30.0
	return _text_width(label, 16) + 16.0


func _draw_icon(action: String, p: Vector2) -> void:
	# p is the middle of the left edge.
	if action == "":
		return
	var label: String = word_for(action)
	var w: float = _icon_width(action)
	var mid: Vector2 = p + Vector2(w * 0.5, 0)
	if label == "Stick":
		draw_circle(mid, 11.0, PAPER)
		draw_circle(mid, 8.5, INK)
		draw_circle(mid, 5.5, PAPER)
		for way: Vector2 in STICK_WAYS[action]:
			draw_colored_polygon(PackedVector2Array([mid + way * 21.0, mid + way * 14.0 + way.orthogonal() * 6.0, mid + way * 14.0 - way.orthogonal() * 6.0]), Color("e9b84e"))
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
		_stretched("key", Rect2(p.x - 1.0, p.y - 16, w + 2.0, 32), 22.0, 22.0)
		_centered(label, mid + Vector2(0, -2), 15, INK)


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
		draw_line(Vector2(box.get_center().x, box.end.y), p + Vector2(0, -4), Color("e6b85c"), 2.0)
		draw_circle(p + Vector2(0, -4), 4.0, Color("e6b85c"))
	_round_box(box, Color(INK, 0.8), 5)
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
		_round_box(Rect2(bar.position, Vector2(bar.size.x * clampf(fill, 0.0, 1.0), bar.size.y)), Color("e6b85c"), 2)


## Just the key, small, over what you can use. A thin bar under it fills while you hold.
func _draw_key() -> void:
	var item: Dictionary = grab_items[0]
	var iw: float = _icon_width(item["action"])
	var p: Vector2 = item["point"]
	var fill: float = item.get("fill", -1.0)
	var want: Rect2 = Rect2(p.x - iw * 0.5 - 3.0, p.y - 42.0, iw + 6.0, 34.0)
	if want.grow(4.0).intersects(grab_avoid):
		want.position.y = grab_avoid.position.y - want.size.y - 6.0
	var box: Rect2 = _make_room(want)
	grab_box = box
	draw_set_transform(box.get_center(), 0.0, Vector2.ONE * 0.8)
	_draw_icon(item["action"], Vector2(-iw * 0.5, 0.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if fill >= 0.0:
		var bar: Rect2 = Rect2(box.position.x, box.end.y - 2.0, box.size.x, 4.0)
		_round_box(bar, Color("3b3346"), 2)
		_round_box(Rect2(bar.position, Vector2(bar.size.x * clampf(fill, 0.0, 1.0), bar.size.y)), Color("e6b85c"), 2)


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
			_round_box(Rect2(start, box.end.y - 8.0, (x - start) * clampf(p.progress, 0.0, 1.0), 5), Color("e9b84e"), 2)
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
	"scrap": "Scrap", "pipe": "Pipe", "part": "Repair parts", "boiler": "Boiler", "plans": "Store room plans",
	"drawing": "Ship drawings", "sample": "Air samples", "instrument": "Instruments",
	"tank": "Bigger tank", "propeller": "Brass propeller", "plates": "Hull plates", "crystal": "Amber crystals", "fire_ice": "Fire ice", "diamond": "Diamonds"}


## The inventory screen, in the middle of the screen: three columns for what you're carrying, the stores and the hold.
## Up and down move through the things in the stores you can use, and each of those has a Use button. Plain boxes and
## text for now, so it's easy to restyle later.
func _draw_inventory() -> void:
	var rows: Array[Dictionary] = panel.rows
	var title_size: int = 26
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
	var footer: Array[Array] = [["grab", "use"], ["inventory", "close"]]
	var columns_w: float = hands_w + gap + stores_w + gap + hold_w
	var w: float = maxf(maxf(columns_w, ts.x + APART + _pause_size().x), _hints_width(footer)) + SIDE * 2.0
	var hold_h: float = float(hold_lines.size()) * (line_h + APART) - APART
	var body_h: float = maxf(maxf(line_h, ROW_H * float(rows.size())), hold_h)
	var top_h: float = maxf(ts.y, 44.0)
	var message: Array[String] = []
	if _words_now() != "":
		message = _lines(_words_now(), 16, w - SIDE * 2.0)
	var msg_h: float = float(message.size()) * (_text_size("A", 16).y + APART)
	var h: float = TOP + top_h + APART + head_h + APART + body_h + APART + msg_h + 34.0 + TOP
	var screen: Vector2 = get_viewport_rect().size
	var box: Rect2 = Rect2(((screen - Vector2(w, h)) * 0.5).round(), Vector2(w, h))
	boxes.append(box)
	panel.panel_rect = box
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.07, 0.78 if panel.paused else 0.45))
	_panel_frame(box)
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
			draw_rect(row, Color("3a3346"))
			draw_rect(row.grow(1.0), Color("ffd98a"), false, 3.0)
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
			_round_box(b, Color("e9b84e") if i == panel.pick else Color("3b3346"), 8)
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
	_draw_keys(footer, Vector2(box.position.x + SIDE, box.end.y - TOP - 17.0), box)
	if panel.paused:
		var words: String = "Paused"
		var ps: Vector2 = _text_size(words, 22)
		var pb: Rect2 = Rect2(box.get_center().x - ps.x * 0.5 - SIDE, box.position.y - ps.y - TOP * 2.0 - 12.0, ps.x + SIDE * 2.0, ps.y + TOP * 2.0)
		_round_box(pb, Color(0.09, 0.085, 0.11, 0.94), 6)
		_text(words, pb.position + Vector2(SIDE, TOP), 22, Color("e8cf9a"), pb)


## The forge, the build list, a crate or the stores: rows to choose from, then anything else it shows. The game
## keeps running behind it, so it's see-through at the edges.
func _draw_panel() -> void:
	if panel.kind == "inventory":
		_draw_inventory()
		return
	var rows: Array[Dictionary] = panel.rows
	var title_size: int = 26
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
	var footer: Array[Array] = [["grab", "choose"], ["back", "close"]]
	var footer_w: float = _hints_width(footer)
	var message: Array[String] = []
	var w: float = maxf(maxf(maxf(row_w, ts.x + APART + pause_w), maxf(extra.x, footer_w)) + SIDE * 2.0, PANEL_W)
	if _words_now() != "":
		message = _lines(_words_now(), small, w - SIDE * 2.0)
	var msg_h: float = 0.0
	if not message.is_empty():
		msg_h = float(message.size()) * _text_size("A", small).y + float(message.size() - 1) * APART + APART
	var h: float = TOP + maxf(ts.y, 44.0) + APART + ROW_H * float(rows.size()) + (APART + extra.y if extra.y > 0.0 else 0.0) + msg_h + APART + 34.0 + TOP
	var box: Rect2 = _panel_place(Vector2(w, h))
	boxes.append(box)
	panel.panel_rect = box
	if panel.paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.07, 0.78))
	_panel_frame(box)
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
			draw_rect(row, Color("3a3346"))
			draw_rect(row.grow(1.0), Color("ffd98a"), false, 3.0)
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
	_draw_keys(footer, Vector2(box.position.x + SIDE, box.end.y - TOP - 17.0), box)
	if panel.paused:
		var words: String = "Paused"
		var ps: Vector2 = _text_size(words, 22)
		var pb: Rect2 = Rect2(box.get_center().x - ps.x * 0.5 - SIDE, box.position.y - ps.y - TOP * 2.0 - 12.0, ps.x + SIDE * 2.0, ps.y + TOP * 2.0)
		boxes.append(grab_avoid)
		pb = _make_room(pb)
		boxes.erase(grab_avoid)
		_round_box(pb, Color(0.09, 0.085, 0.11, 0.94), 6)
		_text(words, pb.position + Vector2(SIDE, TOP), 22, Color("e8cf9a"), pb)


## Where a panel goes: beside the machine it's for, level with it, on the side away from you. If you're standing on
## that side, it goes past you. It never covers you or anything else on the screen, and it stays on the screen.
## Every menu opens in the same place: down the right-hand side, its title always at the same height, so you
## always know where to look. (They used to open beside whatever you'd used, which moved them all over the screen.)
func _panel_place(s: Vector2) -> Rect2:
	var top: float = minf(PANEL_TOP, size.y - s.y - 8.0)
	return Rect2(Vector2(size.x - s.x - 24.0, maxf(top, 8.0)), s)


const PANEL_TOP := 270.0


func _panel_place_beside(s: Vector2) -> Rect2:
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
			return Vector2(maxf(w, 360.0), maxf(1.0, float(kinds.size())) * 46.0)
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
	return ""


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


## The same, in the words every full screen uses: "E: choose     Esc: close".
func _draw_keys(hints: Array[Array], left_mid: Vector2, box: Rect2) -> void:
	var bits: PackedStringArray = PackedStringArray()
	for hint: Array in hints:
		bits.append("%s: %s" % [word_for(hint[0]), hint[1]])
	_text("     ".join(bits), left_mid - Vector2(0.0, _text_size("A", 16).y * 0.5), 16, PAPER, box)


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
	_round_box(r, Color("e9b84e") if hover else Color("3b3346"), 10)
	draw_rect(r, Color("e9b84e"), false, 2.0)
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


# --- The title screen and the logbook. Plain panels, like the menu, so a controller moves through them ---

var _title: Control
var _continue_button: Button
var _new_button: Button
var _title_note: Label
var _confirming: bool = false
var _logbook: PanelContainer
var _logbook_text: RichTextLabel
var _logbook_close: Button
## What the logbook says to do next. The game sets it.
var objective: String = ""
## The card pinned on the blueprint wall and how far along it is. It goes under the objective.
var pin: String = ""
const OBJECTIVE_TIME := 9.0
var _objective_key: String = ""
var _objective_open: float = 0.0
var _objective_pinned: bool = false
## The pages you've brought home: {"name", "text"} each.
var log_pages: Array[Dictionary] = []
## The words under the end card: "Carry on" once the voyage goes on, "Start again" in the checks.
var end_carries_on: bool = true
## Whether the end card shows your tank beside the bigger one.
var end_pictures: bool = true


func _box() -> PanelContainer:
	var box: PanelContainer = PanelContainer.new()
	box.visible = false
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style: StyleBox = plate(30.0)
	box.add_theme_stylebox_override("panel", style)
	add_child(box)
	return box


func _label(list: VBoxContainer, text: String, font_size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	list.add_child(l)
	return l


func _build_title() -> void:
	# The whole screen: your ship in the sky behind, the menu at the lower right, the logbook open beside it.
	_title = Control.new()
	_title.visible = false
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_title)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.05, 0.07, 0.12, 0.10)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(shade)
	# Warm motes drifting up past the camera.
	_title_motes = Control.new()
	_title_motes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_motes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_motes.draw.connect(_draw_title_motes)
	_title.add_child(_title_motes)
	var corner: HBoxContainer = HBoxContainer.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.offset_right = -70.0
	corner.offset_bottom = -44.0
	corner.alignment = BoxContainer.ALIGNMENT_END
	corner.add_theme_constant_override("separation", -8)
	_title.add_child(corner)
	# The open logbook, painted, lying tipped a little beside the menu: where you are on the left page, what to
	# do next on the right.
	var book: Control = Control.new()
	book.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	book.custom_minimum_size = BOOK_SIZE
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_child(book)
	var cover: TextureRect = TextureRect.new()
	if ResourceLoader.exists("res://pictures/hud/logbook_open.png"):
		cover.texture = load("res://pictures/hud/logbook_open.png")
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_SCALE
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book.add_child(cover)
	var left: VBoxContainer = _book_page(book, LEFT_PAGE)
	left.add_theme_constant_override("separation", 6)
	_label(left, "Recent log", 21, PAGE_INK)
	_title_where = _label(left, "", 15, PAGE_INK_FADED)
	_title_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var right: VBoxContainer = _book_page(book, RIGHT_PAGE)
	_title_note = _label(right, "", 14, PAGE_INK_FADED)
	_title_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	corner.sort_children.connect(func() -> void:
		book.pivot_offset = book.size * 0.5
		book.rotation = deg_to_rad(-2.5))
	_title_book = book
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 26)
	corner.add_child(column)
	var panel_box: PanelContainer = PanelContainer.new()
	var navy: StyleBox = plate(20.0)
	panel_box.add_theme_stylebox_override("panel", navy)
	column.add_child(panel_box)
	_title_panel = panel_box
	var pages: VBoxContainer = VBoxContainer.new()
	panel_box.add_child(pages)
	_title_main = VBoxContainer.new()
	_title_main.add_theme_constant_override("separation", 2)
	pages.add_child(_title_main)
	_continue_button = _title_button(_title_main, "Continue Voyage", func() -> void:
		_title.visible = false
		continue_chosen.emit())
	_new_button = _title_button(_title_main, "New Expedition", _on_new_pressed)
	_title_button(_title_main, "Settings", func() -> void: show_settings("title"))
	_title_button(_title_main, "Extras", func() -> void: _title_page(_title_extras))
	_title_button(_title_main, "Exit to Sky", func() -> void: get_tree().quit())
	_title_extras = VBoxContainer.new()
	pages.add_child(_title_extras)
	# Credits and licences: who made it, what's borrowed, and the notices the engine's licence asks for. It's long,
	# so it scrolls, with up and down on the keys, the stick or the mouse wheel.
	_title_credits_box = ScrollContainer.new()
	_title_credits_box.custom_minimum_size = Vector2(320, 300)
	_title_credits_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_title_extras.add_child(_title_credits_box)
	# The studio's knot sits at the top of the credits, above the words.
	var credits_column: VBoxContainer = VBoxContainer.new()
	credits_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	credits_column.add_theme_constant_override("separation", 10)
	_title_credits_box.add_child(credits_column)
	if ResourceLoader.exists("res://pictures/brand/studio_logo.png"):
		var studio: TextureRect = TextureRect.new()
		studio.texture = load("res://pictures/brand/studio_logo.png")
		studio.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		studio.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		studio.custom_minimum_size = Vector2(0, 184)
		studio.mouse_filter = Control.MOUSE_FILTER_IGNORE
		credits_column.add_child(studio)
	_title_credits = Label.new()
	_title_credits.add_theme_font_size_override("font_size", 14)
	_title_credits.add_theme_color_override("font_color", PAPER)
	_title_credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_credits.custom_minimum_size = Vector2(300, 0)
	_title_credits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	credits_column.add_child(_title_credits)
	_title_button(_title_extras, "Back", func() -> void: _title_page(_title_main))
	# The game's name, painted, in the open sky above the menu.
	if ResourceLoader.exists("res://pictures/brand/name.png"):
		var name_art: TextureRect = TextureRect.new()
		name_art.texture = load("res://pictures/brand/name.png")
		name_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		name_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		name_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_art.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		name_art.offset_left = -610.0
		name_art.offset_right = -50.0
		name_art.offset_top = 36.0
		name_art.offset_bottom = 233.0
		_title.add_child(name_art)
	var motto: VBoxContainer = VBoxContainer.new()
	column.add_child(motto)
	_label(motto, "Salvage  •  Craft  •  Survive", 17, PAPER)
	# Which build this is, so a playtester can say what they played.
	_label(motto, "Playtest v%s" % ProjectSettings.get_setting("application/config/version", "?"), 13, Color(PAPER, 0.6))


var _title_main: VBoxContainer
var _title_motes: Control
var _title_panel: PanelContainer


func _draw_title_motes() -> void:
	var puff: Texture2D = Ship.soft_puff()
	for i: int in 46:
		var seed: float = float(i) * 12.9898
		var speed: float = 9.0 + fmod(seed * 3.7, 16.0)
		var x: float = fposmod(fmod(seed * 78.233, 1.0) * size.x + _t * speed * 0.9 + sin(_t * 0.4 + seed) * 30.0, size.x + 40.0) - 20.0
		var y: float = size.y + 20.0 - fposmod(fmod(seed * 37.719, 1.0) * size.y + _t * speed, size.y + 40.0)
		var r: float = 2.0 + fmod(seed * 5.3, 3.5)
		var a: float = 0.35 + 0.35 * sin(_t * 1.3 + seed)
		_title_motes.draw_texture_rect(puff, Rect2(Vector2(x, y) - Vector2(r, r) * 2.2, Vector2(r, r) * 4.4), false, Color(1.0, 0.62, 0.30, a * 0.35))
		_title_motes.draw_texture_rect(puff, Rect2(Vector2(x, y) - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.86, 0.62, a))
var _title_extras: VBoxContainer
var _title_book: Control
## Where the voyage got to, on the left-hand page of the logbook.
var _title_where: Label
## The open logbook on the title screen, and where its two pages are, as parts of the picture.
const BOOK_SIZE := Vector2(424, 297)
const LEFT_PAGE := Rect2(0.11, 0.11, 0.34, 0.63)
const RIGHT_PAGE := Rect2(0.545, 0.11, 0.33, 0.63)
const PAGE_INK := Color("3b2a1d")
const PAGE_INK_FADED := Color("4a3628")


## One page of the open logbook: the words sit inside the painted page.
func _book_page(book: Control, part: Rect2) -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.position = BOOK_SIZE * part.position
	page.size = BOOK_SIZE * part.size
	book.add_child(page)
	return page
var _title_credits_box: ScrollContainer
var _title_credits: Label


## The credits are open: up and down scroll them.
func _scroll_credits(dt: float) -> void:
	if _title_credits_box == null or not _title_credits_box.is_visible_in_tree():
		return
	var way: float = Input.get_axis("ui_up", "ui_down")
	if absf(way) > 0.2:
		_title_credits_box.scroll_vertical += int(way * 520.0 * dt)


## Whether the credits screen is showing, what it says and how far down it is. The checks read these.
func credits_open() -> bool:
	return _title_credits_box != null and _title_credits_box.is_visible_in_tree()


func credits_text() -> String:
	return _title_credits.text if _title_credits != null else ""


func credits_scrolled() -> int:
	return _title_credits_box.scroll_vertical if _title_credits_box != null else 0


## A line of the title menu. The one you're on is a pale bar, as in the concept picture.
func _title_button(list: VBoxContainer, text: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(310, 46)
	b.add_theme_font_size_override("font_size", 25)
	b.add_theme_color_override("font_color", PAPER)
	b.add_theme_color_override("font_focus_color", Color("fff9ea"))
	b.add_theme_color_override("font_hover_color", Color("fff9ea"))
	b.mouse_entered.connect(b.grab_focus)
	var plain: StyleBoxFlat = StyleBoxFlat.new()
	plain.bg_color = Color(0, 0, 0, 0)
	plain.border_color = Color(0.61, 0.54, 0.42, 0.35)
	plain.border_width_bottom = 1
	var lit: StyleBox
	if ResourceLoader.exists("res://pictures/hud/button.png"):
		var plank: StyleBoxTexture = StyleBoxTexture.new()
		plank.texture = load("res://pictures/hud/button.png")
		plank.set_texture_margin_all(16.0)
		plank.modulate_color = Color(1.1, 1.05, 0.96)
		lit = plank
	else:
		var flat: StyleBoxFlat = StyleBoxFlat.new()
		flat.bg_color = Color(0.56, 0.54, 0.47, 0.9)
		lit = flat
	for which: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(which, plain)
	b.add_theme_stylebox_override("focus", lit)
	b.pressed.connect(action)
	list.add_child(b)
	return b


func _title_page(which: VBoxContainer) -> void:
	for p: VBoxContainer in [_title_main, _title_extras]:
		p.visible = p == which
	if which == _title_extras:
		# The words are only laid out the first time somebody looks, because there are a lot of them.
		if _title_credits.text == "":
			_title_credits.text = Credits.text()
		_title_credits_box.scroll_vertical = 0
	for c: Node in which.get_children():
		if c is Button and (c as Button).visible:
			(c as Button).grab_focus()
			break




func _on_new_pressed() -> void:
	# Starting again replaces the saved voyage, so it asks first.
	if _continue_button.visible and not _confirming:
		_confirming = true
		_new_button.text = "Replace the saved voyage?"
		return
	_title.visible = false
	new_voyage_chosen.emit()


## Shows the title screen. "saved" is a line about the saved voyage, or "" if there isn't one.
func show_title(saved: String) -> void:
	_confirming = false
	_new_button.text = "New Expedition"
	_continue_button.visible = saved != ""
	_title_where.text = saved.replace("  ·  ", "\n")
	_title_note.text = objective
	_title_book.visible = saved != ""
	_title.visible = true
	_title_page(_title_main)


func is_title_open() -> bool:
	return _title.visible


var _chart: Chart


func _build_logbook() -> void:
	_logbook = _box()
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	_logbook.add_child(list)
	_label(list, "Logbook", 26, Color("ffd98a")).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_chart = Chart.new()
	_chart.visible = false
	list.add_child(_chart)
	_logbook_text = RichTextLabel.new()
	_logbook_text.bbcode_enabled = true
	_logbook_text.custom_minimum_size = Vector2(760, 440)
	_logbook_text.add_theme_font_size_override("normal_font_size", 20)
	_logbook_text.add_theme_font_size_override("bold_font_size", 22)
	_logbook_text.add_theme_color_override("default_color", PAPER)
	_logbook_text.focus_mode = Control.FOCUS_NONE
	list.add_child(_logbook_text)
	_who_button = _button(list, "Who's who", _show_who)
	_who_button.custom_minimum_size = Vector2(760, 50)
	_logbook_close = _button(list, "Close", toggle_logbook)
	_logbook_close.custom_minimum_size = Vector2(760, 50)
	# Up and down scroll the page, so they leave the buttons alone. Right turns to Who's who.
	_logbook_close.focus_neighbor_top = _logbook_close.get_path()
	_who_button.focus_neighbor_top = _who_button.get_path()
	_who = Who.new()
	_who.visible = false
	add_child(_who)
	_who.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_who.closed.connect(func() -> void:
		_who.visible = false
		_fill_who_button()
		_logbook_close.grab_focus())
	forget_talks()


const People := preload("res://people.gd")
const Who := preload("res://who.gd")
var _who_button: Button


func _show_who() -> void:
	_who.left_word = word_for("left_right")
	_who.up_word = word_for("up_down")
	_who.back_word = word_for("back")
	_who.open()


func _fill_who_button() -> void:
	_who_button.text = "Who's who" + (" (something new)" if not _who.fresh.is_empty() else "")


## Opens or shuts the logbook. The game stops while you read. Up and down scroll it.
## The rafts' job board. The game stops behind it.
var board: Board = null
signal job_handed_in(key: String)
signal jobs_asked
signal job_taken(key: String)


func show_jobs(at_raft: bool, raft: String = "") -> void:
	if board == null:
		board = Board.new()
		board.wallet = wallet
		add_child(board)
		board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		board.handed_in.connect(func(key: String) -> void: job_handed_in.emit(key))
		board.taken.connect(func(key: String) -> void: job_taken.emit(key))
		board.closed.connect(close_jobs)
	board.flight = flight
	board.at_raft = at_raft
	board.raft = raft
	board.note = ""
	board.pick = 0
	board.ok_word = word_for("grab")
	board.back_word = word_for("back")
	board.visible = true
	get_tree().paused = true


signal jobs_closed


func close_jobs() -> void:
	if board != null:
		board.visible = false
	get_tree().paused = false
	jobs_closed.emit()


## The shipwright's counter and her build menu. The game stops behind it.
var yard: Yard = null
signal yard_chosen(what: String)


## The counter's list: rows of {"title", "words", "ready", "do", "why"}. With "plans" set, the build menu for that ship.
func show_yard(line: String, rows: Array[Dictionary], plans: int = 0, needs: Array = []) -> void:
	if yard == null:
		yard = Yard.new()
		yard.wallet = wallet
		add_child(yard)
		yard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		yard.chosen.connect(func(what: String) -> void: yard_chosen.emit(what))
		yard.closed.connect(close_yard)
	# Once you've done something at a counter you're still pointing at it, so you can do it again.
	var on: String = String(yard.rows[yard.pick]["do"]) if yard.visible and yard.pick < yard.rows.size() else ""
	yard.flight = flight
	yard.line = line
	yard.rows = rows
	yard.plans = 0
	yard.note = ""
	yard.pick = maxi(0, rows.find_custom(func(row: Dictionary) -> bool: return row["do"] == on))
	if plans > 0:
		yard.show_plans(plans, needs)
	yard.ok_word = word_for("grab")
	yard.back_word = word_for("back")
	yard.visible = true
	get_tree().paused = true


func close_yard() -> void:
	if yard != null:
		yard.visible = false
	get_tree().paused = false


## The building screen: where a room goes on the ship you built, and the yard where you can change all of her.
const Fitter := preload("res://fitter.gd")
var fitter: Fitter = null
signal ship_changed(layout: RefCounted, bill: Dictionary)


func show_fitter(design: RefCounted, crated: Array[String] = [], room: String = "") -> void:
	if fitter == null:
		fitter = Fitter.new()
		add_child(fitter)
		fitter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fitter.finished.connect(func(layout: RefCounted, bill: Dictionary) -> void:
			close_fitter()
			ship_changed.emit(layout, bill))
		fitter.closed.connect(close_fitter)
	fitter.crowns = flight.money
	fitter.debt = flight.debt
	fitter.scrap = flight.stores.count["scrap"]
	fitter.ok_word = word_for("grab")
	fitter.back_word = word_for("back")
	fitter.open(design, crated, room)
	get_tree().paused = true


func close_fitter() -> void:
	if fitter != null:
		fitter.visible = false
	get_tree().paused = false


## The screen for using a room on the ship you built. The game stops behind it.
const RoomScreen := preload("res://room_screen.gd")
var room_screen: RoomScreen = null
signal room_chosen(what: String)


## "room" is such as "map_d", and "rows" are what you can do there, the same as the yard's. "note" is what just happened.
func show_room(room: String, title: String, line: String, now: Dictionary, rows: Array[Dictionary], note: String = "") -> void:
	if room_screen == null:
		room_screen = RoomScreen.new()
		add_child(room_screen)
		room_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		room_screen.chosen.connect(func(what: String) -> void: room_chosen.emit(what))
		room_screen.closed.connect(close_room)
	var same: bool = room_screen.visible and room_screen.room == room
	room_screen.pick = clampi(room_screen.pick, 0, maxi(0, rows.size() - 1)) if same else 0
	room_screen.flight = flight
	room_screen.room = room
	room_screen.title = title
	room_screen.line = line
	room_screen.now = now
	room_screen.rows = rows
	room_screen.note = note
	room_screen.chart.ship = Vector2(flight.x, flight.height)
	room_screen.ok_word = word_for("grab")
	room_screen.back_word = word_for("back")
	room_screen.visible = true
	get_tree().paused = true


func close_room() -> void:
	if room_screen != null:
		room_screen.visible = false
	get_tree().paused = false


## The blueprint wall at the forge. The game stops behind it.
var wall: Wall = null
signal blueprint_worked(key: String)


func show_wall() -> void:
	if wall == null:
		wall = Wall.new()
		add_child(wall)
		wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wall.worked.connect(func(key: String) -> void: blueprint_worked.emit(key))
		wall.closed.connect(close_wall)
	wall.flight = flight
	wall.note = ""
	wall.ok_word = word_for("grab")
	wall.back_word = word_for("back")
	wall.visible = true
	get_tree().paused = true


func close_wall() -> void:
	if wall != null:
		wall.visible = false
	get_tree().paused = false


func toggle_logbook() -> void:
	_logbook.visible = not _logbook.visible
	get_tree().paused = _logbook.visible
	if not _logbook.visible:
		return
	_chart.visible = flight != null and flight.chart_built
	_logbook_text.custom_minimum_size.y = 220.0 if _chart.visible else 400.0
	_fill_who_button()
	if _chart.visible:
		_chart.ship = Vector2(flight.x, flight.height)
		_chart.queue_redraw()
	var text: String = "[b]Now[/b]\n%s\n" % objective
	if not said.is_empty():
		# Whatever the robot said, or would have if it weren't muted, newest first.
		text += "\n[b]What you've been told lately[/b]\n"
		for i: int in range(said.size() - 1, maxi(-1, said.size() - 7), -1):
			text += "[color=#e8dcc4]%s[/color]\n" % said[i]
	if log_pages.is_empty():
		text += "\n[color=#cfc3b4]Pages you bring home from wrecks are kept here.[/color]"
	for p: Dictionary in log_pages:
		text += "\n[b]%s[/b]\n[color=#e8dcc4]%s[/color]\n" % [p["name"], p["text"]]
	_logbook_text.text = text
	_logbook_text.scroll_to_line(0)
	_logbook_close.grab_focus()


func is_logbook_open() -> bool:
	return _logbook.visible


## Shows a new ship's name, big, for a few seconds: the moment she's built.
func christen(ship_name: String, under: String) -> void:
	_christen = ship_name
	_christen_under = under
	_christen_age = 0.0
	_flash = 1.0
	# Nothing else over her for these few seconds: the stores list and the last message step aside.
	_stores_left = 0.0
	_message_left = 0.0


func _draw_christen() -> void:
	var a: float = clampf(_christen_age / 0.9, 0.0, 1.0) * clampf((CHRISTEN_TIME - _christen_age) / 1.2, 0.0, 1.0)
	var mid: Vector2 = Vector2(size.x * 0.5, size.y * 0.3)
	var big: int = 54
	var w: float = _font.get_string_size(_christen, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var uw: float = _font.get_string_size(_christen_under, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var half: float = maxf(w, uw) * 0.5 + 46.0
	# A soft dark band so the name reads over any sky, widening as it comes in.
	var open: float = clampf(_christen_age / 0.7, 0.0, 1.0)
	draw_rect(Rect2(mid.x - half * open, mid.y - 58.0, half * 2.0 * open, 112.0), Color(0.06, 0.05, 0.09, 0.62 * a))
	draw_rect(Rect2(mid.x - half * open, mid.y - 58.0, half * 2.0 * open, 2.0), Color(0.95, 0.76, 0.35, 0.9 * a))
	draw_rect(Rect2(mid.x - half * open, mid.y + 52.0, half * 2.0 * open, 2.0), Color(0.95, 0.76, 0.35, 0.9 * a))
	draw_string(_font, Vector2(mid.x - w * 0.5 + 2.0, mid.y + 12.0), _christen, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(0.1, 0.06, 0.05, 0.8 * a))
	draw_string(_font, Vector2(mid.x - w * 0.5, mid.y + 10.0), _christen, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(1.0, 0.93, 0.78, a))
	draw_string(_font, Vector2(mid.x - uw * 0.5, mid.y + 40.0), _christen_under, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.8, 0.5, a))


func _process_logbook(dt: float) -> void:
	if not _logbook.visible:
		return
	var bar: VScrollBar = _logbook_text.get_v_scroll_bar()
	bar.value += Input.get_axis("climb_up", "climb_down") * 600.0 * dt


func close_end() -> void:
	_end_title = ""
	end_closed.emit()


func end_age() -> float:
	return _end_age
