extends Node2D
## Puts the pieces together and runs one trip.
##
## flight.gd works out how the ship flies. Here, the floors stay put and "down" swings around as the
## ship leans. The camera then shows the ship tipping, or keeps the ship still and tips the sky in
## the steady view. Because the floors never move under anyone's feet, walking doesn't jitter.

const T := preload("res://tuning.gd")
const Flight := preload("res://flight.gd")
const Ship := preload("res://ship.gd")
const Scenery := preload("res://scenery.gd")
const Weather := preload("res://weather.gd")
const Crate := preload("res://crate.gd")
const Player := preload("res://player.gd")
const Sounds := preload("res://sounds.gd")
const Fx := preload("res://fx.gd")
const Hud := preload("res://hud.gd")
const SKY := preload("res://sky.gdshader")

## The cargo at the start: what it is, then where its bottom edge sits.
const START: Array[Array] = [
	[Crate.Kind.PUMPKIN, Vector2(-490, Ship.UPPER_Y)],
	[Crate.Kind.BOOKS, Vector2(-425, 0)],
	[Crate.Kind.FISH, Vector2(-142, 0)],
	[Crate.Kind.BOTTLES, Vector2(102, 0)],
	[Crate.Kind.APPLES, Vector2(480, 0)],
]
const SPOT_WORDS: Array[String] = [
	"Put it here: takes the least heat to fix, but tips you left",
	"Put it here: keeps you level, but takes the most heat to fix",
	"Put it here: scoops up more heat once it's fixed, but tips you towards the gap",
]

var flight: Flight
var steady: bool = false
var crates: Array[Crate] = []
var player: Player
var ship: Ship
var hud: Hud

## How the trip went, for the last screen.
var dives: int = 0
var stayed_too_long: bool = false
var kept_heat: bool = false
var fixed_with_balloons_shut: bool = false
var lost: Array[String] = []
## "", "go" or "dive".
var choice: String = ""
var next_seen: bool = false

var _sounds: Sounds
var _fx: Fx
var _scenery: Scenery
var _weather: Weather
var _dark: CanvasModulate
var _camera: Camera2D
var _sky: ColorRect
var _front: ColorRect
var _drift: float = 0.0
var _look: Vector2 = Vector2(50, -110)
var _shake: float = 0.0
var _t: float = 0.0
var _lean_was: float = 0.0
var _boiler_at: Vector2 = Vector2.ZERO
var _boiler_was: Vector2 = Vector2.ZERO
var _level_moment: float = 0.0
var _told: Dictionary[String, bool] = {}
var _best_spare: float = -1.0
var _was_fixed: bool = false
var _choice_time: float = 0.0
var _choice_spare: float = -1.0
var _creak_wait: float = 1.0
var _hen_wait: float = 2.0
var _flash: float = 0.0
var _flash_wait: float = 3.0
var _click_wait: float = 0.0
var _steam_wait: float = 0.0


func _ready() -> void:
	_add_controls()
	_sky = _cloud_layer(-10, 0.0)
	_front = _cloud_layer(4, 1.0)
	_weather = Weather.new()
	_front.get_parent().add_child(_weather)
	_dark = CanvasModulate.new()
	add_child(_dark)
	_scenery = Scenery.new()
	_scenery.z_index = -5
	_scenery.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_scenery)
	ship = Ship.new()
	ship.flight = Flight.new()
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
	hud.flight = ship.flight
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
	_bind("use", [KEY_E], [JOY_BUTTON_Y])
	_bind("other", [KEY_Q], [JOY_BUTTON_B])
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
	flight = Flight.new()
	ship.flight = flight
	ship.home_glow = 0.0
	ship.set_boiler_solid(-1)
	_scenery.flight = flight
	_scenery.next_seen = 0.0
	hud.flight = flight
	hud.next_seen = false
	dives = 0
	stayed_too_long = false
	kept_heat = false
	fixed_with_balloons_shut = false
	lost = []
	choice = ""
	next_seen = false
	_told = {}
	_best_spare = -1.0
	_was_fixed = false
	_choice_time = 0.0
	_lean_was = 0.0
	_shake = 0.0
	_flash = 0.0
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
	player.setup(Vector2(-160, 0))
	player.crates = crates
	_connect_player()
	add_child(player)
	_place_boiler(0.0)
	_boiler_was = _boiler_at
	hud.new_run()
	hud.say("There's a broken boiler on that wreck up there. It could warm our home.", 6.0)


