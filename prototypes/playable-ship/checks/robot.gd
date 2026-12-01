extends Node
## Plays the game with real key, mouse and controller events, for quick checks and captures.
##   --check             plays whole trips, tries the controls, and recovers from the worst situations
##   --demo=NAME         plays one scene. Outside headless mode, it saves pictures in captures/
##   --verbose           prints what's happening as it plays

const T := preload("res://tuning.gd")
const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")
const Flight := preload("res://flight.gd")
const Storm := preload("res://storm.gd")
const StormView := preload("res://storm_view.gd")

const KEYS: Dictionary[String, Key] = {
	"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "jump": KEY_SPACE, "grab": KEY_E,
	"restart": KEY_R, "menu": KEY_ESCAPE}
const PADS: Dictionary[String, JoyButton] = {
	"jump": JOY_BUTTON_A, "grab": JOY_BUTTON_Y, "restart": JOY_BUTTON_BACK, "menu": JOY_BUTTON_START}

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
var _snapped: Dictionary[String, bool] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Run after the screen text has been drawn, so it can be measured.
	seed(5)
	_loud = OS.get_cmdline_user_args().has("--verbose")
	_go.call_deferred()


func _go() -> void:
	await wait(0.6)
	if mode == "--check":
		await _check()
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
	var way: String = "right" if c.position.x > float(game.player.position.x) else "left"
	var lit_up: Callable = func() -> bool: return game.hands.target != null and game.hands.target.crate == c
	if not lit_up.call():
		press(way, true)
		await until(lit_up, 1.5)
		press(way, false)
		await wait(0.1)
	return lit_up.call()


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
		if stuck > 0.08:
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


const PLACES: Dictionary[String, Vector2] = {
	"bench": Ship.WORKBENCH, "scoop": Ship.SCOOP_HANDLE, "wheel": Ship.HELM, "winch": Ship.WINCH,
	"crank_left": Ship.CRANK_LEFT, "crank_right": Ship.CRANK_RIGHT, "valve": Ship.VALVE_WORKSHOP}


func put_down() -> void:
	let_go()
	if game.hands.held != null:
		await tap("grab")


## Grabs a ladder and climbs it.
func climb(which: int, up: bool) -> bool:
	var l: Vector3 = Ship.LADDERS[which]
	for attempt: int in 4:
		await run_to(l.x)
		if lit() != "ladder":
			await _face(l.x)
		if lit() == "ladder":
			await tap("grab")
			press("up" if up else "down", true)
			await until(func() -> bool: return game.hands.held == null, 2.5)
			press("up" if up else "down", false)
			await wait(0.2)
		if absf(float(game.player.feet().y) - (l.y if up else l.z)) < 12.0 and game.hands.held == null:
			return true
		await put_down()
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
	var want_roof: bool = place.y < -100.0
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
			if holding(key) or key == "part":
				return true
	if _loud:
		var s: String = "  couldn't grab %s at %s, from %s, lean %.1f, lit %s, held %s: " % [key, place, game.player.position.round(), rad_to_deg(game.flight.lean), lit(), game.hands.held]
		for c: Crate in game.crates:
			s += "%s %s%s  " % [Crate.NAMES[c.kind], c.position.round(), " tied" if c.tied else ""]
		print(s)
	return false


func take(key: String) -> bool:
	return await grab(key, PLACES[key])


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


## Makes a replacement for one broken part, carries it over and fits it.
func repair(p: int, limit: float = 60.0) -> bool:
	var f: Flight = game.flight
	var pipe: bool = f.is_pipe(p)
	var started: float = _time
	note("replacing %s" % Flight.Part.keys()[p])
	while f.broken(p) and _time - started < limit:
		if (game.player.pipes if pipe else game.player.spares) == 0:
			if not f.queue.has(0 if pipe else 1) and await take("bench"):
				await choose("left" if pipe else "right")
				await tap("jump")
			await get_to(Ship.WORKBENCH)
			await until(func() -> bool: return (game.player.pipes if pipe else game.player.spares) > 0, 25.0)
			continue
		if pipe and f.leaks[p] > 0.15:
			await shot_once("burst-pipe")
		if await grab("part", game.ship.part_stand(p), p):
			await until(func() -> bool: return not f.broken(p), 1.5)
	await put_down()
	return not f.broken(p)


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


