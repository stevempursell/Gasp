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
# What the storm costs, a second. Everything ends up in one number, what the trip was worth.
const HEAT_BURN := 0.5         # Flying her, whatever she carries.
const HEAT_STUFFY := 0.45      # More, with a boiler that has no vent.
const BREATH := 0.9            # The crew's air.
const FILTER_AIR := 0.35       # What a working filter gives back, and as much again if it draws fresh air.
const STRAY_AWAY := 1.0        # Off course while nobody's at the wheel, and less with a map room that has a window.
const STRAY_MAP := 0.5
const STRAY_LEAN := 0.9        # Off course when she leans right over, even at the wheel. Nothing under 2 degrees.
const STRAY_SPENT := 1.0       # And more with no heat, or no air.
const CRATE_PAYS := 15.0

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
var heat_full: float = 100.0
var off_wheel: float = 0.0           # Seconds spent away from the wheel.
var strayed: float = 0.0             # How far off course she's gone.
var plates: Dictionary[Vector2i, bool] = {}   # Rooms whose plating hasn't been struck yet.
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
var last_worth: float = 0.0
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
		grid.balloon = maxf(grid.balloon_least(), grid.balloon - 0.5)
	elif _pressed(event, [KEY_E], [JOY_BUTTON_RIGHT_SHOULDER]):
		grid.balloon = minf(grid.balloon_most(), grid.balloon + 0.5)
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
	heat_full = grid.heat_full()
	heat = heat_full; air = 100.0; off_wheel = 0.0; strayed = 0.0
	plates.clear()
	for c: Vector2i in grid.cells():
		if grid.plated(c):
			plates[c] = true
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
	last_worth = worth()
	var line: String = "%s: worth %d. Heat %d, air %d, crates %d of %d, strayed %d, mended %d of %d" % [
		_layout_word(), int(last_worth), int(heat), int(air), _crates(), crates_at_start, int(strayed), mended, hits]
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


## What the trip was worth: the heat and air she has left, what her crates pay, less how far she strayed.
func worth() -> float:
	return heat + air + CRATE_PAYS * _crates() - strayed