func set_steady(on: bool) -> void:
	steady = on
	hud.refresh_menu(steady, hud.sound_on)


## Says something once per trip.
func _tell(key: String, text: String, seconds: float = 5.0) -> void:
	if not _told.has(key) and choice == "":
		_told[key] = true
		hud.say(text, seconds)


func _connect_player() -> void:
	player.stepped.connect(func() -> void: _sounds.play("step", 0.22))
	player.jumped.connect(func() -> void: _sounds.play("whoosh", 0.16, 1.8))
	player.landed.connect(func(speed: float) -> void:
		_sounds.play("knock", clampf(speed / 1500.0, 0.1, 0.5), 0.8)
		_fx.dust(player.feet(), 5, 0.7))
	player.bonked.connect(func() -> void:
		_sounds.play("knock", 0.7, 1.4)
		_fx.splinters(player.position, 4, Color("fff1a8"))
		_bump(0.35))
	player.grabbed.connect(func(_c: Crate) -> void: _sounds.play("knock", 0.25, 1.5))
	player.tie_started.connect(func() -> void: _sounds.play("rope", 0.35))
	player.tied_down.connect(func(c: Crate) -> void:
		_sounds.play("rope", 0.6, 1.3)
		_sounds.play("clunk", 0.6, 1.5)
		_fx.dust(c.position + Vector2(0, c.size.y * 0.5), 7, 0.8))
	player.untied.connect(func(_c: Crate) -> void: _sounds.play("unrope", 0.5))
	player.line_caught.connect(func() -> void:
		_sounds.play("rope", 0.6, 0.7)
		_bump(0.3))
	player.hauled_in.connect(func() -> void: hud.say("Your safety line pulled you back.", 2.2))


func _set_gravity(dir: Vector2) -> void:
	var space: RID = get_world_2d().space
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR, dir)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, T.GRAVITY)


func _bump(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)


# --- Things the player can use ---

func near(place: Vector2) -> bool:
	# You can still reach it when you're standing on a crate.
	var above: float = place.y - player.feet().y
	return (absf(player.position.x - place.x) < 54.0 and above > -14.0 and above < 110.0
		and not player.climbing and not player.hauling)


func wreck_in_reach() -> bool:
	var slack: float = T.WRECK_REACH * (2.5 if flight.boiler == Flight.Boiler.HAULING else 1.0)
	return absf(T.WRECK_HEIGHT - flight.height) < slack


func _use_things(dt: float) -> void:
	if choice != "":
		return
	var used: bool = Input.is_action_just_pressed("use")
	var other: bool = Input.is_action_just_pressed("other")
	if player.busy:
		# Stop here, or the press that puts the boiler down would lift it up again.
		_run_crane(dt, used, other)
		return
	if near(Ship.WINCH):
		_use_winch(dt, used)
	elif near(Ship.HELM):
		if next_seen:
			if used:
				_choose("go")
			elif other:
				_choose("dive")
		elif used:
			_set_dive(not flight.diving)
	elif used and near(Ship.VALVE_LEFT):
		flight.open_left = not flight.open_left
		_valve_turned()
	elif used and near(Ship.VALVE_RIGHT):
		flight.open_right = not flight.open_right
		_valve_turned()
	elif used and near(Ship.VALVE_WORKSHOP):
		flight.open_workshop = not flight.open_workshop
		_valve_turned()
		if flight.open_workshop and not flight.workshop_busy() and not flight.fixed:
			hud.say("The workshop's ready. It needs something to fix.", 3.0)


func _valve_turned() -> void:
	_sounds.play("clunk", 0.5, 1.4)
	_sounds.play("creak2", 0.3, 1.6)


func _set_dive(down: bool) -> void:
	flight.diving = down
	_sounds.play("clunk", 0.9)
	_sounds.play("whoosh", 0.6, 0.7 if down else 1.2)
	_bump(0.15)
	if down:
		dives += 1
		_best_spare = -1.0
		if not flight.open_left and not flight.open_right:
			hud.say("Both balloons are shut off, so Dive can't take their heat.", 4.0)
	else:
		if flight.in_storm() > 0.2:
			if _best_spare > 3.0 and flight.spare < _best_spare - 3.0:
				stayed_too_long = true
			if flight.open_left != flight.open_right:
				kept_heat = true