func lower_scoop() -> void:
	var f: Flight = game.flight
	if f.scoop_out >= 1.0 and not f.scoop_shut:
		return
	await reel_scoop()
	if await take("scoop"):
		await tap("down")
		await wait(T.SCOOP_DROP_TIME + 0.2)
		await put_down()


func reel_scoop() -> void:
	var f: Flight = game.flight
	for attempt: int in 3:
		if f.scoop_out <= 0.0:
			return
		if await take("scoop"):
			hold("up", true)
			await until(func() -> bool: return f.scoop_out <= 0.0, 5.0)
			await put_down()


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
	await lower_scoop()
	while f.stored() < until_stored and _time - started < limit and f.tank < f.tank_holds() - 3.0:
		# Replace anything that wastes heat during a dive. The propeller can wait.
		for p: int in [Flight.Part.PIPE_SCOOP, Flight.Part.SCOOP, Flight.Part.PIPE_LEFT, Flight.Part.PIPE_RIGHT,
				Flight.Part.BURNER_LEFT, Flight.Part.BURNER_RIGHT]:
			if _fixes and f.broken(p) and f.tank > 12.0:
				await repair(p)
		if f.scoop_shut or f.scoop_out < 0.3:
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
		if not repaired and _fixes and f.how_many_broken() > 0 and f.in_storm() <= 0.0 and absf(T.WRECK.x - f.x) > 90.0:
			repaired = true
			await repair_what_it_can(25.0)
			if not await take_wheel():
				continue
		var at: Vector2 = StormView.boiler_spot(f)
		var off: Vector2 = at - Flight.WINCH_REACH.get_center()
		var across: float = off.x / T.UNIT
		var height: float = T.WRECK.y + 3.0
		if absf(across) > 60.0 and f.height < T.STORM_TOP:
			height = safe_height(T.WRECK.y + 3.0)
		steer_to(height, clampf(across * 0.035, -1.0, 1.0) if absf(across) > 3.0 else 0.0)
		if off.length() < 900.0:
			await shot_once("wreck")
		good_for = good_for + 0.1 if game.hands.wreck_in_reach() and absf(f.speed) < 0.5 and absf(f.set_speed) < 0.08 else 0.0
		if good_for > 1.0:
			let_go()
			return true
		# It can't get there with what it has.
		if f.tank < 0.3 and f.height < T.WRECK.y - 14.0 and f.climb_speed < 0.1:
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


func winch_aboard() -> bool:
	for attempt: int in 3:
		if await _hook_boiler():
			return true
		note("that didn't work: %s" % game.hud._message)
	return false


func _hook_boiler() -> bool:
	var f: Flight = game.flight
	if not await take("winch") or not await until(func() -> bool: return game.hands.wreck_in_reach(), 4.0):
		return false
	var lug: Vector2 = Vector2(0, -Ship.BOILER_SIZE.y)
	var on_it: Callable = func() -> bool: return game.winch.can_hook != null and game.winch.can_hook.crate == null
	if not await hook_to(func() -> Vector2: return (StormView.boiler_spot(f) + lug).rotated(-f.lean), on_it):
		note("the hook couldn't reach the boiler")
		return false
	await wait(0.1)
	await shot_once("hook-on-boiler")
	await tap("jump")
	await until(func() -> bool: return f.boiler == Flight.Boiler.HANGING, 3.0)
	await shot_once("winching")
	return f.boiler == Flight.Boiler.HANGING


func place_boiler(spot: int) -> void:
	var f: Flight = game.flight
	await take("winch")
	var goal_x: float = Ship.SPOTS[spot].x
	await hook_to(func() -> Vector2: return Vector2(goal_x, game.winch.hook().y),
		func() -> bool: return game.winch.spot_below() == spot and absf(game.winch.hook().x - goal_x) < 14.0, 16.0)
	await wait(0.2)
	await shot_once("choosing-spot")
	await tap("jump")
	await wait(1.5)
	say(f.spot == spot, "put the boiler at place %d" % spot)
	await put_down()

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


