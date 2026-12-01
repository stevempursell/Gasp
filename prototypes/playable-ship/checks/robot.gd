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
	"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "jump": KEY_SPACE, "fix": KEY_F, "take": KEY_G,
	"use": KEY_E, "other": KEY_Q, "restart": KEY_R, "menu": KEY_ESCAPE}
const PADS: Dictionary[String, JoyButton] = {
	"jump": JOY_BUTTON_A, "use": JOY_BUTTON_Y, "other": JOY_BUTTON_B, "tie": JOY_BUTTON_X,
	"fix": JOY_BUTTON_LEFT_SHOULDER, "restart": JOY_BUTTON_BACK, "menu": JOY_BUTTON_START}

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
	if what == "grab" or what == "tie":
		if use_pad:
			if what == "grab":
				_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0 if down else 0.0)
			else:
				_button(PADS["tie"], down)
		else:
			var m: InputEventMouseButton = InputEventMouseButton.new()
			m.button_index = MOUSE_BUTTON_LEFT if what == "grab" else MOUSE_BUTTON_RIGHT
			m.pressed = down
			Input.parse_input_event(m)
	elif use_pad and what == "take":
		_axis(JOY_AXIS_TRIGGER_LEFT, 1.0 if down else 0.0)
	elif use_pad and what in ["left", "right"]:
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
func run_to(x: float, limit: float = 7.0) -> bool:
	var t: float = 0.0
	var stuck: float = 0.0
	var going: String = ""
	while t < limit:
		var gap: float = x - float(game.player.position.x)
		if absf(gap) < 12.0:
			break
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


func go_to(place: Vector2) -> bool:
	let_go()
	if game.at_wheel:
		await tap("use")
		await wait(0.1)
	var want_roof: bool = place.y < -100.0
	for attempt: int in 4:
		if want_roof == on_roof():
			break
		await run_to(Ship.LADDER_X)
		var way: String = "up" if want_roof else "down"
		press(way, true)
		await wait(1.5)
		press(way, false)
		await wait(0.3)
	for attempt: int in 4:
		var there: bool = await run_to(place.x)
		await wait(0.2)
		if there and game.near(place) and absf(place.x - float(game.player.position.x)) < (24.0 if attempt < 3 else 54.0):
			return true
	return game.near(place) or (place == Ship.WORKBENCH and game.here() == "bench")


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
	if game.at_wheel:
		return true
	if not await go_to(Ship.HELM):
		return false
	await tap("use")
	return game.at_wheel


## Steers like a person: pushes up or down until the ship will settle near that height, and sets the speed.
func steer_to(height: float, set_speed: float) -> void:
	var f: Flight = game.flight
	var will_settle: float = f.height_with(f.set_left + f.set_right)
	hold("up", will_settle < height - 1.5)
	hold("down", will_settle > height + 1.5)
	hold("right", f.set_speed < set_speed - 0.04)
	hold("left", f.set_speed > set_speed + 0.04)


## The closest height to this one that keeps clear of the rough patches coming up.
func safe_height(want: float, seconds: float = 9.0) -> float:
	var f: Flight = game.flight
	var best: float = want
	for step: int in 40:
		for way: float in [1.0, -1.0]:
			var h: float = want + way * float(step) * 2.0
			var clear: bool = true
			for p: Storm.Patch in f.storm.patches:
				var across: float = Storm.gap(f.x, p.x)
				var later: float = across - (f.speed - p.drift) * seconds
				var close: float = p.r + 21.0
				if minf(absf(across), absf(later)) > close and signf(across) == signf(later):
					continue
				# The ship reaches 21 up and 7 down, or 20 down with the scoop out.
				var down: float = 7.0 + 13.0 * f.scoop_out
				if p.h > h - down - p.r and p.h < h + 21.0 + p.r:
					clear = false
			if clear:
				return h
	return best


## Patches or properly repairs anything broken.
func patch_everything() -> void:
	var f: Flight = game.flight
	for p: int in Flight.Part.size():
		if f.parts[p] != Flight.State.BROKEN:
			continue
		note("going to patch %s" % Flight.Part.keys()[p])
		for attempt: int in 4:
			var there: bool = await go_to(game.ship.part_stand(p))
			if not there:
				continue
			hold("fix", true)
			await wait(0.6)
			if f.leaks[p] > 0.02:
				await shot_once("burst-pipe")
			await until(func() -> bool: return f.parts[p] != Flight.State.BROKEN, 2.5)
			hold("fix", false)
			if f.parts[p] != Flight.State.BROKEN:
				break
		say(f.parts[p] != Flight.State.BROKEN, "patched %s" % Flight.Part.keys()[p])


