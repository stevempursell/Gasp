extends Node2D
## Puts the pieces together, tips the ship and runs the scramble.
##
## The ship really leans, but the sums are done as if you were standing on it: the floors stay put
## and "down" swings around. The camera then shows the ship tipping, or keeps the ship still and
## tips the sky in the steady view. Both show the same thing happening. Because the floors never
## move under anyone's feet, walking and sliding don't jitter.

const T := preload("res://tuning.gd")
const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")
const Player := preload("res://player.gd")
const Sounds := preload("res://sounds.gd")
const Fx := preload("res://fx.gd")
const Hud := preload("res://hud.gd")
const SKY := preload("res://sky.gdshader")

## What is where at the start: kind, then where its bottom edge sits.
const START: Array[Array] = [
	[Crate.Kind.PUMPKIN, Vector2(-405, Ship.UPPER_Y)],
	[Crate.Kind.BOOKS, Vector2(-300, Ship.UPPER_Y)],
	[Crate.Kind.FISH, Vector2(-92, 0)],
	[Crate.Kind.IRON, Vector2(45, 0)],
	[Crate.Kind.BOTTLES, Vector2(40, -60)],
	[Crate.Kind.HEN, Vector2(190, 0)],
	[Crate.Kind.APPLES, Vector2(318, 0)],
]

var lean: float = 0.0
var lean_v: float = 0.0
var _lean_was: float = 0.0
var _ball_was: float = 0.0
var ballast_x: float = 0.0
var steady: bool = false
var crates: Array[Crate] = []
var player: Player
var ship: Ship
var hud: Hud
var scrambling: bool = false

var _sounds: Sounds
var _fx: Fx
var _camera: Camera2D
var _sky: ColorRect
var _front: ColorRect
var _drift: Vector2 = Vector2.ZERO
var _look: Vector2 = Vector2(0, -75)
var _shake: float = 0.0
var _t: float = 0.0
var _slow_left: float = 0.0
var _ball_from: float = 0.0
var _ball_to: float = 0.0
var _ball_t: float = 1.0
var _ball_stay: float = 0.0
var _tick_wait: float = 0.0
var _next_side: float = 1.0
var _level_moment: float = 0.0
var _calm: float = 0.0
var _lost_this_time: int = 0
var _close_calls: int = 0
var _creak_wait: float = 1.0
var _hen_wait: float = 2.0
var _first_pull: bool = true
var _dive_hint: bool = true
var _lever_to: float = 0.0


func _ready() -> void:
	_add_controls()
	_sky = _cloud_layer(-10, 0.0)
	_front = _cloud_layer(4, 1.0)
	ship = Ship.new()
	add_child(ship)
	_fx = Fx.new()
	add_child(_fx)
	_camera = Camera2D.new()
	_camera.ignore_rotation = false
	_camera.zoom = Vector2(T.ZOOM, T.ZOOM)
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_sounds = Sounds.new()
	add_child(_sounds)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	hud.restart_chosen.connect(restart)
	hud.steady_chosen.connect(set_steady)
	hud.sound_chosen.connect(func(on: bool) -> void:
		AudioServer.set_bus_mute(0, not on)
		hud.refresh_menu(steady, on))
	restart()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--check") or arg.begins_with("--demo"):
			var robot: Node = (load("res://checks/robot.gd") as GDScript).new()
			robot.set("game", self)
			robot.set("mode", arg)
			add_child(robot)


func _cloud_layer(order: int, front: float) -> ColorRect:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = order
	add_child(layer)
	var holder: Node2D = Node2D.new()
	holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	layer.add_child(holder)
	var rect: ColorRect = ColorRect.new()
	rect.size = Vector2(3600, 3600)
	rect.position = -rect.size * 0.5
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SKY
	mat.set_shader_parameter("front", front)
	rect.material = mat
	holder.add_child(rect)
	return rect