## Makes pipe and lays it along the route. Gathers more heat if it runs out.
func lay_route(route: int) -> void:
	var f: Flight = game.flight
	say(await grab("pipe", Ship.TANK_AT), "grabbed the start of the pipe")
	await choose("left" if route == 0 else "right")
	await shot_once("choosing-route")
	await tap("jump")
	say(f.route == route, "chose route %d" % route)
	await put_down()
	var started: float = _time
	while not f.connected() and _time - started < 420.0:
		if game.player.pipes == 0:
			var need: int = mini(T.MOST_CARRIED, f.pieces_for(f.route) - f.laid)
			if not await take("bench"):
				await wait(0.1)
				continue
			await choose("left")
			while f.queue.size() + f.rack_pipes + game.player.pipes < need and f.queue.size() < T.MOST_QUEUED:
				await tap("jump")
			await shot_once("at-the-workbench")
			if not await until(func() -> bool: return game.player.pipes >= need, 14.0) and f.tank < 1.0:
				note("out of heat for pipe, so getting more")
				await gather(1, f.stored() + 35.0, true)
				await reel_scoop()
				await take_wheel()
				var t: float = 0.0
				while f.height < T.STORM_TOP + 6.0 and t < 60.0:
					steer_to(safe_height(T.STORM_TOP + 10.0), 0.0)
					await wait(0.1)
					t += 0.1
				let_go()
				continue
		var left: int = f.pieces_for(f.route) - f.laid
		@warning_ignore("integer_division")
		await guide(mini(left, game.player.pipes), f.pieces_for(f.route) / 2)
	say(f.connected(), "laid all the pipe and connected the boiler")
	await put_down()


## Grabs the open end and guides it along the route, until this many pieces are laid.
func guide(pieces: int, picture_at: int = -1) -> bool:
	var f: Flight = game.flight
	var want: int = f.laid + pieces
	if not await grab("pipe", Ship.end_stand(f.spot, f.route, f.laid)):
		return false
	var t: float = 0.0
	while f.laid < want and holding("pipe") and t < 12.0:
		_push(Ship.route_way(f.spot, f.route, float(f.laid) * game.hands._piece_length() + game.hands.pulled + 0.5))
		if f.laid == picture_at and game.hands.pulled > 30.0:
			await shot_once("guiding-pipe")
		await wait(0.0)
		t += 1.0 / 120.0
	let_go()
	return f.laid >= want


## Pulls the pipe back until this many pieces are laid.
func pull_back(pieces: int) -> bool:
	var f: Flight = game.flight
	if not await grab("pipe", Ship.end_stand(f.spot, f.route, f.laid)):
		return false
	var t: float = 0.0
	while (f.laid > pieces or game.hands.pulled > 2.0) and holding("pipe") and t < 12.0:
		_push(-Ship.route_way(f.spot, f.route, float(f.laid) * game.hands._piece_length() + game.hands.pulled - 0.5))
		await wait(0.0)
		t += 1.0 / 120.0
	let_go()
	return f.laid == pieces


func _push(way: Vector2) -> void:
	hold("left", way.x < -0.5)
	hold("right", way.x > 0.5)
	hold("up", way.y < -0.5)
	hold("down", way.y > 0.5)

