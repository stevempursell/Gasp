extends Node
## A small panel beside a machine with real settings: the forge and the stores, and the build list beside you. The
## game keeps running. Up and down move through it, confirm or a click chooses, and the use key, Esc or B closes it.
## Walking left or right closes it too, because you've walked away. The pause button in its corner stops the game
## until it's pressed again. It works with the mouse, the keyboard and a controller.
##
## This only keeps track of the panel and reads the controls. hud.gd draws it, and hands.gd decides what each
## choice does.

## Somebody chose a row. "kind" is which menu, and "key" is the row.
signal chosen(kind: String, key: String)
## The menu closed, by back, by choosing "Close", or because the game closed it.
signal closed(kind: String)

## Which menu is open: "forge", "build", "stores" or "inventory". "" when none is.
var kind: String = ""
var title: String = ""
## Each row: {"key", "name", "picture", "needs", "makes", "ready", "note", "skip"}. Only "key" and "name" are needed.
## Rows with "skip" are only shown: up and down pass over them.
var rows: Array[Dictionary] = []
var pick: int = 0
## Anything else the panel shows. The inventory screen has "hands" (what you're carrying) and "hold" (a line for each
## crate in the hold).
var info: Dictionary = {}
## The game's stopped behind the menu.
var paused: bool = false
## Where hud.gd drew each row, and the pause button, so the mouse can use them.
var row_rects: Array[Rect2] = []
var pause_rect: Rect2 = Rect2()
var panel_rect: Rect2 = Rect2()

## Ignores the controls for a moment after it opens, so the press that opened it doesn't also choose or close.
var _ignore: float = 0.0
var _repeat: float = 0.0
var _held_way: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_open() -> bool:
	return kind != ""


func open(new_kind: String, new_title: String, new_rows: Array[Dictionary], keep_pick: bool = false) -> void:
	var was: String = kind
	kind = new_kind
	title = new_title
	rows = new_rows
	if not keep_pick or was != new_kind:
		pick = 0
		# Start on the first row you can use.
		for i: int in rows.size():
			if rows[i].get("ready", true) and not rows[i].get("skip", false):
				pick = i
				break
	pick = clampi(pick, 0, rows.size() - 1)
	if was != new_kind:
		_ignore = 0.15
		_held_way = 0


## Changes the rows without moving the highlight, such as when there's less scrap after making something.
func refresh(new_rows: Array[Dictionary]) -> void:
	rows = new_rows
	pick = clampi(pick, 0, rows.size() - 1)


func close() -> void:
	if kind == "":
		return
	var was: String = kind
	kind = ""
	rows = []
	row_rects.clear()
	pause_rect = Rect2()
	panel_rect = Rect2()
	set_paused(false)
	closed.emit(was)


func set_paused(on: bool) -> void:
	if paused == on:
		return
	paused = on
	get_tree().paused = on


func _choose() -> void:
	if pick < 0 or pick >= rows.size():
		return
	var key: String = rows[pick]["key"]
	if key == "close":
		close()
		return
	chosen.emit(kind, key)


func _move(way: int) -> void:
	if rows.is_empty():
		return
	for i: int in rows.size():
		pick = wrapi(pick + way, 0, rows.size())
		if not rows[pick].get("skip", false):
			return


# --- The controls ---

func _process(dt: float) -> void:
	if kind == "":
		return
	var real: float = dt / maxf(0.01, Engine.time_scale)
	_ignore = maxf(0.0, _ignore - real)
	# Hold a direction and it keeps going, a little quicker after the first step.
	var v: float = Input.get_axis("climb_up", "climb_down") + Input.get_axis("ui_up", "ui_down")
	# Left and right walk away from it instead, which closes it.
	var way: int = 0
	if absf(v) > 0.5:
		way = 1 if v > 0.0 else -1
	if way == 0 or _ignore > 0.0:
		_held_way = 0
		return
	if way != _held_way:
		_held_way = way
		_repeat = 0.32
		_move(way)
		return
	_repeat -= real
	if _repeat <= 0.0:
		_repeat = 0.14
		_move(way)


## Buttons and the mouse. This runs before the screen's own controls, so back never opens the game's menu too.
func _input(event: InputEvent) -> void:
	if kind == "":
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse != null:
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			if pause_rect.has_point(mouse.position):
				set_paused(not paused)
			else:
				for i: int in row_rects.size():
					if row_rects[i].has_point(mouse.position):
						pick = i
						_choose()
						break
			get_viewport().set_input_as_handled()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		for i: int in row_rects.size():
			if row_rects[i].has_point(motion.position):
				pick = i
		return
	if event.is_echo():
		return
	var handled: bool = true
	if event.is_action_pressed("pause"):
		set_paused(not paused)
	elif _ignore > 0.0:
		handled = event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel")
	elif event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		_choose()
	elif event.is_action_pressed("grab") or event.is_action_pressed("inventory") or event.is_action_pressed("build") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
		close()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