func _add_controls() -> void:
	_bind("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_bind("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_bind("climb_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)
	_bind("climb_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_bind("jump", [KEY_SPACE], [JOY_BUTTON_A])
	_bind("grab", [], [JOY_BUTTON_RIGHT_SHOULDER], JOY_AXIS_TRIGGER_RIGHT, 1.0, MOUSE_BUTTON_LEFT)
	_bind("tie", [], [JOY_BUTTON_X], -1, 0.0, MOUSE_BUTTON_RIGHT)
	_bind("lever", [KEY_E], [JOY_BUTTON_Y])
	_bind("restart", [KEY_R], [JOY_BUTTON_BACK])
	_bind("menu", [KEY_ESCAPE], [JOY_BUTTON_START])
	# Godot's menus don't use A, B, W or S unless we add them.
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e: InputEventJoypadButton = InputEventJoypadButton.new()
		e.button_index = pair[1]
		e.device = -1
		InputMap.action_add_event(pair[0], e)
	for pair: Array in [["ui_up", KEY_W], ["ui_down", KEY_S]]:
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = pair[1]
		InputMap.action_add_event(pair[0], e)


func _bind(action: String, keys: Array, buttons: Array, axis: int = -1, way: float = 0.0, mouse: int = 0) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.3)
	for k: Key in keys:
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b: JoyButton in buttons:
		var e: InputEventJoypadButton = InputEventJoypadButton.new()
		e.button_index = b
		e.device = -1
		InputMap.action_add_event(action, e)
	if axis >= 0:
		var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
		e.axis = axis as JoyAxis
		e.axis_value = way
		e.device = -1
		InputMap.action_add_event(action, e)
	if mouse > 0:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = mouse as MouseButton
		e.device = -1
		InputMap.action_add_event(action, e)


func restart() -> void:
	for c: Crate in crates:
		c.queue_free()
	crates.clear()
	if player != null:
		player.queue_free()
	lean = 0.0
	lean_v = 0.0
	ballast_x = 0.0
	_lean_was = 0.0
	_ball_was = 0.0
	_ball_t = 1.0
	_ball_from = 0.0
	_ball_to = 0.0
	_next_side = 1.0
	_lever_to = 0.0
	scrambling = false
	_shake = 0.0
	_slow_left = 0.0
	Engine.time_scale = 1.0
	_fx.clear()
	_set_gravity(Vector2.DOWN)
	_level_moment = 0.0
	for item: Array in START:
		var c: Crate = Crate.new()
		c.setup(item[0], item[1])
		c.thumped.connect(_on_thump)
		c.broke_loose.connect(_on_broke_loose)
		add_child(c)
		crates.append(c)
		_level_moment += c.mass * c.position.x
	player = Player.new()
	player.setup(Vector2(-362, 0))
	player.crates = crates
	_connect_player()
	add_child(player)
	hud.crates = crates
	hud.new_run()
	hud.say("Pull the lever, then save your crates!" if _first_pull else "Everything's back aboard.", 5.0 if _first_pull else 2.0)


func set_steady(on: bool) -> void:
	steady = on
	hud.refresh_menu(steady, hud.sound_on)


func _connect_player() -> void:
	player.stepped.connect(func() -> void:
		_sounds.play("step", 0.22)
		if absf(lean) > 0.14:
			_fx.dust(player.feet(), 1, 0.4))
	player.jumped.connect(func() -> void: _sounds.play("whoosh", 0.16, 1.8))
	player.landed.connect(func(speed: float) -> void:
		_sounds.play("knock", clampf(speed / 1500.0, 0.1, 0.5), 0.8)
		_fx.dust(player.feet(), 5, 0.7))
	player.bonked.connect(func() -> void:
		_sounds.play("knock", 0.7, 1.4)
		_fx.splinters(player.position, 4, Color("fff1a8"))
		_bump(0.35))
	player.grabbed.connect(func(c: Crate) -> void:
		_sounds.play("knock", 0.25, 1.5)
		if c.kind == Crate.Kind.HEN:
			_sounds.play("cluck", 0.4))
	player.slipped.connect(func(_c: Crate) -> void:
		_sounds.play("unrope", 0.4)
		hud.say("It slipped out of your hands!", 2.0))
	player.tie_started.connect(func() -> void: _sounds.play("rope", 0.35))
	player.tied_down.connect(func(c: Crate) -> void:
		_sounds.play("rope", 0.6, 1.3)
		_sounds.play("clunk", 0.6, 1.5)
		_fx.dust(c.position + Vector2(0, c.size.y * 0.5), 7, 0.8)
		_bump(0.1)
		if player.ropes_left == 0:
			hud.say("That was your last rope. Untie a crate to use its rope again.", 3.0))
	player.untied.connect(func(_c: Crate) -> void: _sounds.play("unrope", 0.5))
	player.out_of_ropes.connect(func() -> void:
		_sounds.play("knock", 0.4, 0.7)
		hud.flash_ropes()
		hud.say("No ropes left. Untie another crate first, or hold on to this one.", 3.0))
	player.line_caught.connect(func() -> void:
		_sounds.play("rope", 0.6, 0.7)
		_sounds.play("creak", 0.5, 1.5)
		_bump(0.3))
	player.hauled_in.connect(func(c: Crate) -> void:
		if c != null:
			_sounds.play("bell", 0.6)
			hud.say("Your safety line pulled you both back. You saved the %s!" % Crate.NAMES[c.kind], 3.5)
		else:
			hud.say("Your safety line pulled you back.", 2.2))


func _set_gravity(dir: Vector2) -> void:
	var space: RID = get_world_2d().space
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR, dir)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, T.GRAVITY)