func _use_winch(dt: float, used: bool) -> void:
	match flight.boiler:
		Flight.Boiler.ON_WRECK, Flight.Boiler.HAULING:
			if not wreck_in_reach():
				if flight.boiler == Flight.Boiler.HAULING:
					_drop_back()
				elif used:
					hud.say("The wreck's too far away to reach with the winch.", 3.0)
			elif Input.is_action_pressed("use"):
				flight.boiler = Flight.Boiler.HAULING
				# The winch has to work harder when the ship's tipped.
				var ease_off: float = clampf(1.0 - absf(rad_to_deg(flight.lean)) / 34.0, 0.35, 1.0)
				flight.boiler_share = minf(1.0, flight.boiler_share + dt / T.HAUL_IN_TIME * ease_off)
				flight.boiler_x = Ship.BEAM_END
				_click()
				_tell("heavy", "It's heavy! The ship's starting to tip.", 3.0)
				if flight.boiler_share >= 1.0:
					flight.boiler = Flight.Boiler.HANGING
					player.busy = true
					_sounds.play("clang", 0.5, 0.7)
					_bump(0.3)
					hud.say("Where should it go? Move it along the beam and watch the ship tip.", 5.0)
		Flight.Boiler.HANGING:
			if used and not player.busy:
				player.busy = true
		Flight.Boiler.PLACED:
			if used and not flight.fixed:
				flight.boiler = Flight.Boiler.HANGING
				flight.spot = Flight.Spot.NONE
				ship.set_boiler_solid(-1)
				player.busy = true
				_sounds.play("clunk", 0.7)


func _drop_back() -> void:
	flight.boiler = Flight.Boiler.ON_WRECK
	flight.boiler_share = 0.0
	_sounds.play("rope", 0.6, 0.6)
	hud.say("The line slipped, and the boiler swung back onto the wreck.", 4.0)


func _click() -> void:
	if _click_wait <= 0.0:
		_click_wait = 0.11
		_sounds.play("click", 0.3)


func spot_under_boiler() -> int:
	for i: int in Ship.SPOTS.size():
		if absf(flight.boiler_x - Ship.SPOTS[i].x) < 30.0:
			return i
	return -1


func _run_crane(dt: float, used: bool, other: bool) -> void:
	if flight.boiler != Flight.Boiler.HANGING or player.overboard or not near(Ship.WINCH):
		player.busy = false
		return
	if absf(_boiler_at.y - Ship.HANG_Y) > 3.0:
		return
	var move: float = Input.get_axis("move_left", "move_right")
	if absf(move) > 0.15:
		# It's slower going uphill.
		var slope: float = clampf(1.0 + sin(flight.lean) * signf(move) * 1.5, 0.4, 1.4)
		flight.boiler_x = clampf(flight.boiler_x + move * T.TROLLEY_SPEED * slope * dt, Ship.BEAM_LEFT + 40.0, Ship.BEAM_END)
		_click()
	var here: int = spot_under_boiler()
	if used and here >= 0:
		flight.boiler = Flight.Boiler.PLACED
		flight.spot = here as Flight.Spot
		flight.boiler_x = Ship.SPOTS[here].x
		ship.set_boiler_solid(here)
		player.busy = false
		_sounds.play("clunk", 0.8, 0.8)
		if flight.tank >= flight.repair_left():
			_tell("placed", "Now the workshop needs heat to fix it. Balloons share the same pipe.", 5.5)
		else:
			_tell("placed", "The workshop needs heat to fix it. There isn't enough in the tank.", 5.5)
	elif other:
		player.busy = false


func _choose(what: String) -> void:
	choice = what
	_choice_time = 0.0
	_choice_spare = flight.spare
	player.busy = true
	flight.diving = what == "dive"
	if what == "dive":
		dives += 1
	_sounds.play("clunk", 0.9)
	_sounds.play("bell", 0.6)
	hud.say("Let's go and see what's up there." if what == "go" else "Down we go. Let's get more heat first.", 4.0)


