extends Node2D
## A grey-box test of building a ship on a grid (the "fully modular ships" proposal, stage 2). Two halves:
## the drydock, where you arrange rooms, ladders and the balloon and see what the layout will do; and a
## 75-second storm, the same one every time, where you find out whether the layout holds up when you're the
## only crew. Nothing here is the playable ship's code or art.
##
## Run with "--check" after "--" to run the rules' checks without a window.

const Grid := preload("res://grid.gd")

const C := Grid.CELL
const INK := Color("1d1722")
const PAPER := Color("e6d6ae")
const HULL := Color("4a3a36")
const BARE := Color("2c2428")
const GOOD := Color("b8e6b0")
const BAD := Color("e8907a")
const GOLD := Color("ffd98a")
const HELM_X := -55.0
const STORM_SECONDS := 75.0
const WALK := 230.0
const CLIMB := 150.0
const MEND_SECONDS := 1.5

var grid := Grid.new()
var font: Font
var mode: String = "dock"            # "dock", "storm" or "after"
# --- The drydock ---
var dock: Array[String] = []         # Rooms not fitted yet.
var held: String = ""
var on_dock: bool = false            # The cursor is on the dock's row, not on the ship.
var cur: Vector2i = Vector2i(0, 0)
var dock_i: int = 0
# --- The storm ---
var t: float = 0.0
var rng := RandomNumberGenerator.new()
var next_strike: float = 0.0
var broken: Dictionary[Vector2i, bool] = {}
var flash: Dictionary = {}           # The last strike: {"cell", "side", "age"}.
var heat: float = 100.0
var air: float = 100.0
var off_course: float = 0.0          # Seconds spent away from the wheel.
var drift: float = 0.0
var level: int = -1                  # Where you are: -1 is the deck, else the row.
var px: float = HELM_X
var climbing: bool = false
var climb_to: int = -1
var py: float = 0.0
var mend: float = 0.0
var crate_clock: float = 0.0
var hits: int = 0
var mended: int = 0
var crates_at_start: int = 0
var lean_now: float = 0.0
var runs: Array[String] = []
var storm_seed: int = 7
var last_crates: int = 0
# --- The robot (see "--robot" at the bottom): it plays in your place by setting these. ---
var botting: bool = false
var bot_leaves_wheel: bool = true
var bot_dir: float = 0.0
var bot_up: float = 0.0
var bot_hold: bool = false


func _ready() -> void:
	font = ThemeDB.fallback_font
	_start_frame(0)
	if OS.get_cmdline_user_args().has("--check"):
		_check()
		get_tree().quit()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--robot="):
			_robot(arg.trim_prefix("--robot="))
			get_tree().quit()
	# "--shot=<file>" saves a picture of the drydock and quits; with "--storm" as well, of the storm 14 seconds in.
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot = arg.trim_prefix("--shot=")
			if OS.get_cmdline_user_args().has("--storm"):
				_begin_storm()


func _start_frame(i: int) -> void:
	grid.frame = i
	grid.clear()
	# A first layout that works but isn't clever, so there's something to improve.
	var start: Array[String] = ["tank", "cargo", "boiler", "cargo", "filter", "forge"]
	var cells: Array = grid.cells()
	for k: int in cells.size():
		if k < start.size():
			grid.put(cells[k], start[k])
	dock.clear()
	dock.append_array(["tank", "map"])
	if cells.size() < start.size():
		dock.append_array(["filter", "forge"])
	# A ladder down from the deck, and one in the first room of each row below, so she starts fit to launch.
	var rows_done: Dictionary[int, bool] = {}
	for c: Vector2i in cells:
		if not rows_done.has(c.y):
			rows_done[c.y] = true
			grid.ladders[c] = true
	held = ""; on_dock = false; cur = cells[0]; dock_i = 0


# --- Input ---

func _pressed(event: InputEvent, keys: Array, pads: Array) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		return keys.has(event.physical_keycode)
	if event is InputEventJoypadButton and event.pressed:
		return pads.has(event.button_index)
	return false