func _bump(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)


# --- The lever and the big weight ---

func near_lever() -> bool:
	return absf(player.position.x - Ship.LEVER.x) < 62.0 and player.feet().y > -90.0 and not player.hauling


func pull_lever() -> void:
	_first_pull = false
	_move_ball()
	_sounds.play("clunk", 0.9)
	_sounds.play("creak2", 0.5, 0.8)
	_fx.dust(Ship.LEVER, 4, 0.6)
	_bump(0.12)


func _move_ball() -> void:
	_ball_from = ballast_x
	_ball_t = 0.0
	_calm = 0.0
	if absf(_ball_to) < 1.0:
		_ball_to = _next_side * T.BALLAST_REACH
		_next_side = -_next_side
		if not scrambling:
			_lost_this_time = 0
			_close_calls = 0
		scrambling = true
	else:
		_ball_to = 0.0
	_lever_to = 0.62 * signf(_ball_to)


func _step_ballast(dt: float) -> void:
	if _ball_t >= 1.0:
		if absf(_ball_to) > 1.0:
			# The machine winds up while the weight is out. The lever creeps back and the ticks speed up.
			_ball_stay = maxf(0.0, _ball_stay - dt)
			var left: float = _ball_stay / T.BALLAST_STAYS
			_lever_to = 0.62 * signf(_ball_to) * left
			_tick_wait -= dt
			if _tick_wait <= 0.0:
				_tick_wait = 0.14 + 0.7 * left
				_sounds.play("step", 0.35, 2.4 - left)
			if _ball_stay <= 0.0:
				_move_ball()
				_sounds.play("clunk", 0.8, 0.9)
				_sounds.play("creak", 0.5)
				hud.say("Nearly there! The weight is rolling back.", 2.0)
		return
	var out: bool = absf(_ball_to) > 1.0
	_ball_t = minf(1.0, _ball_t + dt / (T.BALLAST_OUT_TIME if out else T.BALLAST_HOME_TIME))
	# Going out, it picks up speed until it hits. Coming home, it slows into its notch.
	var k: float = pow(_ball_t, 1.9) if out else smoothstep(0.0, 1.0, _ball_t)
	ballast_x = lerpf(_ball_from, _ball_to, k)
	if _ball_t < 1.0:
		return
	if not out:
		_sounds.play("clunk", 0.6, 0.8)
		_bump(0.1)
		return
	_ball_stay = T.BALLAST_STAYS
	_sounds.play("boom", 1.0)
	_sounds.play("clang", 0.5, 0.6)
	ship.jolt(1.0)
	_bump(0.6)
	lean_v += 0.10 * signf(_ball_to)
	for c: Crate in crates:
		c.hop(Vector2(0, -T.SLAM_HOP))
		if not c.lost:
			_fx.dust(c.position + Vector2(0, c.size.y * 0.5), 2, 0.5)
	for i: int in 9:
		_fx.dust(Vector2(-480.0 + 120.0 * float(i), 0), 1, 0.7)