## A whole trip. Options: kind of current, heat to gather, careful, spot, route, level and then ("go", "dive").
func trip(title: String, o: Dictionary) -> void:
	if _loud:
		print("--- " + title)
	_fixes = o.get("fix", false)
	_time = 0.0
	var f: Flight = game.flight
	var began: float = f.stored() - f.total_in + f.total_out()
	await wait(1.0)
	await shot_once("start")
	say(f.reach(T.WRECK.x) < T.WRECK.y - Flight.WINCH_REACH.size.y / T.UNIT, "there isn't enough heat at the start (%.0f)" % f.reach(T.WRECK.x))
	var aboard: bool = false
	var dives: int = 0
	while not aboard and dives < 4:
		dives += 1
		await gather(o["kind"], o["heat"], o["careful"])
		# If damage is what's stopping it, fix things before using up heat on the climb.
		if _fixes and f.reach(T.WRECK.x) < T.WRECK.y + 4.0 and f.how_many_broken() > 0:
			await repair_what_it_can(10.0)
		await reel_scoop()
		note("leaving the storm")
		if not await fly_to_wreck():
			note("didn't make it")
			continue
		note("beside the wreck")
		aboard = await winch_aboard()
	say(aboard, "found the wreck and winched the boiler aboard")
	note("boiler aboard after %d dives" % dives)
	await place_boiler(o["spot"])
	note("boiler placed")
	if o.has("level"):
		await level_ship()
		say(absf(rad_to_deg(f.lean)) < 5.0, "levelled the ship with the cranks (%.1f)" % rad_to_deg(f.lean))
		await shot_once("levelled")
	await lay_route(o["route"])
	await wait(2.0)
	await shot_once("boiler-alight")
	say(await until(func() -> bool: return game.next_seen, 20.0), "a new beacon appeared")
	note("new beacon")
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
	say(game.hud.is_ended() and game.choice == o["then"], "the trip ended with the choice (%s, wanted %s)" % [game.choice, o["then"]])
	await shot_once("end")
	say(heat_gap(began) < 0.05, "no heat went missing (%.4f)" % heat_gap(began))
	print("  %s: %.0f seconds, %d dives, %d things broke, %d replaced, cargo lost: %s" % [title, seconds, dives, game.breaks, game.hands.replaced, game.lost])
	if _loud:
		print("  ENDING  %s | %s" % [game.hud._end_title, " | ".join(PackedStringArray(game.hud._end_lines))])


func again() -> void:
	let_go()
	await tap("restart")
	await wait(0.4)
	var f: Flight = game.flight
	var fresh: bool = (f.boiler == Flight.Boiler.ON_WRECK and not f.connected() and not game.next_seen and game.choice == ""
		and game.crates.size() == 5 and not game.hud.is_ended() and absf(f.height - T.START_HEIGHT) < 2.0 and absf(f.x) < 1.0
		and f.how_many_broken() == 0 and not game.at_wheel and f.scoop_out == 0.0 and f.queue.is_empty()
		and absf(f.tank - T.START_TANK) < 0.5 and absf(f.storm.time) < 2.0)
	say(fresh, "start again gives you a fresh trip")


const PLAN_GOOD := {"kind": 1, "heat": 112.0, "careful": true, "spot": 0, "route": 0, "level": true, "then": "go"}
const PLAN_MIDDLE := {"kind": 2, "heat": 125.0, "careful": false, "spot": 1, "route": 1, "fix": true, "then": "dive"}
const PLAN_SCOOP := {"kind": 1, "heat": 108.0, "careful": true, "spot": 2, "route": 1, "level": true, "fix": true, "then": "dive"}


func _check() -> void:
	await trip("keyboard and mouse: careful, boiler on the roof, outside pipe", PLAN_GOOD)
	await again()
	await trip("keyboard and mouse: deep and fast, boiler in the middle, inside pipe", PLAN_MIDDLE)
	await again()
	use_pad = true
	await trip("controller: boiler by the scoop, inside pipe", PLAN_SCOOP)
	say(game.hud.device != 0, "the prompts match the controller")
	await again()
	await _menu_check()
	for pad: bool in [false, true]:
		use_pad = pad
		await _controls_check()
		await _repair_check()
		await _zoom_check()
	use_pad = false
	await _broken_check()
	await _boiler_pipe_check()
	await _level_check()
	await _calm_check()
	await _worst_check()
	await _line_check()
	await _crowded_check()
	say(_text_problems.is_empty(), "all the text fits: %s" % [_text_problems.keys().slice(0, 6)])
	say(_late.is_empty(), "every rough patch could be seen at least %.0f seconds before it hit: %s" % [SEEN_FOR, _late])
	say(_odd_breaks == 0, "nothing broke outside rough weather")