func _unhandled_input(event: InputEvent) -> void:
	if mode == "after":
		if _pressed(event, [KEY_SPACE, KEY_ENTER, KEY_R, KEY_ESCAPE], [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START]):
			mode = "dock"
			queue_redraw()
		return
	if mode == "storm":
		if _pressed(event, [KEY_ESCAPE], [JOY_BUTTON_START]):
			_end_storm()
		return
	var move := Vector2i.ZERO
	if _pressed(event, [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT]): move = Vector2i.LEFT
	if _pressed(event, [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT]): move = Vector2i.RIGHT
	if _pressed(event, [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP]): move = Vector2i.UP
	if _pressed(event, [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN]): move = Vector2i.DOWN
	if move != Vector2i.ZERO:
		_move_cursor(move)
	elif _pressed(event, [KEY_SPACE], [JOY_BUTTON_A]):
		_pick_or_place()
	elif _pressed(event, [KEY_L], [JOY_BUTTON_X]):
		if not on_dock:
			grid.ladders[cur] = not grid.ladders.get(cur, false)
	elif _pressed(event, [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER]):
		grid.balloon = maxf(0.0, grid.balloon - 0.5)
	elif _pressed(event, [KEY_E], [JOY_BUTTON_RIGHT_SHOULDER]):
		grid.balloon = minf(grid.columns() - 1.0, grid.balloon + 0.5)
	elif _pressed(event, [KEY_TAB], [JOY_BUTTON_Y]):
		_start_frame((grid.frame + 1) % Grid.FRAMES.size())
	elif _pressed(event, [KEY_ENTER], [JOY_BUTTON_START]):
		if grid.problems().is_empty() and held == "":
			_begin_storm()
	queue_redraw()


func _move_cursor(d: Vector2i) -> void:
	if on_dock:
		if d.y < 0:
			on_dock = false
		elif d.x != 0 and not dock.is_empty():
			dock_i = posmod(dock_i + d.x, dock.size())
		return
	var to: Vector2i = cur + d
	if grid.has_cell(to):
		cur = to
	elif d.y > 0:
		on_dock = true
		dock_i = clampi(dock_i, 0, maxi(0, dock.size() - 1))
	elif d.x != 0:
		# Step along the row past a gap, if there's a cell further on.
		for k: int in range(2, 6):
			if grid.has_cell(cur + d * k):
				cur += d * k
				return


func _pick_or_place() -> void:
	if on_dock:
		if held != "":
			dock.append(held); held = ""
		elif not dock.is_empty():
			held = dock[dock_i]
			dock.remove_at(dock_i)
			dock_i = clampi(dock_i, 0, maxi(0, dock.size() - 1))
		return
	var there: String = grid.room_at(cur)
	grid.put(cur, held)
	held = there


# --- The storm ---

func _begin_storm() -> void:
	mode = "storm"
	t = 0.0
	rng.seed = storm_seed             # The same storm every time, so two layouts can be compared.
	next_strike = 5.0
	broken.clear(); flash = {}
	heat = 100.0; air = 100.0; off_course = 0.0; drift = 0.0
	level = -1; px = HELM_X; climbing = false; py = 0.0; mend = 0.0; crate_clock = 0.0
	hits = 0; mended = 0
	crates_at_start = _crates()
	for c: Vector2i in grid.cells():
		if grid.room_at(c) == "tank":
			grid.fill[c] = 1.0
	lean_now = grid.lean()


func _crates() -> int:
	var n: int = 0
	for c: Vector2i in grid.crates:
		n += grid.crates[c]
	return n


func _end_storm() -> void:
	mode = "after"
	last_crates = _crates()
	var line: String = "%s: heat %d, air %d, crates %d of %d, %d s off the wheel, %d of %d mended" % [
		_layout_word(), int(heat), int(air), _crates(), crates_at_start, int(off_course), mended, hits]
	runs.push_front(line)
	if runs.size() > 4:
		runs.pop_back()
	# Put back what the storm took, so the drydock shows the layout as built.
	for c: Vector2i in grid.cells():
		if grid.room_at(c) == "tank":
			grid.fill[c] = 1.0
		if grid.room_at(c) == "cargo":
			grid.crates[c] = 3
	queue_redraw()


## A short word for a layout: a letter a cell, row by row (G is the forge, F the filter).
func _layout_word() -> String:
	var s: String = ""
	for c: Vector2i in grid.cells():
		var r: String = grid.room_at(c)
		s += "-" if r == "" else {"boiler": "B", "tank": "T", "cargo": "C", "forge": "G", "filter": "F", "map": "M"}[r]
	return s


func _cell_under() -> Vector2i:
	return Vector2i(int(floor(px / C.x)), level)


func _ladder_x(c: Vector2i) -> float:
	return c.x * C.x + 90.0


func _floor_y(lv: int) -> float:
	return 0.0 if lv < 0 else (lv + 1) * C.y


var _shot: String = ""
var _frames: int = 0


func _process(dt: float) -> void:
	_frames += 1
	if _shot != "" and ((mode == "dock" and _frames > 5) or t > 14.0):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shot)
		get_tree().quit()
		return
	if mode != "storm":
		return
	_storm_step(dt)
	queue_redraw()


