extends Node
## Plays the game with real key, mouse and controller events, for quick checks and captures.
##   --check             finishes several different trips and prints what happened
##   --demo=NAME         plays one scene. Outside headless mode, it saves pictures in captures/

const T := preload("res://tuning.gd")
const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")
const Flight := preload("res://flight.gd")

const KEYS: Dictionary[String, Key] = {
	"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "jump": KEY_SPACE,
	"use": KEY_E, "other": KEY_Q, "restart": KEY_R, "menu": KEY_ESCAPE}
const PADS: Dictionary[String, JoyButton] = {
	"jump": JOY_BUTTON_A, "use": JOY_BUTTON_Y, "other": JOY_BUTTON_B, "tie": JOY_BUTTON_X,
	"restart": JOY_BUTTON_BACK, "menu": JOY_BUTTON_START}

var game: Node
var mode: String = ""
var use_pad: bool = false

var _fails: int = 0
var _shots: int = 0
var _time: float = 0.0
var _film: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(5)
	_go.call_deferred()


func _go() -> void:
	await wait(0.6)
	if mode == "--check":
		await _check()
		print("FAILED: %d" % _fails if _fails > 0 else "ALL GOOD")
	else:
		_film = DisplayServer.get_name() != "headless"
		await call("_demo_" + mode.get_slice("=", 1))
	get_tree().quit(1 if _fails > 0 else 0)