## Whether she has this room, in one piece, in a place that suits it.
func _has_working(room: String) -> bool:
	for c: Vector2i in grid.cells():
		if grid.room_at(c) == room and not broken.has(c) and not grid.suits(c).is_empty() and grid.suits(c)[1]:
			return true
	return false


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
	heat -= HEAT_BURN * dt
	air -= BREATH * dt
	for c: Vector2i in grid.cells():
		if broken.has(c):
			continue
		if grid.room_at(c) == "boiler" and not grid.on_side(c):
			heat -= HEAT_STUFFY * dt
		if grid.room_at(c) == "filter" and grid.filter_joined(c):
			air += FILTER_AIR * (2.0 if grid.on_bottom(c) else 1.0) * dt
	for c: Vector2i in broken:
		match grid.room_at(c):
			"boiler":
				heat -= 2.2 * dt
			"tank":
				heat -= 1.2 * dt
				grid.fill[c] = maxf(0.0, grid.fill.get(c, 0.0) - 0.06 * dt)   # It leaks, so her balance shifts too.
			"filter":
				air -= 0.9 * dt
			"cargo":
				if crate_clock >= 4.0 and grid.crates.get(c, 0) > 0:
					grid.crates[c] -= 1
	if crate_clock >= 4.0:
		crate_clock = 0.0
	heat = maxf(0.0, heat); air = maxf(0.0, air)
	var at_wheel: bool = level < 0 and not climbing and absf(px - HELM_X) < 34.0
	strayed += STRAY_LEAN * clampf((absf(grid.lean()) - 2.0) / (Grid.MAX_LEAN - 2.0), 0.0, 1.0) * dt
	if heat <= 0.0 or air <= 0.0:
		strayed += STRAY_SPENT * dt
	if not at_wheel:
		off_wheel += dt
		strayed += (STRAY_MAP if _has_working("map") else STRAY_AWAY) * dt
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
	if plates.has(c):
		plates.erase(c)               # The forge's plating takes the first one.
	elif grid.room_at(c) != "" and not broken.has(c):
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
			var suit: Array = grid.suits(c)
			if not suit.is_empty():
				_text(r.position + Vector2(10, 66), suit[0], 13, INK if suit[1] else PAPER)
			if plates.has(c) if mode == "storm" else grid.plated(c):
				draw_rect(r.grow(-7), Color("c9ccd4"), false, 3.0)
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
		_text(Vector2(24, 60), "Arrows move. Space picks up or puts down. L ladder.", 14)
		_text(Vector2(24, 80), "Q and E move the balloon. Tab next frame. Enter launches.", 14)
		_text(Vector2(24, 104), "The blue edges face the weather.", 14)
		_text(Vector2(24, 124), "The gold outline is how she'll lean.", 14)
		_text(Vector2(760, 620), "Where rooms want to be", 16)
		_text(Vector2(760, 644), "Boiler and map room: on a side wall, for a vent and a window.", 14)
		_text(Vector2(760, 664), "Filter: beside a tank, with nothing under it, for fresh air.", 14)
		_text(Vector2(760, 684), "Forge: plates the rooms joined to it (silver edge).", 14)
		_text(Vector2(760, 704), "A plated room takes one hit before it breaks.", 14)
		_text(Vector2(760, 724), "Tanks carry heat and crates pay, if they stay whole.", 14)
		_text(Vector2(760, 744), "Keep her level, or she strays even with you at the wheel.", 14)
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
	_text(Vector2(24, 60), "A and D walk. W and S climb at a ladder.", 14)
	_text(Vector2(24, 80), "Hold Space in a broken room to mend it.", 14)
	_text(Vector2(24, 100), "Stand at the wheel to hold her course.", 14)
	_bar(Vector2(900, 110), "Heat %d" % int(heat), heat * 100.0 / (Grid.HEAT_BARE + 2.0 * Grid.HEAT_TANK), Color("ffb347"))
	_bar(Vector2(900, 136), "Air %d" % int(air), air, Color("b8d8e6"))
	_bar(Vector2(900, 162), "Strayed %d" % int(strayed), strayed, BAD)
	_text(Vector2(900, 190), "Crates %d of %d.  Worth %d so far" % [_crates(), crates_at_start, int(worth())], 15)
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
	# The pulls: what each room's place does for it.
	g.frame = 0; g.clear()
	g.put(Vector2i(0, 0), "boiler"); g.put(Vector2i(1, 0), "tank"); g.put(Vector2i(1, 1), "filter"); g.put(Vector2i(2, 0), "forge"); g.put(Vector2i(3, 0), "map")
	_ok("a boiler on the side has a vent", g.suits(Vector2i(0, 0))[1])
	_ok("a map room on the side has a window", g.suits(Vector2i(3, 0))[1])
	_ok("a filter by a tank with nothing under it draws fresh air", g.suits(Vector2i(1, 1))[1])
	_ok("a forge plates the rooms joined to it", g.plated(Vector2i(1, 0)) and g.plated(Vector2i(3, 0)))
	_ok("but not the rest, nor itself, nor bare hull", not g.plated(Vector2i(0, 0)) and not g.plated(Vector2i(2, 0)) and not g.plated(Vector2i(2, 1)))
	g.put(Vector2i(1, 0), "boiler")
	_ok("a boiler in the middle runs hot", not g.suits(Vector2i(1, 0))[1])
	_ok("a tank room carries more heat", is_equal_approx(g.heat_full(), Grid.HEAT_BARE))
	g.put(Vector2i(1, 0), "tank")
	_ok("and one tank adds its share", is_equal_approx(g.heat_full(), Grid.HEAT_BARE + Grid.HEAT_TANK))
	_ok("the balloon only moves a little", is_equal_approx(g.balloon_most() - g.balloon_least(), Grid.BALLOON_ROOM * 2.0))
	_start_frame(0)
	grid.clear(); grid.put(Vector2i(0, 0), "boiler"); grid.put(Vector2i(1, 0), "forge")
	_begin_storm()
	_ok("plating is on when the storm starts", plates.has(Vector2i(0, 0)))
	for k: int in 4000:
		if hits > 0 or not plates.has(Vector2i(0, 0)):
			break
		t = next_strike
		_step_strikes(0.0)
	_ok("and takes the first strike", not plates.has(Vector2i(0, 0)) and not broken.has(Vector2i(0, 0)))
	# A heavy end makes her stray with you at the wheel the whole time.
	var gone: Array[float] = []
	for heavy: bool in [false, true]:
		grid.clear(); grid.put(Vector2i(1, 0), "boiler"); grid.put(Vector2i(3, 0) if heavy else Vector2i(2, 0), "forge")
		_begin_storm()
		next_strike = 9999.0
		for k: int in 600:
			_storm_step(1.0 / 60.0)
		gone.append(strayed)
	_ok("level, she holds her course", gone[0] < 0.1)
	_ok("leaning, she strays", gone[1] > 2.0)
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
const MATTERS: Dictionary = {"boiler": 5, "tank": 4, "cargo": 3, "filter": 3}
## A map room is only worth a walk if it's doing something: see _bot_worth().
const MAP_MATTERS := 1