func _menu_check() -> void:
	for what: String in ["menu", "dpad", "dpad", "jump"]:
		if what == "dpad":
			_button(JOY_BUTTON_DPAD_DOWN, true)
		else:
			press(what, true)
		for i: int in 3:
			await get_tree().process_frame
		if what == "dpad":
			_button(JOY_BUTTON_DPAD_DOWN, false)
		else:
			press(what, false)
		for i: int in 3:
			await get_tree().process_frame
	say(get_tree().paused and game.steady, "controller: opens the menu and turns on the steady view")
	_button(JOY_BUTTON_B, true)
	for i: int in 3:
		await get_tree().process_frame
	_button(JOY_BUTTON_B, false)
	for i: int in 3:
		await get_tree().process_frame
	say(not get_tree().paused, "controller: B closes the menu")
	game.set_steady(false)


## Puts a crate up against each control. Standing at the control lights the control. Leaning on the crate
## lights the crate, and turning away lights the control again. So you can always get either one.
func _crowded_check() -> void:
	for key: String in PLACES:
		await again()
		for other: Crate in game.crates:
			if other.kind != Crate.Kind.BOOKS:
				other.position = Vector2(-520.0 + 40.0, -900.0)
				other.lost = true
				other.freeze = true
		var c: Crate = game.crates[1]
		var place: Vector2 = PLACES[key]
		var way: float = -1.0 if key in ["scoop", "crank_left"] else 1.0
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
		say(holding(key), "and grab the %s" % key)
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
	await take("valve")
	var valve_was: bool = f.open_workshop
	await tap("down")
	var shut: bool = not f.open_workshop
	await tap("up")
	say(valve_was and shut and f.open_workshop, with + "down shuts the workshop's valve and up opens it")
	await take("scoop")
	f.height = 60.0
	await tap("down")
	await put_down()
	await until(func() -> bool: return f.scoop_out >= 1.0, 4.0)
	say(f.scoop_out >= 1.0 and f.flow_scoop == 0.0, with + "lowers the scoop, and it gathers nothing in calm air (out %.1f, flow %.1f, height %.0f)" % [f.scoop_out, f.flow_scoop, f.height])
	await reel_scoop()
	say(f.scoop_out == 0.0, with + "reels the scoop back in")
	# Nothing you hold makes you jump, and letting go doesn't either.
	await take("bench")
	var queued: int = f.queue.size()
	var feet: float = game.player.feet().y
	await tap("jump")
	say(f.queue.size() == queued + 1 and absf(feet - float(game.player.feet().y)) < 2.0, with + "confirming makes something without jumping")
	await tap("grab")
	await tap("jump")
	say(game.player.feet().y < feet - 8.0, with + "jump works again once your hands are free")
	await wait(1.0)
	await _crate_controls(with)
	await _pipe_controls(with)


func _crate_controls(with: String) -> void:
	# The books are in the cabin.
	var books: Crate = game.crates[1]
	await get_to(Vector2(books.position.x + 50.0, 0))
	await lean_on(books)
	await tap("grab")
	say(game.player.held == books, with + "grabs a crate")
	var was: float = books.position.x
	press("right", true)
	await wait(0.5)
	press("right", false)
	say(books.position.x > was + 20.0 and game.player.held == books, with + "pulls it along (%.0f)" % (books.position.x - was))
	await wait(0.4)
	press("down", true)
	await wait(1.3)
	press("down", false)
	say(books.tied and game.hands.held == null, with + "holding down ties it, and you let go")
	await lean_on(books)
	await tap("grab")
	press("down", true)
	await wait(0.6)
	press("down", false)
	say(not books.tied and game.player.held == books, with + "holding down again unties it, and you keep hold of it")
	await tap("grab")
	say(game.player.held == null and not books.held, with + "letting go of a crate")