func lower_scoop() -> void:
	var f: Flight = game.flight
	if f.scoop_out >= 1.0 and not f.scoop_shut:
		return
	await reel_scoop()
	if await go_to(Ship.SCOOP_HANDLE):
		await tap("use")
		await wait(T.SCOOP_DROP_TIME + 0.2)


func reel_scoop() -> void:
	var f: Flight = game.flight
	for attempt: int in 3:
		if f.scoop_out <= 0.0:
			return
		if await go_to(Ship.SCOOP_HANDLE):
			hold("use", true)
			await until(func() -> bool: return f.scoop_out <= 0.0, 5.0)
			hold("use", false)
			await wait(0.1)


## Dives into the closest current of this kind (0 shallow, 1 in the middle, 2 deep), and follows it until
## the ship has this much heat. If "careful", it steers around rough patches.
func gather(kind: int, until_stored: float, careful: bool, limit: float = 150.0) -> void:
	var f: Flight = game.flight
	var started: float = _time
	var began_with: float = f.total_in
	var deep: float = T.CURRENTS[kind * 3][1]
	if not await take_wheel():
		say(false, "couldn't get to the wheel (player at %s)" % game.player.position)
		return
	# Get into the storm first, then lower the scoop.
	while f.height > deep + 27.0 and _time - started < 40.0:
		var h: float = deep + 22.0
		steer_to(safe_height(h) if careful else h, 0.35)
		await wait(0.1)
	let_go()
	await lower_scoop()
	while f.stored() < until_stored and _time - started < limit and f.tank < f.tank_holds() - 3.0:
		if f.how_many_broken() > 0:
			await patch_everything()
		if f.scoop_shut:
			await lower_scoop()
		if not await take_wheel():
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
		steer_to(safe_height(h, 4.0) if careful else h, speed)
		if f.flow_scoop > 1.2 and f.scoop_out >= 1.0 and not game.hud._message_age < 1.5:
			await shot_once("scoop-down")
		await wait(0.1)
	let_go()
	note("gathered %.0f in %.0fs" % [f.total_in - began_with, _time - started])


## Climbs to the wreck and stops beside it. Returns whether the winch can reach.
func fly_to_wreck(limit: float = 160.0) -> bool:
	var f: Flight = game.flight
	var started: float = _time
	if not await take_wheel():
		return false
	var good_for: float = 0.0
	while _time - started < limit:
		if f.how_many_broken() > 0:
			await patch_everything()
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
		good_for = good_for + 0.1 if game.wreck_in_reach() and absf(f.speed) < 0.5 else 0.0
		if good_for > 1.0:
			let_go()
			return true
		# It can't get there with what it has.
		if f.tank < 0.3 and f.height < T.WRECK.y - 14.0 and f.climb_speed < 0.1:
			break
		await wait(0.1)
	let_go()
	return false


func winch_aboard() -> bool:
	var f: Flight = game.flight
	if not await go_to(Ship.WINCH):
		return false
	await until(func() -> bool: return game.wreck_in_reach(), 8.0)
	hold("use", true)
	await until(func() -> bool: return f.boiler_share > 0.5 or not game.wreck_in_reach(), 6.0)
	await shot_once("winching")
	await until(func() -> bool: return f.boiler == Flight.Boiler.HANGING or not game.wreck_in_reach(), 8.0)
	hold("use", false)
	await wait(0.3)
	return f.boiler == Flight.Boiler.HANGING


func place_boiler(spot: int) -> void:
	var f: Flight = game.flight
	if not game.player.busy:
		await go_to(Ship.WINCH)
		await tap("use")
	var goal_x: float = Ship.SPOTS[spot].x
	await wait(0.6)
	hold("left", f.boiler_x > goal_x)
	hold("right", f.boiler_x < goal_x)
	await until(func() -> bool: return absf(f.boiler_x - goal_x) < 22.0, 12.0)
	let_go()
	await wait(0.1)
	await shot_once("choosing-spot")
	await tap("use")
	await wait(1.5)
	say(f.spot == spot, "put the boiler at place %d" % spot)