func _step_lean(dt: float) -> void:
	var moment: float = ballast_x * T.BALLAST_WEIGHT
	var cargo: float = -_level_moment
	for i: int in crates.size():
		var c: Crate = crates[i]
		# The ship is trimmed for its starting cargo. Once a crate goes over, the trim is reset without it.
		var x: float = (START[i][1] as Vector2).x if c.lost or c.over_edge else c.position.x
		cargo += c.mass * x
	moment += cargo * T.CARGO_PULL
	if not player.overboard:
		moment += player.position.x * T.PLAYER_WEIGHT * T.CARGO_PULL
	var target: float = deg_to_rad(T.MAX_LEAN) * tanh(moment / T.LEAN_WEIGHT)
	lean_v += ((target - lean) * T.LEAN_SPEED * T.LEAN_SPEED - lean_v * 2.0 * T.LEAN_SETTLE * T.LEAN_SPEED) * dt
	lean += lean_v * dt


# --- Every step ---

func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed("restart"):
		restart()
		return
	if near_lever() and Input.is_action_just_pressed("lever"):
		pull_lever()
	_lean_was = lean
	_ball_was = ballast_x
	_step_ballast(dt)
	_step_lean(dt)
	var down: Vector2 = Vector2.DOWN.rotated(-lean)
	_set_gravity(down)
	_fx.gravity_dir = down
	player.gravity_dir = down
	player.step(dt)
	var moving: float = 0.0
	var rattle: float = 0.0
	var busy: bool = _ball_t < 1.0 or player.hauling or player.overboard
	var alarm: float = 0.0
	for c: Crate in crates:
		c.step(dt, down)
		if c.lost:
			continue
		if c.trembling():
			rattle = maxf(rattle, 0.4 + 0.6 * c.strain)
		if c.tied:
			continue
		var speed: float = c.linear_velocity.length()
		if speed > 12.0 or c.over_edge:
			busy = true
		if c.supported:
			moving += clampf((speed - 15.0) / 300.0, 0.0, 1.0) * sqrt(c.mass)
			if speed > 110.0 and randf() < dt * 22.0:
				_fx.dust(c.position + Vector2(-signf(c.linear_velocity.x) * c.size.x * 0.5, c.size.y * 0.5), 1, 0.55)
		if c.position.x > Ship.DECK_RIGHT - 190.0 and (speed > 25.0 or c.trembling()):
			alarm = 1.0
		_check_overboard(c, down)
	ship.gap_alarm = move_toward(ship.gap_alarm, alarm, dt * 4.0)
	_sounds.set_loop("scrape", minf(0.5, moving * 0.3), 0.75 + minf(0.5, moving * 0.25))
	_sounds.set_loop("rattle", rattle * 0.28)
	var rolling: float = 1.0 if _ball_t < 1.0 else 0.0
	_sounds.set_loop("roll", rolling * (0.2 + 0.4 * _ball_t), 0.7 + 0.6 * _ball_t)
	_sounds.set_loop("wind", 0.12 + absf(lean) * 0.35, 0.9 + absf(lean) * 0.5)
	_step_mood(dt)
	_step_scramble(dt, busy)