func _step_ending(dt: float) -> void:
	if choice == "" or hud.is_ended():
		return
	_choice_time += dt
	if _choice_time < 5.0:
		return
	var lines: Array[String] = []
	var title: String = "You set off for the new wreck"
	if choice == "dive":
		title = "You dived for more heat first"
		if _choice_spare >= 0.0:
			lines.append("You had enough to get there. Now you'll arrive with more to spare.")
		else:
			lines.append("You didn't have enough to get there. Now you'll have a better chance.")
	elif _choice_spare > 6.0:
		lines.append("You've got enough heat to get there, with some to spare.")
	elif _choice_spare >= 0.0:
		lines.append("You've got just enough heat to get there. It'll be close.")
	else:
		lines.append("You don't have enough heat to get there yet. You could sink before you arrive.")
	var trips: int = dives - (1 if choice == "dive" else 0)
	lines.append("It took one dive to bring the boiler to life." if trips == 1 else "It took %d dives to bring the boiler to life." % trips)
	match flight.spot:
		Flight.Spot.ROOF:
			lines.append("On the workshop roof, it was easy to fix. But the ship tips left.")
		Flight.Spot.MIDDLE:
			lines.append("In the middle, it took more heat to fix. But the ship stays level.")
		Flight.Spot.SCOOP:
			lines.append("By the scoop, it'll help you gather heat faster. But the ship tips towards the gap.")
	if fixed_with_balloons_shut:
		lines.append("You shut off both balloons so the workshop could have all the heat.")
	if kept_heat:
		lines.append("You kept one balloon hot during a dive.")
	if stayed_too_long:
		lines.append("You stayed in the storm a little too long, and the climb home cost you.")
	if not lost.is_empty():
		lines.append("The %s went overboard." % _list(lost))
	hud.show_end(title, lines)


func _list(words: Array[String]) -> String:
	if words.size() == 1:
		return words[0]
	return ", ".join(words.slice(0, -1)) + " and " + words[-1]


# --- Every step ---

func _physics_process(dt: float) -> void:
	if Input.is_action_just_pressed("restart"):
		restart()
		return
	_click_wait = maxf(0.0, _click_wait - dt)
	_lean_was = flight.lean
	_boiler_was = _boiler_at
	_use_things(dt)
	if flight.boiler == Flight.Boiler.HAULING and not wreck_in_reach():
		_drop_back()
	_weigh_cargo()
	flight.step(dt)
	flight.look_ahead(_goal())
	if flight.diving:
		_best_spare = maxf(_best_spare, flight.spare)
	_place_boiler(dt)
	var down: Vector2 = Vector2.DOWN.rotated(-flight.lean)
	_set_gravity(down)
	_fx.gravity_dir = down
	player.gravity_dir = down
	player.step(dt)
	var moving: float = 0.0
	var rattle: float = 0.0
	for c: Crate in crates:
		c.step(dt, down)
		if c.lost or c.tied:
			continue
		if c.trembling():
			rattle = maxf(rattle, 0.4 + 0.6 * c.strain)
			_tell("slip", "The cargo's starting to slip. You can tie it down.", 4.0)
		var speed: float = c.linear_velocity.length()
		if c.supported:
			moving += clampf((speed - 15.0) / 300.0, 0.0, 1.0) * sqrt(c.mass)
		_check_overboard(c, down)
	_sounds.set_loop("scrape", minf(0.5, moving * 0.3), 0.75 + minf(0.5, moving * 0.25))
	_sounds.set_loop("rattle", rattle * 0.22)
	var storm: float = minf(1.0, flight.in_storm() * 1.5)
	_sounds.set_loop("wind", 0.10 + storm * 0.6 + absf(flight.climb_speed) * 0.02, 0.85 + storm * 0.5)
	_sounds.set_loop("roll", storm * 0.28, 0.6)
	var flowing: float = absf(flight.flow_left) + absf(flight.flow_right) + flight.flow_workshop + flight.flow_scoop
	_sounds.set_loop("flow", minf(0.12, flowing * 0.012), 0.5)
	_step_story()
	_step_mood(dt, storm)
	_step_ending(dt)


func _goal() -> float:
	if flight.boiler == Flight.Boiler.ON_WRECK or flight.boiler == Flight.Boiler.HAULING:
		return T.WRECK_HEIGHT - T.WRECK_REACH + 3.0
	return T.NEXT_WRECK_HEIGHT - 4.0 if next_seen else T.SEE_NEXT_HEIGHT


func _weigh_cargo() -> void:
	var moment: float = -_level_moment
	var gone: float = 0.0
	for i: int in crates.size():
		var c: Crate = crates[i]
		# The ship is trimmed for its starting cargo. Once a crate goes, it's lighter and the trim is reset.
		var off: bool = c.lost or c.over_edge
		moment += c.mass * ((START[i][1] as Vector2).x if off else c.position.x)
		gone += c.mass if off else 0.0
	if not player.overboard:
		moment += player.position.x * T.PLAYER_WEIGHT
	flight.cargo_moment = moment
	flight.cargo_lost = gone