## One step of the storm: strikes, you, what broken rooms cost, and her course and lean.
func _storm_step(dt: float) -> void:
	t += dt
	_step_strikes(dt)
	_step_player(dt)
	# What broken rooms cost, every second they stay broken.
	crate_clock += dt
	for c: Vector2i in broken:
		match grid.room_at(c):
			"boiler":
				heat -= 2.2 * dt
			"tank":
				heat -= 1.2 * dt
				grid.fill[c] = maxf(0.0, grid.fill.get(c, 0.0) - 0.06 * dt)   # It leaks, so her balance shifts too.
			"filter":
				air -= 1.8 * dt
			"cargo":
				if crate_clock >= 4.0 and grid.crates.get(c, 0) > 0:
					grid.crates[c] -= 1
	if crate_clock >= 4.0:
		crate_clock = 0.0
	heat = maxf(0.0, heat); air = maxf(0.0, air)
	var at_wheel: bool = level < 0 and not climbing and absf(px - HELM_X) < 34.0
	if at_wheel:
		drift = maxf(0.0, drift - 2.0 * dt)
	else:
		off_course += dt
		drift = minf(100.0, drift + 1.6 * dt)
	lean_now = lerpf(lean_now, grid.lean() + sin(t * 2.1) * 1.5, minf(1.0, dt * 2.0))
	if flash.has("age"):
		flash["age"] += dt
	if t >= STORM_SECONDS:
		_end_storm()


func _step_strikes(_dt: float) -> void:
	if t < next_strike:
		return
	next_strike = t + rng.randf_range(5.0, 8.0)
	var faces: Array = grid.faces()
	var face: Array = faces[rng.randi() % faces.size()]
	var c: Vector2i = face[0]
	flash = {"cell": c, "side": face[1], "age": 0.0}
	if grid.room_at(c) != "" and not broken.has(c):
		broken[c] = true
		hits += 1


func _step_player(dt: float) -> void:
	var dir: float = Input.get_axis(&"ui_left", &"ui_right")
	var up: float = Input.get_axis(&"ui_up", &"ui_down")
	if Input.is_physical_key_pressed(KEY_A): dir = -1.0
	if Input.is_physical_key_pressed(KEY_D): dir = 1.0
	if Input.is_physical_key_pressed(KEY_W): up = -1.0
	if Input.is_physical_key_pressed(KEY_S): up = 1.0
	if botting:
		dir = bot_dir; up = bot_up
	if climbing:
		var goal: float = _floor_y(climb_to)
		py = move_toward(py, goal, CLIMB * dt)
		if is_equal_approx(py, goal):
			level = climb_to
			climbing = false
		return
	py = _floor_y(level)
	# Walking uphill on a leaning deck is slower, as it is in the game.
	var slope: float = 1.0 - signf(dir) * (lean_now / Grid.MAX_LEAN) * -0.35
	var to: float = px + dir * WALK * clampf(slope, 0.5, 1.3) * dt
	if level < 0:
		px = clampf(to, -100.0, grid.columns() * C.x + 100.0)
	elif grid.has_cell(Vector2i(int(floor((to + signf(dir) * 10.0) / C.x)), level)):
		px = to
	# Ladders: up from the room you're in if it has one, down into a room below that has one.
	if up < -0.5 and level >= 0:
		var c: Vector2i = _cell_under()
		if grid.ladders.get(c, false) and absf(px - _ladder_x(c)) < 26.0:
			px = _ladder_x(c); climbing = true; climb_to = level - 1; mend = 0.0
	elif up > 0.5:
		var below := Vector2i(int(floor(px / C.x)), level + 1)
		if grid.ladders.get(below, false) and absf(px - _ladder_x(below)) < 26.0:
			px = _ladder_x(below); climbing = true; climb_to = level + 1; mend = 0.0
	# Mending: hold the use key in a broken room.
	var here: Vector2i = _cell_under()
	var holding: bool = Input.is_action_pressed(&"ui_accept") or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_F) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	if botting:
		holding = bot_hold
	if level >= 0 and broken.has(here) and holding:
		mend += dt
		if mend >= MEND_SECONDS:
			broken.erase(here)
			mended += 1
			mend = 0.0
	else:
		mend = 0.0


# --- Drawing ---

func _text(at: Vector2, s: String, size: int = 16, col: Color = PAPER) -> void:
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _ship_origin() -> Vector2:
	return Vector2(640.0 - grid.columns() * C.x * 0.5, 300.0)