func _bot_worth(c: Vector2i) -> int:
	if grid.room_at(c) == "map":
		return MAP_MATTERS if grid.on_side(c) else 0
	if grid.room_at(c) == "cargo" and grid.crates.get(c, 0) == 0:
		return 0
	return MATTERS.get(grid.room_at(c), 0)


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
			var want: int = _bot_worth(c)
			if want > 0 and from_here.has(c) and want - from_here[c] * 0.01 > best:
				best = want - from_here[c] * 0.01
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


## One storm played by the robot. Returns [heat, air, crates kept, how far she strayed, seconds off the wheel, worth].
func _bot_storm(seed_by: int, leaves: bool) -> Array[float]:
	storm_seed = seed_by
	bot_leaves_wheel = leaves
	_begin_storm()
	while mode == "storm":
		_bot_think()
		_storm_step(1.0 / 30.0)
	return [heat, air, float(last_crates), strayed, off_wheel, last_worth]


## The average of several storms.
func _bot_storms(storms: int, leaves: bool) -> Array[float]:
	var sum: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for sd: int in storms:
		var a: Array[float] = _bot_storm(100 + sd, leaves)
		for k: int in 6:
			sum[k] += a[k] / storms
	return sum


## Puts the balloon where she sits most level, as any player would.
func _level_balloon() -> void:
	var at: float = grid.balloon_least()
	var best: float = at
	var least: float = INF
	while at <= grid.balloon_most() + 0.01:
		grid.balloon = at
		if absf(grid.lean()) < least - 0.001:
			least = absf(grid.lean())
			best = at
		at += 0.5
	grid.balloon = best


## Fits a ship: "pool" is every room there is, and the first ones go in her cells. "lads" is a ladder's column a row.
func _fit(fr: int, pool: Array[String], lads: Array[int]) -> void:
	grid.frame = fr
	grid.clear()
	var cells: Array = grid.cells()
	for k: int in cells.size():
		grid.put(cells[k], pool[k])
	for row: int in lads.size():
		grid.ladders[Vector2i(lads[row], row)] = true
	_level_balloon()


func _rows(fr: int) -> Array[Array]:
	var out: Array[Array] = []
	for c: Vector2i in Grid.FRAMES[fr]["cells"]:
		while out.size() <= c.y:
			out.append([])
		out[c.y].append(c.x)
	return out


const POOL: Array[String] = ["boiler", "tank", "tank", "cargo", "cargo", "filter", "forge", "map"]
const REPORT := "frame,how,layout,ladders,balloon,lean,tanks,holds,at_risk,risk_steps,boiler_vented,filter_fresh,map_window,plated,heat,air,crates,strayed,off_wheel,score,stay_score"


func _random_ship(fr: int, pick: RandomNumberGenerator) -> Array:
	var pool: Array[String] = POOL.duplicate()
	for k: int in range(pool.size() - 1, 0, -1):
		var j: int = pick.randi() % (k + 1)
		var swap: String = pool[k]; pool[k] = pool[j]; pool[j] = swap
	var lads: Array[int] = []
	for row: Array in _rows(fr):
		lads.append(row[pick.randi() % row.size()])
	return [pool, lads]