func _place_boiler(dt: float) -> void:
	var hook: Vector2 = Vector2(flight.boiler_x, Ship.HANG_Y)
	match flight.boiler:
		Flight.Boiler.ON_WRECK, Flight.Boiler.HAULING:
			var from: Vector2 = Scenery.boiler_spot(flight.height).rotated(-flight.lean)
			var k: float = smoothstep(0.0, 1.0, flight.boiler_share)
			_boiler_at = from.lerp(Vector2(Ship.BEAM_END, Ship.HANG_Y), k)
		Flight.Boiler.HANGING:
			_boiler_at = Vector2(flight.boiler_x, move_toward(_boiler_at.y, hook.y, dt * 190.0))
		Flight.Boiler.PLACED:
			var to: Vector2 = Ship.SPOTS[flight.spot]
			var was: float = _boiler_at.y
			_boiler_at = Vector2(move_toward(_boiler_at.x, to.x, dt * 60.0), move_toward(_boiler_at.y, to.y, dt * 190.0))
			if was < to.y and _boiler_at.y >= to.y:
				_sounds.play("boom", 0.9)
				_bump(0.4)
				_fx.dust(to, 14, 1.1)


func _check_overboard(c: Crate, down: Vector2) -> void:
	var outside: bool = not Ship.DECK_AREA.has_point(c.position)
	if outside and not c.over_edge:
		c.over_edge = true
		_sounds.play("whoosh", 0.5, 0.8)
	elif not outside and c.over_edge and c.supported:
		c.over_edge = false
	if c.position.dot(down) > T.LOST_DEPTH:
		c.lost = true
		c.visible = false
		c.collision_layer = 0
		c.collision_mask = 0
		c.set_deferred("freeze", true)
		lost.append(Crate.NAMES[c.kind])
		if choice == "":
			hud.say("The %s went overboard. That makes the ship a bit lighter." % Crate.NAMES[c.kind], 3.0)


## Short messages when something changes. They say what happened, not what to do next.
func _step_story() -> void:
	var storm: float = flight.in_storm()
	if flight.diving and storm > 0.03:
		_tell("storm", "The scoop's catching heat. The deeper you go, the more heat it takes to climb back.", 6.0)
	if flight.boiler == Flight.Boiler.ON_WRECK:
		if flight.diving and storm > 0.1 and flight.spare >= 0.0:
			_tell("enough", "That's enough heat to reach the wreck. Any extra can help fix the boiler.", 5.0)
		if wreck_in_reach():
			_tell("wreck", "You made it! You can reach the boiler with the winch.", 4.0)
		elif not flight.diving and dives > 0 and storm <= 0.0 and flight.climb_speed < -0.15 and flight.height < T.WRECK_HEIGHT:
			_tell("short", "There isn't enough heat to reach the wreck, so the ship's sinking.", 5.0)
	if flight.diving and _best_spare > 4.0 and flight.spare < _best_spare - 2.0:
		_tell("too_deep", "You're so deep that the climb back will use up more heat than you're gaining.", 5.0)
	if flight.workshop_busy() and flight.tank < 0.5 and storm <= 0.0 and flight.climb_speed < -0.1:
		_tell("empty", "The tank's empty and the ship's sinking. There's more heat in the storm.", 5.0)
	if flight.fixed and not _was_fixed:
		_was_fixed = true
		fixed_with_balloons_shut = not flight.open_left and not flight.open_right
		_sounds.play("boom", 0.8)
		_sounds.play("bell", 0.8)
		_bump(0.4)
		_fx.splinters(_boiler_at + Vector2(0, -35), 16, Color("ffe9a0"))
		hud.say("The boiler's alight! It keeps the balloons warm, so the ship can go higher.", 6.0)
	if flight.fixed and not next_seen and flight.height > T.SEE_NEXT_HEIGHT:
		next_seen = true
		hud.next_seen = true
		_sounds.play("bell", 0.7, 1.2)
		hud.say("Look! There's another wreck up there. Go now, or get more heat first?", 8.0)