func _cell_rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c) * C, C)


func _draw_ship(lean_deg: float, ghost: bool) -> void:
	var o: Vector2 = _ship_origin()
	var pivot := Vector2(grid.columns() * C.x * 0.5, 0.0)
	draw_set_transform(o + pivot, deg_to_rad(lean_deg), Vector2.ONE)
	var off: Vector2 = -pivot
	var wide: float = grid.columns() * C.x
	if ghost:
		# Just her outline, where she'll settle.
		draw_line(off + Vector2(-110, 0), off + Vector2(wide + 110, 0), Color(GOLD, 0.7), 3.0)
		for c: Vector2i in grid.cells():
			draw_rect(Rect2(_cell_rect(c).position + off, C), Color(GOLD, 0.35), false, 2.0)
		draw_set_transform(Vector2.ZERO)
		return
	# The deck, the wheel and the balloon's line.
	draw_rect(Rect2(off + Vector2(-110, -8), Vector2(wide + 220, 12)), HULL)
	draw_circle(off + Vector2(HELM_X, -34), 20.0, HULL, false, 5.0)
	_text(off + Vector2(HELM_X - 22, -62), "wheel", 13)
	var bx: float = (grid.balloon + 0.5) * C.x
	draw_line(off + Vector2(bx, 0), off + Vector2(bx, -150), PAPER, 2.0)
	draw_circle(off + Vector2(bx, -205), 58.0, Color(PAPER, 0.25))
	draw_circle(off + Vector2(bx, -205), 58.0, PAPER, false, 2.0)
	_text(off + Vector2(bx - 28, -200), "balloon", 14)
	var reach: Dictionary[Vector2i, int] = grid.steps()
	for c: Vector2i in grid.cells():
		var r: Rect2 = Rect2(_cell_rect(c).position + off, C)
		var room: String = grid.room_at(c)
		var col: Color = BARE if room == "" else Color(Grid.ROOMS[room]["colour"])
		if broken.has(c):
			col = col.lerp(BAD, 0.55 + 0.25 * sin(t * 9.0))
		draw_rect(r.grow(-3), col)
		draw_rect(r, INK, false, 3.0)
		if room != "":
			_text(r.position + Vector2(10, 24), String(Grid.ROOMS[room]["name"]), 16, INK)
			if grid.fill.has(c):
				draw_rect(Rect2(r.position + Vector2(12, 34), Vector2(60.0 * grid.fill[c], 8)), INK)
			for k: int in grid.crates.get(c, 0):
				draw_rect(Rect2(r.position + Vector2(12 + k * 20, 34), Vector2(16, 16)), INK, false, 2.0)
			if room == "filter" and not grid.filter_joined(c):
				_text(r.position + Vector2(10, 62), "not joined", 13, INK)
		if broken.has(c):
			_text(r.position + Vector2(10, 84), "BROKEN: hold Space", 12, INK)
		# The weather's side: a heavy line on every face it can hit.
		for side: String in grid.exposed(c):
			var a: Vector2 = r.position; var b: Vector2 = r.position + Vector2(0, C.y)
			if side == "right": a = r.position + Vector2(C.x, 0); b = r.end
			if side == "bottom": a = r.position + Vector2(0, C.y); b = r.end
			draw_line(a, b, Color("7fb8d8"), 5.0)
		if grid.ladders.get(c, false):
			var lx: float = r.position.x + 90.0
			for sx: float in [-9.0, 9.0]:
				draw_line(Vector2(lx + sx, r.position.y - 6), Vector2(lx + sx, r.end.y - 4), PAPER, 2.0)
			for k: int in 6:
				draw_line(Vector2(lx - 9, r.position.y + 8 + k * 16), Vector2(lx + 9, r.position.y + 8 + k * 16), PAPER, 2.0)
		if mode == "dock":
			if room != "" and not reach.has(c):
				draw_line(r.position + Vector2(20, 40), r.end - Vector2(20, 12), BAD, 5.0)
				draw_line(r.position + Vector2(C.x - 20, 40), r.position + Vector2(20, C.y - 12), BAD, 5.0)
			elif reach.has(c):
				_text(r.position + Vector2(10, C.y - 10), "%d from the deck" % reach[c], 12, INK)
	if flash.has("age") and float(flash["age"]) < 0.6:
		var fr: Rect2 = Rect2(_cell_rect(flash["cell"]).position + off, C)
		draw_rect(fr.grow(8), Color(1, 1, 1, 0.8 - float(flash["age"])), false, 8.0)
	if mode == "storm":
		draw_rect(Rect2(off + Vector2(px - 8, py - 44), Vector2(16, 44)), GOLD)
		if mend > 0.0:
			draw_rect(Rect2(off + Vector2(px - 20, py - 58), Vector2(40.0 * mend / MEND_SECONDS, 6)), GOOD)
	elif mode == "dock" and not on_dock:
		var cr: Rect2 = Rect2(_cell_rect(cur).position + off, C)
		draw_rect(cr.grow(5), GOLD, false, 4.0)
		if held != "":
			_text(cr.position + Vector2(8, -10), "holding: " + String(Grid.ROOMS[held]["name"]), 15, GOLD)
	draw_set_transform(Vector2.ZERO)