func _check_overboard(c: Crate, down: Vector2) -> void:
	var outside: bool = not Ship.DECK_AREA.has_point(c.position)
	if outside and not c.over_edge:
		c.over_edge = true
		c.linear_damp = T.OVERBOARD_DRAG
		_sounds.play("whoosh", 0.6, 0.8)
		if c.kind == Crate.Kind.HEN:
			_sounds.play("squawk", 0.7)
			_fx.feathers(c.position, 6)
		if not c.held and T.EDGE_SLOWMO < 1.0:
			_slow_left = T.EDGE_SLOWMO_TIME
	elif not outside and c.over_edge and c.supported:
		c.over_edge = false
		c.linear_damp = 0.0
		_close_calls += 1
	if c.position.dot(down) > T.LOST_DEPTH and not (player.hauling and c.held):
		c.lost = true
		c.visible = false
		c.collision_layer = 0
		c.collision_mask = 0
		c.set_deferred("freeze", true)
		_lost_this_time += 1
		_fx.poof(c.position)
		_sounds.play("pop", 0.4)
		if c.kind == Crate.Kind.HEN:
			_fx.hen_flies_home(c.position)
			_sounds.play("squawk", 0.8)
			hud.say("You lost the hen's crate. She's not happy, but she's flying home.", 4.0)
		elif _dive_hint and not player.overboard:
			_dive_hint = false
			hud.say("Next time, jump after it and hold %s! Your safety line will bring you back." % hud.word_for("grab"), 5.0)
		else:
			hud.say("You lost the %s!" % Crate.NAMES[c.kind], 2.5)


func _step_mood(dt: float) -> void:
	_creak_wait -= dt * (0.25 + absf(lean) * 3.0 + absf(lean_v) * 7.0)
	if _creak_wait <= 0.0:
		_creak_wait = randf_range(0.8, 1.8)
		_sounds.play("creak" if lean_v * lean > 0.0 else "creak2", clampf(0.12 + absf(lean_v) * 1.6, 0.1, 0.6), randf_range(0.7, 1.2))
	for c: Crate in crates:
		if c.kind != Crate.Kind.HEN or c.lost:
			continue
		var scared: bool = c.trembling() or c.linear_velocity.length() > 60.0
		_hen_wait -= dt * (4.0 if scared else 1.0)
		if _hen_wait <= 0.0:
			_hen_wait = randf_range(2.0, 5.0)
			_sounds.play("cluck", 0.4 if scared else 0.16, 1.2 if scared else 0.95)


func _step_scramble(dt: float, busy: bool) -> void:
	if not scrambling:
		return
	_calm = 0.0 if busy or absf(lean_v) > 0.05 else _calm + dt
	if _calm < T.CALM_TIME:
		return
	scrambling = false
	var left: int = 0
	for c: Crate in crates:
		if not c.lost:
			left += 1
	if left == crates.size():
		_sounds.play("bell", 0.7)
		hud.say("Every crate is still aboard! Want to try again?", 4.5)
	elif _lost_this_time == 0 and left > 0:
		_sounds.play("bell", 0.5)
		hud.say("You didn't lose any that time!", 3.5)
	elif left == 0:
		hud.say("They're all gone. Start again to get them back.", 5.0)
	elif left == 1:
		hud.say("Only one crate left. Hang on to it!", 4.0)
	else:
		hud.say("It's calm again. You still have %d crates." % left, 4.0)


func _on_thump(c: Crate, strength: float) -> void:
	var low: float = 1.5 - sqrt(c.mass) * 0.36
	_sounds.play("thump", strength * 0.8, low)
	if strength > 0.2:
		_fx.dust(c.position + Vector2(0, c.size.y * 0.5), int(strength * 9.0), 0.5 + strength * 0.6)
		_bump(strength * 0.16 * sqrt(c.mass))
	if strength > 0.4:
		_fx.splinters(c.position, int(strength * 6.0), Crate.WOOD[c.kind].lightened(0.2))
	match c.kind:
		Crate.Kind.BOTTLES:
			_sounds.play("clink", minf(0.6, strength + 0.1))
		Crate.Kind.IRON:
			_sounds.play("clang", strength * 0.6, 0.7)
		Crate.Kind.HEN:
			if strength > 0.22:
				_sounds.play("squawk", strength * 0.8, 1.2)
				_fx.feathers(c.position, 4)


func _on_broke_loose(c: Crate) -> void:
	if not c.held:
		_sounds.play("knock", 0.5, 1.3 - c.mass * 0.1)
		_fx.dust(c.position + Vector2(0, c.size.y * 0.5), 6, 0.7)


# --- What you see ---