func _report_line(how: String, lads: Array[int], a: Array[float], stay: float) -> String:
	var tanks: int = 0; var holds: int = 0; var at_risk: int = 0; var risk_steps: float = 0.0; var plated_n: int = 0
	var vented: int = 0; var fresh: int = -1; var window: int = -1
	var reach: Dictionary[Vector2i, int] = grid.steps()
	for c: Vector2i in grid.cells():
		var room: String = grid.room_at(c)
		tanks += 1 if room == "tank" else 0
		holds += 1 if room == "cargo" else 0
		if MATTERS.has(room):
			if not grid.exposed(c).is_empty():
				at_risk += 1
				risk_steps += reach[c]
				plated_n += 1 if grid.plated(c) else 0
		if room == "boiler": vented = 1 if grid.on_side(c) else 0
		if room == "filter": fresh = 1 if grid.suits(c)[1] else 0
		if room == "map": window = 1 if grid.on_side(c) else 0
	var lad: String = ""
	for x: int in lads:
		lad += str(x)
	return "%d,%s,%s,%s,%.1f,%.2f,%d,%d,%d,%.2f,%d,%d,%d,%d,%.1f,%.1f,%.2f,%.1f,%.1f,%.1f,%.1f" % [grid.frame, how, _layout_word(), "L" + lad, grid.balloon, grid.lean(),
		tanks, holds, at_risk, risk_steps / maxf(1.0, at_risk), vented, fresh, window, plated_n, a[0], a[1], a[2], a[3], a[4], a[5], stay]


## "--robot=<file>" tries 300 random layouts of each frame. With "--climb" it looks for the best ones instead: from
## random starts it keeps the best single change (swap two rooms, or move a ladder) until no change helps, and
## writes down where each start ended up. "--frame=<n>" does one frame, so three can run side by side.
func _robot(path: String) -> void:
	botting = true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var only: int = -1
	for arg: String in args:
		if arg.begins_with("--frame="):
			only = int(arg.trim_prefix("--frame="))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_line(REPORT)
	for fr: int in Grid.FRAMES.size():
		if only >= 0 and fr != only:
			continue
		var pick := RandomNumberGenerator.new()
		pick.seed = 1 + fr
		if args.has("--climb"):
			_robot_climb(f, fr, pick)
		else:
			_robot_sample(f, fr, pick)
	f.close()


func _robot_sample(f: FileAccess, fr: int, pick: RandomNumberGenerator) -> void:
	var done: int = 0
	for k: int in 6000:
		if done >= 300:
			break
		var ship: Array = _random_ship(fr, pick)
		_fit(fr, ship[0], ship[1])
		if not grid.problems().is_empty():
			continue
		done += 1
		var a: Array[float] = _bot_storms(5, true)
		f.store_line(_report_line("random", ship[1], a, _bot_storms(5, false)[5]))
	print("frame %d: %d layouts played through 5 storms each" % [fr, done])


func _robot_climb(f: FileAccess, fr: int, pick: RandomNumberGenerator) -> void:
	var known: Dictionary[String, float] = {}
	var rows: Array[Array] = _rows(fr)
	var n: int = Grid.FRAMES[fr]["cells"].size()
	var score := func(pool: Array[String], lads: Array[int]) -> float:
		_fit(fr, pool, lads)
		if not grid.problems().is_empty():
			return -INF
		var key: String = _layout_word() + str(lads)
		if not known.has(key):
			known[key] = _bot_storms(5, true)[5]
		return known[key]
	for start: int in 16:
		var ship: Array = _random_ship(fr, pick)
		var pool: Array[String] = ship[0]; var lads: Array[int] = ship[1]
		var now: float = score.call(pool, lads)
		while true:
			var best: float = now; var best_pool: Array[String] = pool; var best_lads: Array[int] = lads
			for i: int in n:
				for j: int in range(i + 1, pool.size()):
					if pool[i] == pool[j]:
						continue
					var p2: Array[String] = pool.duplicate()
					p2[i] = pool[j]; p2[j] = pool[i]
					var s: float = score.call(p2, lads)
					if s > best:
						best = s; best_pool = p2; best_lads = lads
			for row: int in rows.size():
				for x: int in rows[row]:
					if x == lads[row]:
						continue
					var l2: Array[int] = lads.duplicate()
					l2[row] = x
					var s: float = score.call(pool, l2)
					if s > best:
						best = s; best_pool = pool; best_lads = l2
			if best <= now:
				break
			now = best; pool = best_pool; lads = best_lads
		_fit(fr, pool, lads)
		if grid.problems().is_empty():
			# Scored again on storms it didn't climb on, so a lucky fit to five storms doesn't count.
			var a: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
			for sd: int in 20:
				var one: Array[float] = _bot_storm(500 + sd, true)
				for k: int in 6:
					a[k] += one[k] / 20.0
			f.store_line(_report_line("climbed", lads, a, 0.0))
	print("frame %d: climbed from 16 starts, %d layouts tried" % [fr, known.size()])