func _step_mood(dt: float, storm: float) -> void:
	_creak_wait -= dt * (0.2 + storm * 0.6 + absf(flight.lean) * 2.0 + absf(flight.lean_v) * 6.0)
	if _creak_wait <= 0.0:
		_creak_wait = randf_range(0.8, 1.8)
		_sounds.play("creak" if randf() < 0.5 else "creak2", clampf(0.1 + storm * 0.25 + absf(flight.lean_v) * 1.2, 0.1, 0.6), randf_range(0.6, 1.1))
	_flash_wait -= dt * storm
	if _flash_wait <= 0.0:
		_flash_wait = randf_range(3.5, 7.0)
		_flash = 1.0
		_sounds.play("thunder", 0.35 + 0.5 * storm, randf_range(0.8, 1.1))
	_flash = maxf(0.0, _flash - dt * 1.1)
	_hen_wait -= dt * (3.0 if storm > 0.2 or absf(flight.lean) > 0.2 else 1.0)
	if _hen_wait <= 0.0:
		_hen_wait = randf_range(4.0, 9.0)
		_sounds.play("cluck", 0.16, 1.0)
	if flight.fixed:
		_steam_wait -= dt
		if _steam_wait <= 0.0:
			_steam_wait = 0.22
			_fx.steam(_boiler_at + Vector2(14, -Ship.BOILER_SIZE.y - 14.0))


func _on_thump(c: Crate, strength: float) -> void:
	_sounds.play("thump", strength * 0.8, 1.5 - sqrt(c.mass) * 0.36)
	if strength > 0.2:
		_fx.dust(c.position + Vector2(0, c.size.y * 0.5), int(strength * 9.0), 0.5 + strength * 0.6)
		_bump(strength * 0.16 * sqrt(c.mass))
	if strength > 0.4:
		_fx.splinters(c.position, int(strength * 6.0), Crate.WOOD[c.kind].lightened(0.2))
	if c.kind == Crate.Kind.BOTTLES:
		_sounds.play("clink", minf(0.6, strength + 0.1))


func _on_broke_loose(c: Crate) -> void:
	if not c.held:
		_sounds.play("knock", 0.5, 1.3 - c.mass * 0.1)
		_fx.dust(c.position + Vector2(0, c.size.y * 0.5), 6, 0.7)


# --- What you see ---

func _process(dt: float) -> void:
	_t += dt
	_shake = maxf(0.0, _shake - dt * 2.2)
	var part: float = Engine.get_physics_interpolation_fraction()
	var lean_now: float = lerpf(_lean_was, flight.lean, part)
	var shown: float = 0.0 if steady else lean_now
	var storm: float = minf(1.0, flight.in_storm() * 1.5)
	ship.lean = lean_now
	ship.boiler_at = _boiler_was.lerp(_boiler_at, part)
	var hung: bool = flight.boiler == Flight.Boiler.HAULING or flight.boiler == Flight.Boiler.HANGING
	ship.boiler_turn = lerp_angle(ship.boiler_turn, ship.swing() * 0.8 if hung else 0.0, 1.0 - exp(-9.0 * dt))
	ship.choosing_spot = spot_under_boiler() if flight.boiler == Flight.Boiler.HANGING else -1
	ship.spare = flight.spare
	ship.home_glow = move_toward(ship.home_glow, 1.0 if flight.fixed else 0.0, dt / 2.5)
	ship.tank_mark = ""
	if flight.boiler == Flight.Boiler.ON_WRECK:
		ship.tank_mark = "wreck"
	elif not flight.fixed and flight.boiler != Flight.Boiler.HAULING:
		ship.tank_mark = "fix" if flight.spot >= 0 else ""
	elif next_seen:
		ship.tank_mark = "next"
	_scenery.rotation = -lean_now
	_scenery.next_seen = move_toward(_scenery.next_seen, 1.0 if next_seen else 0.0, dt)
	var at: Vector2 = player.shown_position().rotated(shown)
	var want: Vector2 = Vector2(50.0 + at.x * T.LOOK_AHEAD, -110.0)
	if player.overboard or player.hauling:
		want.x += signf(at.x) * maxf(0.0, absf(at.x) - 480.0) * 0.8
		want.y += clampf(at.y, 0.0, 600.0) * 0.5
	_look = _look.lerp(want, 1.0 - exp(-4.0 * dt))
	var view: Vector2 = _look
	if not steady:
		view.y += sin(_t * 0.9) * 5.0 - clampf(flight.climb_speed, -6.0, 6.0) * 5.0
		var s: float = (_shake * _shake * 11.0 + storm * 1.6) * T.SHAKE
		view += Vector2(sin(_t * 71.0), sin(_t * 83.0 + 1.0)) * s
	_camera.position = view.rotated(-shown)
	_camera.rotation = -shown
	_camera.force_update_scroll()
	_drift += dt * (62.0 + storm * 130.0)
	var flash: float = _flash * _flash * (0.25 if steady else 0.6)
	_dark.color = Color.WHITE.lerp(Color(0.46, 0.46, 0.66), storm).lerp(Color.WHITE, flash * 0.4)
	_weather.storm = storm
	_weather.rise = flight.climb_speed
	var middle: Vector2 = get_viewport_rect().size * 0.5
	for rect: ColorRect in [_sky, _front]:
		var holder: Node2D = rect.get_parent()
		holder.position = middle
		holder.rotation = shown - lean_now
		var mat: ShaderMaterial = rect.material
		mat.set_shader_parameter("drift", Vector2(_drift, 0) + _look)
		mat.set_shader_parameter("lift", (flight.height - T.START_HEIGHT) * 8.0)
		mat.set_shader_parameter("storm", storm)
		mat.set_shader_parameter("high_up", clampf((flight.height - 58.0) / 45.0, 0.0, 1.0))
		mat.set_shader_parameter("flash", flash)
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