## Lays pipe, pulls it back and switches routes. None of it should go missing.
func _pipe_controls(with: String) -> void:
	var f: Flight = game.flight
	f.boiler = Flight.Boiler.PLACED
	f.spot = Flight.Spot.MIDDLE
	f.boiler_x = 0.0
	game.player.pipes = 4
	f.queue.clear()
	f.rack_pipes = 0
	await grab("pipe", Ship.TANK_AT)
	await choose("left")
	await tap("jump")
	say(f.route == Flight.Route.OUTSIDE, with + "chooses the outside route")
	say(await guide(3) and game.player.pipes == 1, with + "guides three pieces of pipe around a corner")
	await put_down()
	say(await pull_back(1) and game.player.pipes == 3, with + "pulls two of them back (%d laid, %d carried)" % [f.laid, game.player.pipes])
	# Keep pulling at the start, and you can choose again.
	await pull_back(0)
	if holding("pipe"):
		hold("down", true)
		await until(func() -> bool: return f.route == Flight.Route.NONE, 2.0)
		hold("down", false)
	say(game.hands.is_picking_route(), with + "pulling back past the start lets you choose again")
	await choose("right")
	await tap("jump")
	say(f.route == Flight.Route.INSIDE and f.laid == 0 and f.rack_pipes + game.player.pipes == 4, with + "switches routes without losing any pipe")
	await put_down()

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
	for p: Flight.Part in [Flight.Part.PIPE_RIGHT, Flight.Part.BURNER_RIGHT]:
		say(await repair(p), with + "makes and fits a new %s" % Flight.Part.keys()[p])
	var used: float = f.outs[Flight.Out.WORKSHOP] - before
	say(absf(used - T.PIPE_COST - T.PART_COST) < 0.05, with + "the replacements cost heat (%.1f)" % used)


func _no_free_fix() -> bool:
	var f: Flight = game.flight
	for p: Flight.Part in [Flight.Part.PIPE_RIGHT, Flight.Part.BURNER_RIGHT]:
		await get_to(game.ship.part_stand(p))
		await tap("grab")
		await wait(1.5)
		await tap("jump")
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


## Taking a broken boiler pipe apart and laying it again would be a free repair.
func _boiler_pipe_check() -> void:
	await again()
	var f: Flight = game.flight
	_place_for_check(0)
	f.tank = 60.0
	f.warmth = 1.0
	_forced = true
	f.break_part(Flight.Part.PIPE_BOILER)
	await wait(0.2)
	_forced = false
	game.player.pipes = 0
	await get_to(Ship.end_stand(f.spot, f.route, f.laid))
	say(lit() != "pipe" and not game.hands.things().any(func(t: Object) -> bool: return t.get("key") == "pipe"), "you can't grab the boiler's pipe while it's broken")
	await tap("grab")
	hold("right", true)
	await wait(1.0)
	await put_down()
	say(f.connected() and f.broken(Flight.Part.PIPE_BOILER), "you can't fix the boiler's pipe for free by taking it apart")
	await until(func() -> bool: return f.warmth < 0.6, 8.0)
	say(f.warmth > 0.05 and f.warmth < 0.6, "with its pipe broken, the boiler only helps a little (%.2f)" % f.warmth)
	say(await repair(Flight.Part.PIPE_BOILER), "a new piece fixes the boiler's pipe")


## Puts the boiler in place with its outside pipe already laid.
func _place_for_check(spot: int) -> void:
	var f: Flight = game.flight
	f.boiler = Flight.Boiler.PLACED
	f.boiler_share = 1.0
	f.spot = spot as Flight.Spot
	f.boiler_x = Ship.SPOTS[spot].x
	game.ship.set_boiler_solid(spot)
	f.choose_route(Flight.Route.OUTSIDE)
	f.laid = f.pieces_for(f.route)