func _process(dt: float) -> void:
	var real: float = dt / maxf(0.01, Engine.time_scale)
	_t += dt
	_slow_left = maxf(0.0, _slow_left - real)
	Engine.time_scale = move_toward(Engine.time_scale, T.EDGE_SLOWMO if _slow_left > 0.0 else 1.0, real * 5.0)
	_shake = maxf(0.0, _shake - real * 2.2)
	var part: float = Engine.get_physics_interpolation_fraction()
	var lean_now: float = lerpf(_lean_was, lean, part)
	var shown: float = 0.0 if steady else lean_now
	ship.lean = lean_now
	ship.lean_v = lean_v
	ship.ballast_x = lerpf(_ball_was, ballast_x, part)
	ship.lever_angle = lerp_angle(ship.lever_angle, _lever_to, 1.0 - exp(-16.0 * dt))
	var at: Vector2 = player.shown_position().rotated(shown)
	var want: Vector2 = Vector2(at.x * T.LOOK_AHEAD, -75.0)
	if player.overboard or player.hauling:
		# Follow them down.
		want.x += signf(at.x) * maxf(0.0, absf(at.x) - 420.0) * 0.9
		want.y = lerpf(-75.0, at.y + 90.0, clampf(at.y / 260.0, 0.0, 1.0))
	_look = _look.lerp(want, 1.0 - exp(-(11.0 if player.overboard else 3.2) * real))
	var view: Vector2 = _look
	if not steady:
		view.y += sin(_t * 0.9) * 5.0
		var s: float = _shake * _shake * 11.0 * T.SHAKE
		view += Vector2(sin(_t * 71.0), sin(_t * 83.0 + 1.0)) * s
	_camera.position = view.rotated(-shown)
	_camera.rotation = -shown
	_camera.force_update_scroll()
	_drift += Vector2(dt * 62.0, 0)
	var middle: Vector2 = get_viewport_rect().size * 0.5
	for rect: ColorRect in [_sky, _front]:
		var holder: Node2D = rect.get_parent()
		holder.position = middle
		holder.rotation = shown - lean_now
		(rect.material as ShaderMaterial).set_shader_parameter("drift", _drift + _look)
	_update_prompts()


func _screen(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p


func _prompt(at: Vector2, action: String, text: String, progress: float = -1.0) -> void:
	var p: Hud.Prompt = Hud.Prompt.new()
	p.at = at
	p.action = action
	p.text = text
	p.progress = progress
	hud.prompts.append(p)


func _update_prompts() -> void:
	hud.prompts.clear()
	hud.ropes_left = player.ropes_left
	if player.hauling:
		return
	var falling: Crate = player.dive_target() if player.overboard and player.held == null else null
	if falling != null:
		_prompt(_screen(falling.position) + Vector2(0, -62), "grab", "Hold to dive")
		return
	var c: Crate = player.target
	if near_lever():
		var text: String = "Bring the weight back to the middle"
		if absf(_ball_to) < 1.0:
			text = "Send the weight to the " + ("right" if _next_side > 0.0 else "left")
		_prompt(_screen(Ship.LEVER + Vector2(0, -92)), "lever", text)
	if c != null and is_instance_valid(c) and not c.lost:
		var top: Vector2 = _screen(c.position) + Vector2(0, -c.size.length() * 0.5 - 34.0)
		top.y = minf(top.y, _screen(player.position).y - 72.0)
		if c.tied:
			_prompt(top, "tie", "Untie", player.tie_progress if player.tying == c else -1.0)
		elif player.tying == c:
			_prompt(top, "tie", "Tying", player.tie_progress)
		else:
			var tie_ok: bool = player.can_tie(c) and player.ropes_left > 0
			if tie_ok:
				_prompt(top, "tie", "Tie")
				top.y -= 46.0
			if player.held == null and not player.climbing:
				_prompt(top, "grab", "Grab")
	elif absf(player.position.x - Ship.LADDER_X) < 24.0 and not player.climbing and player.feet().y > -8.0:
		_prompt(_screen(Vector2(Ship.LADDER_X, -96)), "climb", "Climb")
