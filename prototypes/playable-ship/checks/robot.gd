extends Node
## Plays the game by sending real key, mouse and controller events, for quick checks and captures.
##   --check           plays through the controls and prints what worked
##   --demo=NAME       plays a scene and saves pictures in captures/

const T := preload("res://tuning.gd")
const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")

var game: Node
var mode: String = ""
var _fails: int = 0
var _shots: int = 0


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
		await call("_demo_" + mode.get_slice("=", 1))
	get_tree().quit(1 if _fails > 0 else 0)


func wait(seconds: float) -> void:
	for i: int in int(seconds * 120.0):
		await get_tree().physics_frame


func key(code: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func mouse(button: MouseButton, down: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


func pad(button: JoyButton, down: bool) -> void:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


func axis(which: JoyAxis, value: float) -> void:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.axis = which
	e.axis_value = value
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	key(code, true)
	await wait(0.08)
	key(code, false)
	await wait(0.04)


## Runs to a spot like a person would, jumping when something's in the way.
func run_to(x: float, limit: float = 5.0) -> bool:
	var t: float = 0.0
	var stuck: float = 0.0
	var going: int = 0
	var ok: bool = false
	while t < limit:
		var gap: float = x - float(game.player.position.x)
		if absf(gap) < 14.0:
			ok = true
			break
		var way: int = 1 if gap > 0.0 else -1
		if way != going:
			key(KEY_D, way > 0)
			key(KEY_A, way < 0)
			going = way
		stuck = stuck + 1.0 / 120.0 if game.player._pushing != null or absf(game.player.linear_velocity.x) < 60.0 else 0.0
		if stuck > 0.06:
			key(KEY_SPACE, true)
			await wait(0.3)
			key(KEY_SPACE, false)
			t += 0.3
			stuck = 0.0
		await get_tree().physics_frame
		t += 1.0 / 120.0
	key(KEY_D, false)
	key(KEY_A, false)
	await get_tree().physics_frame
	return ok


func crate(kind: int) -> Crate:
	for c: Crate in game.crates:
		if c.kind == kind:
			return c
	return null


func shot(label: String = "") -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures"))
	_shots += 1
	var path: String = "res://captures/%s-%02d%s.png" % [mode.get_slice("=", 1), _shots, label]
	get_viewport().get_texture().get_image().save_png(path)


func log_state(label: String) -> void:
	var s: String = "%s lean=%.1f ball=%.0f player=(%.0f,%.0f)" % [label, rad_to_deg(game.lean), game.ballast_x, game.player.position.x, game.player.position.y]
	for c: Crate in game.crates:
		s += " | %s %.0f,%.0f v%.0f%s%s%s" % [Crate.NAMES[c.kind], c.position.x, c.position.y, c.linear_velocity.length(),
			" LOOSE" if c.loose else "", " TIED" if c.tied else "", " LOST" if c.lost else ""]
	print(s)


# --- Scenes ---

func _demo_watch() -> void:
	log_state("start")
	await _pull()
	for i: int in 24:
		await wait(0.4)
		log_state("%.1f" % (0.4 * (i + 1)))
		if i % 2 == 0 and DisplayServer.get_name() != "headless":
			await shot()


func _pull() -> void:
	await run_to(Ship.LEVER.x)
	await tap(KEY_E)


func say(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _check() -> void:
	var p: Node = game.player
	say(game.crates.size() == 7 and absf(game.lean) < 0.05, "it starts level, with seven crates")

	# Keyboard and mouse
	say(await run_to(255.0), "walks and jumps along the deck (D, Space)")
	var hen: Crate = crate(Crate.Kind.HEN)
	say(await run_to(-150.0), "jumps back over everything (A, Space)")
	await tap(KEY_R)
	p = game.player
	hen = crate(Crate.Kind.HEN)
	# Put the player next to the hen, so the next steps always start the same way.
	p.position = Vector2(hen.position.x - 48.0, -30.0)
	await wait(0.4)
	say(p.target == hen, "picks out the hen")
	var before: float = hen.position.x
	mouse(MOUSE_BUTTON_LEFT, true)
	await wait(0.1)
	key(KEY_A, true)
	await wait(0.8)
	say(p.held == hen and hen.position.x < before - 25.0, "drags a crate (left mouse), moved %.0f" % (hen.position.x - before))
	key(KEY_A, false)
	mouse(MOUSE_BUTTON_LEFT, false)
	await wait(0.2)
	say(p.held == null, "lets go")
	before = hen.position.x
	key(KEY_D, true)
	await wait(1.1)
	key(KEY_D, false)
	say(hen.position.x > before + 25.0, "pushes a crate by walking, moved %.0f" % (hen.position.x - before))
	p.position = Vector2(hen.position.x - 48.0, -30.0)
	await wait(0.3)
	mouse(MOUSE_BUTTON_RIGHT, true)
	await wait(1.1)
	mouse(MOUSE_BUTTON_RIGHT, false)
	say(hen.tied and p.ropes_left == 2, "ties a crate (right mouse)")
	await wait(0.2)
	say(await run_to(Ship.LADDER_X), "gets back to the ladder")
	key(KEY_W, true)
	await wait(1.6)
	key(KEY_W, false)
	await wait(0.2)
	say(absf(p.feet().y - Ship.UPPER_Y) < 4.0 and not p.climbing, "climbs to the roof (W), feet at %.0f" % p.feet().y)
	await run_to(-260.0)
	await run_to(Ship.LADDER_X)
	key(KEY_S, true)
	await wait(1.6)
	key(KEY_S, false)
	say(p.feet().y > -6.0, "climbs back down (S), feet at %.0f" % p.feet().y)
	await run_to(Ship.LEVER.x)
	await tap(KEY_E)
	await wait(4.0)
	log_state("leaning")
	say(rad_to_deg(game.lean) > 9.0, "the lever tips the ship (E)")
	say(hen.tied and absf(hen.linear_velocity.x) < 1.0, "the tied crate stays put")
	say(await run_to(0.0, 6.0), "walks downhill while it's tipped")
	say(await run_to(-260.0, 6.0), "walks back uphill while it's tipped")
	await wait(14.0)
	log_state("settled")
	say(absf(game.ballast_x) < 1.0 and not game.scrambling, "the weight comes home and the scramble ends")
	for c: Crate in game.crates:
		if not c.lost:
			say(c.position.y < 2.0 and c.linear_velocity.length() < 3.0, "%s is still and above the deck" % Crate.NAMES[c.kind])
	await _still_check("after the first scramble")
	# Now the other way, into the cabin.
	var left_before: int = 0
	for c: Crate in game.crates:
		left_before += 0 if c.lost else 1
	await run_to(Ship.LEVER.x, 8.0)
	await tap(KEY_E)
	await wait(4.0)
	game._ball_stay = 60.0
	await wait(9.0)
	log_state("leaning left")
	await _still_check("piled up against the cabin wall")
	var left_after: int = 0
	for c: Crate in game.crates:
		left_after += 0 if c.lost else 1
	say(left_after == left_before, "nothing is lost on the cabin side")
	say(await run_to(0.0, 8.0), "gets out of the cabin past the pile")
	await tap(KEY_R)
	await wait(0.3)
	p = game.player
	var all_back: bool = p.ropes_left == 3 and absf(game.lean) < 0.03 and game.ballast_x == 0.0
	for c: Crate in game.crates:
		all_back = all_back and not c.lost and not c.tied
	say(all_back, "start again puts everything back (R)")

	await _dive_check()
	await _pad_check()


func _still_check(when: String) -> void:
	var low: Dictionary = {}
	var high: Dictionary = {}
	for i: int in 120:
		await get_tree().physics_frame
		for c: Crate in game.crates:
			if c.lost:
				continue
			var v: Vector3 = Vector3(c.position.x, c.position.y, c.rotation * 30.0)
			low[c] = v if i == 0 else (low[c] as Vector3).min(v)
			high[c] = v if i == 0 else (high[c] as Vector3).max(v)
	var worst: float = 0.0
	for c: Crate in low:
		worst = maxf(worst, ((high[c] as Vector3) - (low[c] as Vector3)).length())
	say(worst < 1.5, "crates don't jitter %s (most movement in a second: %.2f)" % [when, worst])


## Follow a crate over the edge, grab it in the air, and come back with it.
func _demo_hold() -> void:
	for kind: int in [Crate.Kind.APPLES, Crate.Kind.IRON]:
		var c: Crate = crate(kind)
		await tap(KEY_E)
		await run_to(c.position.x - c.size.x * 0.5 - 24.0, 6.0)
		game.player.facing = 1.0
		log_state("ready")
		mouse(MOUSE_BUTTON_LEFT, true)
		for i: int in 16:
			await wait(0.5)
			print("%s held=%s lean %.1f at %.0f v %.0f, player %.0f" % [Crate.NAMES[kind], game.player.held == c, rad_to_deg(game.lean), c.position.x, c.linear_velocity.x, game.player.position.x])
			if i == 10:
				key(KEY_A, true)
		key(KEY_A, false)
		mouse(MOUSE_BUTTON_LEFT, false)
		await tap(KEY_R)
		await wait(0.5)


## Tie whichever crate is nearest to a kind, from its uphill side.
func _tie_kind(kind: int) -> bool:
	var c: Crate = crate(kind)
	var t: float = 0.0
	while t < 4.0 and not c.over_edge and game.player.target != c:
		await run_to(c.position.x - c.size.x * 0.5 - 22.0, 0.6)
		t += 0.6
		key(KEY_D, true)
		await wait(0.03)
		key(KEY_D, false)
	mouse(MOUSE_BUTTON_RIGHT, true)
	await wait(1.0)
	mouse(MOUSE_BUTTON_RIGHT, false)
	await wait(0.1)
	return c.tied


## A whole go, start to finish: this is the one to record.
func _demo_show() -> void:
	var quiet: bool = DisplayServer.get_name() == "headless"
	await wait(1.2)
	await tap(KEY_E)
	await wait(0.3)
	await run_to(120.0, 4.0)
	print("hen tied: ", await _tie_kind(Crate.Kind.HEN))
	log_state("after hen")
	if not quiet:
		await shot("-tied")
	var apples: Crate = crate(Crate.Kind.APPLES)
	key(KEY_D, true)
	key(KEY_SPACE, true)
	await wait(0.35)
	key(KEY_SPACE, false)
	var t: float = 0.0
	while not game.player.overboard and t < 4.0:
		await wait(0.05)
		t += 0.05
	mouse(MOUSE_BUTTON_LEFT, true)
	for i: int in 6:
		await wait(0.12)
		if not quiet:
			await shot("-dive")
	key(KEY_D, false)
	await wait(2.2)
	log_state("after dive")
	mouse(MOUSE_BUTTON_LEFT, false)
	for i: int in 16:
		await wait(0.6)
		if not quiet and i < 6:
			await shot("-after")
	log_state("end")
	await wait(2.0)


func _demo_steady() -> void:
	game.set_steady(true)
	await tap(KEY_E)
	await run_to(0.0)
	await wait(2.0)
	await shot()


func _demo_dive() -> void:
	await _dive_check()


func _dive_check() -> void:
	var pics: bool = mode.begins_with("--demo") and DisplayServer.get_name() != "headless"
	await tap(KEY_E)
	game.player.position = Vector2(250, -30)
	var apples: Crate = crate(Crate.Kind.APPLES)
	var t: float = 0.0
	while apples.position.x < 430.0 and t < 8.0:
		await get_tree().physics_frame
		t += 1.0 / 120.0
	key(KEY_D, true)
	var steps: int = 0
	while not game.player.hauling and t < 14.0:
		await get_tree().physics_frame
		t += 1.0 / 120.0
		steps += 1
		if game.player.overboard or game.player.position.x > 515.0:
			mouse(MOUSE_BUTTON_LEFT, true)
		if steps % 12 == 0 and mode.begins_with("--demo"):
			print("t%.1f player %s v%s apples %s gap %.0f held %s" % [t, game.player.position.round(), game.player.linear_velocity.round(), apples.position.round(), game.player._distance_to(apples), game.player.held])
			if pics:
				await shot()
	key(KEY_D, false)
	say(game.player.hauling, "the safety line catches you")
	var saved: Crate = game.player._haul_crate
	say(saved != null, "a crate grabbed going over comes back too (%s)" % (Crate.NAMES[saved.kind] if saved != null else "none"))
	if pics:
		for i: int in 5:
			await wait(0.3)
			await shot("-haul")
	await wait(3.0)
	mouse(MOUSE_BUTTON_LEFT, false)
	say(not game.player.hauling, "and puts you back on your feet at %s" % game.player.position)
	await tap(KEY_R)
	await wait(0.3)


func _pad_check() -> void:
	var p: Node = game.player
	pad(JOY_BUTTON_Y, true)
	await wait(0.1)
	pad(JOY_BUTTON_Y, false)
	await wait(0.1)
	say(game.scrambling and game.hud.device != 0, "controller: Y pulls the lever and the prompts change")
	pad(JOY_BUTTON_BACK, true)
	await wait(0.1)
	pad(JOY_BUTTON_BACK, false)
	await wait(0.3)
	p = game.player
	say(not game.scrambling, "controller: View starts again")
	axis(JOY_AXIS_LEFT_X, 1.0)
	await wait(1.0)
	axis(JOY_AXIS_LEFT_X, 0.0)
	await wait(0.2)
	var fish: Crate = crate(Crate.Kind.FISH)
	say(p.position.x > -200.0 and p.target == fish, "controller: the stick moves you")
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait(0.2)
	say(p.held == fish, "controller: RT grabs")
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await wait(0.1)
	pad(JOY_BUTTON_X, true)
	await wait(1.0)
	say(fish.tied, "controller: X ties")
	pad(JOY_BUTTON_X, false)
	await wait(0.1)
	pad(JOY_BUTTON_A, true)
	await wait(0.2)
	say(p.position.y < -40.0, "controller: A jumps")
	pad(JOY_BUTTON_A, false)
	await wait(0.8)
	pad(JOY_BUTTON_X, true)
	await wait(0.6)
	pad(JOY_BUTTON_X, false)
	say(not fish.tied and p.ropes_left == 3, "controller: X unties and gives the rope back")
	pad(JOY_BUTTON_START, true)
	await get_tree().process_frame
	await get_tree().process_frame
	pad(JOY_BUTTON_START, false)
	await get_tree().process_frame
	say(game.hud.is_menu_open() and get_tree().paused, "controller: Menu pauses")
	for b: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A]:
		pad(b, true)
		for i: int in 3:
			await get_tree().process_frame
		pad(b, false)
		for i: int in 3:
			await get_tree().process_frame
	say(game.steady, "controller: turns the steady view on from the menu")
	pad(JOY_BUTTON_B, true)
	await get_tree().process_frame
	await get_tree().process_frame
	pad(JOY_BUTTON_B, false)
	say(not get_tree().paused, "controller: B closes the menu")