## With the boiler in each place, the cranks can level the ship.
func _level_check() -> void:
	for spot: int in 3:
		await again()
		var f: Flight = game.flight
		f.tank = 60.0
		f.boiler = Flight.Boiler.PLACED
		f.boiler_share = 1.0
		f.spot = spot as Flight.Spot
		f.boiler_x = Ship.SPOTS[spot].x
		await wait(8.0)
		var before: float = absf(rad_to_deg(f.lean))
		await level_ship()
		await wait(4.0)
		var after: float = absf(rad_to_deg(f.lean))
		say((before > 7.0 or spot == 1) and after < 4.0, "the cranks level the ship with the boiler at place %d (%.1f, then %.1f)" % [spot, before, after])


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
	_place_for_check(2)
	f.tank = 0.0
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
	say(f.stored() < 0.01 and f.how_many_broken() == Flight.Part.size() and f.height < T.STORM_TOP - 60.0, "started from the worst case")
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
		steer_to(-63.0, 0.0)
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
	# Then the quicker way: make replacements at the bottom, starting with the ones that gather heat.
	await _start_worst()
	f = game.flight
	began = f.stored() - f.total_in + f.total_out()
	t = _time
	await take("valve")
	await tap("up")
	for p: int in [Flight.Part.PIPE_WORKSHOP, Flight.Part.PIPE_SCOOP, Flight.Part.SCOOP]:
		say(await repair(p, 90.0), "with everything broken, made and fitted a new %s" % Flight.Part.keys()[p])
	print("  worst case, replacing parts: %.0f seconds until the scoop works properly" % (_time - t))
	for p: int in Flight.Part.size():
		if f.broken(p):
			await repair(p, 90.0)
	say(f.how_many_broken() == 0, "then replaced everything else")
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
var _odd_breaks: int = 0
## True while a check breaks things on purpose.
var _forced: bool = false
var _breaks_were: int = 0


## A rough patch counts as seen while it's on the screen, or while there's a warning pointing at it.
func _watch_weather() -> void:
	var f: Flight = game.flight
	if game.breaks > _breaks_were and f.rough <= 0.0 and not _forced:
		_odd_breaks += 1
	_breaks_were = game.breaks
	if not game.hud.is_menu_open() and f.rough > 0.02:
		for p: Storm.Patch in f.storm.patches:
			var gap: Vector2 = Vector2(Storm.gap(f.x, p.x), p.h - f.height)
			if gap.length() < p.r + 24.0 and _seen.get(p, 0.0) < SEEN_FOR and f.storm.time > 8.0:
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
	for kind: int in 3:
		for careful: bool in [true, false]:
			let_go()
			await tap("restart")
			await wait(0.5)
			var f: Flight = game.flight
			_time = 0.0
			_hit_time = 0.0
			await gather(kind, 110.0, careful, 120.0)
			print("depth %d, %s: %.0fs, gathered %.0f, stored %.0f, hit for %.1fs, %d broke, %d replaced" % [
				kind, "careful" if careful else "straight", _time, f.total_in, f.stored(), _hit_time, game.breaks, game.proper_repairs])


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
		await _controls_check()
		await _repair_check()
	use_pad = false
	await _broken_check()
	await _boiler_pipe_check()
	await _level_check()
	await _calm_check()
	await _line_check()
	print("text: ", _text_problems.keys().slice(0, 10))




## Prints the frame rate in the busiest part of the storm. Run it without --fixed-fps.
func _demo_speed() -> void:
	var f: Flight = game.flight
	f.x = 90.0
	f.height = -35.0
	f.tank = 80.0
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, 10.0)
	f.lower_scoop()
	await take_wheel()
	await wait(3.0)
	print("at the wheel, deep in the storm: %d frames a second" % Engine.get_frames_per_second())
	await take("crank_right")
	await wait(3.0)
	print("walking, deep in the storm: %d frames a second" % Engine.get_frames_per_second())


func _demo_crate() -> void:
	await again()
	await _crate_controls("")


func _demo_zoom() -> void:
	for pad: bool in [false, true]:
		use_pad = pad
		await _zoom_check()


func _demo_crowded() -> void:
	await _crowded_check()


func _demo_controls() -> void:
	await _controls_check()


## Puts the ship beside the wreck, balanced at its height.
func _beside_wreck() -> void:
	var f: Flight = game.flight
	f.x = T.WRECK.x - 32.0
	f.height = T.WRECK.y + 3.0
	f.tank = 70.0
	for side: String in ["left", "right", "set_left", "set_right"]:
		f.set(side, (f.height - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT * 0.5 + 1.0)
	await wait(1.0)


func _demo_winch() -> void:
	await _beside_wreck()
	note("beside the wreck")
	await winch_aboard()
	note("winched: boiler %d, hook %s at %s said %s" % [game.flight.boiler, game.winch.hook(), game.winch.at, game.hud._message])
	await shot("after")
	await place_boiler(1)
	await shot("placed")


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