func _bar(at: Vector2, label: String, v: float, col: Color) -> void:
	_text(at, label, 15)
	draw_rect(Rect2(at + Vector2(110, -13), Vector2(200, 14)), INK)
	draw_rect(Rect2(at + Vector2(110, -13), Vector2(2.0 * clampf(v, 0.0, 100.0), 14)), col)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 800), Color("3d4f66") if mode == "dock" else Color("2a3140"))
	if mode == "dock":
		_draw_ship(grid.lean(), true)
		_draw_ship(0.0, false)
		_text(Vector2(24, 34), "Drydock: " + String(Grid.FRAMES[grid.frame]["name"]), 22)
		_text(Vector2(24, 60), "Arrows move. Space picks up or puts down. L ladder. Q and E move the balloon. Tab next frame. Enter launches.", 14)
		_text(Vector2(24, 80), "The blue edges face the weather. The gold outline is how she'll lean.", 14)
		var w: float = grid.weight(); var lift: float = float(Grid.FRAMES[grid.frame]["lift"])
		_bar(Vector2(900, 120), "Weight", 100.0 * w / lift, BAD if w > lift else GOOD)
		_text(Vector2(900, 144), "against what her balloon lifts", 12)
		# The dock: rooms not fitted.
		_text(Vector2(24, 640), "On the dock:", 16)
		for i: int in dock.size():
			var r := Rect2(150 + i * 120, 610, 110, 50)
			draw_rect(r, Color(Grid.ROOMS[dock[i]]["colour"]))
			_text(r.position + Vector2(8, 30), String(Grid.ROOMS[dock[i]]["name"]), 15, INK)
			if on_dock and i == dock_i:
				draw_rect(r.grow(5), GOLD, false, 4.0)
		if on_dock and dock.is_empty():
			draw_rect(Rect2(150, 610, 110, 50).grow(5), GOLD, false, 4.0)
		if on_dock and held != "":
			_text(Vector2(150, 600), "holding: " + String(Grid.ROOMS[held]["name"]), 15, GOLD)
		var y: float = 700.0
		var probs: Array[String] = grid.problems()
		for s: String in probs:
			_text(Vector2(24, y), s, 16, BAD); y += 22
		for s: String in grid.warnings():
			_text(Vector2(24, y), s, 16, GOLD); y += 22
		if probs.is_empty():
			_text(Vector2(24, y), "Ready. Press Enter to take her into the storm." if held == "" else "Put the room down before you launch.", 16, GOOD)
		for i: int in runs.size():
			_text(Vector2(700, 700 + i * 20), runs[i], 13, PAPER if i else GOLD)
		return
	_draw_ship(lean_now, false)
	_text(Vector2(24, 34), "Storm: %d s left" % int(maxf(0.0, STORM_SECONDS - t)), 22)
	_text(Vector2(24, 60), "A and D walk. W and S climb at a ladder. Hold Space in a broken room to mend it. Stand at the wheel to hold her course.", 14)
	_bar(Vector2(900, 110), "Heat", heat, Color("ffb347"))
	_bar(Vector2(900, 136), "Air", air, Color("b8d8e6"))
	_bar(Vector2(900, 162), "Off course", drift, BAD)
	_text(Vector2(900, 190), "Crates %d of %d" % [_crates(), crates_at_start], 15)
	if mode == "after":
		draw_rect(Rect2(240, 560, 800, 200), Color(INK, 0.92))
		_text(Vector2(264, 596), "Out of the storm", 22, GOLD)
		for i: int in runs.size():
			_text(Vector2(264, 630 + i * 24), runs[i], 15, GOLD if i == 0 else PAPER)
		_text(Vector2(264, 744), "Press Space to go back to the drydock and try another layout.", 14)


# --- Checks, run without a window: godot --headless --path . -- --check ---

var _checks: int = 0
var _failed: int = 0


