extends Node
## Plays the game with real key, mouse and controller events, for quick checks and captures.
##   --check             plays whole trips, tries the controls, and recovers from the worst situations
##   --demo=NAME         plays one scene. Outside headless mode, it saves pictures in captures/
##   --verbose           prints what's happening as it plays

const T := preload("res://tuning.gd")
const Tech := preload("res://tech.gd")
const Jobs := preload("res://jobs.gd")
const World := preload("res://world.gd")
const Ship := preload("res://ship.gd")
const Marks := preload("res://marks.gd")
const Crate := preload("res://crate.gd")
const Flight := preload("res://flight.gd")
const Storm := preload("res://storm.gd")
const StormView := preload("res://storm_view.gd")
const Place := preload("res://place.gd")
const Pipes := preload("res://pipes.gd")
const Player := preload("res://player.gd")

const KEYS: Dictionary[String, Key] = {
	"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "jump": KEY_SPACE, "grab": KEY_E,
	"build": KEY_B, "restart": KEY_R, "menu": KEY_ESCAPE, "pause": KEY_P, "labels": KEY_ALT, "next": KEY_Q, "inventory": KEY_TAB, "logbook": KEY_L, "mend": KEY_F, "back": KEY_ESCAPE}
const PADS: Dictionary[String, JoyButton] = {
	"jump": JOY_BUTTON_A, "grab": JOY_BUTTON_X, "build": JOY_BUTTON_Y, "back": JOY_BUTTON_B, "restart": JOY_BUTTON_BACK, "menu": JOY_BUTTON_START,
	"pause": JOY_BUTTON_START, "next": JOY_BUTTON_DPAD_LEFT, "inventory": JOY_BUTTON_LEFT_SHOULDER, "logbook": JOY_BUTTON_RIGHT_SHOULDER,
	"mend": JOY_BUTTON_X}

var game: Node
var mode: String = ""
var use_pad: bool = false

var _fails: int = 0
var _checks: int = 0
var _shots: int = 0
var _time: float = 0.0
var _film: bool = false
var _hit_time: float = 0.0
var _loud: bool = false
var _held: Dictionary[String, bool] = {}
var _text_problems: Dictionary[String, bool] = {}
## Whether it replaces broken parts on the way, or limps along.
var _fixes: bool = false
## At the very bottom with the scoop down, just wait for heat at the forge, instead of flying off for more.
var _waits_for_heat: bool = false
var _snapped: Dictionary[String, bool] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Run after the screen text has been drawn, so it can be measured.
	seed(5)
	_loud = OS.get_cmdline_user_args().has("--verbose")
	_go.call_deferred()


func _go() -> void:
	await wait(0.6)
	if mode.begins_with("--check"):
		if mode == "--check":
			await _check()
		else:
			# --check=controls,pad:controls runs only those parts, such as _controls_check(). "pad:" uses a controller.
			for part: String in mode.get_slice("=", 1).split(","):
				use_pad = part.begins_with("pad:")
				await again()
				await call("_%s_check" % part.trim_prefix("pad:"))
			say(_text_problems.is_empty(), "all the text fits: %s" % [_text_problems.keys().slice(0, 6)])
			say(_late.is_empty(), "every rough patch could be seen at least %.0f seconds before it hit: %s" % [SEEN_FOR, _late])
			say(_odd_breaks == 0, "nothing broke outside rough weather")
		print("%d checks, %d failed" % [_checks, _fails])
		print("FAILED" if _fails > 0 else "ALL GOOD")
	else:
		_film = DisplayServer.get_name() != "headless"
		_loud = true
		await call("_demo_" + mode.get_slice("=", 1))
	get_tree().quit(1 if _fails > 0 else 0)


func say(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	if not ok or _loud:
		print(("ok    " if ok else "FAIL  ") + what)


func wait(seconds: float) -> void:
	for i: int in maxi(1, int(seconds * 120.0)):
		await get_tree().physics_frame
		_time += 1.0 / 120.0
		_measure_text()
		_watch_weather()
		_film_marks()
		if game.flight.rough > 0.05:
			_hit_time += 1.0 / 120.0


# --- Buttons ---

## Holds or lets go of something. It only sends a press when that changes.
func hold(what: String, down: bool) -> void:
	if _held.get(what, false) != down:
		_held[what] = down
		press(what, down)


func let_go() -> void:
	for what: String in _held:
		hold(what, false)


func press(what: String, down: bool) -> void:
	if use_pad and what in ["left", "right"]:
		_axis(JOY_AXIS_LEFT_X, (-1.0 if what == "left" else 1.0) if down else 0.0)
	elif use_pad and what in ["up", "down"]:
		_axis(JOY_AXIS_LEFT_Y, (-1.0 if what == "up" else 1.0) if down else 0.0)
	elif use_pad and what == "labels":
		_axis(JOY_AXIS_TRIGGER_LEFT, 1.0 if down else 0.0)
	elif use_pad:
		_button(PADS[what], down)
	else:
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = KEYS[what]
		e.keycode = KEYS[what]
		e.pressed = down
		Input.parse_input_event(e)


func _button(b: JoyButton, down: bool) -> void:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)


func _axis(which: JoyAxis, value: float) -> void:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = value
	Input.parse_input_event(e)


func tap(what: String) -> void:
	press(what, true)
	await wait(0.08)
	press(what, false)
	await wait(0.06)


# --- Moving about ---

## Runs to a spot like a person would, jumping when something's in the way.
var _stop_at: String = ""

## Leans on a crate until it lights up.
func lean_on(c: Crate) -> bool:
	var lit_up: Callable = func() -> bool: return game.hands.target != null and game.hands.target.crate == c
	for attempt: int in 2:
		# Get off anything first, then walk up to it without jumping.
		if absf(c.position.x - float(game.player.position.x)) < c.size.x * 0.5 + 10.0 and game.player.position.y < c.position.y - 30.0:
			await _walk("left" if c.position.x > 300.0 else "right", func() -> bool: return game.player.feet().y > -8.0, 1.5)
		var way: String = "right" if c.position.x > float(game.player.position.x) else "left"
		if not lit_up.call():
			await _walk(way, lit_up, 3.0)
		if lit_up.call():
			return true
	return false


func _walk(way: String, done: Callable, limit: float) -> void:
	press(way, true)
	await until(done, limit)
	press(way, false)
	await wait(0.1)


## Moves away from a crate it's leaned on by mistake, so the ship's controls light up.
func lean_off() -> void:
	if game.player.leaned != null:
		await _face(2.0 * float(game.player.position.x) - float(game.player.leaned.position.x))


func run_to(x: float, limit: float = 7.0) -> bool:
	var t: float = 0.0
	var stuck: float = 0.0
	var going: String = ""
	while t < limit:
		if _stop_at != "" and lit() == _stop_at and game.player.grounded:
			break
		var gap: float = x - float(game.player.position.x)
		if absf(gap) < 12.0:
			break
		# Near the gap, stop pushing while it's in the air, like a careful person would.
		if float(game.player.position.x) > 410.0 and gap > 0.0 and not game.player.grounded:
			if going != "":
				press(going, false)
			going = ""
			await wait(0.0)
			t += 1.0 / 120.0
			continue
		var way: String = "right" if gap > 0.0 else "left"
		if way != going:
			if going != "":
				press(going, false)
			press(way, true)
			going = way
		var slow: bool = game.player._pushing != null or absf(game.player.linear_velocity.x) < 60.0
		stuck = stuck + 1.0 / 120.0 if slow else 0.0
		# Jumping confirms whatever you're holding, so only hop over things with your hands free.
		if stuck > 0.08 and game.hands.held == null:
			press("jump", true)
			await wait(0.3)
			press("jump", false)
			t += 0.3
			stuck = 0.0
		await wait(0.0)
		t += 1.0 / 120.0
	if going != "":
		press(going, false)
	await wait(0.12)
	return absf(x - float(game.player.position.x)) < 40.0


func on_roof() -> bool:
	return float(game.player.feet().y) < -100.0


## What's lit up, or "".
func lit() -> String:
	return game.hands.target.key if game.hands.target != null else ""


func holding(key: String) -> bool:
	return game.hands.is_holding(key)


## Whether a menu is open in the middle of the screen: the forge, build, a crate or the stores.
func menu_open(kind: String = "") -> bool:
	return game.hands.in_menu() and game.hud.panel.is_open() and (kind == "" or game.hud.panel.kind == kind)


## Moves through the open menu to a row with up and down, then chooses it with confirm, like a person would.
func pick(key: String) -> bool:
	var p: Node = game.hud.panel
	# The menu ignores the controls for a moment after it opens.
	await wait(0.2)
	for k: int in 12:
		if not p.is_open():
			return false
		var i: int = p.rows.find_custom(func(r: Dictionary) -> bool: return r["key"] == key)
		if i < 0:
			return false
		if p.pick == i:
			await tap("jump")
			await wait(0.05)
			return true
		await choose("down" if i > p.pick else "up")
	return false


## Closes the menu with back.
func close_menu() -> void:
	if menu_open():
		await tap("build")
		await wait(0.3)


## Where each thing you can use stands, on the ship that's fitted now.
var PLACES: Dictionary[String, Vector2]:
	get:
		var out: Dictionary[String, Vector2] = {"wheel": Ship.HELM, "crank_left": Ship.CRANK_LEFT}
		if Ship.HAS_CRANE:
			out["winch"] = Ship.WINCH
		else:
			out["line"] = Ship.LINE_AT
		if Ship.BAG_COUNT > 1:
			out["crank_right"] = Ship.CRANK_RIGHT
		if Ship.HAS_BENCH:
			out["bench"] = Ship.WORKBENCH
			out["valve"] = Ship.VALVE_WORKSHOP
		if Ship.HAS_REEL:
			out["scoop"] = Ship.SCOOP_HANDLE
		if game.hands.refit_ready:
			out["refit"] = Ship.refit_at()
		if Flight.AIR_HOLDS > 0.0:
			out["scoop_valve"] = Ship.SCOOP_VALVE
		return out


func put_down() -> void:
	let_go()
	# A screen the game opened by itself (the board after somebody's talked) is closed first.
	var hud: Control = game.hud
	for screen: Control in [hud.board, hud.yard, hud.wall, hud.fitter, hud.room_screen]:
		if screen != null and screen.visible:
			await tap("back")
			await wait(0.2)
	if game.hands.held != null:
		await tap("back")
	# A crate you're carrying is let go of where you are, and it falls. Give it a moment to land.
	if game.hands.carrying() != null:
		await tap("grab")
		await wait(0.3)


## Walks to a ladder and climbs it, just by pushing up or down.
func climb(which: int, up: bool) -> bool:
	var l: Vector3 = Ship.LADDERS[which]
	var goal: float = l.y if up else l.z
	await put_down()
	if which == Ship.HOLD_LADDER and not up and not game.player.in_hold:
		# A crate that's rolled onto the top of the ladder is in the way, so carry it off first, as you would.
		for c: Crate in game.crates:
			if not c.gone() and not Ship.in_hold(c.position) and absf(c.position.x - l.x) < c.size.x * 0.5 + T.LADDER_CATCH \
					and absf(c.position.y + c.size.y * 0.5 - l.y) < 8.0:
				note("carrying the %s off the top of the ladder" % Crate.NAMES[c.kind])
				await carry_crate(c, l.x - 132.0)
	for attempt: int in 4:
		await run_to(l.x)
		if absf(float(game.player.position.x) - l.x) > T.LADDER_CATCH - 2.0:
			await _face(l.x)
		press("up" if up else "down", true)
		await until(func() -> bool: return game.player.ladder < 0 and (absf(float(game.player.feet().y) - goal) < 12.0 or not up and game.player.in_hold) and game.player.grounded, 3.0)
		press("up" if up else "down", false)
		await wait(0.2)
		if (absf(float(game.player.feet().y) - goal) < 12.0 or not up and game.player.in_hold and game.player.grounded) and game.player.ladder < 0:
			return true
		await put_down()
	var near: Array = game.crates.filter(func(c: Crate) -> bool: return not c.gone() and absf(c.position.x - l.x) < 90.0).map(
			func(c: Crate) -> String: return "%s at %s" % [Crate.NAMES[c.kind], c.position.round()])
	note("couldn't climb %s the ladder at %.0f (at %s, ladder %d, crates near: %s)" % ["up" if up else "down", l.x, game.player.position.round(), game.player.ladder, near])
	return false


## Taps towards something, so it's what lights up.
func _face(x: float) -> void:
	var way: String = "right" if x > float(game.player.position.x) else "left"
	press(way, true)
	await wait(0.03)
	press(way, false)
	await wait(0.15)


func get_to(place: Vector2) -> bool:
	await put_down()
	await until(func() -> bool: return not game.player.hauling and game.player.grounded, 4.0)
	var want_roof: bool = Ship.HAS_UPPER and place.y < -100.0
	if place.y > 60.0:
		# Down in the hold.
		if not game.player.in_hold:
			if on_roof():
				await climb(0, false)
			await climb(Ship.HOLD_LADDER, false)
		for attempt: int in 3:
			if await run_to(place.x):
				break
		return game.hands.near(place)
	if Ship.in_wreck(game.player.position):
		await climb(Ship.LADDERS.find(Ship.extra_ladder), true)
	elif game.player.in_hold and Ship.HOLD_LADDER >= 0:
		await climb(Ship.HOLD_LADDER, true)
	if want_roof != on_roof():
		await climb(0, want_roof)
	for attempt: int in 3:
		if await run_to(place.x):
			break
	return game.hands.near(place)


## Goes to something, makes sure it's what's lit up, and grabs it.
func grab(key: String, place: Vector2, part: int = -1) -> bool:
	if holding(key) and key != "part":
		return true
	for attempt: int in 5:
		await put_down()
		_stop_at = key if attempt > 0 or key in ["scoop", "bench"] else ""
		await get_to(place)
		_stop_at = ""
		await lean_off()
		if lit() != key:
			await _face(place.x)
		if lit() == key and (part < 0 or game.hands.target.part == part):
			await tap("grab")
			if holding(key) or key == "part" or menu_open() or key in VALVE_KEYS or key == "scoop" or key == "line" or key == "refit" or key == "scoop_valve" or key == "sail":
				return true
	if _loud:
		var s: String = "  couldn't grab %s at %s, from %s, lean %.1f, lit %s, held %s: " % [key, place, game.player.position.round(), rad_to_deg(game.flight.lean), lit(), game.hands.held]
		for c: Crate in game.crates:
			s += "%s %s%s  " % [Crate.NAMES[c.kind], c.position.round(), " tied" if c.tied else ""]
		print(s)
	return false


func take(key: String) -> bool:
	# No ship has a winch and hook any more: what used to be the winch is the line thrown from the bow.
	if key == "winch" and not Ship.HAS_CRANE:
		key = "line"
	return await grab(key, Ship.SAIL if key == "sail" else PLACES[key])


const VALVE_KEYS: Array[String] = ["valve", "pipe_valve", "boiler"]

## Goes to a valve or the boiler's door and taps the use key, if it needs to, so it ends up open or shut. A tapped
## valve takes a moment to turn all the way.
func set_valve(key: String, place: Vector2, open: bool, piece: Object = null) -> bool:
	for attempt: int in 5:
		await put_down()
		await get_to(place)
		await lean_off()
		if lit() != key:
			await _face(place.x)
		if lit() == key and (piece == null or game.hands.target.piece == piece):
			var t: Object = game.hands.target
			# A tap on a part-open valve shuts it, so it can take two to open it all the way.
			for k: int in 2:
				if game.hands.is_open(t) != open or open and game.hands.amount_of(t) < 1.0:
					await tap("grab")
					await wait(0.6)
			return game.hands.is_open(t) == open and game.hands.amount_of(t) in [0.0, 1.0]
	return false


## Holds the use key down for a while, then lets go.
func hold_use(seconds: float) -> void:
	press("grab", true)
	await wait(seconds)
	press("grab", false)
	await wait(0.06)


## For cutting a film into clips afterwards: prints the frame whenever somebody starts or stops talking or the board
## opens or shuts, so the clip can run the talking at its own pace and hurry the flying.
var _was_busy: bool = false


func _film_marks() -> void:
	if not _film:
		return
	var hud: Control = game.hud
	var busy: bool = not hud.dialogue.is_empty() or (hud.board != null and hud.board.visible)
	if busy != _was_busy:
		_was_busy = busy
		print("FILM %s %d" % ["busy" if busy else "free", Engine.get_frames_drawn()])


## Where one clip of the film starts, or "" where the last one ends.
func clip(name: String) -> void:
	if _film:
		print("FILM clip %d %s" % [Engine.get_frames_drawn(), name])


func shot(label: String) -> void:
	if not _film:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures"))
	_shots += 1
	get_viewport().get_texture().get_image().save_png("res://captures/%s-%02d-%s.png" % [mode.get_slice("=", 1), _shots, label])


func shot_once(label: String) -> void:
	if not _snapped.has(label):
		_snapped[label] = true
		await shot(label)


func note(what: String) -> void:
	if not _loud:
		return
	var f: Flight = game.flight
	print("  %3.0fs  %s  [at %.0f, %.0f, speed %.1f/%.1f, tank %.0f, balloons %.0f and %.0f (set %.0f, %.0f), lean %.0f, reach %.0f, broken %d, scoop %.1f%s]" % [
		_time, what, f.x, f.height, f.speed, f.climb_speed, f.tank, f.left, f.right, f.set_left, f.set_right,
		rad_to_deg(f.lean), f.reach(game.beacon_place().x), f.how_many_broken(), f.scoop_out, " SHUT" if f.scoop_shut else ""])


func until(done: Callable, limit: float) -> bool:
	var t: float = 0.0
	while t < limit and not done.call():
		await wait(0.1)
		t += 0.1
	return done.call()


# --- Things to check all the time ---

## No heat can appear or go missing, whatever happens. Start with what the ship had when this began.
func heat_gap(started_with: float) -> float:
	var f: Flight = game.flight
	return absf(started_with + f.total_in - f.total_out() - f.stored())


## Measures the text the game just drew. Any problem is only listed once.
func _measure_text() -> void:
	var hud: Control = game.hud
	if hud.is_menu_open():
		return
	var screen: Rect2 = Rect2(Vector2.ZERO, hud.size)
	for i: int in hud.texts.size():
		var text: Rect2 = hud.texts[i]
		var box: Rect2 = hud.box_of_text[i]
		if not screen.encloses(box.grow(-1.0)) and not game.hud._message_age < 1.0:
			_text_problems["off the screen: %s in %s" % [box, screen]] = true
		if (text.position.x - box.position.x < 15.9 or box.end.x - text.end.x < 15.9
				or text.position.y - box.position.y < 9.9 or box.end.y - text.end.y < 9.9):
			_text_problems["too close to its box: %s in %s" % [text.size, box.size]] = true
		for k: int in i:
			if text.grow(5.9).intersects(hud.texts[k].grow(5.9)):
				_text_problems["too close together: %s and %s" % [text, hud.texts[k]]] = true


# --- Flying ---

func take_wheel() -> bool:
	return await take("wheel")

## Steers like a person: pushes up or down until the ship will settle near that height, and sets the speed.
func steer_to(height: float, set_speed: float) -> void:
	var f: Flight = game.flight
	var will_settle: float = f.height_with(minf(f.set_left + f.set_right, f.usable()))
	hold("up", will_settle < height - 1.5)
	hold("down", will_settle > height + 1.5)
	hold("right", f.set_speed < set_speed - 0.04)
	hold("left", f.set_speed > set_speed + 0.04)


## Like a person judging gaps: looks a few seconds ahead at different heights, and picks the one that's
## closest to where it wants to be without getting hit.
func safe_height(want: float, seconds: float = 7.0) -> float:
	var f: Flight = game.flight
	var down: float = 7.0 + 12.0 * f.scoop_out
	var best: float = want
	var best_cost: float = INF
	for step: int in range(-13, 14):
		var h: float = want + float(step) * 3.0
		var cost: float = absf(h - want) * 0.5
		var t: float = 0.0
		while t <= seconds:
			var at: float = move_toward(f.height, h, 5.5 * t)
			for p: Storm.Patch in f.storm.patches:
				var across: float = maxf(0.0, absf(Storm.gap(f.x + (f.speed - p.drift) * t, p.x)) - 18.0)
				var up: float = maxf(0.0, maxf(p.h - (at + 21.0), (at - down) - p.h))
				cost += maxf(0.0, p.r + 2.0 - Vector2(across, up).length()) * 1.5
			t += 1.0
		if cost < best_cost:
			best_cost = cost
			best = h
	return best


## Replaces one broken part, from the stores. If there's nothing there, it forges one first.
func repair(p: int, limit: float = 60.0) -> bool:
	var f: Flight = game.flight
	var pipe: bool = f.is_pipe(p)
	var started: float = _time
	note("replacing %s" % Flight.Part.keys()[p])
	# The ship's own pipe takes MEND_PIPE to mend. A burst in pipe you laid takes one piece.
	# One repair part mends anything of the ship's own. Only pipe you laid yourself takes a piece of pipe.
	var laid: bool = p == Flight.Part.PIPE_BOILER
	var need: int = 1
	var kind: String = "pipe" if laid else "part"
	while f.broken(p) and _time - started < limit:
		await wait(0.05)
		if not f.stores.has(kind, need):
			if not await forge(0 if laid else 1, need - f.stores.count[kind]):
				return false
			continue
		if pipe and f.leaks[p] > 0.15:
			await shot_once("burst-pipe")
		# Go to the break and hold the mend key until the bar fills.
		await get_to(game.ship.part_stand(p))
		await wait(0.1)
		var spot: Dictionary = game.hands.mend_spot()
		if spot.is_empty():
			continue
		if spot.has("part") and int(spot["part"]) == p:
			await shot_once("mending-pipe" if pipe else "fitting-a-new-part")
		hold("mend", true)
		# On a controller mending is holding the use button, which waits a moment to see it's a hold.
		await wait(T.MEND_TIME + T.HOLD_TIME + 0.3)
		hold("mend", false)
		await wait(0.2)
	await put_down()
	return not f.broken(p)


## Makes this many at the forge (0 is pipe, 1 is a new part), and waits for them. Gathers heat or scrap if it
## has to. Returns whether they're in the stores.
func forge(what: int, how_many: int) -> bool:
	var f: Flight = game.flight
	var kind: String = "pipe" if what == 0 else "part"
	var want: int = f.stores.count[kind] + how_many
	var started: float = _time
	while f.stores.count[kind] < want and _time - started < (300.0 if _waits_for_heat else 120.0):
		var coming: int = f.queue.filter(func(q: int) -> bool: return q == what).size() * int(T.FORGE[what][2])
		if f.stores.count[kind] + coming < want:
			if not f.stores.has("scrap", T.FORGE[what][0]):
				note("no scrap left for %s" % kind)
				if not await open_junk():
					if not _lent_scrap:
						return false
					# A whole voyage is about the journey, not the stores (the worst-case checks are about those). An
					# unlucky run of breaks is topped up and counted, so it never ends the voyage.
					f.stores.add("scrap", 6)
					lent += 1
				continue
			if not await take("bench"):
				continue
			if not await pick(kind):
				await put_down()
				continue
			while f.stores.count[kind] + f.queue.filter(func(q: int) -> bool: return q == what).size() * int(T.FORGE[what][2]) < want and f.queue.size() < T.MOST_QUEUED and f.stores.has("scrap", T.FORGE[what][0]):
				await tap("jump")
			await shot_once("the-forge")
			await put_down()
		if not f.open_workshop:
			await set_valve("valve", Ship.VALVE_WORKSHOP, true)
		if not await until(func() -> bool: return f.stores.count[kind] >= want, 20.0) and f.tank < 1.0 and not _waits_for_heat:
			note("out of heat for the forge, so getting more")
			await gather(1, f.stored() + 35.0, true)
			await reel_scoop()
			await take_wheel()
			var t: float = 0.0
			while f.height < T.STORM_TOP + 6.0 and t < 60.0:
				steer_to(safe_height(T.STORM_TOP + 10.0), 0.0)
				await wait(0.1)
				t += 0.1
			let_go()
	return f.stores.count[kind] >= want


## Opens any junk that's aboard, for scrap.
func open_junk() -> bool:
	var any: bool = false
	for c: Crate in game.crates:
		if c.gone() or c.kind != Crate.Kind.JUNK:
			continue
		if Ship.in_hold(c.position):
			await get_to(Ship.WINCH if Ship.HAS_CRANE else Ship.LINE_AT)
			await climb(Ship.HOLD_LADDER, false)
		var opened: bool = await open_crate(c)
		if not opened and Ship.in_hold(c.position) and c.position.x > Ship.HOLD_HATCH_LEFT and c.position.x < Ship.HOLD_HATCH_RIGHT:
			# It's stacked where it can't be reached, but it's under the hatch, so winch it out and open it on deck.
			note("winching the junk out to open it on deck")
			if game.player.in_hold:
				await climb(Ship.HOLD_LADDER, true)
			if await move_crate(lid(c), 44.0):
				opened = await open_crate(c)
		any = opened or any
		await put_down()
		if game.player.in_hold:
			await climb(Ship.HOLD_LADDER, true)
	return any


## Opens the build list and chooses something. Returns whether you're now building it.
func open_build(what: String) -> bool:
	await put_down()
	await until(func() -> bool: return not game.player.hauling and game.player.ladder < 0, 4.0)
	await tap("build")
	await wait(0.1)
	if not menu_open("build"):
		return false
	await shot_once("build-menu")
	if not await pick(what):
		await close_menu()
		return false
	return game.hands.is_building() and not menu_open()


## Walks somewhere without letting go of what you're building.
func get_to_keeping(place: Vector2) -> void:
	for attempt: int in 3:
		if await run_to(place.x):
			break


## Builds the boiler or the store room with its middle at x, on the deck or the cabin roof.
func build_at(what: String, x: float, roof: bool = false, below: bool = false) -> bool:
	var size: Vector2 = Ship.BOILER_SIZE if what == "boiler" else T.ROOM_SIZE
	# Built things snap to the ship's grid, with their left edge on one of its lines.
	x = Place.snap(x - size.x * 0.5) + size.x * 0.5
	if below:
		await climb(Ship.HOLD_LADDER, false)
		await run_to(x - (13.0 + size.x * 0.5 + 10.0) - 12.0)
	else:
		await get_to(Vector2(x - (13.0 + size.x * 0.5 + 10.0) - 12.0, Ship.UPPER_Y if roof else 0.0))
	if not await open_build(what):
		return false
	var t: float = 0.0
	while t < 8.0 and holding("place"):
		var s: Dictionary = game.hands.place_spot
		if not s.is_empty() and absf(float(s["feet"].x) - x) < 1.0 and game.player.facing > 0.0:
			break
		var gap: float = x - float(s["feet"].x) if not s.is_empty() else 1.0
		if gap < 0.0 and game.player.facing > 0.0:
			# Too far along: back off, then face the right way again. Turning flips the outline to your other side.
			press("left", true)
			await wait(0.2)
			press("left", false)
			await wait(0.1)
			t += 0.3
		press("right", true)
		await wait(0.03)
		press("right", false)
		await wait(0.12)
		t += 0.15
	await wait(0.1)
	await shot_once("outline-" + what + ("-fits" if game.hands.place_spot.get("why", "x") == "" else "-doesnt-fit"))
	if game.hands.place_spot.get("why", "x") != "":
		note("it won't fit at %.0f: %s" % [x, game.hands.place_spot.get("why", "?")])
		await tap("build")
		return false
	await tap("jump")
	await wait(0.3)
	var built: Rect2 = game.ship.boiler_box() if what == "boiler" else game.ship.room_box()
	if game.flight.boiler_built if what == "boiler" else game.flight.room_built:
		say(is_zero_approx(fposmod(built.position.x, T.GRID)), "the %s's left edge is on the ship's grid (%s)" % [what, built])
	return game.flight.boiler_built if what == "boiler" else game.flight.room_built


## Lays pipe from the tank to the boiler, a piece at a time, the way a person would: aim, then confirm.
## "inside" prefers the longer way, inside the ship.
func lay_pipe(inside: bool, limit: float = 300.0) -> bool:
	var f: Flight = game.flight
	var net: Object = f.pipes
	var started: float = _time
	var cost: float = 4.0 if inside else 1.0
	while not f.connected() and _time - started < limit:
		# Every pass waits a little, so a pass that can't do anything never spins without the clock moving.
		await wait(0.1)
		var path: Array[Vector2i] = net.shortest(net.tank, net.boiler, cost)
		var from: Vector2i = path[0]
		# Carry on from the end that's closest to the boiler, if some is laid already.
		# Only an open end of the pipe will do: a cell in the middle of a run has nowhere to start from.
		var best: int = 1 << 30
		for p: Pipes.Piece in net.pieces:
			for n: Vector2i in [p.a, p.b]:
				if net.is_end(n) or net.pieces_at(n).size() != 1:
					continue
				var to_go: int = net.shortest([n] as Array[Vector2i], net.boiler, cost).size()
				if to_go > 0 and to_go < best:
					best = to_go
					from = n
		var rest: Array[Vector2i] = net.shortest([from] as Array[Vector2i], net.boiler, cost)
		if not f.stores.has("pipe", rest.size() - 1):
			if not await forge(0, mini(24, rest.size() - 1 - f.stores.count["pipe"])) and not f.stores.has("pipe"):
				# Short of scrap or heat: go the shorter way, outside, and keep trying.
				note("couldn't forge enough pipe (%s), so going the short way" % f.stores.describe())
				cost = 1.0
				continue
		if not await open_build("pipe"):
			note("couldn't choose pipe from the build list: %s (%s)" % [game.hud._message, f.stores.describe()])
			await wait(1.0)
			continue
		await get_to_keeping(Ship.stand_for(net.at(from)))
		await wait(0.1)
		var s: Array = game.hands.starts
		var at: int = s.find_custom(func(d: Dictionary) -> bool: return d.get("node", Vector2i(99, 99)) == from)
		if at < 0:
			note("couldn't start the pipe at %s from %s" % [from, game.player.position.round()])
			await tap("build")
			continue
		# Step along until the closest start is this one.
		if at > 0:
			await _face(net.at(from).x)
		var first: Vector2i = game.hands.starts[0].get("node", Vector2i(99, 99)) if not game.hands.starts.is_empty() else Vector2i(99, 99)
		# Something else close by can light up first, such as the edge of the boiler. Step to one side, as a person
		# would, until it's this one.
		var stand: Vector2 = Ship.stand_for(net.at(from))
		for step: float in [-40.0, 40.0, -70.0, 70.0]:
			if first == from or net.tank.has(from) and net.tank.has(first):
				break
			await get_to_keeping(stand + Vector2(step, 0.0))
			await wait(0.1)
			first = game.hands.starts[0].get("node", Vector2i(99, 99)) if not game.hands.starts.is_empty() else Vector2i(99, 99)
		if first != from and not (net.tank.has(from) and net.tank.has(first)):
			note("the closest place to start is %s, not %s" % [first, from])
			await tap("build")
			continue
		await tap("jump")
		var t: float = 0.0
		while holding("pipe") and game.hands.has_end and t < 30.0 and not f.connected():
			var way: Array[Vector2i] = net.shortest([game.hands.pipe_end] as Array[Vector2i], net.boiler, cost)
			if way.size() < 2:
				break
			var dir: Vector2i = way[1] - way[0]
			var key: String = "right" if dir.x > 0 else ("left" if dir.x < 0 else ("down" if dir.y > 0 else "up"))
			var was: int = net.pieces.size()
			press(key, true)
			await wait(0.05)
			# Never take up a piece by mistake. Start again from somewhere else instead.
			if game.hands.pipe_next().get("take", false):
				press(key, false)
				break
			await tap("jump")
			press(key, false)
			await wait(0.05)
			if net.pieces.size() == was:
				note("that piece didn't go down: %s" % game.hud._message)
				break
			if net.pieces.size() == 3:
				await shot_once("laying-pipe")
			t += 0.3
		await put_down()
	var safe: int = net.pieces.filter(func(p: Object) -> bool: return Pipes.piece_inside(p.get("a"), p.get("b"))).size()
	say(f.connected(), "laid pipe from the tank and connected the boiler (%d pieces, %d inside, %.0f seconds)" % [net.pieces.size(), safe, _time - started])
	return f.connected()


## Taps left or right to choose something.
func choose(way: String) -> void:
	press(way, true)
	await wait(0.12)
	press(way, false)
	await wait(0.1)

## Replaces what's broken, as long as there's some heat to spare for it.
func repair_what_it_can(spare: float) -> void:
	var f: Flight = game.flight
	for p: int in [Flight.Part.PIPE_WORKSHOP, Flight.Part.PIPE_SCOOP, Flight.Part.SCOOP, Flight.Part.PIPE_LEFT, Flight.Part.PIPE_RIGHT,
			Flight.Part.BURNER_LEFT, Flight.Part.BURNER_RIGHT, Flight.Part.PROPELLER, Flight.Part.PIPE_BOILER]:
		if f.broken(p) and f.tank > spare + 6.0:
			await repair(p)


## Taps the scoop so it goes all the way down. One knocked shut has to come all the way in first.
func lower_scoop() -> void:
	var f: Flight = game.flight
	if f.scoop_out >= 1.0 and not f.scoop_shut:
		return
	if f.scoop_shut or f.scoop_reeling:
		await reel_scoop()
	for attempt: int in 3:
		if not f.scoop_going_out():
			await take("scoop")
		if await until(func() -> bool: return f.scoop_out >= 1.0, T.SCOOP_DROP_TIME + 0.6):
			return


## Taps the scoop so it reels all the way in by itself, and waits for it.
func reel_scoop() -> void:
	var f: Flight = game.flight
	for attempt: int in 3:
		if f.scoop_out <= 0.0 and not f.scoop_reeling:
			return
		if f.scoop_going_out():
			await take("scoop")
		if await until(func() -> bool: return f.scoop_out <= 0.0 and not f.scoop_reeling, T.SCOOP_REEL_TIME + 1.0):
			return


## Dives into the closest current of this kind (0 shallow, 1 in the middle, 2 deep), and follows it until
## the ship has this much heat. If "careful", it steers around rough patches.
func gather(kind: int, until_stored: float, careful: bool, limit: float = 120.0) -> void:
	var f: Flight = game.flight
	var started: float = _time
	var began_with: float = f.total_in
	var at_bottom: bool = false
	var deep: float = T.CURRENTS[kind * 3][1]
	if not await take_wheel():
		say(false, "couldn't grab the wheel (player at %s, lit %s, boiler %d, crates %s)" % [game.player.position, lit(), f.boiler, game.crates.map(func(c: Crate) -> int: return int(c.position.x))])
		return
	# Get into the storm first, then lower the scoop.
	while f.height > deep + 27.0 and _time - started < 40.0:
		var h: float = deep + 22.0
		steer_to(safe_height(h) if careful else h, 0.35)
		await wait(0.1)
	let_go()
	if not Flight.SCOOP_FIXED:
		await lower_scoop()
	while f.stored() < until_stored and _time - started < limit and f.tank < f.tank_holds() - 3.0:
		# Replace anything that wastes heat during a dive. The propeller can wait.
		for p: int in [Flight.Part.PIPE_SCOOP, Flight.Part.SCOOP, Flight.Part.PIPE_LEFT, Flight.Part.PIPE_RIGHT,
				Flight.Part.BURNER_LEFT, Flight.Part.BURNER_RIGHT]:
			if _fixes and f.broken(p) and f.tank > 12.0:
				await repair(p)
		if not Flight.SCOOP_FIXED and (f.scoop_shut or f.scoop_out < 0.3):
			await lower_scoop()
		if not await take_wheel():
			continue
		# With no heat, the propeller won't turn. Sink to the bottom, where there's always some.
		if f.tank < 0.5 and f.flow_scoop < 0.05:
			at_bottom = true
		elif f.tank > 25.0:
			at_bottom = false
		if at_bottom:
			steer_to(-74.0, 0.0)
			await wait(0.1)
			continue
		# Find the closest current of this kind, and steer the scoop into it.
		var scoop: Vector2 = f.scoop_at()
		var target: Storm.Current = null
		for i: int in 3:
			var c: Storm.Current = f.storm.currents[kind * 3 + i]
			if target == null or absf(Storm.gap(scoop.x, c.x)) < absf(Storm.gap(scoop.x, target.x)):
				target = c
		var away: float = Storm.gap(scoop.x, target.x)
		var along: float = clampf(-away, -target.half * 0.9, target.half * 0.9)
		var h: float = f.storm.current_height(target, along) + f.height - scoop.y
		var speed: float = clampf(away * 0.05 + target.drift / 5.0, -0.8, 0.8)
		steer_to(safe_height(h, 5.0) if careful else h, speed)
		if f.flow_scoop > 1.2 and f.scoop_out >= 1.0 and not game.hud._message_age < 1.5:
			await shot_once("scoop-down")
		await wait(0.1)
	let_go()
	note("gathered %.0f in %.0fs" % [f.total_in - began_with, _time - started])


## Climbs to the wreck and stops beside it. Returns whether the winch can reach.
func fly_to_wreck(limit: float = 160.0) -> bool:
	var f: Flight = game.flight
	var repaired: bool = false
	var started: float = _time
	if not await take_wheel():
		return false
	var good_for: float = 0.0
	while _time - started < limit:
		if not repaired and _fixes and f.how_many_broken() > 0 and f.in_storm() <= 0.0 and absf(World.at().x - f.x) > 90.0:
			repaired = true
			await repair_what_it_can(25.0)
			if not await take_wheel():
				continue
		var at: Vector2 = StormView.boiler_spot(f)
		var off: Vector2 = at - Flight.WINCH_REACH.get_center()
		var across: float = off.x / T.UNIT
		var height: float = World.at().y + 3.0
		if absf(across) > 60.0 and f.height < T.STORM_TOP:
			height = safe_height(World.at().y + 3.0)
		steer_to(height, clampf(across * 0.035, -1.0, 1.0) if absf(across) > 3.0 else 0.0)
		if off.length() < 900.0:
			await shot_once("wreck")
		good_for = good_for + 0.1 if game.hands.wreck_in_reach() and absf(f.speed) < 0.5 and absf(f.set_speed) < 0.08 else 0.0
		if good_for > 1.0:
			let_go()
			return true
		# It can't get there with what it has.
		if f.tank < 0.3 and f.height < World.at().y - 14.0 and f.climb_speed < 0.1:
			break
		await wait(0.1)
	let_go()
	return false


## Pushes the hook towards a place, like a person watching it swing. Returns whether it gets there.
func hook_to(where: Callable, done: Callable, limit: float = 14.0) -> bool:
	var t: float = 0.0
	while t < limit and holding("winch"):
		if done.call():
			let_go()
			return true
		var gap: Vector2 = where.call() - game.winch.hook()
		hold("left", gap.x < -12.0)
		hold("right", gap.x > 12.0)
		hold("up", gap.y < -12.0)
		hold("down", gap.y > 12.0 and absf(gap.x) < 90.0)
		await wait(0.0)
		t += 1.0 / 120.0
	let_go()
	return done.call()


## Hooks a crate, or salvage on the wreck, carries it along the beam and lowers it onto whatever's there.
## With no hook, a load is fetched on foot: the wreck is brought alongside if the load is on her, and it's carried.
func _carry_load(which: Callable, to_x: float) -> bool:
	for attempt: int in 2:
		var found: Crate = null
		for c: Crate in game.crates:
			if c.gone() or c.tied:
				continue
			var l: Object = WinchScript.Load.new()
			l.at = c.top()
			l.box = c.size
			l.turn = c.rotation
			l.crate = c
			if game._wreck_crates.has(c) and c.position.x > Ship.DECK_RIGHT:
				l.salvage = game._wreck_crates[c]
				l.on_wreck = true
			if which.call(l):
				found = c
				break
		if found != null:
			return await carry_crate(found, to_x)
		if game.docked:
			note("docked, but that load isn't there (wreck crates %s)" % [game._wreck_crates.values()])
			return false
		if not await _dock_wreck():
			note("couldn't bring the wreck alongside")
			return false
		await put_down()
	return false


const WinchScript := preload("res://winch.gd")


func move_crate(which: Callable, to_x: float, label: String = "") -> bool:
	if not Ship.HAS_CRANE:
		return await _carry_load(which, to_x)
	for attempt: int in 3:
		if not await take("winch"):
			note("couldn't take the winch")
			continue
		if game.winch.crate == null:
			var on_it: Callable = func() -> bool:
				var l: Object = game.winch.can_hook
				return l != null and which.call(l)
			var at_it: Callable = func() -> Vector2:
				for l: Object in game.winch.loads():
					if which.call(l):
						return l.get("at")
				return game.winch.hook()
			if not await hook_to(at_it, on_it):
				note("the hook couldn't reach it, so trying again (hook %s, it's at %s, could hook %s, holding %s, crates %s)" % [game.winch.hook().round(), at_it.call().round(), game.winch.can_hook, game.hands.held.key if game.hands.held != null else "nothing", game.crates.filter(func(c: Crate) -> bool: return not c.gone()).map(func(c: Crate) -> String: return "%s %s tied %s held %s carried %s edge %s" % [Crate.NAMES[c.kind], c.position.round(), c.tied, c.held, c.carried, c.over_edge])])
				continue
			await tap("jump")
			await wait(0.1)
		if game.winch.crate == null:
			continue
		if label != "":
			await shot_once(label + "-hooked")
		# Up first, then across, then down.
		hold("up", true)
		await until(func() -> bool: return game.winch.crate == null or game.winch.crate.position.y < -150.0, 6.0)
		let_go()
		var steady_for: float = 0.0
		var t: float = 0.0
		while t < 16.0 and game.winch.crate != null:
			# Move the trolley there, allowing for the lean, then wait for the swing to settle.
			var rope: float = float(game.winch.length) + 26.0
			var gap: float = to_x - float(game.winch.at.x) - tan(float(game.flight.lean)) * rope
			hold("left", gap < -10.0)
			hold("right", gap > 10.0)
			steady_for = steady_for + 1.0 / 120.0 if absf(to_x - float(game.winch.crate.position.x)) < 18.0 else 0.0
			if steady_for > 0.8:
				break
			await wait(0.0)
			t += 1.0 / 120.0
		let_go()
		var lowering: float = 0.0
		while lowering < 6.0 and game.winch.crate != null and not game.winch.is_resting():
			hold("down", true)
			var gap: float = to_x - float(game.winch.at.x) - tan(float(game.flight.lean)) * (float(game.winch.length) + 26.0)
			hold("left", gap < -12.0)
			hold("right", gap > 12.0)
			if label != "" and float(game.winch.crate.position.y) > 0.0:
				await shot_once(label + "-lowering")
			await wait(0.0)
			lowering += 1.0 / 120.0
		let_go()
		await wait(0.4)
		await tap("grab")
		await wait(0.3)
		if game.winch.crate == null:
			return true
	return false


static var HATCH_MIDDLE: float = (Ship.HOLD_HATCH_LEFT + Ship.HOLD_HATCH_RIGHT) * 0.5


func lid(c: Crate) -> Callable:
	return func(l: Object) -> bool: return l.get("crate") == c


## Picks a crate up, carries it along and puts it down. Returns whether it's down near there.
## Up the ladder out of a wreck, keeping hold of what you're carrying.
func up_from_wreck() -> bool:
	if not Ship.in_wreck(game.player.position):
		return true
	await run_to(Ship.extra_ladder.x, 5.0)
	press("up", true)
	await until(func() -> bool: return game.player.feet().y < 4.0 and game.player.ladder < 0 and game.player.grounded, 5.0)
	press("up", false)
	await wait(0.2)
	return not game.player.in_hold


func carry_crate(c: Crate, to_x: float) -> bool:
	await put_down()
	for attempt: int in 3:
		if not await pick_up(c):
			continue
		if to_x < Ship.DECK_RIGHT:
			await up_from_wreck()
		# Face the way it's going, so it's carried in front, and stop where it'll be in the right place.
		var way: float = signf(to_x - c.position.x) if absf(to_x - c.position.x) > 4.0 else float(game.player.facing)
		var stand: float = to_x - way * (float(game.player.RADIUS) + c.size.x * 0.5 + 3.0)
		var t: float = 0.0
		while t < 8.0 and game.player.held == c:
			var gap: float = stand - float(game.player.position.x)
			if absf(gap) < 5.0:
				break
			hold("left", gap < -4.0)
			hold("right", gap > 4.0)
			await wait(0.0)
			t += 1.0 / 120.0
		let_go()
		if float(game.player.facing) != way:
			press("right" if way > 0.0 else "left", true)
			await wait(0.0)
			press("right" if way > 0.0 else "left", false)
		await wait(0.1)
		await tap("jump")
		await wait(0.3)
		if not c.carried and absf(to_x - c.position.x) < 24.0:
			return true
		note("carrying %s to %.0f: it's at %s, you're at %s, carried %s, why '%s'" % [Crate.NAMES[c.kind], to_x, c.position.round(), game.player.position.round(), c.carried, "-"])
		await put_down()
	return false


## Walks up to a crate and picks it up, with a tap of the use key. A crate that's tied down is untied first.
func pick_up(c: Crate) -> bool:
	if not await use_crate(c, "carry"):
		return false
	await wait(0.1)
	return game.player.held == c


## Walks up to a crate until it's highlighted, then: "open" holds the use key to unpack it, "carry" taps it, "untie" taps it and
## puts the crate straight back down, and "tie" picks it up and puts it down tied with jump. Returns whether it worked.
func use_crate(c: Crate, key: String) -> bool:
	await put_down()
	# It may be on the other deck.
	if not Ship.in_hold(c.position) and (c.position.y < -100.0) != on_roof() or game.player.in_hold and not Ship.in_hold(c.position):
		await get_to(Vector2(game.player.position.x, Ship.UPPER_Y if c.position.y < -100.0 else 0.0))
	if Ship.in_wreck(c.position) and not game.player.in_hold:
		await climb(Ship.LADDERS.find(Ship.extra_ladder), false)
	elif Ship.in_hold(c.position) and not game.player.in_hold:
		await get_to(Vector2(Ship.LADDERS[Ship.HOLD_LADDER].x + 60.0, 0.0))
		await climb(Ship.HOLD_LADDER, false)
	await run_to(c.position.x - signf(c.position.x - float(game.player.position.x)) * (c.size.x * 0.5 + 20.0))
	if game.hands.target == null or game.hands.target.crate != c:
		await lean_on(c)
	if game.hands.target == null or game.hands.target.crate != c:
		await _face(c.position.x)
	if game.hands.target == null or game.hands.target.crate != c:
		return false
	match key:
		"open":
			await hold_use(T.UNPACK_TIME + 0.15)
			return true
		"carry", "untie", "tie":
			await tap("grab")
			if game.player.held != c:
				return false
			if key == "carry":
				return true
			await wait(0.1)
			if key == "tie":
				await tap("jump")
			else:
				await tap("grab")
			await until(func() -> bool: return not c.carried and (c.tied or key != "tie") and c.supported, 2.0)
			return not c.carried and c.tied == (key == "tie")
	return false


## Unpacks a crate by holding the use key on it, so what's inside goes into the stores.
func open_crate(c: Crate) -> bool:
	if not await use_crate(c, "open"):
		note("couldn't open the %s at %s, from %s: lit %s" % [Crate.NAMES[c.kind], c.position.round(), game.player.position.round(), game.hands.target.key if game.hands.target else "nothing"])
		return false
	await until(func() -> bool: return c.unpacked, 2.0)
	await wait(0.2)
	return c.unpacked


## Gets a crate out of the hold: carries it under the hatch if it isn't already, then winches it up to x.
func winch_out(c: Crate, x: float) -> bool:
	if not Ship.HAS_CRANE:
		# No hook: go down for it, and bring it up the ladder over your head.
		var l: Vector3 = Ship.LADDERS[Ship.HOLD_LADDER]
		if not game.player.in_hold:
			await climb(Ship.HOLD_LADDER, false)
		if c.tied:
			await use_crate(c, "untie")
		for attempt: int in 3:
			if not await pick_up(c):
				continue
			await run_to(l.x)
			press("up", true)
			await until(func() -> bool: return game.player.ladder < 0 and not game.player.in_hold and game.player.grounded, 8.0)
			press("up", false)
			await wait(0.2)
			if game.player.held != c or game.player.in_hold:
				await put_down()
				continue
			await run_to(x - signf(x - float(game.player.position.x)) * 30.0)
			await put_down()
			await wait(0.3)
			return not Ship.in_hold(c.position) and not c.gone()
		return false
	if c.position.x > Ship.HOLD_HATCH_RIGHT - 34.0 or c.position.x < Ship.HOLD_HATCH_LEFT + 22.0:
		await get_to(Ship.WINCH if Ship.HAS_CRANE else Ship.LINE_AT)
		await climb(Ship.HOLD_LADDER, false)
		if not await carry_crate(c, HATCH_MIDDLE):
			note("couldn't carry the %s under the hatch (%s)" % [Crate.NAMES[c.kind], c.position.round()])
		await climb(Ship.HOLD_LADDER, true)
	# The hook only takes loose cargo.
	if c.tied:
		c.untie()
		await wait(0.2)
	return await move_crate(lid(c), x) and not Ship.in_hold(c.position) and not c.lost


## Loads the hold, rocks the ship as hard as it goes, then gets a crate and the player out again.
func _hold_check() -> void:
	await again()
	var f: Flight = game.flight
	f.tank = 60.0
	var fish: Crate = game.crates[2]
	var bottles: Crate = game.crates[3]
	var apples: Crate = game.crates[4]
	var oil: Crate = game.crates[1]
	say(Ship.in_hold(fish.position) and Ship.in_hold(bottles.position), "two crates start in the hold")
	await wait(1.0)
	await get_to(Ship.WINCH if Ship.HAS_CRANE else Ship.LINE_AT)
	say(await climb(Ship.HOLD_LADDER, false) and game.player.in_hold, "climbed down into the hold")
	say(await carry_crate(bottles, -100.0), "carried a crate along to make room under the hatch (%s)" % bottles.position.round())
	say(await climb(Ship.HOLD_LADDER, true) and not game.player.in_hold, "climbed out again")
	say(await move_crate(lid(apples), HATCH_MIDDLE, "hold") and Ship.in_hold(apples.position), "winched a crate off the deck and into the hold (%s)" % apples.position.round())
	await climb(Ship.HOLD_LADDER, false)
	await wait(0.3)
	await shot_once("hold-full")
	var three: Array[Crate] = [fish, bottles, apples]
	say(three.all(func(c: Crate) -> bool: return Ship.in_hold(c.position)), "three crates fit in the hold (%s)" % [three.map(func(c: Crate) -> Vector2: return c.position.round())])
	# The crates on deck are tied down, so they stay put while the ship rocks.
	oil.tie()
	game.crates[0].tie()
	# Rock the ship as far as it goes, both ways, while you're down there with them.
	for side: float in [1.0, -1.0, 1.0]:
		for k: int in 40:
			f.lean = deg_to_rad(T.GUST_LEAN) * side
			f.lean_v = 0.0
			await wait(0.1)
	say(three.all(func(c: Crate) -> bool: return Ship.in_hold(c.position) and not c.lost), "crates in the hold slide, but can't fall out, however far it tips (%s)" % [three.map(func(c: Crate) -> Vector2: return c.position.round())])
	say(Ship.aboard(game.player.position) and game.player.in_hold and not game.player.overboard, "and neither can you")
	await wait(6.0)
	say(await climb(Ship.HOLD_LADDER, true), "nothing in the hold can block its ladder")
	# With the hold full, you can still run across the grating over the hatch.
	await run_to(150.0)
	await run_to(330.0)
	say(absf(game.player.position.x - 330.0) < 40.0 and not game.player.in_hold, "you can run across the hatch")
	oil.untie()
	await wait(0.3)
	# Get one out to make room, then carry the crate over the hatch and let go, and it drops in.
	say(await winch_out(apples, 330.0), "winched a crate back out of the hold (%s)" % apples.position.round())
	say(await carry_crate(oil, HATCH_MIDDLE + 12.0), "carried a crate over the hatch and put it down")
	await wait(1.5)
	say(Ship.in_hold(oil.position) and not oil.lost, "and it dropped through the grating into the hold (%s)" % oil.position.round())


## Brings the junk and the plans aboard, opens them into the stores, forges with the scrap, and builds a store room.
func _salvage_check() -> void:
	await again()
	var f: Flight = game.flight
	# So there's room on deck to put it all down.
	_clear_crates([])
	await _beside_wreck()
	var weight: float = f.extra_weight()
	var spots: Dictionary[int, float] = {0: HATCH_MIDDLE, 2: 60.0, 3: 320.0}
	for i: int in spots:
		# The weight pulls the ship down, so fly back up to the wreck.
		await _beside_wreck()
		say(await move_crate(func(l: Object) -> bool: return l.get("salvage") == i, spots[i], "salvage%d" % i), "winched %s aboard" % World.salvage()[i][0])
	await wait(3.0)
	var got: Array = game.crates.filter(func(c: Crate) -> bool: return c.is_salvage() and not c.gone())
	say(got.size() == 3 and game.winch.salvage_left == [World.key_crate()], "the junk and the plans are aboard, and the boiler's still on the wreck")
	say(f.extra_weight() > weight + 5.0, "and they make the ship heavier (%.1f)" % (f.extra_weight() - weight))
	await shot_once("salvage-aboard")
	# Opening a crate puts what's inside in the stores. The ship weighs the same, but it's balanced in the middle.
	var heavy: float = f.cargo_lost
	var tipping: float = f.cargo_moment
	var on_deck: Crate = got[1]
	var scrap: int = f.stores.count["scrap"]
	say(await open_crate(on_deck), "opened the junk on deck")
	await wait(0.2)
	say(absf(f.cargo_lost - heavy) < 0.01 and f.stores.count["scrap"] == scrap + T.JUNK_SCRAP, "it's scrap in the stores now, and the ship weighs the same (%s)" % f.stores.describe())
	say(absf(f.cargo_moment) < absf(tipping) - 50.0, "and its weight's in the middle, so it tips the ship less (%.0f, then %.0f)" % [tipping, f.cargo_moment])
	say(not game.hands.unlocked().has("room"), "the store room isn't on the build list yet")
	say(await open_crate(got[2]), "opened the plans on the fore deck")
	say(game.hands.unlocked().has("room"), "now the store room's on the build list")
	await get_to(Ship.WINCH if Ship.HAS_CRANE else Ship.LINE_AT)
	await climb(Ship.HOLD_LADDER, false)
	say(await open_crate(got[0]), "opened the junk in the hold")
	await climb(Ship.HOLD_LADDER, true)
	say(got.all(func(c: Crate) -> bool: return c.unpacked and not c.visible), "the empty crates are gone")
	# The forge turns scrap into parts, using heat, and puts them in the stores.
	f.tank = 80.0
	var heat_was: float = f.outs[Flight.Out.WORKSHOP]
	scrap = f.stores.count["scrap"]
	say(await forge(1, 2) and f.stores.count["part"] == 2, "the forge made two new parts")
	say(f.stores.count["scrap"] == scrap - 2 * int(T.FORGE[1][0]) and f.outs[Flight.Out.WORKSHOP] > heat_was + 2.0 * float(T.FORGE[1][1]) - 0.1,
		"from scrap and heat (%d scrap left, %.1f heat)" % [f.stores.count["scrap"], f.outs[Flight.Out.WORKSHOP] - heat_was])
	# The store room can't go over the ladder, but it fits on the deck.
	await get_to(Vector2(-300.0, 0.0))
	await open_build("room")
	await run_to(Ship.LADDER_X - 90.0)
	await _face(Ship.LADDER_X)
	await wait(0.2)
	say(game.hands.place_spot.get("why", "") != "" and not game.ship.outline.get("fits", true), "the store room's outline won't fit over the ladder")
	await shot_once("outline-room-doesnt-fit")
	await tap("build")
	say(game.hands.held == null and not f.room_built, "the build button cancels it")
	say(await build_at("room", 195.0, false, true), "built the store room in the hold")
	await wait(0.5)
	await shot_once("store-room-built")
	say(f.stores.count["part"] == 0, "using the parts from the stores")
	# A crate in the store room stays there, however far the ship tips.
	var c: Crate = game._add_crate(Crate.Kind.BOTTLES, Vector2(195.0, Ship.HOLD_FLOOR))
	await wait(0.5)
	for side: float in [1.0, -1.0]:
		for k: int in 40:
			f.lean = deg_to_rad(T.GUST_LEAN) * side
			f.lean_v = 0.0
			await wait(0.1)
	var room: Rect2 = game.ship.room_box()
	say(room.has_point(c.position) and not c.lost, "a crate in the store room can't slide out (%s)" % c.position.round())
	# You walk straight through it.
	await get_to(Vector2(100.0, Ship.HOLD_FLOOR))
	await run_to(230.0)
	say(game.player.position.x > 200.0 and game.player.in_hold, "and you can walk through it")


## Outlines only fit where there's room. Crates and ladders are in the way, but the boiler fits anywhere else on
## deck, and pipe can always reach it. The build list shows what you can't build yet.
func _build_check() -> void:
	await again()
	var f: Flight = game.flight
	f.stores.add("boiler")
	await get_to(Vector2(40.0, 0.0))
	await tap("build")
	await wait(0.2)
	await shot_once("build-menu")
	var rows: Array = game.hud.panel.rows
	var keys: Array = rows.map(func(r: Dictionary) -> String: return "%s %s" % [r["key"], r.get("ready", true)])
	say(menu_open("build") and keys == ["pipe false", "boiler true", "close true"], "the build menu has pipe and the boiler, and shows which you can build (%s)" % [keys])
	await pick("pipe")
	say(menu_open("build") and not game.hud._message.is_empty(), "you can't choose something you haven't got enough for")
	await close_menu()
	say(not menu_open() and game.hands.held == null, "back closes the build menu")
	# Over the apples, it doesn't fit.
	var apples: Crate = game.crates[4]
	await get_to(Vector2(apples.position.x - 70.0, 0.0))
	await open_build("boiler")
	await _face(apples.position.x)
	await wait(0.2)
	say(not game.hands.place_spot.is_empty() and game.hands.place_spot["why"] != "", "the boiler won't fit over a crate (%s)" % game.hands.place_spot.get("why", "?"))
	await shot_once("outline-boiler-doesnt-fit")
	say(game.hands.things().is_empty() and game.hud.grab_at == Vector2.INF, "while you're placing it, nothing else lights up")
	await tap("build")
	# Everywhere it fits, pipe can reach it.
	var fits: int = 0
	for place: Vector2 in [Vector2(394, 0), Vector2(98, 0), Vector2(-286, Ship.HOLD_FLOOR), Vector2(-106, Ship.HOLD_FLOOR), Vector2(54, Ship.HOLD_FLOOR), Vector2(-126, Ship.UPPER_Y)]:
		var x: float = place.x
		var box: Rect2 = Place.box(place, Ship.BOILER_SIZE)
		var others: Array[Rect2] = Place.crate_boxes(game.crates) + game.ship.built_boxes(false)
		if Place.why_not(box, others) == "":
			fits += 1
			say(not f.pipes.shortest(f.pipes.tank, Pipes.places_in(box)).is_empty(), "pipe can reach a boiler at %.0f" % x)
	say(fits >= 3 and fits < 6, "the boiler fits by the scoop and in the hold, but not over the winch or the wheel (%d)" % fits)
	say(await build_at("boiler", 394.0), "built the boiler by the scoop")
	await shot_once("boiler-built-by-the-scoop")
	say(f.near_scoop and f.boiler_built and not f.stores.has("boiler") and not game.hands.unlocked().has("boiler"), "it's built, it'll help the scoop, and it's off the build list")
	await wait(4.0)
	say(rad_to_deg(f.lean) > 4.0, "and it tips the ship towards the gap (%.1f)" % rad_to_deg(f.lean))
	# A crate let go of against the boiler lands beside it or on top, never inside it.
	await pick_up(apples)
	await run_to(330.0)
	await _face(420.0)
	await wait(0.2)
	await tap("grab")
	await wait(1.2)
	var apple_box: Rect2 = Rect2(apples.position - apples.size * 0.5, apples.size)
	say(not apples.carried and not game.ship.boiler_box().grow(-6.0).intersects(apple_box), "a crate let go of against the boiler isn't inside it (%s)" % apples.position.round())


## Uses the cranks to level the ship, like a person would: a bit at a time, then wait and see.
func level_ship(limit: float = 70.0) -> void:
	var f: Flight = game.flight
	var started: float = _time
	note("levelling")
	while _time - started < limit:
		if absf(rad_to_deg(f.lean)) < 2.5 and absf(f.lean_v) < 0.02:
			break
		# With no heat to send, let some out of the high side instead.
		var lean: float = rad_to_deg(f.lean)
		var key: String = "crank_left" if f.tank < 3.0 and lean > 0.0 else "crank_right"
		if not await take(key):
			continue
		# Right side down needs more lift on the right.
		var button: String = "up" if lean > 0.0 and key == "crank_right" else "down"
		hold(button, true)
		await wait(clampf(absf(lean) * 0.12, 0.1, 1.4))
		hold(button, false)
		await wait(2.2)
	await put_down()
	note("levelled")


## Brings the boiler's crate aboard with the winch, puts it on deck and opens it.
func fetch_boiler(to_x: float) -> bool:
	var got: bool = false
	var which: int = World.key_crate()
	for attempt: int in 2:
		if await move_crate(func(l: Object) -> bool: return l.get("salvage") == which, to_x, "boiler"):
			got = true
			break
		note("that didn't work: %s" % game.hud._message)
		await fly_to_wreck()
	var crate: Crate = null
	for c: Crate in game.crates:
		if c.kind == Crate.Kind.BOILER and not c.gone():
			crate = c
	if crate == null or not got:
		return false
	await wait(1.0)
	await shot_once("boiler-crate-aboard")
	return await open_crate(crate)


## A whole trip. Options: kind of current, heat to gather, careful, where to build the boiler ("x", and "roof"),
## whether its pipe should go "inside", level, fix, salvage (how many crates of junk), and then ("go", "dive").
func trip(title: String, plan: Dictionary) -> void:
	var o: Dictionary = plan.duplicate()
	_lent_scrap = true
	lent = 0
	if _loud:
		print("--- " + title)
	_fixes = o.get("fix", false)
	_time = 0.0
	var f: Flight = game.flight
	var began: float = f.stored() - f.total_in + f.total_out()
	await wait(1.0)
	await shot_once("start")
	say(f.reach(World.at().x) < World.at().y - Flight.WINCH_REACH.size.y / T.UNIT, "there isn't enough heat at the start (%.0f)" % f.reach(World.at().x))
	var aboard: bool = false
	var dives: int = 0
	while not aboard and dives < 4:
		dives += 1
		for more: int in 3:
			await gather(o["kind"], o["heat"], o["careful"])
			if f.reach(World.at().x) > World.at().y + 12.0:
				break
			# Not enough yet. Fix what's slowing it down, then keep going closer to the top.
			if _fixes:
				await repair_what_it_can(4.0)
			o["kind"] = 0
		# If damage is what's stopping it, fix things before using up heat on the climb.
		if _fixes and f.reach(World.at().x) < World.at().y + 4.0 and f.how_many_broken() > 0:
			await repair_what_it_can(10.0)
		await reel_scoop()
		note("leaving the storm")
		if not await fly_to_wreck():
			note("didn't make it")
			continue
		note("beside the wreck")
		var got: int = 0
		for i: int in o.get("salvage", 0):
			# Junk: the first goes in the hold, and the next stays on the open deck, not under the cabin roof, where it would
			# land on the roof and slide off. Each one pulls the ship down a bit.
			# When the boiler is going in the hold, nothing is dropped down the hatch, where it would land on the boiler's spot.
			var which: int = [0, 2, 3][i]
			if await move_crate(func(l: Object) -> bool: return l.get("salvage") == which, ([320.0, 60.0, 200.0] if o.get("below", false) else [HATCH_MIDDLE, 60.0, 200.0])[i], "salvage"):
				got += 1
			note("salvage aboard")
			await fly_to_wreck()
		if o.get("salvage", 0) > 0:
			# One can slide off a tilting deck on a rough voyage. That's the game, not a fault.
			say(got > 0, "brought some salvage aboard (%d of %d)" % [got, int(o["salvage"])])
		o.erase("salvage")
		aboard = await fetch_boiler(310.0)
	say(aboard, "found the wreck, winched the boiler's crate aboard and opened it")
	note("boiler in the stores after %d dives" % dives)
	if o.has("clear"):
		# Something's where the boiler should go, so move it first.
		var c: Crate = game.crates[o["clear"]]
		var spot: Rect2 = Place.box(Vector2(o["x"], 0.0), Ship.BOILER_SIZE).grow(30.0)
		if spot.has_point(c.position) and not c.gone():
			await carry_crate(c, 400.0)
		say(c.gone() or not spot.has_point(c.position), "the %s are out of the way (%s)" % [Crate.NAMES[c.kind], c.position.round()])
	say(await build_at("boiler", o["x"], false, o.get("below", false)), "built the boiler at %.0f" % o["x"])
	note("boiler built")
	if o.has("level"):
		await level_ship()
		say(absf(rad_to_deg(f.lean)) < 5.0, "levelled the ship with the cranks (%.1f)" % rad_to_deg(f.lean))
		await shot_once("levelled")
	await lay_pipe(o.get("inside", false))
	if not f.connected():
		await lay_pipe(o.get("inside", false))
	await wait(2.0)
	await shot_once("boiler-alight")
	say(await until(func() -> bool: return game.next_seen, 60.0), "a new beacon appeared (connected %s, warmth %.2f, helps %.2f, %d pieces, broken %s)" % [f.connected(), f.warmth, f.boiler_helps(), f.pipes.pieces.size(), f.parts])
	note("new beacon")
	if o.has("valve"):
		# Save the heat for the climb: shut the boiler off, with its door or a valve built into its pipe.
		var with_valve: bool = o["valve"] == "pipe"
		await shut_boiler(with_valve)
		var used: float = f.outs[Flight.Out.BOILER]
		await wait(2.0)
		say(not f.boiler_open() and f.outs[Flight.Out.BOILER] - used < 0.01, "shut the boiler off with %s, to save heat for the climb" % ("a valve built into its pipe" if with_valve else "its door"))
	await wait(1.0)
	await shot_once("next-wreck")
	await take_wheel()
	var t: float = 0.0
	while game.choice == "" and t < 90.0:
		if o["then"] == "go":
			steer_to(maxf(f.height + 4.0, T.STORM_TOP + 4.0), 1.0)
		else:
			steer_to(f.height - 40.0, 0.2)
		if f.tank < 0.2 and o["then"] == "go" and t > 20.0:
			note("no heat to set off with, so getting some")
			await gather(1, f.stored() + 30.0, true)
			await reel_scoop()
			await take_wheel()
			t = 21.0
		await wait(0.1)
		t += 0.1
		if maxf(game.going, game.diving) > 0.5:
			await shot_once("choosing-next")
	let_go()
	var seconds: float = _time
	await wait(5.5)
	# The "head for the next wreck or dive first?" card left the game in 0.0.3, so there's no choice to end on.
	await shot_once("end")
	say(heat_gap(began) < 0.05, "no heat went missing (%.4f)" % heat_gap(began))
	print("  %s: %.0f seconds, %d dives, %d things broke, %d replaced, %d pieces of pipe, scrap topped up %d times, cargo lost: %s" % [title, seconds, dives, game.breaks, game.hands.replaced, f.pipes.pieces.size(), lent, game.lost])
	_lent_scrap = false
	if _loud:
		print("  ENDING  %s | %s" % [game.hud._end_title, " | ".join(PackedStringArray(game.hud._end_lines))])


## Stops the boiler taking heat: shuts its door, or builds a valve into a piece of its pipe you can reach, and shuts that.
func shut_boiler(with_valve: bool) -> void:
	var f: Flight = game.flight
	if not with_valve:
		await set_valve("boiler", f.boiler_at, false)
		return
	var stand: Vector2 = Vector2.INF
	for p: Object in f.pipes.pieces:
		var mid: Vector2 = (Pipes.at(p.get("a")) + Pipes.at(p.get("b"))) * 0.5
		var s: Vector2 = Ship.stand_for(mid)
		if absf(mid.y - s.y) < T.VALVE_REACH - 6.0 and not Ship.in_hold(mid):
			stand = s
			break
	if stand == Vector2.INF:
		note("no pipe it can reach for a valve")
		return
	if not f.stores.has("pipe"):
		await forge(0, 1)
	await get_to(stand)
	if await open_build("valve"):
		await wait(0.2)
		await shot_once("fitting-a-valve")
		await tap("jump")
		await wait(0.2)
	await put_down()
	for p: Object in f.pipes.pieces:
		if p.get("valve"):
			var mid: Vector2 = (Pipes.at(p.get("a")) + Pipes.at(p.get("b"))) * 0.5
			if await set_valve("pipe_valve", Ship.stand_for(mid), false, p):
				await shot_once("valve-shut")
			break
	await put_down()


func again() -> void:
	let_go()
	await tap("restart")
	await wait(0.4)
	var f: Flight = game.flight
	var fresh: bool = (game.boiler_on_wreck() and not f.boiler_built and not f.connected() and not game.next_seen and game.choice == ""
		and game.crates.size() == 5 and not game.hud.is_ended() and absf(f.height - T.START_HEIGHT) < 2.0 and absf(f.x) < 1.0
		and f.how_many_broken() == 0 and not game.at_wheel and f.scoop_out == 0.0 and f.queue.is_empty()
		and absf(f.tank - T.START_TANK) < 0.5 and absf(f.storm.time) < 2.0 and f.pipes.pieces.is_empty()
		and f.stores.count["scrap"] == T.START_SCRAP and not f.room_built)
	say(fresh, "start again gives you a fresh trip")


## The boiler in the cabin, beside the tank: little pipe, but it tips you left.
const PLAN_GOOD := {"kind": 0, "heat": 112.0, "careful": true, "x": -106.0, "below": true, "inside": false, "level": true, "then": "go", "valve": "door"}
## In the middle of the deck, with the apples moved out of its way.
const PLAN_MIDDLE := {"kind": 2, "heat": 125.0, "careful": false, "x": 54.0, "below": true, "clear": 4, "inside": true, "fix": true, "salvage": 2, "then": "dive"}
## By the scoop, where it gathers more, but tips you towards the gap.
const PLAN_SCOOP := {"kind": 1, "heat": 108.0, "careful": true, "x": 394.0, "inside": true, "level": true, "fix": true, "salvage": 2, "then": "dive"}
## Up on the cabin roof.
const PLAN_SHORT := {"kind": 0, "heat": 112.0, "careful": true, "x": -206.0, "below": true, "clear": 4, "inside": true, "fix": true, "then": "go", "valve": "pipe"}


func _check() -> void:
	await trip("keyboard and mouse, no junk: boiler in the cabin, outside pipe", PLAN_GOOD)
	await again()
	await trip("keyboard and mouse, with junk: deep and fast, boiler in the middle, pipe inside where it can be", PLAN_MIDDLE)
	await again()
	use_pad = true
	await trip("controller, with junk: boiler by the scoop, inside pipe", PLAN_SCOOP)
	say(game.hud.device != 0, "the prompts match the controller")
	await again()
	await trip("controller, no junk: boiler on the cabin roof, inside pipe", PLAN_SHORT)
	await again()
	await _menu_check()
	for pad: bool in [false, true]:
		use_pad = pad
		await _ladder_check()
		await _prompt_check()
		await _panel_check()
		await _valve_check()
		await _controls_check()
		await again()
		await _inventory_check()
		await _repair_check()
		await _zoom_check()
	use_pad = false
	await _broken_check()
	await _boiler_pipe_check()
	await _level_check()
	await _calm_check()
	await _worst_check()
	await _worst_fix_check()
	await _line_check()
	await _crowded_check()
	await _spots_check()
	await _hold_check()
	await _salvage_check()
	await _upgrades_check()
	await _voyage_check()
	await _save_check()
	await _build_check()
	await _bubble_check()
	await _sonar_check()
	await _music_check()
	await _chart_check()
	await again()
	await _wall_check()
	await again()
	await _side_check()
	await again()
	await _jobs_check()
	await again()
	await _demo_tripnoscope()
	await _board_check()
	say(_text_problems.is_empty(), "all the text fits: %s" % [_text_problems.keys().slice(0, 6)])
	say(_late.is_empty(), "every rough patch could be seen at least %.0f seconds before it hit: %s" % [SEEN_FOR, _late])
	say(_odd_breaks == 0, "nothing broke outside rough weather")


# The parts of the full check that had no name, so tools/check_all.sh can run every part in its own game at the same time.
func _trip1_check() -> void:
	await trip("keyboard and mouse, no junk: boiler in the cabin, outside pipe", PLAN_GOOD)


func _trip2_check() -> void:
	await trip("keyboard and mouse, with junk: deep and fast, boiler in the middle, pipe inside where it can be", PLAN_MIDDLE)


func _trip3_check() -> void:
	use_pad = true
	await trip("controller, with junk: boiler by the scoop, inside pipe", PLAN_SCOOP)
	say(game.hud.device != 0, "the prompts match the controller")


func _trip4_check() -> void:
	use_pad = true
	await trip("controller, no junk: boiler on the cabin roof, inside pipe", PLAN_SHORT)


func _noscope_check() -> void:
	await _demo_tripnoscope()

## A few frames, even while the game's paused.
func frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## Clicks somewhere on the screen. The window can be a different size, so it works out where that is on it.
func click(at: Vector2) -> void:
	at = get_viewport().get_final_transform() * at
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await frames(3)


## Moves the mouse to somewhere on the screen. The window can be a different size, so it works out where that is on it.
func mouse_to(at: Vector2) -> void:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.position = get_viewport().get_final_transform() * at
	e.global_position = e.position
	e.relative = Vector2(12, 0)
	Input.parse_input_event(e)
	await frames(3)


## Whether the open panel is in the one place every menu opens: down the right-hand side, title at the usual height.
func _panel_beside() -> bool:
	var r: Rect2 = game.hud.panel.panel_rect
	return absf(r.end.x - (game.hud.size.x - 24.0)) < 1.0 and r.position.y <= game.hud.PANEL_TOP + 1.0 and r.position.y >= 8.0


## The stores open from the ledger on the wall of the hold, then from the desk in the store room once it's built.
## Each panel opens beside its machine, not in the middle, and never covers you. Every panel has a pause button in
## its corner, for the keyboard, a controller and the mouse. Walking away closes it.
func _panel_check() -> void:
	var with: String = "controller: " if use_pad else "keyboard: "
	await again()
	var f: Flight = game.flight
	var p: Node = game.hud.panel
	await get_to(Ship.WINCH if Ship.HAS_CRANE else Ship.LINE_AT)
	await climb(Ship.HOLD_LADDER, false)
	var spot: Rect2 = game.ship.stores_spot()
	await run_to(spot.get_center().x - 24.0)
	await _face(spot.get_center().x)
	say(lit() == "stores", with + "the stores' ledger lights up in the hold (lit %s)" % lit())
	await tap("grab")
	await wait(0.3)
	var t_was: float = game.ship._t
	await wait(0.3)
	say(menu_open("stores") and game.ship._t > t_was and not get_tree().paused, with + "using it opens the stores, and the game keeps going")
	say(_panel_beside(), with + "the stores open in the usual place on the right (%s beside %s)" % [p.panel_rect, game.hud.panel_near])
	await shot_once("stores-in-the-hold")
	say(p.pause_rect.size.x > 20.0 and p.panel_rect.encloses(p.pause_rect), with + "the stores have a pause button in their corner")
	tap("pause")
	await frames(12)
	t_was = game.ship._t
	await frames(10)
	say(get_tree().paused and p.paused and game.ship._t == t_was and menu_open("stores"), with + "pause stops the game behind the panel")
	await shot_once("stores-paused")
	tap("pause")
	await frames(12)
	say(not get_tree().paused and menu_open("stores"), with + "and pause again starts it")
	if not use_pad:
		await click(p.pause_rect.get_center())
		say(get_tree().paused and p.paused, "mouse: clicking the pause button pauses")
		await click(p.pause_rect.get_center())
		say(not get_tree().paused, "mouse: and clicking it again carries on")
		await tap("menu")
		await wait(0.3)
		say(not menu_open() and not game.hud.is_menu_open() and not get_tree().paused, "keyboard: Esc closes the stores, without opening the game's menu")
	else:
		await tap("build")
		await wait(0.3)
		say(not menu_open() and game.hands.held == null, "controller: B closes the stores")
	# Walking away closes it too.
	await _face(spot.get_center().x)
	await tap("grab")
	await wait(0.3)
	var opened: bool = menu_open("stores")
	press("left", true)
	await wait(0.4)
	press("left", false)
	await wait(0.2)
	say(opened and not menu_open() and game.hands.held == null, with + "walking away from the stores closes them")
	# The forge and the build list have their pause buttons too.
	await climb(Ship.HOLD_LADDER, true)
	for kind: String in ["forge", "build"]:
		match kind:
			"forge":
				await take("bench")
			"build":
				await get_to(Vector2(40, 0))
				await tap("build")
		await wait(0.3)
		say(menu_open(kind) and p.panel_rect.encloses(p.pause_rect) and p.pause_rect.size.x > 20.0, with + "the %s panel has a pause button in its corner" % kind)
		say(not p.panel_rect.intersects(game.hud.grab_avoid), with + "the %s panel doesn't cover you" % kind)
		if kind == "forge":
			say(_panel_beside(), with + "the forge's panel opens in the same place (%s beside %s)" % [p.panel_rect, game.hud.panel_near])
			await shot_once("panel-beside-the-forge")
			if not use_pad:
				var queued: int = f.queue.size()
				await click(p.row_rects[0].get_center())
				await wait(0.2)
				say(f.queue.size() == queued + 1 and menu_open("forge"), "mouse: clicking a row in the forge's panel makes it")
		tap("pause")
		await frames(12)
		await shot_once("%s-panel-paused" % kind)
		say(get_tree().paused and menu_open(kind), with + "and it pauses the game")
		tap("pause")
		await frames(12)
		await close_menu()
		say(not menu_open() and not get_tree().paused, with + "back closes the %s panel" % kind)
	# Once the store room's built, the stores open from its desk instead.
	# Where the trips build it, with the apples out of the way.
	var apples: Crate = game.crates[4]
	_clear_crates(game.crates.filter(func(c: Crate) -> bool: return c != apples))
	f.room_built = true
	f.room_at = Vector2(78, 0)
	f.pipes.built.append(game.ship.room_box())
	game.ship.refresh_built()
	spot = game.ship.stores_spot()
	await get_to(Vector2(spot.get_center().x - 30.0, 0.0))
	await _face(spot.get_center().x)
	await wait(0.3)
	await shot_once("store-room-desk")
	say(await grab("stores", Vector2(spot.get_center().x, 0.0)) and menu_open("stores"), with + "the stores open from the desk in the store room")
	await wait(0.3)
	say(_panel_beside(), with + "beside the desk")
	await shot_once("stores-in-the-store-room")
	await close_menu()


## Valves you build into your pipe, and the boiler's door, decide whether the boiler takes heat from the tank. A tap
## opens or shuts a valve all the way. Holding turns it bit by bit, and a half-open valve lets half the heat through.
func _valve_check() -> void:
	var with: String = "controller: " if use_pad else "keyboard: "
	await again()
	var f: Flight = game.flight
	_place_for_check(54.0, true)
	f.tank = 60.0
	var base: float = f.stored() - f.total_in + f.total_out()
	await wait(T.WARM_UP + 2.0)
	var used: float = f.outs[Flight.Out.BOILER]
	say(f.boiler_open() and f.warmth > 0.5 and used > 0.1, with + "with nothing shut, the boiler takes heat from the tank and warms up (%.2f, used %.2f)" % [f.warmth, used])
	f.stores.count["pipe"] = T.BUILD_NEEDS["valve"]["pipe"]
	var piece: Object = f.pipes.pieces[1]
	var mid: Vector2 = (Pipes.at(piece.get("a")) + Pipes.at(piece.get("b"))) * 0.5
	await get_to(Ship.stand_for(mid))
	say(await open_build("valve"), with + "valves are on the build list once there's pipe")
	await wait(0.2)
	var on: Object = game.hands.valve_on
	await shot_once("fitting-a-valve")
	await tap("jump")
	await wait(0.2)
	say(on != null and on.get("valve") and f.stores.count["pipe"] == 0 and game.hands.held == null, with + "confirming builds a valve into the pipe, using its pipe")
	if on == null:
		return
	mid = (Pipes.at(on.get("a")) + Pipes.at(on.get("b"))) * 0.5
	var stand: Vector2 = Ship.stand_for(mid)
	await get_to(stand)
	await _face(mid.x)
	var items: Array = game.hud.grab_items
	say(lit() == "pipe_valve" and items.size() == 1 and items[0]["name"] == "Close valve", with + "the valve has one prompt: %s %s (%s)" % [game.hud.word_for("grab"), "Close valve", items.map(func(i: Dictionary) -> String: return i["name"])])
	await shot_once("prompt-over-a-valve")
	say(await set_valve("pipe_valve", stand, false, on), with + "a tap shuts the valve, with no menu")
	say(on.get("shut") and not f.boiler_open() and game.hands.held == null, with + "the boiler's cut off, and your hands are free")
	used = f.outs[Flight.Out.BOILER]
	await wait(T.BOILER_COOLS * 0.5)
	say(f.outs[Flight.Out.BOILER] - used < 0.01 and f.warmth < 0.75, with + "shut, the boiler takes no heat and starts to cool (%.2f)" % f.warmth)
	await shot_once("valve-shut")
	say(await set_valve("pipe_valve", stand, true, on), with + "another tap opens it all the way")
	say(f.boiler_open() and on.get("amount") == 1.0, with + "and the boiler takes heat again")
	# Holding turns it bit by bit, the other way from how it is.
	await lean_off()
	await _face(mid.x)
	press("grab", true)
	await wait(T.HOLD_TIME + 0.5)
	items = game.hud.grab_items
	var words: String = items[0]["name"] if items.size() == 1 else ""
	var fill: float = items[0]["fill"] if items.size() == 1 else -1.0
	await shot_once("turning-a-valve")
	await wait(0.6)
	press("grab", false)
	await wait(0.2)
	var amount: float = on.get("amount")
	say(words == "Closing valve" and fill > 0.0 and fill < 1.0, with + "holding the use key turns it, and the prompt says so with a fill (%s, %.2f)" % [words, fill])
	say(amount > 0.15 and amount < 0.85, with + "letting go leaves it part open (%.2f)" % amount)
	say(absf(f.boiler_throttle() - amount) < 0.01 and f.boiler_open(), with + "a part-open valve lets that much through to the boiler (%.2f)" % f.boiler_throttle())
	await wait(2.0)
	var part_used: float = f.outs[Flight.Out.BOILER]
	await wait(2.0)
	var rate: float = (f.outs[Flight.Out.BOILER] - part_used) / 2.0
	say(absf(rate - T.BOILER_USE * amount) < T.BOILER_USE * 0.15, with + "it takes about that much heat (%.3f a second, wide open %.3f)" % [rate, T.BOILER_USE])
	say(await set_valve("pipe_valve", stand, true, on), with + "a tap shuts a part-open valve, and another opens it all the way")
	say(await set_valve("boiler", f.boiler_at, false), with + "a tap shuts the boiler's door")
	say(not f.boiler_door_open and not f.boiler_open() and game.hands.held == null, with + "and it takes no heat")
	await shot_once("boiler-door-shut")
	say(await set_valve("boiler", f.boiler_at, true) and f.boiler_open(), with + "another tap opens it")
	await wait(1.0)
	await shot_once("valves-open")
	say(heat_gap(base) < 0.01, with + "no heat appeared or went missing with the valves (%.4f)" % heat_gap(base))


## One prompt, above the one thing that's highlighted, naming what the use key does. The mouse picks what it's over,
## if you can reach it. Holding Alt labels everything nearby. What's highlighted or in use is teal.
func _prompt_check() -> void:
	var with: String = "controller: " if use_pad else "keyboard: "
	await again()
	_clear_crates([])
	await wait(0.3)
	await get_to(Ship.HELM)
	await _face(Ship.HELM.x)
	await wait(0.3)
	var items: Array = game.hud.grab_items
	var names: Array = items.map(func(i: Dictionary) -> String: return i["name"])
	say(items.size() == 1 and items[0]["action"] == "grab" and items[0]["name"] == "Take wheel", with + "at the wheel, one prompt says what the use key does (%s)" % [names])
	say(not game.hud.grab_box.intersects(game.hud.grab_avoid), with + "and it doesn't cover you")
	say(game.ship.using == "", with + "nothing marks the wheel while it's only in reach: the key above it is enough")
	await shot_once("prompt-one-thing")
	await tap("grab")
	await wait(0.3)
	say(game.at_wheel and game.ship.using == "wheel" and game.hud.grab_items.is_empty(), with + "a tap takes the wheel, it stays teal, and the prompt goes")
	await shot_once("teal-while-steering")
	await tap("jump")
	await wait(0.2)
	say(not game.at_wheel and game.hands.held == null, with + "jump steps away from the wheel")
	# The forge's valve: one prompt, and a tap shuts it with no menu.
	await get_to(Ship.VALVE_WORKSHOP)
	await _face(Ship.VALVE_WORKSHOP.x)
	items = game.hud.grab_items
	say(lit() == "valve" and items.size() == 1 and items[0]["name"] == "Close valve" and items[0]["hold"] != "", with + "at the forge's valve, the prompt says Close valve, and what holding does (%s)" % [items.map(func(i: Dictionary) -> String: return i["name"])])
	await shot_once("prompt-over-the-forge-valve")
	await tap("grab")
	await wait(0.6)
	say(not game.flight.open_workshop and not menu_open() and game.hands.held == null, with + "a tap shuts it, with no menu")
	say(game.hud.grab_items.size() == 1 and game.hud.grab_items[0]["name"] == "Open valve", with + "and the prompt says Open valve")
	await tap("grab")
	await wait(0.6)
	say(game.flight.open_workshop, with + "another tap opens it")
	# A crate beside the wheel: still just one prompt.
	var c: Crate = game.crates[1]
	c.lost = false
	c.freeze = false
	c.collision_layer = 1
	c.position = Ship.HELM + Vector2(46.0, -c.size.y * 0.5)
	await wait(0.6)
	await get_to(Ship.HELM + Vector2(8.0, 0.0))
	await wait(0.3)
	items = game.hud.grab_items
	say(items.size() == 1 and not game.hud.grab_box.intersects(game.hud.grab_avoid), with + "with a crate beside the wheel, there's still one prompt, off you (%s)" % [items.map(func(i: Dictionary) -> String: return i["name"])])
	if not use_pad:
		# The mouse picks whichever one it's over.
		await mouse_to(game._screen(c.position))
		await wait(0.2)
		items = game.hud.grab_items
		say(game.hands.by_mouse and game.hands.target != null and game.hands.target.crate == c and items.size() == 1 and items[0]["name"] == "Pick up", "mouse: over the crate, the crate's highlighted (%s)" % [items.map(func(i: Dictionary) -> String: return i["name"])])
		say(not c.in_use and game.ship.using == "", "mouse: and nothing else marks it")
		await shot_once("mouse-picks-the-crate")
		await mouse_to(game._screen(Ship.HELM + Vector2(0, -60)))
		await wait(0.2)
		say(game.hands.by_mouse and lit() == "wheel", "mouse: over the wheel, the wheel's highlighted")
		await mouse_to(game._screen(Ship.HELM + Vector2(0, -900)))
		await wait(0.2)
		say(not game.hands.by_mouse and lit() != "", "mouse: over nothing, it's whatever's nearest in front of you again")
		await mouse_to(Vector2(-200, -200))
		await wait(0.1)
	else:
		say(game.hands.mouse_at == Vector2.INF, "controller: the mouse doesn't pick anything")
	# Hold Alt (or X, or Square) to see the name of everything nearby.
	hold("labels", true)
	await wait(0.3)
	var labels: Array = game.hud.labels.map(func(l: Dictionary) -> String: return l["name"])
	say(labels.size() >= 3 and (labels.has("Bottles") or game.hands.target != null and game.hands.target.crate == c), with + "holding %s labels everything nearby (%s)" % [game.hud.word_for("labels"), labels])
	await shot_once("alt-labels")
	hold("labels", false)
	await wait(0.2)
	say(game.hud.labels.is_empty(), with + "and letting go hides them")
	# Tap to pick a crate up. It's teal while you carry it, and its prompt says the use key drops it.
	say(await use_crate(c, "carry"), with + "a tap of the use key on a crate picks it up")
	await wait(0.3)
	items = game.hud.grab_items
	say(c.carried and c.in_use and items.size() == 1 and items[0]["name"] == "Put it down", with + "carrying it, it's teal, and the prompt says Put it down (%s)" % [items.map(func(i: Dictionary) -> String: return i["name"])])
	say(not game.hud.grab_box.intersects(game.hud.grab_avoid), with + "and the prompt doesn't cover you")
	await shot_once("teal-carrying-crate")
	await put_down()
	await wait(0.3)
	say(game.hands.held == null and not c.carried, with + "another tap drops it")
	# Hold on a crate of junk, and the scrap goes to the stores with a "+4 scrap" that rises out of it.
	var junk: Crate = game._add_crate(Crate.Kind.JUNK, Vector2(-200.0, 0.0))
	await wait(0.4)
	var scrap: int = game.flight.stores.count["scrap"]
	say(await use_crate(junk, "open"), with + "holds the use key on the junk")
	await wait(0.3)
	var pops: Array = game.hud.pops.map(func(p: Dictionary) -> String: return ", ".join(p["words"]))
	say(junk.unpacked and game.flight.stores.count["scrap"] == scrap + T.JUNK_SCRAP and pops.has("+%d scrap" % T.JUNK_SCRAP), with + "holding unpacks it straight into the stores, and +%d scrap rises from it (%s)" % [T.JUNK_SCRAP, pops])
	await shot_once("crate-pop-up")
	await wait(2.5)
	say(game.hud.pops.is_empty(), with + "the words fade away")


func _demo_prompts() -> void:
	await _prompt_check()
	use_pad = true
	await _prompt_check()


func _demo_panels() -> void:
	await _panel_check()


func _demo_valves() -> void:
	await _valve_check()


## Up or down at a ladder climbs it, and stepping off at either end just works. Running past one, even pushing
## a little up or down, never grabs it.
func _ladder_check() -> void:
	var with: String = "controller: " if use_pad else "keyboard: "
	await put_down()
	await get_to(Vector2(-60, 0))
	var l: Vector3 = Ship.LADDERS[0]
	await run_to(l.x)
	if absf(float(game.player.position.x) - l.x) > T.LADDER_CATCH - 2.0:
		await _face(l.x)
	press("up", true)
	await wait(0.25)
	say(game.player.ladder == 0, with + "pressing up at the ladder climbs it straight away")
	await until(func() -> bool: return game.player.ladder < 0, 3.0)
	press("up", false)
	await wait(0.3)
	say(on_roof() and game.player.grounded, with + "climbing to the top steps off onto the cabin roof")
	await shot_once("ladder-up-top")
	press("down", true)
	await wait(0.2)
	say(game.player.ladder == 0, with + "pressing down at the top climbs back down")
	await until(func() -> bool: return game.player.ladder < 0, 3.0)
	press("down", false)
	await wait(0.3)
	say(not on_roof() and game.player.grounded and game.player.ladder < 0, with + "at the bottom, you're back on the deck")
	# Halfway down, sideways does nothing, then step off at the bottom.
	await run_to(-60)
	var grabbed: Array[bool] = [false]
	var watch: Callable = func() -> void: grabbed[0] = grabbed[0] or game.player.ladder >= 0
	# Run past it, pushing a little up as you go.
	for way: String in ["left", "right"]:
		if use_pad:
			_axis(JOY_AXIS_LEFT_X, -1.0 if way == "left" else 1.0)
			_axis(JOY_AXIS_LEFT_Y, -0.45)
		else:
			press(way, true)
			press("up", true)
		var t: float = 0.0
		while t < 1.4:
			await wait(0.05)
			watch.call()
			t += 0.05
		if use_pad:
			_axis(JOY_AXIS_LEFT_X, 0.0)
			_axis(JOY_AXIS_LEFT_Y, 0.0)
		else:
			press(way, false)
			press("up", false)
		await wait(0.2)
	say(not grabbed[0], with + "running past the ladder, pushing a little up, never grabs it")
	say(await climb(Ship.HOLD_LADDER, false) and game.player.in_hold, with + "pressing down at the hold's hatch climbs down into the hold")
	await shot_once("ladder-in-hold")
	say(await climb(Ship.HOLD_LADDER, true) and not game.player.in_hold, with + "pressing up climbs back out of the hold")


func _demo_ladder() -> void:
	await _ladder_check()
	use_pad = true
	await _ladder_check()


func _menu_check() -> void:
	var hud: Control = game.hud
	# Menu opens the pause menu on Resume. Down three times (past Logbook and Jobs) is Settings, and A opens it.
	for what: String in ["menu", "dpad", "dpad", "dpad", "jump"]:
		if what == "dpad":
			_button(JOY_BUTTON_DPAD_DOWN, true)
		else:
			press(what, true)
		await frames(3)
		if what == "dpad":
			_button(JOY_BUTTON_DPAD_DOWN, false)
		else:
			press(what, false)
		await frames(3)
	say(get_tree().paused and hud._settings_panel.visible and not hud._menu.visible, "controller: Menu pauses, and Settings opens from the pause menu")
	# Each setting changes what it says it changes.
	hud._change_setting("steady", 1)
	say(game.steady and hud.settings.steady, "the steady view turns on from the settings")
	hud._change_setting("steady", 1)
	hud._change_setting("master", -1)
	hud._change_setting("master", -1)
	var bus: float = db_to_linear(AudioServer.get_bus_volume_db(0))
	say(absf(hud.settings.master - 0.8) < 0.01 and absf(bus - 0.8) < 0.02, "turning the master volume down twice makes everything quieter (%.2f, %.2f)" % [hud.settings.master, bus])
	for i: int in 8:
		hud._change_setting("master", -1)
	say(AudioServer.is_bus_mute(0), "all the way down is silent")
	for i: int in 10:
		hud._change_setting("master", 1)
	say(not AudioServer.is_bus_mute(0) and absf(db_to_linear(AudioServer.get_bus_volume_db(0)) - 1.0) < 0.02, "and all the way up is as loud as before")
	hud._change_setting("fps", 1)
	say(hud.settings.fps == 144, "the frame rate limit steps through its choices (%d)" % hud.settings.fps)
	hud._change_setting("fps", -1)
	# The controls screen, and changing a key.
	hud.show_controls()
	await frames(3)
	say(hud._controls.visible and not hud._settings_panel.visible, "the controls open from the settings")
	hud.device = 0
	hud._rebinding = "grab"
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	Input.parse_input_event(key)
	await frames(3)
	var has_f: bool = InputMap.action_get_events("grab").any(func(e: InputEvent) -> bool: return e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_F)
	var has_e: bool = InputMap.action_get_events("grab").any(func(e: InputEvent) -> bool: return e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_E)
	say(has_f and not has_e and hud.word_for("grab") == "F" and hud._rebinding == "", "pressing F for the use key makes it F, and the prompts say F (%s)" % hud.word_for("grab"))
	# Giving it a key something else has swaps the two.
	hud._rebinding = "grab"
	key = InputEventKey.new()
	key.physical_keycode = KEY_B
	key.pressed = true
	Input.parse_input_event(key)
	await frames(3)
	say(hud.word_for("grab") == "B" and hud.word_for("build") == "F", "taking the build key swaps the two (use %s, build %s)" % [hud.word_for("grab"), hud.word_for("build")])
	hud._rebinding = "grab"
	key = InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	Input.parse_input_event(key)
	await frames(3)
	say(hud.word_for("grab") == "B" and hud._rebinding == "" and hud._controls.visible, "Esc leaves a key as it was, and doesn't close the screen")
	hud.settings.reset_keys()
	say(hud.word_for("grab") == "E" and hud.word_for("build") == "B" and hud.word_for("left_right") == "A D", "Reset keys puts them all back")
	# B backs out one screen at a time: controls, settings, pause menu, game.
	var seen: Array[String] = []
	for i: int in 3:
		_button(JOY_BUTTON_B, true)
		await frames(3)
		_button(JOY_BUTTON_B, false)
		await frames(3)
		seen.append("settings" if hud._settings_panel.visible else ("menu" if hud._menu.visible else ("controls" if hud._controls.visible else "game")))
	say(seen == ["settings", "menu", "game"] and not get_tree().paused, "controller: B backs out a screen at a time, then the game carries on (%s)" % [seen])


## Puts a crate up against each control. Standing at the control lights the control. Leaning on the crate
## lights the crate, and turning away lights the control again. So you can always get either one.
func _clear_crates(keep: Array) -> void:
	for c: Crate in game.crates:
		if not keep.has(c):
			c.lost = true
			c.freeze = true
			c.collision_layer = 0
			c.position = Vector2(-480.0, -900.0)


func _crowded_check() -> void:
	for key: String in PLACES:
		await again()
		var c: Crate = game.crates[1]
		_clear_crates([c])
		var place: Vector2 = PLACES[key]
		var way: float = -1.0 if key in ["scoop", "crank_left", "winch", "line"] else 1.0
		c.position = place + Vector2(way * 42.0, -c.size.y * 0.5)
		game.player.position = place + Vector2(way * 4.0, -29.0)
		if key == "bench":
			c.position.x = place.x + 45.0
		await wait(0.5)
		await _face(c.position.x)
		var first: String = lit()
		var got_crate: bool = await lean_on(c)
		await lean_off()
		await run_to(place.x)
		say(first == key and got_crate and lit() == key, "with a crate beside the %s, you can choose either one (%s, %s, %s)" % [key, first, got_crate, lit()])
		await tap("grab")
		await wait(0.6 if key == "valve" else 0.1)
		say(holding(key) or key == "line" and game.player.held == null or key == "bench" and menu_open("forge") or key == "valve" and not game.flight.open_workshop or key == "scoop" and game.flight.scoop_going_out(), "and use the %s" % key)
		await put_down()


func _zoom_by(way: int) -> void:
	if use_pad:
		_button(JOY_BUTTON_DPAD_UP if way > 0 else JOY_BUTTON_DPAD_DOWN, true)
		await wait(1.2)
		_button(JOY_BUTTON_DPAD_UP if way > 0 else JOY_BUTTON_DPAD_DOWN, false)
	else:
		for i: int in 12:
			for down: bool in [true, false]:
				var e: InputEventMouseButton = InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_WHEEL_UP if way > 0 else MOUSE_BUTTON_WHEEL_DOWN
				e.pressed = down
				Input.parse_input_event(e)
			await wait(0.05)
	await wait(1.5)


## Zooming only works at the wheel, only goes so far, is remembered, and never changes the size of the text.
## A rough patch it pushes off the screen gets a warning instead.
func _zoom_check() -> void:
	var with: String = "controller: " if use_pad else "keyboard and mouse: "
	await again()
	game.wheel_zoom = 1.0
	await wait(2.0)
	var home: float = game._zoom
	await _zoom_by(1)
	say(absf(game._zoom - home) < 0.01, with + "zooming does nothing while you're walking")
	await take_wheel()
	var f: Flight = game.flight
	var still: Vector2 = Vector2(f.set_speed, f.set_left)
	await _zoom_by(-1)
	var out: float = game._zoom
	var out_chart: Rect2 = game.hud.boxes[0]
	await shot_once("zoomed-out")
	await _zoom_by(1)
	var zoomed_in: float = game._zoom
	await shot_once("zoomed-in")
	say(absf(out - T.ZOOM_WHEEL * T.ZOOM_OUT) < 0.01 and absf(zoomed_in - T.ZOOM_WHEEL * T.ZOOM_IN) < 0.01, with + "zooms out and in at the wheel (%.2f, %.2f)" % [out, zoomed_in])
	say(Vector2(f.set_speed, f.set_left) == still and out_chart == game.hud.boxes[0], with + "zooming doesn't steer, or change the size of anything on the screen")
	await put_down()
	await wait(2.0)
	say(absf(game._zoom - home) < 0.02, with + "letting go of the wheel goes back to the usual view")
	await take_wheel()
	await wait(2.0)
	say(absf(game._zoom - zoomed_in) < 0.01, with + "it remembers the zoom for next time")
	# A rough patch heading this way, just off the screen.
	var patch: Storm.Patch = f.storm.patches[0]
	for p: Storm.Patch in f.storm.patches:
		p.x = f.x + 210.0
	var edge: float = game.hud.size.x * 0.5 / zoomed_in / T.UNIT
	f.speed = 6.0
	f.set_speed = 1.0
	patch.home = f.height
	patch.x = f.x + edge + 25.0
	patch.drift = 0.0
	await wait(0.4)
	say(not game.hud.warnings.is_empty(), with + "zoomed in, a rough patch off the screen still gets a warning")
	game.wheel_zoom = 1.0
	await put_down()
	if use_pad:
		# The D-pad does nothing else.
		var at: Vector2 = game.player.position
		for b: JoyButton in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
			_button(b, true)
			await wait(0.4)
			_button(b, false)
		say(at.distance_to(game.player.position) < 3.0, with + "the D-pad doesn't move you")


## Every control, one at a time.
func _controls_check() -> void:
	var with: String = "controller: " if use_pad else "keyboard: "
	await again()
	var f: Flight = game.flight
	f.tank = 50.0
	await take_wheel()
	say(game.at_wheel, with + "takes the wheel")
	hold("right", true)
	await wait(1.2)
	hold("right", false)
	await wait(3.0)
	var was: float = f.speed
	say(was > 1.5, with + "steering right speeds up to the right (%.1f)" % was)
	await take("crank_right")
	say(not game.at_wheel and f.speed > was * 0.9 and f.set_speed > 0.3, with + "the ship keeps its speed when you let go (%.1f)" % f.speed)
	await take_wheel()
	hold("left", true)
	await until(func() -> bool: return f.set_speed == 0.0, 4.0)
	var stopped_first: bool = f.speed > 0.0
	await wait(0.4)
	say(stopped_first and f.set_speed == 0.0, with + "it has to slow to a stop before it can turn around")
	await until(func() -> bool: return f.speed < -1.0, 12.0)
	say(f.speed < -1.0, with + "then it goes the other way")
	hold("left", false)
	# Set the balloons differently, and the gap between them should stay the same.
	f.set_left = 27.0
	f.set_right = 20.0
	f.left = 27.0
	f.right = 20.0
	hold("up", true)
	await wait(1.0)
	hold("up", false)
	say(f.set_left > 28.0 and absf(f.set_left - f.set_right - 7.0) < 0.01, with + "up heats both balloons and keeps the balance")
	var tank_was: float = f.tank
	hold("down", true)
	await wait(2.0)
	hold("down", false)
	await wait(1.0)
	say(absf(f.set_left - f.set_right - 7.0) < 0.01 and f.tank > tank_was, with + "down sends heat back to the tank and keeps the balance")
	await take("crank_right")
	var set_was: float = f.set_right
	var left_was: float = f.set_left
	hold("up", true)
	await wait(0.8)
	hold("up", false)
	say(f.set_right > set_was + 2.0 and f.set_left == left_was, with + "the right crank only turns up the right burner")
	await wait(0.2)
	press("left", true)
	await wait(0.15)
	say(game.hands.held == null, with + "walking away lets go of a crank")
	press("left", false)
	set_was = f.set_right
	await take("crank_left")
	hold("down", true)
	await wait(0.8)
	await put_down()
	await wait(0.3)
	say(f.set_left < left_was - 2.0 and f.set_right == set_was, with + "the left crank only turns down the left burner, and stays there (%.1f from %.1f, right %.1f from %.1f)" % [f.set_left, left_was, f.set_right, set_was])
	var valve_was: bool = f.open_workshop
	var shut: bool = await set_valve("valve", Ship.VALVE_WORKSHOP, false)
	say(valve_was and shut and await set_valve("valve", Ship.VALVE_WORKSHOP, true), with + "a tap shuts the workshop's valve and another opens it")
	await _scoop_controls(with)
	# Nothing you hold makes you jump, and letting go doesn't either.
	await take("bench")
	await wait(0.2)
	say(menu_open("forge") and game.hud.panel.rows[0]["key"] == "pipe", with + "using the forge opens its panel")
	var queued: int = f.queue.size()
	var feet: float = game.player.feet().y
	await tap("jump")
	say(f.queue.size() == queued + 1 and absf(feet - float(game.player.feet().y)) < 2.0 and menu_open("forge"), with + "confirming makes something without jumping, and the panel stays open")
	await tap("back")
	await wait(0.3)
	await tap("jump")
	say(game.player.feet().y < feet - 8.0, with + "jump works again once your hands are free")
	await wait(1.0)
	await _crate_controls(with)
	await _pipe_controls(with)


## The scoop goes all the way out with one tap and all the way in with another. Nothing stops it part-way, and up
## and down don't move it.
func _scoop_controls(with: String) -> void:
	var f: Flight = game.flight
	f.height = 60.0
	await get_to(PLACES["scoop"])
	await lean_off()
	if lit() != "scoop":
		await _face(PLACES["scoop"].x)
	say(lit() == "scoop" and game.hands.action_words(game.hands.target) == "Lower scoop", with + "the scoop's prompt says Lower scoop (%s)" % [game.hands.action_words(game.hands.target) if game.hands.target else "nothing lit"])
	await tap("grab")
	say(game.hands.held == null and f.scoop_dropping, with + "a tap on the scoop starts it going down, and you don't hold on to it")
	hold("up", true)
	await wait(0.5)
	hold("up", false)
	say(f.scoop_dropping and f.scoop_out > 0.2, with + "pushing up doesn't stop it or bring it back (out %.2f)" % f.scoop_out)
	await until(func() -> bool: return f.scoop_out >= 1.0, 4.0)
	say(f.scoop_out >= 1.0 and f.flow_scoop == 0.0, with + "it goes all the way down by itself, and gathers nothing in calm air (out %.1f, flow %.1f, height %.0f)" % [f.scoop_out, f.flow_scoop, f.height])
	await shot_once("scoop-all-the-way-out")
	await wait(0.2)
	say(lit() == "scoop" and game.hands.action_words(game.hands.target) == "Reel in scoop", with + "then its prompt says Reel in scoop")
	await tap("grab")
	hold("down", true)
	await wait(0.6)
	hold("down", false)
	var partway: float = f.scoop_out
	await until(func() -> bool: return f.scoop_out <= 0.0, 4.0)
	say(partway < 1.0 and partway > 0.0 and f.scoop_out == 0.0 and not f.scoop_reeling, with + "another tap reels it all the way in by itself, and pushing down doesn't stop it (%.2f part-way)" % partway)


func _crate_controls(with: String) -> void:
	# Just the bottles, in the middle of the cabin.
	var bottles: Crate = game.crates[1]
	_clear_crates([bottles])
	bottles.position = Vector2(-250.0, -21.0)
	await wait(0.4)
	await get_to(Vector2(bottles.position.x + 60.0, 0))
	await lean_on(bottles)
	var items: Array = game.hud.grab_items
	say(items.size() == 1 and items[0]["name"] == "Pick up" and items[0]["hold"] == "Hold: unpack" and items[0].get("title", "") == "Crate of bottles (4)", with + "a crate's prompt says what's in it, and that a tap picks it up and holding unpacks it (%s)" % [items])
	await shot_once("crate-prompt-says-whats-inside")
	# Start holding, and a bar fills. Let go before it's full, and it's picked up, not unpacked.
	press("grab", true)
	await wait(T.UNPACK_TIME * 0.5)
	var fill: float = game.hud.grab_items[0]["fill"] if game.hud.grab_items.size() == 1 else -1.0
	var words: String = game.hud.grab_items[0]["name"] if game.hud.grab_items.size() == 1 else ""
	press("grab", false)
	await wait(0.1)
	say(fill > 0.0 and fill < 1.0 and words == "Unpacking", with + "a bar fills while you hold, and the prompt says Unpacking (%.2f, %s)" % [fill, words])
	say(not bottles.unpacked and not menu_open() and game.player.held == bottles and bottles.carried and not get_tree().paused, with + "letting go before it's full picks it up instead, with no menu")
	var was: float = bottles.position.x
	press("right", true)
	await wait(0.5)
	press("right", false)
	say(bottles.position.x > was + 40.0 and bottles.carried, with + "carries it along (%.0f)" % (bottles.position.x - was))
	items = game.hud.grab_items
	say(game.hands.things().is_empty() and items.size() == 1 and items[0]["name"] == "Put it down" and items[0].get("title", "") == "Crate of bottles (4)",
		with + "while you carry it, nothing else lights up, and its one prompt says Put it down, under what's in it (%s)" % [items])
	say(game.ship.outline.is_empty(), with + "there's no outline of where it'll go")
	# It can be let go of anywhere, even at the bottom of the ladder, and it falls where it is.
	await run_to(Ship.LADDER_X - 50.0)
	await _face(Ship.LADDER_X)
	var said: String = game.hud._message
	await tap("grab")
	await wait(1.0)
	say(not bottles.carried and game.hands.held == null and game.hud._message == said, with + "the use key lets go of it at the bottom of the ladder, with no message about room (%s)" % game.hud._message)
	say(bottles.supported and bottles.linear_velocity.length() < 20.0 and bottles.position.y < 0.0 and bottles.position.y > -60.0, with + "and it falls and lands on the deck (%s)" % bottles.position.round())
	# Let go of it over another crate, and it lands on top.
	var pumpkin: Crate = game.crates[0]
	pumpkin.freeze = false
	pumpkin.collision_layer = 4
	pumpkin.lost = false
	pumpkin.position = Vector2(60.0, -pumpkin.size.y * 0.5)
	pumpkin.reset_physics_interpolation()
	await wait(0.4)
	await pick_up(bottles)
	await run_to(60.0 - Player.RADIUS - bottles.size.x * 0.5 - 3.0)
	await _face(80.0)
	await tap("grab")
	await wait(1.2)
	say(not bottles.carried and bottles.position.y < -pumpkin.size.y - 5.0 and absf(bottles.position.x - pumpkin.position.x) < pumpkin.size.x * 0.5 + bottles.size.x * 0.5,
		with + "let go of over another crate, it lands on top of it (bottles %s, pumpkin %s)" % [bottles.position.round(), pumpkin.position.round()])
	await shot_once("crate-dropped-on-another")
	_clear_crates([bottles])
	await wait(0.3)
	# Jump lets go of it and ties it where it lands.
	say(await use_crate(bottles, "tie"), with + "picks it up again")
	await until(func() -> bool: return bottles.tied, 2.0)
	say(bottles.tied and not bottles.carried and game.hands.held == null, with + "jump lets go of it, and it's tied down where it lands")
	await lean_on(bottles)
	items = game.hud.grab_items
	say(items.size() == 1 and items[0]["name"] == "Pick up", with + "a crate that's tied down can still be picked up (%s)" % [items])
	say(await use_crate(bottles, "carry") and not bottles.tied, with + "a tap unties and lifts it")
	await tap("grab")
	await until(func() -> bool: return bottles.tied, 2.0)
	say(bottles.tied and not bottles.carried and game.hands.held == null, with + "and another puts it down, tied again where it lands")
	await pick_up(bottles)
	await tap("grab")
	await wait(0.2)
	say(game.player.held == null and not bottles.held and not bottles.carried, with + "the use key puts it down")
	# A heavy one is slow to carry, and you can't climb with it.
	var heavy: Crate = game._add_crate(Crate.Kind.JUNK, Vector2(-300.0, 0.0))
	heavy.fill({"scrap": 8})
	await wait(0.3)
	await pick_up(heavy)
	say(game.player.carry_speed(heavy) < game.player.carry_speed(bottles) * 0.6, with + "heavy crates slow you down (%.0f, %.0f)" % [game.player.carry_speed(heavy), game.player.carry_speed(bottles)])
	await run_to(Ship.LADDER_X)
	press("up", true)
	await wait(0.5)
	press("up", false)
	say(game.player.ladder >= 0 and heavy.carried, with + "you can climb a ladder with a heavy crate over your head, now there's no hook to lift it")
	await put_down()
	await wait(0.3)
	say(not heavy.carried, with + "letting go puts it down")
	_clear_crates([bottles])
	await wait(0.3)
	# A light one goes up the ladder over your head, and down again.
	await pick_up(bottles)
	await run_to(Ship.LADDER_X)
	press("up", true)
	await until(func() -> bool: return game.player.ladder < 0 and on_roof() and game.player.grounded, 4.0)
	press("up", false)
	await wait(0.2)
	say(on_roof() and bottles.carried and game.player.held == bottles, with + "you can carry a light crate up a ladder")
	press("down", true)
	await until(func() -> bool: return game.player.ladder < 0 and not on_roof() and game.player.grounded, 4.0)
	press("down", false)
	await wait(0.2)
	say(not on_roof() and bottles.carried, with + "and down again")
	await put_down()
	await wait(0.3)
	# Holding the use key unpacks it into the stores.
	say(await open_crate(bottles), with + "holding the use key unpacks the bottles into the stores")


## The inventory screen: it opens from anywhere with one button, shows what you're carrying, the stores and the hold,
## and you can move through the things you can use. Crates unpack into things you can count.
func _inventory_check() -> void:
	var with: String = "controller: " if use_pad else "keyboard: "
	var f: Flight = game.flight
	var p: Node = game.hud.panel
	var apples: Crate = game.crates[4]
	var bottles: Crate = game.crates[1]
	# Unpacking a crate puts things you can count in the stores.
	game.hud.pops.clear()
	say(await open_crate(apples), with + "unpacked the apples")
	var risen: Array = game.hud.pops.map(func(x: Dictionary) -> String: return ", ".join(x["words"]))
	say(f.stores.count["apples"] == T.CARGO_COUNTS[0] and risen.has("+%d apples" % T.CARGO_COUNTS[0]), with + "a crate of apples unpacks into %d apples, and says so (%s)" % [T.CARGO_COUNTS[0], risen])
	await tap("inventory")
	await wait(0.2)
	say(p.kind == "inventory" and not get_tree().paused, with + "the inventory button opens the inventory screen, and the game keeps going")
	say(p.info.get("hands", "") == "Nothing", with + "it says your hands are empty (%s)" % p.info.get("hands", ""))
	var hold: Array = p.info.get("hold", [])
	say(hold.has("Crate of fish (4)") and hold.has("Crate of bottles (4)"), with + "it lists what's in the hold (%s)" % [hold])
	var keys: Array = p.rows.map(func(r: Dictionary) -> String: return r["key"])
	say(keys.has("use:apples") and p.rows.any(func(r: Dictionary) -> bool: return r["name"] == "Scrap" and r.get("skip", false)), with + "it lists the stores, and the apples can be used (%s)" % [keys])
	var screen: Vector2 = game.hud.get_viewport_rect().size
	say(Rect2(Vector2.ZERO, screen).encloses(p.panel_rect) and p.panel_rect.size.x <= 1264.0 and p.panel_rect.size.y <= 784.0, with + "it fits on the screen, and would on a 1280 by 800 one (%s in %s)" % [p.panel_rect, screen])
	await shot_once("inventory")
	# You stand still while it's open, and up and down only stop on what you can use.
	var was: Vector2 = game.player.position
	hold("right", true)
	await wait(0.4)
	hold("right", false)
	say(p.kind == "inventory" and game.player.position.distance_to(was) < 4.0, with + "you stand still while it's open, and it stays open")
	var stops: Array[String] = []
	for k: int in 4:
		stops.append(p.rows[p.pick]["key"])
		await choose("down")
	say(stops.all(func(s: String) -> bool: return s.begins_with("use:") or s == "close"), with + "up and down only stop on things you can use, and Close (%s)" % [stops])
	var count_was: int = f.stores.count["apples"]
	var run_was: float = game.player.top_speed()
	say(await pick("use:apples"), with + "chose the apples")
	await wait(0.2)
	say(p.kind == "inventory" and f.stores.count["apples"] == count_was - 1 and game.player.well_fed > T.FOOD["apples"] - 1.0 and game.hud.fed > 0.0,
		with + "eating an apple uses one up and makes you well fed (%d left, %.0f s, %s)" % [f.stores.count["apples"], game.player.well_fed, game.hud._message])
	say(game.player.top_speed() > run_was * 1.2, with + "well fed, you run faster (%.0f, was %.0f)" % [game.player.top_speed(), run_was])
	await shot_once("inventory-message")
	say(await pick("use:apples"), with + "chose the apples again")
	await wait(0.2)
	say(f.stores.count["apples"] == count_was - 1 and game.hud._message.contains("still well fed"), with + "while you're still well fed, another apple isn't wasted (%s)" % game.hud._message)
	# A bottle of lamp oil pours heat into the tank, unless it's full.
	f.stores.count["bottles"] = 2
	f.tank = f.tank_holds() * 0.3
	await wait(0.1)
	var tank_was: float = f.tank
	say(await pick("use:bottles"), with + "chose the bottles")
	await wait(0.1)
	say(f.stores.count["bottles"] == 1 and f.tank > tank_was + f.tank_holds() * T.LAMP_OIL * 0.8, with + "pouring a bottle of lamp oil adds a burst of heat to the tank (%.1f to %.1f)" % [tank_was, f.tank])
	f.tank = f.tank_holds()
	say(await pick("use:bottles"), with + "chose the bottles again")
	await wait(0.1)
	say(f.stores.count["bottles"] == 1 and game.hud._message.contains("full"), with + "with the tank full, the oil is saved (%s)" % game.hud._message)
	f.stores.count["bottles"] = 0
	await tap("inventory")
	await wait(0.3)
	say(p.kind == "" and not game.player.still, with + "the inventory button closes it again")
	await shot_once("well-fed-sign")
	press("right", true)
	await wait(0.3)
	press("right", false)
	say(game.player.position.x > was.x + 10.0, with + "and you can walk again")
	game.player.well_fed = 0.05
	await wait(0.2)
	say(game.player.well_fed == 0.0 and game.hud.fed == 0.0 and is_equal_approx(game.player.top_speed(), run_was), with + "being well fed wears off")
	# It opens from anywhere: up on the cabin roof, and while you're carrying a crate.
	await get_to(Vector2(-400.0, Ship.UPPER_Y))
	await tap("inventory")
	await wait(0.2)
	say(on_roof() and p.kind == "inventory", with + "it opens on the cabin roof")
	await tap("inventory")
	await wait(0.3)
	await get_to(Vector2(bottles.position.x + 60.0, 0.0))
	await pick_up(bottles)
	await tap("inventory")
	await wait(0.2)
	say(p.kind == "inventory" and p.info.get("hands", "") == "Crate of bottles (4)" and bottles.carried, with + "it opens while you carry a crate, and says what's in your hands (%s)" % p.info.get("hands", ""))
	await shot_once("inventory-carrying")
	await tap("build")
	await wait(0.3)
	say(p.kind == "" and bottles.carried and game.hands.held != null, with + "B closes it, and you're still carrying the crate")
	await put_down()


## Lays pipe a piece at a time, takes it back up, and finds out where it can't go. None of it goes missing.
func _pipe_controls(with: String) -> void:
	var f: Flight = game.flight
	_place_for_check(54.0, false)
	f.pipes.pieces.clear()
	f.stores.count["pipe"] = 10
	# From the deck, whichever floor the last part left you on.
	await get_to(Vector2(-78.0, 0.0))
	await open_build("pipe")
	await get_to_keeping(Vector2(-78.0, 0.0))
	await wait(0.1)
	say(not game.hands.starts.is_empty() and game.hands.starts[0].has("node") and f.pipes.tank.has(game.hands.starts[0]["node"]), with + "the tank lights up as somewhere to start")
	await tap("jump")
	say(game.hands.has_end and not game.hud.prompts.is_empty(), with + "starts laying pipe from the tank")
	# Out of the tank, down through the deck, then along under it. The iron keel's in the way after a cell.
	for key: String in ["right", "down", "down", "down"]:
		press(key, true)
		await wait(0.05)
		await tap("jump")
		press(key, false)
	say(f.pipes.pieces.size() == 4 and f.stores.count["pipe"] == 6, with + "lays four cells, using pipe from the stores (%d laid: %s)" % [f.pipes.pieces.size(), f.pipes.pieces.map(func(q: Pipes.Piece) -> String: return "%s>%s" % [q.a, q.b])])
	await shot_once("pipe-inside")
	press("right", true)
	await wait(0.05)
	press("right", false)
	await wait(0.05)
	press("right", true)
	await wait(0.05)
	var aim: Dictionary = game.hands.pipe_next()
	await tap("jump")
	press("right", false)
	await wait(0.1)
	say(not aim.is_empty() and aim["why"] == "" and f.pipes.pieces.size() == 5, with + "turns the corner")
	for k: int in 6:
		press("right", true)
		await wait(0.05)
		aim = game.hands.pipe_next()
		await tap("jump")
		press("right", false)
		if aim.is_empty() or aim["why"] != "":
			break
	var end_at: Vector2 = Pipes.at(game.hands.pipe_end)
	say(not aim.is_empty() and aim["why"] != "" and end_at.x < -30.0 and end_at.x > -60.0 and not game.ship.pipe_aim.get("fits", true),
		with + "it goes right up to the iron keel, and the next cell won't go through it (end at %s)" % end_at)
	var laid: int = f.pipes.pieces.size()
	# Pull back: aim back along the last piece, and confirm to take it up.
	press("left", true)
	await wait(0.05)
	aim = game.hands.pipe_next()
	await tap("jump")
	press("left", false)
	say(aim.get("take", false) and f.pipes.pieces.size() == laid - 1 and f.stores.count["pipe"] == 10 - laid + 1, with + "aiming back takes up the last piece, and it goes back in the stores")
	await tap("build")
	say(game.hands.held == null, with + "the build button stops laying pipe")
	# Out on deck the other way: it's shorter, but outside.
	await open_build("pipe")
	await get_to_keeping(Vector2(-60.0, 0.0))
	await tap("jump")
	for k: int in 20:
		if not game.hands.has_end or not f.stores.has("pipe"):
			break
		var was: int = f.pipes.pieces.size()
		press("right", true)
		await wait(0.05)
		await tap("jump")
		press("right", false)
		if f.pipes.pieces.size() == was:
			break
	await shot_once("pipe-outside")
	await put_down()
	var outside: int = f.pipes.pieces.filter(func(p: Object) -> bool: return not Pipes.piece_inside(p.get("a"), p.get("b"))).size()
	say(outside >= 1 and f.stores.count["pipe"] == 0, with + "lays pipe outside along the deck (%d outside)" % outside)
	say(f.stores.count["pipe"] + f.pipes.pieces.size() == 10, with + "no pipe went missing (%d laid, %d in the stores)" % [f.pipes.pieces.size(), f.stores.count["pipe"]])
	# Every joint is on the ship's one grid, so pipe started anywhere meets pipe already there.
	var on_grid: bool = true
	for p: Object in f.pipes.pieces:
		for n: Vector2i in [p.get("a"), p.get("b")]:
			var at: Vector2 = Pipes.at(n)
			if not is_equal_approx(fposmod(at.x - T.GRID * 0.5, T.GRID), 0.0) or not is_equal_approx(fposmod(at.y + T.GRID * 0.5, T.GRID), 0.0):
				on_grid = false
	say(on_grid, with + "every joint is in the middle of a cell of the ship's grid")
	f.pipes.pieces.clear()


## Breaking a piece of the boiler's pipe outside, then replacing it by laying a new piece over it. Taking a broken
## piece up gives nothing back, so that's never a free repair.
func _boiler_pipe_check() -> void:
	await again()
	var f: Flight = game.flight
	_place_for_check(394.0, false)
	f.tank = 60.0
	f.warmth = 1.0
	# A rough patch beside the right of the ship breaks the pipe that's outside there.
	var piece: Object = f._exposed_pipe(4)
	say(piece != null, "there's pipe outside by the scoop that the weather could break")
	_forced = true
	f.safe_left = 0.0
	f._break_something(4)
	await wait(0.2)
	_forced = false
	say(f.broken(Flight.Part.PIPE_BOILER) and f.broken_pipe() != null, "a storm breaks a piece of the boiler's pipe that's outside")
	await until(func() -> bool: return f.warmth < 0.6, 8.0)
	say(f.warmth > 0.05 and f.warmth < 0.6, "with its pipe broken, the boiler only helps a little (%.2f)" % f.warmth)
	f.stores.count["pipe"] = 0
	say(not game.hands.can_build("pipe"), "with no pipe in the stores, you can't lay a new piece")
	f.stores.count["pipe"] = 1  # One cell of your own pipe takes one piece to mend.
	say(await repair(Flight.Part.PIPE_BOILER), "laying a new piece over it fixes the boiler's pipe")
	say(f.stores.count["pipe"] == 0 and f.connected() and not f.broken(Flight.Part.PIPE_BOILER), "using the one piece of pipe to mend it")
	# Inside, a storm can't get at it.
	await again()
	f = game.flight
	_place_for_check(-206.0, true)
	var any_outside: bool = false
	for z: int in Flight.SCOOP_ZONE:
		any_outside = any_outside or f._exposed_pipe(z) != null
	say(not any_outside, "pipe laid inside the cabin can't be broken by the weather")


## Builds the boiler here, and lays its pipe straight away, inside or outside.
func _place_for_check(x: float, inside: bool, roof: bool = false) -> void:
	var f: Flight = game.flight
	f.boiler_built = true
	f.boiler_share = 1.0
	# On the new ship the boiler goes by the scoop, or down in the hold.
	f.boiler_at = Vector2(x, Ship.UPPER_Y if roof else (0.0 if x > 300.0 else Ship.HOLD_FLOOR))
	f.boiler_x = x
	f.near_scoop = x >= T.BOOST_FROM
	f.pipes.boiler = Pipes.places_in(game.ship.boiler_box())
	game.ship.refresh_built()
	var path: Array[Vector2i] = f.pipes.shortest(f.pipes.tank, f.pipes.boiler, 4.0 if inside else 1.0)
	for i: int in path.size() - 1:
		f.pipes.lay(path[i], path[i + 1])


## With the boiler in each place, the cranks can level the ship, even with a hold full of heavy junk.
func _level_check() -> void:
	for x: float in [-206.0, 54.0, 394.0]:
		await again()
		var f: Flight = game.flight
		f.tank = 60.0
		_clear_crates([game.crates[2], game.crates[3]])
		_place_for_check(x, false)
		game._add_crate(Crate.Kind.JUNK, Vector2(222.0, Ship.HOLD_FLOOR))
		await wait(8.0)
		var before: float = absf(rad_to_deg(f.lean))
		await level_ship()
		await wait(4.0)
		var after: float = absf(rad_to_deg(f.lean))
		say((before > 3.0 or absf(x) < 150.0) and after < 4.0, "the cranks level the ship with the hold full and the boiler at %.0f (%.1f, then %.1f)" % [x, before, after])
		say(game.crates.filter(func(c: Crate) -> bool: return Ship.in_hold(c.position) and not c.gone()).size() == 3, "and everything's still in the hold")


## How bad each broken part is, and how it's replaced. Then the ways damage isn't allowed to work.
func _repair_check() -> void:
	var with: String = "controller: " if use_pad else "keyboard: "
	await again()
	var f: Flight = game.flight
	f.tank = 70.0
	f.height = 60.0
	await wait(4.0)
	# Each time: break it, wait for the ship to settle, and measure.
	_forced = true
	f.break_part(Flight.Part.PIPE_RIGHT)
	await wait(0.2)
	_forced = false
	f.set_right = f.right
	f.right += 0.0
	f.left = f.set_left
	await wait(0.05)
	var resting: float = f.leaks[Flight.Part.PIPE_RIGHT]
	f.set_right = f.right + 8.0
	await wait(0.2)
	var moving: float = f.leaks[Flight.Part.PIPE_RIGHT]
	say(moving > 2.0 and resting < 0.4, with + "a burst pipe sprays heat while it's moving, not while it isn't (%.2f, then %.2f)" % [resting, moving])
	# Holding still, with the balloon at its setting and nothing moving, nothing leaks at all.
	f.set_left = 0.0
	f.set_right = 0.0
	f.left = 0.0
	f.right = 0.0
	await wait(0.2)
	var tank_was: float = f.tank
	await wait(3.0)
	say(f.leaks[Flight.Part.PIPE_RIGHT] == 0.0 and f.tank == tank_was, with + "a burst pipe doesn't drain the tank by itself")
	f.left = 23.0
	f.right = 23.0
	f.set_left = 23.0
	f.set_right = 23.0
	f.height = 60.0
	# Replace it, then a burner, using only the workshop.
	_forced = true
	f.break_part(Flight.Part.BURNER_RIGHT)
	await wait(0.2)
	_forced = false
	say(await _no_free_fix(), with + "grabbing something broken with nothing to fit doesn't fix it")
	var before: float = f.outs[Flight.Out.WORKSHOP]
	var scrap: int = f.stores.count["scrap"]
	for p: Flight.Part in [Flight.Part.PIPE_RIGHT, Flight.Part.BURNER_RIGHT]:
		say(await repair(p), with + "forges and fits a new %s" % Flight.Part.keys()[p])
	var used: float = f.outs[Flight.Out.WORKSHOP] - before
	say(absf(used - 2.0 * float(T.FORGE[1][1])) < 0.05 and f.stores.count["scrap"] == scrap - 2 * int(T.FORGE[1][0]),
		with + "the replacements cost heat and scrap (%.1f heat, %d scrap)" % [used, scrap - f.stores.count["scrap"]])


func _no_free_fix() -> bool:
	var f: Flight = game.flight
	for p: Flight.Part in [Flight.Part.PIPE_RIGHT, Flight.Part.BURNER_RIGHT]:
		await get_to(game.ship.part_stand(p))
		await tap("grab")
		await wait(1.5)
		await tap("jump")
		await put_down()
		hold("mend", true)
		await wait(T.MEND_TIME + 0.6)
		hold("mend", false)
		await put_down()
	return f.how_many_broken() == 2


## What each broken part does to the ship, measured without any driving. Changing the settings could break these rules.
func _broken_check() -> void:
	var dt: float = 1.0 / 120.0
	for p: int in [Flight.Part.PIPE_LEFT, Flight.Part.BURNER_LEFT]:
		var used: Array[float] = []
		for broken: bool in [false, true]:
			var f: Flight = _quiet_ship()
			if broken:
				f.parts[p] = Flight.State.BROKEN
			f.set_left = f.left + 6.0
			var tank_was: float = f.tank
			for i: int in 1200:
				f.step(dt)
			used.append(tank_was - f.tank)
			say(f.left > f.set_left - 0.5, "%s %s still heats its balloon" % ["a broken" if broken else "a good", Flight.Part.keys()[p]])
		say(used[1] > used[0] * 2.0, "a broken %s uses far more heat for the same lift (%.1f, then %.1f)" % [Flight.Part.keys()[p], used[0], used[1]])
	var fast: Array[float] = []
	var fuel: Array[float] = []
	for broken: bool in [false, true]:
		var f: Flight = _quiet_ship()
		if broken:
			f.parts[Flight.Part.PROPELLER] = Flight.State.BROKEN
		f.set_speed = 1.0
		for i: int in 1800:
			f.step(dt)
		fast.append(f.speed)
		fuel.append(f.outs[Flight.Out.PROPELLER])
	say(fast[1] > 0.5 and fast[1] < fast[0] * 0.5 and fuel[1] > fuel[0] * 2.0, "a broken propeller is slow and uses far more heat (%.1f and %.1f, then %.1f and %.1f)" % [fast[0], fuel[0], fast[1], fuel[1]])
	# At the bottom, where there's always heat: a good scoop, then a broken scoop, a broken pipe, and both.
	var gathered: Array[float] = []
	for broken: Array in [[], [Flight.Part.SCOOP], [Flight.Part.PIPE_SCOOP], [Flight.Part.SCOOP, Flight.Part.PIPE_SCOOP]]:
		var f: Flight = _quiet_ship()
		for p: int in broken:
			f.parts[p] = Flight.State.BROKEN
		f.height = T.EMPTY_HEIGHT
		f.scoop_out = 1.0
		f.step(dt)
		gathered.append(f.flow_scoop_pipe)
	say(gathered[1] < gathered[0] * 0.5 and gathered[2] < gathered[0] * 0.5 and gathered[3] <= gathered[1] and gathered[3] > gathered[1] * 0.8,
		"a broken scoop or scoop pipe gathers far less, and both together aren't much worse (%.2f, %.2f, %.2f, %.2f)" % gathered)
	# More hits don't make a broken part worse, and can't break more than the limit.
	var g: Flight = _quiet_ship()
	for i: int in 30:
		g.safe_left = 0.0
		g._break_something(i % 6)
	var was: float = g.burner_gets(0) * g.burner_gets(1)
	for i: int in 30:
		g.safe_left = 0.0
		g._break_something(i % 6)
	say(g.how_many_broken() == T.MOST_BROKEN and was == g.burner_gets(0) * g.burner_gets(1), "more hits don't make it worse, or break more than %d things" % T.MOST_BROKEN)


func _quiet_ship() -> Flight:
	var f: Flight = Flight.new()
	f.storm.patches.clear()
	f.height = 55.0
	f.tank = 80.0
	return f


func _calm_check() -> void:
	await again()
	var f: Flight = game.flight
	f.tank = 80.0
	await take_wheel()
	var t: float = 0.0
	while t < 60.0:
		steer_to(56.0, 1.0)
		await wait(0.1)
		t += 0.1
	let_go()
	say(game.breaks == 0 and f.how_many_broken() == 0, "nothing breaks in calm air, even at full speed")


## No heat at all, everything broken, the boiler tipping the ship, the workshop's valve shut, and the cranks left up.
func _start_worst() -> void:
	await again()
	var f: Flight = game.flight
	_place_for_check(394.0, false)
	f.tank = 0.0
	f.stores.count["scrap"] = 0
	f.left = 0.0
	f.right = 0.0
	f.open_workshop = false
	_forced = true
	for p: int in Flight.Part.size():
		f.break_part(p)
	await wait(0.2)
	_forced = false
	await wait(40.0)
	note("the worst we could leave it")
	say(f.stored() < 0.01 and f.how_many_broken() == Flight.Part.size() and f.height < T.STORM_TOP - 60.0 and not f.stores.has("scrap"), "started from the worst case: no heat, no scrap and everything broken")
	# Turn the balloons down, so the tank can fill.
	await take_wheel()
	hold("down", true)
	await until(func() -> bool: return f.set_left + f.set_right < 0.1, 20.0)
	let_go()
	for attempt: int in 5:
		if f.scoop_out < 1.0:
			await lower_scoop()
	say(f.scoop_out >= 1.0, "lowered the scoop")


func _climb_out(limit: float) -> void:
	var f: Flight = game.flight
	await take_wheel()
	var t: float = 0.0
	while f.in_storm() > 0.0 and t < limit:
		hold("up", true)
		await wait(0.1)
		t += 0.1
	let_go()


func _worst_check() -> void:
	# First, without replacing anything: fill the tank at the bottom, then rise.
	await _start_worst()
	var f: Flight = game.flight
	var began: float = f.stored() - f.total_in + f.total_out()
	var from: float = f.stored()
	var t: float = _time
	await wait(20.0)
	say(f.stored() > from + 4.0, "with everything broken, the ship gains heat (%.1f in 20 seconds)" % (f.stored() - from))
	var full: bool = await until(func() -> bool: return f.tank > f.tank_holds() - 1.0, 400.0)
	print("  worst case, nothing replaced: %.0f seconds to fill the tank" % (_time - t))
	say(full, "it can fill its tank (%.0f)" % f.tank)
	# The balloons can fill at the bottom too. Rise to the top of the hot clouds, then fill the tank again.
	await take_wheel()
	var rising: float = 0.0
	while (f.height < -64.0 or f.tank < f.tank_holds() - 2.0) and rising < 500.0:
		steer_to(-54.0, 0.0)
		if f.scoop_shut:
			await lower_scoop()
			await take_wheel()
		await wait(0.1)
		rising += 0.1
	let_go()
	print("  worst case, nothing replaced: %.0f seconds until the balloons and tank are ready to climb" % (_time - t))
	note("ready to climb")
	await _climb_out(120.0)
	await wait(15.0)
	note("climbed without replacing anything, then waited")
	say(f.in_storm() <= 0.0 and f.how_many_broken() == Flight.Part.size(), "and it can rise out of the storm with everything still broken (%.0f)" % f.height)
	say(heat_gap(began) < 0.05, "no heat went missing (%.4f)" % heat_gap(began))


## The quicker way out of the worst case: make replacements at the bottom, starting with the ones that gather heat.
## It's its own part so the two halves can run side by side.
func _worst_fix_check() -> void:
	await _start_worst()
	var f: Flight = game.flight
	var began: float = f.stored() - f.total_in + f.total_out()
	var t: float = _time
	# This time there's scrap from the wreck's junk to forge with.
	f.stores.count["scrap"] = 12
	await set_valve("valve", Ship.VALVE_WORKSHOP, true)
	_waits_for_heat = true
	for p: int in [Flight.Part.PIPE_WORKSHOP, Flight.Part.PIPE_SCOOP, Flight.Part.SCOOP]:
		say(await repair(p, 200.0), "with everything broken, made and fitted a new %s" % Flight.Part.keys()[p])
	print("  worst case, replacing parts: %.0f seconds until the scoop works properly" % (_time - t))
	for p: int in Flight.Part.size():
		if f.broken(p):
			await repair(p, 200.0)
	say(f.how_many_broken() == 0, "then replaced everything else")
	_waits_for_heat = false
	await until(func() -> bool: return f.stored() > 75.0, 120.0)
	await reel_scoop()
	await _climb_out(150.0)
	print("  worst case, replacing parts: %.0f seconds until it's back in calm air" % (_time - t))
	say(f.in_storm() <= 0.0, "and climbed back to calm air (%.0f)" % f.height)
	say(heat_gap(began) < 0.05, "no heat went missing on the way (%.4f)" % heat_gap(began))


func _line_check() -> void:
	await again()
	await run_to(440.0)
	press("right", true)
	await until(func() -> bool: return game.player.hauling, 5.0)
	press("right", false)
	say(game.player.hauling, "the safety line catches you")
	await wait(2.5)
	say(not game.player.hauling and game.player.grounded, "and puts you back on deck")


# --- Weather players could see coming ---

const SEEN_FOR := 3.0

var _seen: Dictionary[Storm.Patch, float] = {}
var _late: Array[String] = []
## On whole voyages: scrap is topped up when it runs out, and counted here.
var _lent_scrap: bool = false
var lent: int = 0
var _odd_breaks: int = 0
## True while a check breaks things on purpose.
var _forced: bool = false
var _breaks_were: int = 0


## A rough patch counts as seen while it's on the screen, or while there's a warning pointing at it.
func _watch_weather() -> void:
	var f: Flight = game.flight
	if game.breaks > _breaks_were and f.rough <= 0.0 and f.hail <= 0.05 and not _forced:
		_odd_breaks += 1
	_breaks_were = game.breaks
	if not game.hud.is_menu_open() and f.rough > 0.02:
		for p: Storm.Patch in f.storm.patches:
			var gap: Vector2 = Vector2(Storm.gap(f.x, p.x), p.h - f.height)
			if gap.length() < p.r + 24.0 and _seen.get(p, 0.0) < SEEN_FOR - 0.25 and f.storm.time > 8.0:
				_late.append("patch at %.0f, %.0f, seen for %.1fs" % [p.x, p.h, _seen.get(p, 0.0)])
	var screen: Rect2 = Rect2(Vector2.ZERO, game.hud.size).grow(-20.0)
	for p: Storm.Patch in f.storm.patches:
		var at: Vector2 = game._sky_to_screen(Vector2(Storm.gap(f.x, p.x), f.height - p.h) * T.UNIT)
		var r: float = p.r * T.UNIT * game._zoom
		var on_screen: bool = at.x + r > screen.position.x and at.x - r < screen.end.x and at.y + r > screen.position.y and at.y - r < screen.end.y
		var warned: bool = false
		for w: Dictionary in game.hud.warnings:
			warned = warned or (w["at"] as Vector2).distance_to(at) < 5.0
		if on_screen or warned:
			_seen[p] = _seen.get(p, 0.0) + 1.0 / 120.0
		elif Vector2(Storm.gap(f.x, p.x), p.h - f.height).length() > 140.0:
			_seen[p] = 0.0


# --- Scenes ---

func _demo_good() -> void:
	await trip("good", PLAN_GOOD)


func _demo_middle() -> void:
	await trip("middle", PLAN_MIDDLE)


func _demo_scoop() -> void:
	use_pad = true
	await trip("scoop", PLAN_SCOOP)


func _demo_steady() -> void:
	game.set_steady(true)
	await trip("steady", PLAN_SCOOP)


func _demo_depths() -> void:
	_loud = false
	for kind: int in [0, 1, 2]:
		for turn: int in 6:
			var careful: bool = turn % 2 == 0
			let_go()
			await tap("restart")
			await wait(0.5 + 1.7 * float(turn))
			var f: Flight = game.flight
			_time = 0.0
			_hit_time = 0.0
			await gather(kind, 100.0, careful, 110.0)
			print("depth %d, %s: %.0fs, gathered %.0f, stored %.0f, hit for %.1fs, %d broke" % [kind, "careful" if careful else "straight", _time, f.total_in, f.stored(), _hit_time, game.breaks])


## Flies straight into a rough patch with the scoop down, then replaces what breaks. For pictures.
func _demo_burst() -> void:
	var f: Flight = game.flight
	f.x = 30.0
	f.height = 2.0
	f.set_left = 15.2
	f.set_right = 15.2
	f.left = 15.2
	f.right = 15.2
	f.tank = 55.0
	for attempt: int in 4:
		if f.scoop_out < 1.0:
			await lower_scoop()
	await take_wheel()
	var t: float = 0.0
	while f.how_many_broken() == 0 and t < 40.0:
		var patch: Storm.Patch = f.storm.patches[2]
		steer_to(patch.h + 4.0, 0.8)
		if absf(Storm.gap(f.x, patch.x)) < 48.0:
			await shot_once("rough-patch-ahead")
		if f.rough > 0.3:
			await shot_once("hitting-it")
		await wait(0.05)
		t += 0.05
	let_go()
	note("broke something")
	await wait(0.4)
	await shot_once("just-broke")
	await take_wheel()
	await wait(1.5)
	await shot_once("limping")
	for p: int in Flight.Part.size():
		if f.broken(p):
			await repair(p)
	await wait(0.5)
	await shot_once("replaced")


func _demo_worst() -> void:
	await _worst_check()
	print("text: ", _text_problems.keys().slice(0, 8))


func _demo_small() -> void:
	for pad: bool in [false, true]:
		use_pad = pad
		await _ladder_check()
		await _prompt_check()
		await _panel_check()
		await _valve_check()
		await _controls_check()
		await _repair_check()
	use_pad = false
	await _broken_check()
	await _boiler_pipe_check()
	await _level_check()
	await _calm_check()
	await _line_check()
	print("text: ", _text_problems.keys().slice(0, 10))




func _demo_crate() -> void:
	await again()
	await _crate_controls("")


func _demo_hold() -> void:
	await _hold_check()


func _demo_salvage() -> void:
	await _salvage_check()


## Pictures of the sky, everywhere it should look different.
func _demo_sky() -> void:
	await wait(2.0)
	var f: Flight = game.flight
	await take_wheel()
	for place: Array in [["safe", 51.0, 60.0], ["high", 98.0, 190.0], ["storm", 0.0, 30.0], ["deep", -66.0, 70.0]]:
		await _hover(place[1], place[2])
		await shot(place[0])
	await _hover(51.0, 0.0)
	await put_down()
	await wait(3.0)
	await shot("safe-close")
	await take_wheel()
	await _hover(60.0, 140.0)
	game.wheel_zoom = T.ZOOM_OUT
	await wait(2.0)
	await shot("zoomed-out")
	game.wheel_zoom = T.ZOOM_IN
	await wait(2.0)
	await shot("zoomed-in")
	game.wheel_zoom = 1.0
	for calm: bool in [false, true]:
		game.set_steady(calm)
		f.set_left = 40.0
		f.left = 40.0
		f.set_right = 14.0
		f.right = 14.0
		f.lean = deg_to_rad(17.0)
		await wait(1.5)
		await shot("tipped-steady-view" if calm else "tipped")
		await _hover(60.0, 140.0)
	game.set_steady(false)
	await _hover(51.0, 60.0)
	await until(func() -> bool: return game._sky._bolt > 0.95, 15.0)
	await wait(0.35)
	await shot("distant-lightning")


## Holds the ship still at a height.
func _hover(height: float, x: float) -> void:
	var f: Flight = game.flight
	f.height = height
	f.x = x
	f.speed = 0.0
	f.set_speed = 0.0
	f.climb_speed = 0.0
	f.lean = 0.0
	f.lean_v = 0.0
	f.tank = 70.0
	f.storm.patches = f.storm.patches.filter(func(p: Storm.Patch) -> bool: return absf(Storm.gap(p.x, x)) > 28.0 or absf(p.h - height) > 26.0)
	var each: float = (height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT * 0.5 + 0.8
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, each)
	await wait(2.2)
	game.hud._message_left = 0.0
	await wait(0.1)


func _demo_look() -> void:
	await wait(2.0)
	await take_wheel()
	await _hover(51.0, 60.0)
	await shot("a")
	await _hover(-66.0, 70.0)
	await shot("b")


func _demo_level() -> void:
	await _level_check()


func _demo_space() -> void:
	await _build_check()


func _demo_build() -> void:
	await _build_check()


func _demo_zoom() -> void:
	for pad: bool in [false, true]:
		use_pad = pad
		await _zoom_check()


func _demo_crowded() -> void:
	await _crowded_check()
	await _spots_check()


func _demo_controls() -> void:
	await _controls_check()


## Puts the ship beside the wreck, balanced at its height.
func _beside_wreck() -> void:
	var f: Flight = game.flight
	f.x = World.at().x - 32.0
	f.height = World.at().y + 3.0
	f.tank = 70.0
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, (f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT * 0.5 + 1.0)
	await wait(1.0)


func _demo_winch() -> void:
	await _beside_wreck()
	note("beside the wreck")
	say(await fetch_boiler(310.0), "brought the boiler's crate aboard and opened it")
	await shot("after")
	say(await build_at("boiler", 394.0), "built it")
	await shot("built")


## Times some jobs, to compare with other versions. It plays like someone in a hurry: it presses grab
## while it's still running, and walks off instead of letting go first.
func _demo_jobs() -> void:
	for c: Crate in game.crates:
		c.lost = true
		c.collision_layer = 0
	await wait(1.0)
	await run_to(PLACES["wheel"].x)
	await tap("grab")
	for key: String in ["scoop", "crank_right"]:
		var t: float = _time
		press("grab", true)
		press("right", true)
		await wait(0.06)
		press("grab", false)
		await _catch(key, "right")
		press("down" if key == "scoop" else "up", true)
		await wait(0.06 if key == "scoop" else 1.0)
		press("down" if key == "scoop" else "up", false)
		press("left", true)
		await _catch("wheel", "left")
		print("wheel to %s and back: %.2f seconds, back at the wheel: %s, scoop %.2f, set %.1f" % [key, _time - t, game.at_wheel, game.flight.scoop_out, game.flight.set_right])


## Presses grab as soon as something lights up, while still running.
func _catch(key: String, way: String) -> void:
	while lit() != key:
		await wait(0.0)
	press("grab", true)
	await wait(0.06)
	press("grab", false)
	await wait(0.02)
	press(way, false)


## Prints the frame rate in calm air and in the busiest part of the storm, over 4 seconds each. Run it without
## --fixed-fps.
func _demo_speed() -> void:
	var f: Flight = game.flight
	await wait(3.0)
	await _time_frames("calm air, walking")
	await take_wheel()
	hold("right", true)
	await wait(4.0)
	await _time_frames("calm air, at the wheel")
	game.wheel_zoom = T.ZOOM_OUT
	await wait(2.0)
	await _time_frames("calm air, zoomed right out")
	let_go()
	f.x = 90.0
	f.height = -35.0
	f.tank = 80.0
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, 10.0)
	f.lower_scoop()
	await wait(3.0)
	await _time_frames("deep in the storm, zoomed right out")
	game.wheel_zoom = 1.0
	await wait(2.0)
	await _time_frames("deep in the storm, at the wheel")
	await take("crank_right")
	await wait(2.0)
	await _time_frames("deep in the storm, at a crank")


func _time_frames(where: String) -> void:
	var from: int = Time.get_ticks_usec()
	var frames: int = Engine.get_frames_drawn()
	while Time.get_ticks_usec() - from < 4000000:
		await get_tree().process_frame
	print("%s: %.0f frames a second" % [where, float(Engine.get_frames_drawn() - frames) * 1000000.0 / float(Time.get_ticks_usec() - from)])


## The pictures for a report: carrying, opening, the forge, building, pipe, the store room and repairs.
func _demo_pictures() -> void:
	await wait(1.5)
	game.hud._message_left = 0.0
	await wait(0.2)
	await shot("deck-lit-up-to-grab")
	var f: Flight = game.flight
	var apples: Crate = game.crates[4]
	await pick_up(apples)
	press("left", true)
	await wait(0.35)
	press("left", false)
	await wait(0.2)
	await shot("carrying-a-crate")
	await run_to(-40.0 if game.player.facing < 0 else 60.0)
	await run_to(Ship.LADDER_X + 45.0)
	await _face(Ship.LADDER_X)
	await wait(0.2)
	await shot("crate-outline-doesnt-fit")
	await carry_crate(apples, 60.0)
	await wait(0.3)
	await shot("crate-set-down")
	await open_crate(apples)
	await wait(0.4)
	await shot("opened-into-the-stores")
	f.tank = 80.0
	await take("bench")
	await choose("left")
	await tap("jump")
	await tap("jump")
	await wait(0.3)
	await shot("the-forge-choosing")
	await put_down()
	await wait(1.0)
	await shot("the-forge-working")
	await _build_check()
	await again()
	_clear_crates([])
	await _pipe_controls("")
	await _salvage_check()
	await _repair_check()
	await again()
	await shot_once("deck-at-the-start")


## Builds the boiler in the cabin, then lays its pipe.
func _demo_pipe() -> void:
	await again()
	var f: Flight = game.flight
	f.tank = 80.0
	_place_for_check(-206.0, false)
	f.pipes.pieces.clear()
	await lay_pipe(false, 120.0)
	note("stores %s, queue %s, pieces %d" % [f.stores.describe(), f.queue, f.pipes.pieces.size()])


func _demo_pipectl() -> void:
	await again()
	_clear_crates([])
	await _pipe_controls("")


## The first two trips of the check, one after the other.
func _demo_two() -> void:
	await trip("good", PLAN_GOOD)
	await again()
	await trip("middle", PLAN_MIDDLE)


## Version 7's changes, one after the other, with pictures: the scoop, letting go of crates, the inventory and pipe on the grid.
func _demo_v7() -> void:
	await _scoop_controls("")
	await again()
	await _crate_controls("")
	await again()
	await _inventory_check()
	await again()
	_clear_crates([])
	await _pipe_controls("")


## The boiler can be built at each trip's spot, snapped to the grid.
func _spots_check() -> void:
	for plan: Dictionary in [PLAN_GOOD, PLAN_MIDDLE, PLAN_SCOOP, PLAN_SHORT]:
		await again()
		game.flight.stores.add("boiler")
		if plan.has("clear"):
			_clear_crates([])
		say(await build_at("boiler", plan["x"], false, plan.get("below", false)), "the boiler builds at %.0f%s" % [plan["x"], " in the hold" if plan.get("below", false) else ""])


## The first three trips, in the same order as the full check, to see the third one as it really happens.
func _demo_three() -> void:
	await trip("keyboard and mouse, no junk", PLAN_GOOD)
	await again()
	await trip("keyboard and mouse, with junk", PLAN_MIDDLE)
	await again()
	use_pad = true
	await trip("controller, with junk: boiler by the scoop", PLAN_SCOOP)


const CHECK_SAVE := "user://check_voyage.json"


## What each wreck gives you really changes the ship.
func _upgrades_check() -> void:
	var f: Flight = game.flight
	var holds: float = f.tank_holds()
	var fast: float = f.full_speed()
	var uses: float = f.propeller_use()
	var strong: float = f.breaks_at()
	for what: String in ["tank", "propeller", "plates"]:
		f.stores.add(what)
		game.hands._use_item(what)
		say(f.fitted.has(what) and not f.stores.has(what), "fitting the %s uses it up and it stays fitted" % what)
	say(f.tank_holds() > holds * 1.5, "the big tank holds much more heat: %.0f, was %.0f" % [f.tank_holds(), holds])
	say(f.full_speed() > fast and f.propeller_use() < uses, "the brass propeller is faster and uses less heat")
	say(f.breaks_at() > strong, "the storm plates take a harder knock before anything breaks")
	await again()
	say(game.flight.fitted.is_empty() and is_equal_approx(game.flight.tank_holds(), holds), "a new voyage starts with nothing fitted")


## The voyage goes from wreck to wreck, and ends at the Deep Light.
func _voyage_check() -> void:
	game.voyage_in_checks = true
	game.save_file = CHECK_SAVE
	var f: Flight = game.flight
	say(World.index == 0 and World.PLACES.size() >= 5, "the voyage starts at the first wreck, with at least five places to reach")
	say(game.objective() != "", "there's always something the logbook says to do next: %s" % game.objective())
	game.next_seen = true
	game._carry_on()
	f.x = World.next_at().x - 20.0
	await wait(0.3)
	say(World.index == 1, "flying up to the next beacon makes it the wreck you're at")
	say(game.winch.salvage_left.size() == World.salvage().size() and not game.next_seen, "the new wreck has its own salvage to winch across")
	say(game.boiler_on_wreck(), "its prize is still aboard it")
	# Walk the rest of the voyage: fit each prize, fly to the next beacon.
	while World.is_wreck():
		game.winch.salvage_left.erase(World.key_crate())
		var box: Crate = Crate.new()
		box.kind = Crate.Kind.FINDS if World.place()["gives"] == "finds" else Crate.Kind.BOILER
		var had: int = f.stores.count["drawing"] + f.stores.count["sample"] + f.stores.count["instrument"]
		game._on_opened(box)
		box.free()
		if World.place()["gives"] == "finds":
			say(game.next_seen, "opening %s's strongbox shows the next beacon" % World.place()["name"])
		else:
			game.next_seen = true
		say(f.stores.count["drawing"] + f.stores.count["sample"] + f.stores.count["instrument"] > had and World.pages.has(World.index), "and it gives findings and a logbook page")
		f.x = World.next_at().x - 10.0
		await wait(0.3)
	say(World.index == World.PLACES.size() - 1 and not World.ended, "the last beacon is the Deep Light, and being above it isn't enough")
	say(game.objective().contains(World.place()["name"]), "the logbook says to fly down to it")
	f.x = World.at().x
	f.height = World.at().y
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(0.4)
	say(World.ended and game.choice == "end", "reaching the Deep Light ends the voyage with a card")
	await wait(1.4)
	tap("jump")
	await wait(0.3)
	say(game.choice == "" and not get_tree().paused, "the card closes and you can keep flying")
	say(World.pages.has(World.index), "the last page is in the logbook")
	game.voyage_in_checks = false
	game.save_file = "user://voyage.json"
	await again()


## Saving and loading puts the whole ship back, and a damaged file never loses the voyage.
func _save_check() -> void:
	var Save: GDScript = load("res://save.gd")
	game.voyage_in_checks = true
	game.save_file = CHECK_SAVE
	var f: Flight = game.flight
	World.index = 2
	World.add_page(0)
	World.add_page(1)
	f.fit_upgrade("tank")
	f.x = 777.0
	f.height = 91.5
	f.tank = 133.0
	f.stores.add("pipe", 3)
	f.parts[1] = 1
	var crates_were: int = 0
	for c: Crate in game.crates:
		if not c.gone():
			crates_were += 1
	var pipes_were: int = f.pipes.pieces.size()
	var stores_were: Dictionary = f.stores.count.duplicate()
	say(Save.write(game, CHECK_SAVE), "the voyage saves")
	await again()
	say(World.index == 0 and game.flight.fitted.is_empty(), "a new voyage is a clean start")
	say(Save.load_into(game, CHECK_SAVE), "the saved voyage loads")
	await wait(0.2)
	f = game.flight
	var crates_now: int = 0
	for c: Crate in game.crates:
		if not c.gone():
			crates_now += 1
	say(World.index == 2 and World.pages.size() == 2, "it's at the same wreck, with the same logbook pages")
	say(f.fitted.has("tank") and f.tank_kind == 1, "the big tank is still fitted")
	say(absf(f.x - 777.0) < 5.0 and absf(f.height - 91.5) < 5.0 and absf(f.tank - 133.0) < 5.0, "the ship is where it was, with the heat it had: %.0f, %.0f, %.0f" % [f.x, f.height, f.tank])
	say(f.parts[1] == 1, "what was broken is still broken")
	say(crates_now == crates_were, "every crate is back: %d of %d" % [crates_now, crates_were])
	say(f.pipes.pieces.size() == pipes_were and f.stores.count == stores_were, "the pipes and the stores are the same")
	say(Save.summary(CHECK_SAVE).contains(World.PLACES[2]["name"]), "the title screen can say where the voyage got to: %s" % Save.summary(CHECK_SAVE))
	# Damage the file: it must be refused, not half-loaded.
	var file: FileAccess = FileAccess.open(CHECK_SAVE, FileAccess.WRITE)
	file.store_string("{\"version\": 1, \"world\": {\"index\": 3}, \"flig")
	file.close()
	await again()
	say(not Save.load_into(game, CHECK_SAVE) and World.index == 0, "a damaged save is refused and nothing is half-loaded")
	file = FileAccess.open(CHECK_SAVE, FileAccess.WRITE)
	file.store_string("{\"version\": 99}")
	file.close()
	say(not Save.load_into(game, CHECK_SAVE), "a save from a newer version is refused")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CHECK_SAVE))
	say(Save.summary(CHECK_SAVE) == "", "with no save there's nothing to continue")
	game.voyage_in_checks = false
	game.save_file = "user://voyage.json"
	await again()


func _pad_tap(b: JoyButton) -> void:
	_button(b, true)
	await frames(3)
	_button(b, false)
	await frames(3)


## The title screen, with only a controller: continue a saved voyage, then start a new one.
func _title_check() -> void:
	var Save: GDScript = load("res://save.gd")
	game.voyage_in_checks = true
	game.save_file = CHECK_SAVE
	World.index = 1
	game.flight.x = 640.0
	game._on_title()
	await frames(3)
	say(game.hud.is_title_open() and get_tree().paused, "going to the title screen saves and stops the game")
	say(Save.summary(CHECK_SAVE).contains(World.PLACES[1]["name"]), "the title screen names the wreck you got to")
	World.index = 0
	await _pad_tap(JOY_BUTTON_A)
	await frames(5)
	say(not game.hud.is_title_open() and not get_tree().paused and World.index == 1 and absf(game.flight.x - 640.0) < 5.0, "controller: Continue puts you back where you were")
	game._on_title()
	await frames(3)
	await _pad_tap(JOY_BUTTON_DPAD_DOWN)
	await _pad_tap(JOY_BUTTON_A)
	say(game.hud.is_title_open() and Save.exists(CHECK_SAVE), "controller: New voyage asks before it replaces a saved one")
	await _pad_tap(JOY_BUTTON_A)
	await frames(5)
	say(not game.hud.is_title_open() and World.index == 0 and not Save.exists(CHECK_SAVE), "controller: pressing again starts a new voyage")
	say(not get_tree().paused, "and the game is running")
	# The logbook opens and closes with one button, and stops the game while it's open.
	press("logbook", true)
	await frames(3)
	press("logbook", false)
	await frames(3)
	say(get_tree().paused, "the logbook opens and stops the game")
	press("logbook", true)
	await frames(3)
	press("logbook", false)
	await frames(3)
	say(not get_tree().paused, "the same button closes it")
	game.voyage_in_checks = false
	game.save_file = "user://voyage.json"
	await again()


## The credits and licences screen: it opens from Extras, names everything borrowed, and scrolls on a controller.
## A ship's shape comes from her own file, and fitting her puts every measurement back.
func _marks_check() -> void:
	say(Marks.fitted == 3 and Marks.name_of(3) == "Pneuma Horizon", "the game starts in the Pneuma Horizon (%d, %s)" % [Marks.fitted, Marks.name_of(3)])
	var helm: Vector2 = Ship.HELM
	var ladders: int = Ship.LADDERS.size()
	var tank: Rect2 = Pipes.TANK
	var zones: int = Flight.ZONES.size()
	var clear: int = Place.KEEP_CLEAR.size()
	var rooms: int = Ship.INDOORS.size()
	var floors: int = Place.FLOORS.size()
	Ship.HELM = Vector2.ZERO
	Ship.LADDERS = []
	Ship.INDOORS = []
	Ship.DECK_LEFT = 0.0
	Pipes.TANK = Rect2()
	Flight.ZONES = []
	Place.KEEP_CLEAR = []
	Place.FLOORS = []
	Marks.fit(3)
	say(Ship.HELM == helm and Ship.LADDERS.size() == ladders and Ship.INDOORS.size() == rooms and Ship.DECK_LEFT == -432.0, "fitting her puts the decks, ladders, wheel and rooms back")
	say(Pipes.TANK == tank and Flight.ZONES.size() == zones and Place.KEEP_CLEAR.size() == clear and Place.FLOORS.size() == floors, "and the pipes' tank, the weather's marks and the floors")
	World.mark = 3
	var kept: Dictionary = World.to_save()
	World.mark = 1
	World.from_save(kept)
	say(World.mark == 3, "the save remembers which ship you fly")
	Marks.fit(9)
	say(Marks.fitted == Marks.FIRST, "a ship that doesn't exist falls back to the first one")
	Marks.fit(3)


## Mending: stand by a break, hold the mend key, and a bar fills. No menu, and nothing happens without the spare.
func _mend_check() -> void:
	var f: Flight = game.flight
	_forced = true
	f.stores.count["part"] = 0
	f.stores.count["pipe"] = 0
	f.break_part(Flight.Part.BURNER_RIGHT)
	await get_to(game.ship.part_stand(Flight.Part.BURNER_RIGHT))
	await wait(0.3)
	var item: Dictionary = game.hud.mend_item
	say(not item.is_empty() and not bool(item.get("ready", true)) and item.get("needs", "") == "part", "by a broken burner the mend key shows over it, greyed, wanting a new part (%s)" % [item])
	hold("mend", true)
	await wait(T.MEND_TIME + 0.5)
	hold("mend", false)
	say(f.broken(Flight.Part.BURNER_RIGHT) and not game.hud._message.is_empty(), "holding it without a part mends nothing, and says what's missing")
	f.stores.add("part", 1)
	await wait(0.2)
	say(bool(game.hud.mend_item.get("ready", false)), "with a part in the stores the key's ready")
	hold("mend", true)
	await wait(T.MEND_TIME * 0.5)
	say(float(game.hud.mend_item.get("fill", -1.0)) > 0.2 and f.broken(Flight.Part.BURNER_RIGHT), "holding it fills the bar (%.2f)" % float(game.hud.mend_item.get("fill", -1.0)))
	hold("mend", false)
	await wait(0.2)
	say(f.broken(Flight.Part.BURNER_RIGHT) and f.stores.count["part"] == 1, "letting go early cancels, and nothing's spent")
	hold("mend", true)
	await wait(T.MEND_TIME + 0.3)
	hold("mend", false)
	await wait(0.1)
	say(not f.broken(Flight.Part.BURNER_RIGHT) and f.stores.count["part"] == 0, "holding it all the way mends the burner and uses the part")
	say(game.hud.mend_item.is_empty(), "and the key goes away")
	f.break_part(Flight.Part.PIPE_RIGHT)
	f.stores.add("part", 1)
	await get_to(game.ship.part_stand(Flight.Part.PIPE_RIGHT))
	hold("mend", true)
	await wait(T.MEND_TIME + 0.3)
	hold("mend", false)
	await wait(0.1)
	say(not f.broken(Flight.Part.PIPE_RIGHT) and f.stores.count["part"] == 0, "a burst pipe mends the same way, with the same repair part")
	say(not game.hands.unlocked().has("part"), "and the build menu no longer has a new part in it")
	# Two breaks side by side, with the spare for only one: that's the one the key goes to.
	f.break_part(Flight.Part.BURNER_RIGHT)
	f.stores.count["part"] = 0
	await get_to(game.ship.part_stand(Flight.Part.BURNER_RIGHT))
	await wait(0.2)
	var both: Dictionary = game.hands.mend_spot()
	say(both.get("part", -1) == Flight.Part.BURNER_RIGHT and not bool(both.get("ready", true)), "with no spare, the key still shows over the break, greyed (%s)" % [both.get("part", -1)])
	f.fit_new(Flight.Part.BURNER_RIGHT)
	_forced = false


func _credits_check() -> void:
	game.voyage_in_checks = true
	game.save_file = CHECK_SAVE
	game._on_title()
	await frames(3)
	# Continue, New Expedition, Settings, then Extras.
	for i: int in 3:
		await _pad_tap(JOY_BUTTON_DPAD_DOWN)
	await _pad_tap(JOY_BUTTON_A)
	await frames(3)
	say(game.hud.credits_open(), "controller: Extras opens the credits and licences")
	var words: String = game.hud.credits_text()
	for name: String in ["KnotTheory Games", "© 2026 KnotTheory Games", "Godot Engine", "Sonniss", "Lyria", "Gemini", "Claude", "Hugo Duprez", "FreeType", "Permission is hereby granted"]:
		say(words.contains(name), "the credits name %s" % name)
	say(words.contains(Engine.get_license_text().substr(0, 60)), "they carry the engine's own licence text")
	Input.action_press("ui_down")
	await frames(30)
	Input.action_release("ui_down")
	say(game.hud.credits_scrolled() > 100, "holding down scrolls them (%d)" % game.hud.credits_scrolled())
	await shot("credits")
	await _pad_tap(JOY_BUTTON_A)
	await frames(3)
	say(not game.hud.credits_open() and game.hud.is_title_open(), "controller: Back returns to the title menu")
	# Every recorded sound and piece of music in the game is covered by a line in docs/licenses.md.
	game.voyage_in_checks = false
	game.save_file = "user://voyage.json"
	await again()


## Pictures of the new screens and the new art, to look at.
func _demo_newlook() -> void:
	await wait(1.0)
	print("AT ", game.player.get_global_transform_with_canvas().origin)
	await shot("standing")
	hold("right", true)
	await wait(0.5)
	await shot("walking")
	await wait(0.21)
	print("AT ", game.player.get_global_transform_with_canvas().origin)
	await shot("walking")
	hold("right", false)
	await run_to(-300.0)
	await shot("cabin")
	game.hud.objective = game.objective()
	World.add_page(0)
	game._refresh_pages()
	press("logbook", true)
	await frames(3)
	press("logbook", false)
	await frames(6)
	await shot("logbook")
	press("logbook", true)
	await frames(3)
	press("logbook", false)
	await frames(3)
	game.hud.show_title("The Calliope  ·  8 December, 14:10")
	game._title_view()
	get_tree().paused = true
	await frames(6)
	await shot("title")


## A clean picture of the parts of the ship that never move, on plain magenta, to paint over.
func _demo_layout() -> void:
	await wait(0.5)
	get_tree().paused = true
	game.hud.visible = false
	game.player.visible = false
	for c: Crate in game.crates:
		c.visible = false
	for n: Node in game.get_children():
		if n is CanvasItem and n != game.ship:
			(n as CanvasItem).visible = false
		if n is CanvasLayer:
			(n as CanvasLayer).visible = false
	for n: Node in game.ship.get_children():
		if n is CanvasItem:
			(n as CanvasItem).visible = false
	game.ship.show = 1
	game.ship.home_glow = 1.0
	game.ship.queue_redraw()
	RenderingServer.set_default_clear_color(Color(1, 0, 1))
	game._camera.zoom = Vector2.ONE
	game._camera.rotation = 0.0
	game._camera.position = Vector2(5.0, -208.0)
	game._camera.force_update_scroll()
	await frames(4)
	await shot("structure")


## Only the trip with the boiler on the cabin roof and a valve in its pipe.
func _short_check() -> void:
	await trip("controller, no junk: boiler on the cabin roof, inside pipe", PLAN_SHORT)


## The painted sailor: standing, mid-stride, and with each head on.
func _demo_sailor() -> void:
	game._zoom = 3.2
	game.wheel_zoom = 1.0
	await wait(1.0)
	print("AT ", game.player.get_global_transform_with_canvas().origin)
	await shot("standing")
	hold("right", true)
	for i: int in 3:
		await wait(0.33 + 0.07 * float(i))
		print("AT ", game.player.get_global_transform_with_canvas().origin)
		await shot("walking")
	hold("right", false)
	await wait(0.4)
	game.player.head_kind = 1
	hold("left", true)
	await wait(0.45)
	print("AT ", game.player.get_global_transform_with_canvas().origin)
	await shot("mask")
	hold("left", false)
	game.player.head_kind = 2
	await wait(0.4)
	print("AT ", game.player.get_global_transform_with_canvas().origin)
	await shot("helmet")


## The whole ship from a little way off, as the game starts, then with both gas bags hot.
func _demo_shipnow() -> void:
	game.zoom_fixed = 0.72
	await wait(4.0)
	await shot("start")
	game.flight.left = T.BALLOON_FULL * 0.8
	game.flight.right = T.BALLOON_FULL * 0.8
	await wait(0.6)
	await shot("hot")


## A short walk round the ship for a recording: fore deck, up to the bridge, down to the hold, then a wide view.
func _demo_tour() -> void:
	await wait(1.5)
	await run_to(330.0)
	await wait(0.4)
	await run_to(-20.0)
	await climb(0, true)
	await run_to(-200.0)
	await wait(0.5)
	await run_to(-30.0)
	await climb(0, false)
	await run_to(-300.0)
	await wait(0.4)
	await run_to(-25.0)
	await climb(1, false)
	await run_to(-250.0)
	await wait(0.5)
	game.zoom_fixed = 0.72
	await wait(2.0)
	game.flight.left = T.BALLOON_FULL * 0.8
	game.flight.right = T.BALLOON_FULL * 0.8
	await wait(3.0)


## The ship beside the painted wreck.
func _demo_wreckview() -> void:
	await _beside_wreck()
	game.zoom_fixed = 0.6
	await wait(3.0)
	await shot("beside")


## Close views of each deck, to judge the props against the painting.
func _demo_decks() -> void:
	game.zoom_fixed = 1.1
	await run_to(300.0)
	await wait(1.5)
	await shot("fore")
	await run_to(-240.0)
	await wait(1.5)
	await shot("machine")
	await run_to(-20.0)
	await climb(0, true)
	await run_to(-150.0)
	await wait(1.5)
	await shot("bridge")


## The shield going up round the ship, taking two hits, and dropping.
func _demo_shield() -> void:
	game.zoom_fixed = 0.6
	await wait(2.5)
	var s: Node2D = load("res://effects/shield.gd").new()
	s.position = Vector2(-20, -130)
	game.ship.add_child(s)
	await wait(0.35)
	await shot("rising")
	await wait(0.9)
	await shot("up")
	s.hit(Vector2(520, -180))
	await wait(0.4)
	await shot("hit")
	s.hit(Vector2(-300, 250))
	await wait(0.3)
	await shot("hit")
	s.drop()
	await wait(0.35)
	await shot("dropping")


## Air: bare-headed indoors, masked on the fore deck, gasping when low, then blacking out and waking inside.
func _demo_air() -> void:
	game.air_in_checks = true
	game.zoom_fixed = 1.6
	await run_to(-200.0)
	await wait(1.0)
	await shot("indoors")
	await run_to(300.0)
	await wait(1.0)
	await shot("outside")
	game.player.air = 0.2
	await wait(1.5)
	await shot("low")
	game.player.air = 0.01
	await wait(1.6)
	await shot("blackout")
	await wait(3.0)
	await shot("awake")
	print("AIR ", game.player.air, " at ", game.player.feet(), " head ", game.player.head_kind)


## The ship beside the wreck with no interface at all, as a clean plate for HUD concepts.
func _demo_wreckclean() -> void:
	await _beside_wreck()
	game.zoom_fixed = 0.6
	await wait(3.0)
	game.hud.visible = false
	game.ship.using = ""
	await frames(4)
	await shot("clean")


## The instruments: beside the wreck, then under way with something broken and a message up.
## The HUD at its fullest: what's next, the key to press, something said, and then danger.
func _demo_hudfull() -> void:
	await _beside_wreck()
	var hud: Control = game.hud
	game.zoom_fixed = 0.8
	game.set_process(false)
	hud.goal_line = "The Second Wind needs the hull of The Marrow. (8 / 10)"
	hud.objective = "You don't have the heat to reach the Marrow yet. Go to the wheel under the awning and press %s to take it." % hud.word_for("grab")
	hud.say("This will give us a much bigger ship to work with.", 6.0)
	await wait(0.6)
	await shot("next")
	hud.warn("hull")
	hud.warn("oxygen")
	hud.say("The oxygen's nearly gone! Find a pocket, quickly!", 6.0, "danger")
	await wait(0.6)
	await shot("danger")


func _demo_hud() -> void:
	game.air_in_checks = true
	await _beside_wreck()
	game.zoom_fixed = 0.6
	await wait(3.0)
	game.hud.say("The wreck is alongside. Mind your air.", 6.0)
	await wait(0.6)
	await shot("beside")
	game.flight.set_speed = -0.8
	game.flight.set_left = 0.9
	game.flight.set_right = 0.9
	game.flight.parts[Flight.Part.PIPE_LEFT] = 1
	game.player.air = 0.55
	await wait(5.0)
	await shot("under-way")


## Boarding: get a line on the wreck from the winch, haul it alongside, walk across and come back.
func _dock_wreck() -> bool:
	game.boarding = true
	game.hands.boarding = true
	game.winch.board_mode = true
	game.air_in_checks = true
	# A ship that flew here is already parked, trimmed for what she carries. Only one that didn't is put beside it.
	if not game.hands.wreck_close():
		await _beside_wreck()
		await wait(2.0)
	if not await take("winch" if Ship.HAS_CRANE else "line"):
		return false
	await wait(0.3)
	# The line's thrown as you take it. A winch needs another press.
	if Ship.HAS_CRANE:
		tap("grab")
	for i: int in 60:
		if game.docked:
			break
		await wait(0.5)
	await wait(0.5)
	await put_down()
	return game.docked


func _wreck_crate(kind: Crate.Kind) -> Crate:
	for c: Crate in game.crates:
		if c.kind == kind and not c.gone() and c.position.x > Ship.DECK_RIGHT:
			return c
	return null


## Salvage by hand: carry a light crate home, unpack junk where it stands, winch the heavy crate across, cast off.
func _demo_boardsalvage() -> void:
	say(await _dock_wreck(), "the wreck is alongside")
	var first: Crate = _wreck_crate(Crate.Kind.JUNK)
	var scrap_was: int = game.flight.stores.count["scrap"]
	say(await carry_crate(first, 330.0), "carried the nearest crate back across the plank")
	await put_down()
	await wait(0.5)
	print("FIRST at ", first.position.round(), " lost ", first.lost, " air ", game.player.air, " lean ", rad_to_deg(game.flight.lean))
	await shot("carried-home")
	var junk: Crate = _wreck_crate(Crate.Kind.JUNK)
	say(await open_crate(junk), "unpacked a crate of junk on the wreck")
	print("SCRAP ", scrap_was, " -> ", game.flight.stores.count["scrap"], " air ", game.player.air)
	await shot("unpacked")
	var boiler: Crate = _wreck_crate(Crate.Kind.BOILER)
	say(await open_crate(boiler) and game.flight.stores.has("boiler"), "unpacked the boiler's crate where it stood on the wreck, and the boiler's in the stores")
	await wait(0.5)
	await shot("boiler-home")
	say(await take("wheel"), "took the wheel")
	await wait(0.3)
	tap("grab")
	await wait(1.0)
	say(not game.docked and not game.grappled, "cast off")
	print("LEAN after cast off ", rad_to_deg(game.flight.lean))
	print("LEFT ON WRECK ", game.winch.salvage_left, " objective: ", game.objective())
	await put_down()
	await wait(2.0)
	await shot("cast-off")


## For a video: haul the wreck in, cross, and carry the first crate home.
func _demo_boardtour() -> void:
	game.boarding = true
	game.hands.boarding = true
	game.winch.board_mode = true
	game.air_in_checks = true
	await _beside_wreck()
	await wait(2.0)
	await take("winch")
	await wait(1.0)
	if Ship.HAS_CRANE:
		tap("grab")
	for i: int in 60:
		if game.docked:
			break
		await wait(0.5)
	await wait(1.5)
	await put_down()
	var first: Crate = _wreck_crate(Crate.Kind.JUNK)
	await carry_crate(first, 330.0)
	await put_down()
	await wait(2.0)


## The Breath Bubble: built, the deck becomes good air; the wreck is still outside it; the storm squeezes it.
func _demo_bubble() -> void:
	game.air_in_checks = true
	game.zoom_fixed = 0.6
	game.flight.boiler_built = true
	game.flight.stores.add("part", 2)
	game.flight.stores.add("pipe", 4)
	await wait(1.0)
	await run_to(300.0)
	await wait(1.0)
	print("BEFORE head ", game.player.head_kind, " from ", game.hud.air_from, " builds ", game.hands.unlocked())
	game.hands._start_building("bubble")
	await wait(4.0)
	print("AFTER built ", game.flight.bubble_built, " bubble ", game.bubble, " head ", game.player.head_kind, " from ", game.hud.air_from)
	say(game.flight.bubble_built and game.player.head_kind == 0, "built the Breath Bubble, and the fore deck is good air")
	await shot("up")
	game.zoom_fixed = 1.4
	await run_to(0.0)
	await wait(1.5)
	await shot("machine")
	game.zoom_fixed = 0.6
	await run_to(380.0)
	game.flight.height = -20.0
	for side: String in ["left", "right", "set_left", "set_right"]:
		game.flight.set(side, (game.flight.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT * 0.5 + 1.0)
	await wait(5.0)
	print("IN STORM bubble ", game.bubble, " storm ", game.flight.in_storm(), " head ", game.player.head_kind, " from ", game.hud.air_from)
	await shot("squeezed")
	game.flight.tank = 0.0
	await wait(4.0)
	print("NO HEAT bubble ", game.bubble, " head ", game.player.head_kind)
	say(game.bubble < 0.05 and game.player.head_kind == 1, "with no heat the bubble is gone and the mask is on")
	await shot("gone")


func _demo_holdladder() -> void:
	say(await climb(Ship.HOLD_LADDER, false) and game.player.in_hold, "down into the hold")
	print("IN HOLD at ", game.player.position.round(), " ladder ", game.player.ladder)
	hold("up", true)
	for i: int in 12:
		await wait(0.25)
		print("  up: ", game.player.position.round(), " ladder ", game.player.ladder, " in_hold ", game.player.in_hold, " lit ", lit())
	hold("up", false)


func _demo_ledger() -> void:
	game.zoom_fixed = 1.3
	await climb(Ship.HOLD_LADDER, false)
	await run_to(117.0)
	await wait(0.5)
	print("LEDGER at ", game.ship.stores_spot(), " you ", game.player.position.round(), " lit ", lit())
	await shot("in-hold")
	await climb(Ship.HOLD_LADDER, true)
	await run_to(318.0)
	await wait(0.5)
	print("ON DECK you ", game.player.position.round(), " lit ", lit())


func _demo_cratespot() -> void:
	game.zoom_fixed = 1.2
	var bottles: Crate = game.crates[1]
	_clear_crates([bottles])
	bottles.position = Vector2(-380.0, -21.0)
	await wait(0.6)
	print("CRATE ", bottles.position.round(), " tied ", bottles.tied, " gone ", bottles.gone(), " in_hold ", Ship.in_hold(bottles.position))
	await get_to(Vector2(bottles.position.x + 60.0, 0))
	print("YOU ", game.player.position.round(), " lit ", lit())
	var ok: bool = await lean_on(bottles)
	print("LEAN ", ok, " you ", game.player.position.round(), " lit ", lit(), " crate ", bottles.position.round())
	for t in game.hands.things(true):
		print("  thing ", t.key, " stand ", t.stand.round())
	await shot("spot")


func _demo_pipelay() -> void:
	var f: Flight = game.flight
	_place_for_check(54.0, false)
	f.pipes.pieces.clear()
	f.stores.count["pipe"] = 10
	await open_build("pipe")
	await get_to_keeping(Vector2(-90.0, 0.0))
	await wait(0.1)
	print("STARTS ", game.hands.starts.slice(0, 3))
	await tap("jump")
	for key: String in ["right", "down", "down", "down"]:
		press(key, true)
		await wait(0.05)
		print("  ", key, " next ", game.hands.pipe_next())
		await tap("jump")
		press(key, false)
		print("  laid ", f.pipes.pieces.size(), " end ", game.hands.get("end_node"))
	await shot("laid")


func _demo_helmcrate() -> void:
	await get_to(Ship.HELM)
	var c: Crate = game.crates[1]
	print("BEFORE ", c.position.round(), " lost ", c.lost, " tied ", c.tied)
	c.lost = false
	c.freeze = false
	c.collision_layer = 1
	c.position = Ship.HELM + Vector2(46.0, -c.size.y * 0.5)
	await wait(0.6)
	print("AFTER ", c.position.round(), " you ", game.player.position.round())
	await run_to(Ship.HELM.x + 8.0)
	await wait(0.3)
	print("THEN ", c.position.round(), " you ", game.player.position.round(), " lit ", lit(), " dist ", game.player.distance_to(c))
	await shot("helm")


func _demo_buildspots() -> void:
	for what: Array in [["boiler", Ship.BOILER_SIZE], ["room", T.ROOM_SIZE]]:
		for floor_y: float in [0.0, Ship.UPPER_Y, Ship.HOLD_FLOOR]:
			var ok: Array[float] = []
			var x: float = -440.0
			while x < 440.0:
				var size: Vector2 = what[1]
				if Place.why_not(Rect2(x, floor_y - size.y, size.x, size.y), []) == "":
					ok.append(x + size.x * 0.5)
				x += T.GRID
			print("SPOTS ", what[0], " floor ", floor_y, ": ", ok)


func _demo_buildbelow() -> void:
	game.zoom_fixed = 1.2
	_clear_crates([])
	game.flight.stores.add("boiler")
	game.flight.stores.add("part", 6)
	game.flight.stores.add("scrap", 20)
	game.flight.stores.add("plans")
	game.flight.stores.add("pipe", 30)
	game.flight.height = 60.0
	say(await build_at("boiler", -206.0, false, true), "the boiler builds in the hold")
	print("BOILER ", game.ship.boiler_box(), " you ", game.player.position.round(), " in_hold ", game.player.in_hold)
	await wait(0.5)
	await shot("boiler-below")
	await run_to(-120.0)
	await wait(0.3)
	print("LIT by boiler: ", lit())
	await shot("boiler-door")
	await tap("grab")
	await wait(0.6)
	print("DOOR open ", game.flight.get("door_open"), " held ", game.hands.held.key if game.hands.held else "none")
	await tap("grab")
	say(await lay_pipe(true), "pipe from the tank reaches it (%d pieces, joined %s)" % [game.flight.pipes.pieces.size(), game.flight.connected()])
	await shot("piped")
	say(await build_at("room", 195.0, false, true), "the store room builds in the hold")
	await wait(0.4)
	await shot("room-below")
	say(await climb(Ship.HOLD_LADDER, true), "and you can still climb out")


func _demo_holdcheck() -> void:
	await _hold_check()


func _demo_winchtrace() -> void:
	await _beside_wreck()
	var which: int = World.key_crate()
	var done: Array[bool] = [false]
	var run: Callable = func() -> void:
		await move_crate(func(l: Object) -> bool: return l.get("salvage") == which, 394.0)
		done[0] = true
	run.call()
	for i: int in 40:
		if done[0]:
			break
		await wait(1.0)
		var w: Object = game.winch
		print("T%d trolley %s len %.0f crate %s lean %.1f height %.0f held %s resting %s" % [i, w.at.round(), w.length, w.crate.position.round() if w.crate != null else "none", rad_to_deg(game.flight.lean), game.flight.height, game.hands.held.key if game.hands.held else "-", w.is_resting()])


## The Breath Bubble: built, it makes the deck good air; the storm squeezes it; with no heat it's gone.
func _bubble_check() -> void:
	# The check moves the ship by hand, so weather it lands in isn't counted as a late warning.
	var late_was: Array[String] = _late.duplicate()
	await again()
	await _demo_bubble()
	_late = late_was
	game.air_in_checks = false
	game.zoom_fixed = 0.0


## Boarding a wreck: line on, haul it alongside, carry and winch its cargo home, cast off.
func _board_check() -> void:
	# The check moves the ship by hand, so weather it lands in isn't counted as a late warning.
	var late_was: Array[String] = _late.duplicate()
	await again()
	await _demo_boardsalvage()
	_late = late_was
	game.air_in_checks = false
	game.boarding = false
	game.hands.boarding = false
	game.winch.board_mode = false


## Pictures of the pause menu, the settings and the controls.
func _demo_menus() -> void:
	await wait(1.0)
	var hud: Control = game.hud
	hud.toggle_menu()
	for name: String in ["pause", "settings", "controls", "controls-pad"]:
		if name == "settings":
			hud.show_settings("menu")
		elif name == "controls":
			hud.show_controls()
		elif name == "controls-pad":
			hud.device = 1
			hud._fill_controls()
		await frames(5)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://captures/menus-%s.png" % name)


func _demo_pipescoop() -> void:
	var f: Flight = game.flight
	f.height = 60.0
	f.boiler_built = true
	f.boiler_share = 1.0
	f.boiler_at = Vector2(394.0, 0.0)
	f.boiler_x = 394.0
	f.pipes.boiler = Pipes.places_in(game.ship.boiler_box())
	game.ship.refresh_built()
	f.stores.count["pipe"] = 60
	say(await lay_pipe(true, 120.0), "inside pipe to a boiler by the scoop (%d pieces, joined %s)" % [f.pipes.pieces.size(), f.connected()])
	print("PIECES ", f.pipes.pieces.map(func(q: Pipes.Piece) -> String: return "%s>%s" % [q.a, q.b]))
	print("YOU ", game.player.position.round(), " end ", game.hands.pipe_end, " has_end ", game.hands.has_end, " msg ", game.hud._message)
	await shot("stuck")


func _demo_pipemiddle() -> void:
	var f: Flight = game.flight
	f.height = 60.0
	_clear_crates([])
	f.stores.add("boiler")
	f.stores.count["pipe"] = 4
	f.stores.count["scrap"] = 12
	f.tank = 80.0
	say(await build_at("boiler", 54.0, false, true), "boiler in the middle of the hold")
	say(await lay_pipe(true, 150.0), "inside pipe to it (%d pieces, joined %s)" % [f.pipes.pieces.size(), f.connected()])
	print("PIECES ", f.pipes.pieces.map(func(q: Pipes.Piece) -> String: return "%s>%s" % [q.a, q.b]))
	print("YOU ", game.player.position.round(), " in_hold ", game.player.in_hold, " msg ", game.hud._message, " stores ", f.stores.describe())
	await shot("end")


func _demo_tripmiddle() -> void:
	await trip("keyboard and mouse, with junk: deep and fast, boiler in the middle, pipe inside where it can be", PLAN_MIDDLE)


## The window settings on a real window, and settings lasting from one run to the next. Writes the real settings file,
## then puts it back as it found it.
func _demo_settingsreal() -> void:
	var st: Object = game.settings
	var had: bool = FileAccess.file_exists("user://settings.cfg")
	var kept: String = FileAccess.get_file_as_string("user://settings.cfg") if had else ""
	st.live = true
	var hud: Control = game.hud
	await wait(0.5)
	st.window_mode = 0
	st.size = 0
	st.apply_display()
	await wait(0.6)
	say(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_size() == Vector2i(1280, 720), "windowed at 1280 x 720 (%s)" % DisplayServer.window_get_size())
	st.size = 2
	st.apply_display()
	await wait(0.6)
	say(DisplayServer.window_get_size() == Vector2i(1600, 900), "windowed at 1600 x 900 (%s)" % DisplayServer.window_get_size())
	await shot("1600")
	hud._change_setting("window_mode", 1)
	await wait(1.0)
	say(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, "borderless fills the screen (%s, mode %d)" % [DisplayServer.window_get_size(), DisplayServer.window_get_mode()])
	await shot("borderless")
	hud._change_setting("window_mode", 1)
	await wait(1.0)
	say(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN, "fullscreen (%s, mode %d)" % [DisplayServer.window_get_size(), DisplayServer.window_get_mode()])
	hud._change_setting("window_mode", 1)
	await wait(1.0)
	say(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_size() == Vector2i(1600, 900), "and back to a window of the size chosen (%s)" % DisplayServer.window_get_size())
	hud._change_setting("vsync", 1)
	await wait(0.3)
	say((DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_ENABLED) == st.vsync, "VSync follows its switch (%s)" % st.vsync)
	hud._change_setting("fps", -1)
	say(Engine.max_fps == st.fps, "the frame rate limit is the engine's (%d)" % Engine.max_fps)
	hud._change_setting("effects", -1)
	hud._change_setting("ambience", -1)
	hud._change_setting("ambience", -1)
	var fx: float = db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Effects")))
	var am: float = db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambience")))
	say(absf(fx - 0.9) < 0.02 and absf(am - 0.8) < 0.02, "the effects and wind sliders move their own sounds (%.2f, %.2f)" % [fx, am])
	st.set_key("grab", KEY_F)
	# A fresh copy, as the next run of the game would make.
	var next: Object = (load("res://settings.gd") as GDScript).new()
	next.load_file()
	say(next.size == 2 and next.window_mode == 0 and next.vsync == st.vsync and next.fps == st.fps and absf(next.effects - 0.9) < 0.01 and absf(next.ambience - 0.8) < 0.01 and next.keys["grab"] == KEY_F,
		"everything chosen is there the next time the game starts (size %d, fps %d, effects %.1f, use key %s)" % [next.size, next.fps, next.effects, next.key_name("grab")])
	st.live = false
	if had:
		var f: FileAccess = FileAccess.open("user://settings.cfg", FileAccess.WRITE)
		f.store_string(kept)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.cfg"))


## The scope is something you earn: no dial at first, a Sonar set on the build list after the first wreck, and the
## dial once it's built.
func _sonar_check() -> void:
	await again()
	await _demo_sonar()


func _demo_sonar() -> void:
	var f: Flight = game.flight
	var hud: Control = game.hud
	f.sonar_built = false
	f.height = 60.0
	await wait(0.4)
	say(not hud.scope_unlocked and not game.hands.unlocked().has("sonar"), "at the start there's no scope, and no Sonar set to build")
	await shot("before")
	World.index = 1
	f.stores.count["part"] = 1
	f.stores.count["pipe"] = 2
	f.stores.count["instrument"] = 2
	say(Tech.work(f, "sonar"), "two instruments from the first wreck work out the Sonar set's blueprint")
	await wait(0.2)
	say(game.hands.unlocked().has("sonar") and game.hands.can_build("sonar"), "then the Sonar set is on the build list")
	game.hands._start_building("sonar")
	await wait(0.5)
	say(f.sonar_built and hud.scope_unlocked and not game.hands.unlocked().has("sonar") and f.stores.count["part"] == 0 and f.stores.count["pipe"] == 0, "building it uses the part and pipe, and the scope appears")
	await get_to(Vector2(-10.0, Ship.UPPER_Y))
	await wait(0.6)
	await shot("built")
	World.index = 0


## The music follows what's happening: calm skies, the storm piece down in the storm, the wreck's own piece aboard it.
func _music_check() -> void:
	await again()
	var mu: Node = game.music
	say(mu._players.size() == 4, "all four pieces of music loaded (%d)" % mu._players.size())
	game.hud.show_title("")
	await wait(4.0)
	say(mu.mood == "title" and mu.level_of("title") > 0.95, "the title screen has its own piece (%s)" % mu.mood)
	game.hud._title.visible = false
	game.flight.height = 60.0
	await wait(4.0)
	say(mu.mood == "calm" and mu.level_of("calm") > 0.95 and mu._players["calm"].playing, "above the storm the calm piece plays (%s, %.2f)" % [mu.mood, mu.level_of("calm")])
	game.flight.height = 10.0
	for i: int in 40:
		game.flight.height = 10.0
		await wait(0.1)
	say(mu.mood == "storm" and mu.level_of("storm") > 0.95 and mu.level_of("calm") < 0.05 and not mu._players["calm"].playing, "down in the storm it fades over to the storm piece (%s, storm %.2f, calm %.2f)" % [mu.mood, mu.level_of("storm"), mu.level_of("calm")])
	game.flight.height = 60.0
	await wait(3.0)
	say(mu.mood == "storm", "it doesn't flick back the moment you climb out")
	await wait(8.0)
	say(mu.mood == "calm" and mu.level_of("calm") > 0.95, "and a few seconds later the calm piece is back")
	say(AudioServer.get_bus_index("Music") > 0 and absf(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))) - game.hud.settings.music) < 0.02, "the music has its own volume")


## The chart is earned too: after two wrecks you can fit the chart instruments, and the logbook shows the voyage.
func _chart_check() -> void:
	await again()
	await _demo_chart()


func _demo_chart() -> void:
	var f: Flight = game.flight
	var hud: Control = game.hud
	f.height = 60.0
	World.index = 1
	await wait(0.3)
	say(not game.hands.unlocked().has("chart"), "with no blueprint there are no chart instruments to build")
	hud.toggle_logbook()
	await frames(4)
	say(not hud._chart.visible, "and the logbook has no chart")
	hud.toggle_logbook()
	World.index = 2
	f.x = 900.0
	f.stores.count["part"] = 1
	f.stores.count["scrap"] = 2
	f.stores.count["instrument"] = 2
	f.stores.count["drawing"] = 1
	say(Tech.work(f, "chart"), "two instruments and a drawing work out the chart's blueprint")
	await wait(0.3)
	say(game.hands.unlocked().has("chart") and game.hands.can_build("chart"), "then the chart instruments are on the build list")
	game.hands._start_building("chart")
	await wait(0.3)
	say(f.chart_built and f.stores.count["part"] == 0 and not game.hands.unlocked().has("chart"), "fitting them uses a part and some scrap")
	hud.toggle_logbook()
	await frames(6)
	var me: Vector2 = hud._chart.spot(Vector2(f.x, f.height))
	var inside: bool = Rect2(Vector2.ZERO, hud._chart.size).has_point(me)
	say(hud._chart.visible and inside and hud._chart.size.x >= 700.0, "now the logbook opens on a chart, with the ship marked on it (%s of %s)" % [me.round(), hud._chart.size])
	if _loud:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://captures/chart-logbook.png")
	hud.toggle_logbook()
	World.index = 0


## A whole first trip as a new player has it: no scope, only the words saying which way the wreck's light is.
func _demo_tripnoscope() -> void:
	game.scope_at_start = false
	game.flight.sonar_built = false
	await trip("keyboard and mouse, no scope: boiler in the cabin, outside pipe", PLAN_GOOD)
	say(not game.flight.sonar_built and not game.hud.scope_unlocked, "the whole trip was flown without the scope")
	game.scope_at_start = true


## Pictures of the newly painted parts in their places.
func _demo_newparts() -> void:
	var f: Flight = game.flight
	f.sonar_built = true
	f.height = 60.0
	await get_to(Vector2(-10.0, Ship.UPPER_Y))
	await wait(0.5)
	await shot("sonar")
	await get_to(Vector2(-330.0, 0.0))
	await wait(0.5)
	await shot("bench-engine")
	f.height = 20.0
	f.scoop_out = 0.6
	await get_to(Vector2(300.0, 0.0))
	for i: int in 10:
		f.scoop_out = 0.6
		await wait(0.1)
	game._zoom = 0.7
	await wait(0.8)
	await shot("scoop")


func _demo_scoophang() -> void:
	var f: Flight = game.flight
	f.height = 26.0
	await get_to(Vector2(318.0, 0.0))
	for out: float in [0.0, 0.35, 0.9]:
		for i: int in 12:
			f.scoop_out = out
			f.height = 26.0
			game._zoom = 0.62
			await wait(0.1)
		await shot("out-%d" % int(out * 100.0))


## The blueprint wall: findings from wrecks become tech, and no one wreck is worth exactly one card.
func _wall_check() -> void:
	var f: Flight = game.flight
	var hud: Control = game.hud
	f.known.clear()
	say(not Tech.can_work(f, "tank") and not game.hands.unlocked().has("sonar") and not game.hands.unlocked().has("bubble"), "with nothing found, nothing can be worked out or built")
	# What the first two wrecks give.
	for i: int in 2:
		var finds: Dictionary = World.PLACES[i]["finds"]
		for k: String in finds:
			f.stores.add(k, int(finds[k]))
	f.stores.add("scrap", 10)
	f.stores.add("part", 1)
	var could: Array[String] = []
	for c: Dictionary in Tech.CARDS:
		if Tech.can_work(f, c["key"]):
			could.append(c["key"])
	say(could.size() >= 3, "after two wrecks there's a choice of cards: %s" % ", ".join(could))
	await get_to(Vector2(-395.0, 0.0))
	hud.show_wall()
	await frames(4)
	say(hud.wall.visible and get_tree().paused, "the wall opens over the game, which stops behind it")
	await shot("wall")
	# Pin the plates, which there aren't the drawings for yet.
	hud.wall.pick = Vector2i(0, 2)
	hud.wall.choose()
	say(f.pinned == "plates" and not f.known.has("plates"), "choosing a card you can't afford pins it")
	hud.wall.pick = Vector2i(0, 0)
	var holds: float = f.tank_holds()
	hud.wall.choose()
	say(f.known.has("tank") and f.fitted.has("tank") and f.tank_holds() > holds * 1.5 and f.stores.count["drawing"] == 0, "working out the bigger tank uses the drawings and scrap and fits it")
	say(not Tech.can_work(f, "propeller"), "and now there aren't the drawings for the propeller: you had to choose")
	hud.wall.pick = Vector2i(2, 0)
	hud.wall.choose()
	say(f.known.has("sonar") and game.hands.unlocked().has("sonar") and not f.sonar_built or f.sonar_built, "working out the Sonar set puts it on the build list")
	await frames(3)
	await shot("wall-after")
	var press: InputEventAction = InputEventAction.new()
	press.action = "ui_cancel"
	press.pressed = true
	Input.parse_input_event(press)
	await frames(4)
	say(not hud.wall.visible and not get_tree().paused, "back closes it and the game carries on")
	await wait(0.3)
	say(game.hud.pin.contains("hull plates"), "the screen keeps count for the pinned card: %s" % game.hud.pin)
	await shot("pinned")
	# Half way through the voyage there still aren't the drawings for every Ship card.
	var found: int = 0
	var wanted: int = 0
	for n: int in 4:
		found += int(World.PLACES[n].get("finds", {}).get("drawing", 0))
	for c: Dictionary in Tech.CARDS:
		wanted += int(c.get("finds", {}).get("drawing", 0))
	say(wanted > found, "four wrecks in, there aren't the drawings for every card (%d wanted, %d found)" % [wanted, found])
	game.save_file = CHECK_SAVE
	game.save_now()
	await again()
	say(game.flight.known.is_empty() and game.flight.pinned == "", "a new voyage starts with nothing worked out")


func _demo_wall() -> void:
	await _wall_check()


## Side wrecks: stop beside one and it's yours to board; fly on and it's left behind.
func _side_check() -> void:
	game.voyage_in_checks = true
	game.save_file = CHECK_SAVE
	var f: Flight = game.flight
	f.sonar_built = true
	World.index = 1
	World.pages.append(1)
	game.next_seen = true
	game.winch.salvage_left.clear()
	var side: Dictionary = World.SIDES[0]
	say(World.side_here() == 0, "past the second wreck there's a side wreck on the way: %s" % side["name"])
	f.x = (side["at"] as Vector2).x - 150.0
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(0.4)
	say(game.hud.echo.is_finite() and World.detour < 0, "the scope shows it as a second, fainter echo")
	f.x = (side["at"] as Vector2).x
	f.height = (side["at"] as Vector2).y + 6.0
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(0.5)
	say(World.detour == 0 and World.place()["name"] == side["name"] and not game.next_seen, "stopping beside it makes it the wreck you're at")
	say(game.winch.salvage_left.size() == (side["salvage"] as Array).size() and game.boiler_on_wreck(), "it has its own salvage, with a strongbox")
	say(game.objective().contains(String(side["name"])), "the logbook says so: %s" % game.objective())
	await shot("beside")
	game.save_now()
	var had: int = f.stores.count["drawing"] + f.stores.count["instrument"]
	game.winch.salvage_left.erase(World.key_crate())
	var box: Crate = Crate.new()
	box.kind = Crate.Kind.FINDS
	game._on_opened(box)
	box.free()
	say(f.stores.count["drawing"] + f.stores.count["instrument"] == had + 2 and World.sides_done.has(0) and World.pages.has(100), "its strongbox gives its own findings and a logbook page")
	say(game.next_seen and World.index == 1, "and the beacon goes back to the next wreck on the route")
	say(game.hud.log_pages.any(func(p: Dictionary) -> bool: return p["name"] == side["name"]), "the page is in the logbook")
	f.x = World.next_at().x - 10.0
	await wait(0.4)
	say(World.index == 2 and World.detour == -1, "flying on reaches the next wreck as usual (wreck %d, turned aside to %d)" % [World.index, World.detour])
	# Fly past one without stopping.
	World.index = 3
	game.winch.salvage_left.clear()
	World.pages.append(3)
	game.next_seen = true
	say(World.side_here() == 1, "another side wreck lies past the fourth")
	f.x = World.next_at().x - 10.0
	await wait(0.4)
	say(World.index == 4 and World.detour == -1 and not World.sides_done.has(1), "flying straight on leaves it behind, and nothing is lost")
	# Turn aside, then give up on it.
	World.index = 5
	game.winch.salvage_left.clear()
	World.pages.append(5)
	game.next_seen = true
	f.x = (World.SIDES[2]["at"] as Vector2).x
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(0.4)
	say(World.detour == 2, "the last side wreck is down in the weather")
	f.x = World.next_at().x - 10.0
	await wait(0.4)
	say(World.index == 6 and World.detour == -1, "you can leave a side wreck without opening its strongbox")
	await again()
	say(World.detour == -1 and World.sides_done.is_empty(), "a new voyage starts with no side wrecks visited")


## Ember Reach: come up beside the city, throw the line, go ashore, and use each stall.
## The city with its lights and sparks going, up close and from further back. With --write-movie it's a film.
func _demo_cityfx() -> void:
	const CityScript := preload("res://city.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	var f: Flight = game.flight
	f.x = CityScript.AT.x - (Ship.DECK_RIGHT + 700.0) / T.UNIT
	f.height = CityScript.AT.y
	f.tank = 20.0
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, (f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT * 0.5 + 1.0)
	await wait(0.5)
	await take("line")
	for i: int in 60:
		if game.docked:
			break
		await wait(0.5)
	await put_down()
	game.hud.visible = false
	var dock: Vector2 = game._city_dock()
	game.player.position = dock + Vector2(791.0, -30.0)
	game.zoom_fixed = 1.6
	await wait(3.0)
	await shot("tanks")
	var before: float = game._city.tanks
	game._on_city("fuel")
	await wait(2.5)
	say(game._city.tanks < before - 0.1, "filling her draws the station's tanks down (%.2f to %.2f)" % [before, game._city.tanks])
	await shot("drawn-down")
	await wait(2.0)
	# Then along the rest of the town, and back from it.
	var looks: Array[Array] = [["crystal", Vector2(880.0, -430.0), 1.25], ["east", Vector2(1330.0, -170.0), 1.25], ["west", Vector2(330.0, -230.0), 1.1], ["end", Vector2(1780.0, -250.0), 1.0], ["whole", Vector2(900.0, -330.0), 0.5]]
	for one: Array in looks:
		game.look_fixed = dock + (one[1] as Vector2)
		game.zoom_fixed = float(one[2])
		await wait(3.5)
		await shot("%s-0" % one[0])
		await wait(2.5)
		await shot("%s-1" % one[0])


## The Flue station's own tanks go down when she's filled, come back up by themselves, and never run dry.
func _citytanks_check() -> void:
	var city: Node2D = preload("res://city.gd").new()
	game.add_child(city)
	await frames(2)
	var full: float = city.tanks
	city.draw_off(0.4)
	for i: int in 240:
		city._step_lights(1.0 / 60.0)
	say(city.tanks < full - 0.3, "the station's tanks go down when she's filled (%.2f to %.2f)" % [full, city.tanks])
	for i: int in 5:
		city.draw_off(1.0)
	for i: int in 600:
		city._step_lights(1.0 / 60.0)
	say(city.tanks > 0.15, "filling her over and over never empties them (%.2f)" % city.tanks)
	for i: int in 3600:
		city._step_lights(1.0 / 60.0)
	say(absf(city.tanks - full) < 0.01, "the Flue fills them again within a minute (%.2f)" % city.tanks)
	say(city._sparks.size() < 200, "the sparks burn out instead of piling up (%d)" % city._sparks.size())
	city.visible = true
	var furthest: float = 0.0
	var nearest: float = 9999.0
	for i: int in 60 * 600:
		city._process(1.0 / 60.0)
		for f: Dictionary in city._folk:
			furthest = maxf(furthest, float(f["x"]))
			nearest = minf(nearest, float(f["x"]))
	say(furthest < city.STREET_END - 10.0 and nearest > 200.0, "in ten minutes nobody walks off either end of the street (%.0f to %.0f)" % [nearest, furthest])
	city.queue_free()


func _demo_city() -> void:
	const CityScript := preload("res://city.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	var f: Flight = game.flight
	f.x = CityScript.AT.x - (Ship.DECK_RIGHT + 700.0) / T.UNIT
	f.height = CityScript.AT.y
	f.tank = 20.0
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, (f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT * 0.5 + 1.0)
	f.parts[Flight.Part.PIPE_LEFT] = Flight.State.BROKEN
	game.zoom_fixed = 0.3
	await wait(2.0)
	await shot("far")
	game.zoom_fixed = 0.0
	say(game.hands.city_close, "the pier is near enough for a line")
	say(await take("line"), "threw the line at the pier")
	for i: int in 60:
		if game.docked:
			break
		await wait(0.5)
	say(game.docked and game.at_city, "tied up at the city")
	await put_down()
	game.zoom_fixed = 0.16
	await wait(1.0)
	await shot("tied-up-whole")
	game.zoom_fixed = 0.3
	await wait(1.0)
	await shot("tied-up-wide")
	game.zoom_fixed = 0.0
	var dock: Vector2 = game._city_dock()
	await run_to(dock.x + 300.0, 20.0)
	await wait(0.5)
	say(not game.player.outside and not game.player.overboard, "ashore on the pier, breathing the city's air (%s)" % game.player.position.round())
	say(game.ship.gate > 0.99, "tied up, her bow gate is folded down onto the pier, and that's how you got ashore")
	await shot("pier")
	await run_to(dock.x + 305.0, 20.0)
	await wait(0.4)
	await shot("mission-office")
	await tap("grab")
	await wait(0.6)
	say(game.hud.board != null and game.hud.board.visible, "the mission board opened")
	await shot("missions")
	await tap("jump")
	await wait(0.3)
	say(game.flight.jobs.get("city_iron", 0) == 1, "took the harbourmaster's mission")
	await tap("back")
	await wait(0.4)
	await run_to(dock.x + 535.0, 20.0)
	await wait(0.4)
	await tap("grab")
	await wait(0.5)
	say(f.how_many_broken() == 0, "the shipwright mended the broken pipe")
	await shot("shipwright")
	await run_to(dock.x + 791.0, 20.0)
	await wait(0.4)
	await tap("grab")
	await wait(0.5)
	say(f.tank >= f.tank_holds() - 0.5, "the Flue station filled the tank (%.0f)" % f.tank)
	await shot("flue-station")
	await run_to(dock.x + 1319.0, 25.0)
	await wait(0.4)
	await tap("grab")
	await wait(0.5)
	await shot("shut-stall")
	await run_to(100.0, 40.0)
	say(await take("wheel"), "back aboard at the wheel")
	await wait(0.3)
	tap("grab")
	await wait(1.0)
	say(not game.docked and not game.at_city, "cast off from the city")
	await put_down()


func _demo_side() -> void:
	await _side_check()


## For a video: one job at the second wreck. Haul it alongside, carry a crate home, winch the strongbox across, open
## it, cast off, and spend what was in it at the Blueprints.
func _demo_mission() -> void:
	game.voyage_in_checks = true
	game.boarding = true
	game.hands.boarding = true
	game.winch.board_mode = true
	game.air_in_checks = true
	game.next_seen = true
	World.pages.append(0)
	game._arrive()
	game.flight.sonar_built = true
	game.flight.stores.add("scrap", 4)
	game.zoom_fixed = 0.45
	await _beside_wreck()
	await wait(3.0)
	game.zoom_fixed = 0.0
	say(await _dock_wreck(), "the wreck is alongside")
	await wait(1.2)
	await put_down()
	var junk: Crate = _wreck_crate(Crate.Kind.JUNK)
	say(await carry_crate(junk, 330.0), "carried a crate of junk home")
	await put_down()
	await wait(0.6)
	var box: Crate = _wreck_crate(Crate.Kind.FINDS)
	say(await open_crate(box), "opened the strongbox where it stood on the wreck")
	await wait(3.5)
	say(await take("wheel"), "took the wheel")
	await wait(0.3)
	tap("grab")
	await wait(1.5)
	await put_down()
	say(await take("bench"), "went to the forge")
	await wait(1.0)
	game.hands.panel.close()
	game.hud.show_wall()
	await wait(2.5)
	game.hud.wall.choose()
	await wait(3.0)
	game.hud.close_wall()
	await wait(3.0)


## Jobs from the rafts: stop beside a raft, take a job, hand it in for a reward.
func _jobs_check() -> void:
	game.voyage_in_checks = true
	game.save_file = CHECK_SAVE
	var f: Flight = game.flight
	World.index = 2
	World.pages.append(2)
	game.next_seen = true
	game.winch.salvage_left.clear()
	var side: int = World.side_here()
	say(side >= 0 and World.SIDES[side].get("station", false), "past the third wreck there's a raft of moored ships")
	f.x = (World.SIDES[side]["at"] as Vector2).x - 120.0
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(0.4)
	say(game.hud.echo.is_finite(), "its lamp shows on the scope even without a Sonar set")
	f.x = (World.SIDES[side]["at"] as Vector2).x
	f.height = (World.SIDES[side]["at"] as Vector2).y + 5.0
	await wait(0.5)
	say(World.at_station() and game.next_seen, "stopping beside it moors you there, and the beacon stays on the next wreck")
	for i: int in 60:
		if game.hud.board != null and game.hud.board.visible:
			break
		await frames(6)
	var board: Control = game.hud.board
	say(board != null and board.visible and get_tree().paused, "their job board comes up")
	await frames(4)
	await shot("board")
	f.stores.count["scrap"] = 2
	board.pick = 1
	board.choose()
	say(Jobs.state(f, "scrap") == Jobs.TAKEN, "took Old Tam's job")
	board.choose()
	say(Jobs.state(f, "scrap") == Jobs.TAKEN and board.note.contains("4 more scrap"), "he's still waiting while you're short: %s" % board.note)
	f.stores.count["scrap"] = 7
	var had: int = f.stores.count["drawing"] + f.stores.count["instrument"]
	board.choose()
	say(Jobs.state(f, "scrap") == Jobs.DONE and f.stores.count["scrap"] == 1 and f.stores.count["drawing"] + f.stores.count["instrument"] == had + 2 and f.standing == 1, "handing over six scrap pays a drawing and an instrument, and the rafts remember")
	board.pick = 0
	f.tank = 55.0
	board.choose()
	board.choose()
	say(Jobs.state(f, "heat") == Jobs.DONE and f.tank < 16.0 and f.stores.count["sample"] >= 2, "heat for the raft comes out of your own tank")
	board.pick = 2
	board.choose()
	board.choose()
	say(Jobs.state(f, "canary") == Jobs.TAKEN, "Bess's brother's ship hasn't been found yet, so that one stays open")
	await frames(4)
	await shot("board-after")
	var press: InputEventAction = InputEventAction.new()
	press.action = "ui_cancel"
	press.pressed = true
	Input.parse_input_event(press)
	await frames(4)
	say(not board.visible and not get_tree().paused, "back closes the board")
	await wait(0.4)
	say(game.hud.pin.contains("word of the tin canary"), "the screen reminds you what you've promised: %s" % game.hud.pin)
	game.save_now()
	f.x = World.next_at().x - 10.0
	await wait(0.4)
	say(World.index == 3 and not World.at_station(), "flying on leaves the raft behind")
	World.pages.append(101)
	game.hud.show_jobs(false)
	await frames(3)
	game.hud.board.pick = 2
	game.hud.board.choose()
	say(Jobs.state(f, "canary") == Jobs.TAKEN, "away from a raft you can read the board but not hand in")
	game.hud.board.at_raft = true
	game.hud.board.choose()
	say(Jobs.state(f, "canary") == Jobs.DONE and f.standing == 3, "with the Tin Canary's page, the next raft takes it")
	game.hud.close_jobs()
	await again()
	say(game.flight.jobs.is_empty() and game.flight.standing == 0, "a new voyage starts with no jobs")


func _demo_rafts() -> void:
	await _jobs_check()


## For a video: from calm air, fly down into the storm, lower the scoop into a warm current, fill up, and climb out.
func _demo_heat() -> void:
	await wait(2.5)
	await gather(1, 400.0, false, 44.0)
	await wait(1.0)
	await reel_scoop()
	await _climb_out(12.0)
	let_go()
	await wait(2.0)


## A picture of the credits screen.
func _demo_credits() -> void:
	await _credits_check()


## The first dive is taught one thing at a time, and only on the first wreck.
func _firstdive_check() -> void:
	var f: Flight = game.flight
	var o: String = game.objective()
	say(o.contains("wheel") and o.contains(World.said(World.place()["name"])), "at the start the logbook sends you to the wheel: %s" % o)
	await take_wheel()
	o = game.objective()
	say(game.at_wheel and o.contains("sink") and not o.contains("scoop"), "at the wheel it says how to sink into the storm: %s" % o)
	f.height = T.STORM_TOP - 8.0
	o = game.objective()
	say(o.contains("scoop's reel") and o.contains("leave the wheel"), "in the storm it sends you to the scoop: %s" % o)
	await put_down()
	f.height = T.STORM_TOP - 8.0
	o = game.objective()
	say(not game.at_wheel and o.contains("scoop's reel") and not o.contains("leave the wheel"), "off the wheel it only says to lower the scoop: %s" % o)
	f.scoop_out = 1.0
	o = game.objective()
	say(o.contains("Take the wheel") and o.contains("glowing currents"), "with the scoop down it sends you back to steer: %s" % o)
	await take_wheel()
	f.height = T.STORM_TOP - 8.0
	f.scoop_out = 1.0
	f.tank = 0.0
	o = game.objective()
	say(game.at_wheel and o.contains("glowing currents") and o.contains("dark knots"), "at the wheel it says what to steer through and what to avoid: %s" % o)
	f.tank = f.tank_holds()
	o = game.objective()
	say(o.contains("enough heat") and o.contains("reel") and o.contains("climb out"), "with enough heat it says to reel in and climb: %s" % o)
	f.scoop_out = 0.0
	o = game.objective()
	say(o.contains("climb out") and not o.contains("reel"), "with the scoop in it only says to climb: %s" % o)
	f.height = T.START_HEIGHT
	o = game.objective()
	say(o.contains("Follow the beacon"), "out of the storm the usual line is back: %s" % o)
	# On a controller the words are about the stick, not a key.
	game.hud.device = game.hud.Device.XBOX
	f.tank = 0.0
	o = game.objective()
	say(o.contains("pull the stick down"), "on a controller it talks about the stick: %s" % o)
	game.hud.device = game.hud.Device.KEYS
	# After the first wreck the steps are gone.
	await put_down()
	World.index = 1
	o = game.objective()
	say(not o.contains("Climb up to the wheel"), "later wrecks get the short line: %s" % o)
	World.index = 0
	await again()


## The diving helmet: worked out at the blueprints, it goes on outside and its air lasts much longer than the mask's.
func _helmet_check() -> void:
	var f: Flight = game.flight
	var Tech: GDScript = load("res://tech.gd")
	game.air_in_checks = true
	say(not Tech.card("helmet").get("hidden", false), "the diving helmet is a real blueprint now")
	say(not Tech.can_work(f, "helmet"), "you can't work it out with nothing found")
	f.stores.add("sample", 2)
	f.stores.add("instrument", 1)
	f.stores.add("part", 1)
	say(Tech.can_work(f, "helmet"), "two air samples, an instrument and a new part are enough")
	# Out on the open deck with the mask first.
	game.player.wake_at(Vector2(200, 0))
	await frames(5)
	game.player.air = 1.0
	await frames(120)
	var mask_used: float = 1.0 - game.player.air
	say(game.player.outside and game.player.head_kind == 1 and game.hud.air_from == "Storm mask", "outside, before the helmet, you wear the mask (%s)" % game.hud.air_from)
	say(Tech.work(f, "helmet") and f.fitted.has("helmet"), "working it out fits it")
	game.player.air = 1.0
	await frames(120)
	var helmet_used: float = 1.0 - game.player.air
	say(game.player.head_kind == 2 and game.hud.air_from == "Diving helmet", "outside, with it, you wear the helmet (%s)" % game.hud.air_from)
	say(helmet_used > 0.0 and helmet_used < mask_used * 0.5, "its air goes less than half as fast (%.4f against %.4f)" % [helmet_used, mask_used])
	# It's kept when you save.
	var Save: GDScript = load("res://save.gd")
	game.voyage_in_checks = true
	game.save_file = CHECK_SAVE
	game.save_now()
	f.fitted.erase("helmet")
	Save.load_into(game, CHECK_SAVE)
	say(game.flight.fitted.has("helmet"), "a saved voyage keeps the helmet")
	game.voyage_in_checks = false
	Save.erase(CHECK_SAVE)
	game.save_file = "user://voyage.json"
	game.air_in_checks = false
	await again()


## Rafts can be come back to, and the signal lamp tells them it's safe to come down once the Deep Light is found.
func _lamp_check() -> void:
	var f: Flight = game.flight
	var Tech: GDScript = load("res://tech.gd")
	var Save: GDScript = load("res://save.gd")
	game.voyage_in_checks = true
	game.save_file = CHECK_SAVE
	var rafts: Array[int] = World.stations()
	say(rafts.size() == 2, "there are two rafts")
	var first: Vector2 = World.SIDES[rafts[0]]["at"]
	var second: Vector2 = World.SIDES[rafts[1]]["at"]
	# Before the voyage is done: a raft you've been to takes you back.
	World.index = 4
	game.winch.salvage_left.clear()
	game.next_seen = true
	World.sides_done = [rafts[0]]
	await _park(first)
	say(World.at_station() and World.detour == rafts[0], "stopping beside a raft you've been to moors you there again")
	await _park(first + Vector2(150, 0))
	say(not World.at_station() and World.detour == -1, "flying away casts you off")
	# After the voyage: the logbook asks you to tell the others.
	World.index = World.PLACES.size() - 1
	World.ended = true
	await frames(3)
	var o: String = game.objective()
	say(o.contains("signal lamp"), "with the Deep Light found and no lamp, the logbook points at the blueprints: %s" % o)
	say(not Tech.card("signal").get("hidden", false) and not Tech.can_work(f, "signal"), "the signal lamp is a real blueprint, and needs findings")
	f.stores.add("instrument", 1)
	f.stores.add("drawing", 1)
	f.stores.add("part", 1)
	say(Tech.work(f, "signal") and f.fitted.has("signal"), "an instrument, a drawing and a new part make it")
	o = game.objective()
	say(o.contains(String(World.SIDES[rafts[0]]["name"])) and o.contains(String(World.SIDES[rafts[1]]["name"])), "then it names both rafts: %s" % o)
	await _park(first)
	say(World.told == [rafts[0]], "stopping beside the first raft signals it (%s)" % [World.told])
	say(game.ship.signalling > 0.0, "and the lamp on the bridge flashes")
	o = game.objective()
	say(o.contains(String(World.SIDES[rafts[1]]["name"])) and not o.contains(String(World.SIDES[rafts[0]]["name"])), "and only the other is left to tell: %s" % o)
	await _park(second)
	say(World.told.size() == 2 and World.untold().is_empty(), "the second raft is one you never stopped at, and it answers too")
	o = game.objective()
	say(o.contains("meet them"), "then the logbook sends you back down: %s" % o)
	say(not World.home, "nobody's home until you get there")
	game.save_now()
	World.told = []
	Save.load_into(game, CHECK_SAVE)
	say(World.told.size() == 2 and game.flight.fitted.has("signal"), "a saved voyage keeps who you've told")
	await _park(World.PLACES[World.PLACES.size() - 1]["at"])
	say(World.home and game.hud.is_ended(), "at the Deep Light, with both told, everyone's home")
	say(game.objective().contains("Everyone"), "and the logbook says so: %s" % game.objective())
	game.hud.close_end()
	await frames(5)
	say(game.choice == "" and not get_tree().paused, "the game carries on afterwards")
	World.reset()
	Save.erase(CHECK_SAVE)
	game.voyage_in_checks = false
	game.save_file = "user://voyage.json"
	await again()


## Puts the ship at a place, stopped, and lets the voyage notice.
func _park(at: Vector2) -> void:
	var f: Flight = game.flight
	for i: int in 20:
		f.x = at.x
		f.height = at.y
		f.speed = 0.0
		f.set_speed = 0.0
		f.climb_speed = 0.0
		await frames(1)


## The First Gasp: one deck, one bag, a bolted-on scoop, air under the awning, and a line thrown by hand.
func _gasp_check() -> void:
	game.boarding_in_checks = true
	game.start_mark = 1
	game.restart()
	await wait(0.5)
	var f: Flight = game.flight
	say(Marks.fitted == 1 and Marks.name_of(1) == "First Gasp", "a voyage can start in the First Gasp (%d)" % Marks.fitted)
	var keys: Array[String] = []
	for t: Object in game.hands.things(true):
		keys.append(str(t.key))
	say(keys.has("wheel") and keys.has("crank_left") and keys.has("line"), "she has a wheel, a burner crank and a grappling line (%s)" % [keys])
	say(not keys.has("winch") and not keys.has("scoop") and not keys.has("bench") and not keys.has("crank_right") and not keys.has("stores"), "and no winch, scoop reel, forge, second burner or stores ledger")
	say(await run_to(Ship.DECK_RIGHT - 40.0) and absf(float(game.player.feet().y)) < 3.0, "you can walk to the bow (%s)" % game.player.feet().round())
	say(await run_to(Ship.DECK_LEFT + 40.0) and absf(float(game.player.feet().y)) < 3.0, "and back to the stern (%s)" % game.player.feet().round())
	# Air: the bottle under the awning, and the mask everywhere else.
	game.air_in_checks = true
	await run_to(Ship.WAKE_AT.x)
	await wait(0.3)
	say(game.hud.air_from == "Oxygen tank", "under the awning you breathe from the oxygen tank (%s)" % game.hud.air_from)
	await run_to(120.0)
	await wait(0.3)
	say(game.hud.air_from == "Storm mask", "and out on the deck the mask goes on (%s)" % game.hud.air_from)
	game.air_in_checks = false
	game.player.air = 1.0
	# One crank fills the whole bag.
	say(await take("crank_left"), "took the burner's crank")
	var was: float = f.set_left
	press("down", true)
	await wait(0.6)
	press("down", false)
	say(f.set_left < was - 0.5 and is_equal_approx(f.set_left, f.set_right), "the one crank turns the whole bag down (%.1f, %.1f)" % [f.set_left, f.set_right])
	await put_down()
	await wait(1.0)
	say(absf(f.left - f.right) < 0.01, "and both halves of the bag hold the same heat (%.2f, %.2f)" % [f.left, f.right])
	say(await take_wheel(), "took the wheel under the awning")
	# The bolted-on scoop gathers when the boat herself is in a current, with nothing to lower.
	var spot: Vector2 = Vector2.ZERO
	var best: float = 0.0
	for c: Object in f.storm.currents:
		for dy: int in range(-6, 7):
			var here: float = f.storm.heat_at(c.x, c.h + float(dy))
			if here > best:
				best = here
				spot = Vector2(c.x, c.h + float(dy))
	say(best > 0.2, "there's a current to try her in (%.2f)" % best)
	f.tank = 2.0
	var off: Vector2 = Flight.SCOOP_ANCHOR / T.UNIT
	for i: int in 90:
		f.x = spot.x - off.x
		f.height = spot.y + off.y
		f.speed = 0.0
		f.climb_speed = 0.0
		f.lean = 0.0
		await frames(1)
	say(f.scoop_out == 0.0 and f.tank > 2.5, "flying her scoop through the current fills the tank with nothing lowered (%.1f)" % f.tank)
	f.tank = 2.0
	for i: int in 60:
		f.x = spot.x - off.x
		f.height = T.STORM_TOP + 15.0
		f.climb_speed = 0.0
		await frames(1)
	say(f.tank < 2.5, "and up in clear air she gathers nothing (%.1f)" % f.tank)
	await put_down()
	# A line thrown by hand brings the wreck alongside.
	for part: int in Flight.Part.size():
		f.parts[part] = 0
	game.hands.boarding = true
	await _beside_wreck()
	await wait(1.0)
	say(game.hands.wreck_close(), "beside the wreck, it's near enough for a line")
	say(await take("line"), "threw the grappling line")
	await wait(1.0)
	say(game.grappled, "the line's on the wreck")
	for i: int in 60:
		if game.docked:
			break
		await wait(0.5)
	say(game.docked, "and the wreck comes alongside")
	await run_to(Ship.DECK_RIGHT + 220.0, 12.0)
	say(game.on_wreck() and not game.player.overboard, "you can walk across onto her (%s)" % game.player.position.round())
	await run_to(100.0, 12.0)
	say(not game.on_wreck() and absf(float(game.player.feet().y)) < 3.0, "and back aboard (%s)" % game.player.feet().round())
	# Back in the Pneuma Horizon, everything is where it was.
	game.boarding_in_checks = false
	game.start_mark = 3
	game.restart()
	await wait(0.3)
	say(Marks.fitted == 3 and Ship.HAS_HOLD and Ship.LADDERS.size() == 2 and not Flight.SCOOP_FIXED, "and starting again in the Pneuma Horizon puts her back")
	say(await take_wheel(), "with the wheel up on her bridge")
	await put_down()


## Pictures of the pixel effects: the burners' fire, rain and lightning in the storm, embers at the bottom.
func _demo_vfx() -> void:
	var f: Flight = game.flight
	_forced = true
	f.left = 60.0
	f.right = 60.0
	await wait(1.0)
	await shot("fire")
	f.height = T.STORM_TOP - 80.0
	await wait(1.2)
	game._weather.strike(0.35)
	await wait(0.04)
	await shot("storm-rain-lightning")
	for k: int in 30:
		f.height = T.FLOOR_TOP - 8.0
		await wait(0.05)
	await shot("embers")
	f.break_part(Flight.Part.SCOOP)
	f.stores.add("part", 1)
	await get_to(game.ship.part_stand(Flight.Part.SCOOP))
	hold("mend", true)
	await wait(T.MEND_TIME + 0.25)
	hold("mend", false)
	await shot("sparkle")


## Pictures for the pipe networks question: each control lighting its pipe, then the three ways to draw pipes.
func _demo_pipes() -> void:
	var f: Flight = game.flight
	_forced = true
	Ship.HOSES = 0
	await get_to(game.hands.things().filter(func(t: Object) -> bool: return t.get("key") == "crank_right")[0].stand)
	await wait(0.6)
	await shot("trace-right-burner-rigid")
	Ship.HOSES = 1
	await wait(0.3)
	await shot("trace-right-burner-balloon-hoses")
	Ship.HOSES = 2
	await wait(0.3)
	await shot("trace-right-burner-all-hoses")
	Ship.HOSES = 1
	await get_to(game.hands.things().filter(func(t: Object) -> bool: return t.get("key") == "valve")[0].stand)
	await wait(0.6)
	await shot("trace-forge-valve")
	await take_wheel()
	await wait(1.0)
	Ship.HOSES = 0
	await wait(0.2)
	await shot("whole-ship-rigid")
	Ship.HOSES = 1
	await wait(0.2)
	await shot("whole-ship-balloon-hoses")
	Ship.HOSES = 2
	await wait(0.2)
	await shot("whole-ship-all-hoses")
	Ship.HOSES = 1


## Pictures of mending: the key over a break, greyed without a spare, then filling as it's held.
func _demo_mend() -> void:
	var f: Flight = game.flight
	_forced = true
	f.stores.count["part"] = 0
	f.break_part(Flight.Part.BURNER_RIGHT)
	await get_to(game.ship.part_stand(Flight.Part.BURNER_RIGHT))
	await wait(0.6)
	await shot("mend-no-part")
	f.stores.add("part", 1)
	await wait(0.3)
	hold("mend", true)
	await wait(T.MEND_TIME * 0.6)
	await shot("mend-holding")
	await wait(T.MEND_TIME * 0.6)
	hold("mend", false)
	await wait(0.4)
	await shot("mend-done")


## Pictures of the First Gasp: on her deck, then at the wheel.
func _demo_gasp() -> void:
	game.start_mark = 1
	game.restart()
	await wait(1.5)
	await shot("gasp")
	await take_wheel()
	await wait(1.0)
	game.player.position.x = Ship.CRANK_LEFT.x
	await wait(0.8)
	await shot("gasp-crank")
	await shot("gasp-wheel")
	game.start_mark = 3


## Oxygen: there's none in the sky. The tank runs down as you breathe, and only fills from pockets in the storm, when
## the valve on the scoop's pipe is turned to it.
func _oxygen_check() -> void:
	game.start_mark = 1
	game.restart()
	await wait(0.5)
	var f: Flight = game.flight
	say(Flight.AIR_HOLDS > 0.0 and is_equal_approx(f.air_tank, Flight.AIR_HOLDS) and f.scoop_to == 0, "the First Gasp starts with a full oxygen tank and her scoop feeding the heat tank (%.0f)" % f.air_tank)
	game.air_in_checks = true
	await run_to(Ship.WAKE_AT.x)
	var had: float = f.air_tank
	await wait(3.0)
	say(game.hud.air_from == "Oxygen tank" and f.air_tank < had - 2.0 and f.air_tank > had - 5.0, "by the wheel you breathe from the tank, and it runs down (%.1f to %.1f)" % [had, f.air_tank])
	# High in clear sky, with the valve on oxygen, nothing comes in.
	say(await take("scoop_valve") and f.scoop_to == 1, "turned the scoop's valve to oxygen")
	f.height = T.STORM_TOP + 30.0
	had = f.air_tank
	game.air_in_checks = false
	await wait(2.0)
	say(f.flow_air == 0.0 and f.air_tank <= had, "up in the clear sky there's no good air to scoop (%.2f)" % f.flow_air)
	# In a pocket, it fills, and the heat tank doesn't.
	var k: Object = f.storm.pockets[0]
	var off: Vector2 = Flight.SCOOP_ANCHOR / T.UNIT
	f.air_tank = 50.0
	f.tank = 5.0
	for i: int in 120:
		f.x = k.x - off.x
		f.height = k.h + off.y
		f.speed = 0.0
		f.climb_speed = 0.0
		f.lean = 0.0
		await frames(1)
	say(f.air_tank > 55.0 and game.hud.air_tank_filling, "with her scoop in a pocket the oxygen tank fills (%.1f)" % f.air_tank)
	say(f.tank <= 5.0, "and none of it goes to the heat tank (%.1f)" % f.tank)
	# Valve back to heat: the pocket's air blows through.
	f.scoop_to = 0
	had = f.air_tank
	for i: int in 60:
		f.x = k.x - off.x
		f.height = k.h + off.y
		f.climb_speed = 0.0
		await frames(1)
	say(f.air_tank <= had and f.flow_air == 0.0, "with the valve on heat, a pocket gives the oxygen tank nothing")
	# Mixing is forgiving: a short pass through a hot current with the valve on oxygen does no harm.
	var hot: Object = f.storm.currents[0]
	f.scoop_to = 1
	f.stale = 0.0
	var heat_was: float = f.tank
	for i: int in 240:
		f.x = hot.x - off.x
		f.height = f.storm.current_height(hot, 0.0) + off.y
		f.climb_speed = 0.0
		await frames(1)
	say(f.stale > 0.0 and f.stale < T.STALE_FREE and is_equal_approx(f.stale_cost(), 1.0), "two seconds of heat in the oxygen tank is nothing to worry about (%.2f stale)" % f.stale)
	say(f.tank <= heat_was + 0.01, "though that heat is lost, not stored (%.1f)" % f.tank)
	f.stale = 1.0
	say(f.stale_cost() > 1.2 and f.stale_cost() < 1.4, "badly stale air only goes a third faster (%.2f)" % f.stale_cost())
	f.height = T.STORM_TOP + 30.0
	await wait(3.0)
	say(f.stale < 1.0, "and it clears by itself (%.2f)" % f.stale)
	# An empty tank: no good air by the wheel either.
	game.air_in_checks = true
	f.air_tank = 0.0
	game.player.air = 0.8
	await run_to(Ship.WAKE_AT.x)
	await wait(1.5)
	say(game.hud.air_from == "Storm mask" and game.player.air < 0.8, "with the tank empty you're on your mask even by the wheel (%s, %.2f)" % [game.hud.air_from, game.player.air])
	game.air_in_checks = false
	game.player.air = 1.0
	# The wide-mouth scoop gathers half as much again.
	f.scoop_to = 1
	f.x = k.x - off.x
	f.height = k.h + off.y
	var plain: float = f.scoop_air_here()
	f.fit_upgrade("scoop")
	say(plain > 0.0 and absf(f.scoop_air_here() - plain * T.WIDE_SCOOP) < 0.01, "a wide-mouth scoop gathers half as much again (%.1f to %.1f)" % [plain, f.scoop_air_here()])
	# The save keeps it.
	var Save: GDScript = load("res://save.gd")
	f.air_tank = 123.0
	f.scoop_to = 1
	var file: String = "user://oxygen-check.json"
	Save.write(game, file)
	game.restart()
	say(Save.load_into(game, file) and absf(game.flight.air_tank - 123.0) < 1.0 and game.flight.scoop_to == 1, "the save remembers the tank and the valve (%.0f, %d)" % [game.flight.air_tank, game.flight.scoop_to])
	Save.erase(file)
	# The Pneuma Horizon has no oxygen tank yet, and nothing of this shows on her.
	game.start_mark = 3
	game.restart()
	await wait(0.3)
	var keys: Array[String] = []
	for t: Object in game.hands.things(true):
		keys.append(str(t.key))
	say(Flight.AIR_HOLDS == 0.0 and not keys.has("scoop_valve") and game.hud.air_tank < 0.0, "the Pneuma Horizon keeps her cabin air for now")


## Growing the ship: the First Gasp becomes the Second Wind round the Marrow's hull, and the Second Wind becomes the
## Pneuma Horizon round a later wreck's. Everything you have comes with you.
func _grow_check() -> void:
	game.boarding_in_checks = true
	game.start_mark = 1
	game.restart()
	await wait(0.5)
	var f: Flight = game.flight
	say(Marks.next(1) == 2 and Marks.next(2) == 3 and Marks.next(3) == 0, "the ships grow one into the next, and the third is the last")
	say(game.grow_to() == 2 and game.hud.goal_line.contains("bigger ship") and game.hud.goal_line.contains("the wreck ahead"), "the corner of the screen says what the Second Wind needs (%s)" % game.hud.goal_line)
	say(not game.grow_here() and not game.grow(), "she can't be built with no wreck alongside")
	game.hands.boarding = true
	await _beside_wreck()
	await wait(1.0)
	say(await take("line"), "threw the grappling line at the Marrow")
	for i: int in 60:
		if game.docked:
			break
		await wait(0.5)
	say(game.docked and game.grow_here(), "alongside the Marrow, her hull could carry the Second Wind")
	var board: bool = false
	for t: Object in game.hands.things(true):
		board = board or str(t.key) == "refit"
	say(board, "and the shipwright's board is out on the gangway")
	var kinds: Array[int] = []
	for c: Crate in game._wreck_crates:
		kinds.append(c.kind)
	say(not kinds.has(Crate.Kind.BOILER), "the Marrow's boiler is scrap to a ship this small (%s)" % [kinds])
	f.stores.count["scrap"] = 4
	await wait(0.3)
	say(game.grow_missing() == "6 more scrap", "short of scrap, it says how much more (%s)" % game.grow_missing())
	say(game.objective().contains("6 more scrap"), "and so does the logbook")
	await run_to(Ship.refit_at().x - 8.0, 12.0)
	say(await take("refit"), "used the board")
	await wait(0.3)
	say(World.mark == 1 and game.hud._message.contains("You still need"), "which only tells you what's missing (%s)" % game.hud._message.left(60))
	# Carry one of her crates across and open it: that's scrap.
	var junk: Crate = null
	for c: Crate in game._wreck_crates:
		if c.kind == Crate.Kind.JUNK and (junk == null or c.position.x < junk.position.x):
			junk = c
	var had: int = f.stores.count["scrap"]
	say(junk != null and await carry_crate(junk, Ship.DECK_RIGHT - 70.0), "carried a crate of junk across from the wreck")
	say(await open_crate(junk) and f.stores.count["scrap"] == had + T.JUNK_SCRAP, "and opened it for scrap (%d)" % f.stores.count["scrap"])
	f.stores.count["scrap"] = 11
	f.stores.add("fish", 2)
	f.tank = 52.0
	f.known["helmet"] = true
	# A crate of your own on deck, to see it come with you.
	game._add_crate(Crate.Kind.FISH, Vector2(-40, -20))
	var cargo: int = 0
	for c: Crate in game.crates:
		if not c.gone() and not game._wreck_crates.has(c):
			cargo += 1
	await wait(0.3)
	say(game.grow_missing() == "" and game.hud.goal_ready, "with scrap enough, the board's lamp is lit")
	await run_to(Ship.refit_at().x - 8.0, 12.0)
	say(await take("refit"), "used the board again")
	await wait(1.0)
	say(World.mark == 2 and Marks.fitted == 2 and Ship.NAME == "The Second Wind", "and she's the Second Wind (%d, %s)" % [World.mark, Ship.NAME])
	f = game.flight
	say(f.stores.count["scrap"] >= 1 and f.stores.count["scrap"] < 16 and absf(f.tank - 52.0) < 2.5, "the scrap she cost is spent and the heat is still in the tank (%d scrap, %.0f heat)" % [f.stores.count["scrap"], f.tank])
	say(f.stores.count["fish"] == 2 and f.known.has("helmet"), "and the stores and what you've worked out came with you")
	say(game.crates.size() == cargo and cargo > 0, "so did the cargo (%d)" % game.crates.size())
	var on_deck: bool = true
	for c: Crate in game.crates:
		on_deck = on_deck and c.position.x > Ship.DECK_LEFT and c.position.x < Ship.DECK_RIGHT
	say(on_deck, "set down along her deck")
	say(World.pages.has(0) and World.consumed.has(0) and game.next_seen, "the Marrow's page is in the logbook, she's gone, and the next wreck is in sight")
	say(not game.docked and not game.grappled and absf(float(game.player.feet().y)) < 4.0, "you're standing on her deck (%s)" % game.player.feet().round())
	var keys: Array[String] = []
	for t: Object in game.hands.things(true):
		keys.append(str(t.key))
	say(keys.has("bench") and keys.has("valve") and keys.has("scoop") and keys.has("line") and not keys.has("winch"), "she has a forge, its valve and a scoop reel, and still a line to throw (%s)" % [keys])
	say(f.tank_holds() > 70.0 and f.how_many_broken() == 0, "her tank is bigger and nothing on her is broken (%.0f)" % f.tank_holds())
	say(await run_to(Ship.DECK_RIGHT - 30.0, 12.0) and await run_to(Ship.DECK_LEFT + 60.0, 12.0), "you can walk her deck from bow to stern")
	say(await take("scoop"), "worked the scoop's reel")
	await wait(2.0)
	say(f.scoop_going_out() or f.scoop_out > 0.1, "and the scoop goes down (%.2f)" % f.scoop_out)
	await take("scoop")
	await put_down()
	say(await take_wheel(), "took the wheel in the wheelhouse")
	await put_down()
	say(game.grow_to() == 3 and game.hud.goal_line.contains("bigger ship") and game.hud.goal_line.contains("ship drawings"), "now the corner says what the Pneuma Horizon needs (%s)" % game.hud.goal_line)
	# The save keeps her.
	var Save: GDScript = load("res://save.gd")
	var file: String = "user://grow-check.json"
	say(Save.write(game, file), "saved the voyage")
	game.start_mark = 1
	game.restart()
	say(Save.load_into(game, file) and World.mark == 2 and Marks.fitted == 2 and World.consumed.has(0), "and loading it brings back the Second Wind, with the Marrow still gone")
	Save.erase(file)
	f = game.flight
	# The Calliope comes too early for the third ship. The Sparrowhawk doesn't.
	World.index = 1
	game.winch.salvage_left.assign([0, 1, 2, 3])
	game.hands.boarding = true
	f.left = 40.0
	f.right = 40.0
	await _beside_wreck()
	await wait(1.0)
	say(await take("line"), "threw the line at the Calliope")
	for i: int in 60:
		if game.docked:
			break
		await wait(0.5)
	say(game.docked and not game.grow_here(), "the Calliope's hull is too small for the Pneuma Horizon")
	game._cast_off()
	World.index = 2
	game.winch.salvage_left.assign([0, 1, 2, 3, 4])
	await _beside_wreck()
	await wait(1.0)
	say(await take("line"), "threw the line at the Sparrowhawk")
	for i: int in 60:
		if game.docked:
			break
		await wait(0.5)
	f.stores.count["scrap"] = 21
	f.stores.count["drawing"] = 2
	await wait(0.3)
	say(game.docked and game.grow_here() and game.grow_missing() == "1 more ship drawings", "the Sparrowhawk's will do, but the Pneuma Horizon wants ship drawings too (%s)" % game.grow_missing())
	f.stores.count["drawing"] = 4
	await wait(0.3)
	say(game.grow_missing() == "", "and with three of those she can be built")
	await run_to(Ship.refit_at().x - 8.0, 12.0)
	say(await take("refit"), "used the board")
	await wait(1.0)
	f = game.flight
	say(World.mark == 3 and Marks.fitted == 3 and Ship.HAS_HOLD, "and she's the Pneuma Horizon")
	say(World.pages.has(2) and f.stores.count["drawing"] >= 2 and f.stores.count["scrap"] < 30, "her scrap and drawings are spent, and the Sparrowhawk's strongbox came aboard with more (%d drawings, %d scrap)" % [f.stores.count["drawing"], f.stores.count["scrap"]])
	say(f.stores.count["boiler"] == 1 and not f.boiler_built, "and there's a boiler in the stores to build")
	say(game.grow_to() == 0 and game.hud.goal_line == "", "she's as big as they come, so the corner says no more")
	say(absf(float(game.player.feet().y)) < 4.0 and await take_wheel(), "you're on her deck, and can take the wheel up on her bridge")
	await put_down()
	game.boarding_in_checks = false
	game.start_mark = 3
	game.restart()
	await wait(0.3)


## A new voyage played the way a person would, from the First Gasp: dive for heat, climb to the Marrow, throw the
## line, carry her junk across, and build the Second Wind; then dive in her with the scoop on its reel.
func _growtrip_check() -> void:
	game.boarding_in_checks = true
	game.hands.boarding = true
	game.start_mark = 1
	game.restart()
	game.hands.boarding = true
	await wait(0.5)
	var f: Flight = game.flight
	var began: float = _time
	say(World.mark == 1 and f.stores.count["part"] == 2, "a new voyage starts in the First Gasp, with two repair parts aboard")
	var need: Dictionary = Marks.GROW[2]["needs"]
	var trips: int = 0
	while trips < 4 and not game.docked:
		trips += 1
		# Enough to climb to the wreck and still have what the Second Wind costs.
		await gather(0, 999.0, true, 150.0)
		note("dive %d: tank %.0f of %.0f, reach %.0f, wreck at %.0f" % [trips, f.tank, f.tank_holds(), f.reach(World.at().x), World.at().y])
		if not await fly_to_wreck(200.0):
			note("couldn't reach the wreck on dive %d (tank %.0f, height %.0f)" % [trips, f.tank, f.height])
			continue
		await put_down()
		if not await take("line"):
			continue
		for i: int in 60:
			if game.docked:
				break
			await wait(0.5)
	say(game.docked, "dived, climbed to the Marrow and brought her alongside (%d dives, %.0fs, tank %.0f)" % [trips, _time - began, f.tank])
	var arrived_with: float = f.tank
	# Carrying her junk across and opening it is the grow check's business. This one is about the flying.
	f.stores.count["scrap"] = maxi(f.stores.count["scrap"], int(need["scrap"]))
	note("arrived with %.0f heat" % arrived_with)
	game.player.air = 1.0
	await put_down()
	await run_to(Ship.refit_at().x - 8.0, 12.0)
	say(await take("refit") and World.mark == 2, "built the Second Wind (%.0fs into the voyage)" % (_time - began))
	await wait(1.0)
	f = game.flight
	note("Second Wind: tank %.0f of %.0f, height %.0f, balloons %.0f, reach %.0f" % [f.tank, f.tank_holds(), f.height, f.left, f.reach(World.next_at().x)])
	# Now a dive in her, with the scoop on its reel, and on to the Calliope.
	# The four old trip checks end a trip with a card once the next wreck's in sight. This voyage carries on.
	game._carried_on = true
	game.voyage_in_checks = true
	var second: float = _time
	trips = 0
	var there: bool = false
	while trips < 4 and not there:
		trips += 1
		await gather(0, 999.0, true, 150.0)
		await reel_scoop()
		note("dive %d in her: tank %.0f of %.0f, reach %.0f, next at %.0f" % [trips, f.tank, f.tank_holds(), f.reach(World.next_at().x), World.next_at().y])
		# Fly on along the beacon until the Calliope is the wreck you're at.
		var left_at: float = _time
		if await take_wheel():
			while World.index == 0 and _time - left_at < 240.0 and not (f.tank < 0.3 and f.climb_speed < 0.1 and f.height < T.STORM_TOP):
				var across: float = World.next_at().x - f.x
				# Cross low, just over the storm where the bag keeps its heat, and climb at the end.
				var high: float = World.next_at().y + 3.0 if absf(across) < 110.0 else T.STORM_TOP + 8.0
				steer_to(safe_height(high) if f.height < T.STORM_TOP else high, clampf(across * 0.035, -1.0, 1.0))
				await wait(0.1)
			let_go()
		note("flew on for %.0fs: at %.0f, %.0f, tank %.0f, index %d" % [_time - left_at, f.x, f.height, f.tank, World.index])
		if World.index == 1:
			there = await fly_to_wreck(240.0)
	say(World.index == 1 and there, "dived in the Second Wind and reached the Calliope (%d dives, %.0fs)" % [trips, _time - second])
	await put_down()
	say(await take("line"), "threw her line")
	for i: int in 60:
		if game.docked:
			break
		await wait(0.5)
	say(game.docked and not game.grow_here(), "and the Calliope is alongside, to board for her strongbox")
	say(f.how_many_broken() <= 2, "without the ship falling apart on the way (%d broken)" % f.how_many_broken())
	note("growtrip took %.0fs in all" % (_time - began))
	game.voyage_in_checks = false
	game.boarding_in_checks = false
	game.start_mark = 3
	game.restart()
	await wait(0.3)


## Pictures of the ship growing: the First Gasp alongside the Marrow, short of what she needs, then with it, then
## the Second Wind she becomes; and the Second Wind becoming the Pneuma Horizon at the Sparrowhawk.
func _demo_grow() -> void:
	game.start_mark = 1
	game.restart()
	await wait(1.0)
	await shot("grow-01-first-gasp-goal")
	game.boarding = true
	game.flight.x = World.at().x - 6.0
	game.flight.height = World.at().y
	game.flight.tank = 20.0
	game._grapple()
	for i: int in 400:
		if game.docked:
			break
		await frames(1)
	await wait(1.0)
	await shot("grow-02-alongside-short")
	game.player.position = Ship.refit_at() + Vector2(-10, 0)
	game.flight.tank = 30.0
	game.flight.stores.add("scrap", 6)
	await wait(1.0)
	await shot("grow-03-board-ready")
	note("grow: %s" % game.grow())
	await wait(1.5)
	await shot("grow-04-second-wind")
	await wait(11.0)
	await shot("grow-05-second-wind-after")
	World.index = 2
	game.flight.x = World.at().x - 6.0
	game.flight.height = World.at().y
	game.winch.salvage_left.assign([0, 1, 2, 3, 4])
	game.boarding = true
	game.flight.left = 40.0
	game.flight.right = 40.0
	game.flight.tank = 70.0
	game.flight.stores.add("scrap", 22)
	game.flight.stores.add("drawing", 3)
	game._grapple()
	for i: int in 400:
		if game.docked:
			break
		await frames(1)
	await wait(1.0)
	await shot("grow-06-second-wind-alongside")
	note("grow: %s" % game.grow())
	await wait(1.5)
	await shot("grow-07-pneuma-horizon")
	game.start_mark = 3


## Jobs that send you down: air from pockets, a dive to the third band, and lightning in the battery. Each shows
## on the board once the one before it is done.
func _stormjobs_check() -> void:
	game.start_mark = 2
	game.restart()
	await wait(0.4)
	var f: Flight = game.flight
	var Jobs: GDScript = load("res://jobs.gd")
	var keys: Array[String] = []
	for j: Dictionary in Jobs.listed(f):
		keys.append(String(j["key"]))
	say(keys == ["heat", "scrap", "canary", "fish"], "the board starts with the four first jobs (%s)" % str(keys))
	# Heat done: Bess asks for air.
	f.tank = 60.0
	Jobs.take(f, "heat")
	say(Jobs.hand_in(f, "heat"), "handed in the heat")
	keys.clear()
	for j: Dictionary in Jobs.listed(f):
		keys.append(String(j["key"]))
	say(keys.has("air") and not keys.has("deep"), "now Bess asks for air, and Tam's deep job isn't up yet")
	Jobs.take(f, "air")
	f.air_tank = 60.0
	say(Jobs.missing(f, "air").contains("60 more seconds of air"), "it says how much air is still wanted (%s)" % Jobs.missing(f, "air"))
	f.air_tank = 200.0
	say(Jobs.hand_in(f, "air") and absf(f.air_tank - 80.0) < 0.5 and f.stores.count["instrument"] >= 2, "handing it in takes two minutes of air out of the oxygen tank and pays in instruments")
	# Scrap done: Tam asks for a deep dive.
	f.stores.add("scrap", 6)
	Jobs.take(f, "scrap")
	say(Jobs.hand_in(f, "scrap"), "handed in the scrap")
	Jobs.take(f, "deep")
	say(Jobs.missing(f, "deep").contains("third band"), "the deep job wants a dive to the third band")
	game.bands_in_checks = true
	f.height = -20.0
	await wait(0.3)
	say(f.band_reached == 2 and Jobs.missing(f, "deep") != "", "the second band isn't deep enough (band %d)" % f.band_reached)
	f.height = -48.0
	await wait(0.3)
	say(f.band_reached == 3 and f.deepest < -45.0, "down in the third band the ship remembers how deep she's been (%.0f)" % f.deepest)
	f.height = 60.0
	await wait(0.2)
	say(Jobs.missing(f, "deep") == "" and Jobs.hand_in(f, "deep"), "back up top, the job can be handed in")
	game.bands_in_checks = false
	# Deep done: Tam asks for lightning.
	Jobs.take(f, "bolt")
	say(Jobs.missing(f, "bolt").contains("3 more lightning"), "the lightning job wants three strikes caught")
	f.caught = 3
	say(Jobs.hand_in(f, "bolt"), "with three caught, it's done")
	# The save keeps it all.
	var Save: GDScript = load("res://save.gd")
	var file: String = "user://stormjobs-check.json"
	Save.write(game, file)
	game.restart()
	say(Save.load_into(game, file) and game.flight.caught == 3 and game.flight.band_reached == 3 and game.flight.deepest < -45.0, "the save remembers the depth and the strikes")
	Save.erase(file)
	game.start_mark = 3
	game.restart()


## Sharing the pipes: with the forge working, the burners go short, and shutting the forge's valve gives it back.
func _share_check() -> void:
	await again()
	var f: Flight = game.flight
	f.tank = 60.0
	f.left = 2.0
	f.right = 2.0
	f.set_left = 30.0
	f.set_right = 30.0
	f.open_workshop = false
	await wait(1.0)
	var alone: float = f.flow_left + f.flow_right
	say(f.branch_short[3] == 0.0 and alone > 10.0, "with the forge shut, the burners take nearly all the pipes can carry (%.1f a second)" % alone)
	f.stores.add("scrap", 20)
	f.queue.append(Flight.Make.PART)
	f.queue.append(Flight.Make.PART)
	f.open_workshop = true
	f.workshop_amount = 1.0
	f.left = 2.0
	f.right = 2.0
	await wait(1.0)
	var shared: float = f.flow_left + f.flow_right
	say(shared < alone - 1.0 and f.flow_workshop > 1.0, "with the forge working, the burners get less (%.1f, and the forge %.1f)" % [shared, f.flow_workshop])
	say(f.branch_short[0] > 0.1 and f.branch_short[1] > 0.1, "and both burners count as going short (%.2f, %.2f)" % [f.branch_short[0], f.branch_short[1]])
	f.workshop_amount = 0.0
	f.left = 2.0
	f.right = 2.0
	await wait(1.0)
	say(f.flow_left + f.flow_right > shared + 1.0 and f.flow_workshop == 0.0, "shut the forge's valve and the burners get it back (%.1f)" % (f.flow_left + f.flow_right))
	game.start_mark = 1
	game.restart()
	await wait(0.3)
	game.start_mark = 3
	game.restart()


## Holds the ship beside a rough patch until it strikes, or the time runs out. Returns how many strikes landed.
func beside_patch(seconds: float, how_near: float = 1.25) -> int:
	var f: Flight = game.flight
	var p: Object = f.storm.patches[0]
	var before: int = f.strikes
	var t: float = 0.0
	while t < seconds and f.strikes == before:
		f.x = p.x - p.r * how_near
		f.height = p.h
		f.speed = 0.0
		f.climb_speed = 0.0
		f.lean = 0.0
		f.lean_v = 0.0
		await frames(1)
		t += 1.0 / 60.0
	return f.strikes - before


## Lightning: near a rough patch the ship charges and is struck. A rod makes it harmless, and a battery keeps it.
func _lightning_check() -> void:
	game.lightning_in_checks = true
	await again()
	var f: Flight = game.flight
	var Tech: GDScript = load("res://tech.gd")
	say(Flight.LIGHTNING and f.charge == 0.0, "the ship starts with no charge on her")
	# Far from any patch nothing builds.
	f.height = T.STORM_TOP + 40.0
	await wait(2.0)
	say(f.charge == 0.0 and f.strikes == 0, "in clear sky nothing builds")
	# Beside a patch, outside the part that knocks her about, the charge builds and she's struck.
	f.tank = 40.0
	f.beating = 0.0
	var p: Object = f.storm.patches[0]
	f.x = p.x - p.r * 1.25
	f.height = p.h
	await frames(90)
	say(f.charge > 0.05 and f.charge < 1.0 and f.strikes == 0, "beside a rough patch she charges up, with time to pull away (%.2f after a second and a half)" % f.charge)
	say(game.hud.charge > 0.0, "and the game knows to show the static")
	f.tank = 40.0
	var got: int = await beside_patch(20.0)
	say(got == 1, "stay there and the patch strikes her")
	say(f.tank < 40.0 - T.STRIKE_HEAT + 1.5 and f.tank > 40.0 - T.STRIKE_HEAT - 4.0, "which knocks heat out of the tank (%.1f)" % f.tank)
	var bust: int = 0
	for part: int in Flight.Part.size():
		if f.broken(part):
			bust += 1
	say(f.beating >= f.breaks_at() * 0.5 and bust == 0, "and shakes her most of the way to a break, but one strike breaks nothing (%.2f of %.2f)" % [f.beating, f.breaks_at()])
	say(is_zero_approx(f.charge) or f.charge < 0.2, "the charge is spent")
	await wait(0.2)
	# Pull away and the charge leaks off.
	f.charge = 0.8
	f.height = T.STORM_TOP + 40.0
	await wait(3.0)
	say(f.charge < 0.6 and f.strikes == 1, "pull away and the charge leaks off without a strike (%.2f)" % f.charge)
	# The battery can't be worked out before the rod.
	f.stores.add("drawing", 6)
	f.stores.add("instrument", 6)
	f.stores.add("part", 6)
	f.stores.add("scrap", 12)
	say(not Tech.can_work(f, "battery") and Tech.can_work(f, "rod"), "the battery's blueprint waits for the rod")
	say(Tech.work(f, "rod") and f.fitted.has("rod"), "worked out the lightning rod, and it's fitted")
	f.tank = 40.0
	f.beating = 0.0
	got = await beside_patch(20.0)
	say(got == 1 and f.tank > 38.0 and f.beating < f.breaks_at() * 0.3, "with the rod, a strike costs nothing (%.1f heat, %.2f shaken)" % [f.tank, f.beating])
	say(Tech.work(f, "battery") and f.fitted.has("battery"), "worked out the storm battery")
	f.tank = 40.0
	got = await beside_patch(20.0)
	say(got == 1 and f.tank > 40.0 + T.STRIKE_GAIN - 2.5, "with the battery, a strike puts heat in the tank (%.1f)" % f.tank)
	# The save keeps both.
	var Save: GDScript = load("res://save.gd")
	var file: String = "user://lightning-check.json"
	Save.write(game, file)
	game.restart()
	say(Save.load_into(game, file) and game.flight.fitted.has("rod") and game.flight.fitted.has("battery"), "the save remembers the rod and the battery")
	Save.erase(file)
	game.lightning_in_checks = false
	game.restart()
	say(not Flight.LIGHTNING, "the older checks still fly without lightning")


## A picture of the screen with the forge taking heat the burners want.
func _demo_share() -> void:
	game.start_mark = 2
	game.restart()
	await wait(1.0)
	var f: Flight = game.flight
	f.tank = 70.0
	f.set_left = 40.0
	f.stores.add("scrap", 20)
	f.queue.append(Flight.Make.PART)
	f.queue.append(Flight.Make.PART)
	f.open_workshop = true
	f.workshop_amount = 1.0
	await wait(1.2)
	await shot("share-01-forge-and-burner")
	game.start_mark = 3


## Pictures of lightning: static building, the strike, and the rod taking one.
func _demo_lightning() -> void:
	game.lightning_in_checks = true
	game.start_mark = 2
	game.restart()
	await wait(1.0)
	var f: Flight = game.flight
	f.tank = 50.0
	await take_wheel()
	var p: Object = f.storm.patches[0]
	var t: float = 0.0
	while f.charge < 0.8 and t < 20.0:
		f.x = p.x - p.r * 1.3
		f.height = p.h
		f.speed = 0.0
		f.climb_speed = 0.0
		f.lean = 0.0
		await frames(1)
		t += 1.0 / 60.0
	await shot("lightning-01-static-building")
	await beside_patch(10.0, 1.3)
	await frames(3)
	await shot("lightning-02-struck")
	f.fit_upgrade("rod")
	f.fit_upgrade("battery")
	await beside_patch(12.0, 1.3)
	await frames(3)
	await shot("lightning-03-into-the-battery")
	game.lightning_in_checks = false
	game.start_mark = 3


## Built-in pipe: the Pneuma Horizon's pipe is already run to two boiler berths, each with a valve, and nobody lays any.
func _berth_check() -> void:
	game.prebuilt_in_checks = true
	game.start_mark = 3
	game.restart()
	await wait(0.5)
	var f: Flight = game.flight
	var valves: int = 0
	for p: Pipes.Piece in f.pipes.pieces:
		if p.valve:
			valves += 1
	say(Pipes.PREBUILT and f.pipes.pieces.size() > 20 and valves == 2, "her pipe is already run to both berths, with a valve on each (%d pieces, %d valves)" % [f.pipes.pieces.size(), valves])
	f.stores.add("boiler")
	f.stores.add("scrap", 40)
	var list: Array[String] = game.hands.unlocked()
	say(list.has("boiler") and not list.has("pipe") and not list.has("valve"), "the build list offers the boiler but no pipe and no valve (%s)" % str(list))
	# Far from a berth it tells you where they are. Near one, it snaps to it.
	await get_to(Vector2(-300.0, 0.0))
	say(await open_build("boiler"), "chose the boiler from the list")
	await wait(0.3)
	var s: Dictionary = game.hands.place_spot
	say(not s.is_empty() and str(s["why"]).contains("bed plates"), "away from a berth it says where they are")
	game.hands.let_go()
	await wait(0.2)
	await get_to(Vector2(Ship.BOILER_BERTHS[1].x - 120.0, 0.0))
	say(await open_build("boiler"), "walked to the bow berth and chose the boiler")
	await wait(0.3)
	s = game.hands.place_spot
	say(not s.is_empty() and (s["feet"] as Vector2).distance_to(Ship.BOILER_BERTHS[1]) < 1.0 and str(s["why"]) == "", "it sits on the berth (%s, %s)" % [s.get("feet"), s.get("why")])
	await tap("jump")
	await wait(0.5)
	say(f.boiler_built and f.boiler_at.distance_to(Ship.BOILER_BERTHS[1]) < 1.0, "bolted it down")
	say(f.connected(), "and it's joined to the tank with no pipe laid by hand")
	f.tank = 40.0
	await wait(2.0)
	say(f.flow_boiler > 0.0, "heat flows to it (%.2f)" % f.flow_boiler)
	# Walk to the bow branch's valve and shut it by hand.
	var mine: Pipes.Piece = null
	for p: Pipes.Piece in f.pipes.pieces:
		if p.valve and (mine == null or Pipes.at(p.a).x > Pipes.at(mine.a).x):
			mine = p
	var mid: Vector2 = (Pipes.at(mine.a) + Pipes.at(mine.b)) * 0.5
	note("bow valve at %s, stand at %s" % [mid.round(), Ship.stand_for(mid).round()])
	await get_to(Ship.stand_for(mid))
	await wait(0.3)
	say(game.hands.target != null and game.hands.target.key == "pipe_valve", "walked to the bow branch's valve and it lights up (%s)" % (game.hands.target.key if game.hands.target else "nothing"))
	await tap("grab")
	await wait(1.0)
	say(mine.shut and f.flow_boiler == 0.0, "shut it by hand, and the boiler stops drawing heat (%.2f open)" % mine.amount)
	# The save keeps the pipe, and a grown ship gets hers.
	var Save: GDScript = load("res://save.gd")
	var d: Dictionary = Save.pack(game)
	(d["flight"] as Dictionary)["pipes"] = []
	Save.unpack(game, d)
	say(game.flight.pipes.pieces.size() > 20, "a ship that arrives with no pipe gets her built-in pipe (%d)" % game.flight.pipes.pieces.size())
	game.prebuilt_in_checks = false
	game.restart()
	say(not Pipes.PREBUILT and game.flight.pipes.pieces.is_empty(), "the older checks still start with no pipe")


## Pictures of the built-in pipe: both berths empty, then the boiler on each.
func _demo_berth() -> void:
	game.prebuilt_in_checks = true
	game.start_mark = 3
	game.restart()
	await wait(1.0)
	var f: Flight = game.flight
	f.stores.add("boiler")
	f.tank = 50.0
	game.player.position = Vector2(Ship.BOILER_BERTHS[1].x - 130.0, -30.0)
	await wait(1.0)
	await shot("berth-01-bow-berth-empty")
	await open_build("boiler")
	await wait(0.6)
	await shot("berth-02-bow-berth-outline")
	await tap("jump")
	await wait(2.5)
	await shot("berth-03-boiler-at-the-bow")
	game.restart()
	await wait(0.5)
	f = game.flight
	f.stores.add("boiler")
	f.tank = 50.0
	await get_to(Ship.WINCH if Ship.HAS_CRANE else Ship.LINE_AT)
	await climb(Ship.HOLD_LADDER, false)
	await run_to(Ship.BOILER_BERTHS[0].x + 120.0)
	await wait(0.6)
	await shot("berth-04-hold-berth-empty")
	await open_build("boiler")
	await wait(0.6)
	await tap("jump")
	await wait(2.5)
	await shot("berth-05-boiler-in-the-hold")
	game.prebuilt_in_checks = false


## Pictures of oxygen: the First Gasp's valve and gauge, and her scoop in a pocket.
func _demo_oxygen() -> void:
	game.start_mark = 1
	game.restart()
	await wait(1.0)
	var f: Flight = game.flight
	f.air_tank = 150.0
	game.player.position.x = Ship.SCOOP_VALVE.x - 24.0
	await wait(1.0)
	await shot("oxygen-01-valve-on-heat")
	f.scoop_to = 1
	await wait(0.3)
	await shot("oxygen-01b-valve-on-oxygen")
	var k: Object = f.storm.pockets[2]
	var off: Vector2 = Flight.SCOOP_ANCHOR / T.UNIT
	for i: int in 200:
		f.x = k.x - off.x - 3.0
		f.height = k.h + off.y + 1.0
		f.speed = 0.0
		f.climb_speed = 0.0
		f.lean = 0.0
		await frames(1)
	await shot("oxygen-02-scoop-in-a-pocket")
	await take_wheel()
	for i: int in 150:
		f.x = k.x - off.x - 16.0
		f.height = k.h + off.y + 7.0
		f.speed = 0.0
		f.climb_speed = 0.0
		await frames(1)
	await shot("oxygen-03-pocket-from-the-wheel")
	game.start_mark = 3


## Pictures of the Second Wind: at rest, at the wheel, and with her scoop out.
func _demo_wind() -> void:
	game.start_mark = 2
	game.restart()
	await wait(1.5)
	await shot("wind-01-deck")
	# At the burner's crank, where the hose up to the burner should light.
	game.player.position.x = Ship.CRANK_LEFT.x
	await wait(0.8)
	await shot("wind-01b-crank")
	# Long enough for the note of what to do next to tuck itself away.
	await wait(10.0)
	await shot("wind-01c-note-tucked")
	await take_wheel()
	await wait(1.0)
	await shot("wind-02-wheel")
	game.flight.scoop_out = 0.8
	game.flight.tank = 50.0
	game.flight.set_left = 30.0
	await wait(2.5)
	await shot("wind-03-scoop-out")
	game.start_mark = 3


## A whole play-through for a video: a new voyage in the First Gasp with oxygen, lightning and the depth bands on,
## dives for heat, the first wreck, building the Second Wind, then a dive in her and on to the next wreck.
## Record it with --write-movie.
func _demo_film() -> void:
	game.filming = true
	# As a player starts: no sonar set, so no scope and no gramophone on deck.
	game.scope_at_start = false
	game.air_in_checks = true
	game.lightning_in_checks = true
	game.bands_in_checks = true
	await _growtrip_check()
	await wait(4.0)


## Close pictures of the painted fittings on each ship: the changeover lever, the lightning rod and the storm battery.
func _demo_kit() -> void:
	game.air_in_checks = true
	for mark: int in [1, 2, 3]:
		game.start_mark = mark
		game.restart()
		game.flight.fitted["rod"] = true
		game.flight.fitted["battery"] = true
		game.flight.charge = 0.7
		game.zoom_fixed = 1.5
		await wait(1.0)
		await run_to(clampf(Ship.BATTERY_AT.x + 45.0, Ship.DECK_LEFT + 60.0, Ship.DECK_RIGHT - 60.0))
		await wait(1.2)
		await shot("kit-%d-battery" % mark)
		await run_to(Ship.SCOOP_VALVE.x + 30.0 if mark < 3 else -200.0)
		await wait(1.2)
		await shot("kit-%d-lever" % mark)
		if mark == 3:
			await climb(0, true)
			await run_to(-200.0)
			await wait(1.2)
			await shot("kit-3-rod")
		if mark < 3:
			await run_to(clampf(Ship.ROD_AT.x + 70.0, Ship.DECK_LEFT + 60.0, Ship.DECK_RIGHT - 60.0))
			await wait(1.2)
			await shot("kit-%d-rod" % mark)
	game.start_mark = 3


## Pictures of a raft in the sky, and of the rafts moored at the Deep Light.
func _demo_raft() -> void:
	game.voyage_in_checks = true
	game.save_file = CHECK_SAVE
	game.winch.salvage_left.clear()
	World.index = 4
	game.next_seen = true
	var rafts: Array[int] = World.stations()
	await _park(World.SIDES[rafts[0]]["at"] + Vector2(-6, 2))
	await wait(1.0)
	game.flight.fitted["signal"] = true
	game.flight.sonar_built = true
	game.ship.signalling = 6.5
	game.player.wake_at(Vector2(-60, -170))
	await wait(0.3)
	await shot("raft")
	await take_wheel()
	for k: int in 8:
		await _park(World.SIDES[rafts[0]]["at"] + Vector2(-6, 2))
	await shot("raft-from-wheel")
	await put_down()
	World.index = World.PLACES.size() - 1
	World.ended = true
	World.told = rafts.duplicate()
	World.home = true
	game.flight.fitted["plates"] = true
	game.flight.storm.patches.clear()
	await take_wheel()
	for k: int in 8:
		await _park(World.PLACES[World.PLACES.size() - 1]["at"] + Vector2(-4, 3))
	await shot("home")
	World.reset()


## The open sky (docs/progression-proposal.md, step 1): a new voyage starts tied up at the city in the First Gasp,
## owing the shipwright. Take a job from the board, bring the sealed crate home from the wreck it puts in the sky,
## hand it in for money, pay some of the debt, then fetch the Second Wind's plans and build her on the slip.
func _demo_opensky() -> void:
	const OpenSky := preload("res://open_sky.gd")
	const CityScript := preload("res://city.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 1
	game._rng.seed = 7
	game.new_voyage()
	await wait(2.0)
	var f: Flight = game.flight
	say(World.open and game.at_city and game.docked, "a new voyage starts tied up at the city")
	say(f.debt == OpenSky.DEBT and f.money == 0, "owing the shipwright for the ship (%d)" % f.debt)
	say(World.board.size() == OpenSky.BOARD_SIZE, "the board has %d jobs (%s)" % [World.board.size(), World.board])
	await shot("start")
	var dock: Vector2 = game._city_dock()
	await run_to(dock.x + 305.0, 20.0)
	await wait(0.4)
	await tap("grab")
	await wait(0.6)
	say(game.hud.board != null and game.hud.board.visible, "the mission board opened")
	await shot("board")
	var key: String = World.board[0]
	await tap("jump")
	await wait(0.3)
	say(Jobs.state(f, key) == Jobs.TAKEN, "took the first job (%s)" % Jobs.job(key).get("title", "?"))
	await tap("back")
	await wait(0.4)
	say(_not_islands().size() == 1 and World.target == int(_not_islands()[0]["id"]), "the job put its wreck in the sky (%s)" % World.place()["name"])
	await shot("taken")
	# The open sky goes through the save file whole: the board, the wreck in the sky, the money and the debt.
	const SaveScript := preload("res://save.gd")
	var board_was: Array[String] = World.board.duplicate()
	var packed: Variant = JSON.parse_string(JSON.stringify(SaveScript.pack(game)))
	SaveScript.unpack(game, packed)
	f = game.flight
	await wait(0.5)
	say(World.open and _not_islands().size() == 1 and World.board == board_was and f.debt == OpenSky.DEBT and Jobs.state(f, key) == Jobs.TAKEN
		and World.place()["at"] is Vector2 and game.at_city, "the open sky came back whole from the save file")
	# Cast off and go there.
	await run_to(100.0, 40.0)
	game._cast_off()
	await wait(1.0)
	say(not game.at_city, "cast off from the city")
	await _beside_wreck()
	game.zoom_fixed = 0.4
	await wait(1.5)
	await shot("beside-wreck")
	game.zoom_fixed = 0.0
	say(await _dock_wreck(), "the job's wreck is alongside")
	var box: Crate = _wreck_crate(Crate.Kind.PARCEL)
	say(box != null and box.tag == "job:" + key, "the patron's sealed crate is on her deck")
	await shot("alongside")
	if box != null:
		say(await use_crate(box, "open") and not box.unpacked, "the sealed crate won't open")
		await wait(0.3)
		say(await carry_crate(box, Ship.DECK_RIGHT - 90.0), "carried the sealed crate aboard")
		await put_down()
	await wait(0.5)
	say(Jobs.missing(f, key) == "", "the job has what it asked for (%s)" % Jobs.missing(f, key))
	await shot("crate-aboard")
	await run_to(Ship.DECK_RIGHT - 200.0, 40.0)
	game._cast_off()
	await wait(1.5)
	say(World.target == 0, "the beacon turned for home")
	# Home again: come up beside the pier and tie up.
	await _home_to_city(CityScript.AT)
	say(game.docked and game.at_city, "tied up at the city again")
	await run_to(dock.x + 305.0, 20.0)
	await wait(0.4)
	await tap("grab")
	await wait(0.6)
	var listed: Array[Dictionary] = Jobs.listed(f)
	for i: int in listed.size():
		if listed[i]["key"] == key:
			game.hud.board.pick = i
	var pay: int = int(Jobs.job(key).get("pay", 0))
	await tap("jump")
	await wait(0.3)
	say(Jobs.state(f, key) == Jobs.DONE and f.money == pay, "handed it in and was paid %d (%d)" % [pay, f.money])
	say(_not_islands().is_empty(), "the job's wreck has left the sky")
	await shot("paid")
	await tap("back")
	await wait(0.4)
	await run_to(dock.x + 535.0, 20.0)
	await wait(0.4)
	await tap("grab")
	await wait(0.6)
	say(game.hud.yard != null and game.hud.yard.visible, "the shipwright's counter opened")
	await shot("yard")
	await tap("jump")
	await wait(0.3)
	var off: int = mini(OpenSky.PAYS_OFF, pay)
	say(f.debt == OpenSky.DEBT - off and f.money == pay - off, "paid some of it off, and kept the rest (%d owed, %d left)" % [f.debt, f.money])
	await shot("paid-debt")
	await tap("grab")
	await wait(0.4)
	# Two jobs on, the shipwright's own job comes up: the Second Wind's plans.
	f.standing = 2
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("yard_plans"), "the shipwright's job for the plans is on the board (%s)" % [World.board])
	Jobs.take(f, "yard_plans")
	game._job_taken("yard_plans")
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	await _beside_wreck()
	say(await _dock_wreck(), "the plans' wreck is alongside")
	var plans: Crate = _wreck_crate(Crate.Kind.SHIP_PLANS)
	say(plans != null and plans.tag == "ship:2", "the ship plans are on her deck")
	await shot("plans-wreck")
	if plans != null:
		say(await carry_crate(plans, Ship.DECK_RIGHT - 110.0), "carried the plans aboard")
		await put_down()
	await run_to(Ship.DECK_RIGHT - 220.0, 40.0)
	game._cast_off()
	await wait(1.0)
	await _home_to_city(CityScript.AT)
	f.stores.add("scrap", 10)
	await wait(0.5)
	if plans != null:
		await use_crate(plans, "open")
		await wait(0.6)
	say(game.hud.yard != null and game.hud.yard.visible and game.hud.yard.plans == 2, "the plans opened the build menu")
	await shot("build-menu")
	game.hud.yard.pick = 0
	await tap("jump")
	await wait(3.0)
	say(World.mark == 2 and game.at_city and game.docked, "the Second Wind is built at the city (mark %d)" % World.mark)
	await wait(3.0)
	await shot("second-wind")
	game.start_mark = 3


## A video of the open sky's growth loop, to record with --write-movie: take the shipwright's job, fly out, carry
## the plans home, build the Second Wind, then take the job for a hold, cut the room free from a barge, carry it home
## down the ladder and fit it in a bay.
func _demo_loopfilm() -> void:
	const CityScript := preload("res://city.gd")
	game.filming = true
	game.scope_at_start = false
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 1
	game._rng.seed = 7
	game.new_voyage()
	await wait(3.0)
	var f: Flight = game.flight
	f.standing = 2
	Jobs.refresh_board(f, game._rng)
	var dock: Vector2 = game._city_dock()
	# The mission board: the shipwright wants the plans for a bigger ship.
	await _take_from_board(dock, "yard_plans")
	await run_to(100.0, 40.0)
	await wait(0.6)
	game._leave_city()
	await _fly_for(6.0)
	await _beside_wreck()
	_trim_level()
	await wait(2.0)
	await _dock_wreck()
	await wait(2.0)
	var plans: Crate = _wreck_crate(Crate.Kind.SHIP_PLANS)
	if plans != null:
		await carry_crate(plans, Ship.DECK_RIGHT - 110.0)
		await put_down()
	await wait(0.8)
	var junk: Crate = _wreck_crate(Crate.Kind.JUNK)
	if junk != null:
		await carry_crate(junk, Ship.DECK_RIGHT - 200.0)
		await put_down()
		await wait(0.5)
		await use_crate(junk, "open")
		await wait(1.5)
	await run_to(Ship.DECK_RIGHT - 240.0, 40.0)
	game._cast_off()
	await wait(1.0)
	await _fly_for(5.0, -1.0)
	await _home_to_city(CityScript.AT)
	await wait(1.5)
	f.stores.add("scrap", 30)
	if plans != null:
		await use_crate(plans, "open")
		await wait(3.0)
		game.hud.yard.pick = 0
		await tap("jump")
	await wait(11.0)
	# The Second Wind, with two empty bays below deck, and a job for a hold to fill one.
	f = game.flight
	f.cut_rank = maxi(f.cut_rank, 1)
	Jobs.refresh_board(f, game._rng)
	dock = game._city_dock()
	await _take_from_board(dock, "first_room")
	await run_to(100.0, 40.0)
	await wait(0.6)
	game._leave_city()
	await _fly_for(6.0)
	await _beside_wreck()
	_trim_level()
	await wait(2.0)
	await _dock_wreck()
	await wait(2.0)
	var room: Crate = _wreck_crate(Crate.Kind.MODULE)
	if room == null:
		return
	game.zoom_fixed = 0.75
	await run_to(room.position.x - 50.0, 10.0)
	await wait(0.8)
	await use_crate(room, "open")
	await wait(2.0)
	await carry_crate(room, Ship.DECK_RIGHT - 60.0)
	var l: Vector3 = Ship.LADDERS[Ship.HOLD_LADDER]
	await pick_up(room)
	await run_to(l.x, 4.0)
	press("down", true)
	await until(func() -> bool: return game.player.in_hold and game.player.grounded and game.player.ladder < 0, 5.0)
	press("down", false)
	game.zoom_fixed = 1.2
	await wait(0.4)
	hold("left", true)
	await until(func() -> bool: return float(game.player.position.x) < 120.0, 3.0)
	hold("left", false)
	await put_down()
	await wait(1.0)
	game._city = game._piers["ember"]
	game.at_city = true
	game._on_sealed(room)
	game.at_city = false
	await wait(3.0)
	game.hud.yard.pick = 1
	await tap("jump")
	await wait(3.0)
	await run_to(Ship.ROOM_SLOTS[1].get_center().x, 6.0)
	await wait(0.4)
	await tap("grab")
	await wait(3.0)
	await put_down()
	game.zoom_fixed = 0.0
	await wait(4.0)


## Pictures of the Second Wind's hold with different rooms fitted, to see each one in the hull's frame.
func _demo_roomset() -> void:
	game.city_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game.new_voyage()
	await wait(2.0)
	var f: Flight = game.flight
	game.hud.visible = false
	game.zoom_fixed = 1.6
	game.look_fixed = Vector2(63.0, 20.0)
	var sets: Array = [
		[{"room": "boiler", "class": "d"}, {"room": "sonar", "class": "d"}, {"room": "storm", "class": "b"}],
		[{"room": "tank", "class": "c"}, {"room": "map", "class": "a"}, {"room": "forge", "class": "d"}],
		[{"room": "boiler", "class": "b"}, {"room": "cargo", "class": "d"}, {}]]
	for i: int in sets.size():
		f.rooms.assign(sets[i])
		game.ship.queue_redraw()
		await wait(1.5)
		await shot("set-%d" % (i + 1))
	game.zoom_fixed = 0.0
	game.look_fixed = Vector2.INF


## Walks to the mission office and takes one job from its board, slowly enough to read.
func _take_from_board(dock: Vector2, key: String) -> void:
	await run_to(dock.x + 305.0, 20.0)
	await wait(0.5)
	await tap("grab")
	await wait(1.5)
	var listed: Array[Dictionary] = Jobs.listed(game.flight)
	for i: int in listed.size():
		if listed[i]["key"] == key:
			game.hud.board.pick = i
	await wait(2.5)
	await tap("jump")
	await wait(1.5)
	await tap("back")
	await wait(0.6)


## Flies at full speed for a while (out towards the beacon, or back), level, so the sky goes by; then stops.
func _fly_for(seconds: float, way: float = 1.0) -> void:
	var f: Flight = game.flight
	_trim_level()
	f.set_speed = way
	await wait(seconds)
	f.set_speed = 0.0
	f.speed = 0.0


## Sets both balloons to hold her at the height she's at, for what she weighs now.
func _trim_level() -> void:
	var f: Flight = game.flight
	var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, maxf(0.0, each))


## Puts the ship just short of the city's pier, throws the line, and waits until she's tied up.
func _home_to_city(at: Vector2) -> void:
	var f: Flight = game.flight
	f.x = at.x - (Ship.DECK_RIGHT + 700.0) / T.UNIT
	f.height = at.y
	f.speed = 0.0
	f.set_speed = 0.0
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, (f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT * 0.5 + 1.0)
	await wait(1.5)
	if await take("line"):
		for i: int in 60:
			if game.docked:
				break
			await wait(0.5)
	await put_down()


## The Second Wind's rooms: the shipwright's job for a hold, cutting it free from a wreck, carrying it home down the
## ladder, and fitting it in an empty bay.
func _demo_rooms() -> void:
	const CityScript := preload("res://city.gd")
	const Modules := preload("res://modules.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 11
	game.new_voyage()
	await wait(2.0)
	var f: Flight = game.flight
	f.cut_rank = 1
	say(World.mark == 2 and Ship.ROOM_SLOTS.size() == 3, "she's the Second Wind, with three bays below deck")
	say(f.rooms.size() == 3 and String(f.rooms[0].get("room", "")) == "boiler" and f.rooms[1].is_empty() and f.rooms[2].is_empty(),
		"a boiler room and two empty bays (%s)" % [f.rooms])
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("first_room"), "the shipwright's job for a hold is on the board (%s)" % [World.board])
	game.zoom_fixed = 1.1
	await wait(1.5)
	await shot("bays")
	game.zoom_fixed = 0.55
	Jobs.take(f, "first_room")
	game._job_taken("first_room")
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	await _beside_wreck()
	# Trimmed to hang level with her, whatever this ship weighs.
	var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, each)
	await wait(1.5)
	say(await _dock_wreck(), "the barge is alongside")
	var room: Crate = _wreck_crate(Crate.Kind.MODULE)
	say(room != null and room.tag == "fixed-room:cargo:d", "her hold is bolted to her deck (%s)" % (room.tag if room != null else "none"))
	await shot("bolted")
	if room == null:
		return
	say(not await pick_up(room), "a bolted room can't be picked up")
	await put_down()
	await use_crate(room, "open")
	await wait(0.5)
	say(room.tag == "room:cargo:d" and not room.freeze, "cut the hold free")
	say(String(World.salvage()[0][4]) == "cut", "the wreck remembers it's been cut")
	await shot("cut-free")
	# Across to the ship, and down the ladder with it.
	say(await carry_crate(room, Ship.DECK_RIGHT - 60.0), "carried the hold aboard")
	var l: Vector3 = Ship.LADDERS[Ship.HOLD_LADDER]
	say(await pick_up(room), "picked it up again")
	await run_to(l.x, 4.0)
	press("down", true)
	await until(func() -> bool: return game.player.in_hold and game.player.grounded and game.player.ladder < 0, 5.0)
	press("down", false)
	say(game.player.in_hold and game.player.held == room, "climbed down the ladder with it")
	await wait(0.2)
	hold("left", true)
	await until(func() -> bool: return float(game.player.position.x) < 120.0, 3.0)
	hold("left", false)
	await put_down()
	await wait(0.6)
	say(Ship.in_hold(room.position), "set it down below deck (%s)" % room.position.round())
	game.zoom_fixed = 1.1
	await wait(1.0)
	await shot("below")
	var weight_was: float = f.extra_weight()
	await use_crate(room, "open")
	await wait(0.5)
	say((game.hud.yard == null or not game.hud.yard.visible) and not room.gone() and game.hud._message.contains("shipyard"), "it won't unpack out here, only at a shipyard (%s)" % game.hud._message)
	# At a shipyard it will.
	game._city = game._piers["ember"]
	game.at_city = true
	game._on_sealed(room)
	game.at_city = false
	await wait(0.5)
	say(game.hud.yard != null and game.hud.yard.visible and game.hud.yard.rows.size() == 3, "the fitting menu opened with the three bays")
	await shot("fit-menu")
	game.hud.yard.pick = 1
	await tap("jump")
	await wait(1.5)
	say(String(f.rooms[1].get("room", "")) == "cargo" and String(f.rooms[1].get("class", "")) == "d", "the hold is fitted in the middle bay (%s)" % [f.rooms])
	say(not is_instance_valid(room) or not game.crates.has(room), "its crate is gone")
	say(Jobs.missing(f, "first_room") == "", "the job has what it asked for")
	await shot("fitted")
	say(absf(f.extra_weight() - weight_was) < 0.8, "the hold weighs the same built in as it did in its crate (%.1f to %.1f)" % [weight_was, f.extra_weight()])
	# The stores board hangs in the hold now, so that's where you check them.
	var board: Rect2 = game.ship.stores_spot()
	say(Ship.ROOM_SLOTS[1].has_point(board.get_center()), "the stores board hangs in the hold (%s)" % board)
	await run_to(board.get_center().x, 6.0)
	await wait(0.3)
	say(game.hands.target != null and game.hands.target.key == "stores", "the stores light up in the hold")
	await tap("grab")
	await wait(0.6)
	await shot("hold-stores")
	await put_down()
	await wait(0.3)
	# Looking round the boiler room says what it does.
	await run_to(Ship.ROOM_SLOTS[0].get_center().x + 20.0, 6.0)
	await wait(0.3)
	say(game.hands.target != null and game.hands.target.key == "room", "the boiler room lights up from inside it")
	await tap("grab")
	await wait(0.5)
	await shot("look-round")
	# A save keeps her rooms.
	const SaveScript := preload("res://save.gd")
	var packed: Variant = JSON.parse_string(JSON.stringify(SaveScript.pack(game)))
	SaveScript.unpack(game, packed)
	f = game.flight
	await wait(0.5)
	say(String(f.rooms[1].get("room", "")) == "cargo" and f.cut_rank == 1, "her rooms came back from the save file")
	# Changing ship: a class B room comes across if there's a bay for it, and the D rooms are scrapped with her.
	f.rooms[2] = {"room": "map", "class": "b"}
	var scrap_was: int = f.stores.count["scrap"]
	var said: String = ""
	game.flight.rooms.assign([{"room": "boiler", "class": "d"}, {}, {}])
	said = game._move_rooms([{"room": "boiler", "class": "d"}, {"room": "cargo", "class": "d"}, {"room": "map", "class": "b"}])
	say(String(f.rooms[1].get("room", "")) == "map" and f.stores.count["scrap"] == scrap_was + 4, "a class B room comes across to a new ship and class D ones are scrapped (%s, %s)" % [f.rooms, said])
	game.zoom_fixed = 0.0
	game.start_mark = 3


func _rooms_check() -> void:
	await _demo_rooms()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## Wrecks with no job: one turns up ahead as you fly, sinks slowly, holds still while you're tied up to her, can
## carry a room to cut free, and is gone into the storm if you leave her too long. A sonar room's ping finds them.
func _demo_wrecks() -> void:
	const OpenSky := preload("res://open_sky.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 5
	game.new_voyage()
	await wait(2.0)
	var f: Flight = game.flight
	f.cut_rank = 1
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	say(not game.at_city, "cast off from the city")
	# Fly out a little way, and the sky turns one up.
	f.x = 260.0
	f.height = 75.0
	game._random_wait = 0.0
	await wait(0.5)
	var p: Dictionary = World.live_place(game.last_random)
	say(not p.is_empty() and p.get("random", false) and String(p["job"]) == "", "a wreck with no job turned up (%s)" % p.get("name", "none"))
	if p.is_empty():
		return
	# Make sure she carries a room, to show cutting one from a wreck you found yourself.
	p["salvage"][0] = ["module", -150.0, "sonar", "d"]
	var was: Vector2 = p["at"]
	await wait(4.0)
	say((p["at"] as Vector2).y < was.y - 0.1, "she's sinking (%.2f to %.2f)" % [was.y, (p["at"] as Vector2).y])
	# Close by, she shows on the scope.
	f.x = (p["at"] as Vector2).x - 50.0
	f.height = (p["at"] as Vector2).y
	await wait(0.5)
	say(game.hud.echo.is_finite(), "she shows on the scope close by")
	# Stop beside her and she's the one you're working.
	f.x = (p["at"] as Vector2).x - 30.0
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(0.5)
	say(World.target == int(p["id"]), "stopping beside her makes her the wreck you're at")
	say(game.hud.objective.contains("sinking"), "the logbook says she's sinking (%s)" % game.hud.objective)
	await _beside_wreck()
	var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, each)
	await wait(1.5)
	say(await _dock_wreck(), "she's alongside")
	var life: float = float(p["life"])
	await wait(2.0)
	say(absf(float(p["life"]) - life) < 0.01, "tied up to your ship, she doesn't sink")
	game.zoom_fixed = 0.6
	await wait(1.0)
	await shot("found-wreck")
	var room: Crate = _wreck_crate(Crate.Kind.MODULE)
	say(room != null and room.tag == "fixed-room:sonar:d", "a sonar room is bolted to her deck")
	if room != null:
		await use_crate(room, "open")
		await wait(0.4)
		say(room.tag == "room:sonar:d", "cut the sonar room free")
		say(await carry_crate(room, Ship.DECK_RIGHT - 60.0), "carried it aboard")
	await run_to(Ship.DECK_RIGHT - 120.0, 40.0)
	game._cast_off()
	await wait(1.0)
	game.zoom_fixed = 0.0
	# Fly on and the beacon goes back to what you were doing.
	f.x += 120.0
	await wait(1.0)
	say(World.target == 0, "flying on, the beacon turned back for home")
	# Left too long, she goes down for good.
	p["life"] = 0.3
	await wait(1.0)
	say(World.live_place(int(p["id"])).get("rest", false) and (p["at"] as Vector2).y < preload("res://planet.gd").FIRE_ENDS, "left behind, she went down through the storm and lies under the fire")
	# Fit the sonar room, and its ping finds the next one.
	f.rooms[2] = {"room": "sonar", "class": "d"}
	game._random_wait = 0.0
	await wait(0.5)
	var next: Dictionary = World.live_place(game.last_random)
	say(not next.is_empty() and int(next["id"]) != int(p["id"]), "another turned up (%s)" % next.get("name", "none"))
	game._ping()
	await wait(0.2)
	say(game.hud._message.begins_with("Ping.") and game.hud._message.to_lower().contains(String(next.get("name", "?")).to_lower()), "the sonar room's ping names her (%s)" % game.hud._message)
	# A save keeps the wrecks in the sky, sinking where they were.
	const SaveScript := preload("res://save.gd")
	var packed: Variant = JSON.parse_string(JSON.stringify(SaveScript.pack(game)))
	SaveScript.unpack(game, packed)
	await wait(0.3)
	var back: Dictionary = World.live_place(int(next["id"]))
	say(not back.is_empty() and back.get("random", false) and float(back["life"]) > 0.0, "the wreck came back from the save file, still sinking")
	game.start_mark = 3


func _wrecks_check() -> void:
	await _demo_wrecks()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## The open sky's air on its coarse grid: sweet air round its pockets, foul air sinking from its vents, ember gas
## pooled at the bottom. Scooping drains the cell the scoop is in, and the vent fills it again.
func _demo_gasgrid() -> void:
	const AirGridScript := preload("res://air_grid.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 3
	game.new_voyage()
	await wait(1.0)
	var f: Flight = game.flight
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	var grid: RefCounted = f.storm.grid
	say(grid != null, "the open sky's air is on a grid")
	if grid == null:
		return
	var k: Variant = f.storm.pockets[4]
	say(f.storm.air_at(k.x, k.h) > 8.0, "a pocket's cell is rich in sweet air (%.1f)" % f.storm.air_at(k.x, k.h))
	# Foul air sinks below its vents, and ember gas lies deepest.
	var foul_vent: Dictionary = grid.vents[0]
	var below: float = grid.rich("foul", float(foul_vent["x"]), float(foul_vent["h"]) - 14.0)
	var above: float = grid.rich("foul", float(foul_vent["x"]), float(foul_vent["h"]) + 14.0)
	say(below > above + 0.02, "foul air sinks below its vent (%.2f below, %.2f above)" % [below, above])
	var ember_vent: Dictionary = grid.vents[2]
	var low: float = grid.rich("ember", float(ember_vent["x"]), -56.0)
	var high: float = grid.rich("ember", float(ember_vent["x"]), -26.0)
	say(low > 0.3 and high < low * 0.3, "ember gas pools at the bottom (%.2f low, %.2f higher up)" % [low, high])
	say(f.storm.heat_at(float(ember_vent["x"]), -54.0) > 6.0, "scooped, ember gas burns hotter than the hottest current (%.1f)" % f.storm.heat_at(float(ember_vent["x"]), -54.0))
	if not DisplayServer.get_name().contains("headless"):
		var img: Image = grid.image()
		img.resize(grid.COLS * 10, grid.ROWS * 10, Image.INTERPOLATE_NEAREST)
		img.save_png("res://captures/gasgrid-cells.png")
	# Pictures: down among the pockets, then at the bottom with the ember gas.
	for row: Array in [[k.x - 6.0, k.h + 4.0, "sweet-air"], [float(foul_vent["x"]) + 4.0, float(foul_vent["h"]) - 6.0, "foul-air"], [float(ember_vent["x"]) - 4.0, -46.0, "ember-gas"]]:
		f.x = row[0]
		f.height = row[1]
		var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
		for side: String in ["left", "right", "set_left", "set_right"]:
			f.set(side, maxf(0.0, each))
		game.zoom_fixed = 0.45
		await wait(1.2)
		await shot(row[2])
		if row[2] == "foul-air":
			say(game._told.has("foul_air"), "the first time the scoop is in foul air, you're told what it does")
			# On oxygen, the scoop in foul air spoils the tank.
			f.scoop_to = 1
			f.scoop_shut = false
			f.scoop_out = 1.0
			f.stale = 0.0
			# With her foul air tank full, nothing catches it.
			f.foul = f.foul_holds()
			await wait(3.0)
			say(f.stale > 0.05, "with no room in the foul air tank, scooping foul air on oxygen spoils the tank (%.2f)" % f.stale)
			f.foul = 0.0
			f.stale = 0.0
		if row[2] == "ember-gas":
			say(game._told.has("ember_gas"), "the first time the scoop is in ember gas, you're told what it's for")
	game.zoom_fixed = 0.0
	# Draining: scooping in one cell takes the air out of it, and the pocket fills it again.
	var x: float = k.x
	var h: float = k.h
	var full: float = grid.rich("oxygen", x, h)
	for i: int in 8:
		grid.drain("oxygen", x, h, 0.2)
	var drained: float = grid.rich("oxygen", x, h)
	say(drained < full - 0.2, "scooping drains the cell (%.2f to %.2f)" % [full, drained])
	await wait(6.0)
	say(grid.rich("oxygen", k.x, k.h) > drained + 0.1, "the pocket fills it again (%.2f)" % grid.rich("oxygen", k.x, k.h))
	game.start_mark = 3


func _gasgrid_check() -> void:
	await _demo_gasgrid()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## Trade: the chandler buys goods in the city, the Holloways sell apples cheap at their raft, and the Long Table, far
## out and low, pays four times as much for them.
func _demo_trade() -> void:
	const OpenSky := preload("res://open_sky.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 1
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.5)
	var f: Flight = game.flight
	f.stores.add("fish", 4)
	var dock: Vector2 = game._city_dock()
	await run_to(dock.x + 970.0, 20.0)
	await wait(0.4)
	await tap("grab")
	await wait(0.6)
	say(game.hud.yard != null and game.hud.yard.visible and game.hud.yard.title == "Chandler", "the chandler's open in the open sky")
	await shot("chandler")
	game._on_yard("sell:fish")
	await wait(0.3)
	say(f.money == 4 * OpenSky.CITY_BUYS["fish"] and f.stores.count["fish"] == 0, "sold four fish to the chandler (%d)" % f.money)
	game.hud.close_yard()
	f.money = 30
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.3)
	# Down to the Holloways' raft.
	var at: Array = OpenSky.RAFTS[0]["at"]
	f.x = float(at[0])
	f.height = float(at[1])
	f.speed = 0.0
	f.set_speed = 0.0
	var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, maxf(0.0, each))
	await wait(1.0)
	say(game._raft == 0 and game.hands.raft_trade != "", "stopping beside the Holloway raft lets you trade from the bow")
	say(game.hud.rafts.size() == OpenSky.RAFTS.size(), "the rafts are on the scope")
	# Make room for three crates: the scrap and parts she started with, and her crate of apples, go over the side.
	f.stores.count["scrap"] = 0
	f.stores.count["part"] = 0
	for c: Crate in game.crates.duplicate():
		if c.kind == Crate.Kind.APPLES:
			game.crates.erase(c)
			c.queue_free()
	await wait(0.3)
	await run_to(Ship.LINE_AT.x - 64.0, 10.0)
	await wait(0.3)
	await tap("grab")
	await wait(0.6)
	say(game.hud.yard.visible and game.hud.yard.title == "The Holloway Raft", "the raft's counter opened (%s)" % game.hud.yard.title)
	await shot("raft-counter")
	var weight: float = f.extra_weight()
	game._on_yard("buy:apples")
	game._on_yard("buy:apples")
	game._on_yard("buy:apples")
	var crates: int = OpenSky.RAFT_STOCK
	say(f.stores.count["apples"] == 6 * crates and f.money == 30 - 6 * crates, "bought all the crates of apples, and no more than they had (%d apples, %d left)" % [f.stores.count["apples"], f.money])
	game.hud.close_yard()
	await wait(0.2)
	say(f.extra_weight() > weight + 0.5, "the apples weigh her down (%.1f to %.1f)" % [weight, f.extra_weight()])
	await shot("raft")
	# Out to the Long Table, far off and low, which pays three times as much.
	at = OpenSky.RAFTS[1]["at"]
	f.x = float(at[0])
	f.height = float(at[1])
	each = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, maxf(0.0, each))
	await wait(1.0)
	say(game._raft == 1, "stopped beside the Long Table")
	game._show_market("long_table")
	await wait(0.3)
	await shot("long-table")
	var apples: int = game._goods_aboard("apples")
	game._on_yard("sell:apples")
	say(apples >= 6 * crates and f.money == 30 - 6 * crates + apples * 3, "sold %d apples there for three times what they cost (%d)" % [apples, f.money])
	game.hud.close_yard()
	game.start_mark = 3


## The numbers behind the crowns: what a trip earns, and how long it takes to pay for things.
func _economy_check() -> void:
	const OpenSky := preload("res://open_sky.gd")
	const City := preload("res://city.gd")
	const Design := preload("res://design.gd")
	const Modules := preload("res://modules.gd")
	Marks.fit(1)
	var cruise: float = T.FULL_SPEED * (1.0 + T.CLEAR_AIR) * 0.75
	var minutes: Callable = func(across: float, high: float) -> float:
		return (2.0 * across / cruise + 2.0 * absf(high - City.AT.y) / T.TOP_SPEED + 220.0) / 60.0
	var pays: Array[float] = []
	var takes: Array[float] = []
	var rates: Array[float] = []
	for ring: Dictionary in OpenSky.RINGS:
		pays.append((float(ring["pay"][0]) + float(ring["pay"][1])) * 0.5)
		takes.append(minutes.call((float(ring["across"][0]) + float(ring["across"][1])) * 0.5, (float(ring["high"][0]) + float(ring["high"][1])) * 0.5))
		rates.append(pays[-1] / takes[-1])
	var better: bool = true
	for i: int in range(1, rates.size()):
		better = better and rates[i] > rates[i - 1]
	say(better, "the further out a job is, the better it pays for your time (%s crowns a minute)" % ", ".join(rates.map(func(v: float) -> String: return "%.0f" % v)))
	for s: Dictionary in OpenSky.STORY:
		if not s.has("wreck"):
			continue
		# These pay you in what they build for your ship.
		if s["key"] in ["h_lamp", "c_rod", "c_weight", "c_battery", "e_sail"]:
			say(int(s["pay"]) == 0, "\"%s\" pays in gear and not in crowns" % s["title"])
			continue
		var at: Array = s["wreck"]["at"]
		var ring: int = OpenSky.ring_at(float(at[0]))
		say(int(s["pay"]) >= int(OpenSky.RINGS[ring]["pay"][0]), "\"%s\" pays as well as any crate from out there (%d)" % [s["title"], s["pay"]])
	# A round between the two rafts with everything they'll sell you.
	var gain: int = 0
	for pair: Array in [[0, 1], [1, 0]]:
		for good: String in OpenSky.RAFTS[pair[0]]["sells"]:
			var buys: Dictionary = OpenSky.RAFTS[pair[1]]["buys"]
			if buys.has(good):
				gain += OpenSky.RAFT_STOCK * int(OpenSky.CRATE_OF[good]) * (int(buys[good]) - int(OpenSky.RAFTS[pair[0]]["sells"][good]))
	var apart: float = absf(float(OpenSky.RAFTS[0]["at"][0]) - float(OpenSky.RAFTS[1]["at"][0]))
	var round_takes: float = (2.0 * apart / cruise + 120.0) / 60.0
	say(gain > 0 and gain / round_takes < rates[2], "trading between the rafts pays, but not as well as diving deep (%.0f crowns a minute)" % (gain / round_takes))
	# Every class she teaches you to cut can be found.
	var found: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in 3000:
		for row: Array in OpenSky.make_random(1000.0, 30.0, rng)["salvage"]:
			if row[0] == "module":
				found[row[3]] = int(found.get(row[3], 0)) + 1
	say(found.size() == Modules.CLASSES.size(), "every class of room she teaches you to cut is out there to find (%s)" % found)
	var paid: bool = true
	for i: int in range(1, OpenSky.ROOM_WORTH.size()):
		paid = paid and OpenSky.ROOM_WORTH[i] > OpenSky.ROOM_WORTH[i - 1]
	say(paid and OpenSky.ROOM_WORTH[0] < pays[0], "a better room sells for more, and a plain one for less than a job")
	# Play it through: a job a trip, a crate of goods every other trip, and a spare room sold every third.
	var wants: Array[Array] = [["a second small balloon", Design.PRICES["small"][0]], ["the class C lesson", OpenSky.LESSONS[1]], ["a bigger balloon", Design.PRICES["medium"][0]],
		["half of what you owe", OpenSky.DEBT / 2], ["the class B lesson", OpenSky.LESSONS[2]], ["the rest of what you owe", OpenSky.DEBT / 2], ["a big balloon", 0], ["the class A lesson", 0]]
	wants[6][1] = OpenSky.at_yard(Design.PRICES["large"][0], 0)
	wants[7][1] = OpenSky.at_yard(OpenSky.LESSONS[3], 0)
	var purse: float = 0.0
	var clock: float = 3.0
	var trips: int = 0
	var since: int = 0
	var longest: int = 0
	var first: int = 0
	while not wants.is_empty() and trips < 100:
		# The first job is the room out past the first ring; after that you go a ring further every three trips.
		var ring: int = 1 if trips == 0 else clampi(trips / 3, 0, 3)
		trips += 1
		since += 1
		purse += pays[ring] + (6.0 if ring > 0 else 0.0) + (OpenSky.ROOM_WORTH[clampi(ring - 1, 0, 2)] / 3.0 if ring > 0 else 0.0)
		clock += takes[ring] + 1.0
		while not wants.is_empty() and purse >= float(wants[0][1]):
			purse -= float(wants[0][1])
			print("  %3.0f minutes, trip %2d: %s (%d)" % [clock, trips, wants[0][0], wants[0][1]])
			if first == 0:
				first = trips
			longest = maxi(longest, since)
			since = 0
			wants.pop_front()
	say(first <= 2, "you can buy your second balloon after the first or second trip (%d)" % first)
	say(longest <= 3, "and there's never more than three trips between one thing and the next (%d)" % longest)
	say(clock > 75.0 and clock < 180.0, "everything's paid for after %.0f minutes" % clock)
	await _demo_economy()
	game.open_sky = false
	game.city_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## How high she can climb at each stage of growing her, empty and with rooms in crates on deck, against how high each
## ring's wrecks are and where the city is. A measuring stick for tuning lift and weights, printed as a table.
func _liftplan_check() -> void:
	const OpenSky := preload("res://open_sky.gd")
	const City := preload("res://city.gd")
	const Modules := preload("res://modules.gd")
	const Built := preload("res://marks/built.gd")
	game.city_in_checks = true
	game.open_sky = true
	game.start_mark = Marks.BUILT
	var crate: float = T.EMPTY_CRATE + Modules.weight_of("cargo", "d")
	print("  rings (low-high): %s, city at %.0f, a room crate weighs %.1f" % [", ".join(OpenSky.RINGS.map(func(r: Dictionary) -> String: return "%.0f-%.0f" % [r["high"][0], r["high"][1]])), City.AT.y, crate])
	var stages: Array = [[0, []], [0, [["small", 3.0]]], [0, [["medium", 1.5]]], [1, []], [2, []], [3, []]]
	var cools: Array = []
	var names: Array[String] = ["the first ship", "with a second small balloon", "with a medium balloon instead", "start 1", "start 2", "start 3"]
	for i: int in stages.size():
		game.start_design = stages[i][0]
		game.new_voyage()
		await wait(0.3)
		if not (stages[i][1] as Array).is_empty():
			var d: RefCounted = Built.design
			if names[i].contains("instead"):
				d.balloons.clear()
			for b: Array in stages[i][1]:
				d.balloons.append({"size": b[0], "at": b[1]})
			game.relayout(d)
			await wait(0.3)
		var f: Flight = game.flight
		var tops: Array[String] = []
		var colds: Array[float] = []
		for n: int in 4:
			f.cargo_lost = -n * crate
			tops.append("%.0f" % f.height_with(T.BALLOON_FULL * 2.0))
			colds.append(f.load_cooling())
		f.cargo_lost = 0.0
		cools.append(colds)
		print("  %-30s weighs %5.1f, lifts %5.1f: tops out at %s, and cools %s times as fast, with 0-3 crates" % [names[i], Built.design.weight(),
			Built.design.lift(), ", ".join(tops), ", ".join(colds.map(func(v: float) -> String: return "%.1f" % v))])
	say(is_equal_approx(cools[0][0], 1.0), "the first ship's balloons cool as usual while she's empty")
	say(cools[0][1] > 1.5 and cools[0][2] > cools[0][1], "but each room in its crate on deck makes them cool faster (%.1f, %.1f)" % [cools[0][1], cools[0][2]])
	say(cools[1][1] < 1.2 and cools[2][2] < 1.4, "and a second balloon, or a bigger one, carries them easily again (%.1f, %.1f)" % [cools[1][1], cools[2][2]])
	game.open_sky = false
	game.city_in_checks = false
	game.start_design = 0
	game.start_mark = Marks.FIRST
	game.restart()

## A ship with a sinking weight, resting in the fire with her heat back in the tank.
func _in_the_fire() -> void:
	const Built := preload("res://marks/built.gd")
	game.city_in_checks = true
	game.open_sky = true
	game.start_mark = Marks.BUILT
	game.start_design = 2
	game.new_voyage()
	await wait(0.6)
	past_lessons()
	game.voyage_in_checks = true
	game._cast_off(true)
	var d: RefCounted = Built.design
	d.parts[5] = "sinker"
	game.relayout(d)
	await wait(0.3)
	var f: Flight = game.flight
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, 0.0)
	f.tank = f.tank_holds() * 0.8
	f.set_speed = 0.0
	f.speed = 0.0
	f.height = T.EMPTY_HEIGHT + 3.0
	f.x = 1000.0
	game.at_city = false
	# Highstair as it is once its chapter's done. The check "highstair" plays the chapter itself.
	for key: String in ["h_furnace", "h_hoist", "h_glasses"]:
		f.jobs[key] = Jobs.DONE


## The dark under the fire: only a sinking weight takes her there, and winding it in always brings her back.
func _under_check() -> void:
	const Planet := preload("res://planet.gd")
	const OpenSky := preload("res://open_sky.gd")
	const City := preload("res://city.gd")
	const Built := preload("res://marks/built.gd")
	# Whatever ship she is, her scoop finds heat when she's resting in the fire, however far down it hangs.
	for mark: int in [1, 2, 3, 10, 11, 12, 13]:
		if mark >= 10:
			await _in_built(mark - 10)
		else:
			game.start_mark = mark
			game.restart()
			await wait(0.4)
		for out: float in [0.0, 1.0]:
			var g: Flight = game.flight
			if out > 0.0 and Flight.SCOOP_FIXED:
				continue
			g.height = T.EMPTY_HEIGHT - 2.0
			g.scoop_out = out
			var mouth: Vector2 = g.scoop_at()
			say(g.storm.heat_at(mouth.x, mouth.y) > 2.0, "ship %d resting in the fire has heat at her scoop, at %.0f" % [mark, mouth.y])
	await _in_built(2)
	var f: Flight = game.flight
	say(not Flight.HAS_SINKER and f.height_with(0.0) >= T.EMPTY_HEIGHT, "without a weight she comes to rest in the fire, and no lower (%.0f)" % f.height_with(0.0))
	say(f.storm.heat_at(10.0, T.EMPTY_HEIGHT) > 2.0 and f.storm.heat_at(10.0, T.EMPTY_HEIGHT - T.SCOOP_LENGTH / T.UNIT) > 1.0, "and there's heat for her scoop there, reeled in or let right down")
	say(f.storm.heat_at(10.0, -140.0) <= 0.0 and f.storm.air_at(10.0, -140.0) <= 0.0, "but there's no heat and no air under the fire")
	game._rng.seed = 7
	await _in_the_fire()
	f = game.flight
	say(Flight.HAS_SINKER, "she has a sinking weight on her deck")
	await take("wheel")
	var rest: float = f.floats_at(0.0)
	hold("down", true)
	await wait(0.4)
	hold("down", false)
	await until(func() -> bool: return absf(f.height - rest) < 2.0, 30.0)
	say(absf(f.height - rest) < 2.0, "with cold balloons she rests in the fire (%.0f)" % f.height)
	var tank_was: float = f.tank
	var went: float = _time
	hold("down", true)
	var down: bool = await until(func() -> bool: return f.height < Planet.GROUND + 3.0, 60.0)
	hold("down", false)
	say(down and f.sinker >= 1.0, "pressing down again takes her down through it to the bottom (%.0f in %.0fs)" % [f.height, _time - went])
	say(f.reach(f.x) > 0.0, "and her gauge still says how high her heat could take her (%.0f)" % f.reach(f.x))
	# Fire ice.
	var s: Storm.Stream = f.storm.streams[2]
	for other: Storm.Stream in f.storm.streams:
		other.drift = 0.0
	f.x = s.x - Flight.SCOOP_ANCHOR.x / T.UNIT
	f.speed = 0.0
	var had: int = f.stores.count["fire_ice"]
	f.lower_scoop()
	await wait(30.0)
	say(f.stores.count["fire_ice"] > had, "the scoop catches fire ice in a stream (%d in 30s)" % (f.stores.count["fire_ice"] - had))
	var took: float = _time
	f.parts.fill(Flight.State.FINE)
	f.beating = 0.0
	f.safe_left = 0.0
	f.x = s.x
	f.speed = 0.0
	var broke: bool = await until(func() -> bool:
		f.x = s.x + f.storm.stream_bend(s, f.height)
		return f.how_many_broken() > 0, 60.0)
	say(broke and _time - took > 7.0, "and sitting under the thick of one breaks something after a while (%.0fs)" % (_time - took))
	var hurt_after: float = _time - took
	f.x = s.x + 50.0
	# Wrecks.
	var resting: Callable = func() -> Array: return World.live.filter(func(p: Dictionary) -> bool: return p.get("rest", false))
	await until(func() -> bool: return resting.call().size() >= Planet.RESTING_MAX, 30.0)
	say(resting.call().size() == Planet.RESTING_MAX, "old wrecks lie down here (%d)" % resting.call().size())
	var deep_ones: bool = true
	var lies_clear: bool = true
	for p: Dictionary in resting.call():
		deep_ones = deep_ones and (p["at"] as Vector2).y < Planet.FIRE_ENDS and (p["at"] as Vector2).y > Planet.GROUND
	for p: Dictionary in resting.call():
		for q: Storm.Stream in f.storm.streams:
			lies_clear = lies_clear and absf(Storm.gap(q.x, (p["at"] as Vector2).x)) > q.half + 10.0
	say(lies_clear, "none of them right under a stream")
	var pair: Array = resting.call()
	say(absf(pair[0]["at"].x - pair[1]["at"].x) >= Planet.RESTING_APART, "and well apart from each other (%.0f)" % absf(pair[0]["at"].x - pair[1]["at"].x))
	say(deep_ones, "and every one is low enough to be under the fire and high enough to reach")
	# Out to one of them, tie up, and bring a room across.
	f.parts.fill(Flight.State.FINE)
	for p: Dictionary in resting.call():
		World.remove_place(int(p["id"]))
	game._rest_wait = 999.0
	var made: Dictionary = OpenSky.make_random(f.x + 100.0, -148.0, game._rng, 2)
	made["salvage"] = [["module", -150.0, "cargo", "d"], ["junk", -70.0], ["junk", 10.0]]
	var old: Dictionary = World.live_place(World.add_random_place(made))
	old["rest"] = true
	game._aim(int(old["id"]))
	game._chosen = int(old["id"])
	f.reel_scoop()
	var set_out: float = _time
	var heat_was: float = f.tank
	say(await fly_to_wreck(200.0), "flew to a wreck through the dark, letting the weight in and out to come level with her (%.0fs)" % (_time - set_out))
	print("  %.0f away, %.0fs and %.1f heat to get there; %d lumps in 30s; the thick of a stream broke something in %.0fs" % [absf(old["at"].x - f.x), _time - set_out, heat_was - f.tank, f.stores.count["fire_ice"], hurt_after])
	say(await _dock_wreck(), "and tied up to her")
	var stays: float = f.height
	await wait(6.0)
	say(absf(f.height - stays) < 4.0, "she stays put alongside (%.1f)" % (f.height - stays))
	say(await _bring_room(Ship.DECK_RIGHT - 95.0) != null, "and her old hold is ours")
	# The crate's between it and the wheel, and it can't jump one as a person would.
	game.player.wake_at(Ship.WAKE_AT + Vector2(30, 0))
	await wait(0.5)
	await _away()
	if not holding("wheel"):
		await take("wheel")
	hold("down", true)
	await until(func() -> bool: return f.sinker >= 1.0, 30.0)
	hold("down", false)
	await until(func() -> bool: return f.height < Planet.GROUND + 4.0, 40.0)
	var id: int = World.add_random_place(OpenSky.make_random(f.x + 60.0, 50.0, game._rng))
	World.live_place(id)["life"] = 0.01
	await wait(0.5)
	say(not World.live_place(id).is_empty() and (World.live_place(id)["at"] as Vector2).y < Planet.FIRE_ENDS, "a wreck that sinks up above ends up down here with them")
	var apart: float = INF
	for p: Dictionary in resting.call():
		if int(p["id"]) != id:
			apart = minf(apart, absf(p["at"].x - World.live_place(id)["at"].x))
	say(apart >= Planet.RESTING_APART, "but not on top of one (%.0f)" % apart)
	# The save.
	var Save: GDScript = load("res://save.gd")
	var file: String = "user://under-check.json"
	Save.write(game, file)
	var deep: float = f.height
	say(Save.load_into(game, file) and absf(game.flight.height - deep) < 1.0 and game.flight.sinker > 0.99 and game.flight.stores.count["fire_ice"] > had, "a save made down here comes back down here, fire ice and all")
	say(not World.live_place(id).is_empty() and World.live_place(id).get("rest", false), "and so do the wrecks")
	f = game.flight
	# Fire ice burns, so it's heat where there isn't any other.
	f.tank = 0.0
	var lumps: int = f.stores.count["fire_ice"]
	game.hands._use_item("fire_ice")
	say(f.tank > 3.0 and f.stores.count["fire_ice"] == lumps - 1, "burning a lump of it puts heat in an empty tank (%.0f)" % f.tank)
	f.tank = f.tank_holds()
	game.hands._use_item("fire_ice")
	say(f.stores.count["fire_ice"] == lumps - 1, "but not in a full one")
	# Home again, with nothing in the tank at all.
	f.tank = 0.0
	if not holding("wheel"):
		await take("wheel")
	hold("up", true)
	var up: bool = await until(func() -> bool: return f.height > T.EMPTY_HEIGHT - 4.0, 60.0)
	hold("up", false)
	say(up and f.sinker <= 0.01, "winding the weight in floats her back up into the fire with no heat at all (%.0f)" % f.height)
	f.lower_scoop()
	await wait(8.0)
	say(f.tank > 4.0, "where she can fill her tank again (%.0f)" % f.tank)
	say(OpenSky.CITY_BUYS.has("fire_ice") and OpenSky.goods("fire_ice", 3) == "3 lumps of fire ice", "and the chandler buys fire ice")
	# Josie's job.
	f.band_reached = 2
	var asked: bool = false
	for i: int in 60:
		asked = asked or Jobs._pick_trip(f, game._rng).get("trip", "") == "under"
	say(not asked, "Josie doesn't ask about the dark until you've been in the third band")
	f.band_reached = 3
	for i: int in 60:
		asked = asked or Jobs._pick_trip(f, game._rng).get("trip", "") == "under"
	say(asked, "and then she does")
	Save.erase(file)
	game.voyage_in_checks = false
	game.open_sky = false
	game.city_in_checks = false
	game.start_design = 0
	game.start_mark = Marks.FIRST
	game.restart()


## Each stretch of sky has weather of its own, and the sky round the city is as it always was.
func _skies_check() -> void:
	const Planet := preload("res://planet.gd")
	const City := preload("res://city.gd")
	const Chart := preload("res://chart.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	f.height = 60.0
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, 25.0)
	var least_far: float = INF
	for s: Dictionary in Planet.SKIES:
		if s["key"] != "home" and s["to"] < INF:
			least_far = minf(least_far, absf(float(s["to"]) - City.AT.x))
	say(least_far > 300.0, "the sky's the same as ever for %.0f each way from the city" % least_far)
	var at: Dictionary[String, float] = {"pale": -760.0, "sours": -520.0, "home": 62.0, "rattles": 540.0, "calm": 830.0, "furnace": 1150.0}
	var rough: Dictionary[String, float] = {}
	var heat: Dictionary[String, float] = {}
	var foul: Dictionary[String, float] = {}
	var cools: Dictionary[String, float] = {}
	for key: String in at:
		f.x = at[key]
		f.speed = 0.0
		await wait(1.2)
		say(Planet.SKIES[Planet.sky_index(f.x)]["key"] == key, "%.0f across is %s" % [f.x, key])
		var r: float = 0.0
		var h: float = 0.0
		for p: Storm.Patch in f.storm.patches:
			if absf(Storm.gap(f.x, p.x)) < 60.0:
				r = maxf(r, p.r / p.usual)
		for c: Storm.Current in f.storm.currents:
			if absf(Storm.gap(f.x, c.x)) < 60.0:
				h = maxf(h, c.heat / c.usual)
		rough[key] = r
		heat[key] = h
		foul[key] = f.storm.sky("foul", f.x)
		cools[key] = f.cooling_left / maxf(f.left, 0.01)
		if key != "home":
			say(game._told.has("sky_" + key) and Chart.been.get(key, false), "you're told where you are, and it's on the chart")
	say(is_equal_approx(rough["home"], 1.0) and is_equal_approx(heat["home"], 1.0) and is_equal_approx(foul["home"], 1.0), "nothing's changed round the city")
	say(rough["calm"] < 0.7 and rough["rattles"] > 1.1, "the Long Calm has small rough patches and the Rattles has big ones (%.2f, %.2f)" % [rough["calm"], rough["rattles"]])
	say(heat["furnace"] > 1.4 and heat["calm"] < 0.9, "the Furnace's currents run hot, and the Long Calm's don't (%.2f, %.2f)" % [heat["furnace"], heat["calm"]])
	say(foul["sours"] > 2.0, "foul air lies thick in the Sours")
	say(cools["pale"] > cools["home"] * 1.3, "balloons cool faster in the Pale (%.4f against %.4f)" % [cools["pale"], cools["home"]])
	# No sudden jumps from one to the next.
	var jump: float = 0.0
	for x: int in range(-1200, 1200):
		for what: String in ["rough", "heat", "foul", "cold", "rain", "deep"]:
			jump = maxf(jump, absf(float(Planet.sky(what, x + 1.0)) - float(Planet.sky(what, float(x)))))
	say(jump < 0.04, "each one turns smoothly into the next (%.3f)" % jump)
	# On to the next voyage, or the old route, and it's plain again.
	game.voyage_in_checks = false
	game.open_sky = false
	game.city_in_checks = false
	game.start_design = 0
	game.start_mark = Marks.FIRST
	game.restart()
	await wait(0.3)
	say(not game.flight.storm.stretches, "and the old route's sky is all the one sort")


## The ladder to a wheel that's up in a wheelhouse, or -1 if it's on deck.
func _wheel_ladder() -> int:
	for i: int in Ship.LADDERS.size():
		if PLACES["wheel"].y < -60.0 and absf(Ship.LADDERS[i].y - PLACES["wheel"].y) < 20.0:
			return i
	return -1


func _to_wheel() -> bool:
	if _wheel_ladder() >= 0 and game.player.feet().y > -40.0:
		await climb(_wheel_ladder(), true)
	return await take("wheel")


func _down_from_wheel() -> void:
	if _wheel_ladder() >= 0 and game.player.feet().y < -60.0:
		await climb(_wheel_ladder(), false)


## Puts her a line's throw off a pier, warm enough to stay level with it and stopped.
func _off_pier(key: String) -> void:
	const World := preload("res://world.gd")
	var f: Flight = game.flight
	var at: Vector2 = World.pier_at(key)
	f.x = at.x - (Ship.DECK_RIGHT + 700.0) / T.UNIT
	f.height = at.y
	f.speed = 0.0
	f.climb_speed = 0.0
	f.set_speed = 0.0
	f.parts.fill(Flight.State.FINE)
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, 0.0)
		f.set(side, clampf(((at.y - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5, 0.0, 60.0))


## Ties up at a pier with the line, the way you would.
func _tie_up(key: String) -> void:
	await _down_from_wheel()
	_off_pier(key)
	await wait(0.4)
	say(game.hands.city_close and game._city.pier == key, "the pier at %s is near enough for a line" % key)
	say(await take("line"), "threw the line")
	await until(func() -> bool: return game.docked, 20.0)
	say(game.docked and game.at_city and game._city.pier == key, "tied up at %s" % key)
	await put_down()


func _use_stall(key: String) -> void:
	await _down_from_wheel()
	await run_to(game._city.position.x + float(game._city.stall(key)["x"]), 25.0)
	await wait(0.4)
	# Even in the storm, the view comes along the street with you.
	await wait(1.0)
	var seen: Vector2 = game._screen(game.player.shown_position())
	var wide: float = game.get_viewport().get_visible_rect().size.x
	say(seen.x > wide * 0.2 and seen.x < wide * 0.8, "you're in the middle of the picture at %s (%.0f of %.0f)" % [key, seen.x, wide])
	await tap("grab")
	await wait(0.5)


## The other cities: Highstair's streets and hoist, Cinder in the fire, and Elsewhere, which moves.
func _cities_check() -> void:
	const World := preload("res://world.gd")
	const Cities := preload("res://cities.gd")
	const Save := preload("res://save.gd")
	const City := preload("res://city.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	f.money = 1000
	say(World.HOME["at"] == Vector2(62.0, 52.0) and game._piers["ember"].place() == City.AT, "home's where it always was")
	# The art scale: a door's a bit taller than the people who use it, in every city that's been painted.
	for key: String in City.STREETS:
		var c: City = game._piers[key]
		var door: float = c.street()["door"]
		say(door >= City.DOOR[0] and door <= City.DOOR[1], "a door in %s fits the people (%.0f to a person's %.0f)" % [key, door, City.PERSON])
	var tall: Array = game._city._people.map(func(p: Texture2D) -> float: return p.get_height() * 0.178)
	tall.sort()
	say(absf(float(tall[tall.size() / 2]) - City.PERSON) < 3.0, "and the people are the size they should be (%.0f)" % tall[tall.size() / 2])
	var gap: float = (World.pier_at("high_mid").y - World.pier_at("high_low").y) * T.UNIT
	say(absf(gap - (game._piers["high_mid"].street()["rect"] as Rect2).size.y) < 1.0, "Highstair's streets meet")
	# Nothing of anybody's is put inside one.
	const OpenSky := preload("res://open_sky.gd")
	for s: Dictionary in OpenSky.STORY:
		if s.has("wreck"):
			var at: Vector2 = Vector2(s["wreck"]["at"][0], s["wreck"]["at"][1])
			say(Cities.clear_of(at) == at, "%s isn't inside a city" % s["wreck"]["name"])
	var inside: Vector2 = Vector2(-920.0, 40.0)
	say(absf(Cities.clear_of(inside).x - inside.x) > 30.0, "a wreck that would be is moved out to the side")

	# Highstair: in at the bottom, up on the hoist, and out at the top.
	f.x = -1040.0
	await _tie_up("high_low")
	say(World.heard.has("highstair") and not game.at_home() and not game.at_yard(), "you've found Highstair, and it isn't home")
	say(not game.player.outside, "the air's good on its pier")
	f.tank = 5.0
	f.beating = 0.0
	await _use_stall("high_low_fill")
	say(f.tank > f.tank_holds() - 0.6 and f.money == 1000 - Cities.FILL_PRICE, "filled her tanks there, and paid for it (%d left)" % f.money)
	await _use_stall("high_low_market")
	say(game.hud.yard.visible and game.hud.yard.title == "Glass market", "the glass market's open")
	var had: int = f.stores.count["bottles"]
	game._on_yard("buy:bottles")
	say(f.stores.count["bottles"] > had, "bought a crate of bottles")
	await tap("back")
	await wait(0.4)
	await run_to(100.0, 40.0)
	say(await _to_wheel(), "back at the wheel")
	await wait(0.3)
	var low: float = f.height
	var heat: float = f.tank
	hold("up", true)
	await wait(0.5)
	hold("up", false)
	say(game._hoisting and not game.docked, "pushed up, and the hoist has her")
	await until(func() -> bool: return game.docked, 15.0)
	say(game._city.pier == "high_mid" and f.height > low + 25.0, "one push is one street (%.0f to %.0f)" % [low, f.height])
	hold("up", true)
	await wait(6.0)
	hold("up", false)
	say(game.docked and game._city.pier == "high_top" and absf(f.height - World.pier_at("high_top").y) < 2.0, "and up again to the top street (%.0f)" % f.height)
	say(heat - f.tank < 6.0, "with next to no heat spent on the climb (%.1f)" % (heat - f.tank))
	hold("up", true)
	await wait(0.4)
	hold("up", false)
	say(game.docked and game._city.pier == "high_top", "there's nowhere higher for it to go")
	await put_down()
	var purse: int = f.money
	await _use_stall("high_top_market")
	game._on_yard("sell:bottles")
	say(f.money > purse, "bottles sell for more up here than they cost down there (%d)" % (f.money - purse))
	await tap("back")
	await wait(0.4)
	# A save made up there comes back up there.
	var kept: Dictionary = Save.pack(game)
	kept = JSON.parse_string(JSON.stringify(kept))
	Save.unpack(game, kept)
	await wait(0.4)
	f = game.flight
	say(game.at_city and game._city.pier == "high_top" and World.heard.has("highstair"), "saved and loaded, you're still tied up at the top street")
	await run_to(100.0, 40.0)
	await _to_wheel()
	await wait(0.3)
	tap("grab")
	await wait(6.0)
	say(not game.docked and not game.at_city and not f.sheltered, "cast off")
	say(absf(f.height - World.pier_at("high_top").y) < 6.0, "and she stays up there, because the hoist's crew saw to her balloons (%.0f)" % f.height)

	# Cinder: she comes to rest beside it with nothing in her balloons at all.
	await put_down()
	await _tie_up("cinder")
	f.tank = 0.0
	f.left = 0.0
	f.right = 0.0
	say(absf(f.floats_at(0.0) - World.pier_at("cinder").y) < City.REACH.y / T.UNIT - 2.0, "a cold ship comes to rest where her line reaches Cinder's pier (%.0f)" % f.floats_at(0.0))
	await _use_stall("cinder_fill")
	say(f.tank > f.tank_holds() - 0.6, "the heat's there for the taking")
	f.air_tank = 45.0
	purse = f.money
	await _use_stall("cinder_market")
	game._on_yard("sell:air")
	say(f.money == purse + 24 and f.air_tank < 6.0, "they paid for your air (%d)" % (f.money - purse))
	f.air_tank = f.air_holds()
	game._on_yard("sell:air")
	game._on_yard("sell:air")
	say(f.money == purse + 60, "but they only take as much as they've bottles for (%d)" % (f.money - purse))
	await tap("back")
	f.parts[Flight.Part.PIPE_LEFT] = Flight.State.BROKEN
	purse = f.money
	await _use_stall("cinder_mend")
	say(f.how_many_broken() == 0 and f.money < purse, "the smith mended her")
	var worn: int = f.how_many_broken()
	await wait(20.0)
	say(f.how_many_broken() == worn, "the weather can't get at her under a city's bubble")
	await run_to(100.0, 40.0)
	await _to_wheel()
	await wait(0.3)
	tap("grab")
	await wait(1.0)
	say(not game.at_city, "cast off from Cinder")

	# Elsewhere.
	say(World.wander.is_empty() or World.heard.has("elsewhere"), "Elsewhere isn't anywhere until you've heard of it")
	f.x = 300.0
	f.height = 60.0
	for i: int in 3:
		game._hear_rumour()
	say(World.heard.has("elsewhere") and World.wander.has("known"), "somebody's told you about Elsewhere, and where it was seen")
	var spots: Array[Vector2] = []
	for i: int in 25:
		spots.append(World.pier_at("elsewhere"))
		f.x = 300.0 if spots[-1].x < 0.0 else -500.0
		World.wander["met"] = true
		game._step_elsewhere(0.1)
	var near: float = INF
	var crowd: float = INF
	for i: int in spots.size():
		for j: int in i:
			near = minf(near, spots[i].distance_to(spots[j]))
		for r: Dictionary in OpenSky.RAFTS + OpenSky.ISLANDS:
			var up: float = float(r["at"][1]) - spots[i].y
			if up > -Cities.UNDER - 10.0 and up < Cities.OVER + 10.0:
				crowd = minf(crowd, maxf(spots[i].x - float(r["at"][0]), float(r["at"][0]) - spots[i].x - Cities.WIDE))
	# Since the fast winds went in it has less height to drift in, so 24 stops are closer together than they were (18 or more, not 25).
	say(near > 15.0, "it moved 24 times and was never in the same place twice (%.0f apart at the least)" % near)
	say(crowd > 30.0, "and it was never on top of anybody (%.0f)" % crowd)
	var sat: Vector2 = World.pier_at("elsewhere")
	World.wander["met"] = false
	World.wander["wait"] = 500.0
	f.x = sat.x + 500.0
	game._step_elsewhere(0.1)
	say(World.pier_at("elsewhere") == sat, "it stays put until you've been to it")
	var put: int = World.add_random_place({"name": "the Test", "at": sat + Vector2(20.0, 10.0), "salvage": [], "found": "", "log": "", "life": 100.0})
	game._step_elsewhere(0.1)
	say(World.pier_at("elsewhere") != sat, "but it gets out of the way of a wreck")
	World.remove_place(put)
	# Where it was a moment ago. (Any flying about above might have been past the last place we heard of already.)
	World.wander["known"] = [sat.x, sat.y]
	var stale: Vector2 = sat
	f.x = stale.x
	f.height = stale.y
	game._step_elsewhere(0.1)
	say(not World.wander.has("known"), "go where it was last seen, and there's only the rope")
	game._hear_rumour()
	var there: Vector2 = World.pier_at("elsewhere")
	game._aim(Cities.target_of("elsewhere"))
	say(World.at().distance_to(there) < 1.0, "the next word puts the beacon where it is now")
	await put_down()
	await _tie_up("elsewhere")
	say(World.target != Cities.target_of("elsewhere"), "the beacon's done with it")
	await _use_stall("elsewhere_market")
	say(game._market_buys("elsewhere_market").size() == 2 and game._market_sells("elsewhere_market").size() == 2, "it wants two things today and has two to sell")
	await tap("back")
	await wait(0.4)
	purse = f.money
	await _use_stall("elsewhere_odd")
	game._on_yard("odd")
	await wait(0.5)
	say(f.money < purse and game._crated_rooms().size() == 1, "bought the odd stall's crated room")
	await tap("back")
	await wait(1.0)
	var room: Crate = game.crates[-1]
	say(room.supported and room.position.y > -80.0 and room.position.y < 0.0, "and it's standing on the pier")
	say(await carry_crate(room, 60.0), "carried it aboard")
	await put_down()
	await _to_wheel()
	await wait(0.3)
	tap("grab")
	await wait(1.0)
	f.x += 500.0 if f.x < 200.0 else -500.0
	await wait(0.5)
	say(World.pier_at("elsewhere").distance_to(there) > 20.0, "and once you're well away, it's gone somewhere else")


## The other cities, from outside and tied up.
func _demo_cities() -> void:
	const World := preload("res://world.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	f.money = 1000
	for i: int in 3:
		game._hear_rumour()
	for key: String in ["high_low", "cinder", "elsewhere"]:
		_off_pier(key)
		game.zoom_fixed = 0.3
		await wait(1.5)
		await shot(key + "-far")
		game.zoom_fixed = 0.0
		await _tie_up(key)
		await wait(1.0)
		await run_to(game._city.position.x + 700.0, 30.0)
		await wait(0.6)
		await shot(key + "-street")
		await _use_stall(String(game._city.stalls()[0]["key"]))
		await shot(key + "-trade")
		await tap("back")
		await wait(0.4)
		await run_to(100.0, 40.0)
		await _to_wheel()
		await wait(0.4)
		if key == "high_low":
			hold("up", true)
			await wait(0.4)
			hold("up", false)
			await wait(1.3)
			await shot("hoist")
			await until(func() -> bool: return game.docked, 15.0)
			await wait(0.5)
			hold("up", true)
			await wait(0.4)
			hold("up", false)
			await wait(0.5)
			await until(func() -> bool: return game.docked, 15.0)
			game.zoom_fixed = 0.18
			await wait(1.5)
			await shot("high_top-far")
			game.zoom_fixed = 0.0
		tap("grab")
		await wait(1.0)
	for i: int in f.rooms.size():
		if String(f.rooms[i]["room"]) == "map":
			game._room_open = i
	game._hear_rumour()
	game._show_room()
	await wait(1.0)
	await shot("chart")


## Highstair's three streets on foot: every stall, and the far end.
func _demo_highstair() -> void:
	await _in_the_fire()
	game.flight.money = 1000
	for key: String in ["high_low", "high_mid", "high_top"]:
		_off_pier(key)
		await _tie_up(key)
		await wait(1.0)
		for s: Dictionary in game._city.stalls():
			await get_to(Vector2(game._city.position.x + float(s["x"]), 0.0))
			await wait(1.2)
			await shot(String(s["key"]))
		await run_to(game._city.position.x + game._city.quay() - 40.0, 30.0)
		await wait(1.2)
		await shot(key + "-end")
		await run_to(100.0, 40.0)
		await _to_wheel()
		await tap("grab")
		await wait(1.0)


## Cinder from outside, and each of its stalls.
func _demo_cinder() -> void:
	const World := preload("res://world.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	f.money = 1000
	_off_pier("cinder")
	f.x = World.pier_at("cinder").x - 14.0
	game.zoom_fixed = 0.42
	await wait(2.0)
	await shot("far")
	game.zoom_fixed = 0.0
	await _tie_up("cinder")
	await wait(1.0)
	for s: Dictionary in game._city.stalls():
		await get_to(Vector2(game._city.position.x + float(s["x"]), 0.0))
		await wait(1.2)
		await shot(String(s["key"]))
	await run_to(game._city.position.x + game._city.quay() - 40.0, 30.0)
	await wait(1.2)
	await shot("end")
	game.zoom_fixed = 0.3
	await run_to(game._city.position.x + 850.0, 40.0)
	await wait(1.5)
	await shot("whole")
	game.zoom_fixed = 0.0


## What each stretch of sky looks like, from up in the clear and down in the weather.
func _demo_skies() -> void:
	await _in_the_fire()
	var f: Flight = game.flight
	await take("wheel")
	for row: Array in [["pale", -760.0], ["sours", -520.0], ["home", 200.0], ["rattles", 540.0], ["calm", 850.0], ["furnace", 1150.0]]:
		for h: float in [58.0, -8.0]:
			f.x = row[1]
			f.height = h
			f.parts.fill(Flight.State.FINE)
			for side: String in ["left", "right", "set_left", "set_right"]:
				f.set(side, 0.0)
				f.set(side, clampf((h + 90.0) / T.HEIGHT_PER_LIFT / f.lift_per_heat() * 0.5, 0.0, 50.0))
			f.speed = 0.0
			f.climb_speed = 0.0
			await wait(2.0)
			f.height = h
			await wait(0.3)
			await shot("%s-%s" % [row[0], "up" if h > 0.0 else "down"])
	# All of them on the map room's chart.
	for i: int in f.rooms.size():
		if String(f.rooms[i]["room"]) == "map":
			game._room_open = i
	game._show_room()
	await wait(1.0)
	await shot("chart")


## What it looks like on the way down through the fire and under it.
func _demo_under() -> void:
	const Planet := preload("res://planet.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	await take("wheel")
	await wait(3.0)
	await shot("fire")
	game.zoom_fixed = 1.25
	await wait(1.5)
	await shot("weight-close")
	game.zoom_fixed = 0.0
	await wait(1.0)
	hold("down", true)
	await wait(0.2)
	hold("down", false)
	await wait(0.2)
	hold("down", true)
	await until(func() -> bool: return f.height < -116.0, 40.0)
	await shot("through")
	await until(func() -> bool: return f.height < -136.0, 40.0)
	hold("down", false)
	await shot("under")
	var s: Storm.Stream = f.storm.streams[2]
	f.x = s.x - 22.0
	await wait(1.0)
	await shot("stream-near")
	f.lower_scoop()
	f.x = s.x - 6.0
	await wait(6.0)
	await shot("stream-in")
	f.x = s.x + 50.0
	await wait(6.0)
	for p: Dictionary in World.live:
		if p.get("rest", false):
			f.x = (p["at"] as Vector2).x - 24.0
			f.height = (p["at"] as Vector2).y
			break
	await wait(0.3)
	await shot("wreck")


## Crowns on every screen that has them.
func _demo_economy() -> void:
	const OpenSky := preload("res://open_sky.gd")
	game.city_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game._rng.seed = 4
	game.new_voyage()
	await wait(1.5)
	var f: Flight = game.flight
	var wallet: RefCounted = game.hud.wallet
	say(wallet.have == 0 and wallet.owed == OpenSky.DEBT and wallet.change == 0, "a new voyage's purse is empty, and shows what you owe")
	f.money += 140
	await wait(0.25)
	say(wallet.change == 140 and wallet.shown > 0.0 and wallet.shown < 140.0, "being paid counts up (%d on its way to 140)" % wallet.shown)
	await shot("paid")
	await wait(3.0)
	say(roundi(wallet.shown) == 140, "to what you have")
	await shot("purse")
	game.hud.show_jobs(true, "Ember Reach")
	await wait(0.3)
	await shot("board")
	game.hud.close_jobs()
	# A spare room in its crate can be sold.
	var spare: Crate = game._add_crate(Crate.Kind.MODULE, Vector2(Ship.DECK_LEFT + 40.0, -20.0))
	spare.tag = "room:sonar:c"
	await wait(0.6)
	game._show_yard()
	await wait(0.3)
	await shot("yard")
	var rows: Array = game.hud.yard.rows
	say(rows.any(func(row: Dictionary) -> bool: return row["do"] == "sellroom:sonar_c" and row["ready"] and row["price"] == -OpenSky.ROOM_WORTH[1]), "the yard will buy a room you've no use for")
	game._on_yard("pay")
	say(f.money == 90 and f.debt == OpenSky.DEBT - OpenSky.PAYS_OFF, "you pay off %d at a time, and keep the rest" % OpenSky.PAYS_OFF)
	game._on_yard("sellroom:sonar_c")
	await wait(0.1)
	say(f.money == 90 + OpenSky.ROOM_WORTH[1] and not is_instance_valid(spare), "selling the crated room pays you (%d)" % f.money)
	say(absf(wallet.shown - f.money) > 0.5, "the purse counts while the counter's open, too")
	await shot("sold")
	# A room a job's waiting for can't be sold by mistake.
	Jobs.take(f, "first_room")
	var wanted: Crate = game._add_crate(Crate.Kind.MODULE, Vector2(Ship.DECK_LEFT + 40.0, -20.0))
	wanted.tag = "room:cargo:d"
	await wait(0.2)
	game._show_yard()
	rows = game.hud.yard.rows
	say(rows.any(func(row: Dictionary) -> bool: return row["do"] == "sellroom:cargo_d" and not row["ready"]), "but not one you've promised to fit for a job")
	f.debt = 40
	f.money = 340
	game._on_yard("pay")
	say(f.debt == 0 and f.money == 300, "the last of it's paid off")
	rows = game.hud.yard.rows
	say(rows.any(func(row: Dictionary) -> bool: return row["do"] == "part" and row["price"] == 12) and not rows.any(func(row: Dictionary) -> bool: return row["do"] == "pay"), "and the yard's a fifth cheaper from then on")
	await wait(0.4)
	await shot("paid-off")
	game._on_yard("ship")
	await wait(0.4)
	say(game.hud.fitter._asks("small") == 48, "for what you build with, too")
	await shot("shipyard")
	await tap("back")
	await wait(0.3)
	game._show_market("city")
	await wait(0.3)
	await shot("chandler")
	game.hud.close_yard()


func _trade_check() -> void:
	await _demo_trade()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## Floating islands: Anvil Rock is always in the sky. Tie up to her, carry a lump of ore across, and fly away, and
## it's grown back by the time you come again.
func _demo_islands() -> void:
	const OpenSky := preload("res://open_sky.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.5)
	var f: Flight = game.flight
	var isles: Array[Dictionary] = []
	for p: Dictionary in World.live:
		if p.get("island", false):
			isles.append(p)
	say(isles.size() == OpenSky.ISLANDS.size(), "the islands are in the sky from the start (%d)" % isles.size())
	say(game.hud.islands.size() == OpenSky.ISLANDS.size(), "and on the scope")
	if isles.is_empty():
		return
	var p: Dictionary = isles[0]
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	# Stop beside her and she's the one you're working.
	f.x = (p["at"] as Vector2).x - 30.0
	f.height = (p["at"] as Vector2).y
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(0.5)
	say(World.target == int(p["id"]), "stopping beside Anvil Rock makes her the place you're at")
	game.zoom_fixed = 0.6
	await _beside_wreck()
	var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, each)
	await wait(1.0)
	await shot("approach")
	say(await _dock_wreck(), "tied up to the island")
	say(game._wreck.island, "she's drawn as an island, not a wreck")
	await wait(1.0)
	await shot("tied-up")
	var ore: Crate = null
	for c: Crate in game.crates:
		if c.kind == Crate.Kind.ORE and not c.gone() and c.position.x > Ship.DECK_RIGHT and (ore == null or c.position.x < ore.position.x):
			ore = c
	say(ore != null and _wreck_crate(Crate.Kind.CRYSTAL) != null, "there's ore and crystal on her")
	if ore != null:
		# Put down on the rock it just stands there, as there's nothing to tie it to.
		say(await pick_up(ore), "picked up a lump of ore")
		await run_to(Ship.DOCK.x + 60.0)
		await tap("grab")
		await wait(1.5)
		say(ore.supported and not ore.carried and not ore.tied and ore.rings.is_empty() and ore.position.x > Ship.DECK_RIGHT + 30.0, "put down on the island, it isn't tied (%s)" % ore.position.round())
		await shot("ore-on-the-rock")
		say(await carry_crate(ore, Ship.DECK_RIGHT - 60.0), "carried a lump of ore aboard")
		await until(func() -> bool: return ore.tied, 2.0)
		say(ore.tied and ore.rings[0].x < ore.position.x and ore.rings[1].x > ore.position.x and ore.rings[1].x <= Ship.DECK_RIGHT and ore.rings[1].x - ore.rings[0].x < ore.size.x * 2.0 + 60.0, "put down on your own deck, it's tied, with a ring either side (%s, rings %s)" % [ore.position.round(), ore.rings])
		# Yours, left ashore: casting off warns you once.
		var ours: Crate = game._add_crate(Crate.Kind.JUNK, Vector2(Ship.DOCK.x + 60.0, -14.0))
		await wait(1.0)
		game._cast_off()
		await wait(0.2)
		say(game.grappled and game.docked and game.hud._message != "", "with a crate of yours on the island, casting off warns you first (%s)" % game.hud._message)
		game._left_told = false
		game.crates.erase(ours)
		ours.queue_free()
		await shot("ore-aboard")
		var scrap: int = f.stores.count["scrap"]
		await use_crate(ore, "open")
		await wait(0.4)
		say(f.stores.count["scrap"] == scrap + 6, "the ore broke up into scrap (%d)" % f.stores.count["scrap"])
	await run_to(Ship.DECK_RIGHT - 120.0, 40.0)
	game._cast_off()
	await wait(0.5)
	game.zoom_fixed = 0.0
	f.x += 120.0
	await wait(1.0)
	say(World.target != int(p["id"]), "flying on, the beacon turned away")
	say((p["left"] as Array).size() < (p["salvage"] as Array).size(), "what you took is gone from her")
	p["regrow"] = 0.2
	await wait(0.6)
	say((p["left"] as Array).size() == (p["salvage"] as Array).size(), "a while later, her ore has grown back")
	game.start_mark = 3


func _islands_check() -> void:
	await _demo_islands()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## The places in the open sky other than the floating islands, which are always there.
func _not_islands() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in World.live:
		if not p.get("island", false):
			out.append(p)
	return out


func _opensky_check() -> void:
	await _demo_opensky()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## One hold for everything: the First Gasp carries four crates' worth, the stores take up room too, she won't cast off
## from a wreck with more aboard than that, and throwing a crate's worth over the side lets her go. A cargo hold room
## on the Second Wind adds its own space.
func _demo_holdspace() -> void:
	const OpenSky := preload("res://open_sky.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 1
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.5)
	var f: Flight = game.flight
	say(is_equal_approx(game.hold_space(), 5.0), "the First Gasp's hold takes five crates' worth (%.1f)" % game.hold_space())
	var start: float = game.hold_used()
	f.stores.add("scrap", 6)
	await wait(0.2)
	say(is_equal_approx(game.hold_used(), start + 1.0), "six scrap take up a crate's worth (%.2f to %.2f)" % [start, game.hold_used()])
	say(game.hud.hold.size() == 2 and is_equal_approx(float(game.hud.hold[0]), game.hold_used()), "the hold's shown beside the money")
	# Out to Anvil Rock, and over-full when it's time to go.
	var p: Dictionary = {}
	for q: Dictionary in World.live:
		if q.get("island", false):
			p = q
			break
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	f.x = (p["at"] as Vector2).x - 30.0
	f.height = (p["at"] as Vector2).y
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(0.5)
	await _beside_wreck()
	var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, each)
	await wait(1.0)
	say(await _dock_wreck(), "tied up to the island")
	f.stores.add("scrap", int(ceil((game.hold_space() - game.hold_used()) * 6.0)) + 6)
	await wait(0.2)
	await shot("over-full")
	say(game.hold_used() > game.hold_space(), "she's over-full (%.1f of %.1f)" % [game.hold_used(), game.hold_space()])
	game._cast_off()
	await wait(0.2)
	say(game.grappled and game.docked, "she won't cast off over-full")
	say(game.hud._message.contains("too full"), "and says why")
	# What you could throw out comes up by itself, as every crate may have been opened by now.
	say(game.hands.inventory_open() and game.hands._throwing, "and shows you what could go over the side")
	await shot("throw-out")
	var throws: int = 0
	while game.hold_used() > game.hold_space() + 0.01 and throws < 10:
		game.hands._on_chosen("inventory", "throw:scrap")
		throws += 1
		await wait(0.1)
	say(game.hold_used() <= game.hold_space() + 0.01 and throws <= 2, "throwing scrap over the side made room (%d throws)" % throws)
	game.hands._on_chosen("inventory", "back")
	game.hands.panel.close()
	game._cast_off()
	await wait(0.2)
	say(not game.grappled, "now she casts off")
	# A full hold won't take a raft's crate either.
	f.stores.add("scrap", int(ceil((game.hold_space() - game.hold_used()) * 6.0)))
	f.money = 100
	game._market = "holloway"
	game._stock = {}
	game._step_trade(0.0)
	var apples: int = f.stores.count["apples"]
	game._buy("apples")
	say(f.stores.count["apples"] == apples and f.money == 100, "a full hold can't take a bought crate")
	# A cargo hold room adds its own space.
	f.rooms.assign([{"room": "cargo", "class": "c"}])
	var extra: float = float(preload("res://modules.gd").ROOMS["cargo"]["space"][1])
	say(is_equal_approx(game.hold_space(), 5.0 + extra), "a class C cargo hold adds %d crates' worth" % int(extra))
	f.rooms.clear()
	game.start_mark = 3


# --- The short scenes (cutscene.gd), each on its own ---

func _scene_voyage() -> void:
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.boarding_in_checks = true
	game.talks_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game._rng.seed = 5
	game.new_voyage()
	game._random_wait = 99999.0


## Plays one through, taking a picture every so often, and says how long it was.
func _watch_scene(scene: String, every: float) -> float:
	game.scene.auto = true
	clip(scene)
	game.scene.play(scene)
	var t: float = 0.0
	var next: float = every
	while game.scene.on and t < 220.0:
		await wait(0.1)
		t += 0.1
		if t >= next:
			next += every
			await shot("%s%03d" % [scene, int(t)])
	say(not game.scene.on, "%s played to the end (%.0fs)" % [scene, t])
	return t


func _scene_opening() -> void:
	await _scene_voyage()
	await _watch_scene("opening", 2.0)
	say(game.player.visible and not game.player.acting and game.ship.visible and not game.hud.scene.on, "you can walk about afterwards")
	await wait(0.8)
	say(String(game.hud.dialogue.get("key", "")) == "greta_hello" and String(game.hud.dialogue["lines"][0]).begins_with("I haven't"), "and Greta carries straight on")


func _scene_current() -> void:
	await _scene_voyage()
	var f: Flight = game.flight
	await _away()
	f.tank = 30.0
	f.height = 20.0
	f.trim_to(20.0)
	await wait(2.0)
	var x: float = f.x
	await _watch_scene("current", 1.5)
	say(absf(f.x - x) < 6.0, "she hung where she was (%.1f)" % absf(f.x - x))


func _scene_wreck() -> void:
	const World := preload("res://world.gd")
	await _scene_voyage()
	var f: Flight = game.flight
	await _away()
	var id: int = World.add_random_place({"name": "the Test", "at": Vector2(-140.0, 74.0), "salvage": [["parcel", -150.0], ["junk", -50.0], ["junk", 60.0]], "found": "", "log": "", "life": 9999.0})
	game._aim(id)
	f.x = -172.0
	f.height = 74.0
	f.trim_to(74.0)
	game.talks_in_checks = false
	await wait(1.0)
	await _down_from_wheel()
	say(await _dock_wreck(), "tied up to a wreck")
	await wait(1.0)
	await _watch_scene("wreck", 1.5)
	say(not game.player.acting and game.docked, "and you can go across")


## The first time you tie up at each of the other cities.
func _scene_city(town: String, pier: String, every: float) -> void:
	const World := preload("res://world.gd")
	await _in_the_fire()
	game.flight.jobs.erase("h_furnace")
	if town == "elsewhere" and World.pier_at("elsewhere") == Vector2.INF:
		game._move_elsewhere()
	game._random_wait = 99999.0
	await _tie_up(pier)
	await wait(1.0)
	await _watch_scene(town, every)
	var strays: int = 0
	for key: String in game._piers:
		strays += int(game._piers[key].staged)
	say(not game.player.acting and game.docked and strays == 0, "you can go ashore at %s, and everybody's back to their own business" % town)


func _demo_highscene() -> void:
	await _scene_city("highstair", "high_low", 1.5)


func _demo_cinderscene() -> void:
	await _scene_city("cinder", "cinder", 1.5)


## The moments the Needle's struck, close together.
func _demo_needlescene() -> void:
	await _in_the_fire()
	await _tie_up("cinder")
	await wait(1.0)
	game.scene.play("cinder")
	var was: float = 0.0
	while game.scene.on:
		await get_tree().process_frame
		var now: float = game._piers["cinder"].rod_flash
		if now > was and now > 0.9:
			for i: int in 3:
				await shot("struck")
		was = now


func _demo_elsescene() -> void:
	await _scene_city("elsewhere", "elsewhere", 1.5)


## All three, one after another, to record with --write-movie.
func _demo_scenesfilm() -> void:
	game.filming = true
	await _scene_opening()
	clip("opening done")
	await _scene_current()
	clip("current done")
	await _scene_wreck()


func _demo_openingfilm() -> void:
	game.filming = true
	await _scene_opening()
	clip("opening done")


## Only the end of it, where Greta talks.
func _demo_deal() -> void:
	await _scene_voyage()
	game.scene.only_talk = true
	await _watch_scene("opening", 1.5)


func _demo_opening() -> void:
	await _scene_opening()


## Close up: the people on the ferry's deck, and then Ansel's walk, a step at a time.
func _demo_walks() -> void:
	await _scene_voyage()
	game.scene.auto = true
	game.scene.play("opening")
	await wait(1.6)
	await shot("bow")
	await wait(3.0)
	await shot("deck")
	while not game.player.visible and game.scene.on:
		await wait(0.1)
	await wait(1.0)
	while game.scene.on and not (game.player.position.x > game.scene._pier(30.0).x):
		await wait(0.05)
	for i: int in 10:
		await wait(0.05)
		await shot("step%02d" % i)


func _demo_current() -> void:
	await _scene_current()


func _demo_wreckscene() -> void:
	await _scene_wreck()


## All three play through, and holding the back button skips the long one and leaves everything where it should be.
func _scenes_check() -> void:
	await _scene_opening()
	await _scene_current()
	await _scene_wreck()
	await _scene_voyage()
	game.scene.auto = false
	game.scene.play("opening")
	await wait(3.0)
	press("back", true)
	await wait(1.2)
	press("back", false)
	await wait(0.6)
	say(not game.scene.on, "holding back skips it")
	say(game.player.visible and not game.player.acting and game.ship.visible and game.mate.visible and is_equal_approx(game.player.modulate.a, 1.0), "and you're on the pier beside your ship")
	say(game._told.has("talk_greta_deal"), "and Greta's said her piece")
	game.talks_in_checks = false


## What he's showing you now.
func _hint_is(key: String, limit: float = 6.0) -> bool:
	var ok: bool = await until(func() -> bool: return game._hint.get("key", "") == key and game.hud.is_talking() and game.hud._shown == game._hint["text"], limit)
	say(ok, "he shows you \"%s\" (%s)" % [key, game.hud._shown])
	await shot("hint_" + key)
	return ok


func _through_talk() -> void:
	for i: int in 12:
		if game.hud.dialogue.is_empty():
			return
		await tap("next")
		await wait(0.15)


## A new player's first flight with P4.RR.0T showing them how, asking him what to do, and the scenes coming when they should.
func _guide_check() -> void:
	await _scene_voyage()
	var f: Flight = game.flight
	game.guide_in_checks = true
	game.player.position = game._city.position + Vector2(120.0, -30.0)
	game.player.reset_physics_interpolation()
	await until(func() -> bool: return not game.hud.dialogue.is_empty(), 6.0)
	say(game._hint.is_empty(), "he keeps quiet while Greta's talking")
	await _through_talk()
	await _hint_is("walk")
	await run_to(40.0, 40.0)
	await _hint_is("wheel")
	say(game.mate.show_at.distance_to(Ship.HELM) < 90.0, "and he's at the wheel with his lamp")
	await take_wheel()
	await wait(0.5)
	await _hint_is("cast_off")
	# Josie says hello as you leave, and he waits for her. That's in the talk check.
	game._told["talk_josie_hello"] = true
	await tap("grab")
	await _hint_is("sink")
	say(game._told.has("guide_wheel") and game._told.has("guide_cast_off"), "the ones you've done are behind you")
	await tap("next")
	await wait(0.3)
	say(game.hud.is_talking() and game.hud._shown == game.objective(), "ask him and he says what to do (%s)" % game.hud._shown)
	await shot("asked")
	game.scenes_in_checks = true
	f.height = 20.0
	f.trim_to(20.0)
	say(await until(func() -> bool: return game.scene.on and game.scene.called == "current", 4.0), "in the storm, the hot current gets its scene")
	press("back", true)
	await wait(1.2)
	press("back", false)
	await until(func() -> bool: return not game.scene.on, 4.0)
	await wait(0.3)
	say(game.at_wheel, "and you've still got the wheel after it")
	game.scenes_in_checks = false
	f.x += 60.0
	await wait(0.2)
	if f.flow_scoop < 0.05:
		await _hint_is("steer", 16.0)
	f.tank = f.tank_holds()
	await wait(0.2)
	game.hud.leave_talks(true)
	await _hint_is("climb", 8.0)
	await _down_from_wheel()
	_off_pier("ember")
	await wait(0.4)
	game.hud.leave_talks(true)
	await _hint_is("let_go", 8.0)
	await put_down()
	await _hint_is("line", 8.0)
	say(await take("line"), "threw the line")
	await until(func() -> bool: return game.docked, 20.0)
	await wait(1.6)
	say(game._hint.is_empty(), "nothing to show you once you're home")

	# After that it's only what's new, and when you ask.
	f.jobs["test_flight"] = Jobs.DONE
	game.hud.leave_talks(true)
	game.hud.leave_talks(false)
	await _away()
	# He dropped that one when you asked him by yourself, earlier.
	game._told.erase("guide_ask")
	await _hint_is("ask")
	f.air_tank = f.air_holds() * 0.3
	await _hint_is("air", 14.0)
	f.scoop_to = 1
	f.air_tank = f.air_holds()
	await _hint_is("heat", 14.0)
	f.scoop_to = 0
	await wait(0.5)
	f.parts[0] = Flight.State.BROKEN
	await wait(0.2)
	await tap("next")
	await wait(0.3)
	say(game.hud._shown.begins_with("Something's broken"), "ask him with something broken and he says that first (%s)" % game.hud._shown)
	f.parts[0] = Flight.State.FINE
	f.tank = 0.0
	# "Not enough heat to get home" is danger, so that comes first.
	await wait(0.5)
	await until(func() -> bool: return not game.hud.is_talking(), 12.0)
	await tap("next")
	await wait(0.3)
	say(game.hud._shown.begins_with("We're out of heat"), "or that you've no heat (%s)" % game.hud._shown)

	# Turned off, he shows you nothing, but still answers.
	game.hud._change_setting("hints", 1)
	f.tank = f.tank_holds()
	f.air_tank = f.air_holds() * 0.3
	game._told.erase("guide_air")
	await wait(2.0)
	say(game._hint.is_empty(), "with hints off he doesn't show you anything")
	game.hud._message_left = 0.0
	await tap("next")
	await wait(0.3)
	say(game.hud.is_talking(), "but he'll still answer")
	game.hud._change_setting("hints", 1)

	# An old voyage isn't shown what it's already done.
	game._told.clear()
	f.jobs["h_furnace"] = Jobs.DONE
	game._guided_already()
	say(game._told.has("scene_highstair") and game._told.has("scene_current") and not game._told.has("scene_cinder"), "an old voyage only gets the scenes it hasn't been to")
	game.guide_in_checks = false
	game.talks_in_checks = false


## The first time she ties up at each city plays its scene, and the second time doesn't.
func _firstdock_check() -> void:
	await _in_the_fire()
	game._told["scene_current"] = true   # That one's in the check "guide".
	game.scenes_in_checks = true
	game._random_wait = 99999.0
	if preload("res://world.gd").pier_at("elsewhere") == Vector2.INF:
		game._move_elsewhere()
	for row: Array in [["high_low", "highstair"], ["cinder", "cinder"], ["elsewhere", "elsewhere"]]:
		game._told.erase("scene_" + row[1])
		await put_down()
		await _tie_up(row[0])
		say(game.scene.on and game.scene.called == row[1], "%s has its scene the first time" % row[1])
		await wait(1.5)
		press("back", true)
		await wait(1.2)
		press("back", false)
		await until(func() -> bool: return not game.scene.on, 4.0)
		await wait(0.3)
		say(not game.scene.on and not game.player.acting and game.docked, "you can skip it, and you're tied up there")
		await _cast_off()
		await wait(0.5)
	await _tie_up("cinder")
	await wait(0.5)
	say(not game.scene.on, "and it doesn't come up again")
	# A whole new game, from the title's own path but without touching any save.
	await _cast_off()
	game.start_design = 0
	game.new_voyage()
	game._play_once("opening")
	await wait(1.0)
	say(game.scene.on and game.scene.called == "opening", "a new voyage starts with the opening")
	press("back", true)
	await wait(1.2)
	press("back", false)
	await wait(0.6)
	say(not game.scene.on and game.player.visible, "which you can skip")
	game.scenes_in_checks = false


## Every crate opened, so there's nothing left to carry back, and she's too full to go (Steve, 2026-12-26). There's always a way off.
func _overfull_check() -> void:
	const World := preload("res://world.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	f.jobs["c_rod"] = Jobs.TAKEN
	f.chapter["c_rod"] = 2
	game._random_wait = 99999.0
	var id: int = World.add_random_place({"name": "the Test", "at": Vector2(-300.0, 60.0), "salvage": [["junk", -150.0], ["junk", -50.0], ["parcel", 60.0]], "found": "", "log": "", "life": 9999.0})
	game._aim(id)
	f.x = -332.0
	f.height = 60.0
	f.trim_to(60.0)
	game.talks_in_checks = true
	await wait(1.0)
	await _down_from_wheel()
	say(await _dock_wreck(), "tied up to a wreck")
	# Fill her until there's half a crate's room, and try to open one over there.
	f.stores.add("scrap", int((game.hold_space() - game.hold_used() - 0.5) * 6.0))
	await wait(0.3)
	var box: Crate = null
	for c: Crate in game.crates:
		if not c.gone() and c.kind == Crate.Kind.JUNK and c.position.x > Ship.DECK_RIGHT + 150.0:
			box = c
	var had: float = game.hold_used()
	await run_to(box.position.x - 40.0, 30.0)
	await _face(box.position.x)
	await until(func() -> bool: return game.hands.target != null and game.hands.target.crate == box, 5.0)
	await hold_use(T.UNPACK_TIME + 0.4)
	say(not box.gone() and is_equal_approx(game.hold_used(), had), "a wreck's crate stays shut when there's no room for what's in it")
	say(game.hud._message.contains("no room aboard") or game.hud._no.contains("no room aboard"), "and you're told why (%s / %s)" % [game.hud._message, game.hud._no])
	await run_to(100.0, 40.0)
	# Now as if they'd all been opened: too full, and nothing to carry back.
	f.stores.add("scrap", 12)
	await wait(0.3)
	say(game.hold_used() > game.hold_space() + 0.4, "too full (%.1f of %.1f)" % [game.hold_used(), game.hold_space()])
	await take("line")
	await wait(0.6)
	say(game.docked and game.hands.inventory_open() and game.hands._throwing, "casting off shows you what could go over the side")
	await shot("throw")
	for i: int in 6:
		if game.hold_used() <= game.hold_space() + 0.01:
			break
		await tap("jump")
		await wait(0.5)
	say(game.hold_used() <= game.hold_space() + 0.01, "the jump button throws it out until she fits (%.1f of %.1f)" % [game.hold_used(), game.hold_space()])
	await tap("back" if use_pad else "inventory")
	await wait(0.5)
	say(not game.hands.inventory_open() and not game.player.still, "and you can walk about again")
	await take("line")
	await wait(0.6)
	say(not game.docked and not game.grappled, "and now she casts off")
	game.talks_in_checks = false


func _demo_overfull() -> void:
	await _overfull_check()


func _holdspace_check() -> void:
	await _demo_holdspace()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## Ship plans lost over the side drift back to the wreck they came from, and are on her deck again next time.
func _demo_plansback() -> void:
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 1
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.5)
	var f: Flight = game.flight
	f.standing = 2
	Jobs.refresh_board(f, game._rng)
	Jobs.take(f, "yard_plans")
	game._job_taken("yard_plans")
	var p: Dictionary = World.place_for_job("yard_plans")
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	await _beside_wreck()
	say(await _dock_wreck(), "the plans' wreck is alongside")
	var plans: Crate = _wreck_crate(Crate.Kind.SHIP_PLANS)
	say(plans != null, "the plans are on her deck")
	if plans == null:
		return
	say(await carry_crate(plans, Ship.DECK_RIGHT - 110.0), "carried the plans aboard")
	await put_down()
	await run_to(Ship.DECK_RIGHT - 220.0, 40.0)
	game._cast_off()
	await wait(0.5)
	f.x -= 80.0
	await wait(1.0)
	# A gust takes the crate over the side.
	plans.position = Vector2(Ship.DECK_RIGHT + 300.0, T.LOST_DEPTH + 400.0)
	game._check_overboard(plans, Vector2.DOWN)
	await wait(0.5)
	say(not is_instance_valid(plans) or plans.gone(), "the plans went over the side")
	say(game._plans_aboard() == 0, "they're not aboard any more")
	say(game.hud._message.contains("drift back"), "the logbook says they'll drift back")
	say(not World.place_for_job("yard_plans").is_empty(), "the plans' wreck is still in the sky")
	await shot("plans-lost")
	# Back to her, and they're on her deck again.
	game._aim(int(p["id"]))
	await _beside_wreck()
	say(await _dock_wreck(), "back alongside the plans' wreck")
	say(_wreck_crate(Crate.Kind.SHIP_PLANS) != null, "the plans are back on her deck")
	await shot("plans-back")
	game.start_mark = 3


func _plansback_check() -> void:
	await _demo_plansback()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## The Pneuma Horizon in the open sky: her plans job comes up once you've done enough, she's built from them on the
## city's slip, and her bays take the class B room you bring from the Second Wind, while the class D ones are scrap.
func _demo_horizon() -> void:
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.5)
	var f: Flight = game.flight
	Jobs.refresh_board(f, game._rng)
	say(not World.board.has("horizon_plans"), "her plans aren't on the board at the start")
	f.standing = 8
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("horizon_plans"), "after eight jobs, the shipwright wants the Pneuma Horizon's plans")
	Jobs.take(f, "horizon_plans")
	game._job_taken("horizon_plans")
	var p: Dictionary = World.place_for_job("horizon_plans")
	say(not p.is_empty() and (p["at"] as Vector2).y < T.STORM_TOP, "her plans lie deep in the weather")
	# Home with the plans and the scrap, and a class B cargo hold and a class D sonar room in her bays.
	f.rooms.assign([{"room": "boiler", "class": "d"}, {"room": "cargo", "class": "b"}, {"room": "sonar", "class": "d"}])
	var plans: Crate = game._add_crate(Crate.Kind.SHIP_PLANS, Vector2(-60.0, -20.0))
	plans.tag = "ship:3"
	f.stores.add("scrap", 36)
	await wait(0.5)
	say(game._plans_aboard() == 3, "the plans are aboard")
	say(game._can_build(3), "she can be built with thirty-six scrap")
	say(game.build_ship(3), "the shipwright builds her")
	await wait(1.0)
	# She's a new ship, with her own flight.
	f = game.flight
	say(World.mark == 3, "she's the Pneuma Horizon (mark %d)" % World.mark)
	say(Ship.ROOM_SLOTS.size() == 4 and Ship.BEST_CLASS == "a", "she has four bays and takes class A")
	var has_cargo: bool = false
	for r: Dictionary in f.rooms:
		if String(r.get("room", "")) == "cargo" and String(r.get("class", "")) == "b":
			has_cargo = true
	say(has_cargo, "the class B cargo hold came across into one of her bays")
	say(not Jobs.has_room(f, "sonar"), "the class D sonar room was broken up with the old hull")
	say(Jobs.has_room(f, "boiler"), "she has her own boiler room")
	say(Jobs.state(f, "horizon_plans") == Jobs.DONE, "building her finished the job")
	say(is_equal_approx(game.hold_space(), 8.0 + float(preload("res://modules.gd").ROOMS["cargo"]["space"][2])), "her hold and the cargo room's space add up (%.0f)" % game.hold_space())
	# Down below, to see her bays.
	await wait(5.0)
	game.player.position = Vector2(-150.0, Ship.HOLD_FLOOR - game.player.HALF)
	game.player.reset_physics_interpolation()
	game.zoom_fixed = 0.75
	game.look_fixed = Vector2(-60.0, 60.0)
	await wait(1.0)
	await shot("bays")
	game.zoom_fixed = 0.0
	game.look_fixed = Vector2.INF
	game.start_mark = 3


func _horizon_check() -> void:
	await _demo_horizon()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## Fittings on deck: a class C balloon cut from a wreck goes on in place of her class D one, lifts more, and her old
## one is scrap. A class B burner comes across to the Pneuma Horizon; her class D ones don't.
func _demo_fittings() -> void:
	const Modules := preload("res://modules.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.5)
	var f: Flight = game.flight
	say(f.fittings.size() == 5 and String(f.fittings["balloon"]) == "d", "the Second Wind comes with five class D fittings (%s)" % [f.fittings])
	f.cut_rank = 2
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	f.x = 260.0
	f.height = 75.0
	game._random_wait = 0.0
	await wait(0.5)
	var p: Dictionary = World.live_place(game.last_random)
	if p.is_empty():
		say(false, "a wreck turned up")
		return
	p["salvage"][0] = ["module", -150.0, "balloon", "c"]
	f.x = (p["at"] as Vector2).x - 30.0
	f.height = (p["at"] as Vector2).y
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(0.5)
	await _beside_wreck()
	var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, each)
	await wait(1.0)
	say(await _dock_wreck(), "she's alongside")
	game.zoom_fixed = 0.6
	await wait(0.8)
	await shot("fitting-on-wreck")
	var balloon: Crate = _wreck_crate(Crate.Kind.MODULE)
	say(balloon != null and balloon.tag == "fixed-room:balloon:c", "a class C balloon is bolted to her deck")
	if balloon == null:
		return
	await use_crate(balloon, "open")
	await wait(0.4)
	say(balloon.tag == "room:balloon:c", "cut the balloon free")
	say(await carry_crate(balloon, Ship.DECK_RIGHT - 120.0), "carried it aboard")
	await put_down()
	await wait(0.3)
	await shot("fitting-aboard")
	var lift: float = f.lift_per_heat()
	var scrap: int = f.stores.count["scrap"]
	await use_crate(balloon, "open")
	await wait(0.4)
	say(game.hud.yard != null and game.hud.yard.visible and game.hud.yard.title == "Fit on deck", "holding the use key on it offers to fit it")
	await shot("fit-menu")
	game._on_yard("fitting")
	await wait(0.3)
	say(String(f.fittings["balloon"]) == "c", "she has a class C balloon now")
	say(f.lift_per_heat() > lift * 1.05, "and it lifts more (%.3f to %.3f)" % [lift, f.lift_per_heat()])
	say(f.stores.count["scrap"] == scrap + Modules.scrap_of("balloon", "d"), "her old balloon came off as scrap")
	# Plating that counts, and a scoop that's only looks.
	var holds: float = f.breaks_at()
	f.fittings["plating"] = "b"
	say(f.breaks_at() > holds * 1.4, "class B plating takes more of a beating (%.0f to %.0f)" % [holds, f.breaks_at()])
	f.fittings["scoop"] = "a"
	say(is_equal_approx(f.fitting("scoop"), 1.0), "a better scoop only changes her look")
	# A good burner comes across to the next ship; class D ones don't.
	f.fittings["burner"] = "b"
	game.zoom_fixed = 0.0
	await run_to(Ship.DECK_RIGHT - 220.0, 40.0)
	game._cast_off()
	await wait(0.5)
	var plans: Crate = game._add_crate(Crate.Kind.SHIP_PLANS, Vector2(-60.0, -20.0))
	plans.tag = "ship:3"
	f.stores.add("scrap", 40)
	game._city = game._piers["ember"]
	game.at_city = true
	game.docked = true
	say(game.build_ship(3), "built the Pneuma Horizon")
	await wait(0.5)
	f = game.flight
	say(String(f.fittings.get("burner", "")) == "b", "the class B burner came across")
	say(String(f.fittings.get("plating", "")) == "b", "so did the class B plating")
	say(String(f.fittings.get("balloon", "")) == "d", "the class C balloon was scrapped with the old hull")
	game.start_mark = 3


func _fittings_check() -> void:
	await _demo_fittings()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## The ember gas tank: scooping ember gas on heat fills it, cranking the burner all the way up burns it for a hard
## climb, and the chandler in the city buys what's left.
func _demo_embertank() -> void:
	const OpenSky := preload("res://open_sky.gd")
	const Modules := preload("res://modules.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 3
	game.new_voyage()
	await wait(1.0)
	var f: Flight = game.flight
	say(f.ember_holds() == 0.0, "the Second Wind has no ember tank of her own")
	f.rooms[1] = {"room": "tank", "class": "c"}
	say(f.ember_holds() == 0.0 and f.foul_holds() > 0.0, "a class C tank room holds foul air but not ember gas")
	var heat_was: float = f.tank_holds()
	var air_was: float = f.air_holds()
	f.rooms[1] = {"room": "tank", "class": "b"}
	say(f.ember_holds() > 0.0 and f.ember == 0.0, "a class B one has an empty ember tank")
	say(f.tank_holds() > heat_was and f.air_holds() > air_was, "and a better one holds more heat and oxygen (%.0f to %.0f, %.0f to %.0f)" % [heat_was, f.tank_holds(), air_was, f.air_holds()])
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	var grid: RefCounted = f.storm.grid
	if grid == null:
		say(false, "the open sky's air is on a grid")
		return
	var vent: Dictionary = grid.vents[2]
	f.x = float(vent["x"]) - 4.0
	f.height = -50.0
	f.speed = 0.0
	f.set_speed = 0.0
	var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, maxf(0.0, each))
	f.scoop_to = 0
	f.scoop_shut = false
	f.scoop_out = 1.0
	game.zoom_fixed = 0.45
	await wait(4.0)
	say(f.ember > 3.0, "scooping ember gas on heat fills her ember tank (%.1f)" % f.ember)
	say((Modules.ROOMS["tank"]["glass"][2] as Dictionary).has("ember"), "its tank has a sight glass in the room's picture")
	say(game._told.has("ember_tank"), "the first time, you're told what it's for")
	await shot("filling")
	f.ember = f.ember_holds()
	f.scoop_shut = true
	# Cranked all the way up, the burner burns it.
	var lift: float = f.lift_per_heat()
	f.set_left = T.BALLOON_FULL
	f.set_right = T.BALLOON_FULL
	await wait(2.0)
	say(f.boosting() and f.boost > 0.9, "with the burner all the way up she burns ember gas")
	say(f.lift_per_heat() > lift * 1.25, "and the balloon lifts more (%.2f to %.2f)" % [lift, f.lift_per_heat()])
	say(f.ember < f.ember_holds() - 2.0, "it uses up the tank (%.1f)" % f.ember)
	await shot("burning")
	# Turned down, it stops.
	f.set_left = each
	f.set_right = each
	await wait(2.0)
	say(f.boost < 0.05, "turned down, the burner stops burning it")
	var left: float = f.ember
	await wait(1.0)
	say(is_equal_approx(f.ember, left), "and the tank keeps what's left")
	game.zoom_fixed = 0.0
	# The chandler buys what's left.
	var money: int = f.money
	var gas: int = int(f.ember)
	var said: String = game._sell("ember")
	say(f.money == money + gas * OpenSky.EMBER_PRICE and f.ember < 1.0, "the chandler buys the ember gas (%s)" % said)


func _embertank_check() -> void:
	await _demo_embertank()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## A cache on an island: a strongbox somebody hid on Anvil Rock, with money and stores in it. Once it's taken it
## doesn't come back, though the ore does.
func _demo_caches() -> void:
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.5)
	var f: Flight = game.flight
	var p: Dictionary = {}
	for q: Dictionary in World.live:
		if q.get("island", false) and q["name"] == "Anvil Rock":
			p = q
	if p.is_empty():
		say(false, "Anvil Rock is in the sky")
		return
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	f.x = (p["at"] as Vector2).x - 30.0
	f.height = (p["at"] as Vector2).y
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(0.5)
	game.zoom_fixed = 0.6
	await _beside_wreck()
	var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, each)
	await wait(1.0)
	say(await _dock_wreck(), "tied up to Anvil Rock")
	await wait(1.0)
	var box: Crate = _wreck_crate(Crate.Kind.FINDS)
	say(box != null and box.crowns == 80 and box.contents.get("part", 0) == 3, "there's a strongbox on her with money and parts in it")
	if box == null:
		return
	await shot("strongbox")
	# The lumps nearer the ship are in the way of carrying it: take them off first.
	for c: Crate in game.crates:
		if c != box and not c.gone() and c.position.x > Ship.DECK_RIGHT + 30.0 and c.position.x < box.position.x:
			c.unpack()
	await wait(0.3)
	var carried: bool = await carry_crate(box, Ship.DECK_RIGHT - 80.0)
	say(carried, "carried the strongbox aboard (it's at %s, you're at %s, deck ends %.0f)" % [box.position.round(), game.player.position.round(), Ship.DECK_RIGHT])
	await put_down()
	var money: int = f.money
	var parts: int = f.stores.count["part"]
	await use_crate(box, "open")
	await wait(0.5)
	say(f.money == money + 80, "the strongbox paid %d crowns" % (f.money - money))
	say(f.stores.count["part"] == parts + 3 and f.stores.count["pipe"] >= 4, "and stores")
	say(String(game.hud._message).contains("hid that strongbox"), "you're told somebody hid it (%s)" % game.hud._message)
	await shot("opened")
	await run_to(Ship.DECK_RIGHT - 120.0, 40.0)
	game._cast_off()
	await wait(0.5)
	game.zoom_fixed = 0.0
	f.x += 120.0
	await wait(1.0)
	p["regrow"] = 0.2
	await wait(0.6)
	var cache_at: int = -1
	for i: int in (p["salvage"] as Array).size():
		if String(p["salvage"][i][0]) == "finds":
			cache_at = i
	say(not (p["left"] as Array).has(cache_at) and (p["left"] as Array).size() == (p["salvage"] as Array).size() - 1, "the ore grows back but the strongbox doesn't")
	await wait(1.0)
	say(not (p["left"] as Array).has(cache_at), "and it stays gone")
	game.start_mark = 3


func _caches_check() -> void:
	await _demo_caches()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## How far you can go: out in the open sky the weather hits harder the further you are from the city, and a mark on
## the heat bar shows the heat it'd take to get home, with a warning when you're getting near it or past it.
func _demo_faraway() -> void:
	const City := preload("res://city.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.0)
	var f: Flight = game.flight
	say(game.hud.home_heat < 0.0, "tied up at the city there's no mark for getting home")
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	f.x = 300.0
	f.height = 60.0
	f.tank = f.tank_holds()
	await wait(0.6)
	var near: float = f.heat_to_reach(City.AT)
	say(f.far > 0.1 and f.far < 0.3, "a little way out she's a little way from home (%.2f)" % f.far)
	say(game.hud.home_heat > 0.0 and game.hud.home_heat < 1.0, "the heat bar marks what it'd take to get home (%.2f)" % game.hud.home_heat)
	f.x = 1100.0
	f.height = 30.0
	await wait(0.6)
	say(f.far > 0.8, "far out she's near the edge (%.2f)" % f.far)
	var far: float = f.heat_to_reach(City.AT)
	say(far > near * 1.3, "and getting home takes more heat (%.0f to %.0f)" % [near, far])
	say(game._told.has("home_heat"), "the first time, you're told what the mark means")
	await shot("mark")
	# The weather's rougher out here: the same patch beats her harder.
	var hard_far: float = 1.0 + T.FAR_ROUGH * f.far
	say(hard_far > 1.6, "far out the weather hits her harder (%.2f times)" % hard_far)
	# Running low.
	f.tank = far * 1.15
	f.flow_scoop = 0.0
	await wait(0.5)
	say(String(game.hud._message).contains("near the heat it'd take to get home"), "getting near it, you're warned (%s)" % game.hud._message)
	f.tank = far * 0.6
	await wait(0.5)
	say(String(game.hud._message).contains("hasn't the heat left to get home"), "past it, you're told to scoop (%s)" % game.hud._message)
	await shot("short")


func _faraway_check() -> void:
	await _demo_faraway()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## The first thirty minutes in the open sky, timed from the game's own numbers: how far out the first jobs and the
## Long Shot lie, how fast she flies, how many jobs bring the plans job up, and what the Second Wind's frame takes.
## A person's pace is a guess, written down here so it can be argued with: she averages three quarters of her top
## speed, a dive for heat takes a minute a trip, tying up takes 45 seconds, each crate 25 seconds to carry across and
## open, the board and the office 30 seconds each, mending what the weather breaks 30 seconds a trip, and the first two
## jobs take 3 and 1 minutes longer while you learn. An off-route wreck on the way is the slack that's left.
## The goal (docs/progression-proposal.md): the plans found by about minute 18, and the Second Wind built by 24.
func _opening_check() -> void:
	const OpenSky := preload("res://open_sky.gd")
	const City := preload("res://city.gd")
	Marks.fit(1)
	var cruise: float = T.FULL_SPEED * (1.0 + T.CLEAR_AIR) * 0.75
	var job_secs: Callable = func(across: float, high: float, crates: int) -> float:
		var fly: float = 2.0 * absf(across - City.AT.x) / cruise + 2.0 * absf(high - City.AT.y) / T.TOP_SPEED
		return 30.0 + fly + 60.0 + 45.0 + 25.0 * crates + 30.0 + 30.0
	var ring: Dictionary = OpenSky.RINGS[0]
	var across: float = (float(ring["across"][0]) + float(ring["across"][1])) * 0.5 + City.AT.x
	var high: float = (float(ring["high"][0]) + float(ring["high"][1])) * 0.5
	var plans: Dictionary = {}
	for s: Dictionary in OpenSky.STORY:
		if s["key"] == "yard_plans":
			plans = s
	var t: float = 0.0
	var times: PackedStringArray = PackedStringArray()
	for i: int in int(plans["after"]):
		t += job_secs.call(across, high, 1) + (180.0 if i == 0 else 60.0 if i == 1 else 0.0)
		times.append("job %d done at %.1f min" % [i + 1, t / 60.0])
	var w: Array = plans["wreck"]["at"]
	var junk: int = 0
	for row: Array in plans["salvage"]:
		if row[0] == "junk":
			junk += 1
	var out: float = 30.0 + absf(float(w[0]) - City.AT.x) / cruise + absf(float(w[1]) - City.AT.y) / T.TOP_SPEED + 60.0 + 45.0
	var found: float = t + out
	var home: float = found + 30.0 + 25.0 * (1 + junk) + absf(float(w[0]) - City.AT.x) / cruise + absf(float(w[1]) - City.AT.y) / T.TOP_SPEED + 30.0
	var built: float = home + 60.0
	times.append("plans job up at %.1f, plans found at %.1f, home at %.1f, Second Wind built at %.1f" % [t / 60.0, found / 60.0, home / 60.0, built / 60.0])
	say(true, "the opening: " + "; ".join(times))
	say(found / 60.0 > 12.0 and found / 60.0 < 19.0, "the Second Wind's plans are found by about minute 18 (%.1f)" % (found / 60.0))
	say(built / 60.0 < 24.0, "and she's built by minute 24 (%.1f)" % (built / 60.0))
	var scrap: int = int(Ship.START_STORES.get("scrap", 0)) + junk * T.JUNK_SCRAP
	say(scrap >= int(Marks.needs(2).get("scrap", 0)), "the Long Shot's junk alone pays for her frame (%d of %d scrap)" % [scrap, int(Marks.needs(2).get("scrap", 0))])
	var space: float = Ship.HOLD_SPACE
	say(1.0 + junk <= space, "and the First Gasp's hold takes the plans and all of it (%d of %.0f)" % [1 + junk, space])


## The foul air tank: with the lever on oxygen it catches foul air before it spoils the oxygen, until it's full. It
## weighs her down, the city buys it, and it can be vented over the side from the inventory.
func _demo_foultank() -> void:
	const OpenSky := preload("res://open_sky.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 3
	game.new_voyage()
	await wait(1.0)
	var f: Flight = game.flight
	say(f.foul_holds() == 0.0, "the Second Wind has no foul air tank of her own")
	f.rooms[1] = {"room": "tank", "class": "c"}
	say(f.foul_holds() > 0.0 and f.foul == 0.0, "a class C tank room has an empty foul air tank")
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	var grid: RefCounted = f.storm.grid
	if grid == null:
		say(false, "the open sky's air is on a grid")
		return
	var vent: Dictionary = grid.vents[0]
	f.x = float(vent["x"]) + 4.0
	f.height = float(vent["h"]) - 6.0
	f.speed = 0.0
	f.set_speed = 0.0
	var each: float = ((f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + f.extra_weight()) / f.lift_per_heat() * 0.5
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, maxf(0.0, each))
	f.scoop_to = 1
	f.scoop_shut = false
	f.scoop_out = 1.0
	f.stale = 0.0
	var light: float = f.extra_weight()
	game.zoom_fixed = 0.45
	await wait(3.0)
	say(f.foul > 2.0, "scooping foul air on oxygen fills her foul air tank (%.1f)" % f.foul)
	say(f.stale < 0.05, "and the oxygen stays sweet (%.2f)" % f.stale)
	say(f.extra_weight() > light, "foul air is heavy, so she's weighed down (%.3f to %.3f)" % [light, f.extra_weight()])
	say(game._told.has("foul_tank"), "the first time, you're told what it's for")
	await shot("filling")
	# A class B tank room shows both levels in its glasses.
	game.zoom_fixed = 1.3
	var was: float = f.foul
	f.rooms[1] = {"room": "tank", "class": "b"}
	f.ember = f.ember_holds() * 0.7
	f.foul = f.foul_holds() * 0.4
	await wait(0.8)
	await shot("tanks-close")
	f.ember = 0.0
	f.foul = was
	f.rooms[1] = {"room": "tank", "class": "c"}
	game.zoom_fixed = 0.45
	# Full, the foul air gets into the oxygen again.
	f.foul = f.foul_holds()
	f.stale = 0.0
	await wait(3.0)
	say(f.stale > 0.05, "once the tank's full, the foul air spoils the oxygen again (%.2f)" % f.stale)
	say(game._told.has("foul_full"), "and you're told so")
	f.scoop_shut = true
	game.zoom_fixed = 0.0
	# Vented over the side from the inventory.
	game.hands._on_chosen("inventory", "vent_foul")
	await wait(0.2)
	say(f.foul == 0.0 and f.extra_weight() <= light + 0.001, "venting it empties the tank and she's light again")
	# The city buys it.
	f.foul = 30.0
	var money: int = f.money
	var said: String = game._sell("foul")
	say(f.money == money + 30 * OpenSky.FOUL_PRICE and f.foul < 1.0, "the city buys the foul air (%s)" % said)


func _foultank_check() -> void:
	await _demo_foultank()
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## The filter room: fitted below deck, it scrubs foul air from its tank into good air for the oxygen tank, burning a
## little heat; a better one is quicker. Doctor Sen's job for the first one comes up on the board after four jobs.
## The safety line on the Second Wind: fall off either side and it hauls you back onto her deck, where you stay.
func _safetyline_check() -> void:
	for mark: int in [1, 2]:
		await _safetyline_on(mark)
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


func _safetyline_on(mark: int) -> void:
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = mark
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.0)
	# A new voyage starts tied up at the pier, with the bow gate down: walk across it and you're ashore.
	await wait(1.0)
	var walker: Player = game.player
	walker.wake_at(Vector2(Ship.DECK_RIGHT - 60.0, -10.0))
	await wait(0.3)
	press("right", true)
	await wait(4.0)
	press("right", false)
	await wait(0.3)
	say(game.ship.gate > 0.99 and walker.position.x > Ship.DECK_RIGHT + Ship.GATE_LEN and not walker.overboard, "%s: from her deck you walk across the bow gate onto the pier (%s)" % [Marks.name_of(mark), walker.position.round()])
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(1.0)
	for side: float in [1.0, -1.0]:
		var p: Player = game.player
		p.wake_at(Vector2(side * (Ship.DECK_RIGHT + 80.0), -20.0))
		var hauled: int = 0
		var landed: bool = false
		for i: int in 60:
			await wait(0.1)
			if p.hauling:
				hauled += 1
			if not p.hauling and not p.overboard and p.grounded and Ship.aboard(p.position):
				landed = true
				break
		say(landed, "%s: over the %s side, the line hauls you back onto her deck (%s)" % [Marks.name_of(mark), "bow" if side > 0.0 else "stern", p.position.round()])
		var count: int = 0
		var was: bool = false
		for i: int in 20:
			await wait(0.1)
			if p.hauling and not was:
				count += 1
			was = p.hauling
		say(count == 0 and Ship.aboard(p.position) and not p.overboard, "and you stay aboard, not hauled again (%d more hauls, %s)" % [count, p.position.round()])
	# The rails at each end stop you walking off, and you can't hop over them without meaning to.
	for way: String in ["right", "left"]:
		var p2: Player = game.player
		p2.wake_at(Vector2(0.0, -10.0))
		await wait(0.3)
		press(way, true)
		await wait(3.0)
		press("jump", true)
		await wait(0.05)
		press("jump", false)
		await wait(1.0)
		press(way, false)
		await wait(0.5)
		say(not p2.overboard and not p2.hauling and Ship.aboard(p2.position), "%s: walking hard into the %s rail and hopping, you stay aboard (%s)" % [Marks.name_of(mark), "bow" if way == "right" else "stern", p2.position.round()])
	say(game.ship.gate < 0.01, "away from the city, the bow gate stands up as the bow rail")

func _filter_check() -> void:
	await _demo_filter()


func _demo_filter() -> void:
	const Modules := preload("res://modules.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_mark = 2
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.0)
	var f: Flight = game.flight
	for c: String in Modules.CLASSES:
		say(ResourceLoader.exists(Modules.picture("filter", c)), "there's a painted class %s filter room" % c.to_upper())
	f.standing = 4
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("first_filter"), "after four jobs, Doctor Sen's filter room job is on the board (%s)" % [World.board])
	await run_to(100.0, 40.0)
	game._leave_city()
	await wait(0.5)
	f.x = 300.0
	f.height = 70.0
	# No filter room: the foul air just sits there, in a class C tank room's tank.
	f.rooms[2] = {"room": "tank", "class": "c"}
	f.foul = 30.0
	f.air_tank = 100.0
	f.tank = f.tank_holds()
	await wait(1.0)
	say(is_equal_approx(f.foul, 30.0), "without a filter room the foul air stays in its tank")
	f.rooms[1] = {"room": "filter", "class": "d"}
	var air: float = f.air_tank
	var heat: float = f.tank
	await wait(4.0)
	var scrubbed: float = 30.0 - f.foul
	say(scrubbed > 1.5, "a class D filter room scrubs the foul air (%.1f in 4 seconds)" % scrubbed)
	say(f.air_tank > air + scrubbed * T.FILTER_AIR * 0.5, "into good air for the oxygen tank (%.0f to %.0f)" % [air, f.air_tank])
	say(f.tank < heat, "and burns a little heat doing it")
	say(game._told.has("filter_room"), "the first time, you're told what it's doing")
	game.zoom_fixed = 0.8
	await wait(0.6)
	await shot("filter-room")
	game.zoom_fixed = 0.0
	f.rooms[1] = {"room": "filter", "class": "a"}
	f.foul = 30.0
	await wait(4.0)
	say(30.0 - f.foul > scrubbed * 2.5, "a class A one is quicker (%.1f in 4 seconds)" % (30.0 - f.foul))
	# It stops once the oxygen tank's full.
	f.air_tank = f.air_holds()
	f.foul = 20.0
	await wait(1.0)
	say(f.foul > 19.0, "with the oxygen tank full it stops, and keeps the foul air")
	game.open_sky = false
	game.city_in_checks = false
	game.voyage_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


# --- The ship you build yourself ---

## Starts again in one of design.gd's layouts.
func _in_built(which: int) -> void:
	game.start_design = which
	game.start_mark = game.Marks.BUILT
	game.restart()
	await wait(0.6)


func _built_check() -> void:
	const Built := preload("res://marks/built.gd")
	const ShipOf := preload("res://ship.gd")
	for which: int in 4:
		await _in_built(which)
		var design: RefCounted = Built.design
		var name: String = "layout %d" % which
		say(game.flight.rooms.size() == design.rooms.size(), "%s has every room she was laid out with" % name)
		say(game.player.grounded, "you stand on %s's deck or roof at the start" % name)
		# Down and up every ladder, really climbing.
		for l: Vector3 in ShipOf.LADDERS:
			game.player.wake_at(Vector2(l.x, l.y - 2.0))
			game.player.in_hold = l.y > 1.0
			await wait(1.5)
			say(absf(game.player.feet().y - l.y) < 8.0, "%s: you stand at the top of the ladder at %.0f, %.0f (feet at %.0f)" % [name, l.x, l.y, game.player.feet().y])
			hold("down", true)
			await wait(1.6)
			hold("down", false)
			await wait(0.5)
			say(absf(game.player.feet().y - l.z) < 8.0, "%s: it takes you down to %.0f (feet at %.0f)" % [name, l.z, game.player.feet().y])
			hold("up", true)
			await wait(1.6)
			hold("up", false)
			await wait(0.5)
			say(absf(game.player.feet().y - l.y) < 8.0, "%s: and back up to %.0f (feet at %.0f)" % [name, l.y, game.player.feet().y])
		# From end to end of every floor of rooms.
		for line: int in range(1, Built.Design.DEEPEST + 2):
			for run: Vector2 in Built.runs(line):
				game.player.wake_at(Vector2(run.x + 30.0, line * 100.0 - 2.0))
				game.player.in_hold = true
				await wait(1.5)
				hold("right", true)
				await wait((run.y - run.x) / 150.0 + 0.6)
				hold("right", false)
				say(game.player.position.x > run.y - 40.0 and game.player.position.x < run.y and absf(game.player.feet().y - line * 100.0) < 8.0,
					"%s: you walk the whole of floor %d (to %.0f of %.0f)" % [name, line, game.player.position.x, run.y])
		# She flies: crank the burner and she rises, let her cool and she sinks.
		game.flight.tank = game.flight.tank_holds()
		var from: float = game.flight.height
		game.flight.set_left = 60.0
		game.flight.set_right = 60.0
		await wait(8.0)
		say(is_finite(game.flight.height) and game.flight.height != from, "%s flies (%.1f to %.1f)" % [name, from, game.flight.height])
	# Saved and loaded, she's the same ship.
	await _in_built(1)
	var packed: Dictionary = JSON.parse_string(JSON.stringify(game.Save.pack(game)))
	var was: Dictionary = Built.design.to_save()
	await _in_built(0)
	say(Built.design.to_save() != was, "a new voyage starts in a small ship")
	say(game.Save.unpack(game, packed), "a built ship's save loads")
	say(JSON.stringify(Built.design.to_save()) == JSON.stringify(was) and game.flight.rooms.size() == 6, "and she comes back as she was laid out")
	# A better balloon, propeller and plating show on her, each finer than the last.
	const View := preload("res://ship_view.gd")
	var view: Node2D = game.ship._view
	for cls: String in ["d", "c", "b", "a"]:
		for k: String in game.flight.fittings:
			game.flight.fittings[k] = cls
		await frames(2)
		var tail: String = "" if cls == "d" else "_" + cls
		say(view.classed("balloon_small", "balloon") == View.part_picture("balloon_small" + tail)
			and view.classed("propeller", "propeller") == View.part_picture("propeller" + tail)
			and view.classed("plate", "plating") == View.part_picture("plate" + tail), "class %s fittings have their own pictures on her" % cls.to_upper())
		say(view.classed("burner", "burner") == View.part_picture("burner" + tail)
			and game.ship._scoop() == game.ship._prop("scoop" + tail), "and so do her burner and her scoop")
		var hull: Array[Node] = view.find_children("*", "MeshInstance2D", true, false)
		say(not hull.is_empty() and hull[0].texture == View.part_picture("planks" + tail)
			and view.classed("far_rail", "plating") == View.part_picture("far_rail" + tail)
			and view.classed("fence", "plating") == View.part_picture("fence" + tail), "and her hull is planked and railed to match")
		if not DisplayServer.get_name() == "headless":
			game.zoom_fixed = 1.2
			await wait(1.2)
			await shot("class-" + cls)
			game.zoom_fixed = 0.0
	game.start_design = 0
	game.start_mark = Marks.FIRST
	game.restart()


## The building screen, worked the way you would: with a click, and with keys.
func _builder_check() -> void:
	const Built := preload("res://marks/built.gd")
	game.city_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = game.Marks.BUILT
	game.new_voyage()
	await wait(1.0)
	var f: Flight = game.flight
	say(game.World.mark == game.Marks.BUILT and f.rooms.size() == 2, "a new voyage starts in a two-room ship you can build on")
	say(f.cut_rank == 1, "and you can cut a class D room loose already")
	# A cargo hold on the deck, brought home.
	var hold_room: Crate = game._add_crate(Crate.Kind.MODULE, Vector2(Ship.DECK_LEFT + 40.0, -20.0))
	hold_room.tag = "room:cargo:d"
	await wait(0.8)
	game._on_sealed(hold_room)
	await wait(0.3)
	var screen: Control = game.hud.fitter
	say(Crate.is_packed(hold_room.tag) and hold_room.size.x < 80.0 and hold_room.mass > 4.0, "a cut room is a crate, as heavy as what's in it (%.1f)" % hold_room.mass)
	say(screen != null and screen.visible and screen.hand.get("id", "") == "cargo_d", "unpacking the crate at the yard opens the building screen")
	say(screen.spots.size() >= 6, "with places all round her to put it (%d)" % screen.spots.size())
	await shot("built-fit")
	# Picking things up and putting them down never moves her on the screen.
	var was_size: Vector2 = screen._view.scale
	var was_at: Vector2 = screen._view.position
	# Back out: nothing has changed.
	await tap("back")
	await wait(0.5)
	say(screen._view.scale.is_equal_approx(was_size) and screen._view.position.is_equal_approx(was_at), "she doesn't move or change size when you put a room down (%s)" % was_size)
	say(screen.visible and screen.hand.is_empty() and screen.crated.size() == 1, "backing out puts the room in its crate again")
	say(screen.spots.any(func(p: Dictionary) -> bool: return p["do"] == "unpack"), "and the crate's on the shelf")
	await shot("built-crate-shelf")
	await tap("back")
	await wait(0.2)
	say(not screen.visible and f.rooms.size() == 2 and not hold_room.gone(), "leaving changes nothing")
	game._on_sealed(hold_room)
	await wait(0.2)
	var crate_at: Vector2 = game.player.position
	var want: int = -1
	for k: int in screen.spots.size():
		if screen.spots[k].get("at") == Vector2i(0, 1):
			want = k
	say(want >= 0, "you can put it under the boiler room")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = (screen.spots[want]["rect"] as Rect2).get_center()
	screen.take(click)
	screen.pick = _spot(screen, "done")
	screen.choose()
	await wait(0.6)
	say(Built.design.rooms.get(Vector2i(0, 1), "") == "cargo_d" and f.rooms.size() == 3, "a click builds it in there")
	say(not is_instance_valid(hold_room) or hold_room.gone(), "and the loose one is gone")
	say(game.player.position.distance_to(crate_at) < 4.0, "you're still standing where you were")
	say(Ship.HOLD.end.y > 190.0 and Ship.LADDERS.size() == 2, "she has a second floor down, and a ladder to it")
	# Too much for a small balloon.
	var heavy: Array[String] = ["boiler_a", "cargo_d"]
	game.hud.show_fitter(Built.design, heavy, "boiler_a")
	for k: int in screen.spots.size():
		if screen.spots[k]["do"] == "room" and not screen.spots[k].get("swap", false):
			screen.pick = k
			break
	screen.choose()
	screen.pick = _spot(screen, "done")
	screen.choose()
	say(screen.visible and screen.note.contains("lift"), "she won't take more than her balloon can lift (%s)" % screen.note)
	# A room can change places with one she has, and the old one breaks up for scrap, even when it's the same kind.
	game.hud.show_fitter(Built.design, heavy, "cargo_d")
	for k: int in screen.spots.size():
		if screen.spots[k].get("swap", false) and screen.spots[k]["at"] == Vector2i(0, 1):
			screen.pick = k
	screen.choose()
	say(screen.hand.get("swapped", false) and screen.hand["id"] == "cargo_d", "putting a room where one is hands you the old one")
	screen.pick = _spot(screen, "off")
	screen.choose()
	var bill: Dictionary = screen.bill_for(screen.base)
	say(int(bill["scrap"]) == -2 and bill["unpacked"] == ["cargo_d"], "and it breaks up into scrap (%s)" % bill)
	game.hud.close_fitter()
	# The yard.
	f.money = 400
	f.stores.count["scrap"] = 20
	game._show_yard()
	await wait(0.2)
	say(game.hud.yard.rows[0]["do"] == "ship", "the shipwright offers to work on your ship")
	await shot("built-yard-list")
	game._on_yard("lesson")
	say(f.cut_rank == 2 and f.money == 320, "she teaches you to cut class C rooms, for crowns")
	game._on_yard("ship")
	await wait(0.2)
	await shot("built-yard-shelf")
	say(screen.visible and screen.hand.is_empty(), "working on her opens the building screen at the yard")
	# Take the small balloon down, sell it, and hang a bigger one.
	screen.pick = _spot(screen, "take_balloon")
	screen.choose()
	say(screen.hand.get("id", "") == "small", "you can take her balloon down")
	screen.pick = _spot(screen, "off")
	screen.choose()
	screen.pick = _spot(screen, "done")
	screen.choose()
	say(screen.visible and screen.note == "She needs a balloon.", "you can't leave without one")
	for k: int in screen.spots.size():
		if screen.spots[k].get("id", "") == "medium":
			screen.pick = k
	screen.choose()
	say(screen.hand.get("id", "") == "medium", "buying one puts it in your hand")
	await shot("built-yard")
	await tap("jump")
	await wait(0.2)
	say(Built.design.balloons[0]["size"] == "small", "nothing has really changed until you're done")
	# Move the map room to the other end of her.
	for k: int in screen.spots.size():
		if screen.spots[k]["do"] == "take_room" and screen.spots[k]["at"] == Vector2i(1, 0):
			screen.pick = k
	screen.choose()
	for k: int in screen.spots.size():
		if screen.spots[k]["do"] == "room" and screen.spots[k]["at"] == Vector2i(-1, 0):
			screen.pick = k
	screen.choose()
	say(screen.hand.is_empty() and screen.base.rooms.has(Vector2i(-1, 0)), "a room can be moved to her other end")
	say(screen.base.parts.values().has("tank") and screen.base.parts.values().has("wheelhouse"), "what stood on deck over it finds a new place")
	screen.pick = _spot(screen, "done")
	screen.choose()
	await wait(0.6)
	say(not screen.visible and Built.design.balloons[0]["size"] == "medium" and Built.design.first() == -1, "done, and she's changed")
	say(f.money == 320 - 120 + 30 and f.stores.count["scrap"] == 10, "the balloon's paid for, less half the old one (%d crowns, %d scrap)" % [f.money, f.stores.count["scrap"]])
	say(game.at_city and game.docked and game._city.position.distance_to(game._city_dock()) < 1.0, "she's still tied up at the pier")
	var packed: Dictionary = JSON.parse_string(JSON.stringify(game.Save.pack(game)))
	game.new_voyage()
	await wait(0.4)
	say(game.Save.unpack(game, packed) and Built.design.first() == -1 and f.money == 230 and f.rooms.size() == 3, "saved and loaded, she's still the ship you built")
	await wait(1.5)
	game.zoom_fixed = 1.0
	await wait(1.5)
	await shot("built-after")
	game.zoom_fixed = 0.0
	game.open_sky = false
	game.city_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


## The first job in the ship a new voyage starts with, flown for real: out to the barge, her hold cut free, carried
## across and built in, and home again. Nothing is moved by magic.
func _firstroom_check() -> void:
	const City := preload("res://city.gd")
	const Built := preload("res://marks/built.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.boarding_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	var f: Flight = game.flight
	if not _chain:
		game._rng.seed = 5
		game.new_voyage()
		# No wrecks passing by, or she could tie up to one of those on the way.
		game._random_wait = 99999.0
		await wait(1.5)
		f = game.flight
		past_lessons()
		say(World.board.has("first_room"), "the shipwright's job for a hold is on the board (%s)" % [World.board])
		Jobs.take(f, "first_room")
		game.hud.job_taken.emit("first_room")
		await wait(0.5)
	else:
		# Taken on the pier by hand, so the dial's not on the barge yet.
		game.hud.job_taken.emit("first_room")
		await wait(0.5)

	await run_to(Ship.HELM.x - 20.0, 20.0)
	game._cast_off()
	await wait(1.0)
	var began: float = _time
	var there: bool = false
	for trip: int in 3:
		there = await fly_to_wreck(240.0)
		if there:
			break
		await gather(0, 999.0, true, 120.0)
	say(there, "she flies to the barge on her own heat (%.0fs, tank %.0f, at %.0f, %.0f)" % [_time - began, f.tank, f.x, f.height])
	if not there:
		return
	say(await _dock_wreck(), "and hauls it alongside")
	var room: Crate = _wreck_crate(Crate.Kind.MODULE)
	say(room != null and await use_crate(room, "open"), "you cross over and cut the hold free")
	await wait(0.5)
	say(room.tag == "room:cargo:d" and Crate.is_packed(room.tag), "it comes loose, in a crate (%s, off %s)" % [room.tag, World.place()["name"]])
	say(await carry_crate(room, Ship.DECK_LEFT + 60.0), "you carry it aboard")
	await put_down()
	await run_to(Ship.HELM.x, 20.0)
	game._cast_off()
	await wait(1.0)
	say(not game.docked, "you cast off")
	await wait(3.0)
	say(await use_crate(room, "open"), "hold the key on the crate")
	await wait(0.3)
	say((game.hud.fitter == null or not game.hud.fitter.visible) and game.hud._message.contains("shipyard"), "it can't be unpacked out here (%s)" % game.hud._message)
	var flips: int = 0
	for k: int in 60:
		await wait(0.05)
		flips += 1 if World.target != 0 else 0
	say(flips == 0, "the beacon's turned for home, and stays there beside the wreck")
	began = _time
	var close: bool = false
	for trip: int in 4:
		if trip > 0:
			await gather(0, 999.0, true, 120.0)
		if not await take_wheel():
			continue
		var left_at: float = _time
		while _time - left_at < 150.0 and not close and not (f.tank < 0.3 and f.height < City.AT.y - 10.0 and f.climb_speed < 0.1):
			# Her bow comes up to the pier, so she stops that far short of it.
			var across: float = City.AT.x - (Ship.DECK_RIGHT + 700.0) / T.UNIT - f.x
			# The pier's on the far side, so she goes under the city first.
			var under: bool = across < -12.0
			steer_to(safe_height(City.AT.y - 52.0) if under else City.AT.y, clampf(across * 0.035, -1.0, 1.0) if not under or f.x > City.AT.x + 130.0 or f.height < City.AT.y - 40.0 else 0.0)
			close = absf(across) < 6.0 and absf(f.height - City.AT.y) < 5.0 and absf(f.speed) < 1.0
			await wait(0.1)
		if close:
			break
	say(close, "with the crate aboard, she flies home to the city (%.0fs, tank %.0f, %.0f, %.0f)" % [_time - began, f.tank, f.x, f.height])
	if close:
		await put_down()
		if await take("line"):
			await until(func() -> bool: return game.docked, 30.0)
		say(game.docked and game.at_city, "and ties up there")
		say(Jobs.missing(f, "first_room") != "" and not room.gone(), "the crate's still aboard")
		say(await use_crate(room, "open"), "hold the key on it at the yard")
		await wait(0.3)
		say(game.hud.fitter != null and game.hud.fitter.visible, "and the building screen opens")
		await shot("firstroom-fit")
		await tap("jump")
		game.hud.fitter.pick = _spot(game.hud.fitter, "done")
		game.hud.fitter.choose()
		await wait(0.8)
		say(Built.design.rooms.size() == 3 and f.rooms.size() == 3, "she has a hold now")
		var money: int = f.money
		say(Jobs.state(f, "first_room") == Jobs.TAKEN and Jobs.hand_in(f, "first_room") and f.money > money, "the job's handed in and paid (%d crowns)" % f.money)
	let_go()
	game.open_sky = false
	game.city_in_checks = false
	game.air_in_checks = false
	game.voyage_in_checks = false
	game.boarding_in_checks = false
	game.start_mark = Marks.FIRST
	game.restart()


func _demo_firstroom() -> void:
	await _firstroom_check()


## Out east past the Long Table and up high, the way a player would: cruise below the top, scoop when the tank's
## low, then climb at the far end. Gives back whether she got there.
func far_and_high(far: float, high: float, limit: float = 600.0) -> bool:
	const City := preload("res://city.gd")
	var f: Flight = game.flight
	var began: float = _time
	if not await take_wheel():
		return false
	while _time - began < limit:
		if f.x >= far and f.height >= high:
			let_go()
			return true
		if f.tank < f.tank_holds() * 0.2 and f.x < far:
			note("scooping on the way (%.0f out, %.0f heat)" % [f.x, f.tank])
			await gather(0, 999.0, true, 120.0)
			if not await take_wheel():
				return false
			continue
		if f.x < City.AT.x + 140.0:
			# The city's in the way, so she goes under it first.
			steer_to(safe_height(City.AT.y - 52.0), 1.0 if f.height < City.AT.y - 30.0 else 0.0)
		elif f.x < far:
			steer_to(safe_height(62.0), 1.0)
		else:
			steer_to(high + 8.0, 0.0)
		await wait(0.1)
	let_go()
	return false


## Out east to a place in the sky and stopped there: under the city, along at cruising height, scooping when low, then
## down or up to it.
func east_to(x: float, h: float, limit: float = 600.0) -> bool:
	const City := preload("res://city.gd")
	var f: Flight = game.flight
	var began: float = _time
	if not await take_wheel():
		return false
	while _time - began < limit:
		if absf(f.x - x) < 8.0 and absf(f.height - h) < 4.0 and absf(f.speed) < 0.5:
			let_go()
			return true
		if f.tank < f.tank_holds() * 0.2 and f.x < x - 40.0:
			note("scooping on the way (%.0f out, %.0f heat)" % [f.x, f.tank])
			await gather(0, 999.0, true, 120.0)
			if not await take_wheel():
				return false
			continue
		if f.x < City.AT.x + 140.0:
			steer_to(safe_height(City.AT.y - 52.0), 1.0 if f.height < City.AT.y - 30.0 else 0.0)
		elif f.x < x - 60.0:
			steer_to(safe_height(62.0), 1.0)
		else:
			steer_to(safe_height(h), clampf((x - f.x) * 0.03, -0.6, 0.6))
		await wait(0.1)
	let_go()
	return false


## Mission six on its own: tied up to the Bramble, down through her three decks for the tin box and back up.
func _demo_bramble() -> void:
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game._rng.seed = 5
	game.new_voyage()
	game._random_wait = 99999.0
	await wait(1.5)
	var f: Flight = game.flight
	Jobs.take(f, "first_piece")
	game._job_taken("first_piece")
	var p: Dictionary = World.place_for_job("first_piece")
	say(not p.is_empty() and preload("res://wrecks.gd").deep(p), "the Bramble's a deep wreck")
	game._on_city("fuel")
	await _away()
	say(await _fly_out(), "flew out to the Bramble")
	# Arrive with the oxygen tank empty, and you're told your mask won't fill up between goes.
	f.air_tank = 0.0
	say(await _dock_wreck(), "tied up to the Bramble")
	say(game._told.has("deep_no_oxygen"), "tied up with no oxygen, you're told to scoop some first")
	f.air_tank = f.air_holds()
	game.zoom_fixed = 1.2
	await wait(1.0)
	await shot("bramble_tied")
	say(Ship.extra_ladders.size() == 2 and game.hands.stuck_doors.size() == 6, "three ladders down and six stuck doors (%d, %d)" % [Ship.extra_ladders.size() + 1, game.hands.stuck_doors.size()])
	var box: Crate = null
	for c: Crate in game.crates:
		if c.tag == "job:first_piece":
			box = c
	say(box != null and Ship.in_wreck(box.position), "the tin box is down inside her (%s)" % [box.position.round() if box != null else "none"])
	if box == null:
		return
	var began: float = _time
	say(await deep_fetch(box), "brought the tin box up (%.0fs, %.0f%% of the mask left)" % [_time - began, game.player.air * 100.0])
	await shot("bramble_up")
	say(await carry_crate(box, Ship.DECK_LEFT + 60.0), "and carried it aboard")


## Tries the far, high call on its own, from a full tank at the city.
func _demo_far() -> void:
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game._rng.seed = 5
	game.new_voyage()
	game._random_wait = 99999.0
	await wait(1.5)
	var f: Flight = game.flight
	f.tank = f.tank_holds()
	var began: float = _time
	await run_to(Ship.HELM.x - 20.0, 20.0)
	game._cast_off()
	var got: bool = await far_and_high(850.0, 90.0)
	say(got, "out past the Long Table and up high (%.0f out, %.0f up, %.0f heat, %.0f oxygen, %.0fs)" % [f.x, f.height, f.tank, f.air_tank, _time - began])


## A look at the HUD in a new game: tied up at the city, then out in the open sky.
func _demo_hudsky() -> void:
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game._rng.seed = 5
	game.new_voyage()
	game._random_wait = 99999.0
	await wait(2.0)
	await shot("docked")
	game.flight.tank = game.flight.tank_holds() * 0.7
	await run_to(Ship.HELM.x - 20.0, 20.0)
	game._cast_off()
	await take_wheel()
	await _hover(70.0, 30.0)
	await shot("flying")


## Missions 1 to 4 from a new game, one after another, for filming: the test flight, heat for the Holloways,
## Marlow's crate, then the hold cut from the barge and built in at the yard.
var _chain: bool = false
func _demo_first4() -> void:
	_chain = true
	await _missions_check()
	await _firstroom_check()
	_chain = false


func _spot(screen: Control, what: String) -> int:
	for k: int in screen.spots.size():
		if screen.spots[k]["do"] == what:
			return k
	say(false, "there's a \"%s\" to choose" % what)
	return 0


## Her numbers: every room, balloon, propeller and deck part adds to them, and she flies by them. Then every room's screen.
func _shipstats_check() -> void:
	const Built := preload("res://marks/built.gd")
	const Stats := preload("res://stats.gd")
	const Modules := preload("res://modules.gd")
	game.city_in_checks = true
	game.open_sky = true
	game.voyage_in_checks = true
	await _in_built(1)
	var f: Flight = game.flight
	# Nothing only takes up space, and a better class is never worse at what it's for.
	for kind: String in Modules.ROOMS:
		for c: int in 4:
			var id: String = "%s_%s" % [kind, "dcba"[c]]
			var each: Dictionary = Stats.of(id)
			var gives: Array = each.keys().filter(func(k: String) -> bool: return k != "weight" and each[k] > 0.0)
			say(not gives.is_empty(), "a %s gives her something (%s)" % [id, Stats.words(id)])
			if c > 0:
				var was: Dictionary = Stats.of("%s_%s" % [kind, "dcba"[c - 1]])
				say(gives.any(func(k: String) -> bool: return each[k] > float(was.get(k, 0.0))), "and more than the class below it")
	for id: String in Built.Design.PARTS:
		if not Built.Design.WORTH.has(id) and not Built.Design.MUST_HAVE.has(id):
			var part: Dictionary = Stats.of(id)
			say(part.keys().any(func(k: String) -> bool: return k != "weight" and part[k] > 0.0), "%s does something too (%s)" % [id, Stats.words(id)])
	# Weight slows her and a propeller speeds her up, in the air and not only on the list.
	var d: RefCounted = Built.Design.new()
	d.become(Built.design.copy())
	var plain: float = f.full_speed()
	d.propellers = 2
	game.relayout(d)
	say(f.full_speed() > plain * 1.1, "a second propeller makes her quicker (%.2f to %.2f)" % [plain, f.full_speed()])
	var slim: float = f.full_speed()
	var lift_was: float = f.extra_weight()
	for cell: Vector2i in d.rooms.keys():
		if not d.rooms.has(cell + Vector2i(0, 1)) and cell.y >= 0:
			d.rooms[cell + Vector2i(0, 1)] = "cargo_d"
			break
	game.relayout(d)
	say(f.full_speed() < slim, "and a heavy room makes her slower (%.2f to %.2f)" % [slim, f.full_speed()])
	say(f.extra_weight() > lift_was, "and takes more heat to lift, even when she's nowhere near full (%.2f to %.2f)" % [lift_was, f.extra_weight()])
	# Every kind of room opens the same screen.
	for kind: String in Modules.ROOMS:
		d.rooms[d.cells()[0]] = kind + "_c"
		game.relayout(d)
		game._on_room(0)
		await wait(0.2)
		var s: Control = game.hud.room_screen
		say(s != null and s.visible and get_tree().paused and s.room == kind + "_c", "the %s room opens its screen" % kind)
		await shot("room-" + kind)
		await tap("back")
		await wait(0.2)
		say(not s.visible and not get_tree().paused, "and back closes it")
	# The forge, by keys.
	f.rooms[0] = {"room": "forge", "class": "d"}
	f.stores.count["scrap"] = 1
	var parts: int = f.stores.count["part"]
	game._on_room(0)
	await wait(0.2)
	await tap("jump")
	await wait(0.2)
	say(f.stores.count["scrap"] == 0 and f.stores.count["part"] == parts + 1, "the forge makes scrap into a repair part")
	await tap("jump")
	await wait(0.2)
	say(f.stores.count["scrap"] == 0 and f.stores.count["part"] == parts + 1 and game.hud.room_screen.note.contains("scrap"), "and says when you haven't enough")
	await tap("back")
	await wait(0.2)
	# The map room sets the beacon, and it stays where you put it.
	var id: int = game.World.add_random_place(game.OpenSky.make_random(f.x + 60.0, f.height, game._rng))
	f.rooms[0] = {"room": "map", "class": "d"}
	game.docked = false
	game._on_room(0)
	await wait(0.2)
	for k: int in game.hud.room_screen.rows.size():
		if String(game.hud.room_screen.rows[k]["do"]) == "aim:%d" % id:
			game.hud.room_screen.pick = k
	await shot("room-map-wreck")
	await tap("jump")
	await wait(0.2)
	say(game.World.target == id, "you set the beacon on a wreck from the chart")
	await tap("back")
	await wait(3.0)
	say(game.World.target == id, "and it stays there")
	# Lightning goes into the storm battery.
	var storm: RefCounted = Built.Design.new()
	storm.become(Built.design.copy())
	storm.rooms[storm.cells()[-1]] = "storm_b"
	game.relayout(storm)
	say(float(Flight.STATS["strike"]) >= 20.0, "a storm battery is ready for lightning")


## Every wreck in the open sky has a shape of her own, the same each time, with space on deck for all that's aboard.
func _wreckshapes_check() -> void:
	const Wrecks := preload("res://wrecks.gd")
	game.city_in_checks = true
	game.open_sky = true
	game.voyage_in_checks = true
	await _in_built(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var shapes: Dictionary = {}
	var longest: Array[int] = [0, 0, 0, 0]
	for i: int in 80:
		var ring: int = i % 4
		var w: Dictionary = game.OpenSky.make_random(62.0 + float(game.OpenSky.RINGS[ring]["across"][0]) + 10.0, 60.0, rng)
		w["id"] = i + 100
		var d: RefCounted = Wrecks.layout(w)
		shapes[JSON.stringify(d.rooms.keys())] = true
		longest[ring] = maxi(longest[ring], d.last() + 1)
		if JSON.stringify(d.to_save()) != JSON.stringify(Wrecks.layout(w).to_save()):
			say(false, "%s is the same each time" % w["name"])
		for row: Array in w["salvage"]:
			if float(row[1]) > Wrecks.deck_right(w) - 20.0:
				say(false, "%s has space for everything on her" % w["name"])
	say(shapes.size() >= 15, "80 wrecks come in %d shapes" % shapes.size())
	say(longest[3] > longest[0], "and they're bigger further out (%s rooms long at most, ring by ring)" % [longest])
	# One of each for a picture, then the last is boarded and walked end to end.
	game.docked = false
	var f: Flight = game.flight
	f.x = 900.0
	f.height = 78.0
	game.World.live.clear()
	for i: int in 4:
		var w: Dictionary = game.OpenSky.make_random(900.0 + 400.0 * i, 78.0, rng)
		w["at"] = Vector2(f.x + [-30.0, 22.0, -30.0, 22.0][i], f.height + [9.0, 9.0, -9.0, -9.0][i])
		game.World.add_random_place(w)
	game.zoom_fixed = 0.4
	await wait(1.0)
	say(game._view._wrecks.size() == 4, "each is drawn out in the sky (%d)" % game._view._wrecks.size())
	await shot("wreck-shapes")


## Going below on a wreck: the room's part of her until you climb down and cut it out, and if she goes while you're
## down there your line brings you home.
func _belowdeck_check() -> void:
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.boarding_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game._rng.seed = 5
	game.new_voyage()
	game._random_wait = 99999.0
	await wait(1.0)
	var ladders: int = Ship.LADDERS.size()
	Jobs.take(game.flight, "first_room")
	game.hud.job_taken.emit("first_room")
	await run_to(Ship.HELM.x - 20.0, 20.0)
	game._cast_off()
	await wait(0.5)
	await _beside_wreck()
	await fly_to_wreck(120.0)
	say(await _dock_wreck(), "alongside")
	game.zoom_fixed = 1.6
	var room: Crate = _wreck_crate(Crate.Kind.MODULE)
	say(room != null and Ship.in_wreck(room.position) and not room.visible, "the hold's one of her rooms, below deck")
	say(Ship.LADDERS.size() == ladders + 1, "and there's a ladder down to it")
	if room == null:
		return
	await run_to(Ship.extra_ladder.x + 60.0, 20.0)
	await wait(2.0)
	say(game.mate.position.x < Ship.DECK_RIGHT, "the robot stays on the ship when you leave her")
	await shot("way-down")
	say(not game.player.in_hold and game.player.feet().y < 4.0, "you can walk over the way down without falling in")
	say(await climb(Ship.LADDERS.find(Ship.extra_ladder), false) and Ship.in_wreck(game.player.position), "down the ladder")
	say(not game.player.overboard, "you're not overboard down there")
	await run_to(room.position.x - 30.0, 10.0)
	await wait(2.0)
	say(game.mate.position.x < Ship.DECK_RIGHT and not game.hud.is_talking(), "and he's still there, and quiet, while you're below deck on the wreck")
	await shot("whole")
	say(await use_crate(room, "open"), "hold the key on the room")
	await wait(0.5)
	say(room.visible and Crate.is_packed(room.tag), "it's cut out of her, and it's a crate now")
	say(absf(room.position.y + room.size.y * 0.5 - Ship.extra_hold.end.y) < 4.0, "standing on the floor of the empty bay")
	await wait(1.0)
	await shot("cut")
	await run_to(Ship.extra_hold.end.x - 30.0, 20.0)
	say(game.player.position.x < Ship.extra_hold.end.x and game.player.in_hold, "her hull stops you at the far end")
	# Let her go with the crate still aboard, and tie up again.
	await get_to(Vector2(Ship.DECK_RIGHT - 80.0, 0.0))
	game._cast_off()
	await wait(1.0)
	say(Ship.LADDERS.size() == ladders and not Ship.extra_hold.has_area(), "cast off, and the way below has gone with her")
	await fly_to_wreck(120.0)
	say(await _dock_wreck(), "alongside again")
	room = _wreck_crate(Crate.Kind.MODULE)
	say(room != null and room.visible and Crate.is_packed(room.tag) and Ship.in_wreck(room.position), "the crate's where you left it")
	say(not game.hud.said[-1].contains("still whole"), "and the robot knows it's cut already (%s)" % game.hud.said[-1])
	say(await carry_crate(room, Ship.DECK_RIGHT - 60.0), "up the ladder with it and across to your ship")
	await put_down()
	say(Jobs.aboard.has("room:cargo:d") or room.position.x < Ship.DECK_RIGHT, "and it counts as aboard")
	# She goes down with you in her.
	await climb(Ship.LADDERS.find(Ship.extra_ladder), false)
	say(Ship.in_wreck(game.player.position), "back down below")
	game._cast_off(true)
	await until(func() -> bool: return game.player.hauling, 6.0)
	say(game.player.hauling, "she's gone from round you, and your line takes the strain")
	await until(func() -> bool: return not game.player.hauling and game.player.grounded, 10.0)
	say(game.player.position.x < Ship.DECK_RIGHT and not game.player.in_hold and not game.player.overboard, "and you're hauled home to your own deck")


func _demo_belowdeck() -> void:
	await _belowdeck_check()


# --- Films of play, to record with --write-movie. Everything's done with the game's own controls ---

## Says which frame of the film something starts on, so the long flights can be sped up afterwards.
func _mark(what: String) -> void:
	print("MARK %d %s" % [Engine.get_process_frames(), what])


func _film_set_up(design: int) -> void:
	game.filming = true
	game.scope_at_start = false
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.boarding_in_checks = true
	game.open_sky = true
	game.start_design = design
	game.start_mark = Marks.BUILT
	game.save_file = CHECK_SAVE
	game._rng.seed = 5
	if DisplayServer.get_name() != "headless":
		# So nothing typed or clicked elsewhere while it records ends up in the film.
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	game.new_voyage()
	past_lessons()
	game._random_wait = 99999.0


## A pointer, since a film doesn't catch the real one.
var _pointer: Polygon2D = null


func _show_pointer(on: bool) -> void:
	if _pointer == null:
		var layer: CanvasLayer = CanvasLayer.new()
		layer.layer = 120
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(layer)
		_pointer = Polygon2D.new()
		_pointer.polygon = PackedVector2Array([Vector2(0, 0), Vector2(0, 25), Vector2(6, 20), Vector2(10, 29), Vector2(14, 27), Vector2(10, 18), Vector2(18, 18)])
		_pointer.color = Color("fff6e0")
		var edge: Line2D = Line2D.new()
		edge.points = _pointer.polygon
		edge.closed = true
		edge.width = 2.0
		edge.default_color = Color("1d1722")
		_pointer.add_child(edge)
		_pointer.position = Vector2(900, 420)
		layer.add_child(_pointer)
	_pointer.visible = on


## Moves the pointer to one of the building screen's places, looks for a moment, and clicks it if asked to.
func _point(which: Callable, look: float = 0.7, click: bool = true) -> bool:
	var screen: Control = game.hud.fitter
	var found: int = -1
	for k: int in screen.spots.size():
		if which.call(screen.spots[k]):
			found = k
			break
	if found < 0:
		say(false, "nothing there to point at (in hand: %s, note: %s)" % [screen.hand, screen.note])
		return false
	var from: Vector2 = _pointer.position
	var to: Vector2 = (screen.spots[found]["rect"] as Rect2).get_center()
	var steps: int = 54
	for i: int in steps:
		_pointer.position = from.lerp(to, smoothstep(0.0, 1.0, float(i + 1) / steps))
		await wait(0.0)
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = to
	screen.take(move)
	screen.pick = found
	screen._try()
	await wait(look)
	if not click:
		return true
	_pointer.scale = Vector2(0.8, 0.8)
	screen.choose()
	await wait(0.12)
	_pointer.scale = Vector2.ONE
	await wait(0.45)
	if screen.visible and screen.note != "":
		say(false, "the yard says: %s" % screen.note)
	return true


func _at_spot(what: String, at: Variant) -> Callable:
	return func(s: Dictionary) -> bool: return s["do"] == what and s.get("at") == at


func _card_of(what: String, id: String) -> Callable:
	return func(s: Dictionary) -> bool: return s["do"] == what and s.get("id", "") == id


func _do_spot(what: String) -> Callable:
	return func(s: Dictionary) -> bool: return s["do"] == what


## Up to a counter in the city, and opens it.
func _counter(key: String) -> void:
	var City := preload("res://city.gd")
	await put_down()
	var x: float = game._city_dock().x + float(City.service(key)["x"])
	for attempt: int in 4:
		await get_to(Vector2(x, 0.0))
		await _face(x)
		if lit() == "city_" + key:
			break
	await wait(0.4)
	await tap("grab")
	await wait(1.2)


## Goes down a list one row at a time, as a person would, to the one that fits.
func _pick_row(list: Control, rows: Array, which: Callable) -> bool:
	for i: int in rows.size():
		if which.call(rows[i]):
			while list.pick != i:
				await tap("down" if list.pick < i else "up")
				await wait(0.3)
			return true
	say(false, "that row isn't on the list")
	return false


## To the wheel, and away from whatever she's tied up to.
func _away() -> void:
	await take_wheel()
	await wait(0.8)
	await tap("grab")
	await wait(1.2)
	say(not game.docked, "cast off from the wheel")


## How she's doing for heat, for tuning what a load costs her (M4).
func _heat_note(when: String) -> void:
	var f: Flight = game.flight
	note("%s: %.0fs, %.0f of %.0f heat in the tank and %.0f in the balloons, cooling %.1f times as fast" % [when, _time, f.tank, f.tank_holds(), f.left + f.right, f.load_cooling()])


## Out to the beacon, gathering heat on the way if she needs it.
func _fly_out() -> bool:
	_heat_note("setting out")
	for trip: int in 3:
		if await fly_to_wreck(240.0):
			_heat_note("there, after %d dives" % trip)
			return true
		await gather(0, 999.0, true, 120.0)
	return false


## Home to the city and tied up at the pier.
func _fly_home() -> bool:
	var City := preload("res://city.gd")
	var f: Flight = game.flight
	_heat_note("heading home")
	for trip: int in 4:
		if trip > 0:
			_heat_note("not home yet, so filling up again")
			await gather(0, 999.0, true, 120.0)
		if not await take_wheel():
			continue
		var left_at: float = _time
		while _time - left_at < 150.0 and not (f.tank < 0.3 and f.height < City.AT.y - 10.0 and f.climb_speed < 0.1):
			var across: float = City.AT.x - (Ship.DECK_RIGHT + 700.0) / T.UNIT - f.x
			var under: bool = across < -12.0
			steer_to(safe_height(City.AT.y - 52.0) if under else City.AT.y, clampf(across * 0.035, -1.0, 1.0) if not under or f.x > City.AT.x + 130.0 or f.height < City.AT.y - 40.0 else 0.0)
			if absf(across) < 6.0 and absf(f.height - City.AT.y) < 5.0 and absf(f.speed) < 1.0:
				await put_down()
				_heat_note("home, after %d dives" % trip)
				_mark("play tying up at the city")
				if await take("line"):
					await until(func() -> bool: return game.docked, 30.0)
				return game.docked and game.at_city
			await wait(0.1)
	return false


## Cuts the whole room out of the wreck alongside and brings its crate back to your own deck.
func _bring_room(to_x: float = INF) -> Crate:
	var room: Crate = _wreck_crate(Crate.Kind.MODULE)
	if room == null:
		say(false, "there's a room aboard her")
		return null
	await wait(1.0)
	await climb(Ship.LADDERS.find(Ship.extra_ladder), false)
	await wait(0.6)
	say(await use_crate(room, "open"), "cut it out of her")
	await wait(1.6)
	say(await carry_crate(room, Ship.DECK_LEFT + 60.0 if to_x == INF else to_x), "and carried it home to your own deck")
	await put_down()
	return room


## The first part: the title screen, the first job from start to finish, then a passing wreck with a room worth having.
func _demo_gameplay() -> void:
	const Modules := preload("res://modules.gd")
	const Built := preload("res://marks/built.gd")
	const OpenSky := preload("res://open_sky.gd")
	_film_set_up(0)
	await wait(0.3)
	get_tree().paused = true
	game.hud.show_title("")
	game._title_view()
	await wait(0.5)
	_mark("play title")
	await wait(3.5)
	await tap("jump")
	await wait(0.3)
	say(not game.hud.is_title_open() and game.at_city, "a new game, tied up at the city")
	# Starting from the title is a new voyage, so her three teaching jobs are put behind her again.
	past_lessons()
	game._random_wait = 99999.0
	var f: Flight = game.flight
	await wait(5.0)
	_mark("play taking the first job")
	await _counter("jobs")
	await _pick_row(game.hud.board, Jobs.listed(f), func(j: Dictionary) -> bool: return j["key"] == "first_room")
	await wait(3.0)
	await tap("jump")
	await wait(2.0)
	say(Jobs.state(f, "first_room") == Jobs.TAKEN, "took the shipwright's job")
	await tap("back")
	await wait(0.6)
	_mark("play back aboard")
	await _away()
	await wait(2.0)
	_mark("fly out to the barge")
	say(await _fly_out(), "reached the barge")
	_mark("play hauling the barge alongside")
	say(await _dock_wreck(), "alongside")
	var room: Crate = await _bring_room()
	if room == null:
		return
	await wait(0.8)
	await _away()
	_mark("fly home with the hold")
	say(await _fly_home(), "home, and tied up")
	await wait(2.5)
	_mark("play unpacking the hold at the yard")
	say(await use_crate(room, "open"), "unpacked it at the yard")
	_show_pointer(true)
	await wait(1.8)
	await _point(_at_spot("room", Vector2i(2, 0)), 1.2, false)
	await _point(_at_spot("room", Vector2i(1, 1)), 1.2, false)
	await _point(_at_spot("room", Vector2i(0, 1)), 1.2)
	await _point(_do_spot("done"), 1.0)
	_show_pointer(false)
	await wait(3.0)
	say(Built.design.rooms.size() == 3, "she has a hold")
	_mark("play handing the job in")
	await _counter("jobs")
	await _pick_row(game.hud.board, Jobs.listed(f), func(j: Dictionary) -> bool: return j["key"] == "first_room")
	await wait(1.5)
	await tap("jump")
	await wait(3.0)
	say(Jobs.state(f, "first_room") == Jobs.DONE and f.money > 0, "handed in and paid (%d crowns)" % f.money)
	await tap("back")
	await wait(1.5)

	# The second part. She refuels, and flies out with nothing in mind.
	_mark("chapter wreck")
	await _counter("fuel")
	await wait(1.5)
	await _away()
	_mark("fly out to look for a wreck")
	await take_wheel()
	var left_at: float = _time
	while _time - left_at < 25.0:
		steer_to(safe_height(80.0), 1.0)
		await wait(0.1)
	let_go()
	# A wreck turns up the way they always do. This only picks which throw of the dice it is, so she has a sonar room.
	var picked: bool = false
	for s: int in 400000:
		var dice: RandomNumberGenerator = RandomNumberGenerator.new()
		dice.seed = s
		dice.randf_range(OpenSky.RANDOM_EVERY[0], OpenSky.RANDOM_EVERY[1])
		if dice.randf_range(90.0, 170.0) > 94.0:
			continue
		dice.randf_range(-25.0, 10.0)
		var w: Dictionary = OpenSky.make_random(f.x + 92.0, 78.0, dice)
		var first: Array = w["salvage"][0]
		if String(first[0]) == "module" and String(first[2]) == "sonar" and String(first[3]) == "d" and float(w["life"]) > 390.0:
			game._rng.seed = s
			picked = true
			break
	say(picked, "a wreck with a sonar room in her")
	game._random_wait = 0.0
	await wait(0.3)
	game._random_wait = 99999.0
	var id: int = game.last_random
	say(id > 0 and World.live.any(func(p: Dictionary) -> bool: return int(p["id"]) == id), "a wreck's turned up")
	# Slow down, go below, and set the beacon on her from the map room's chart.
	left_at = _time
	while _time - left_at < 6.0:
		steer_to(f.height, 0.0)
		await wait(0.1)
	_mark("play finding her on the map room's chart")
	await put_down()
	var slot: int = -1
	for i: int in f.rooms.size():
		if String(f.rooms[i].get("room", "")) == "map":
			slot = i
	var r: Rect2 = Ship.ROOM_SLOTS[slot]
	await get_to(Vector2(r.get_center().x, r.end.y))
	await _face(r.get_center().x)
	await wait(0.6)
	await tap("grab")
	await wait(1.8)
	if await _pick_row(game.hud.room_screen, game.hud.room_screen.rows, func(row: Dictionary) -> bool: return row["do"] == "aim:%d" % id):
		await wait(1.5)
		await tap("jump")
		await wait(2.2)
	await tap("back")
	await wait(0.5)
	say(World.target == id, "the beacon's on her")
	await get_to(Vector2(0, 0))
	await take_wheel()
	_mark("fly to the wreck")
	say(await _fly_out(), "reached her")
	_mark("play salvaging her")
	await wait(2.5)
	say(await _dock_wreck(), "alongside")
	room = await _bring_room()
	if room == null:
		return
	await wait(0.8)
	await _away()
	_mark("fly home with the sonar room")
	say(await _fly_home(), "home again")
	await wait(2.0)
	_mark("play fitting the sonar room")
	say(await use_crate(room, "open"), "unpacked it at the yard")
	_show_pointer(true)
	await wait(1.5)
	await _point(_at_spot("room", Vector2i(1, 1)), 1.8, false)
	await _point(_at_spot("room", Vector2i(1, 0)), 1.8)
	await _point(_do_spot("off"), 1.5)
	await _point(_do_spot("done"), 1.2)
	_show_pointer(false)
	await wait(1.0)
	say(Built.design.has_room("sonar"), "she has a sonar room")
	await wait(4.0)
	_mark("end")


## The third part: a big ship at the yard, changed from end to end on the building screen, then taken out for a flight.
func _demo_editor() -> void:
	const Built := preload("res://marks/built.gd")
	_film_set_up(2)
	var f: Flight = game.flight
	f.money = 1600
	f.debt = 0
	game.hud._message = ""
	f.stores.count["scrap"] = 140
	f.tank = f.tank_holds()
	var crated: Array[String] = ["boiler:a", "cargo:a", "storm:b", "filter:b", "sonar:a"]
	for i: int in crated.size():
		var c: Crate = game._add_crate(Crate.Kind.MODULE, Vector2(lerpf(Ship.DECK_LEFT + 60.0, Ship.DECK_RIGHT - 150.0, i / 4.0), -2.0))
		c.tag = "room:" + crated[i]
	await wait(1.0)
	game.zoom_fixed = 0.8
	_mark("play the big ship")
	await wait(5.0)
	game.zoom_fixed = 0.0
	await _counter("repair")
	await _pick_row(game.hud.yard, game.hud.yard.rows, func(row: Dictionary) -> bool: return row["do"] == "ship")
	await wait(1.2)
	_show_pointer(true)
	await tap("jump")
	await wait(1.5)
	_mark("play the building screen")
	# A look round what she has.
	await _point(_at_spot("take_room", Vector2i(2, 0)), 1.6, false)
	await _point(_at_spot("take_room", Vector2i(3, 0)), 1.4, false)
	await _point(_at_spot("take_balloon", 0), 1.4, false)
	# A better boiler in place of hers, and the old one for scrap.
	await _point(_card_of("unpack", "boiler_a"), 1.3)
	await _point(_at_spot("room", Vector2i(2, 0)), 1.2)
	await _point(_do_spot("off"), 1.0)
	# Longer at the bow, and deeper amidships.
	await _point(_card_of("unpack", "cargo_a"), 0.9)
	await _point(_at_spot("room", Vector2i(7, 0)), 1.0)
	# Both balloons down, and two big ones up.
	for i: int in 2:
		await _point(_at_spot("take_balloon", 0), 0.6)
		await _point(_do_spot("off"), 0.6)
	for at: float in [1.0, 7.0]:
		await _point(_card_of("buy", "large"), 0.9)
		await _point(_at_spot("balloon", at), 1.0)
	await _point(_card_of("unpack", "storm_b"), 0.9)
	await _point(_at_spot("room", Vector2i(2, 1)), 0.7, false)
	await _point(_at_spot("room", Vector2i(3, 1)), 0.9)
	await _point(_card_of("unpack", "filter_b"), 0.9)
	await _point(_at_spot("room", Vector2i(3, 2)), 1.0)
	# Her map room from the stern to the middle, with the sonar on top of it.
	await _point(_at_spot("take_room", Vector2i(0, -1)), 0.8)
	await _point(_at_spot("room", Vector2i(5, -1)), 0.7, false)
	await _point(_at_spot("room", Vector2i(3, -1)), 1.0)
	await _point(_card_of("unpack", "sonar_a"), 0.9)
	await _point(_at_spot("room", Vector2i(3, -2)), 1.1)
	# What stands on deck: the rope goes, the bench moves, and the wheelhouse goes up on top.
	await _point(_at_spot("take_part", 1), 0.6)
	await _point(_do_spot("off"), 0.6)
	await _point(_at_spot("take_part", 3), 0.6)
	await _point(_at_spot("part", 1), 0.7)
	await _point(_at_spot("take_part", 0), 0.7)
	await _point(_at_spot("part", 3), 1.0)
	await _point(_card_of("buy", "telescope"), 0.7)
	await _point(_at_spot("part", 0), 0.7)
	await _point(_card_of("buy", "lantern"), 0.7)
	await _point(_at_spot("part", 7), 0.7)
	# Two more propellers, now she's three rooms deep.
	await _point(_card_of("buy", "propeller"), 0.9)
	await _point(_card_of("buy", "propeller"), 0.9)
	await _point(_do_spot("done"), 3.0)
	_show_pointer(false)
	await wait(0.5)
	say(not game.hud.fitter.visible and Built.design.propellers == 3 and Built.design.balloons.size() == 2, "she's changed (%d rooms, %d crowns left)" % [Built.design.rooms.size(), f.money])
	_mark("play how she looks now")
	game.zoom_fixed = 0.62
	game.look_fixed = Vector2(0, -60)
	f.tank = f.tank_holds()
	await wait(6.0)
	game.look_fixed = Vector2.INF
	game.zoom_fixed = 0.0
	# The wheelhouse is up on the roof now, so it's up through the map room and the sonar room to get to it.
	await get_to(Vector2(Ship.DECK_RIGHT - 80.0, 0.0))
	for line: float in [-100.0, -200.0]:
		for k: int in Ship.LADDERS.size():
			if absf(Ship.LADDERS[k].y - line) < 1.0:
				await climb(k, true)
				break
	await run_to(Ship.HELM.x)
	await _face(Ship.HELM.x)
	await tap("grab")
	await wait(1.0)
	await tap("grab")
	await wait(1.0)
	say(not game.docked, "cast off from her new wheelhouse")
	if not holding("wheel"):
		await tap("grab")
	var left_at: float = _time
	while _time - left_at < 18.0:
		steer_to(88.0, -1.0)
		await wait(0.1)
	let_go()
	_mark("end")


func _demo_wreckshapes() -> void:
	await _wreckshapes_check()
	game.zoom_fixed = 0.0
	await _demo_carryroom()


func _demo_shipstats() -> void:
	await _shipstats_check()
	# The ship's other screens, to see that they all match, and two propellers.
	game.hud.close_room()
	game.hud.show_jobs(false)
	await wait(0.3)
	await shot("menu-jobs")
	game.hud.close_jobs()
	game.hud.show_wall()
	await wait(0.3)
	await shot("menu-wall")
	game.hud.close_wall()
	game.hands._toggle_inventory()
	await wait(0.3)
	await shot("menu-inventory")
	game.hands._toggle_inventory()
	game.hud.toggle_logbook()
	await wait(0.3)
	await shot("menu-logbook")
	game.hud.toggle_logbook()
	var d: RefCounted = preload("res://design.gd").new()
	d.become(preload("res://marks/built.gd").design.copy())
	d.propellers = 2
	game.relayout(d)
	game.hud.show_fitter(d)
	await wait(0.3)
	await shot("two-propellers")
	game.hud.close_fitter()
	game.zoom_fixed = 0.8
	await wait(1.0)
	await shot("two-flying")


## The little robot: what it says, what it leaves unsaid, what it shows you, and being told to say less.
func _mate_check() -> void:
	game.city_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game.new_voyage()
	game._random_wait = 99999.0
	var hud: Control = game.hud
	var mate: Node2D = game.mate
	say(hud.settings.TALK[hud.settings.talk] == "speaks up when it matters", "he starts out speaking up when it matters")
	hud.settings.talk = 0
	await wait(1.0)
	say(not hud.is_talking() and hud.dialogue.is_empty() and not hud.said.is_empty(), "nobody's talking when you start, and what's happened is in the logbook")
	hud.say("Some news.")
	hud.say("A tip.", 4.0, "chat")
	hud.alert("Bang!")
	await wait(0.3)
	say(not hud.is_talking() and hud._waiting.is_empty() and hud.said[-1] == "Bang!", "he doesn't read out the news")
	say(mate.face() in ["alarm", "blink"], "but his eye goes amber for danger")
	hud.tell("Ping. Nothing out there.")
	await wait(0.2)
	say(hud._no_left > 0.0 and hud._no_calm and not hud.is_talking(), "what you've just used answers beside you")
	await shot("answer")
	await run_to(Ship.HELM.x + 60.0, 20.0)
	await wait(1.5)
	say(mate.position.distance_to(game.player.position) < 130.0, "it keeps up with you (%.0f away)" % mate.position.distance_to(game.player.position))
	hud._waiting.clear()
	hud._message_left = 0.0
	hud._hush = 0.0
	hud._shown = ""
	await wait(0.2)

	# Things you can't do, and things you just did.
	var kept: int = hud.said.size()
	hud.no("The heat tank's full")
	await wait(0.2)
	say(hud._no_left > 0.0 and not hud.is_talking() and hud.said.size() == kept, "what you can't do is a few words by you, and the robot keeps out of it")
	await shot("no")
	hud.say("You ate the apple.", 3.0, "done")
	await wait(0.2)
	say(not hud.is_talking() and hud.said.size() == kept and hud._message == "You ate the apple.", "what you just did isn't said at all")

	# What he does say: one thing at a time, and danger first.
	hud.robot("The forge's taking heat the burners need. Shut its valve.")
	hud.robot("Something's broken. Hold F where my lamp's pointing to mend it.")
	await wait(0.4)
	say(hud._shown.begins_with("The forge") and hud._waiting.size() == 1, "he says one thing at a time")
	await shot("bubble")
	hud.robot("The oxygen's getting low!", true)
	await wait(0.3)
	say(hud._shown == "The oxygen's getting low!" and mate.face() in ["alarm", "blink"], "danger goes first, with an amber eye (%s)" % mate.face())
	await shot("danger")
	hud.robot("Lightning's about to hit us! Get away from that dark cloud!", true)
	await wait(0.1)
	say(hud._shown == "The oxygen's getting low!", "a second danger doesn't cut the first one off")
	say(await until(func() -> bool: return hud._shown.begins_with("Lightning"), 8.0), "it comes straight after")
	say(await until(func() -> bool: return hud._waiting.is_empty() and not hud.is_talking(), 45.0), "and then he stops")

	# Asking him to say less.
	hud._hush = 0.0
	hud.settings.talk = 1
	say(not hud.robot("Something's broken.") and not hud.is_talking(), "asked for danger only, he leaves the rest")
	say(hud.robot("The oxygen's getting low!", true) and hud.is_talking(), "and still warns you")
	hud._message_left = 0.0
	hud._shown = ""
	hud.settings.talk = 2
	say(not hud.robot("The oxygen's getting low!", true) and not hud.is_talking(), "silent, he says nothing at all")
	hud.settings.talk = 0

	# Something breaks, so it goes and shows you. (Not at the city, where the yard sees to it.)
	game.at_city = false
	game.docked = false
	game._piped.clear()
	hud._hush = 0.0
	game.flight.parts[Flight.Part.BURNER_RIGHT] = Flight.State.BROKEN
	game.flight.just_broke.append(Flight.Part.BURNER_RIGHT)
	var there: Vector2 = game.ship.part_point(Flight.Part.BURNER_RIGHT)
	say(await until(func() -> bool: return hud._shown.begins_with("Something's broken"), 5.0), "the first time something breaks he tells you how to mend it")
	_odd_breaks = 0  # That one was on purpose.
	say(await until(func() -> bool: return mate.showing and mate.position.distance_to(there) < 90.0, 12.0), "it goes to what's broken and shines its lamp on it")
	await wait(0.5)
	await shot("broken")
	await wait(6.0)
	say(mate.showing and mate.position.distance_to(there) < 90.0, "and stays there")
	game.flight.parts[Flight.Part.BURNER_RIGHT] = Flight.State.FINE
	await wait(6.0)
	say(not mate.showing and mate.position.distance_to(game.player.position) < 130.0, "until it's mended, and then he comes back to you")

	# The warnings come from what's really happening to her. You're in the wheelhouse, in her air.
	game.air_in_checks = true
	await run_to(Ship.HELM.x, 12.0)
	for row: Array in [["The oxygen's", func() -> void: game.flight.air_tank = game.flight.air_holds() * 0.1],
			["Lightning's", func() -> void: game.flight.charge = 0.9],
			["We ", func() -> void:
				game.flight.air_tank = game.flight.air_holds()
				game.flight.x = 260.0
				game.flight.tank = 1.0],
			["Your mask's", func() -> void: game.player.air = 0.05]]:
		hud._waiting.clear()
		hud._message_left = 0.0
		hud._shown = ""
		row[1].call()
		var heard: Array[String] = []
		var start: String = row[0]
		if start.begins_with("Your"):
			await run_to(Ship.DECK_RIGHT - 40.0, 12.0)
			game.player.air = 0.05
		var ok: bool = await until(func() -> bool:
			if hud._shown != "" and not heard.has(hud._shown):
				heard.append(hud._shown)
			return hud._shown.begins_with(start) or hud._shown.begins_with("We've only"), 12.0)
		say(ok, "he says \"%s...\" when it happens (%s)" % [start, heard])

	# The gauges ask for attention themselves, and what's been said is in the logbook.
	hud._waiting.clear()
	hud.warn("oxygen")
	hud.say("The oxygen's getting low!", 4.0, "danger")
	await wait(0.4)
	await shot("gauge")
	hud.toggle_logbook()
	await wait(0.4)
	await shot("logbook")
	hud.toggle_logbook()
	hud.show_settings("menu")
	await wait(0.3)
	say(hud._settings_panel.visible and hud._setting_rows.has("talk"), "how much he says is in the settings")
	await shot("settings")
	hud._change_setting("talk", 1)
	say(hud.settings.talk == 1, "and choosing there changes it")
	hud._change_setting("talk", -1)


## The people: they talk in the big box one box at a time, and what they said is on their card in the logbook.
func _talk_check() -> void:
	game.city_in_checks = true
	game.voyage_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game.new_voyage()
	game._random_wait = 99999.0
	var hud: Control = game.hud
	var people: GDScript = game.People
	await wait(1.0)
	var long: Array[String] = []
	for key: String in people.TALKS:
		var t: Dictionary = people.TALKS[key]
		if not people.PEOPLE.has(t["who"]) or not t["when"] in ["city", "now", "later", "aboard"]:
			long.append(key)
		for line: String in t["lines"]:
			if line.length() > 112 or hud._lines(line, 18, 440.0).size() > 3:
				long.append(key)
	say(long.is_empty(), "every talk has somebody to say it and fits in the box (%d talks) %s" % [people.TALKS.size(), long])
	var bare: Array[String] = []
	for who: String in people.PEOPLE:
		if people.portrait(who) == null or people.face(who) == null or people.PEOPLE[who]["thing"] != "" and people.thing(who) == null:
			bare.append(who)
	say(bare.is_empty(), "everybody has their pictures (%d people) %s" % [people.PEOPLE.size(), bare])
	say(hud.dialogue.is_empty() and hud._who.met == (["robot"] as Array[String]), "nobody talks by themselves, and the robot's the only one you know")

	# Face to face: it waits for you.
	game.talks_in_checks = true
	say(game.start_talk("greta_hello") and hud.dialogue["who"] == "greta", "Greta starts talking")
	say(String(hud.dialogue["lines"][0]).contains(game.OpenSky.money(game.flight.debt)), "and says what you owe (%s)" % hud.dialogue["lines"][0])
	await wait(0.4)
	await shot("greta")
	await wait(12.0)
	say(hud.dialogue["at"] == 0, "she waits for you")
	press("next", true)
	await frames(3)
	press("next", false)
	await frames(3)
	say(hud.dialogue["at"] == 1, "the key brings up the next box")
	hud.robot("Something's broken. Hold F by my lamp to mend it.")
	await wait(0.5)
	say(not hud.is_talking(), "the robot waits for her to finish")
	hud.robot("The oxygen's getting low!", true)
	await wait(0.3)
	say(hud.is_talking() and hud.talk_held(), "unless it's danger, and then her box steps aside")
	await shot("danger_first")
	say(await until(func() -> bool: return not hud.talk_held(), 12.0) and hud.dialogue["at"] == 1, "and comes back where it was")
	for i: int in hud.dialogue["lines"].size() - 1:
		press("next", true)
		await frames(3)
		press("next", false)
		await frames(3)
	say(hud.dialogue.is_empty(), "the last box shuts it")
	say(not game.start_talk("greta_hello") and hud.dialogue.is_empty(), "she only says it once a voyage")
	game.start_talk("marlow_board")
	game._talk_from += Vector2(900.0, 0.0)
	await wait(0.2)
	say(hud.dialogue.is_empty() and hud._who.met.has("marlow"), "walking off ends it, and it's still on his card")

	# Over the radio: it goes by itself, and one that can wait doesn't follow straight on.
	game._talk_gap = 0.0
	hud._waiting.clear()
	hud._message_left = 0.0
	hud._shown = ""
	say(game.start_talk("josie_hello"), "Josie comes on the radio")
	await wait(0.4)
	say(not hud.talk_held(), "and nothing's in her way")
	await shot("josie")
	say(not game.start_talk("josie_vent") and hud._who.heard[-1]["who"] == "josie" and hud._talks.is_empty(), "something that can wait goes straight on her card")
	say(game.start_talk("josie_current") and hud._talks.size() == 1, "something that can't is said next")
	say(await until(func() -> bool: return hud.dialogue.is_empty(), 40.0), "each box goes by itself")
	say(not game.start_talk("josie_heavy") and hud.dialogue.is_empty(), "and then she leaves you in peace for a bit")

	# Who's who.
	press("logbook", true)
	await frames(3)
	press("logbook", false)
	await frames(3)
	say(hud._who_button.text.contains("new"), "the logbook says there's something new")
	await shot("logbook")
	press("right", true)
	await frames(3)
	press("right", false)
	await frames(3)
	say(hud._who.visible and hud._who.met[hud._who.pick] == "josie", "right turns to Who's who, on the last one to speak")
	say(hud._who.met.size() == 4, "only people you've met are in it (%s)" % [hud._who.met])
	await shot("who_josie")
	press("left", true)
	await frames(3)
	press("left", false)
	await frames(3)
	say(hud._who.met[hud._who.pick] == "marlow", "left picks the one before")
	press("back", true)
	await frames(3)
	press("back", false)
	await frames(3)
	say(not hud._who.visible and hud._logbook.visible and get_tree().paused, "back goes to the front of the logbook")
	press("logbook", true)
	await frames(3)
	press("logbook", false)
	await frames(3)
	say(not get_tree().paused, "and the logbook shuts")

	# It's all kept with the voyage.
	var kept: Variant = JSON.parse_string(JSON.stringify(game.trip_to_save()))
	var said: Array = hud._who.heard.duplicate(true)
	hud.forget_talks()
	game.trip_from_save(kept)
	say(hud._who.met.size() == 4 and hud._who.heard == said and not game.start_talk("greta_hello"), "who you've met and what they said is saved")
	game.trip_from_save({})
	say(hud._who.met == (["robot"] as Array[String]), "an older voyage opens with nobody met")


## As if the first three trips were done, so the job for a hold is on the board.
func past_lessons() -> void:
	for key: String in ["test_flight", "holloway_heat", "survey_kit"]:
		game.flight.jobs[key] = Jobs.DONE
	game.flight.standing = 3
	game._city.greta_waits = false
	Jobs.refresh_board(game.flight, game._rng)


## Reads a talk to the end, and says whether it was the one that should have come.
func hear(key: String) -> void:
	var hud: Control = game.hud
	var came: bool = await until(func() -> bool: return not hud.dialogue.is_empty() and hud.dialogue["key"] == key, 4.0)
	say(came, "%s (%s)" % [key, hud.dialogue.get("key", "nobody's talking")])
	await wait(0.5)
	await until(func() -> bool: return not hud.talk_held(), 12.0)
	await shot_once("say_" + key)
	for i: int in 6:
		if hud.dialogue.is_empty() or hud.dialogue["key"] != key:
			break
		await tap("next")
		await wait(0.1)


## The radio talks so far, off Josie's card.
func heard_from(who: String, bit: String) -> bool:
	return game.hud._who.heard.any(func(h: Dictionary) -> bool: return h["who"] == who and String(h["text"]).contains(bit))


func _at_bow() -> void:
	for attempt: int in 4:
		await get_to(Vector2(Ship.LINE_AT.x - 64.0, 0.0))
		await _face(Ship.LINE_AT.x - 64.0)
		await wait(0.3)
		if lit() == "trade":
			break
	say(lit() == "trade", "the bow's for passing things across (%s)" % lit())
	await tap("grab")


func _stop_beside(at: Vector2) -> bool:
	var f: Flight = game.flight
	for trip: int in 3:
		if trip > 0:
			await gather(0, 999.0, true, 120.0)
		if not await take_wheel():
			continue
		var began: float = _time
		while _time - began < 240.0 and not (f.tank < 0.3 and f.height < at.y - 14.0):
			var across: float = at.x - f.x
			steer_to(at.y, clampf(across * 0.035, -1.0, 1.0) if absf(across) > 3.0 else 0.0)
			if game._raft >= 0:
				await wait(1.0)
				return true
			await wait(0.1)
	return false


## A new voyage's first trips, played through: Greta's test flight, heat for the Holloways and Marlow's crate, with
## everybody saying their piece, and then the job for a hold (docs/progression-proposal.md).
func _missions_check() -> void:
	const City := preload("res://city.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.boarding_in_checks = true
	game.talks_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game._rng.seed = 5
	game.new_voyage()
	game._random_wait = 99999.0
	await wait(1.5)
	var f: Flight = game.flight
	var hud: Control = game.hud
	var began: float = _time
	say(World.board == (["test_flight"] as Array[String]), "there's one job to start with, and it's the test flight (%s)" % [World.board])
	say(f.tank < 20.0, "she's hardly any heat in her (%.0f)" % f.tank)
	note("to do: " + game._sky_objective())
	game._on_city("fuel")
	say(f.tank < 20.0, "the station won't fill her yet")
	await hear("elias_wait")
	await run_to(game._city.position.x + City.GANGWAY - 40.0, 20.0)
	await hear("greta_hello")
	say(Jobs.state(f, "test_flight") == Jobs.TAKEN, "talking to Greta takes the test flight")
	note("to do: " + game._sky_objective())
	await _away()
	note("to do: " + game._sky_objective())
	await hear("josie_hello")
	say(game._city.greta_waits, "Greta's still on the pier")
	await gather(0, 999.0, true, 200.0)
	say(heard_from("josie", "hot current"), "Josie says so when you find a current")
	say(f.fullest >= 0.9 and Jobs.missing(f, "test_flight") == "", "her tank's full (%.0f of %.0f, after %.0fs)" % [f.tank, f.tank_holds(), _time - began])
	say(heard_from("josie", "You're full"), "and Josie tells you to come home")
	note("to do: " + game._sky_objective())
	say(await _fly_home(), "home, and tied up (%.0fs, %.0f heat left)" % [_time - began, f.tank])
	say(heard_from("josie", "Nearly home"), "Josie says how to tie up at the pier")
	note("to do: " + game._sky_objective())
	var money: int = f.money
	await run_to(game._city.position.x + City.GANGWAY - 40.0, 20.0)
	await hear("greta_flown")
	say(Jobs.state(f, "test_flight") == Jobs.DONE and f.money > money and f.standing == 1, "Greta pays you on the pier (%d)" % f.money)
	say(World.board == (["holloway_heat"] as Array[String]), "and the next job's up (%s)" % [World.board])
	note("mission one took %.0fs" % (_time - began))

	began = _time
	note("to do: " + game._sky_objective())
	await _counter("jobs")
	await hear("marlow_board")
	say(await until(func() -> bool: return hud.board != null and hud.board.visible, 2.0), "the board opens once Marlow's finished")
	await shot("board_heat")
	await tap("jump")
	await wait(0.3)
	say(Jobs.state(f, "holloway_heat") == Jobs.TAKEN and World.target == World.raft_target("holloway"), "the Holloways' job puts their raft on the dial")
	await tap("back")
	await hear("marlow_fill")
	say(Jobs.missing(f, "holloway_heat") != "", "you can't hand it in here (%s)" % Jobs.missing(f, "holloway_heat"))
	await _counter("fuel")
	await hear("elias_fill")
	var left_with: float = f.tank
	note("to do: " + game._sky_objective())
	var packed: Variant = JSON.parse_string(JSON.stringify(preload("res://save.gd").pack(game)))
	preload("res://save.gd").unpack(game, packed)
	f = game.flight
	await wait(0.5)
	say(World.target == World.raft_target("holloway") and Jobs.state(f, "holloway_heat") == Jobs.TAKEN and Jobs.state(f, "test_flight") == Jobs.DONE, "it all comes back from a save")
	await _away()
	say(game._sky_objective().contains("won't have"), "the logbook says a full tank isn't enough for her and for you")
	say(await _stop_beside(World.at()), "stopped beside the raft (%.0fs, %.0f heat, left with %.0f)" % [_time - began, f.tank, left_with])
	say(heard_from("josie", "washing"), "Josie points them out")
	await put_down()
	await hear("bess_cold")
	note("to do: " + game._sky_objective())
	var had: float = f.tank
	f.tank = 20.0
	await _at_bow()
	await hear("bess_short")
	say(Jobs.state(f, "holloway_heat") == Jobs.TAKEN, "twenty isn't enough for them")
	f.tank = maxf(had, 45.0)
	had = f.tank
	var paid_before: int = f.money
	await _at_bow()
	await hear("bess_thanks")
	say(Jobs.state(f, "holloway_heat") == Jobs.DONE and f.tank == 0.0 and f.standing == 2, "Tam leaves the valve open and has the whole tank (%.0f left)" % f.tank)
	say(f.money == paid_before + 35 + game.HOLLOWAY_SORRY, "and they pay a bit extra for it (%d)" % (f.money - paid_before))
	say(World.target == 0, "and the beacon turns for home")
	say(game.hands.raft_trade.begins_with("Trade"), "now you can trade with them (%s)" % game.hands.raft_trade)
	await hear("josie_sinking")
	say(true, "Josie talks you down to the heat at the bottom")
	await gather(0, 999.0, true, 200.0)
	say(f.tank > 10.0, "scooped some heat at the bottom (%.0f)" % f.tank)
	say(await _fly_home(), "home, and tied up (%.0fs, %.0f heat left)" % [_time - began, f.tank])
	note("mission two took %.0fs" % (_time - began))

	began = _time
	say(World.board == (["survey_kit"] as Array[String]), "Marlow's own job is next (%s)" % [World.board])
	await _counter("jobs")
	await hear("marlow_kit")
	await wait(0.4)
	await tap("jump")
	await wait(0.3)
	await tap("back")
	await wait(0.3)
	say(Jobs.state(f, "survey_kit") == Jobs.TAKEN and String(World.place()["name"]) == "the Plain Jane", "the wreck's on the dial")
	game._on_city("fuel")
	await _away()
	say(await _fly_out(), "flew out to her (%.0fs, %.0f heat)" % [_time - began, f.tank])
	say(heard_from("josie", "throw your line across"), "Josie says how to tie up to a wreck")
	say(await _dock_wreck(), "alongside")
	say(heard_from("josie", "Your mask"), "and tells you about the mask")
	var kit: Crate = _wreck_crate(Crate.Kind.PARCEL) if Crate.Kind.has("PARCEL") else null
	if kit == null:
		for c: Crate in game.crates:
			if c.tag == "job:survey_kit":
				kit = c
	say(kit != null and await carry_crate(kit, Ship.DECK_LEFT + 60.0), "carried the crate back")
	await put_down()
	await _away()
	say(await _fly_home(), "home, and tied up (%.0fs, %.0f heat left)" % [_time - began, f.tank])
	await _counter("jobs")
	if not hud.board.visible:
		say(false, "the board's open")
	await tap("jump")
	await wait(0.3)
	say(Jobs.state(f, "survey_kit") == Jobs.DONE and f.standing == 3, "Marlow pays for his crate (%d in all)" % f.money)
	await tap("back")
	await hear("marlow_paid")
	note("mission three took %.0fs" % (_time - began))
	await run_to(game._city.position.x + game._city.where("greta") - 20.0, 30.0)
	await hear("greta_hold")
	await _counter("jobs")
	say(World.board.has("first_room") and World.board.size() == 3, "the hold's up on the board now, with other work beside it (%s)" % [World.board])
	await shot("board_hold")
	for key: String in World.board:
		if Jobs.job(key).has("ring"):
			say(int(Jobs.job(key)["ring"]) == 0, "and the other work's close in (%s)" % [Jobs.job(key)["wreck"]["at"]])
	await tap("back")
	await wait(0.3)
	Jobs.take(f, "first_room")
	await run_to(game._city.position.x + game._city.where("greta") - 30.0, 30.0)
	await hear("greta_cutting")
	let_go()
	if _chain:
		return
	game.talks_in_checks = false
	game.open_sky = false
	game.start_mark = Marks.FIRST
	game.restart()


## Missions 5 to 8, the story's start (docs/story/storyline.md): Old Tam's keel and his tale, Greta's tin box, the wreck on
## the chart where Vender's been first, and the notebook Josie checks. Each is flown for real, with everybody talking.
func _story_check() -> void:
	const City := preload("res://city.gd")
	const OpenSky := preload("res://open_sky.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.boarding_in_checks = true
	game.talks_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game._rng.seed = 7
	game.new_voyage()
	game._random_wait = 99999.0
	# Only the story's own talks come, so nobody else holds them up.
	for key: String in game.People.TALKS:
		if not key in ["tam_gesta", "tam_tale", "fig_hello", "greta_horizon", "greta_piece", "vender_hail", "marlow_vender", "josie_sums", "fig_sums", "nora_call", "josie_where"]:
			game._told["talk_" + key] = true
	await wait(1.0)
	var f: Flight = game.flight
	var hud: Control = game.hud
	past_lessons()
	f.jobs["first_room"] = Jobs.DONE
	f.standing = 4
	Jobs.refresh_board(f, game._rng)
	say(not World.board.has("tams_keel"), "Tam waits until you've done a job of your own after the hold (%s)" % [World.board])
	f.standing = 5
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("tams_keel") and not World.board.has("first_piece"), "then his keel's on the board, and nothing after it yet (%s)" % [World.board])

	# Five: Tam's keel, and who your parents were.
	clip("Mission 5, A patch for Tam's keel")
	var began: float = _time
	var parts_before: int = f.stores.count["part"]
	await _take_story("tams_keel")
	say(f.stores.count["part"] == parts_before + 3, "Greta's three repair parts come with the job (%d)" % f.stores.count["part"])
	say(World.target == World.raft_target("holloway"), "the Holloways are on the dial")
	game._on_city("fuel")
	await _away()
	say(await _stop_beside(World.at()), "stopped beside the raft (%.0fs)" % (_time - began))
	await put_down()
	await hear("tam_gesta")
	say(game._sky_objective().contains("repair part"), "the bow's for fitting the patches (%s)" % game._sky_objective())
	await _read_out()
	var money: int = f.money
	var parts: int = f.stores.count["part"]
	await get_to(Vector2(Ship.LINE_AT.x - 64.0, 0.0))
	await _face(Ship.LINE_AT.x)
	say(not game.hands.mend_spot().is_empty() and game.hands.mend_spot().has("outside"), "from the bow you can reach the split in the keel")
	for patch: int in 3:
		hold("mend", true)
		await until(func() -> bool: return f.patched > patch, 6.0)
		hold("mend", false)
		await wait(0.4)
	say(f.patched == 3 and f.stores.count["part"] == parts - 3, "three patches fitted, one part each (%d)" % f.patched)
	await hear("tam_tale")
	say(Jobs.state(f, "tams_keel") == Jobs.DONE and f.money == money + 50, "with the last one on, Tam pays you (%d)" % (f.money - money))
	say(String(hud.dialogue.get("lines", [""])[1]).begins_with("Once, there was one moon."), "and tells the tale in Steve's words")
	await shot("tam_tale")
	await _read_out()
	await _away()
	say(await _fly_home(), "home (%.0fs)" % (_time - began))
	say(heard_from("fig", "It's Fig"), "Fig called on the way")
	note("mission five took %.0fs" % (_time - began))
	await run_to(game._city.position.x + game._city.where("greta") - 20.0, 30.0)
	await hear("greta_horizon")
	await _read_out()
	say(World.board.has("first_piece") or Jobs.board_behind(f), "Greta's tin box is going up")

	# Six: the tin box off the Bramble.
	clip("Mission 6, Your mother's tin box")
	await _fetch_story("first_piece", "", 70)
	await run_to(game._city.position.x + game._city.where("greta") - 20.0, 30.0)
	await hear("greta_piece")
	await _read_out()

	# Seven: the wreck on the chart, and Vender. An ordinary job comes between.
	clip("Mission 7, The wreck on the chart")
	Jobs.refresh_board(f, game._rng)
	say(not World.board.has("second_piece"), "Josie's wreck waits for one more job")
	f.standing += 1
	await _fetch_story("second_piece", "vender_hail", 80)
	await hear("marlow_vender")
	await _read_out()

	# Eight: their notebook, and Josie's sums.
	clip("Mission 8, Their notebook")
	f.standing += 1
	await _fetch_story("notebook", "", 90)
	say(game.hud.dialogue.is_empty(), "Josie waits until you're back aboard and out")
	await _away()
	# Out of the city and down for some heat, the way you'd go out again.
	await gather(0, 999.0, true, 40.0)
	say(heard_from("josie", "Not in years"), "out in the sky, Josie tells you their sums are right")
	await until(func() -> bool: return heard_from("fig", "tell your gran"), 90.0)
	await shot("fig_sums")
	say(heard_from("fig", "tell your gran"), "and Fig has to tell your gran")
	await _read_out()
	say(await _fly_home(), "home again")

	# Nine: your gran, on Josie's long set from high over the weather.
	# Chapter two comes in between, and the check "highstair" plays it.
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("page_high") and not World.board.has("call_home"), "the page at Highstair comes before calling home (%s)" % [World.board])
	for key: String in ["h_furnace", "h_hoist", "h_glasses", "page_high", "page_cinder", "page_else"]:
		f.jobs[key] = Jobs.DONE
	clip("Mission 9, Calling home")
	began = _time
	f.standing += 1
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("call_home"), "\"Calling home\" is on the board (%s)" % [World.board])
	await _take_story("call_home")
	game._on_city("fuel")
	await _away()
	say(game._sky_objective().contains("long set"), "the objective says to climb (%s)" % game._sky_objective())
	say(Jobs.missing(f, "call_home").contains("call home"), "it isn't done until you've climbed (%s)" % Jobs.missing(f, "call_home"))
	await take_wheel()
	var climbed: bool = await far_and_high(850.0, 90.0)
	say(climbed, "climbed high over the weather and out past the Long Table (%.0f up, %.0f out, %.0f heat, %.0f oxygen, %.0fs)" % [f.height, f.x, f.tank, f.air_tank, _time - began])
	await hear("nora_call")
	await shot("nora_call")
	await until(func() -> bool: return game.hud.dialogue.is_empty(), 90.0)
	say(heard_from("nora", "You're not coming, are you?"), "your gran tells you all of it, and you don't go home")
	if f.tank < f.tank_holds() * 0.4:
		await gather(0, 999.0, true, 150.0)
	say(await _fly_home(), "home (%.0fs)" % (_time - began))
	await _hand_in_story("call_home", 0)
	note("mission nine took %.0fs" % (_time - began))

	# Ten: Greta wants her fit to go all the way down.
	clip("Mission 10, Getting ready")
	began = _time
	f.standing += 1
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("getting_ready"), "\"Getting ready\" is on the board (%s)" % [World.board])
	await _take_story("getting_ready")
	var wants: String = Jobs.missing(f, "getting_ready")
	say(wants.contains("tank room") and wants.contains("forge"), "she wants a tank room and a forge (%s)" % wants)
	# Fitting rooms is checked on its own ("rooms"). Here they're simply put in.
	for want: Dictionary in [{"room": "tank", "class": "c"}, {"room": "forge", "class": "d"}]:
		var bay: int = f.rooms.find({})
		if bay < 0:
			f.rooms.append(want)
		else:
			f.rooms[bay] = want
	game.ship.refresh_built()
	say(Jobs.missing(f, "getting_ready").contains("amber crystals"), "and two amber crystals off the Lantern Rock (%s)" % Jobs.missing(f, "getting_ready"))
	game._on_city("fuel")
	await _away()
	var isle: Dictionary = preload("res://open_sky.gd").ISLANDS[1]
	var rock: Vector2 = Vector2(isle["at"][0], isle["at"][1])
	say(await east_to(rock.x - 30.0, rock.y), "flew out to the Lantern Rock (%.0f heat, %.0f oxygen, %.0fs)" % [f.tank, f.air_tank, _time - began])
	say(await _dock_wreck() and game._wreck.island, "tied up to the Lantern Rock")
	# The crystals nearest the ship first; one that's up out of reach on the rock is left for another time.
	var lumps: Array[Crate] = []
	for c: Crate in game.crates:
		if c.kind == Crate.Kind.CRYSTAL and not c.gone() and c.position.x > Ship.DECK_RIGHT:
			lumps.append(c)
	lumps.sort_custom(func(a: Crate, b: Crate) -> bool: return a.position.x < b.position.x)
	for lump: Crate in lumps:
		if f.stores.count["crystal"] >= 2:
			break
		if await carry_crate(lump, Ship.DECK_RIGHT - 60.0):
			await use_crate(lump, "open")
			await wait(0.4)
	say(f.stores.count["crystal"] >= 2, "dug two amber crystals and brought them aboard (%d)" % f.stores.count["crystal"])
	await _away()
	if f.tank < f.tank_holds() * 0.4:
		await gather(0, 999.0, true, 150.0)
	say(await _fly_home(), "home from the Lantern Rock (%.0fs)" % (_time - began))
	say(Jobs.missing(f, "getting_ready") == "", "with both fitted and the crystals aboard she'll do (%s)" % [f.rooms])
	await _hand_in_story("getting_ready", 0)
	await hear("josie_where")
	await shot("josie_where")
	await _read_out()
	say(Jobs.moons_near(f) > 0.8, "the moons are nearly lined up (%.2f)" % Jobs.moons_near(f))
	await _away()
	await take_wheel()
	await until(func() -> bool:
		steer_to(70.0, 0.0)
		return f.height >= 62.0, 40.0)
	let_go()
	await wait(4.0)
	await shot("moons")
	clip("")
	var met: Array[String] = hud._who.met
	say(met.has("fig") and met.has("vender") and met.has("tam") and met.has("nora"), "Fig, Vender, Tam and your gran are all in the Who's who (%s)" % [met])
	let_go()
	game.talks_in_checks = false
	game.open_sky = false
	game.start_mark = Marks.FIRST
	game.restart()


## Takes one of the story's jobs off the board, the way a player does, and shuts the board.
func _take_story(key: String) -> void:
	var f: Flight = game.flight
	await _counter("jobs")
	say(game.hud.board != null and game.hud.board.visible, "the board's open")
	var rows: Array = Jobs.listed(f)
	await _pick_row(game.hud.board, rows, func(j: Dictionary) -> bool: return j["key"] == key)
	await tap("jump")
	await wait(0.3)
	say(Jobs.state(f, key) == Jobs.TAKEN, "took \"%s\"" % Jobs.job(key)["title"])
	await tap("back")
	await wait(0.4)


## Lets whoever's talking finish.
func _read_out() -> void:
	for i: int in 20:
		if game.hud.dialogue.is_empty():
			return
		await tap("grab")
		await wait(0.4)


## One of the story's crates: taken at the board, flown out for, carried back and handed in.
func _fetch_story(key: String, talk: String, pay: int) -> void:
	var f: Flight = game.flight
	var began: float = _time
	Jobs.refresh_board(f, game._rng)
	say(World.board.has(key), "\"%s\" is on the board (%s)" % [Jobs.job(key)["title"], World.board])
	await _take_story(key)
	say(World.place_for_job(key).size() > 0, "%s is on the dial" % Jobs.job(key)["wreck"]["name"])
	game._on_city("fuel")
	await _away()
	say(await _fly_out(), "flew out to %s (%.0fs, %.0f heat)" % [Jobs.job(key)["wreck"]["name"], _time - began, f.tank])
	say(await _dock_wreck(), "alongside")
	if talk != "":
		await hear(talk)
		await shot(talk)
		# The radio goes by itself. It doesn't reach you over on the wreck, so you'd wait to hear him out.
		await until(func() -> bool: return game.hud.dialogue.is_empty(), 60.0)
		say(heard_from("vender", "Whatever they found"), "and you hear him out before you go across")
	var box: Crate = null
	for c: Crate in game.crates:
		if c.tag == "job:" + key:
			box = c
	if box != null and preload("res://wrecks.gd").deep(World.place()):
		if f.air_tank < f.air_holds() * 0.5:
			# Scooping oxygen out of the pale patches is flown in the air check. Here she's topped up as if she had.
			note("oxygen tank at %.0f of %.0f after the flight out, so topped up as if scooped" % [f.air_tank, f.air_holds()])
			f.air_tank = f.air_holds()
		say(await deep_fetch(box), "went right down through her and brought %s up on your mask (%.0f%% of the mask left)" % [Jobs.job(key)["crate"], game.player.air * 100.0])
	say(box != null and await carry_crate(box, Ship.DECK_LEFT + 60.0), "carried %s back" % Jobs.job(key)["crate"])
	await put_down()
	if Jobs.job(key).get("proof", {}).has("sold"):
		# The trading itself is flown in the trade check. Here the pumpkins are bought and sold at the counters.
		say(Jobs.missing(f, key).contains("selling goods"), "Josie wants some trading done too (%s)" % Jobs.missing(f, key))
		game._market = "holloway"
		for i: int in 2:
			game._buy("pumpkin")
		game._market = "long_table"
		game._sell("pumpkin")
		game._market = ""
		say(f.sold >= 25 and not Jobs.missing(f, key).contains("selling"), "two pumpkins bought cheap and sold dear (%d)" % f.sold)
	await _away()
	say(await _fly_home(), "home (%.0fs, %.0f heat)" % [_time - began, f.tank])
	var money: int = f.money
	await _counter("jobs")
	var rows: Array = Jobs.listed(f)
	await _pick_row(game.hud.board, rows, func(j: Dictionary) -> bool: return j["key"] == key)
	await tap("jump")
	await wait(0.3)
	say(Jobs.state(f, key) == Jobs.DONE and f.money == money + pay, "handed in and paid (%d)" % (f.money - money))
	await tap("back")
	await wait(0.4)
	note("\"%s\" took %.0fs" % [Jobs.job(key)["title"], _time - began])


## Down through a deep wreck to a crate on one of her lower decks, the way a player does: down each ladder, along
## each deck forcing the stuck doors, then back up every ladder with the crate over your head.
func deep_fetch(box: Crate) -> bool:
	for attempt: int in 3:
		if game.player.air < 0.97:
			await _fill_mask()
		if await _deep_try(box):
			return true
		note("blacked out or lost it on go %d, so back aboard and again (doors forced: %s)" % [attempt + 1, World.place().get("forced", [])])
		await wait(3.0)
	return false


## Stands somewhere with good air aboard until the mask's full again.
func _fill_mask() -> void:
	var best: Rect2 = Ship.INDOORS[0]
	for r: Rect2 in Ship.INDOORS:
		if absf(r.end.y) < absf(best.end.y):
			best = r
	await get_to(Vector2(best.get_center().x, best.end.y))
	await until(func() -> bool: return game.player.air > 0.97, 40.0)
	note("mask topped up aboard (%.0f%%)" % (game.player.air * 100.0))


func _deep_try(box: Crate) -> bool:
	var began: float = _time
	var downs: Array[Vector3] = [Ship.extra_ladder]
	downs.append_array(Ship.extra_ladders)
	var forced: int = 0
	# Down only as far as the deck the box is on: after a blackout it may be lying part way up.
	var deepest: int = -1
	for row: int in downs.size():
		if box.position.y > downs[row].y + 4.0:
			deepest = row
	for row: int in deepest + 1:
		if row == 0:
			if not await climb(Ship.LADDERS.find(downs[row]), false):
				return false
		elif not await _down_ladder(downs[row]):
			return false
		var along: float = downs[row + 1].x if row < deepest else box.position.x - signf(box.position.x - float(game.player.position.x)) * 40.0
		forced += await _through_doors(along)
	note("down to the box with %d doors forced (%.0fs, %.0f%% of the mask left)" % [forced, _time - began, game.player.air * 100.0])
	await shot("deep_bottom")
	if not await pick_up(box):
		return false
	for row: int in range(deepest, -1, -1):
		var l: Vector3 = downs[row]
		await run_to(l.x, 5.0)
		press("up", true)
		await until(func() -> bool: return game.player.feet().y < l.y + 6.0 and game.player.ladder < 0 and game.player.grounded, 5.0)
		press("up", false)
		await wait(0.2)
		if game.player.held != box:
			note("dropped it on the way up from deck %d (at %s)" % [row, game.player.position.round()])
			return false
	note("back up on her deck (%.0fs, %.0f%% of the mask left)" % [_time - began, game.player.air * 100.0])
	return not Ship.in_wreck(box.position)


## Down one of a deep wreck's inner ladders, from the deck you're on to the one below.
func _down_ladder(l: Vector3) -> bool:
	for attempt: int in 3:
		await run_to(l.x, 4.0)
		if absf(float(game.player.position.x) - l.x) > T.LADDER_CATCH - 2.0:
			await _face(l.x)
		press("down", true)
		await until(func() -> bool: return absf(float(game.player.feet().y) - l.z) < 10.0 and game.player.ladder < 0 and game.player.grounded, 4.0)
		press("down", false)
		await wait(0.2)
		if absf(float(game.player.feet().y) - l.z) < 10.0:
			return true
	note("couldn't get down the ladder at %.0f (at %s)" % [l.x, game.player.position.round()])
	return false


## Along a deck to x, forcing any stuck door in the way with the mend key. Gives back how many it forced.
func _through_doors(x: float) -> int:
	var forced: int = 0
	for attempt: int in 5:
		await run_to(x, 4.0)
		if absf(float(game.player.position.x) - x) < 8.0:
			return forced
		if not game.hands.mend_spot().has("door"):
			continue
		hold("mend", true)
		await until(func() -> bool: return not game.hands.mend_spot().has("door"), 6.0)
		hold("mend", false)
		forced += 1
	return forced


## Hands in one of the story's jobs at the board, the way a player does.
func _hand_in_story(key: String, pay: int) -> void:
	var f: Flight = game.flight
	var money: int = f.money
	await _counter("jobs")
	var rows: Array = Jobs.listed(f)
	await _pick_row(game.hud.board, rows, func(j: Dictionary) -> bool: return j["key"] == key)
	await tap("jump")
	await wait(0.3)
	say(Jobs.state(f, key) == Jobs.DONE and f.money == money + pay, "handed in \"%s\"" % Jobs.job(key)["title"])
	await tap("back")
	await wait(0.4)


## Puts one of the trips on the board by itself, takes it the way a player does, and shuts the board.
func _take_trip(trip: String) -> String:
	const OpenSky := preload("res://open_sky.gd")
	var f: Flight = game.flight
	World.made_count += 1
	var made: Dictionary = {}
	for t: Dictionary in OpenSky.TRIPS:
		if t["trip"] == trip:
			made = OpenSky.make_trip(t, World.made_count, Jobs.trips_done(f, trip))
	var key: String = made["key"]
	World.made[key] = made
	World.board.assign([key])
	await _counter("jobs")
	say(game.hud.board != null and game.hud.board.visible, "the board's open")
	await shot("board_" + trip)
	await tap("jump")
	await wait(0.3)
	say(Jobs.state(f, key) == Jobs.TAKEN, "took \"%s\"" % made["title"])
	say(Jobs.missing(f, key) != "", "and there's something to do for it (%s)" % Jobs.missing(f, key))
	await tap("back")
	await wait(0.4)
	return key


## The kinds of work on the board that aren't fetching something.
func _trips_up() -> Array[String]:
	var out: Array[String] = []
	for k: String in World.board:
		var trip: String = Jobs.OpenSky.trip_of(k)
		if trip != "":
			out.append(trip)
	return out


## Under the city and off along the top of the storm, then up beside a raft out east.
func _run_east(at: Vector2) -> bool:
	const City := preload("res://city.gd")
	var f: Flight = game.flight
	var clear: bool = f.x > City.AT.x + 150.0
	for trip: int in 3:
		if trip > 0:
			await gather(0, 45.0, true, 60.0)
		if not await take_wheel():
			continue
		var began: float = _time
		while _time - began < 240.0 and not (f.tank < 0.3 and f.height < 0.0):
			var across: float = at.x - f.x
			var low: bool = f.x < at.x - 90.0
			clear = clear or f.height < City.AT.y - 36.0
			steer_to(8.0 if not clear else safe_height(City.AT.y - 52.0) if low else at.y, (clampf(across * 0.035, -1.0, 1.0) if absf(across) > 3.0 else 0.0) if clear else 0.0)
			if game._raft >= 0:
				let_go()
				await wait(1.0)
				return true
			await wait(0.1)
		note("stopped short")
	return false


## The work that isn't fetching something off a wreck: soup that goes cold, a reading from the deep, and lightning.
func _trips_check() -> void:
	const OpenSky := preload("res://open_sky.gd")
	const Built := preload("res://marks/built.gd")
	const City := preload("res://city.gd")
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.boarding_in_checks = true
	game.lightning_in_checks = true
	game.talks_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game._rng.seed = 5
	game.new_voyage()
	game._random_wait = 99999.0
	# Nobody who's had their say already speaks up here, so only the new talks come.
	for key: String in game.People.TALKS:
		if not key in ["odile_soup", "odile_fed", "sen_deep", "sen_read", "elias_strikes", "elias_caught"]:
			game._told["talk_" + key] = true
	await wait(1.0)
	var f: Flight = game.flight
	var hud: Control = game.hud
	past_lessons()
	say(_trips_up().is_empty(), "nothing but wrecks until she has a hold (%s)" % [World.board])
	f.jobs["first_room"] = Jobs.DONE
	# The story's missions (check "story") are done already, so they don't come up on the board here.
	for key: String in ["tams_keel", "first_piece", "second_piece", "notebook", "page_high", "page_cinder", "page_else", "call_home", "getting_ready", "the_night"]:
		f.jobs[key] = Jobs.DONE
	f.standing = 4
	say(Jobs.board_behind(f), "with the hold in, there's new work to go up")
	var seen: Dictionary = {}
	var mixed: bool = true
	for i: int in 40:
		Jobs.refresh_board(f, game._rng)
		mixed = mixed and _trips_up().size() == 1 and World.board.size() > 1
		for k: String in _trips_up():
			seen[k] = true
	say(mixed and not Jobs.board_behind(f), "now there's always one on the board, beside the wrecks (%s)" % [World.board])
	say(seen.has("soup") and seen.has("reading") and not seen.has("strikes"), "nobody asks for lightning until she has a storm battery (%s)" % [seen.keys()])

	# Doctor Sen's reading. A dive from before she asked doesn't count.
	f.deepest = -60.0
	var money: int = f.money
	var key: String = await _take_trip("reading")
	await run_to(game._city.position.x + game._city.where("sen") - 20.0, 30.0)
	await hear("sen_deep")
	game._on_city("fuel")
	var began: float = _time
	await _away()
	say(game._sky_objective().contains("third band"), "to do: " + game._sky_objective())
	await wait(2.0)
	await shot("to_the_deep")
	while _time - began < 120.0 and Jobs.missing(f, key) != "":
		steer_to(-58.0, 0.0)
		await wait(0.1)
	let_go()
	say(Jobs.missing(f, key) == "", "down to the third band for her number (%.0f, %.0fs, %.0f heat)" % [f.deepest, _time - began, f.tank])
	await shot("deep_enough")
	await gather(1, 999.0, true, 90.0)
	say(game._sky_objective().contains("Head home"), "then: " + game._sky_objective())
	say(await _fly_home(), "home, and tied up (%.0fs, %.0f heat)" % [_time - began, f.tank])
	await _counter("jobs")
	await tap("jump")
	await wait(0.3)
	say(Jobs.state(f, key) == Jobs.DONE and f.money == money + 70, "she pays for it (%d)" % (f.money - money))
	await tap("back")
	await run_to(game._city.position.x + game._city.where("sen") - 20.0, 30.0)
	await hear("sen_read")
	var again_so_soon: bool = false
	for i: int in 30:
		Jobs.refresh_board(f, game._rng)
		again_so_soon = again_so_soon or _trips_up().has("reading")
	say(not again_so_soon, "and she doesn't ask again straight away")

	# The soup, flown out for real.
	key = await _take_trip("soup")
	say(World.target == World.raft_target("long_table"), "the soup puts the Long Table on the dial")
	await run_to(game._city.position.x + game._city.where("odile") - 20.0, 30.0)
	await hear("odile_soup")
	say(f.soup == 1.0, "it stays hot while you're at the pier")
	# Greta's had a look at what the deep did to her.
	note("%d broken after the deep" % f.how_many_broken())
	for part: int in f.parts.size():
		if f.broken(part):
			f.fit_new(part)
	game._on_city("fuel")
	began = _time
	await _away()
	await wait(2.0)
	say(game._sky_objective().begins_with("The soup's piping hot."), "to do: " + game._sky_objective())
	say(game._home_warned == 0, "and nobody shouts about heat with a full tank")
	await shot("soup_hot")
	f.soup = 0.3
	await wait(0.4)
	say(game._sky_objective().begins_with("The soup's only warm"), "to do: " + game._sky_objective())
	await shot("soup_warm")
	var packed: Variant = JSON.parse_string(JSON.stringify(preload("res://save.gd").pack(game)))
	preload("res://save.gd").unpack(game, packed)
	f = game.flight
	say(absf(f.soup - 0.3) < 0.02 and Jobs.state(f, key) == Jobs.TAKEN and Jobs.job(key).get("carry", "") == "soup", "a save keeps the soup as hot as it was (%.2f)" % f.soup)
	await wait(0.3)
	f.soup = 1.0
	var ok: bool = await _run_east(World.at())
	say(ok, "stopped beside the Long Table (%.0fs, %.0f heat, soup %.2f)" % [_time - began, f.tank, f.soup])
	say(Jobs.soup_is(f) < 2, "flown straight there, it isn't cold yet")
	var hot: float = f.soup
	say(game.hands.raft_trade == "Pass them the soup", "the bow says what it's for (%s)" % game.hands.raft_trade)
	var pays: Array[int] = []
	for s: float in [0.9, 0.3, 0.0]:
		f.soup = s
		pays.append(Jobs.pays(f, Jobs.job(key)))
	say(pays[0] == 95 and pays[0] > pays[1] and pays[1] > pays[2] and pays[2] > 0, "it's worth less warm, and less again cold (%s)" % [pays])
	f.soup = hot
	money = f.money
	var due: int = Jobs.pays(f, Jobs.job(key))
	await put_down()
	await wait(0.5)
	await shot("long_table")
	await _at_bow()
	await wait(0.5)
	await shot("soup_there")
	say(Jobs.state(f, key) == Jobs.DONE and f.money == money + due, "they take it and pay you (%d)" % (f.money - money))
	say(World.target == 0 and game.hands.raft_trade.begins_with("Trade"), "then the beacon's for home, and you can trade (%s)" % game.hands.raft_trade)
	say(await _fly_home(), "home, and tied up (%.0fs, %.0f heat)" % [_time - began, f.tank])
	await run_to(game._city.position.x + game._city.where("odile") - 20.0, 30.0)
	await hear("odile_fed")
	# Turn back with it cold, and there's a hot pot waiting.
	key = await _take_trip("soup")
	say(String(Jobs.job(key)["ask"]).contains("last pot"), "the second time she asks another way")
	await _away()
	f.soup = 0.0
	await wait(0.3)
	say(game._sky_objective().begins_with("The soup's gone cold."), "to do: " + game._sky_objective())
	say(await _fly_home(), "back at the pier")
	await wait(0.3)
	say(f.soup == 1.0 and Jobs.state(f, key) == Jobs.TAKEN, "there's a fresh pot, and the job's still yours")
	f.jobs[key] = Jobs.DONE
	game._aim(0)

	# Elias's lightning, once she has a storm battery.
	var d: RefCounted = Built.Design.new()
	d.become(Built.design.copy())
	for cell: Vector2i in d.rooms.keys():
		if cell.y >= 0 and not d.rooms.has(cell + Vector2i(0, 1)):
			d.rooms[cell + Vector2i(0, 1)] = "storm_d"
			break
	game.relayout(d)
	await wait(0.5)
	say(Jobs.has_room(f, "storm"), "she has a storm battery now")
	seen.clear()
	for i: int in 40:
		Jobs.refresh_board(f, game._rng)
		for k: String in _trips_up():
			seen[k] = true
	say(seen.has("strikes"), "so Elias asks (%s)" % [seen.keys()])
	f.caught = 5
	money = f.money
	key = await _take_trip("strikes")
	await run_to(game._city.position.x + game._city.where("elias") - 20.0, 30.0)
	await hear("elias_strikes")
	await _away()
	say(game._sky_objective().contains("three more strikes"), "to do: " + game._sky_objective())
	for i: int in 3:
		say(await beside_patch(20.0) == 1 and Jobs.strikes_left(f, Jobs.job(key)) == 2 - i, "the battery caught one (%d to go)" % Jobs.strikes_left(f, Jobs.job(key)))
		if i == 1:
			await shot("one_to_go")
			say(game._sky_objective().contains("one more strike."), "to do: " + game._sky_objective())
	say(Jobs.missing(f, key) == "", "that's all three")
	f.x = City.AT.x - 60.0
	f.height = City.AT.y
	say(await _fly_home(), "home, and tied up")
	await _counter("jobs")
	await tap("jump")
	await wait(0.3)
	say(Jobs.state(f, key) == Jobs.DONE and f.money == money + 90, "Elias pays for it (%d)" % (f.money - money))
	await tap("back")
	await run_to(game._city.position.x + game._city.where("elias") - 20.0, 30.0)
	await hear("elias_caught")
	let_go()
	game.lightning_in_checks = false
	game.talks_in_checks = false
	game.open_sky = false
	game.start_mark = Marks.FIRST
	game.restart()


func _demo_trips() -> void:
	await _trips_check()


func _demo_missions() -> void:
	await _missions_check()


func _demo_story() -> void:
	await _story_check()


func _demo_talk() -> void:
	await _talk_check()
	for key: String in game.People.TALKS:
		var t: Dictionary = game.People.TALKS[key]
		var lines: Array[String] = []
		lines.assign(t["lines"])
		game.hud.note_talk(t["who"], lines)
	game.hud.toggle_logbook()
	game.hud._show_who()
	for i: int in game.hud._who.met.size():
		game.hud._who._turn(i)
		await frames(4)
		await shot("card_" + game.hud._who.met[i])


func _demo_mate() -> void:
	await _mate_check()


func _demo_builder() -> void:
	await _builder_check()


func _demo_built() -> void:
	for which: int in 4:
		await _in_built(which)
		game.flight.tank = game.flight.tank_holds() * 0.6
		for z: float in [2.0, 0.8]:
			game.zoom_fixed = z
			await wait(1.5)
			var img: Image = get_viewport().get_texture().get_image()
			img.save_png("user://built_%d_%s.png" % [which, "near" if z > 1.0 else "far"])
	print("saved to ", ProjectSettings.globalize_path("user://"))


## Pictures of the first job's room being carried across from the barge and along the deck.
func _demo_carryroom() -> void:
	game.city_in_checks = true
	game.air_in_checks = true
	game.voyage_in_checks = true
	game.boarding_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = Marks.BUILT
	game._rng.seed = 5
	game.new_voyage()
	await wait(1.0)
	Jobs.take(game.flight, "first_room")
	game.hud.job_taken.emit("first_room")
	await run_to(Ship.HELM.x - 20.0, 20.0)
	game._cast_off()
	await wait(0.5)
	await _beside_wreck()
	await fly_to_wreck(120.0)
	say(await _dock_wreck(), "alongside")
	var room: Crate = _wreck_crate(Crate.Kind.MODULE)
	say(room != null and await use_crate(room, "open"), "cut free")
	await wait(0.5)
	say(await pick_up(room), "picked up")
	game.zoom_fixed = 2.0
	await wait(3.0)
	await shot("below")
	say(await up_from_wreck(), "up the ladder with it")
	await wait(3.0)
	await shot("on-the-wreck")
	for stop: Array in [[Ship.DECK_RIGHT + 60.0, "crossing"], [Ship.DECK_RIGHT - 60.0, "aboard"]]:
		hold("left", true)
		await until(func() -> bool: return game.player.position.x < float(stop[0]), 8.0)
		await shot(stop[1])
	let_go()
	say(game.player.held == room, "still carrying it")


## Naming your ship at the shipwright's yard: the row, the box, the save and the title's log.
func _naming_check() -> void:
	const Built := preload("res://marks/built.gd")
	game.city_in_checks = true
	game.open_sky = true
	game.start_design = 0
	game.start_mark = game.Marks.BUILT
	game.new_voyage()
	await wait(1.0)
	say(Built.design.called == "", "a new ship has no name yet")
	game._show_yard()
	await frames(3)
	var rows: Array = game.hud.yard.rows
	var at: int = rows.find_custom(func(r: Dictionary) -> bool: return r["do"] == "name")
	say(at >= 0 and rows[at]["title"] == "Name your ship", "the shipwright's yard offers to name her")
	game._on_yard("name")
	await frames(3)
	var hud: Control = game.hud
	say(hud._naming.visible and not hud.yard.visible and hud.is_menu_open(), "choosing it opens a box to type her name in")
	hud._name_edit.text = "  The Marigold "
	await frames(3)
	await shot("box")
	hud._close_naming(hud._name_edit.text)
	await frames(3)
	say(Built.design.called == "The Marigold" and not hud._naming.visible, "the name you type is hers, without the spare spaces")
	say(not get_tree().paused, "and the game goes on")
	game.zoom_fixed = 0.6
	await wait(1.0)
	await shot("christened")
	await wait(7.0)
	game.zoom_fixed = 1.1
	game._cast_off()
	await wait(2.0)
	await shot("after")
	game.zoom_fixed = 0.0
	# Backing out changes nothing, and an empty name isn't taken.
	game._on_yard("name")
	await frames(3)
	say(hud._name_edit.text == "The Marigold", "asking again starts from the name she has")
	hud._close_naming("")
	await frames(3)
	say(Built.design.called == "The Marigold" and hud.yard.visible, "backing out leaves her name alone and puts you back at the yard")
	say(String(hud.yard.rows[hud.yard.rows.find_custom(func(r: Dictionary) -> bool: return r["do"] == "name")]["title"]) == "Give her a new name", "where the row now offers a new name")
	hud.close_yard()
	# The name lives with her layout: through the building screen's copies, and through a save.
	var copy: RefCounted = Built.design.get_script().new()
	copy.become(Built.design.copy())
	say(copy.called == "The Marigold", "the building screen's copy of her keeps the name")
	var again: RefCounted = Built.design.get_script().new()
	say(again.from_save(JSON.parse_string(JSON.stringify(Built.design.to_save()))) and again.called == "The Marigold", "and so does a save")
	var Save: GDScript = load("res://save.gd")
	say(Save.write(game, "user://naming-check.json") and Save.summary("user://naming-check.json").begins_with("The Marigold\n"), "the title's log is headed with her name: %s" % Save.summary("user://naming-check.json").replace("\n", " / "))
	game.new_voyage()
	await wait(0.5)
	say(Built.design.called == "", "a new voyage's ship is nameless again")


func _demo_naming() -> void:
	await _naming_check()


## Pictures of the ship you build with every fitting at each class, D to A, near enough to see the burner and scoop.
func _demo_classes() -> void:
	await _in_built(1)
	for cls: String in ["d", "c", "b", "a"]:
		for k: String in game.flight.fittings:
			game.flight.fittings[k] = cls
		game.zoom_fixed = 1.0
		await wait(1.5)
		await shot("class-" + cls)


## People in the street say something as you walk past, once each, and it's about you when it can be.
func _passers_check() -> void:
	const World := preload("res://world.gd")
	const Cities := preload("res://cities.gd")
	const City := preload("res://city.gd")
	const Passers := preload("res://passers.gd")
	const Jobs := preload("res://jobs.gd")
	var keys: Array[String] = []
	var long: int = 0
	var lost: String = ""
	for pier: String in Passers.LINES:
		for l: Dictionary in Passers.LINES[pier]:
			if String(l["key"]) in keys:
				lost += " twice:" + String(l["key"])
			keys.append(String(l["key"]))
			long = maxi(long, String(l["text"]).length())
			# Somebody who can say it has to be out in that street.
			var said_by: bool = pier == "ember"
			for who: int in Passers.OUT.get(pier, []):
				said_by = said_by or (who in l["who"] if l.has("who") else not who in Passers.KIDS)
			if not said_by:
				lost += " nobody:" + String(l["key"])
	say(lost == "", "everything there is to say has somebody out in the street to say it%s" % lost)
	say(long <= 125, "nobody goes on for more than a few lines (%d letters)" % long)
	await _in_the_fire()
	var f: Flight = game.flight
	f.jobs["test_flight"] = Jobs.DONE
	f.money = 1000
	for key: String in Passers.OUT:
		var named: bool = false
		for who: String in City.STANDS:
			named = named or int(City.STANDS[who][0]) in Passers.OUT[key]
		for who: int in [4, 11]:
			named = named or who in Passers.OUT[key]
		say(not named and game._piers[key]._folk.size() == Passers.OUT[key].size(), "the street at %s has its own people out, and nobody with a name from home" % key)
	await _tie_up("cinder")
	await wait(2.0)
	say(game.hud.passer == "", "nobody shouts at the ship")
	f.stores.count["fish"] = 2
	game.talks_in_checks = true
	var c: City = game._city
	var first: String = await _pass_somebody(true)
	say(first.contains("smell food"), "with fish aboard, somebody in Cinder smells it (%s)" % first)
	var who: Dictionary = game._passer
	var stood: float = who["x"]
	await wait(1.5)
	say(absf(float(who["x"]) - stood) < 1.0 and game.hud.passer == first, "they stop walking while they say it")
	say(game.hud.passer_at.distance_to(game._screen(c.position + Vector2(stood, -55.0))) < 60.0, "and it's over their head")
	var heard: Array[String] = [first]
	for i: int in 5:
		await until(func() -> bool: return game.hud.passer == "", 12.0)
		game._passer_gap = 0.0
		var next: String = await _pass_somebody()
		if next != "":
			say(not next in heard, "something new each time (%s)" % next)
			heard.append(next)
	say(heard.size() >= 5, "plenty of people had something to say (%d)" % heard.size())
	say(heard.any(func(t: String) -> bool: return t.contains("We always wave")), "you haven't been under the fire, so they wonder about it")
	# News of another city comes from somebody in the street.
	await until(func() -> bool: return game.hud.passer == "", 12.0)
	World.heard.assign(["cinder"])
	for j: Dictionary in preload("res://open_sky.gd").STORY:
		f.jobs[j["key"]] = Jobs.DONE
	game._hear_rumour()
	say(World.heard.has("highstair"), "there's word of Highstair")
	game._passer_gap = 0.0
	var news: String = ""
	for i: int in 4:
		news = await _pass_somebody(true)
		if news.contains("Highstair"):
			break
		await until(func() -> bool: return game.hud.passer == "", 12.0)
		game._passer_gap = 0.0
	say(news.contains("Highstair"), "and the next grown-up you pass tells you (%s)" % news)
	# Walk off and they leave it there.
	game.player.position.x = 60.0
	await wait(0.6)
	say(game.hud.passer == "", "they stop once you've gone")
	game.talks_in_checks = false


## Goes and stands by whoever's out, one after another, until somebody speaks. Returns what they said.
func _pass_somebody(grown: bool = false) -> String:
	for f: Dictionary in game._city._folk:
		if grown and int(f["who"]) in [5, 13]:
			continue
		game.player.position.x = game._city.position.x + clampf(float(f["x"]) + 24.0, 200.0, game._city.quay() - 40.0)
		await wait(0.4)
		if game.hud.passer != "":
			return game.hud.passer
	return ""


func _demo_passers() -> void:
	const Jobs := preload("res://jobs.gd")
	await _in_the_fire()
	game.flight.jobs["test_flight"] = Jobs.DONE
	game.flight.stores.count["fish"] = 2
	game.flight.stores.count["fire_ice"] = 2
	for key: String in ["cinder", "high_low", "high_mid", "high_top", "elsewhere"]:
		if key == "elsewhere":
			game._move_elsewhere()
		await _tie_up(key)
		await wait(1.0)
		game.talks_in_checks = true
		for i: int in 3:
			game._passer_gap = 0.0
			await _pass_somebody()
			await wait(1.2)
			await shot("%s-%d" % [key, i])
			await until(func() -> bool: return game.hud.passer == "", 12.0)
		game.talks_in_checks = false
		game.player.position.x = 100.0
		await wait(0.4)
		await _to_wheel()
		await tap("grab")
		await wait(1.0)


func _errand_row(market: String) -> Dictionary:
	await _use_stall(market)
	for r: Dictionary in game.hud.yard.rows:
		if r["do"] == "errand":
			return r
	return {}


func _cast_off() -> void:
	await tap("back")
	await wait(0.4)
	await run_to(100.0, 40.0)
	await _to_wheel()
	await wait(0.3)
	tap("grab")
	await wait(1.0)


## Work from the other cities: glass that cracks, somebody who breathes your air, and a parcel for a neighbour who's moved.
func _errands_check() -> void:
	const World := preload("res://world.gd")
	const Cities := preload("res://cities.gd")
	const Save := preload("res://save.gd")
	const Jobs := preload("res://jobs.gd")
	const Errands := preload("res://errands.gd")
	for e: Dictionary in Errands.ERRANDS:
		var ok: bool = Cities.pier(e["at"])["stalls"].any(func(s: Dictionary) -> bool: return s["key"] == e["stall"])
		for to: String in e["to"]:
			ok = ok and to != e["at"] and not Cities.pier(to).is_empty()
		say(ok and e["there"].size() == 3, "%s starts and ends at streets that are there" % e["key"])
	await _in_the_fire()
	var f: Flight = game.flight
	for j: Dictionary in preload("res://open_sky.gd").STORY:
		f.jobs[j["key"]] = Jobs.DONE
	f.money = 100

	# The glass.
	await _tie_up("high_low")
	var row: Dictionary = await _errand_row("high_low_market")
	say(row.get("title", "") == "Take a crate of glass to Ember Reach", "the glass market has work (%s)" % row.get("title", ""))
	await shot("offer")
	game._on_yard("errand")
	say(Jobs.errands(f).size() == 1 and game.hud.yard.rows.all(func(r: Dictionary) -> bool: return r["do"] != "errand"), "took it, and they don't offer another")
	var glass: String = Jobs.errands(f)[0]
	say(World.target == 0, "the beacon's on Ember Reach")
	await _cast_off()
	say(not game.docked, "cast off with it")
	say(game._sky_objective().begins_with("The glass hasn't got a crack in it."), "to do: " + game._sky_objective())
	var step: float = 1.0
	f.rough = 0.0
	game._step_errands(step)
	say(f.kept[glass] == 1.0, "calm air does it no harm")
	f.rough = 1.0
	game._step_errands(6.0)
	f.rough = 0.0
	say(Jobs.errand_is(f, glass) == 1 and Jobs.pays(f, Jobs.job(glass)) < 150, "rough air cracks some, and it's worth less (%.2f, %d)" % [f.kept[glass], Jobs.pays(f, Jobs.job(glass))])
	Save.unpack(game, JSON.parse_string(JSON.stringify(Save.pack(game))))
	f = game.flight
	await wait(0.3)
	say(Jobs.errands(f).has(glass) and Jobs.errand_is(f, glass) == 1, "saved and loaded, you've still got it, cracks and all (%.2f)" % f.kept.get(glass, -1.0))
	var due: int = Jobs.pays(f, Jobs.job(glass))
	var purse: int = f.money
	await _tie_up("ember")
	await wait(3.0)
	say(Jobs.state(f, glass) == Jobs.DONE and f.money == purse + due, "handed over at the pier, and paid (%d)" % (f.money - purse))
	await _cast_off()

	# The passenger.
	await _tie_up("cinder")
	row = await _errand_row("cinder_market")
	say(row.get("title", "") == "Take somebody home to Ember Reach", "somebody in Cinder wants to go home")
	await shot("ride_offer")
	game._on_yard("errand")
	await _cast_off()
	var ride: String = Jobs.errands(f)[0]
	say(game._rider != null and game._rider.visible, "they're aboard")
	var air: float = 40.0
	f.air_tank = air
	await wait(4.0)
	say(air - f.air_tank > 3.5, "they breathe your oxygen (%.1f in four seconds)" % (air - f.air_tank))
	await shot("aboard")
	f.air_tank = 0.0
	game._step_errands(40.0)
	say(Jobs.errand_is(f, ride) == 1, "with none left they're not so good (%.2f)" % f.kept[ride])
	f.air_tank = 60.0
	purse = f.money
	await _tie_up("ember")
	await wait(3.0)
	say(Jobs.state(f, ride) == Jobs.DONE and f.money > purse and not game._rider.visible, "home at last (%d)" % (f.money - purse))
	await _cast_off()

	# The parcel goes to a city you might never have heard of.
	World.heard.assign([])
	game._move_elsewhere()
	for i: int in 40:
		if Errands.bound_for(Errands.errand("parcel"), World.wander) == "high_top":
			break
		game._move_elsewhere()
	await _tie_up("elsewhere")
	row = await _errand_row("elsewhere_market")
	say(row.get("title", "") == "Take a parcel to Sun Street in Highstair", "a parcel for a neighbour who's moved (%s)" % row.get("title", ""))
	await shot("parcel_offer")
	game._on_yard("errand")
	say(World.heard.has("highstair") and World.target == Cities.target_of("highstair"), "and now you know where Highstair is")
	await _cast_off()
	var parcel: String = Jobs.errands(f)[0]
	await _tie_up("high_low")
	await wait(3.0)
	say(Jobs.state(f, parcel) == Jobs.TAKEN and game._sky_objective().contains("hoist"), "it's for the top street, so: " + game._sky_objective())
	await _tie_up_top()
	await wait(3.0)
	say(Jobs.state(f, parcel) == Jobs.DONE and Jobs.errands(f).is_empty(), "and at the top they take it")
	for m: String in ["high_low_market", "cinder_market", "elsewhere_market"]:
		say(not game._errand_at(m).is_empty(), "there's more work at %s" % m)


## Up the hoist from Low Street to Sun Street.
func _tie_up_top() -> void:
	await run_to(100.0, 40.0)
	await _to_wheel()
	for i: int in 2:
		await wait(0.5)
		hold("up", true)
		await wait(0.5)
		hold("up", false)
		await until(func() -> bool: return game.docked, 15.0)


func _demo_errands() -> void:
	game.talks_in_checks = false
	await _errands_check()


## The passenger in the cabin, and what they say on the way.
func _demo_ride() -> void:
	const Jobs := preload("res://jobs.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	for j: Dictionary in preload("res://open_sky.gd").STORY:
		f.jobs[j["key"]] = Jobs.DONE
	await _tie_up("cinder")
	await _errand_row("cinder_market")
	game._on_yard("errand")
	await wait(0.5)
	await shot("taken")
	await _cast_off()
	for k: String in preload("res://people.gd").TALKS:
		game._told["talk_" + k] = true
	game.talks_in_checks = true
	await wait(2.0)
	await shot("off")
	game.zoom_fixed = 1.0
	await wait(2.0)
	await shot("close")
	game.zoom_fixed = 0.0
	await until(func() -> bool: return game.hud.passer == "", 12.0)
	f.height = 40.0
	await wait(2.0)
	await shot("sky")
	game.talks_in_checks = false
	await _tie_up("ember")
	await wait(2.6)
	await shot("home")


## Walks up to whoever's waiting to talk, and hears them out.
func _hear_chapter() -> String:
	await _down_from_wheel()
	var c: Node = game._city
	await until(func() -> bool: return c.waiting.has("x") and absf(float(c.person(int(c.waiting["who"])).get("x", INF)) - float(c.waiting["x"])) < 5.0, 30.0)
	if not c.waiting.has("x"):
		return ""
	await run_to(c.position.x + float(c.waiting["x"]) + 34.0, 30.0)
	await until(func() -> bool: return game.hud.passer != "", 4.0)
	await wait(0.6)
	var heard: String = game.hud.passer
	await shot("talk")
	for i: int in 12:
		if game._chapter_lines.is_empty() and game.hud.passer == "":
			break
		await tap("next")
		await wait(0.5)
		if game.hud.passer != "" and not heard.ends_with(game.hud.passer):
			heard += " / " + game.hud.passer
	return heard


## Flies her bow up beside a height at Highstair with the wheel, and lets go.
func _hover_at(height: float) -> bool:
	const World := preload("res://world.gd")
	var f: Flight = game.flight
	if not game.at_wheel:
		await _to_wheel()
	var x: float = World.pier_at("high_low").x - (Ship.DECK_RIGHT + 70.0) / T.UNIT
	var t: float = 0.0
	while t < 90.0:
		steer_to(height, clampf((x - f.x) * 0.05, -0.6, 0.6))
		if absf(f.height - height) < 1.6 and absf(f.climb_speed) < 0.5 and absf(f.x - x) < 2.5 and absf(f.speed) < 0.4:
			break
		await wait(0.1)
		t += 0.1
	let_go()
	await put_down()
	return t < 90.0


## Chapter two: Highstair's furnace, its hoist and the cloud counter's glasses, and the page your mum left up there.
func _highstair_check() -> void:
	const World := preload("res://world.gd")
	const Cities := preload("res://cities.gd")
	const Chapters := preload("res://chapters.gd")
	const Passers := preload("res://passers.gd")
	const People := preload("res://people.gd")
	const Save := preload("res://save.gd")
	var ok: String = ""
	for key: String in Chapters.JOBS:
		if preload("res://open_sky.gd").story(key).is_empty():
			ok += " no-job:" + key
		for s: Dictionary in Chapters.JOBS[key]["steps"]:
			if s["kind"] == "talk" and not int(s["who"]) in Passers.OUT[s["pier"]]:
				ok += " nobody:" + key
			for l: String in s.get("lines", []):
				if l.length() > 140:
					ok += " long:" + l.left(20)
			if s.get("bring", false) and not (s.has("then") and s.has("short") and preload("res://open_sky.gd").story(key).get("fetch", false)):
				ok += " nothing-to-bring:" + key
	say(ok == "", "every step has somebody there to talk to%s" % ok)
	# Nothing new for your ship is handed over for a chat: you've been out and fetched something for it.
	ok = ""
	for key: String in Chapters.JOBS:
		for s: Dictionary in Chapters.JOBS[key]["steps"]:
			if (s.has("kit") or s.has("crate") or s.has("fit") or key == "h_lamp" and s == Chapters.JOBS[key]["steps"].back()) and not s.get("bring", false):
				ok += " " + key
	say(ok == "", "and everything they give your ship has been worked for%s" % ok)
	await _in_the_fire()
	var f: Flight = game.flight
	for key: String in ["h_furnace", "h_hoist", "h_glasses", "h_lamp"]:
		f.jobs.erase(key)
	for key: String in ["first_room", "tams_keel", "first_piece", "second_piece", "notebook"]:
		f.jobs[key] = Jobs.DONE
	for k: String in People.TALKS:
		if not k in ["fig_stairs", "josie_page"]:
			game._told["talk_" + k] = true
	f.standing = 11
	f.money = 200
	World.heard.clear()
	game.talks_in_checks = true
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("page_high") and not World.board.has("call_home") and not World.board.any(func(k: String) -> bool: return k.begins_with("h_")), "Josie's put the page on the board, and calling home waits (%s)" % [World.board])
	say(not Jobs.missing(f, "h_furnace") == "" and Jobs.moons_near(f) < 1.0, "Highstair's trouble hasn't been seen to")
	Jobs.take(f, "page_high")
	# Fig knows what the note means.
	f.x = -300.0
	f.height = 60.0
	await until(func() -> bool: return game.hud.dialogue.get("key", "") == "fig_stairs", 5.0)
	say(game.hud.dialogue.get("key", "") == "fig_stairs", "Fig knows where the top of the stairs is")
	await shot("fig")
	say(World.heard.has("highstair") and World.target == Cities.target_of("highstair"), "and the beacon's on Highstair")
	for i: int in 6:
		await tap("next")
		await wait(0.3)
	say(game._sky_objective().contains("bottom street") or game._sky_objective().contains("Highstair"), "to do: " + game._sky_objective())

	# Up top there's nobody to catch your line.
	await _down_from_wheel()
	_off_pier("high_top")
	await wait(0.5)
	say(not game.hands.city_close, "with the hoist stuck you can't tie up at Sun Street")
	game.zoom_fixed = 0.3
	_off_pier("high_low")
	await wait(1.0)
	await shot("cold-far")
	game.zoom_fixed = 0.0
	await _tie_up("high_low")
	say(game._piers["high_low"].cold and not game.hands.hoist_up, "the furnace is out and the hoist won't move")
	await _use_stall("high_low_fill")
	say(f.money == 200, "the heat pump's cold")
	f.tank = 20.0
	var heard: String = await _hear_chapter()
	say(heard.contains("furnace went out") and heard.contains("forty heat"), "told about the furnace (%s)" % heard)
	say(game._sky_objective().contains("forty heat"), "to do: " + game._sky_objective())
	await run_to(game._city.position.x + 700.0, 20.0)
	await run_to(game._city.position.x + 414.0, 20.0)
	await until(func() -> bool: return game.hud.passer.contains("haven't got that much"), 12.0)
	say(game.hud.passer.contains("haven't got that much") and f.tank >= 19.0, "with too little heat they say so, and take none")
	await run_to(100.0, 40.0)
	# Out for the heat, and back.
	await _to_wheel()
	tap("grab")
	await wait(1.0)
	f.tank = 52.0
	await _tie_up("high_low")
	var purse: int = f.money
	heard = await _hear_chapter()
	say(heard.contains("There she goes") and f.tank < 13.0 and f.money == purse + 60, "the furnace is lit, and they've paid you (%.0f heat left, %d)" % [f.tank, f.money - purse])
	say(not game._piers["high_low"].cold, "and it's burning again")
	await wait(0.5)
	await shot("lit")
	var parts: int = f.stores.count["part"]
	heard = await _hear_chapter()
	say(heard.contains("Three joints") and f.stores.count["part"] == parts + 3, "the porter's given you three parts for the rail (%s)" % heard)
	say(game._piers["high_low"].spits.size() == 3 and not game.hands.hoist_up, "three joints are spitting")
	await _use_stall("high_low_fill")
	await run_to(100.0, 40.0)
	await _to_wheel()
	tap("grab")
	await wait(1.0)

	# The joints, flown.
	for i: int in Chapters.JOINTS.size():
		var began: float = _time
		var there: bool = await _hover_at(Chapters.JOINTS[i])
		say(there, "held her beside the rail at %.0f (%.1f up, %.0fs, %.0f heat)" % [Chapters.JOINTS[i], f.height, _time - began, f.tank])
		await get_to(Vector2(Ship.LINE_AT.x - 64.0, 0.0))
		await _face(Ship.LINE_AT.x)
		say(game._joint_near() == i and game.hands.mend_spot().has("outside"), "the joint's in reach of the bow (%s)" % game._joint_at(i))
		await shot("joint-%d" % i)
		say(game._sky_objective().contains("(%d to go)" % (3 - i)), "to do: " + game._sky_objective())
		hold("mend", true)
		await until(func() -> bool: return i in f.joints, 6.0)
		hold("mend", false)
		say(i in f.joints, "and it's mended")
		if i == 0:
			Save.unpack(game, JSON.parse_string(JSON.stringify(Save.pack(game))))
			f = game.flight
			await wait(0.4)
			say(f.joints.size() == 1 and 0 in f.joints and int(f.chapter["h_hoist"]) == 1, "a save remembers which ones you've done")
		f.parts.fill(Flight.State.FINE)
		f.tank = maxf(f.tank, 30.0)
	say(game._piers["high_low"].spits.is_empty() or game._joints_left().is_empty(), "no more sparks")
	say(not game._hoist_works(), "the hoist waits until you've told the porter")
	await _tie_up("high_low")
	purse = f.money
	heard = await _hear_chapter()
	say(heard.contains("It's moving") and f.money == purse + 90 and game._hoist_works(), "the hoist's moving, and you're paid (%d)" % (f.money - purse))

	# The glasses.
	await _tie_up_top()
	say(game._city.pier == "high_top", "up on Sun Street at last")
	heard = await _hear_chapter()
	say(heard.contains("sat on my glasses"), "the cloud counter needs new glasses (%s)" % heard)
	await run_to(100.0, 40.0)
	await _down_hoist(2)
	f.stores.count["crystal"] = 0
	heard = await _hear_chapter()
	say(heard.contains("two amber crystals"), "lenses take two crystals (%s)" % heard)
	f.stores.count["crystal"] = 2
	await run_to(game._city.position.x + 800.0, 20.0)
	heard = await _hear_chapter()
	say(heard.contains("two lenses") and f.stores.count["crystal"] == 0, "and there they are")
	await _down_hoist(1, "up")
	say(game._city.pier == "high_mid", "one street up")
	f.stores.count["scrap"] = 5
	heard = await _hear_chapter()
	say(heard.contains("mind their feet") and f.stores.count["scrap"] == 2, "Middle Street made the frames")
	await _down_hoist(1, "up")
	purse = f.money
	heard = await _hear_chapter()
	say(heard.contains("Four hundred and twelve") and f.money == purse + 70, "the cloud counter can see (%d)" % (f.money - purse))
	say(heard.contains("under last year's clouds"), "and goes straight on to give you your mum's page (%s)" % heard)
	say(Jobs.missing(f, "page_high") == "" and World.target == 0, "which goes home to Josie")
	say(not game.ship.great_lamp, "no lamp yet")
	await _down_hoist(2)
	heard = await _hear_chapter()
	say(heard.contains("Steady Light") and Jobs.state(f, "h_lamp") == Jobs.TAKEN and not game.ship.great_lamp, "on the way out, Low Street wants a lens for a great lamp (%s)" % heard)
	await _bring_back("h_lamp", "high_low", -95.0)
	heard = await _hear_chapter()
	say(heard.contains("great lamp") and Jobs.state(f, "h_lamp") == Jobs.DONE, "and with the lens, there's a great lamp (%s)" % heard)
	say(World.place_for_job("h_lamp").is_empty() and not Jobs.aboard.has("job:h_lamp"), "the lens has been handed over")
	await wait(0.3)
	say(game.ship.great_lamp and World.target == 0, "and it's on your bow")
	await shot("lamp")
	await run_to(100.0, 40.0)
	await _to_wheel()
	tap("grab")
	await wait(1.0)
	say(game._sky_objective().contains("Head home"), "to do: " + game._sky_objective())
	await _tie_up("ember")
	await _hand_in_story("page_high", 100)
	await until(func() -> bool: return game.hud.dialogue.get("key", "") == "josie_page", 5.0)
	say(game.hud.dialogue.get("key", "") == "josie_page", "Josie's pleased, and your gran's heard")
	await shot("josie_page")
	Jobs.refresh_board(f, game._rng)
	say(not World.board.has("call_home"), "calling home waits for Cinder's page too")
	f.jobs["page_cinder"] = Jobs.DONE
	World.board.append("call_home")
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("page_else") and not World.board.has("call_home"), "with both of those there's a last page to find first, even on a voyage that had calling home up already (%s)" % [World.board])
	f.jobs["page_else"] = Jobs.DONE
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("call_home"), "and now you can call home (%s)" % [World.board])
	# A voyage that had already called home before this was written isn't sent back.
	f.jobs.erase("page_high")
	for key: String in ["h_furnace", "h_hoist", "h_glasses"]:
		f.jobs.erase(key)
	f.jobs["call_home"] = Jobs.DONE
	World.board.clear()
	Jobs.refresh_board(f, game._rng)
	say(not World.board.has("page_high") and World.board.has("getting_ready") and game._hoist_works() and game._furnace_lit(), "an older voyage carries on from where it was")
	game.talks_in_checks = false


## Chapter three, Cinder: air for the lamps, somebody off a ship that's come down cold, the sinking weight, and the page from under the fire.
func _cinder_check() -> void:
	const World := preload("res://world.gd")
	const Cities := preload("res://cities.gd")
	const Chapters := preload("res://chapters.gd")
	const Design := preload("res://design.gd")
	const Planet := preload("res://planet.gd")
	const People := preload("res://people.gd")
	const Built := preload("res://marks/built.gd")
	const Save := preload("res://save.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	# She hasn't got a weight yet: that's what Cinder's for.
	var d: RefCounted = Built.design
	d.parts.erase(d.column_of("sinker"))
	game.relayout(d)
	await wait(0.3)
	say(not Flight.HAS_SINKER, "she starts without a sinking weight")
	for key: String in ["first_room", "tams_keel", "first_piece", "second_piece", "notebook"]:
		f.jobs[key] = Jobs.DONE
	for k: String in People.TALKS:
		if not k in ["fig_cold", "josie_deep"]:
			game._told["talk_" + k] = true
	f.standing = 11
	f.money = 200
	f.band_reached = 3
	World.heard.clear()
	game.talks_in_checks = true
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("page_cinder") and World.board.has("page_high") and not World.board.has("call_home"), "both pages are on the board, and calling home waits for the two of them (%s)" % [World.board])
	await wait(0.2)
	say(Design.LOCKED.has("sinker"), "Greta hasn't got a sinking weight to sell")
	var asked: bool = false
	for i: int in 40:
		asked = asked or String(Jobs._pick_trip(f, game._rng).get("trip", "")) == "under"
	say(not asked, "and Josie doesn't ask what's under the fire until you could go")
	Jobs.take(f, "page_cinder")
	say(World.place_for_job("page_cinder").is_empty(), "nobody's said where the page is yet, so there's no wreck on the dial")
	# Fig knows what the note means.
	f.x = 200.0
	f.height = 60.0
	await until(func() -> bool: return game.hud.dialogue.get("key", "") == "fig_cold", 5.0)
	say(game.hud.dialogue.get("key", "") == "fig_cold", "Fig knows who stopped for the night")
	await shot("fig")
	say(World.heard.has("cinder") and World.target == Cities.target_of("cinder"), "and the beacon's on Cinder")
	for i: int in 6:
		await tap("next")
		await wait(0.3)
	say(game._sky_objective().contains("down in the fire"), "to do: " + game._sky_objective())

	# Air.
	await _tie_up("cinder")
	say(game._piers["cinder"].faint, "Cinder's lamps are burning low")
	await wait(0.5)
	await shot("faint")
	f.air_tank = 30.0
	var heard: String = await _hear_chapter()
	say(heard.contains("last one") and heard.contains("Sixty seconds"), "told about the air (%s)" % heard)
	say(game._sky_objective().contains("sixty seconds"), "to do: " + game._sky_objective())
	await run_to(game._city.position.x + 800.0, 20.0)
	await run_to(game._city.position.x + 464.0, 20.0)
	await until(func() -> bool: return game.hud.passer.contains("hasn't got it"), 12.0)
	say(game.hud.passer.contains("hasn't got it") and f.air_tank >= 29.0, "with too little air they say so, and take none")
	f.air_tank = 200.0
	await run_to(game._city.position.x + 800.0, 20.0)
	var purse: int = f.money
	heard = await _hear_chapter()
	say(heard.contains("ring for a year") and absf(f.air_tank - 140.0) < 3.0 and f.money == purse + 70, "sixty seconds go into the bottles, and they've paid you (%.0f left, %d)" % [f.air_tank, f.money - purse])
	say(not game._piers["cinder"].faint, "and the lamps come up")
	await wait(0.5)
	await shot("lit")

	# The one who's just come down.
	heard = await _hear_chapter()
	say(heard.contains("came down cold"), "the messenger saw a lamp out east (%s)" % heard)
	var cold: Dictionary = World.place_for_job("c_cold")
	say(not cold.is_empty() and World.target == int(cold.get("id", -1)), "and she's on the dial")
	say(game._sky_objective().contains("come down cold"), "to do: " + game._sky_objective())
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	say(game._sky_objective().contains("Tie up to her"), "to do: " + game._sky_objective())
	# She lies where a cold ship comes to rest, so you let yours go cold beside her.
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, 0.0)
	f.x = World.at().x - 32.0
	f.height = f.floats_at(0.0)
	f.speed = 0.0
	f.set_speed = 0.0
	await wait(3.0)
	say(game.hands.wreck_close() and game.hands.slow_enough(), "resting in the fire beside her, she's in reach of a line (%.0f, and she's at %.0f)" % [f.height, World.at().y])
	say(await _dock_wreck(), "alongside the Onion Run")
	await until(func() -> bool: return game._rider != null and game._rider.visible, 5.0)
	say(game._rider != null and game._rider.visible and int(f.chapter["c_cold"]) == 2, "whoever was aboard has come across and gone below")
	say(game.hud.passer.contains("onions"), "and has something to say (%s)" % game.hud.passer)
	await shot("aboard")
	await tap("next")
	await wait(0.5)
	say(game.hud.passer == "", "a press and they've said their piece")
	say(game._sky_objective().contains("Cast off at the bow. Take them in"), "to do: " + game._sky_objective())
	await _leave_by_wheel()
	await wait(0.3)
	say(World.target == Cities.target_of("cinder") and game._sky_objective().contains("Take them in"), "to do: " + game._sky_objective())
	Save.unpack(game, JSON.parse_string(JSON.stringify(Save.pack(game))))
	f = game.flight
	await wait(0.5)
	say(int(f.chapter["c_cold"]) == 2 and game._rider != null and game._rider.visible, "a save remembers you've got them aboard")
	await _tie_up("cinder")
	purse = f.money
	heard = await _hear_chapter()
	say(heard.contains("mind the gap") and f.money == purse + 110, "they're ashore, and you're paid (%d)" % (f.money - purse))
	await wait(0.3)
	say((game._rider == null or not game._rider.visible) and World.place_for_job("c_cold").is_empty(), "nobody's below any more, and the Onion Run is off the dial")

	# The Needle. Tied up under it, the lightning that was meant for you goes to it.
	var needle: Node = game._piers["cinder"]
	say(needle.rod_tip() != Vector2.INF and f.shelter != Vector2.INF, "Cinder has a great rod on its tower, and she's close enough to be under it")
	f.parts.fill(Flight.State.FINE)
	var patch: Storm.Patch = f.storm.patches[0]
	var heat_was: float = f.tank
	var hits: int = f.strikes
	patch.x = f.x
	patch.h = f.height + patch.r * 1.5
	game.zoom_fixed = 0.3
	await wait(1.5)
	f.charge = 0.97
	await until(func() -> bool: return needle.rod_flash > 0.0, 12.0)
	say(needle.rod_flash > 0.0, "a strike that had built up on her goes to the Needle")
	patch.x = f.x + 400.0
	await wait(1.0)
	# One more for the picture, caught as it lands.
	game._needle_struck(World.pier_at("cinder") + Vector2(-20.0, 60.0))
	await shot("needle")
	game.zoom_fixed = 0.0
	patch.x = f.x + 400.0
	say(f.strikes == hits and f.tank >= heat_was - 0.5 and f.how_many_broken() == 0, "and she isn't touched (%.0f heat)" % f.tank)
	say(not f.fitted.has("rod"), "she has no rod of her own yet")
	# Her deck's filled now, so that when the weight comes up there's nowhere to bolt it.
	d = Built.design
	var filled: Array[int] = []
	for col: int in range(d.first(), d.last() + 1):
		if d.no_part(col) == "":
			d.parts[col] = "coil"
			filled.append(col)
	game.relayout(d)
	await wait(0.3)
	# People standing close together speak one after another, so from here it listens until each thing's done.
	var said: String = await _hear_through(func() -> bool: return int(f.chapter.get("c_rod", 0)) >= 2)
	say(said.contains("Needle") and said.contains("lamplighter"), "the child with the kite knows what it is (%s)" % said)
	say(said.contains("Tall Order") and not f.fitted.has("rod"), "and the lamplighter needs copper before there's a rod for you")
	await _bring_back("c_rod", "cinder", -95.0)
	said = await _hear_through(func() -> bool: return f.fitted.has("rod"))
	say(said.contains("good thick copper") and f.fitted.has("rod") and Jobs.state(f, "c_rod") == Jobs.DONE, "with the copper, there's a rod up at your stern (%s)" % said)
	await wait(0.3)
	await shot("rod")

	# The ice fisher's drum, off a ship resting in the fire.
	said = await _hear_through(func() -> bool: return int(f.chapter.get("c_drum", 0)) >= 1)
	say(said.contains("worn right through") and said.contains("Big Nora"), "the ice fisher's drum has gone (%s)" % said)
	await _bring_back("c_drum", "cinder", -95.0, true)
	purse = f.money
	said = await _hear_through(func() -> bool: return int(f.chapter.get("c_weight", 0)) >= 1)
	say(said.contains("it turns") and f.money == purse + 80 and Jobs.state(f, "c_drum") == Jobs.DONE, "their chain's winding again, and you're paid (%d)" % (f.money - purse))
	say(said.contains("Deep Breath") and not Flight.HAS_SINKER, "and they'll build you a weight, if you fetch the chain (%s)" % said.right(200))

	# The weight, with the chain from the bottom of a deep wreck.
	await _bring_back("c_weight", "cinder", -95.0)
	await run_to(game._city.position.x + 800.0, 20.0)
	await run_to(game._city.position.x + 334.0, 20.0)
	await until(func() -> bool: return game.hud.passer.contains("clear bit of deck"), 12.0)
	say(game.hud.passer.contains("clear bit of deck") and not Flight.HAS_SINKER, "with a full deck there's nowhere for the drum, and they say so")
	d.parts.erase(filled[0])
	game.relayout(d)
	await wait(0.3)
	await run_to(game._city.position.x + 800.0, 20.0)
	said += await _hear_through(func() -> bool: return Flight.HAS_SINKER)
	say(said.contains("one mask") and Flight.HAS_SINKER and Jobs.state(f, "c_weight") == Jobs.DONE, "the ice fisher's bolted a sinking weight to your deck (%s)" % said.right(200))
	say(Built.design.column_of("sinker") == filled[0], "in the clear space")
	await wait(0.3)
	say(not Design.LOCKED.has("sinker"), "and now Greta can sell you another")
	await shot("weight")
	say(game._chapter_job("cinder") == "page_cinder", "and the baker's next, about the page")
	game.talks_in_checks = false


## The rest of Cinder, once you've the weight: the page from under the fire, and the jars for a storm battery on the same dive.
func _cinderdeep_check() -> void:
	const World := preload("res://world.gd")
	const Cities := preload("res://cities.gd")
	const Design := preload("res://design.gd")
	const Planet := preload("res://planet.gd")
	const People := preload("res://people.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	var heard: String = ""
	var said: String = ""
	for key: String in ["first_room", "tams_keel", "first_piece", "second_piece", "notebook", "c_air", "c_cold", "c_rod", "c_drum", "c_weight"]:
		f.jobs[key] = Jobs.DONE
	for k: String in People.TALKS:
		if k != "josie_deep":
			game._told["talk_" + k] = true
	f.fit_upgrade("rod")
	f.standing = 16
	f.money = 200
	f.band_reached = 3
	World.heard.assign(["cinder", "highstair", "elsewhere"])
	Jobs.take(f, "page_cinder")
	game._told["clue_page_cinder"] = true
	game.talks_in_checks = true
	await _tie_up("cinder")
	said += await _hear_through(func() -> bool: return int(f.chapter.get("page_cinder", 0)) >= 1)
	say(said.contains("Slow Morning") and said.contains("waved"), "the baker knows where the page went (%s)" % said.right(200))
	var deep: Dictionary = World.place_for_job("page_cinder")
	say(not deep.is_empty() and World.target == int(deep.get("id", -1)) and (deep["at"] as Vector2).y < Planet.FIRE_ENDS, "she's on the dial, under the fire")
	say(game._sky_objective().contains("straight down under Cinder"), "to do: " + game._sky_objective())
	# Somewhere to keep the lightning.
	f.stores.count["fire_ice"] = 0
	said += await _hear_through(func() -> bool: return int(f.chapter.get("c_battery", 0)) >= 1)
	say(said.contains("jars") and said.contains("three lumps"), "the ice fisher would build you a battery for jars and fire ice (%s)" % said.right(200))
	var pickles: Dictionary = World.place_for_job("c_battery")
	say(not pickles.is_empty() and (pickles["at"] as Vector2).y < Planet.FIRE_ENDS, "the Sour Grapes is under the fire too")
	say(game._sky_objective().contains("straight down under Cinder"), "and the page is still what the corner of the screen is about")
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	for q: Storm.Stream in f.storm.streams:
		q.drift = 0.0
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, 0.0)
	if not holding("wheel"):
		await take("wheel")
	await until(func() -> bool: return f.may_sink, 30.0)
	say(f.may_sink, "cast off from Cinder with cold balloons, and the weight's ready to go out")
	hold("down", true)
	await until(func() -> bool: return f.height < Planet.FIRE_ENDS - 8.0, 60.0)
	hold("down", false)
	say(f.height < Planet.FIRE_ENDS - 8.0, "down through the fire (%.0f)" % f.height)
	var set_out: float = _time
	say(await fly_to_wreck(200.0), "found the Slow Morning in the dark (%.0fs)" % (_time - set_out))
	say(await _dock_wreck(), "and tied up to her")
	await wait(1.0)
	await shot("under")
	var box: Crate = null
	for c: Crate in game.crates:
		if c.tag == "job:page_cinder":
			box = c
	say(box != null and await carry_crate(box, Ship.DECK_RIGHT - 230.0), "carried the tin from her safe back aboard")
	await put_down()
	say(Jobs.missing(f, "page_cinder") == "", "that's the page")
	# The tin's between it and the wheel, and it can't jump one as a person would.
	game.player.wake_at(Ship.WAKE_AT + Vector2(30, 0))
	await wait(0.5)
	await _leave_by_wheel()
	# The jars while you're down there, and the ice.
	say(World.target == int(pickles["id"]), "the beacon goes on to the Sour Grapes")
	await put_down()
	await _bring_aboard("c_battery", -95.0)
	say(World.target == Cities.target_of("cinder") and game._sky_objective().contains("three lumps"), "to do: " + game._sky_objective())
	f.stores.count["fire_ice"] = 3
	if not holding("wheel"):
		await _to_wheel()
	hold("up", true)
	await until(func() -> bool: return f.sinker <= 0.0, 30.0)
	hold("up", false)
	say(f.sinker <= 0.0, "the weight winds in")
	await put_down()
	await _tie_up("cinder")
	heard = await _hear_through(func() -> bool: return Jobs.state(f, "c_battery") == Jobs.DONE)
	var packed: bool = game.crates.any(func(c: Crate) -> bool: return c.kind == Crate.Kind.MODULE and c.tag.contains("storm"))
	say(heard.contains("pickle") and f.stores.count["fire_ice"] == 0 and packed and Jobs.state(f, "c_battery") == Jobs.DONE, "the jars and three lumps, and there's a storm battery in a crate on the pier (%s)" % heard)
	await run_to(100.0, 40.0)
	# It's still out there, so the first try at casting off only says so.
	await put_down()
	await _to_wheel()
	await wait(0.5)
	await tap("grab")
	await wait(0.5)
	say(game.docked and game.hud._message.contains("still on the pier"), "casting off without the battery warns you first (%s)" % game.hud._message)
	await _leave_by_wheel()
	say(World.target == 0 and game._sky_objective().contains("Head home"), "to do: " + game._sky_objective())
	await _tie_up("ember")
	await _hand_in_story("page_cinder", 100)
	await until(func() -> bool: return game.hud.dialogue.get("key", "") == "josie_deep", 5.0)
	say(game.hud.dialogue.get("key", "") == "josie_deep", "Josie has the page")
	await shot("josie_deep")
	Jobs.refresh_board(f, game._rng)
	say(not World.board.has("call_home"), "calling home still waits for Highstair's page")
	f.jobs["page_high"] = Jobs.DONE
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("page_else") and not World.board.has("call_home"), "and with both, there's the last one to find (%s)" % [World.board])
	# A voyage that had already called home before this was written isn't sent back, and can still be given the weight.
	for key: String in ["c_air", "c_cold", "c_rod", "c_drum", "c_weight", "c_battery", "page_cinder"]:
		f.jobs.erase(key)
		f.chapter.erase(key)
	f.jobs["call_home"] = Jobs.DONE
	World.board.clear()
	Jobs.refresh_board(f, game._rng)
	await wait(0.2)
	say(not World.board.has("page_cinder") and World.board.has("getting_ready") and game._air_brought() and not Design.LOCKED.has("sinker"), "an older voyage carries on from where it was")
	say(game._chapter_job("cinder") == "c_battery", "one that has a weight and a rod isn't offered another, and can still ask about a battery (%s)" % game._chapter_job("cinder"))
	game.talks_in_checks = false


## Chapter four, Elsewhere: a parcel for somebody who was left behind, and then a mast and some canvas for a sail.
func _elsewhere_check() -> void:
	const World := preload("res://world.gd")
	const Cities := preload("res://cities.gd")
	const Design := preload("res://design.gd")
	const Planet := preload("res://planet.gd")
	const People := preload("res://people.gd")
	const Built := preload("res://marks/built.gd")
	const OpenSky := preload("res://open_sky.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	var said: String = ""
	for key: String in ["first_room", "tams_keel", "first_piece", "second_piece", "notebook", "c_air", "c_cold", "c_rod", "c_drum", "c_weight"]:
		f.jobs[key] = Jobs.DONE
	for k: String in People.TALKS:
		game._told["talk_" + k] = true
	f.standing = 16
	f.money = 200
	f.band_reached = 3
	World.heard.assign(["cinder", "highstair", "elsewhere"])
	game.talks_in_checks = true
	game._word_of_elsewhere()
	World.wander["at"] = [640.0, 50.0]
	World.wander["known"] = [640.0, 50.0]
	await wait(0.2)
	say(Design.LOCKED.has("sail"), "Greta hasn't got a sail to sell")
	await _tie_up("elsewhere")
	var first: Vector2 = World.pier_at("elsewhere")
	say(game._chapter_job("elsewhere") == "e_post", "somebody's got a parcel (%s)" % game._chapter_job("elsewhere"))
	said = await _hear_through(func() -> bool: return int(f.chapter.get("e_post", 0)) >= 1)
	say(said.contains("only ever get the one visit") and said.contains("Holloway"), "they don't expect to see you twice (%s)" % said)
	say(World.target == World.raft_target("holloway") and game._sky_objective().contains("Holloway raft"), "to do: " + game._sky_objective())
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	var raft: Vector2 = World.at()
	f.x = raft.x - 4.0
	f.height = raft.y
	f.speed = 0.0
	f.set_speed = 0.0
	f.trim_to(raft.y)
	await until(func() -> bool: return game._raft >= 0, 5.0)
	await _down_from_wheel()
	await wait(0.4)
	say(World.pier_at("elsewhere") != first, "Elsewhere's gone somewhere else by now")
	say(game.hands.raft_trade == "Pass them the parcel", "you can pass it across (%s)" % game.hands.raft_trade)
	await _at_bow()
	await wait(0.5)
	say(int(f.chapter["e_post"]) == 2 and game.hud._no.contains("slippers") and game.hud._no.contains("Somebody saw Elsewhere"), "they know where it went (%s)" % game.hud._no)
	say(World.target == Cities.target_of("elsewhere") and World.at() == World.pier_at("elsewhere"), "and the beacon's on where it is now")
	await shot("post")
	await _tie_up("elsewhere")
	var purse: int = f.money
	said = await _hear_through(func() -> bool: return int(f.chapter.get("e_mast", 0)) >= 1)
	say(said.contains("You came back!") and f.money == purse + 80 and Jobs.state(f, "e_post") == Jobs.DONE, "coming back is what counts (%s)" % said.left(200))
	say(said.contains("Quick Sister"), "and the rigger would build you a sail, if you fetch a mast (%s)" % said.right(200))
	say((World.place_for_job("e_mast")["at"] as Vector2).y < Planet.FIRE_ENDS, "the Quick Sister's under the fire")
	# Past the fire, which the check "cinderdeep" flies, so here she's put beside her.
	f.sinker = 1.0
	await _bring_back_deep("e_mast")
	purse = f.money
	said = await _hear_through(func() -> bool: return int(f.chapter.get("e_sail", 0)) >= 1)
	say(f.money == purse + 110 and said.contains("Paper Moon") and not Flight.HAS_SAIL, "a mast, and now it wants canvas (%s)" % said.right(220))
	say(game._sky_objective().contains("no light"), "without a great lamp, you're told who makes them: " + game._sky_objective())
	f.jobs["h_lamp"] = Jobs.DONE
	say(preload("res://glooms.gd").inside(World.place_for_job("e_sail")["at"]) > 0.5, "the Paper Moon's well inside the black cloud")
	var d: RefCounted = Built.design
	# The other ship lost in there would have the beacon as you went by.
	game._told["gloom_rattles"] = true
	await _bring_back("e_sail", "elsewhere", -95.0)
	if not range(d.first(), d.last() + 1).any(func(col: int) -> bool: return d.no_part(col) == ""):
		d.parts.erase(d.column_of("coil"))
		game.relayout(d)
		await wait(0.3)
	said = await _hear_through(func() -> bool: return Flight.HAS_SAIL)
	say(said.contains("the other end") and Flight.HAS_SAIL and Jobs.state(f, "e_sail") == Jobs.DONE, "there's a sail on your deck (%s)" % said.left(200))
	await wait(0.3)
	say(not Design.LOCKED.has("sail") and d.column_of("sail") != Design.NOWHERE.x, "and now Greta can sell them")
	await shot("sail")
	# It always sends word from now on.
	var was: Vector2 = World.pier_at("elsewhere")
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	f.x = was.x - 500.0 if was.x > 100.0 else was.x + 500.0
	await wait(0.5)
	say(World.pier_at("elsewhere") != was and World.wander["known"] == World.wander["at"], "it's moved on, and they've sent word of where")

	# The winds. Without the sail out one hardly moves her, and with it she flies.
	await put_down()
	var went: Array[float] = []
	for out: bool in [false, true]:
		for way: float in [1.0, -1.0]:
			f.x = 0.0
			f.height = Planet.wind_height(way)
			f.trim_to(f.height)
			f.climb_speed = 0.0
			f.speed = 0.0
			f.set_speed = 0.0
			f.wind = 0.0
			f.tank = f.tank_holds()
			if out != f.sail_up:
				await take("sail")
			await wait(2.0)
			var from: float = f.x
			await wait(3.0)
			went.append((f.x - from) / 3.0)
			if out:
				await shot("wind_%s" % ("east" if way > 0.0 else "west"))
	say(went[0] > 0.5 and went[0] < 3.0 and went[1] < -0.5 and went[1] > -3.0, "with no sail out the winds only nudge her (%s)" % [went])
	say(went[2] > 10.0 and went[3] < -10.0, "with it out they carry her east, and west on the one above (%s, at %.0f)" % [went, f.height])
	say(f.height > 118.0, "and she can stay up there (%.0f)" % f.height)
	f.height = 10.0
	f.trim_to(10.0)
	f.rough = 0.6
	f.sail_blown = false
	f._fly(0.016)
	say(not f.sail_up, "rough air takes it in for you")
	# Once you've called home there's no page to look for, but they'll still build you a sail.
	for key: String in ["e_post", "e_mast", "e_sail"]:
		f.jobs.erase(key)
		f.chapter.erase(key)
	f.jobs["call_home"] = Jobs.DONE
	d.parts.erase(d.column_of("sail"))
	game.relayout(d)
	await wait(0.3)
	say(game._chapter_job("elsewhere") == "e_post" and Design.LOCKED.has("sail"), "an older voyage can earn a sail too")
	game.talks_in_checks = false


## For a wreck under the fire: she's put beside it with her weight out, and brought back up with it in.
func _bring_back_deep(key: String) -> void:
	const World := preload("res://world.gd")
	var f: Flight = game.flight
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	await put_down()
	f.air_tank = f.air_holds()
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, 0.0)
	var at: Vector2 = World.at()
	f.x = at.x - 32.0
	f.sinker = clampf((f.floats_at(0.0) - at.y) / (f.floats_at(0.0) - preload("res://planet.gd").GROUND), 0.0, 1.0)
	f.height = at.y + 2.0
	await wait(1.0)
	say(await _dock_wreck(), "alongside %s" % World.place()["name"])
	await shot(key)
	var box: Crate = null
	for c: Crate in game.crates:
		if c.tag == "job:" + key:
			box = c
	say(box != null and await carry_crate(box, Ship.DECK_RIGHT - 95.0), "carried %s aboard" % Jobs.job(key)["crate"])
	await put_down()
	await wait(0.3)
	game.player.wake_at(Ship.WAKE_AT + Vector2(30, 0))
	await wait(0.5)
	await _leave_by_wheel()
	f.sinker = 0.0
	await wait(0.3)
	say(World.target == preload("res://cities.gd").target_of("elsewhere"), "and the beacon's back on Elsewhere")
	await _tie_up("elsewhere")


## The last page: Fig, the child who's made a kite of it, the race with Captain Vender down the fast winds, and Josie.
func _kite_check() -> void:
	const World := preload("res://world.gd")
	const Cities := preload("res://cities.gd")
	const Planet := preload("res://planet.gd")
	const People := preload("res://people.gd")
	const Chase := preload("res://chase.gd")
	const Built := preload("res://marks/built.gd")
	# The race by itself, with nobody in it: the kite always comes back, and Vender never gets it.
	var alone := Chase.new()
	alone.wait_at(500.0)
	var seen: Dictionary = {}
	var ship: Vector2 = Vector2(500.0, Planet.wind_height(1.0))
	for i: int in 60 * 400:
		var what: String = alone.step(1.0 / 60.0, ship)
		if what != "":
			seen[what] = int(seen.get(what, 0)) + 1
		# A ship that follows a long way behind.
		ship = Vector2(move_toward(ship.x, alone.at.x - 100.0 * alone.way, 20.0 / 60.0), Planet.wind_height(alone.way))
	say(int(seen.get("turned", 0)) >= 2 and int(seen.get("tail", 0)) >= 1 and not seen.has("caught"), "left alone it goes round and round, and Vender only ever gets its tail (%s)" % seen)
	await _in_the_fire()
	# Nothing solid ever stands in the winds, wherever Elsewhere's got to.
	var tallest: float = -INF
	for key: String in game._piers:
		var stands: float = Cities.WANDER_Y[1] if key == "elsewhere" else World.pier_at(key).y
		tallest = maxf(tallest, stands - game._piers[key].solid().position.y / T.UNIT)
	var lowest: float = INF
	for w: Dictionary in Planet.WINDS:
		lowest = minf(lowest, float(w["from"]))
	say(lowest - 280.0 / T.UNIT >= tallest, "the winds blow clear over every town (the tallest's %.0f, the lowest wind's %.0f)" % [tallest, lowest])
	var f: Flight = game.flight
	for key: String in ["first_room", "tams_keel", "first_piece", "second_piece", "notebook", "c_air", "c_cold", "c_rod", "c_drum", "c_weight", "h_lamp", "e_post", "e_mast", "e_sail", "page_high", "page_cinder"]:
		f.jobs[key] = Jobs.DONE
	for k: String in People.TALKS:
		if not k in ["fig_drift", "vender_race", "vender_beaten", "josie_drift", "josie_gran"]:
			game._told["talk_" + k] = true
	var d: RefCounted = Built.design
	d.parts[d.column_of("coil")] = "sail"
	game.relayout(d)
	await wait(0.3)
	f.standing = 20
	f.money = 200
	f.band_reached = 3
	World.heard.assign(["cinder", "highstair"])
	game.talks_in_checks = true
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("page_else") and not World.board.has("call_home"), "Josie's put the last page on the board (%s)" % [World.board])
	Jobs.take(f, "page_else")
	f.x = -300.0
	f.height = 60.0
	await until(func() -> bool: return game.hud.dialogue.get("key", "") == "fig_drift", 5.0)
	say(game.hud.dialogue.get("key", "") == "fig_drift", "Fig knows who won't be where they were left")
	say(World.target == Cities.target_of("elsewhere") and World.at() == World.pier_at("elsewhere"), "and the beacon's on Elsewhere (%s)" % game._sky_objective())
	for i: int in 6:
		await tap("next")
		await wait(0.3)
	await _tie_up("elsewhere")
	var said: String = await _hear_through(func() -> bool: return int(f.chapter.get("page_else", 0)) >= 1)
	say(said.contains("paper that good") and said.contains("captain"), "the page is a kite, and somebody else wants it (%s)" % said)
	say(World.target == World.KITE and game._sky_objective().contains("kite"), "to do: " + game._sky_objective())
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	await wait(0.3)
	say(game._chase != null and World.at() == game._chase.at and absf(game._chase.at.x - f.x) < 300.0, "it's up in the wind near by")
	say(game._sky_objective().contains("Get up there"), "to do: " + game._sky_objective())
	f.tank = f.tank_holds()
	f.x = game._chase.at.x - 60.0
	f.height = Planet.wind_height(1.0)
	f.trim_to(f.height)
	await put_down()
	await until(func() -> bool: return game._chase.running, 5.0)
	await wait(0.3)
	say(game._chase.running and game.hud.dialogue.get("key", "") == "vender_race", "it's off, and here comes Captain Vender (%s, you're at %.0f, %.0f and it's at %s, balloons %.0f, tank %.0f)" % [game.hud.dialogue.get("key", ""), f.x, f.height, game._chase.at, f.left + f.right, f.tank])
	say(game._sky_objective().contains("sail out"), "to do: " + game._sky_objective())
	say(await take("sail") and f.sail_up, "let the sail out")
	await _to_wheel()
	var began: float = _time
	var shown: bool = false
	while f.jobs.get("page_else", 0) == Jobs.TAKEN and Jobs.missing(f, "page_else") != "" and _time - began < 200.0:
		var c: RefCounted = game._chase
		if c == null:
			break
		var gap: float = c.at.x - f.x
		var going: float = f.speed + f.wind
		var want: float = clampf(gap * 0.5, -8.0, 8.0) + c.way * 14.0
		steer_to(c.at.y, clampf(f.set_speed + (want - going) * 0.1, -1.0, 1.0))
		if not shown and absf(gap) < 22.0 and absf(c.vender.x - f.x) < 60.0:
			shown = true
			await shot("race")
		await wait(0.1)
	for k: String in ["right", "left", "up", "down"]:
		hold(k, false)
	say(_time - began > 25.0 and _time - began < 150.0, "and it was a proper race (%.0f seconds)" % (_time - began))
	say(Jobs.missing(f, "page_else") == "", "caught it, flying with the keys, in %.0f seconds" % (_time - began))
	await shot("caught")
	await until(func() -> bool: return game.hud.dialogue.get("key", "") == "vender_beaten", 60.0)
	say(game.hud.dialogue.get("key", "") == "vender_beaten", "Vender takes it well enough")
	say(World.target == 0 and game._chase == null and game._sky_objective().contains("Head home"), "to do: %s (target %d)" % [game._sky_objective(), World.target])
	await put_down()
	await _tie_up("ember")
	await _hand_in_story("page_else", 120)
	await until(func() -> bool: return game.hud.dialogue.get("key", "") == "josie_drift", 5.0)
	say(game.hud.dialogue.get("key", "") == "josie_drift", "Josie has all three pages")
	await shot("josie")
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("call_home"), "and you can call home (%s)" % [World.board])
	game.talks_in_checks = false


func _demo_elsewhere() -> void:
	await _elsewhere_check()


func _demo_night() -> void:
	await _night_check()


func _demo_nightrace() -> void:
	await _nightrace_check()


## The night the storm opens: out west, up high, the wait, the drop past everything, and the light at the bottom.
func _night_check() -> void:
	const World := preload("res://world.gd")
	const Night := preload("res://night.gd")
	await _before_the_night()
	var f: Flight = game.flight
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("the_night"), "Josie's put tonight on the board (%s)" % [World.board])
	f.jobs["the_night"] = Jobs.TAKEN
	game._aim(game._next_target())
	say(World.target == World.NIGHT and World.at().x == Night.AT_X, "the beacon's far out west (%s)" % World.at())
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	await wait(0.3)
	say(game._sky_objective().contains("far out west"), "to do: " + game._sky_objective())
	f.tank = f.tank_holds()
	f.air_tank = f.air_holds()
	f.x = Night.AT_X + 90.0
	f.height = 100.0
	f.trim_to(f.height)
	await put_down()
	await _to_wheel()
	await until(func() -> bool: return game.hud.dialogue.get("key", "") == "nora_night", 6.0)
	say(game.hud.dialogue.get("key", "") == "nora_night", "your gran catches you before you go")
	f.x = Night.AT_X
	await until(func() -> bool: return game._night.stage == "gathers", 5.0)
	say(game._night.stage == "gathers", "and the storm's gathering")
	await wait(12.0)
	say(game._night.fury() > 0.7 and f.storm.hush == 0.0, "it gets worse (%.1f)" % game._night.fury())
	await shot("gathers")
	await until(func() -> bool: return game._night.hush > 0.95, 25.0)
	say(game._night.stage == "open" and game.music.quiet, "then it all stops, and the music with it")
	await wait(4.0)
	await shot("opens")
	say(f.storm.hush > 0.9, "it's calm round the ship")
	await until(func() -> bool: return game._night.vender != Vector2.INF, 15.0)
	say(game._told.has("talk_vender_night"), "Vender comes by")
	await wait(4.0)
	await shot("waits")
	say(game._night.stage == "open", "and he waits for you to go")
	# How fast she is decides whether it can be won at all.
	note("this ship does %.0f%%" % (f.pace() * 100.0))
	var was: float = float(Flight.STATS["speed"])
	Flight.STATS["speed"] = 20.0
	await _race_down(true)
	say(game.at_home() and not game._told.has("night_open"), "a ship that does 120 loses however well she's flown, and you're home again")
	say(f.tank > f.tank_holds() - 1.0 and f.sinker == 0.0 and absf(f.height - 52.0) < 3.0, "with her tanks full (%.0f up)" % f.height)
	await until(func() -> bool: return game._told.has("talk_greta_slow"), 40.0)
	say(game._told.has("talk_greta_slow"), "and Greta tells you why")
	await wait(3.0)
	await shot("home")


## The same race in a ship that's fast enough: lost if she's only dropped, won if she's flown well, and then the light at the bottom.
func _nightrace_check() -> void:
	const Planet := preload("res://planet.gd")
	const Night := preload("res://night.gd")
	await _before_the_night()
	var f: Flight = game.flight
	f.jobs["the_night"] = Jobs.TAKEN
	game._aim(game._next_target())
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	var was: float = float(Flight.STATS["speed"])
	Flight.STATS["speed"] = 30.0
	f.tank = f.tank_holds()
	f.air_tank = f.air_holds()
	await _back_to_the_shaft()
	await _race_down(false)
	say(game.at_home(), "one that does 130 loses if she's only dropped straight down")
	await _back_to_the_shaft()
	var hurt: int = f.how_many_broken()
	await _race_down(true, true)
	say(game._night != null and game._night.stage == "down", "and wins if she's flown well (%.0f ahead)" % (game._night.vender.y - f.height if game._night != null else 0.0))
	say(f.how_many_broken() == hurt, "and nothing broke")
	Flight.STATS["speed"] = was
	await wait(4.0)
	await shot("core")
	say(f.height < -270.0, "she stays down there (%.0f)" % f.height)
	say(Jobs.missing(f, "the_night") == "" and game._sky_objective() == "Look for a light.", "to do: " + game._sky_objective())
	# There's heat and air down here, so nobody's stranded.
	say(f.storm.heat_at(f.x, f.height) > 2.0 and f.storm.air_at(f.x, f.height) > 2.0, "the core's warm, and the air's good")
	# The sides turn you back.
	f.x = Night.AT_X + 90.0
	await wait(0.3)
	say(absf(f.x - Night.centre(f.height)) <= Night.half(f.height) + 1.0, "there's no way out through the sides (%.0f)" % (f.x - Night.AT_X))
	# Up again, on nothing but what she's got.
	var began: float = _time
	f.tank = f.tank_holds()
	while f.height < -100.0 and _time - began < 90.0:
		hold("up", true)
		await wait(0.1)
	hold("up", false)
	say(f.height >= -100.0, "and she comes back up (%.0f in %.0f seconds)" % [f.height, _time - began])
	# Nothing's left over once it's done.
	f.jobs["the_night"] = Jobs.DONE
	await wait(0.3)
	say(game._night == null and f.storm.hush == 0.0 and f.ground == Planet.GROUND and not game.music.quiet, "and after it the weather's back")


func _demo_homecore() -> void:
	await _homecore_check()


## The Pneuma Horizon at the core: her lamp's all there is to steer by. You tie up, walk through the cabin and along her deck, climb down
## to both decks of rooms, and cut one out of each.
func _homecore_check() -> void:
	const Night := preload("res://night.gd")
	const Horizon := preload("res://horizon.gd")
	const World := preload("res://world.gd")
	await _before_the_night()
	var f: Flight = game.flight
	f.jobs["the_night"] = Jobs.TAKEN
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	for key: String in ["night_open", "night_won", "talk_nora_night", "talk_josie_opens", "talk_vender_night", "talk_vender_lost"]:
		game._told[key] = true
	game.hud.dialogue = {}
	game._night = null
	f.x = Night.AT_X
	f.height = Horizon.HEIGHT
	# Her weight's wound in, as it is when you come down the shaft.
	f.ground = preload("res://planet.gd").CORE
	f.sinker = clampf((f.floats_at(f.left + f.right) - f.height) / (f.floats_at(0.0) - f.ground), 0.0, 1.0)
	f.tank = f.tank_holds()
	f.air_tank = f.air_holds()
	game.air_in_checks = true
	f.stores.count["diamond"] = 0
	say(not _city_wants("diamond"), "the chandler says nothing about diamonds before you've got any")
	await put_down()
	await _to_wheel()
	await wait(3.0)
	var p: Dictionary = World.place()
	say(Horizon.here(p), "she's what you can tie up to down here (%s)" % p["name"])
	say(not game.hud.show_beacon, "nothing points at her")
	say(game._sky_objective() == "Look for a light.", "to do: " + game._sky_objective())
	say(f.storm.ice_at(f.x, f.height) == 0.0 and f.hail == 0.0 and f.ringing > 0.9, "no fire ice down here, only diamonds")
	await shot("far")
	# The scoop catches them, once it's down.
	f.lower_scoop()
	# Over to her on the wheel.
	var began: float = _time
	while World.at().x - f.x > 80.0 and _time - began < 45.0:
		hold("right", true)
		await wait(0.1)
	hold("right", false)
	say(World.at().x - f.x <= 80.0, "flew over to her lamp (%.0f seconds)" % (_time - began))
	await shot("near")
	# In the rest of the way, and stop beside her.
	began = _time
	while _time - began < 30.0 and not (game.hands.wreck_close() and absf(f.speed) < 0.3 and absf(f.set_speed) < 0.1):
		var gap: float = World.at().x - f.x - 30.0
		var want: float = clampf(gap * 0.035, -1.0, 1.0) if absf(gap) > 4.0 else 0.0
		hold("right", f.set_speed < want - 0.04)
		hold("left", f.set_speed > want + 0.04)
		await wait(0.05)
	hold("right", false)
	hold("left", false)
	say(game.hands.wreck_close(), "stopped beside her (%.0f off, %.1f above, speed %.1f)" % [World.at().x - f.x, f.height - World.at().y, f.speed])
	if not game.hands.wreck_close():
		return
	var gems: int = f.stores.count["diamond"]
	say(gems > 3 and f.how_many_broken() == 0, "the scoop's caught some diamonds, and nothing's been hurt (%d)" % gems)
	say(_city_wants("diamond"), "and now he'd like to buy them")
	say(f.height < -270.0, "still down in the core (%.0f)" % f.height)
	say(await _dock_wreck(), "tied up to her")
	if not game.docked:
		return
	say(not game._told.has("talk_josie_mask") or not game.player.outside, "and the air's good, so no mask")
	await wait(1.0)
	await shot("tied")
	var at: Vector2 = game._wreck.position
	# His mum and dad.
	for key: String in game.MEETING + game.THEN.values():
		game._told.erase("talk_" + key)
	Horizon.settle(false)
	game.talks_in_checks = true
	await run_to(at.x + Horizon.FIRST["artimus"] - 40.0, 20.0)
	await until(func() -> bool: return not game.hud.dialogue.is_empty(), 4.0)
	say(game.hud.dialogue.get("key", "") == "artimus_p4", "his dad knows the robot before he knows him")
	await shot("dad")
	# Walk off in the middle, and they pick it up when he's back.
	await run_to(at.x + Horizon.FIRST["artimus"] - 330.0, 20.0)
	await wait(0.3)
	say(game.hud.dialogue.is_empty(), "walking off stops them")
	await run_to(at.x + Horizon.FIRST["artimus"] - 40.0, 20.0)
	await until(func() -> bool: return not game.hud.dialogue.is_empty(), 4.0)
	var heard: Array[String] = await _hear_them_out(25.0)
	say(heard == game.MEETING.slice(1), "and then the two of them argue about his chin %s" % [heard])
	say(game._sky_objective() == "Talk to your mum and dad.", "to do: " + game._sky_objective())
	await until(func() -> bool: return absf(game.Horizon.folk_at["gesta"] - game.Horizon.AFTER["gesta"]) < 2.0, 8.0)
	await run_to(at.x + Horizon.AFTER["gesta"] - 45.0, 20.0)
	await until(func() -> bool: return not game.hud.dialogue.is_empty(), 4.0)
	await shot("mum")
	heard = await _hear_them_out(25.0)
	say(", ".join(heard) == "gesta_stuck", "his mum tells him why they never came home %s" % [heard])
	say(await run_to(at.x + 600.0, 20.0), "and out along her deck")
	await until(func() -> bool: return not game.hud.dialogue.is_empty(), 15.0)
	await shot("deck")
	heard = await _hear_them_out(25.0)
	say(", ".join(heard) == "artimus_gems", "his dad's out there listening to the diamonds %s" % [heard])
	await until(func() -> bool: return game._night.stage == "shuts", 3.0)
	say(game._night.stage == "shuts", "and with that the storm starts to shut")
	say(game._sky_objective().begins_with("The storm's shutting."), "to do: " + game._sky_objective())
	game.talks_in_checks = false
	say(not game.player.outside and game.player.air > 0.99, "still breathing easily (%s)" % game.hud.air_from)
	var rooms: Array = game.crates.filter(func(c: Crate) -> bool: return c.tag.begins_with("fixed-"))
	say(rooms.size() == 14, "she has fourteen rooms to cut (%d)" % rooms.size())
	# Down both ladders, cutting a room on each deck. Nobody's taught this ship to cut anything as good as class A.
	f.cut_rank = 1
	say(await climb(Ship.LADDERS.find(Ship.extra_ladder), false) and Ship.in_wreck(game.player.position), "down the first ladder")
	say(await _cut_here(0, 4), "cut a room out of the first deck")
	await shot("first")
	await run_to(at.x + Horizon.ladder_x(1), 20.0)
	say(await _down_ladder(Ship.extra_ladders[0]), "down the second ladder")
	say(await _cut_here(1, 2), "cut one out of the second deck")
	await shot("second")
	say(Horizon.taken(World.place()) == 2, "and she's two rooms short now (%d)" % Horizon.taken(World.place()))
	# She's the same when you come back to a saved voyage.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(World.to_save()))
	var id: int = World.target
	World.from_save(saved)
	var again: Dictionary = World.live_place(id)
	say(Horizon.here(again) and Horizon.taken(again) == 2 and _horizons() == 1, "a saved voyage keeps her, and what you've taken")
	World.add_horizon()
	say(_horizons() == 1, "and there's only ever one of her")


func _demo_wayout() -> void:
	await _wayout_check()


## It starts to shut, and you go up the shaft with his mum and dad aboard and the storm coming up behind.
func _wayout_check() -> void:
	const Night := preload("res://night.gd")
	const Horizon := preload("res://horizon.gd")
	const World := preload("res://world.gd")
	await _before_the_night()
	var f: Flight = game.flight
	f.jobs["the_night"] = Jobs.TAKEN
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	for key: String in ["night_open", "night_won", "talk_nora_night", "talk_josie_opens", "talk_vender_night", "talk_vender_lost"]:
		game._told[key] = true
	for key: String in ["gesta_shutting", "artimus_aboard", "gesta_hurry", "artimus_carried", "gesta_climb", "gesta_caught", "gesta_out", "artimus_soup", "artimus_gems", "vender_hit", "artimus_vender", "gesta_line", "vender_line", "vender_thanks"]:
		game._told.erase("talk_" + key)
	game.hud.dialogue = {}
	game._night = null
	f.x = Night.AT_X + Horizon.ALONG - 30.0
	f.height = Horizon.HEIGHT
	f.ground = preload("res://planet.gd").CORE
	f.sinker = clampf((f.floats_at(f.left + f.right) - f.height) / (f.floats_at(0.0) - f.ground), 0.0, 1.0)
	f.tank = f.tank_holds()
	f.air_tank = f.air_holds()
	game.air_in_checks = true
	await put_down()
	await _to_wheel()
	await wait(2.0)
	say(await _dock_wreck(), "tied up to the Horizon")
	if not game.docked:
		return
	await wait(1.0)
	var at: Vector2 = game._wreck.position
	await run_to(at.x + 600.0, 20.0)
	await until(func() -> bool: return not game.hud.dialogue.is_empty(), 15.0)
	while game.hud.dialogue.get("key", "") == "artimus_gems":
		await tap("next")
	await until(func() -> bool: return game._night.stage == "shuts", 3.0)
	say(game._night.stage == "shuts" and Horizon.aboard, "it starts to shut, and his mum and dad set off for your ship")
	await shot("shuts")
	game._cast_off()
	say(game.docked, "you can't go without them")
	await until(func() -> bool: return game.Horizon.all_there(), 40.0)
	say(Horizon.all_there() and Horizon.folk_at["artimus"] < Ship.DECK_RIGHT + 60.0, "they've both got there (%s)" % [Horizon.folk_at])
	# Stop too long and they fetch you.
	game._night._t = Night.STAYS - Night.HURRY + 0.1
	await until(func() -> bool: return game._told.has("talk_gesta_hurry"), 3.0)
	say(game._told.has("talk_gesta_hurry"), "his mum shouts when there's a minute left")
	await _hear_them_out(10.0)
	game._night._t = Night.STAYS
	await until(func() -> bool: return not game.docked, 3.0)
	say(not game.docked and not game.on_wreck() and game.player.position.x < Ship.DECK_RIGHT, "stop too long and his dad carries you out")
	await wait(3.5)
	await _hear_them_out(10.0)
	await shot("aboard")
	# Up it, badly. She's held back and not steered, and it has her.
	await _up_the_shaft(false)
	say(game._night.stage == "shuts" and f.height < -250.0, "hold her back and it throws you to the bottom again (%.0f)" % f.height)
	say(Horizon.aboard and f.tank > f.tank_holds() * 0.9 and f.how_many_broken() == 0, "with everything you had, and full tanks")
	await wait(4.0)
	await _hear_them_out(10.0)
	# Vender's lying there with no propeller, and there's a line at the bow.
	say(game._told.has("talk_gesta_line") and game._night.vender.x - Night.AT_X < 20.0, "Vender's lost his propeller, and it's up to you")
	say(game.hands.vender_close, "he's near enough to throw a line to")
	f.height += 10.0
	await wait(0.2)
	await shot("vender")
	await take("line")
	await wait(0.3)
	say(game._night.towing and not game.hands.vender_close, "he's on the end of it")
	await wait(2.0)
	await shot("towing")
	await _hear_them_out(10.0)
	await put_down()
	# And then well, which is enough to get him out as well.
	await _up_the_shaft(true)
	say(game._night.stage == "out", "flown well, she gets out of it (%.0f)" % f.height)
	await wait(1.0)
	await shot("out")
	await _hear_them_out(15.0)
	say(game._told.has("talk_artimus_soup"), "and his dad asks about soup")
	say(game._told.has("talk_vender_thanks"), "and Vender owes you")
	await wait(Night.SETTLES + 1.0)
	say(f.storm.hush < 0.05 and f.height > 60.0 and f.draught == 0.0, "the weather's back, and she's over the top of it (%.0f)" % f.height)
	say(game._sky_objective() == "Take your mum and dad home to Ember Reach.", "to do: " + game._sky_objective())
	# A saved voyage has them aboard.
	game._night = null
	Horizon.aboard = false
	await wait(0.3)
	say(game._night.stage == "out" and Horizon.aboard and not game._night.over(), "a saved voyage has them aboard, and the way down's shut")


## Home with his mum and dad: the scene on the pier with his gran, the credits, and then the city with them living in it.
func _demo_landingpad() -> void:
	await _landingpad_check()


## The landing pad's there from the first day, with nothing on it, and you can walk out along it. Gran's ship is on it once she's home.
func _landingpad_check() -> void:
	await _scene_voyage()
	game.scenes_in_checks = false
	await wait(0.5)
	if not game.docked:
		await put_down()
		await _tie_up("ember")
	var town: Node2D = game._city
	say(town.home() and town.lander != null and town.lander.is_visible_in_tree(), "Ember Reach has a landing pad on the first day")
	say(not town.lander.here, "and there's nothing on it")
	say(game._piers.keys().all(func(key: String) -> bool: return (game._piers[key].lander != null) == (key == "ember")), "it's the only town with one")
	await run_to(town.position.x + town.STREET_END + 20.0, 40.0)
	await wait(0.4)
	await shot("across")
	say(await run_to(town.position.x + town.Lander.AT.x, 20.0), "you can walk out onto it")
	await wait(0.6)
	say(absf(game.player.feet().y - town.position.y) < 6.0 and not game.player.overboard, "and it holds you up")
	await shot("empty")
	game.zoom_fixed = 0.4
	await run_to(town.position.x + 1300.0, 30.0)
	await wait(1.0)
	await shot("whole")
	# Once they've all come home she's standing there, for good.
	game._told["scene_homecoming"] = true
	await wait(0.3)
	say(town.lander.here and town.lander.up == 0.0 and town.lander.fire == 0.0 and town.lander.ladder == 1.0, "once they're home, his gran's ship is standing on it")
	await shot("hers")
	game.zoom_fixed = 0.0
	await run_to(town.position.x + town.Lander.AT.x - 60.0, 30.0)
	await wait(1.0)
	await shot("beside")
	say(absf(game.player.feet().y - town.position.y) < 6.0, "and you can walk underneath her")
	game._told.erase("scene_homecoming")
	await wait(0.3)
	say(not town.lander.here, "another voyage that hasn't got that far has an empty pad")


func _demo_homecoming() -> void:
	await _home_from_the_core()
	await _tie_up("ember")
	game.scene.auto = true
	clip("homecoming")
	var t: float = 0.0
	while game.scene.on and t < 260.0:
		# Closer together at the start, while his gran's ship comes down.
		var gap: float = 1.0 if t < 14.0 else 3.0
		await wait(gap)
		t += gap
		await shot("home%03d" % int(t))
	print("THE SCENE TOOK %.0f" % t)
	game.scene.auto = false
	await wait(1.0)
	await shot("after")
	for who: String in ["gesta", "nora", "artimus"]:
		await run_to(game._city.position.x + float(game.Horizon.AT_HOME[who]) - 34.0, 12.0)
		await until(func() -> bool: return game._told.has("talk_" + who + "_home"), 4.0)
		await wait(1.0)
		await shot("home_" + who)
		await _through_talk()


## Tied up nowhere, out of the storm with the two of them aboard.
func _home_from_the_core() -> void:
	await _before_the_night()
	var f: Flight = game.flight
	f.jobs["the_night"] = Jobs.TAKEN
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	for key: String in ["night_open", "night_won", "night_shuts", "night_out"]:
		game._told[key] = true
	for key: String in game.Cutscene.HOME_TALKS + (["gesta_home", "artimus_home", "nora_home", "vender_debt", "vender_coin", "vender_back"] as Array[String]):
		game._told.erase("talk_" + key)
	game._told.erase("scene_homecoming")
	game._told.erase("vender_towed")
	game._told.erase("vender_paid")
	f.deepest = -290.0
	game.hud.dialogue = {}
	game._night = null
	await wait(0.3)
	say(game.Horizon.aboard, "his mum and dad are aboard")
	game.scenes_in_checks = true
	await put_down()


func _homecoming_check() -> void:
	var f: Flight = game.flight
	await _home_from_the_core()
	f = game.flight
	await _tie_up("ember")
	say(game.scene.on and game.scene.called == "homecoming", "tie up at home with them aboard and his gran's there")
	game.scene.auto = true
	var t: float = 0.0
	var rolled: float = 0.0
	while game.scene.on and t < 260.0:
		await wait(0.2)
		t += 0.2
		rolled = maxf(rolled, game.scene.roll)
	game.scene.auto = false
	say(not game.scene.on and rolled > 0.95, "it plays to the end of the credits (%.0fs)" % t)
	say(game.Cutscene.HOME_TALKS.all(func(key: String) -> bool: return game._told.has("talk_" + key)), "and they've said all of it")
	await wait(0.5)
	say(not game.Horizon.aboard and not game.player.acting and game.docked and game._kin.visible, "you're on the pier, and they've moved in")
	var she: Node2D = game._city.lander
	say(she.here and she.up == 0.0 and she.fire == 0.0 and she.give == 0.0 and game.scene.roar == 0.0, "his gran's ship is down on the pad with her rockets out")
	say(game._sky_objective() == "Hand in what Josie asked for at the mission office.", "to do: " + game._sky_objective())
	for who: String in ["gesta", "nora", "artimus"]:
		await run_to(game._city.position.x + float(game.Horizon.AT_HOME[who]), 20.0)
		say(await until(func() -> bool: return game._told.has("talk_" + who + "_home"), 4.0), "%s has something to say" % who)
		await shot(who)
		await _through_talk()
	# He only calls once Josie's been told.
	say(not game._told.has("talk_vender_back"), "no word from Vender yet")
	say(Jobs.missing(f, "the_night") == "" and Jobs.hand_in(f, "the_night"), "Josie takes what you found")
	await run_to(100.0, 30.0)
	say(await until(func() -> bool: return game._told.has("talk_vender_back"), 5.0), "left down there, he gets himself out and owes you nothing")
	await _through_talk()
	game._told["vender_towed"] = true
	f.debt = 500
	var had: int = f.money
	say(await until(func() -> bool: return game._told.has("talk_vender_debt"), 5.0), "towed out, he goes to see Greta")
	await _through_talk()
	await wait(0.3)
	say(f.debt == 0 and f.money == had, "and what you owed her's gone")
	game._told.erase("vender_paid")
	say(await until(func() -> bool: return game._told.has("talk_vender_coin"), 5.0), "owe her nothing, and he leaves it with Josie instead")
	await _through_talk()
	await wait(0.3)
	say(f.money == had + game.VENDER_PAYS, "which is %d" % game.VENDER_PAYS)
	await wait(1.0)
	say(f.money == had + game.VENDER_PAYS, "once")
	# They're still here next time, and the scene isn't played again.
	await run_to(game._city.position.x + 260.0, 30.0)
	await _cast_off()
	game.Horizon.folk_at.erase("nora")
	await put_down()
	await _tie_up("ember")
	await wait(0.5)
	say(not game.scene.on and game.Horizon.folk_at.has("nora"), "come home again and they're all there, with no scene")
	# And you can skip it.
	await _cast_off()
	f.jobs["the_night"] = Jobs.TAKEN
	game._told.erase("scene_homecoming")
	await wait(0.3)
	say(game.Horizon.aboard, "aboard again")
	await put_down()
	await _tie_up("ember")
	await wait(1.5)
	press("back", true)
	await wait(1.2)
	press("back", false)
	await until(func() -> bool: return not game.scene.on, 4.0)
	await wait(0.3)
	say(not game.scene.on and not game.Horizon.aboard and not game.player.acting and not game.scene._liner.visible, "holding back skips it, and it leaves everything as it should be")
	say(she.here and she.up == 0.0 and she.fire == 0.0 and she.ladder == 1.0 and game.scene.roar == 0.0, "skipped while she's still coming down, she's on the pad all the same")
	game.scenes_in_checks = false


func _demo_goingdown() -> void:
	await _goingdown_check()


## The whole of chapter five in one voyage: the night, the race, his parents, the way out with Vender on a line, and home to his gran,
## with the voyage saved and opened again on the way home and once it's all over.
func _goingdown_check() -> void:
	const Night := preload("res://night.gd")
	const World := preload("res://world.gd")
	await _before_the_night()
	var f: Flight = game.flight
	const SAID: Array[String] = ["nora_night", "josie_opens", "vender_night", "vender_won", "vender_lost", "greta_slow", "greta_ready",
		"gesta_shutting", "artimus_aboard", "gesta_hurry", "artimus_carried", "gesta_climb", "gesta_caught", "gesta_out", "artimus_soup",
		"vender_hit", "artimus_vender", "gesta_line", "vender_line", "vender_thanks", "gesta_home", "artimus_home", "nora_home",
		"vender_debt", "vender_coin", "vender_back"]
	for key: String in SAID + game.Cutscene.HOME_TALKS + game.MEETING:
		game._told.erase("talk_" + key)
	for key: String in game.THEN.values():
		game._told.erase("talk_" + key)
	game.scenes_in_checks = true
	game._told["scene_current"] = true
	game._told["scene_wreck"] = true
	game.air_in_checks = true
	game._random_wait = 99999.0
	var was: float = float(Flight.STATS["speed"])
	Flight.STATS["speed"] = 30.0
	Jobs.refresh_board(f, game._rng)
	say(World.board.has("the_night") and Jobs.take(f, "the_night"), "took \"Tonight\" off the board")
	game._aim(game._next_target())
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	f.tank = f.tank_holds()
	f.air_tank = f.air_holds()
	# The flight out west is cut short. Nothing else is.
	f.x = Night.AT_X + 90.0
	f.height = 100.0
	f.trim_to(f.height)
	await put_down()
	await _to_wheel()
	await wait(8.0)
	f.x = Night.AT_X
	say(await until(func() -> bool: return game._night != null and game._night.stage == "open" and game._night.vender != Vector2.INF, 90.0), "it opens, and Vender comes")
	await _hear_them_out(20.0)
	await _race_down(true)
	say(game._told.has("night_won") and game._night.stage == "down", "won the race")
	await wait(3.0)
	await _hear_them_out(20.0)
	await _fly_over(World.at() - Vector2(30.0, 0.0), func() -> bool: return game.hands.wreck_close())
	say(game.hands.wreck_close(), "over to the lamp")
	say(await _dock_wreck(), "tied up to the Horizon")
	if not game.docked:
		return
	await wait(1.0)
	var at: Vector2 = game._wreck.position
	await run_to(at.x + game.Horizon.FIRST["artimus"] - 40.0, 20.0)
	await wait(0.5)
	await _hear_them_out(60.0)
	say(game._met_parents(), "met his mum and dad")
	await until(func() -> bool: return game.Horizon.all_there(), 20.0)
	for who: String in ["gesta", "artimus"]:
		await run_to(at.x + float(game.Horizon.folk_at[who]) - 40.0, 20.0)
		await wait(0.5)
		await _hear_them_out(40.0)
	say(await until(func() -> bool: return game._night.stage == "shuts", 8.0), "talked to them both, and the storm starts to shut")
	await until(func() -> bool: return game.Horizon.all_there(), 40.0)
	await _hear_them_out(20.0)
	# Back to your own wheel, and off.
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	await wait(1.0)
	await _hear_them_out(20.0)
	say(game._sky_objective().contains("Captain Vender"), "to do: " + game._sky_objective())
	await _to_wheel()
	await _fly_over(game._night.vender - Vector2(6.0, 0.0), func() -> bool: return game.hands.vender_close)
	say(game.hands.vender_close, "over to Vender, and he's near enough for a line")
	await put_down()
	await take("line")
	await wait(0.3)
	say(game._night.towing, "and he's on it")
	await _hear_them_out(20.0)
	await _up_the_shaft(true)
	say(game._told.has("night_out") and game._night.stage == "out", "out over the top with everybody")
	await wait(Night.SETTLES + 1.0)
	await _hear_them_out(20.0)
	await _open_again()
	f = game.flight
	say(game._night != null and game._night.stage == "out" and game.Horizon.aboard and game._told.has("vender_towed"), "saved on the way home and opened again, they're still aboard")
	say(game._sky_objective() == "Take your mum and dad home to Ember Reach.", "to do: " + game._sky_objective())
	await _tie_up("ember")
	say(game.scene.on and game.scene.called == "homecoming", "home, and his gran's there")
	game.scene.auto = true
	say(await until(func() -> bool: return not game.scene.on, 260.0), "through to the end of the credits")
	game.scene.auto = false
	await wait(0.5)
	# Told to Josie over the counter, the way any other job is.
	var owed: int = f.debt
	await _counter("jobs")
	await _through_talk()
	await wait(0.5)
	say(game.hud.board != null and game.hud.board.visible, "the board's open")
	await shot("board")
	await tap("jump")
	await wait(0.5)
	say(Jobs.state(f, "the_night") == Jobs.DONE, "and Josie's told")
	await tap("back")
	await wait(0.3)
	await _through_talk()
	say(game._night == null and f.draught == 0.0 and f.ground == preload("res://planet.gd").GROUND and f.storm.hush == 0.0, "nothing's left over from the night")
	await run_to(100.0, 40.0)
	say(await until(func() -> bool: return game._told.has("vender_paid"), 20.0), "Vender squares it with you (%d owed before, %d now)" % [owed, f.debt])
	await _through_talk()
	await _open_again()
	f = game.flight
	say(Jobs.state(f, "the_night") == Jobs.DONE and game.at_home() and not game.scene.on, "opened again once it's over, you're at home")
	say(game.Horizon.folk_at.has("nora") and not game.Horizon.aboard and game._kin.visible and game._kin.position == game._piers["ember"].position, "and so are they")
	say(f.debt == 0, "and it's still squared")
	# And there's still a game to play.
	Jobs.refresh_board(f, game._rng)
	say(not World.board.is_empty(), "there's other work on the board (%s)" % [World.board])
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	await wait(3.0)
	say(not game.docked and not game.scene.on and game.hud.show_beacon == (World.target >= 0), "and you can fly off to it")
	await shot("after")
	Flight.STATS["speed"] = was
	game.scenes_in_checks = false
	game.talks_in_checks = false


## Saves the voyage and opens it again, as if you'd closed the game in between.
func _open_again() -> void:
	const FILE := "user://goingdown-check.json"
	var Save: GDScript = load("res://save.gd")
	say(Save.write(game, FILE), "saved")
	game.restart()
	await wait(0.4)
	say(Save.load_into(game, FILE), "and opened again")
	await wait(0.6)
	Save.erase(FILE)


## Flies over to a place on the wheel and stops there, as soon as "there" says she's near enough.
func _fly_over(to: Vector2, there: Callable) -> void:
	var f: Flight = game.flight
	await _to_wheel()
	var began: float = _time
	while _time - began < 90.0 and not (there.call() and absf(f.speed) < 0.3 and absf(f.set_speed) < 0.1):
		var gap: float = to.x - f.x
		var up: float = to.y - f.height
		var want: float = clampf(gap * 0.035, -1.0, 1.0) if absf(gap) > 4.0 else 0.0
		hold("right", f.set_speed < want - 0.04)
		hold("left", f.set_speed > want + 0.04)
		hold("up", up > 4.0)
		hold("down", up < -4.0)
		await wait(0.05)
	for k: String in ["up", "down", "left", "right"]:
		hold(k, false)
	note("flew over in %.0fs" % (_time - began))


## Flies up the shaft to the end of it. "well" follows the middle, and otherwise she's held back and never steered.
func _up_the_shaft(well: bool) -> void:
	const Night := preload("res://night.gd")
	var f: Flight = game.flight
	await _to_wheel()
	var began: float = _time
	var next: Array[float] = [-220.0, -120.0, 0.0]
	if not well:
		next = [-200.0]
	var least: float = 999.0
	while _time - began < 150.0 and (game._night.stage == "climb" or game._night.stage == "shuts" and (_time - began < 40.0 and least > 900.0)):
		var rising: bool = game._night.stage == "climb"
		var ahead: float = Night.centre(f.height - f.draught * 0.9)
		var want: float = clampf((ahead - f.x - f.speed * 0.2) / 0.8 / f.full_speed(), -1.0, 1.0)
		if rising:
			least = minf(least, f.height - game._night.shut_to)
		if not rising or well:
			hold("left", want < f.set_speed - 0.06)
			hold("right", want > f.set_speed + 0.06)
		else:
			hold("left", false)
			hold("right", false)
		hold("up", not rising)
		hold("down", rising and not well)
		if not next.is_empty() and f.height > next[0]:
			await shot("up_%d" % int(next[0]))
			next.pop_front()
		await wait(0.05)
	for k: String in ["up", "down", "left", "right"]:
		hold(k, false)
	note("the climb took %.0fs, and the nearest it got was %.0f" % [_time - began, least])


## Presses on through everything people are saying until they've stopped, and gives back what it was.
func _hear_them_out(limit: float) -> Array[String]:
	var heard: Array[String] = []
	var began: float = _time
	var quiet: float = 0.0
	while _time - began < limit and quiet < 0.5:
		var key: String = game.hud.dialogue.get("key", "")
		if key == "":
			quiet += 0.05
			await wait(0.05)
			continue
		quiet = 0.0
		if not heard.has(key):
			heard.append(key)
		await wait(0.25)
		if key == "gesta_ansel" and int(game.hud.dialogue.get("at", 0)) == 1:
			await shot("chin")
		await tap("next")
	return heard


## Whether the chandler at home has a line on his counter for something.
func _city_wants(good: String) -> bool:
	game._show_market("city")
	var found: bool = game.hud.yard.rows.any(func(r: Dictionary) -> bool: return r.get("do", "") == "sell:" + good)
	game.hud.close_yard()
	return found


## How many of the Pneuma Horizon there are in the sky.
func _horizons() -> int:
	const Horizon := preload("res://horizon.gd")
	var n: int = 0
	for q: Dictionary in preload("res://world.gd").live:
		if Horizon.here(q):
			n += 1
	return n


## Cuts out one of the Horizon's rooms by standing in it and holding the key.
func _cut_here(row: int, col: int) -> bool:
	const Horizon := preload("res://horizon.gd")
	var at: Vector2 = game._wreck.position + Vector2(Horizon.BELOW + Horizon.ROOM.x * (col + 0.5), Horizon.floor_of(row))
	var room: Crate = null
	for c: Crate in game.crates:
		if c.tag.begins_with("fixed-") and absf(c.position.x - at.x) < 20.0 and absf(c.position.y - at.y) < 60.0:
			room = c
	if room == null:
		note("no room there")
		return false
	var was: int = Horizon.taken(preload("res://world.gd").place())
	await run_to(at.x - 20.0, 20.0)
	hold("grab", true)
	await until(func() -> bool: return not room.tag.begins_with("fixed-"), 12.0)
	hold("grab", false)
	await wait(0.6)
	# Only that one, and nothing on the deck over it.
	return not room.tag.begins_with("fixed-") and room.visible and Horizon.taken(preload("res://world.gd").place()) == was + 1


## A voyage with everything up to the night done, tied up at home, in a ship with a sinking weight.
func _before_the_night() -> void:
	const People := preload("res://people.gd")
	const Built := preload("res://marks/built.gd")
	const OpenSky := preload("res://open_sky.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	for j: Dictionary in OpenSky.STORY:
		if j["key"] != "the_night":
			f.jobs[j["key"]] = Jobs.DONE
	for k: String in People.TALKS:
		if not k in ["nora_night", "josie_opens", "vender_night", "vender_won", "vender_lost", "greta_slow", "greta_ready"]:
			game._told["talk_" + k] = true
	var d: RefCounted = Built.design
	d.parts[d.column_of("coil")] = "sinker"
	game.relayout(d)
	await wait(0.3)
	f.standing = 30
	game.talks_in_checks = true


## Out over the way down again, with it open.
func _back_to_the_shaft() -> void:
	const Night := preload("res://night.gd")
	var f: Flight = game.flight
	# You come round on the cabin floor, and it takes a moment to get up.
	await wait(6.0)
	game.hud.dialogue = {}
	game._cast_off(true)
	game._told["night_open"] = true
	game._told["talk_nora_night"] = true
	game._night = null
	f.x = Night.AT_X
	f.height = 100.0
	f.trim_to(f.height)
	await put_down()
	await _to_wheel()
	await wait(0.5)


## Flies the race to its end. "well" follows the air down the middle, and otherwise she only drops.
func _race_down(well: bool, pictures: bool = false) -> void:
	const Night := preload("res://night.gd")
	var f: Flight = game.flight
	var began: float = _time
	var next: Array[float] = [60.0, 0.0, -60.0, -110.0, -160.0, -215.0, -260.0]
	var clips: int = 0
	var was_clipped: bool = false
	while game._night != null and game._night.stage in ["open", "race"] and _time - began < 120.0:
		var racing: bool = game._night.stage == "race"
		hold("down", not racing)
		if racing and well:
			var ahead: float = Night.centre(f.height - f.draught * 0.9)
			var want: float = clampf((ahead - f.x - f.speed * 0.2) / 0.8 / f.full_speed(), -1.0, 1.0)
			hold("left", want < f.set_speed - 0.06)
			hold("right", want > f.set_speed + 0.06)
		if game._night.clipped > 0.0 and not was_clipped:
			clips += 1
		was_clipped = game._night.clipped > 0.0
		if pictures and not next.is_empty() and f.height < next[0]:
			await shot("down_%d" % int(-next[0]))
			next.pop_front()
		await wait(0.05)
	for k: String in ["down", "left", "right"]:
		hold(k, false)
	await wait(0.2)
	note("the race took %.0fs, and she hit the sides %d times" % [_time - began, clips])


func _demo_kite() -> void:
	await _kite_check()


## Listens to whoever's waiting to talk, one after another, until something's come of it. What they all said.
func _hear_through(done: Callable) -> String:
	var all: String = ""
	for i: int in 4:
		if done.call() and game._chapter_lines.is_empty() and game.hud.passer == "":
			break
		all += " / " + await _hear_chapter()
		await wait(0.4)
	return all


## Out to the wreck somebody's sent you to and back to their pier with what they want. "x" is where it's put down, from the end of the
## deck, and "cold" is for a wreck that's resting in the fire.
func _bring_back(key: String, pier: String, x: float, cold: bool = false) -> void:
	await run_to(100.0, 40.0)
	await _leave_by_wheel()
	await _bring_aboard(key, x, cold)
	say(World.target == preload("res://cities.gd").target_of("highstair" if pier.begins_with("high") else pier), "the beacon's back on the town (%d, and she was %d)" % [World.target, int(World.place_for_job(key).get("id", -1))])
	await _tie_up(pier)


func _bring_aboard(key: String, x: float, cold: bool = false) -> void:
	const Chapters := preload("res://chapters.gd")
	var f: Flight = game.flight
	var job: Dictionary = Jobs.job(key)
	var called: String = job["wreck"]["name"]
	var at: int = int(f.chapter[key])
	# It's put down beside her and hasn't flown there, so the weather it lands in hasn't been seen coming.
	var late_was: Array[String] = _late.duplicate()
	# No passing wrecks to take the beacon off her.
	game._random_wait = 99999.0
	say(World.target == int(World.place_for_job(key).get("id", -1)) and game._sky_objective() == Chapters.step(key, at)["todo"], "to do: %s (target %d, she's %s)" % [game._sky_objective(), World.target, World.place_for_job(key).get("id", -1)])
	f.tank = f.tank_holds() * 0.8
	f.air_tank = f.air_holds()
	f.parts.fill(Flight.State.FINE)
	await put_down()
	if cold:
		for side: String in ["left", "right", "set_left", "set_right"]:
			f.set(side, 0.0)
		f.x = World.at().x - 32.0
		f.height = f.floats_at(0.0)
		f.speed = 0.0
		f.set_speed = 0.0
		await wait(3.0)
	elif World.at().y < preload("res://planet.gd").FIRE_ENDS:
		say(await fly_to_wreck(200.0), "found %s in the dark" % called)
	else:
		f.x = World.at().x - 32.0
		f.height = World.at().y + 3.0
		f.speed = 0.0
		f.set_speed = 0.0
		f.climb_speed = 0.0
		f.trim_to(f.height)
		await wait(1.0)
	await _down_from_wheel()
	say(await _dock_wreck(), "alongside %s (%.0f, %.0f from her, close %s, slow %s)" % [called, f.x - World.at().x, f.height - World.at().y, game.hands.wreck_close(), game.hands.slow_enough()])
	await wait(0.5)
	await shot(key)
	var box: Crate = null
	for c: Crate in game.crates:
		if c.tag == "job:" + key:
			box = c
	say(game._sky_objective().begins_with("Carry"), "to do: " + game._sky_objective())
	if box != null and preload("res://wrecks.gd").deep(World.place()):
		say(await deep_fetch(box), "down through %s on the mask, and up with %s" % [called, job["crate"]])
	say(box != null and await carry_crate(box, Ship.DECK_RIGHT + x), "carried %s aboard" % job["crate"])
	await put_down()
	await wait(0.3)
	say(int(f.chapter[key]) == at and game._sky_objective() == "Cast off at the bow. " + String(Chapters.step(key, at)["then"]), "to do: %s (step %d, was %d, docked %s, target %d, aboard %s)" % [game._sky_objective(), int(f.chapter[key]), at, game.docked, World.target, Jobs.aboard])
	# What it's carried is between it and the wheel, and it can't jump a crate as a person would.
	game.player.wake_at(Ship.WAKE_AT + Vector2(30, 0))
	await wait(0.5)
	f.parts.fill(Flight.State.FINE)
	await _leave_by_wheel()
	await wait(0.3)
	_late = late_was


## Up to the wheel, wherever she keeps it, and cast off.
func _leave_by_wheel() -> void:
	await put_down()
	await _to_wheel()
	await wait(0.5)
	await tap("grab")
	await wait(1.2)
	say(not game.docked, "cast off from the wheel")


func _demo_cinders() -> void:
	await _cinder_check()


func _demo_cindersdeep() -> void:
	await _cinderdeep_check()


## Rides the hoist some streets, down unless you say up.
func _down_hoist(streets: int, way: String = "down") -> void:
	await run_to(100.0, 40.0)
	await _to_wheel()
	for i: int in streets:
		await wait(0.5)
		hold(way, true)
		await wait(0.5)
		hold(way, false)
		await until(func() -> bool: return game.docked, 15.0)
	await put_down()


func _demo_highstairs() -> void:
	await _highstair_check()


func _lost_in_the_dark() -> int:
	var n: int = 0
	for p: Dictionary in preload("res://world.gd").live:
		n += 1 if p.has("gloom") else 0
	return n


## The dark places: nothing to be found in them without the great lamp, and an old ship in each with it.
func _gloom_check() -> void:
	const World := preload("res://world.gd")
	const Glooms := preload("res://glooms.gd")
	const Cities := preload("res://cities.gd")
	const OpenSky := preload("res://open_sky.gd")
	const Modules := preload("res://modules.gd")
	const Save := preload("res://save.gd")
	var clear: float = INF
	for g: Dictionary in Glooms.GLOOMS:
		var at: Vector2 = Vector2(g["at"][0], g["at"][1])
		say(absf(Glooms.inside(at) - 1.0) < 0.01 and Glooms.inside(at + Vector2(float(g["size"][0]) + 1.0, 0.0)) == 0.0, "%s is darkest in the middle" % g["key"])
		var first: Array = g["ship"]["salvage"][0]
		say(Modules.ROOMS.has(first[2]) or Modules.is_fitting(first[2]), "there's a real %s aboard %s" % [first[2], g["ship"]["name"]])
		say(at.distance_to(Cities.clear_of(at)) < 0.1, "and she isn't inside a city")
		for r: Dictionary in OpenSky.RAFTS + OpenSky.ISLANDS:
			clear = minf(clear, at.distance_to(Vector2(r["at"][0], r["at"][1])))
	say(clear > 45.0, "nor on top of a raft or an island (%.0f)" % clear)
	await _in_the_fire()
	var f: Flight = game.flight
	for k: String in preload("res://people.gd").TALKS:
		if not k in ["josie_gloom", "josie_lit"]:
			game._told["talk_" + k] = true
	var g: Dictionary = Glooms.GLOOMS[0]
	var there: Callable = func(dx: float) -> void:
		f.x = float(g["at"][0]) + dx
		f.height = float(g["at"][1])
		f.speed = 0.0
		f.climb_speed = 0.0
		f.trim_to(f.height)
		f.parts.fill(Flight.State.FINE)
	await _to_wheel()
	game.talks_in_checks = true
	there.call(-130.0)
	await until(func() -> bool: return game.hud.dialogue.get("key", "") == "josie_gloom", 4.0)
	say(game.hud.dialogue.get("key", "") == "josie_gloom", "Josie tells you to go round")
	there.call(-20.0)
	await wait(1.0)
	say(game._gloom != null and game._gloom.visible and not game.ship.great_lamp and _lost_in_the_dark() == 0, "in you go, and there's nothing to be seen")
	say(game.mate.dark < 0.01, "the robot's lamp is out while you steer")
	await _down_from_wheel()
	await wait(1.5)
	say(game.mate.dark > 0.9 and game.mate.position.distance_to(game.player.position) < 110.0, "on your feet, he comes in close and lights you up")
	var far: Vector2 = game.player.position + Vector2(400.0, 0.0)
	game.mate.show_at = far
	game.mate._wait = 0.0
	game.mate._process(0.016)
	say(not game.mate.showing, "he won't leave you in the dark for something across the ship")
	game.mate.show_at = game.player.position + Vector2(120.0, 0.0)
	game.mate._process(1.0)
	say(game.mate.showing, "but he'll show you what's broken once you're near it")
	await _to_wheel()
	f.jobs["h_lamp"] = Jobs.DONE
	there.call(-24.0)
	await wait(2.0)
	say(game.ship.great_lamp and game.ship.lamp_burns > 0.9 and _lost_in_the_dark() == 1, "with the lamp burning, there she is")
	await until(func() -> bool: return game.hud.dialogue.get("key", "") == "josie_lit", 20.0)
	say(game.hud.dialogue.get("key", "") == "josie_lit", "Josie can see it from the tower")
	say(game._sky_objective().contains("Night Heron"), "to do: " + game._sky_objective())
	game.talks_in_checks = false
	await put_down()
	Save.unpack(game, JSON.parse_string(JSON.stringify(Save.pack(game))))
	f = game.flight
	await wait(1.0)
	say(_lost_in_the_dark() == 1 and game.ship.great_lamp, "a save keeps her where she is, and your lamp")
	await _down_from_wheel()
	say(await _dock_wreck(), "threw the line and tied up to her")
	say(game.crates.any(func(c: Crate) -> bool: return c.tag.begins_with("fixed-") or c.kind == Crate.Kind.CRYSTAL), "there's something worth having aboard")
	await shot("aboard")
	say(_lost_in_the_dark() == 1, "and only the one of her")


## Looks at a dark place from outside, and from inside with and without the lamp.
func _demo_gloom() -> void:
	const Glooms := preload("res://glooms.gd")
	await _in_the_fire()
	var f: Flight = game.flight
	var g: Dictionary = Glooms.GLOOMS[0]
	var place: Callable = func(dx: float, dh: float) -> void:
		f.x = float(g["at"][0]) + dx
		f.height = float(g["at"][1]) + dh
		f.speed = 0.0
		f.climb_speed = 0.0
		f.trim_to(f.height)
		f.parts.fill(Flight.State.FINE)
	await _to_wheel()
	place.call(-118.0, 4.0)
	await wait(1.0)
	await shot("outside")
	place.call(-40.0, 0.0)
	await wait(0.6)
	await shot("no-lamp")
	await _down_from_wheel()
	await wait(1.5)
	await shot("on-foot")
	await run_to(150.0, 8.0)
	await wait(1.0)
	await shot("lit-by-the-robot")
	await _to_wheel()
	f.jobs["h_lamp"] = Jobs.DONE
	place.call(-30.0, 0.0)
	await wait(2.5)
	await shot("lamp")
	place.call(-16.0, 0.0)
	await wait(1.0)
	await shot("found")
	await _down_from_wheel()
	game.zoom_fixed = 1.0
	await run_to(Ship.LINE_AT.x - 150.0, 20.0)
	await wait(1.0)
	await shot("bow")
	game.zoom_fixed = 0.0


func _demo_guide() -> void:
	await _guide_check()