func say(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func wait(seconds: float) -> void:
	for i: int in maxi(1, int(seconds * 120.0)):
		await get_tree().physics_frame
		_time += 1.0 / 120.0


# --- Buttons ---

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
	for attempt: int in 3:
		var there: bool = await run_to(place.x)
		await wait(0.35)
		if there and game.near(place):
			return true
	return game.near(place)


func set_valve(place: Vector2, open: bool) -> void:
	var f: Flight = game.flight
	var now: bool = f.open_left
	if place == Ship.VALVE_RIGHT:
		now = f.open_right
	elif place == Ship.VALVE_WORKSHOP:
		now = f.open_workshop
	if now == open:
		return
	if not await go_to(place):
		say(false, "couldn't get to the valve at %s (player at %s)" % [place, game.player.position])
	await tap("use")


func set_dive(down: bool) -> void:
	if not await go_to(Ship.HELM):
		say(false, "couldn't get to the Dive control (player at %s)" % game.player.position)
	if game.flight.diving != down and not game.next_seen:
		await tap("use")


func shot(label: String) -> void:
	if not _film:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures"))
	_shots += 1
	get_viewport().get_texture().get_image().save_png("res://captures/%s-%02d-%s.png" % [mode.get_slice("=", 1), _shots, label])


func note(what: String) -> void:
	var f: Flight = game.flight
	print("  %3.0fs  %s  [height %.0f, tank %.0f, balloons %.0f and %.0f, lean %.0f, reach %.0f, spare %.0f]" % [
		_time, what, f.height, f.tank, f.left, f.right, rad_to_deg(f.lean), f.reach, f.spare])


func heat_gap() -> float:
	var f: Flight = game.flight
	return absf(T.START_TANK + T.START_BALLOON * 2.0 + f.total_in - f.total_out - f.stored())


# --- A whole trip ---

func dive_for(seconds: float, label: String) -> void:
	await set_dive(true)
	var t: float = 0.0
	while t < seconds:
		await wait(0.5)
		t += 0.5
		if absf(t - 6.0) < 0.1:
			await shot("going-down")
		if absf(t - 16.0) < 0.1:
			await shot("deep")
	note(label)
	await shot("before-rise")
	await set_dive(false)


## Options: stay, spot, shut (which balloon to shut off for the first dive), starve (shut both while fixing),
## tie (tie down the apples), and then ("go", "dive").
func trip(name: String, o: Dictionary) -> Dictionary:
	print("--- " + name)
	_time = 0.0
	var f: Flight = game.flight
	await wait(1.0)
	await shot("start")
	if o.has("tie"):
		await _tie_apples()
	if o.has("shut"):
		await set_valve(Ship.VALVE_RIGHT if o["shut"] == "right" else Ship.VALVE_LEFT, false)
	await dive_for(o["stay"], "rising after %ds" % int(o["stay"]))
	await set_valve(Ship.VALVE_LEFT, true)
	await set_valve(Ship.VALVE_RIGHT, true)
	await go_to(Ship.WINCH)
	# Wait to arrive. If the ship starts sinking first, dive again.
	var tries: int = 0
	var waited: float = 0.0
	while f.boiler != Flight.Boiler.HANGING and waited < 300.0:
		if game.wreck_in_reach():
			if not _told_wreck:
				_told_wreck = true
				note("reached the wreck")
				await shot("wreck")
			if not game.near(Ship.WINCH):
				await go_to(Ship.WINCH)
			press("use", true)
			await wait(0.5)
			waited += 0.5
			if f.boiler_share > 0.4 and f.boiler_share < 0.55:
				await shot("winching")
			continue
		press("use", false)
		await wait(0.5)
		waited += 0.5
		if absf(waited - 7.0) < 0.1:
			await shot("climbing")
		if f.climb_speed < -0.1 and f.in_storm() <= 0.02 or (f.tank < 1.0 and f.in_storm() > 0.0 and f.climb_speed < 0.02):
			tries += 1
			note("didn't make it to the wreck, so diving again")
			await dive_for(20.0, "rising again")
			await go_to(Ship.WINCH)
			waited += 25.0
	press("use", false)
	_told_wreck = false
	say(f.boiler == Flight.Boiler.HANGING, "winched the boiler over")
	note("boiler aboard")
	await wait(0.3)
	await shot("hanging")
	var goal: float = Ship.SPOTS[o["spot"]].x
	press("left", true)
	while float(f.boiler_x) > goal + 4.0 and waited < 400.0:
		await wait(0.03)
		waited += 0.03
	press("left", false)
	await wait(0.15)
	await shot("choosing")
	await tap("use")
	say(f.spot == o["spot"], "put it at place %d" % int(o["spot"]))
	await wait(1.5)
	note("boiler placed")
	if o.has("starve"):
		await set_valve(Ship.VALVE_RIGHT, false)
		await set_valve(Ship.VALVE_LEFT, false)
	await set_valve(Ship.VALVE_WORKSHOP, true)
	note("workshop valve open")
	await wait(1.0)
	await shot("fixing")
	# Wait for the repair. If the heat runs out, dive for more.
	waited = 0.0
	while not f.fixed and waited < 300.0:
		await wait(0.5)
		waited += 0.5
		if f.tank < 0.3 and f.climb_speed < -0.1 or (f.in_storm() > 0.0 and f.tank < 1.0 and f.climb_speed < 0.02):
			note("out of heat before it's fixed, so diving again")
			await shot("out-of-heat")
			await set_valve(Ship.VALVE_LEFT, true)
			await set_valve(Ship.VALVE_RIGHT, true)
			await dive_for(18.0, "rising with the boiler aboard")
			waited += 30.0
	say(f.fixed, "fixed the boiler")
	note("boiler fixed")
	await wait(2.6)
	await shot("fixed")
	await set_valve(Ship.VALVE_WORKSHOP, false)
	await set_valve(Ship.VALVE_LEFT, true)
	await set_valve(Ship.VALVE_RIGHT, true)
	await go_to(Ship.HELM)
	waited = 0.0
	while not game.next_seen and waited < 300.0:
		await wait(0.5)
		waited += 0.5
		if f.climb_speed < -0.05 and f.tank < 0.5 and waited > 12.0 or (waited > 40.0 and f.climb_speed < 0.02):
			note("not high enough yet, so diving again")
			await dive_for(18.0, "rising with the boiler fixed")
			waited += 1.0
	say(game.next_seen, "spotted the next wreck")
	await go_to(Ship.HELM)
	await wait(1.5)
	say(game.near(Ship.HELM), "at the Dive control to choose")
	note("choosing")
	await shot("next-wreck")
	var spare: float = f.spare
	var seconds: float = _time
	await tap("use" if o["then"] == "go" else "other")
	await wait(3.0)
	await shot("leaving")
	await wait(3.2)
	say(game.hud.is_ended() and game.choice == o["then"], "the trip ends with the choice: " + game.choice)
	await shot("end")
	print("  ENDING  %s | %s" % [game.hud._end_title, " | ".join(PackedStringArray(game.hud._end_lines))])
	say(heat_gap() < 0.05, "no heat went missing (%.4f)" % heat_gap())
	print("  %d dives, %.0f seconds, spare heat for the next trip: %.0f, cargo lost: %s" % [game.dives, seconds, spare, game.lost])
	return {"dives": game.dives, "time": seconds, "spare": spare, "lost": game.lost.size()}


var _told_wreck: bool = false


func _tie_apples() -> void:
	for c: Crate in game.crates:
		if c.kind == Crate.Kind.APPLES:
			await run_to(c.position.x - 42.0)
			game.player.facing = 1.0
			await wait(0.1)
			press("tie", true)
			await wait(1.0)
			press("tie", false)
			await wait(0.1)
			say(c.tied, "tied down the apples")


func again() -> void:
	await tap("restart")
	await wait(0.4)
	var f: Flight = game.flight
	var fresh: bool = (f.boiler == Flight.Boiler.ON_WRECK and not f.fixed and not game.next_seen and game.choice == ""
		and game.crates.size() == 5 and not game.hud.is_ended() and absf(f.height - T.START_HEIGHT) < 2.0)
	say(fresh, "start again gives you a fresh trip")


const PLAN_GOOD := {"stay": 19.0, "spot": 0, "starve": true, "then": "go"}
const PLAN_LEVEL := {"stay": 46.0, "spot": 1, "shut": "right", "then": "dive", "tie": true}
const PLAN_POOR := {"stay": 3.0, "spot": 2, "then": "go"}
const PLAN_GREEDY := {"stay": 60.0, "spot": 1, "then": "dive"}


func _check() -> void:
	await trip("Keyboard: leave at a good time, workshop roof, all the heat to the workshop", PLAN_GOOD)
	await again()
	await trip("Keyboard: shut off the right balloon for the dive, then put it in the middle", PLAN_LEVEL)
	await again()
	await trip("Keyboard: stay far too long, everything left on", PLAN_GREEDY)
	await again()
	use_pad = true
	await trip("Controller: leave far too early, by the scoop, everything left on", PLAN_POOR)
	say(game.hud.device != 0, "the prompts match the controller")
	await again()
	await _menu_check()
	await _lazy_check()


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
	press("other", true)
	for i: int in 3:
		await get_tree().process_frame
	press("other", false)
	say(not get_tree().paused, "controller: B closes the menu")
	game.set_steady(false)


## The worst things a player could do, and the way back from each.
func _lazy_check() -> void:
	var f: Flight = game.flight
	print("--- Doing nothing for four minutes")
	await wait(240.0)
	note("after doing nothing")
	await dive_for(20.0, "dived anyway")
	await go_to(Ship.WINCH)
	await _until(func() -> bool: return game.wreck_in_reach(), 90.0)
	say(game.wreck_in_reach(), "you can still reach the wreck after doing nothing for ages")
	await again()
	f = game.flight
	print("--- Sitting at the bottom of the storm for three minutes with both balloons empty")
	await set_dive(true)
	await wait(180.0)
	note("at the bottom")
	await set_dive(false)
	await _until(func() -> bool: return f.in_storm() <= 0.0, 120.0)
	note("after pressing Rise")
	say(f.in_storm() <= 0.0, "you can always climb out of the storm")
	await again()
	f = game.flight
	print("--- Emptying one balloon, shutting it off, and letting the boiler hang over the side")
	f.boiler = Flight.Boiler.HANGING
	f.boiler_share = 1.0
	f.boiler_x = Ship.BEAM_END
	f.right = 0.0
	f.open_right = false
	await wait(30.0)
	note("as badly as we could leave it")
	say(await go_to(Ship.VALVE_LEFT), "you can still climb to the roof")
	await set_valve(Ship.VALVE_RIGHT, true)
	say(f.open_right, "you can still reach the right valve")
	await go_to(Ship.WINCH)
	await tap("use")
	press("left", true)
	await _until(func() -> bool: return float(f.boiler_x) <= 60.0, 20.0)
	press("left", false)
	await tap("use")
	await wait(1.0)
	say(f.spot == Flight.Spot.MIDDLE, "you can still bring the boiler in")
	await dive_for(20.0, "diving from there")
	await _until(func() -> bool: return f.in_storm() <= 0.0, 60.0)
	note("recovered")
	say(f.in_storm() <= 0.0 and absf(rad_to_deg(f.lean)) < 6.0, "and get back to level, safe air")
	say(heat_gap() < 0.05 + T.START_BALLOON, "no extra heat appeared")
	print("--- Falling off")
	await run_to(400.0)
	press("right", true)
	await _until(func() -> bool: return game.player.hauling, 5.0)
	press("right", false)
	say(game.player.hauling, "the safety line catches you")
	await wait(2.5)
	say(not game.player.hauling and game.player.grounded, "and puts you back on deck")


func _until(done: Callable, limit: float) -> void:
	var t: float = 0.0
	while t < limit and not done.call():
		await wait(0.1)
		t += 0.1


# --- Scenes ---

func _demo_trace() -> void:
	var f: Flight = game.flight
	await wait(1.0)
	f.height = 82.0
	f.left = 30.0
	f.right = 30.0
	f.tank = 25.0
	print("near winch ", await go_to(Ship.WINCH))
	press("use", true)
	await _until(func() -> bool: return f.boiler == Flight.Boiler.HANGING, 12.0)
	press("use", false)
	press("left", true)
	for i: int in 40:
		if i == 11:
			await _until(func() -> bool: return float(f.boiler_x) <= -406.0, 5.0)
			press("left", false)
			await wait(0.15)
			print("spot under: ", game.spot_under_boiler(), " y ", game._boiler_at)
			await tap("use")
			print("after use: ", f.boiler, " ", f.spot)
		await wait(0.5)
		var s: String = "%.1f lean %.1f boiler %.0f (%d) busy %s player %s |" % [i * 0.5, rad_to_deg(f.lean), f.boiler_x, f.boiler, game.player.busy, game.player.position.round()]
		for c: Crate in game.crates:
			s += " %s %s v%.0f st%.1f%s" % [Crate.NAMES[c.kind], c.position.round(), c.linear_velocity.length(), c.strain, " LOOSE" if c.loose else ""]
		print(s)


func _demo_good() -> void:
	await trip("good", PLAN_GOOD)


func _demo_level() -> void:
	await trip("level", PLAN_LEVEL)


func _demo_poor() -> void:
	use_pad = true
	await trip("poor", PLAN_POOR)


func _demo_greedy() -> void:
	await trip("greedy", PLAN_GREEDY)


func _demo_steady() -> void:
	game.set_steady(true)
	await trip("steady", PLAN_POOR)