func _ok(what: String, good: bool) -> void:
	_checks += 1
	if not good:
		_failed += 1
		print("FAIL ", what)


func _check() -> void:
	var g := Grid.new()
	g.frame = 0; g.clear()
	_ok("an empty ship is level", is_zero_approx(g.lean()))
	g.put(Vector2i(3, 0), "boiler")
	_ok("weight at the bow leans her bow down", g.lean() > 0.5)
	var before: float = g.lean()
	g.balloon = 3.0
	_ok("the balloon over the weight levels her", absf(g.lean()) < absf(before))
	g.balloon = 1.5
	g.put(Vector2i(0, 0), "boiler")
	_ok("the same weight each end balances", absf(g.lean()) < 0.01)
	_ok("an outer cell faces the weather", g.exposed(Vector2i(0, 0)).has("left") and g.exposed(Vector2i(0, 0)).has("bottom"))
	_ok("an inner cell on the top row doesn't", g.exposed(Vector2i(1, 0)).is_empty())
	_ok("the bottom row faces it below and at its end", g.exposed(Vector2i(1, 1)).size() == 2 and g.exposed(Vector2i(1, 1)).has("left") and g.exposed(Vector2i(1, 1)).has("bottom"))
	_ok("with no ladder nothing can be reached", g.steps().is_empty())
	_ok("and she says so", g.problems().size() >= 2)
	g.ladders[Vector2i(0, 0)] = true
	var reach: Dictionary[Vector2i, int] = g.steps()
	_ok("a ladder from the deck reaches the whole top row", reach.size() == 4 and reach[Vector2i(3, 0)] == 4)
	_ok("but not the row below", not reach.has(Vector2i(1, 1)))
	g.ladders[Vector2i(2, 1)] = true
	reach = g.steps()
	_ok("a ladder in a lower room joins its row", reach.has(Vector2i(1, 1)) and reach[Vector2i(2, 1)] == 4)
	_ok("now she can launch", g.problems().is_empty())
	g.put(Vector2i(1, 1), "filter")
	_ok("a filter away from a tank doesn't run", not g.filter_joined(Vector2i(1, 1)))
	g.put(Vector2i(1, 0), "tank")
	_ok("a filter under a tank does", g.filter_joined(Vector2i(1, 1)))
	var full: float = g.lean()
	g.fill[Vector2i(1, 0)] = 0.0
	_ok("a tank emptying shifts her balance", not is_equal_approx(full, g.lean()))
	for c: Vector2i in g.cells():
		g.put(c, "tank")
	_ok("too many heavy rooms and she can't lift", g.problems().has("She's too heavy for her balloon. Take a room out."))
	for i: int in Grid.FRAMES.size():
		g.frame = i; g.clear()
		var fine: bool = true
		for c: Vector2i in g.cells():
			if c.y > 0 and not g.has_cell(c + Vector2i.UP):
				fine = false
		_ok("frame %d narrows as it goes down" % i, fine)
		_ok("frame %d has faces for the weather" % i, g.faces().size() > 0)
	# The storm itself, played by nobody: it must end, and a ship left alone must lose something.
	_start_frame(0)
	_begin_storm()
	for k: int in int(STORM_SECONDS * 60.0) + 5:
		if mode != "storm":
			break
		t += 1.0 / 60.0
		_step_strikes(1.0 / 60.0)
		for c: Vector2i in broken:
			if grid.room_at(c) == "boiler":
				heat -= 2.2 / 60.0
		if t >= STORM_SECONDS:
			_end_storm()
	_ok("the storm ends", mode == "after")
	_ok("the storm breaks rooms on the outside", hits > 0)
	var inner_hit: bool = false
	for c: Vector2i in broken:
		if grid.exposed(c).is_empty():
			inner_hit = true
	_ok("and never an inner room", not inner_hit)
	# Walking it: from the wheel, down the ladder, through a doorway, mend a room, and back up to the wheel.
	_start_frame(0)
	_begin_storm()
	next_strike = 9999.0
	broken[Vector2i(1, 0)] = true
	var step := func(action: StringName, until: Callable, most: int = 600) -> bool:
		Input.action_press(action)
		var done: bool = false
		for k: int in most:
			_step_player(1.0 / 60.0)
			if until.call():
				done = true
				break
		Input.action_release(action)
		return done
	_ok("walk along the deck to the ladder", step.call(&"ui_right", func() -> bool: return px >= 88.0))
	_ok("climb down into the first room", step.call(&"ui_down", func() -> bool: return level == 0 and not climbing))
	_ok("walk through the doorway into the next room", step.call(&"ui_right", func() -> bool: return _cell_under() == Vector2i(1, 0) and px > 150.0))
	_ok("hold to mend it", step.call(&"ui_accept", func() -> bool: return not broken.has(Vector2i(1, 0))) and mended == 1)
	_ok("the bow wall stops you", not step.call(&"ui_right", func() -> bool: return px > 4.0 * C.x, 400))
	_ok("back to the ladder", step.call(&"ui_left", func() -> bool: return absf(px - 90.0) < 6.0))
	_ok("climb up to the deck", step.call(&"ui_up", func() -> bool: return level == -1 and not climbing))
	_ok("and back to the wheel", step.call(&"ui_left", func() -> bool: return absf(px - HELM_X) < 20.0))
	_end_storm()
	_start_frame(0)
	_ok("each frame starts fit to launch", grid.problems().is_empty())
	print("%d checks, %d failed" % [_checks, _failed])