## Uses the cranks to level the ship, like a person would: a bit at a time, then wait and see.
func level_ship(limit: float = 70.0) -> void:
	var f: Flight = game.flight
	var started: float = _time
	note("levelling")
	while _time - started < limit:
		if absf(rad_to_deg(f.lean)) < 2.5 and absf(f.lean_v) < 0.02:
			break
		if not await go_to(Ship.CRANK_RIGHT):
			continue
		# Right side down needs more lift on the right.
		var lean: float = rad_to_deg(f.lean)
		var button: String = "use" if lean > 0.0 else "other"
		hold(button, true)
		await wait(clampf(absf(lean) * 0.12, 0.1, 1.4))
		hold(button, false)
		await wait(2.2)
	note("levelled")


## Makes pipe and lays it along the route. Gathers more heat if it runs out.
func lay_route(route: int) -> void:
	var f: Flight = game.flight
	if not await go_to(Ship.TANK_AT):
		say(false, "couldn't get to the tank")
	await wait(0.2)
	await shot_once("choosing-route")
	if f.route != route:
		await tap("use" if route == 0 else "other")
	say(f.route == route, "chose route %d" % route)
	var started: float = _time
	while not f.connected() and _time - started < 200.0:
		if game.player.pipes == 0:
			await go_to(Ship.WORKBENCH)
			var need: int = mini(T.MOST_CARRIED, f.pieces_for(f.route) - f.laid)
			if game.here() != "bench":
				await wait(0.1)
				continue
			while f.queue.size() + f.rack_pipes + game.player.pipes < need and f.queue.size() < T.MOST_QUEUED:
				await tap("use")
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
		if f.laid >= f.pieces_for(f.route):
			break
		await go_to(Ship.piece_stand(f.spot, f.route, f.laid))
		hold("fix", true)
		var was: int = f.laid
		await until(func() -> bool: return f.laid > was, 2.0)
		hold("fix", false)
		@warning_ignore("integer_division")
		if f.laid == f.pieces_for(f.route) / 2 + 1:
			await shot_once("laying-pipe")
	say(f.connected(), "laid all the pipe and connected the boiler")


## A whole trip. Options: kind of current, heat to gather, careful, spot, route, level and then ("go", "dive").
func trip(title: String, o: Dictionary) -> void:
	if _loud:
		print("--- " + title)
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
		await patch_everything()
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
	print("  %s: %.0f seconds, %d dives, %d things broke, %d patched, cargo lost: %s" % [title, seconds, dives, game.breaks, game.patches, game.lost])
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
const PLAN_MIDDLE := {"kind": 2, "heat": 125.0, "careful": false, "spot": 1, "route": 1, "then": "dive"}
const PLAN_SCOOP := {"kind": 1, "heat": 108.0, "careful": true, "spot": 2, "route": 1, "level": true, "then": "dive"}


func _check() -> void:
	await trip("keyboard, careful, boiler on the roof", PLAN_GOOD)
	await again()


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


## Starts with the boiler already placed, to try laying pipe.
func _demo_pipe() -> void:
	var f: Flight = game.flight
	f.tank = 60.0
	f.boiler = Flight.Boiler.PLACED
	f.boiler_share = 1.0
	f.spot = Flight.Spot.ROOF
	f.boiler_x = Ship.SPOTS[0].x
	await wait(1.0)
	await go_to(Ship.TANK_AT)
	await tap("use")
	print("route ", f.route)
	for i: int in 3:
		print("bench ", await go_to(Ship.WORKBENCH), " at ", game.player.position, " here ", game.here(), " books ", game.crates[1].position)
		await tap("use")
		print("queue ", f.queue, " rack ", f.rack_pipes, " pipes ", game.player.pipes)
	await lay_route(0)
	note("done")


## Compares diving to each depth, with and without steering around the weather.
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
			print("depth %d, %s: %.0fs, gathered %.0f, stored %.0f, hit for %.1fs, %d broke, %d patched" % [
				kind, "careful" if careful else "straight", _time, f.total_in, f.stored(), _hit_time, game.breaks, game.patches])


## Flies straight into a rough patch with the scoop down, then patches what breaks. For pictures.
func _demo_burst() -> void:
	var f: Flight = game.flight
	f.x = 30.0
	f.height = 2.0
	f.set_left = 15.2
	f.set_right = 15.2
	f.left = 15.2
	f.right = 15.2
	f.tank = 55.0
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
	await patch_everything()
	await wait(0.5)
	await shot_once("patched")