func _valve_prompt(place: Vector2, open: bool, what: String) -> void:
	var text: String = ("Shut off " if open else "Open the pipe to ") + what
	_prompt(_screen(place + Vector2(0, -105)), "use", text)


func _update_prompts() -> void:
	hud.prompts.clear()
	if player.hauling or choice != "":
		return
	if player.busy:
		var above: Vector2 = _screen(ship.boiler_at) + Vector2(0, 46)
		var here: int = spot_under_boiler()
		if absf(_boiler_at.y - Ship.HANG_Y) <= 3.0:
			if here >= 0:
				_prompt(above, "use", SPOT_WORDS[here])
			else:
				_prompt(above, "move", "Move the boiler")
				_prompt(_screen(Ship.WINCH + Vector2(0, -80)), "other", "Let go of the winch")
		return
	if near(Ship.WINCH):
		var at: Vector2 = _screen(Ship.WINCH + Vector2(0, -85))
		match flight.boiler:
			Flight.Boiler.ON_WRECK, Flight.Boiler.HAULING:
				if wreck_in_reach():
					_prompt(at, "use", "Hold to winch the boiler over", flight.boiler_share)
			Flight.Boiler.HANGING:
				_prompt(at, "use", "Move the boiler")
			Flight.Boiler.PLACED:
				if not flight.fixed:
					_prompt(at, "use", "Lift the boiler again")
	elif near(Ship.HELM):
		var at: Vector2 = _screen(Ship.HELM + Vector2(0, -95))
		if next_seen:
			_prompt(at + Vector2(0, -46), "use", "Go to the new wreck now")
			_prompt(at, "other", "Dive for more heat first")
		else:
			_prompt(at, "use", "Rise" if flight.diving else "Dive")
	elif near(Ship.VALVE_LEFT):
		_valve_prompt(Ship.VALVE_LEFT, flight.open_left, "the left balloon")
	elif near(Ship.VALVE_RIGHT):
		_valve_prompt(Ship.VALVE_RIGHT, flight.open_right, "the right balloon")
	elif near(Ship.VALVE_WORKSHOP):
		_valve_prompt(Ship.VALVE_WORKSHOP, flight.open_workshop, "the workshop")
	elif absf(player.position.x - Ship.LADDER_X) < 24.0 and not player.climbing and player.feet().y > -8.0:
		_prompt(_screen(Vector2(Ship.LADDER_X, -96)), "climb", "Climb")
	# The ship's controls come first. Cargo prompts only show when you aren't at one.
	var c: Crate = player.target
	if c != null and not c.lost and (hud.prompts.is_empty() or player.tying == c):
		var under: Vector2 = _screen(c.position) + Vector2(0, -c.size.y * 0.5 - 84.0)
		if c.tied:
			_prompt(under, "tie", "Untie", player.tie_progress if player.tying == c else -1.0)
		elif player.tying == c:
			_prompt(under, "tie", "Tying", player.tie_progress)
		elif player.held == null and not player.climbing:
			if player.can_tie(c):
				_prompt(under + Vector2(0, 44), "tie", "Tie down")
			_prompt(under, "grab", "Grab")