# --- The robot: godot --headless --path . -- --robot=<file.csv> ---
# It plays the storm the way a careful player would: it stands at the wheel, and when a room that matters breaks it
# walks there by the shortest way, mends it and comes back. It tries many layouts of every frame, each through
# several different storms, and writes one line a layout, so the layouts can be compared. A second robot that never
# leaves the wheel plays the same storms, to show what the walking is worth.

const DECK := Vector2i(-1, -1)
## What the robot mends first. Rooms that cost nothing broken are left.
const MATTERS: Dictionary = {"boiler": 4, "tank": 3, "filter": 2, "cargo": 2}


## Where you can go from a place in one move: [the place, the ladder's cell or DECK for a doorway].
func _links(n: Vector2i) -> Array:
	var out: Array = []
	if n == DECK:
		for c: Vector2i in grid.cells():
			if c.y == 0 and grid.ladders.get(c, false):
				out.append([c, c])
		return out
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
		if grid.has_cell(n + d):
			out.append([n + d, DECK])
	if grid.ladders.get(n, false):
		out.append([DECK if n.y == 0 else n + Vector2i.UP, n])
	if grid.ladders.get(n + Vector2i.DOWN, false):
		out.append([n + Vector2i.DOWN, n + Vector2i.DOWN])
	return out


## How many moves every place is from "to".
func _moves_to(to: Vector2i) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {to: 0}
	var queue: Array[Vector2i] = [to]
	while not queue.is_empty():
		var n: Vector2i = queue.pop_front()
		for l: Array in _links(n):
			if not out.has(l[0]):
				out[l[0]] = out[n] + 1
				queue.append(l[0])
	return out


func _bot_think() -> void:
	bot_dir = 0.0; bot_up = 0.0; bot_hold = false
	if climbing:
		return
	var here: Vector2i = DECK if level < 0 else _cell_under()
	var target: Vector2i = DECK
	if bot_leaves_wheel:
		var from_here: Dictionary[Vector2i, int] = _moves_to(here)
		var best: float = -1.0
		for c: Vector2i in broken:
			var worth: int = MATTERS.get(grid.room_at(c), 0)
			if worth > 0 and from_here.has(c) and worth - from_here[c] * 0.01 > best:
				best = worth - from_here[c] * 0.01
				target = c
	if here == target:
		if target == DECK:
			bot_dir = signf(HELM_X - px) if absf(px - HELM_X) > 10.0 else 0.0
		else:
			bot_hold = true
		return
	var dist: Dictionary[Vector2i, int] = _moves_to(target)
	var step: Array = []
	for l: Array in _links(here):
		if dist.has(l[0]) and (step.is_empty() or dist[l[0]] < dist[step[0]]):
			step = l
	if step.is_empty():
		return
	if step[1] == DECK:
		bot_dir = signf(float(step[0].x - here.x))
		return
	var lx: float = _ladder_x(step[1])
	if absf(px - lx) > 8.0:
		bot_dir = signf(lx - px)
	else:
		bot_up = 1.0 if (step[0] != DECK and step[0].y > level) else -1.0


## One storm played by the robot. Returns [heat, air, share of crates kept, seconds off the wheel].
func _bot_storm(seed_by: int, leaves: bool) -> Array[float]:
	storm_seed = seed_by
	bot_leaves_wheel = leaves
	_begin_storm()
	while mode == "storm":
		_bot_think()
		_storm_step(1.0 / 30.0)
	var kept: float = 1.0 if crates_at_start == 0 else float(last_crates) / float(crates_at_start)
	return [heat, air, kept, off_course]


func _robot(path: String) -> void:
	botting = true
	var storms: int = 5
	var layouts: int = 300
	var pick := RandomNumberGenerator.new()
	pick.seed = 1
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_line("frame,layout,ladders,balloon,lean,boiler_sheltered,tanks,tanks_sheltered,filter_joined,boiler_steps,holds,holds_sheltered,at_risk,risk_steps,heat,air,crates,off_wheel,score,stay_heat,stay_air,stay_crates,stay_score")
	for fr: int in Grid.FRAMES.size():
		var done: int = 0
		var tries: int = 0
		while done < layouts and tries < layouts * 20:
			tries += 1
			grid.frame = fr
			grid.clear()
			var pool: Array[String] = ["boiler", "tank", "tank", "cargo", "cargo", "filter", "forge", "map"]
			for k: int in range(pool.size() - 1, 0, -1):
				var j: int = pick.randi() % (k + 1)
				var swap: String = pool[k]; pool[k] = pool[j]; pool[j] = swap
			var cells: Array = grid.cells()
			for k: int in cells.size():
				grid.put(cells[k], pool[k])
			# One ladder a row, in a cell picked at random.
			var by_row: Dictionary[int, Array] = {}
			for c: Vector2i in cells:
				if not by_row.has(c.y):
					by_row[c.y] = []
				by_row[c.y].append(c)
			var lad: String = ""
			for row: int in by_row:
				var c: Vector2i = by_row[row][pick.randi() % by_row[row].size()]
				grid.ladders[c] = true
				lad += "%d%d " % [c.x, c.y]
			# The balloon where she sits most level, as any player would put it.
			var best_at: float = 0.0
			for h: int in (grid.columns() - 1) * 2 + 1:
				grid.balloon = h * 0.5
				if h == 0 or absf(grid.lean()) < best_at:
					best_at = absf(grid.lean())
			for h: int in (grid.columns() - 1) * 2 + 1:
				grid.balloon = h * 0.5
				if is_equal_approx(absf(grid.lean()), best_at):
					break
			if not grid.problems().is_empty():
				continue
			done += 1
			var boiler_sheltered: int = 0; var tanks: int = 0; var tanks_sheltered: int = 0; var joined: int = -1; var boiler_steps: int = 0
			var reach: Dictionary[Vector2i, int] = grid.steps()
			# Cargo holds, how many are sheltered, how many rooms that matter face the weather, and how far those are.
			var holds: int = 0; var holds_sheltered: int = 0; var at_risk: int = 0; var risk_steps: float = 0.0
			for c: Vector2i in cells:
				var room: String = grid.room_at(c)
				if room == "cargo":
					holds += 1
					holds_sheltered += 1 if grid.exposed(c).is_empty() else 0
				if MATTERS.has(room) and not grid.exposed(c).is_empty():
					at_risk += 1
					risk_steps += reach[c]
				if room == "boiler":
					boiler_sheltered = 1 if grid.exposed(c).is_empty() else 0
					boiler_steps = reach[c]
				if room == "tank":
					tanks += 1
					tanks_sheltered += 1 if grid.exposed(c).is_empty() else 0
				if room == "filter":
					joined = 1 if grid.filter_joined(c) else 0
			var word: String = _layout_word()
			var lean_at_rest: float = grid.lean()
			var sum: Array[float] = [0.0, 0.0, 0.0, 0.0]
			var stay: Array[float] = [0.0, 0.0, 0.0, 0.0]
			for sd: int in storms:
				var a: Array[float] = _bot_storm(100 + sd, true)
				var b: Array[float] = _bot_storm(100 + sd, false)
				for k: int in 4:
					sum[k] += a[k] / storms
					stay[k] += b[k] / storms
			# One number to rank by: heat and air left, crates kept (out of 100), less a point a second off the wheel.
			var score: float = sum[0] + sum[1] + 100.0 * sum[2] - sum[3]
			var stay_score: float = stay[0] + stay[1] + 100.0 * stay[2] - stay[3]
			f.store_line("%d,%s,%s,%.1f,%.2f,%d,%d,%d,%d,%d,%d,%d,%d,%.2f,%.1f,%.1f,%.2f,%.1f,%.1f,%.1f,%.1f,%.2f,%.1f" % [fr, word, lad.strip_edges(), grid.balloon, lean_at_rest,
				boiler_sheltered, tanks, tanks_sheltered, joined, boiler_steps, holds, holds_sheltered, at_risk, risk_steps / maxf(1.0, at_risk), sum[0], sum[1], sum[2], sum[3], score, stay[0], stay[1], stay[2], stay_score])
		print("frame %d: %d layouts played through %d storms each" % [fr, done, storms])
	f.close()
