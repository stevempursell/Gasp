extends Node2D
## Puts the pieces together and runs one trip.
##
## flight.gd works out how the ship flies. Here, the floors stay put and "down" swings around as the
## ship leans. The camera then shows the ship tipping, or keeps the ship still and tips the sky in
## the steady view. Because the floors never move under anyone's feet, walking doesn't jitter.

const T := preload("res://tuning.gd")
const Flight := preload("res://flight.gd")
const Storm := preload("res://storm.gd")
const Ship := preload("res://ship.gd")
const StormView := preload("res://storm_view.gd")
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
	[Crate.Kind.BOOKS, Vector2(-244, 0)],
	[Crate.Kind.FISH, Vector2(134, 0)],
	[Crate.Kind.BOTTLES, Vector2(232, 0)],
	[Crate.Kind.APPLES, Vector2(346, 0)],
]
const SPOT_WORDS: Array[String] = [
	"Put it here: needs the least pipe, but tips you left",
	"Put it here: keeps you level, but needs the most pipe",
	"Put it here: the scoop gathers more, but it tips you towards the gap",
]
## What broke, what that's doing to the ship, and where to go to fix it. In the same order as Flight.Part.
const BROKE: Array[Array] = [
	["The left balloon's pipe burst", "It's leaking, and that balloon can't get heat.", "Inside the cabin"],
	["The right balloon's pipe burst", "It's leaking, and that balloon can't get heat.", "Beside the right crank"],
	["The scoop's pipe burst", "It's leaking, and the scoop can't fill the tank.", "On deck, near the gap"],
	["The workshop's pipe burst", "It's leaking, and the workshop can't get heat.", "Beside the workbench"],
	["The boiler's pipe burst", "It's leaking, and the boiler can't warm the ship.", "Along the boiler's pipe"],
	["The left burner broke", "You can't change the heat in that balloon.", "On the cabin roof"],
	["The right burner broke", "You can't change the heat in that balloon.", "At the right crank"],
	["The propeller broke", "The ship's coasting to a stop.", "The engine in the cabin"],
	["The scoop got bent", "It can't gather any heat.", "At the scoop's handle"],
]

var flight: Flight
var steady: bool = false
var crates: Array[Crate] = []
var player: Player
var ship: Ship
var hud: Hud
var at_wheel: bool = false

## How the trip went, for the last screen.
var gathered: bool = false
var breaks: int = 0
var patches: int = 0
var proper_repairs: int = 0
var lost: Array[String] = []
## "", "go" or "dive".
var choice: String = ""
var next_seen: bool = false
## While choosing: how long you've been flying each way, from 0 to 1.
var going: float = 0.0
var diving: float = 0.0

var _sounds: Sounds
var _fx: Fx
var _view: StormView
var _weather: Weather
var _dark: CanvasModulate
var _camera: Camera2D
var _sky: ColorRect
var _front: ColorRect
var _drift: float = 0.0
var _look: Vector2 = Vector2(50, -110)
var _zoom: float = T.ZOOM_HOME
## Counts down while the camera pulls back to show the new wreck.
var _reveal: float = 0.0
## How much near cloud to show below the ship.
var _cover: float = 1.0
var _shake: float = 0.0
var _t: float = 0.0
var _lean_was: float = 0.0
var _boiler_at: Vector2 = Vector2.ZERO
var _boiler_was: Vector2 = Vector2.ZERO
var _level_moment: float = 0.0
var _told: Dictionary[String, bool] = {}
var _was_connected: bool = false
var _choice_time: float = 0.0
var _creak_wait: float = 1.0
var _hen_wait: float = 2.0
var _flash: float = 0.0
var _flash_wait: float = 3.0
var _click_wait: float = 0.0
var _steam_wait: float = 0.0
var _ping_wait: float = 1.0
var _fix_time: float = 0.0
var _fix_what: String = ""
var _take_time: float = 0.0
var _take_latch: bool = false
var _steered: bool = false
var _rack_was: int = 0
var _warned: Dictionary[Storm.Patch, bool] = {}
var _was_rough: bool = false


func _ready() -> void:
	_add_controls()
	_sky = _cloud_layer(-10, 0.0)
	_front = _cloud_layer(4, 1.0)
	_weather = Weather.new()
	_front.get_parent().add_child(_weather)
	_dark = CanvasModulate.new()
	add_child(_dark)
	_view = StormView.new()
	_view.z_index = -5
	_view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_view)
	ship = Ship.new()
	ship.flight = Flight.new()
	add_child(ship)
	_fx = Fx.new()
	add_child(_fx)
	_camera = Camera2D.new()
	_camera.ignore_rotation = false
	_camera.zoom = Vector2(T.ZOOM_HOME, T.ZOOM_HOME)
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
	_bind("fix", [KEY_F], [JOY_BUTTON_LEFT_SHOULDER])
	_bind("take", [KEY_G], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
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
	ship.show_routes = -1
	ship.set_boiler_solid(-1)
	_view.flight = flight
	_view.next_seen = 0.0
	hud.flight = flight
	at_wheel = false
	gathered = false
	breaks = 0
	patches = 0
	proper_repairs = 0
	lost = []
	choice = ""
	next_seen = false
	going = 0.0
	diving = 0.0
	_steered = false
	_told = {}
	_warned = {}
	_was_connected = false
	_was_rough = false
	_rack_was = 0
	_choice_time = 0.0
	_lean_was = 0.0
	_shake = 0.0
	_reveal = 0.0
	_flash = 0.0
	_fix_time = 0.0
	_fix_what = ""
	_take_time = 0.0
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
	player.setup(Vector2(-60, 0))
	player.crates = crates
	_connect_player()
	add_child(player)
	_place_boiler(0.0)
	_boiler_was = _boiler_at
	hud.new_run()
	hud.say("Wreck detected! There isn't enough heat to reach it, but there's plenty down in the storm.", 8.0)


func set_steady(on: bool) -> void:
	steady = on
	hud.refresh_menu(steady, hud.sound_on)


## Says something once per trip.
func _tell(key: String, text: String, seconds: float = 5.0) -> void:
	if not _told.has(key) and choice == "" and not hud.has_alert():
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
	# You can still reach it when you're standing on a crate, or over any cargo that's slid in front of it.
	var reach: float = 54.0
	for c: Crate in crates:
		var lift: float = place.y - c.position.y
		if not c.lost and absf(c.position.x - place.x) < 90.0 and lift > 0.0 and lift < 110.0:
			reach = minf(110.0, reach + c.size.x)
	var above: float = place.y - player.feet().y
	return (absf(player.position.x - place.x) < reach and above > -14.0 and above < 110.0
		and not player.climbing and not player.hauling)


## The closest thing you can use, or "" if there isn't one.
func here() -> String:
	var places: Dictionary[String, Vector2] = {
		"winch": Ship.WINCH, "wheel": Ship.HELM, "crank_left": Ship.CRANK_LEFT, "crank_right": Ship.CRANK_RIGHT,
		"bench": Ship.WORKBENCH, "valve": Ship.VALVE_WORKSHOP, "scoop": Ship.SCOOP_HANDLE}
	if flight.boiler == Flight.Boiler.PLACED:
		places["tank"] = Ship.TANK_AT
	var best: String = ""
	var best_gap: float = INF
	for key: String in places:
		var gap: float = absf(places[key].x - player.position.x)
		if near(places[key]) and gap < best_gap:
			best = key
			best_gap = gap
	return best


## The boiler has to be in the winch's reach. To start, the ship has to be slow too.
func wreck_in_reach() -> bool:
	var at: Vector2 = StormView.boiler_spot(flight)
	if flight.boiler == Flight.Boiler.HAULING:
		return Flight.ROPE_REACH.has_point(at)
	return Flight.WINCH_REACH.has_point(at) and Vector2(flight.speed, flight.climb_speed).length() < T.HAUL_SPEED


func _use_things(dt: float) -> void:
	if choice != "":
		return
	var used: bool = Input.is_action_just_pressed("use")
	var other: bool = Input.is_action_just_pressed("other")
	if at_wheel:
		if used or other or player.overboard or player.hauling or not near(Ship.HELM):
			_leave_wheel()
			return
		var sideways: float = Input.get_axis("move_left", "move_right")
		var up: float = Input.get_axis("climb_down", "climb_up")
		if up > 0.15 and flight.tank < 0.05:
			_tell("no_heat", "The tank's empty, so there's no heat to send to the balloons.", 4.0)
		flight.steer(dt, sideways, up)
		_step_choice(dt, sideways, up)
		return
	if player.busy:
		# Stop here, or the press that puts the boiler down would lift it up again.
		_run_crane(dt, used, other)
		return
	var hold: bool = Input.is_action_pressed("use")
	var hold_other: bool = Input.is_action_pressed("other")
	match here():
		"winch":
			_use_winch(dt, used)
		"wheel":
			if used:
				at_wheel = true
				player.busy = true
				_steered = false
				_sounds.play("clunk", 0.6, 1.2)
		"crank_left":
			_use_crank(dt, 0, hold, hold_other)
		"crank_right":
			_use_crank(dt, 1, hold, hold_other)
		"valve":
			if used:
				flight.open_workshop = not flight.open_workshop
				_sounds.play("clunk", 0.5, 1.4)
				_sounds.play("creak2", 0.3, 1.6)
		"bench":
			if used:
				_make(Flight.Make.PIPE)
			elif other:
				_make(Flight.Make.PART)
		"scoop":
			if flight.scoop_out <= 0.0:
				if used:
					flight.lower_scoop()
					_sounds.play("unrope", 0.7, 0.6)
			elif other and flight.scoop_out < 1.0 and not flight.scoop_dropping:
				flight.lower_scoop()
				_sounds.play("unrope", 0.7, 0.6)
			elif hold and not (flight.scoop_dropping and not used):
				flight.reel_scoop(dt)
				_click()
		"tank":
			if flight.route != Flight.Route.NONE:
				# Once it's connected, take it apart piece by piece instead, so you can't do it by mistake.
				if other and not flight.connected():
					_pick_route(Flight.Route.INSIDE if flight.route == Flight.Route.OUTSIDE else Flight.Route.OUTSIDE)
			elif used:
				_pick_route(Flight.Route.OUTSIDE)
			elif other:
				_pick_route(Flight.Route.INSIDE)


func _leave_wheel() -> void:
	at_wheel = false
	player.busy = false
	going = 0.0
	diving = 0.0
	_sounds.play("clunk", 0.4, 0.9)
	if absf(flight.set_speed) > 0.1:
		_tell("keeps_going", "The ship keeps its speed while you're away from the wheel.", 4.0)


func _use_crank(dt: float, side: int, up: bool, down: bool) -> void:
	if up == down:
		return
	flight.crank(side, (1.0 if up else -1.0) * T.CRANK_SPEED * dt)
	_click()
	if up and flight.tank < 0.05:
		_tell("crank_empty", "The tank's empty, so turning this up won't help yet. You could turn the other side down.", 5.0)


# --- Making pipe and parts, and using them ---

func _make(what: Flight.Make) -> void:
	if not flight.add_to_queue(what):
		hud.say("The workshop's got plenty to make already.", 2.5)
		return
	_sounds.play("clunk", 0.6, 1.5)
	if flight.works(Flight.Part.PIPE_WORKSHOP) == 0.0:
		hud.say("The workshop's pipe has burst, so it can't start until you patch it.", 4.0)
	elif not flight.open_workshop:
		hud.say("The workshop's valve is shut. Open it to start.", 3.5)
	elif flight.tank < 0.5:
		hud.say("The tank's empty. The workshop will start when there's heat.", 3.5)


## Picks up anything that's ready when you're at the workbench.
func _collect() -> void:
	if here() != "bench" or choice != "":
		return
	var took: bool = false
	while flight.rack_pipes > 0 and player.pipes < T.MOST_CARRIED:
		flight.rack_pipes -= 1
		player.pipes += 1
		took = true
	while flight.rack_parts > 0 and player.spares < 1:
		flight.rack_parts -= 1
		player.spares += 1
		took = true
	if took:
		_sounds.play("clink", 0.4, 0.6)


func _pick_route(which: Flight.Route) -> void:
	var back: int = flight.choose_route(which)
	flight.rack_pipes += back
	_sounds.play("clunk", 0.6, 1.2)
	var need: int = flight.pieces_for(which)
	if back > 0:
		hud.say("That route needs %d pieces. The pipe you'd laid is back in the workshop." % need, 5.0)
	else:
		hud.say("That route needs %d pieces of pipe. Make them in the workshop, then start at the tank." % need, 5.5)


## What holding the fix button would do here: {"key", "text", "seconds", "do"}, or {} for nothing.
func fix_here() -> Dictionary:
	var best: Dictionary = {}
	var best_gap: float = INF
	for p: int in Flight.Part.size():
		var state: int = flight.parts[p]
		if state == Flight.State.FINE or not near(ship.part_stand(p)):
			continue
		var pipe: bool = flight.is_pipe(p)
		var have: bool = player.pipes > 0 if pipe else player.spares > 0
		if state == Flight.State.PATCHED and not have:
			continue
		var gap: float = absf(ship.part_stand(p).x - player.position.x) + (0.0 if state == Flight.State.BROKEN else 100.0)
		if gap >= best_gap:
			continue
		best_gap = gap
		if have:
			best = {"key": "fit%d" % p, "seconds": T.FIT_TIME, "do": _fit.bind(p),
				"text": "Hold to lay a new piece of pipe" if pipe else "Hold to fit the new part"}
		else:
			best = {"key": "patch%d" % p, "seconds": T.PATCH_TIME, "do": _patch.bind(p), "text": "Hold to patch it (free)"}
	# Anything broken comes first. Laying the boiler's pipe comes before replacing a patch.
	if best_gap >= 100.0 and _can_lay():
		best = {"key": "lay", "seconds": 0.4, "do": _lay, "text": "Hold to lay pipe (%d to go)" % _pieces_left()}
	return best


func _pieces_left() -> int:
	return flight.pieces_for(flight.route) - flight.laid


func _can_lay() -> bool:
	return (flight.boiler == Flight.Boiler.PLACED and flight.route != Flight.Route.NONE and _pieces_left() > 0
		and player.pipes > 0 and near(Ship.piece_stand(flight.spot, flight.route, flight.laid)))


func can_take() -> bool:
	return (flight.boiler == Flight.Boiler.PLACED and flight.route != Flight.Route.NONE and flight.laid > 0
		and near(Ship.piece_stand(flight.spot, flight.route, flight.laid - 1)))


func _step_fixing(dt: float) -> void:
	var job: Dictionary = {}
	if choice == "" and not player.busy and not player.climbing:
		job = fix_here()
	if job.is_empty() or not Input.is_action_pressed("fix"):
		_fix_time = 0.0
		_fix_what = ""
	else:
		if _fix_what != job["key"]:
			_fix_what = job["key"]
			_fix_time = 0.0
		_fix_time += dt
		_click()
		if _fix_time >= job["seconds"]:
			_fix_time = 0.0
			(job["do"] as Callable).call()
	player.fixing = _fix_time > 0.0
	if not Input.is_action_pressed("take"):
		_take_latch = false
	if choice == "" and not player.busy and can_take() and Input.is_action_pressed("take") and not _take_latch:
		_take_time += dt
		if _take_time >= 0.5:
			_take_time = 0.0
			_take_latch = true
			_take_back()
	else:
		_take_time = 0.0


func _patch(part: int) -> void:
	flight.patch(part)
	patches += 1
	_sounds.play("rope", 0.7, 0.9)
	_sounds.play("clunk", 0.7, 1.2)
	_fx.dust(ship.part_point(part), 8, 0.8)
	_tell("patched", "Patched. It won't work as well until you replace it. You can make a new one in the workshop.", 6.0)


func _fit(part: int) -> void:
	if flight.is_pipe(part):
		player.pipes -= 1
	else:
		player.spares -= 1
	flight.fit_new(part)
	proper_repairs += 1
	_sounds.play("clang", 0.5, 1.3)
	_fx.splinters(ship.part_point(part), 8, Color("ffe9a0"))
	hud.say("That's as good as new.", 2.5)


func _lay() -> void:
	var pts: PackedVector2Array = Ship.route_piece(flight.spot, flight.route, flight.laid)
	flight.laid += 1
	player.pipes -= 1
	_sounds.play("clang", 0.35, 0.9 + 0.07 * float(flight.laid))
	_sounds.play("clunk", 0.6, 1.1)
	_fx.dust(Ship.middle_of(pts), 5, 0.7, Color("ffd98a"))
	_bump(0.08)
	if player.pipes == 0 and _pieces_left() > 0:
		_tell("more", "You need more pipe from the workshop.", 3.0)


func _take_back() -> void:
	flight.laid -= 1
	if player.pipes < T.MOST_CARRIED:
		player.pipes += 1
	else:
		flight.rack_pipes += 1
		hud.say("Your hands are full, so that piece is back in the workshop.", 3.0)
	_sounds.play("clunk", 0.5, 0.8)


# --- The winch and the boiler ---

func _use_winch(dt: float, used: bool) -> void:
	match flight.boiler:
		Flight.Boiler.ON_WRECK, Flight.Boiler.HAULING:
			if not wreck_in_reach():
				if flight.boiler == Flight.Boiler.HAULING:
					_drop_back()
				elif used:
					hud.say(_why_no_winch(), 4.0)
			elif Input.is_action_pressed("use"):
				flight.boiler = Flight.Boiler.HAULING
				# The winch has to work harder when the ship's tipped.
				var ease_off: float = clampf(1.0 - absf(rad_to_deg(flight.lean)) / 34.0, 0.35, 1.0)
				flight.boiler_share = minf(1.0, flight.boiler_share + dt / T.HAUL_IN_TIME * ease_off)
				flight.boiler_x = Ship.BEAM_END
				_click()
				_tell("heavy", "It's heavy! The ship's starting to tip and sink.", 3.0)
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
			if used and flight.laid == 0 and not next_seen:
				flight.rack_pipes += flight.choose_route(Flight.Route.NONE)
				flight.boiler = Flight.Boiler.HANGING
				flight.spot = Flight.Spot.NONE
				ship.set_boiler_solid(-1)
				player.busy = true
				_sounds.play("clunk", 0.7)


func _why_no_winch() -> String:
	var at: Vector2 = StormView.boiler_spot(flight)
	if at.length() > 3000.0:
		return "There's nothing to winch here. Follow the beacon to find the wreck."
	if Flight.WINCH_REACH.has_point(at):
		return "You're going too fast to use the winch."
	if at.x < Flight.WINCH_REACH.position.x:
		return "The wreck needs to be off the right side of the ship."
	return "The wreck's too far away. Get it between the corner marks."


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
	var spot_here: int = spot_under_boiler()
	if used and spot_here >= 0:
		flight.boiler = Flight.Boiler.PLACED
		flight.spot = spot_here as Flight.Spot
		flight.boiler_x = Ship.SPOTS[spot_here].x
		ship.set_boiler_solid(spot_here)
		player.busy = false
		_sounds.play("clunk", 0.8, 0.8)
		_tell("placed", "Now it needs pipe. Go to the tank and choose a route.", 6.0)
	elif other:
		player.busy = false


# --- Choosing what's next: you do it by flying there ---

func _step_choice(dt: float, sideways: float, up: float) -> void:
	if not next_seen or choice != "":
		return
	if absf(sideways) > 0.15 or absf(up) > 0.15:
		_steered = true
	if not _steered:
		return
	var way: float = signf(T.NEXT_WRECK.x - flight.x)
	if flight.climb_speed < -1.0:
		diving = minf(1.0, diving + dt / T.CHOOSE_TIME)
		going = maxf(0.0, going - dt / T.CHOOSE_TIME)
	elif flight.speed * way > 1.0 and flight.set_speed * way > 0.0:
		going = minf(1.0, going + dt / T.CHOOSE_TIME)
		diving = maxf(0.0, diving - dt / T.CHOOSE_TIME)
	else:
		going = maxf(0.0, going - dt * 0.2)
		diving = maxf(0.0, diving - dt * 0.2)
	if going >= 1.0:
		_choose("go")
	elif diving >= 1.0:
		_choose("dive")


func _choose(what: String) -> void:
	choice = what
	_choice_time = 0.0
	player.busy = true
	_sounds.play("clunk", 0.9)
	_sounds.play("bell", 0.6)
	hud.say("You're heading for the new wreck." if what == "go" else "You're diving for more heat first.", 4.0)


func _step_ending(dt: float) -> void:
	if choice == "" or hud.is_ended():
		return
	_choice_time += dt
	if _choice_time < 4.0:
		return
	var lines: Array[String] = []
	var title: String = "You headed for the new wreck" if choice == "go" else "You dived for more heat first"
	var enough: bool = flight.reach(T.NEXT_WRECK.x) > T.NEXT_WRECK.y
	if choice == "go":
		lines.append("You've got enough heat to get there." if enough else "You don't have enough heat yet. You'll have to find more on the way.")
	else:
		lines.append("You already had enough to get there. Now you'll have some to spare." if enough else "You needed more heat to get there. Now you'll have a better chance.")
	lines.append("It has a bigger tank, so you could carry much more heat.")
	match flight.spot:
		Flight.Spot.ROOF:
			lines.append("Your boiler's on the workshop roof. It needed the least pipe, but it tips you left.")
		Flight.Spot.MIDDLE:
			lines.append("Your boiler's in the middle. It needed the most pipe, but it keeps you level.")
		Flight.Spot.SCOOP:
			lines.append("Your boiler's by the scoop. You'll gather more heat, but it tips you towards the gap.")
	if flight.route == Flight.Route.OUTSIDE:
		lines.append("Its pipe runs outside. It's short, but storms can break it.")
	else:
		lines.append("Its pipe runs inside. It took more pieces, but storms can't break it.")
	if breaks == 0:
		lines.append("The storm didn't break anything.")
	elif proper_repairs > 0:
		lines.append("The storm did some damage, and you made new pieces to fix it.")
	elif patches > 0:
		lines.append("The storm did some damage, and you're flying with patches.")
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
	_step_fixing(dt)
	_collect()
	if flight.boiler == Flight.Boiler.HAULING and not wreck_in_reach():
		_drop_back()
	_weigh_cargo()
	flight.step(dt)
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
		var fast: float = c.linear_velocity.length()
		if c.supported:
			moving += clampf((fast - 15.0) / 300.0, 0.0, 1.0) * sqrt(c.mass)
		_check_overboard(c, down)
	_sounds.set_loop("scrape", minf(0.5, moving * 0.3), 0.75 + minf(0.5, moving * 0.25))
	_sounds.set_loop("rattle", maxf(rattle * 0.22, flight.rough * 0.3))
	var storm: float = minf(1.0, flight.in_storm() * 1.8)
	var rushing: float = Vector2(flight.speed, flight.climb_speed).length()
	_sounds.set_loop("wind", 0.08 + storm * 0.4 + rushing * 0.02 + flight.rough * 0.3, 0.8 + storm * 0.3 + rushing * 0.03)
	_sounds.set_loop("roll", storm * 0.16 + flight.rough * 0.4, 0.6)
	var flowing: float = absf(flight.flow_left) + absf(flight.flow_right) + flight.flow_workshop + flight.flow_scoop * 2.0
	for leak: float in flight.leaks:
		flowing += leak * 3.0
	_sounds.set_loop("flow", minf(0.2, (flowing + flight.flow_vent * 2.0) * 0.016), 0.5)
	_step_story(dt)
	_step_mood(dt, storm)
	_step_ending(dt)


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
	# The ship is trimmed for its first tank, so only the difference tips it.
	var first: Dictionary = T.TANKS[T.START_TANK_KIND]
	flight.tank_moment = (flight.tank_weight() - first["weight"] - first["gas_weight"] * T.START_TANK) * Ship.TANK_AT.x


func _place_boiler(dt: float) -> void:
	var hook: Vector2 = Vector2(flight.boiler_x, Ship.HANG_Y)
	match flight.boiler:
		Flight.Boiler.ON_WRECK, Flight.Boiler.HAULING:
			var from: Vector2 = StormView.boiler_spot(flight).rotated(-flight.lean)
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
func _step_story(dt: float) -> void:
	for p: int in flight.just_broke:
		breaks += 1
		var point: Vector2 = ship.part_point(p)
		hud.alert("%s! %s" % [BROKE[p][0], BROKE[p][1]], 5.0)
		_sounds.play("boom", 0.9, 1.2)
		_sounds.play("clang", 0.8, 0.8)
		_bump(0.8)
		_fx.splinters(point, 14, Color("ffe9a0"))
		_fx.poof(point)
	flight.just_broke.clear()
	if flight.scoop_knocked:
		flight.scoop_knocked = false
		_sounds.play("clang", 0.7, 1.5)
		hud.alert("The scoop got knocked shut! Reel it all the way in, then lower it again.", 4.5)
	var hit: bool = flight.rough > 0.02
	if hit and not _was_rough:
		_sounds.play("boom", 0.5 + 0.4 * flight.rough, 0.7)
		_bump(0.5)
		_tell("rough", "You've hit a rough patch! If you stay in it too long, something will break.", 5.0)
	_was_rough = hit
	if hit:
		_bump(flight.rough * dt * 4.0)
	if flight.flow_scoop > 0.1:
		_tell("gathering", "The scoop's in a hot current. Fly along with it to fill the tank.", 4.5)
		gathered = true
	elif flight.scoop_out >= 1.0 and not flight.scoop_shut and not gathered and flight.height > T.STORM_TOP:
		_tell("too_high", "There's no hot air up here. The glowing currents are down in the storm.", 5.0)
	if flight.flow_vent > 0.05 and flight.tank > flight.tank_holds() - 0.5:
		_tell("vent", "The tank's full, so the extra heat is going out of the vent.", 4.5)
	if flight.flow_scoop < 0.01 and flight.boiler == Flight.Boiler.ON_WRECK and gathered and flight.reach(T.WRECK.x) > T.WRECK.y + 2.0:
		_tell("enough", "There's enough heat to reach the wreck now. You can use any extra to make pipe and parts.", 5.5)
	if flight.boiler == Flight.Boiler.ON_WRECK and StormView.boiler_spot(flight).length() < 1900.0:
		_tell("wreck", "There's the wreck! Slow down with it between the corner marks, then use the winch.", 6.0)
	if flight.tank < 0.05 and absf(flight.set_speed) > 0.1 and flight.works(Flight.Part.PROPELLER) > 0.0:
		_tell("no_power", "The tank's empty, so the propeller's stopped. The ship's coasting.", 4.5)
	if (at_wheel and flight.height > T.STORM_TOP + 4.0 and absf(flight.set_speed) > 0.5
			and flight.parts.has(Flight.State.PATCHED) and absf(beacon_place().x - flight.x) > 110.0):
		_tell("time", "The ship will keep going without you. You've got time to make new parts on the way.", 5.5)
	if flight.tank < 0.05 and flight.in_storm() > 0.05 and flight.flow_scoop < 0.01:
		_tell("floor", "The tank's empty. The glowing clouds at the very bottom always have heat for the scoop.", 6.0)
	if absf(rad_to_deg(flight.lean)) > 8.0 and flight.rough <= 0.0 and flight.route != Flight.Route.NONE:
		_tell("level", "The boiler's tipping the ship. Turning up the burner on the low side will level it.", 6.0)
	var rack: int = flight.rack_pipes + flight.rack_parts
	if rack > _rack_was:
		_sounds.play("bell", 0.3, 1.7)
	_rack_was = rack
	var on: bool = flight.connected()
	if on and not _was_connected:
		_sounds.play("boom", 0.8)
		_sounds.play("bell", 0.8)
		_bump(0.4)
		_fx.splinters(_boiler_at + Vector2(0, -35), 16, Color("ffe9a0"))
		if not next_seen:
			hud.say("The boiler's alight! Home's warmer, and the ship's lighter and quicker.", 5.0)
	_was_connected = on
	if on and not next_seen and flight.warmth > 0.5 and flight.warmth >= flight.works(Flight.Part.PIPE_BOILER) - 0.05:
		next_seen = true
		_reveal = 9.0
		_sounds.play("bell", 0.7, 1.2)
		hud.say("A new wreck, with a bigger tank! Take the wheel and head there, or dive for more heat.", 8.0)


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
	if flight.warmth > 0.3:
		_steam_wait -= dt
		if _steam_wait <= 0.0:
			_steam_wait = 0.22
			_fx.steam(_boiler_at + Vector2(14, -Ship.BOILER_SIZE.y - 14.0))
	if choice == "" and (flight.boiler == Flight.Boiler.ON_WRECK or next_seen):
		_ping_wait -= dt
		if _ping_wait <= 0.0:
			var strong: float = beacon_strength()
			_ping_wait = lerpf(4.5, 1.2, strong)
			_sounds.play("bell", 0.05 + 0.12 * strong, 2.0)


func beacon_place() -> Vector2:
	return T.NEXT_WRECK if next_seen else T.WRECK


func beacon_strength() -> float:
	var away: float = (beacon_place() - Vector2(flight.x, flight.height)).length()
	return clampf(1.0 - away / (T.BEACON_FAR * (1.6 if next_seen else 1.0)), 0.0, 1.0)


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
	var storm: float = minf(1.0, flight.in_storm() * 1.8)
	ship.lean = lean_now
	ship.at_wheel = at_wheel
	ship.boiler_at = _boiler_was.lerp(_boiler_at, part)
	var hung: bool = flight.boiler == Flight.Boiler.HAULING or flight.boiler == Flight.Boiler.HANGING
	ship.boiler_turn = lerp_angle(ship.boiler_turn, ship.swing() * 0.8 if hung else 0.0, 1.0 - exp(-9.0 * dt))
	ship.choosing_spot = spot_under_boiler() if flight.boiler == Flight.Boiler.HANGING else -1
	ship.home_glow = move_toward(ship.home_glow, flight.warmth, dt / 2.5)
	ship.show_routes = int(flight.route) if flight.route != Flight.Route.NONE else 2
	_view.rotation = -lean_now
	_view.next_seen = move_toward(_view.next_seen, 1.0 if next_seen else 0.0, dt)
	var wreck_near: bool = flight.boiler == Flight.Boiler.ON_WRECK and StormView.boiler_spot(flight).length() < 1900.0
	_view.show_winch_reach = move_toward(_view.show_winch_reach, 1.0 if wreck_near else 0.0, dt * 2.0)
	_view.wreck_ready = flight.boiler == Flight.Boiler.ON_WRECK and wreck_in_reach()
	_update_warnings()
	_move_camera(dt, shown, storm)
	_drift += dt * 14.0
	var in_the_way: bool = at_wheel or choice != "" or storm > 0.0 or flight.scoop_out > 0.05
	_cover = move_toward(_cover, 0.0 if in_the_way else 1.0, dt * 1.5)
	var flash: float = _flash * _flash * (0.25 if steady else 0.6)
	_dark.color = Color.WHITE.lerp(Color(0.62, 0.6, 0.78), storm).lerp(Color.WHITE, flash * 0.4)
	_weather.storm = storm * 0.8
	_weather.rise = flight.climb_speed
	_weather.speed = flight.speed
	var middle: Vector2 = get_viewport_rect().size * 0.5
	for rect: ColorRect in [_sky, _front]:
		var holder: Node2D = rect.get_parent()
		holder.position = middle
		holder.rotation = shown - lean_now
		holder.scale = Vector2.ONE * sqrt(_zoom / T.ZOOM_HOME)
		var mat: ShaderMaterial = rect.material
		mat.set_shader_parameter("drift", Vector2(_drift + flight.x * T.UNIT * 0.7, 0) + _look)
		mat.set_shader_parameter("lift", (flight.height - T.START_HEIGHT) * 8.0)
		mat.set_shader_parameter("storm", storm)
		mat.set_shader_parameter("high_up", clampf((flight.height - 58.0) / 45.0, 0.0, 1.0))
		mat.set_shader_parameter("flash", flash)
		mat.set_shader_parameter("cover", _cover)
	_update_hud()
	_update_prompts()


## At the wheel, you see a lot more sky, and more of it ahead of you. Walking around, the ship's closer.
func _move_camera(dt: float, shown: float, storm: float) -> void:
	var want_zoom: float = T.ZOOM_HOME
	if at_wheel or choice != "":
		want_zoom = T.ZOOM_WHEEL
	elif (storm > 0.02 or flight.scoop_out > 0.05 or _view.show_winch_reach > 0.0 or not hud.warnings.is_empty()
			or player.overboard or player.hauling):
		want_zoom = T.ZOOM_WATCH
	_reveal = maxf(0.0, _reveal - dt)
	if _reveal > 0.0 and not at_wheel and choice == "":
		want_zoom = T.ZOOM_WATCH * 0.8
	_zoom = lerpf(_zoom, want_zoom, 1.0 - exp(-T.ZOOM_SPEED * dt))
	_camera.zoom = Vector2(_zoom, _zoom)
	var at: Vector2 = player.shown_position().rotated(shown)
	var want: Vector2 = Vector2(50.0 + at.x * T.LOOK_AHEAD, -110.0)
	if at_wheel or choice != "":
		want = Vector2(flight.speed / T.FULL_SPEED * 520.0, -110.0 - flight.climb_speed * 32.0 + 160.0 * flight.scoop_out)
	elif flight.scoop_out > 0.05:
		want = Vector2(120.0 + at.x * 0.2, -10.0)
	elif _view.show_winch_reach > 0.0:
		want.x += 220.0
	if _reveal > 0.0 and not at_wheel and choice == "":
		want = Vector2(160.0, -330.0)
	if player.overboard or player.hauling:
		want.x += signf(at.x) * maxf(0.0, absf(at.x) - 480.0) * 0.8
		want.y += clampf(at.y, 0.0, 600.0) * 0.5
	_look = _look.lerp(want, 1.0 - exp(-T.ZOOM_SPEED * dt))
	var view: Vector2 = _look
	if not steady:
		view.y += sin(_t * 0.9) * 5.0
		var s: float = (_shake * _shake * 11.0 + storm * 0.8) * T.SHAKE / _zoom
		view += Vector2(sin(_t * 71.0), sin(_t * 83.0 + 1.0)) * s
	_camera.position = view.rotated(-shown)
	_camera.rotation = -shown
	_camera.force_update_scroll()


func _screen(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p


## Where a place in the sky is on the screen.
func _sky_to_screen(offset: Vector2) -> Vector2:
	return _screen(offset.rotated(-ship.lean))


## Points at any rough patch you're going to hit that isn't on the screen yet.
func _update_warnings() -> void:
	hud.warnings.clear()
	if choice != "":
		return
	var screen: Rect2 = Rect2(Vector2.ZERO, get_viewport_rect().size)
	for p: Storm.Patch in flight.storm.patches:
		var across: float = Storm.gap(flight.x, p.x)
		var up: float = p.h - flight.height
		var closing: float = flight.speed - p.drift
		var wide: float = p.r + 19.0
		var tall: float = p.r + 23.0
		var seconds: float = 0.0
		if across * across + up * up > T.WARN_FAR * T.WARN_FAR:
			continue
		if absf(across) > wide:
			if absf(closing) < 0.2 or signf(closing) != signf(across):
				continue
			seconds = (absf(across) - wide) / absf(closing)
		if seconds > 14.0:
			continue
		# It's only a worry if you'll be near its height when it gets here.
		var later: float = up - flight.climb_speed * minf(maxf(seconds, 3.0), 5.0)
		if minf(absf(up), absf(later)) > tall and signf(up) == signf(later):
			continue
		var at: Vector2 = _sky_to_screen(Vector2(across, -up) * T.UNIT)
		if screen.grow(-30.0).has_point(at):
			continue
		hud.warnings.append({"at": at, "seconds": seconds})
		if not _warned.has(p):
			_warned[p] = true
			_sounds.play("thunder", 0.5, 0.8)
			_tell("warn", "There's a rough patch ahead! You can steer around it.", 4.0)
	hud.warnings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["seconds"] < b["seconds"])
	if hud.warnings.size() > 2:
		hud.warnings.resize(2)


func _update_hud() -> void:
	hud.at_wheel = at_wheel
	hud.moving_boiler = player.busy and not at_wheel
	hud.next_seen = next_seen
	hud.goal = beacon_place()
	hud.going = going
	hud.diving = diving
	hud.pipes = player.pipes
	hud.spares = player.spares
	hud.cards.clear()
	for p: int in Flight.Part.size():
		if flight.parts[p] == Flight.State.BROKEN:
			hud.cards.append(BROKE[p])
	hud.show_beacon = choice == "" and (flight.boiler == Flight.Boiler.ON_WRECK or next_seen)
	hud.beacon_at = _sky_to_screen(StormView.offset_to(flight, beacon_place()))
	hud.beacon_strength = beacon_strength()


func _prompt(at: Vector2, action: String, text: String, progress: float = -1.0) -> void:
	var p: Hud.Prompt = Hud.Prompt.new()
	p.at = at
	p.action = action
	p.text = text
	p.progress = progress
	hud.prompts.append(p)


func _update_prompts() -> void:
	hud.prompts.clear()
	if player.hauling or choice != "" or at_wheel:
		return
	if player.busy:
		var above: Vector2 = _screen(ship.boiler_at) + Vector2(0, 46)
		var spot_here: int = spot_under_boiler()
		if absf(_boiler_at.y - Ship.HANG_Y) <= 3.0:
			if spot_here >= 0:
				_prompt(above, "use", SPOT_WORDS[spot_here])
			else:
				_prompt(above, "move", "Move the boiler")
				_prompt(_screen(Ship.WINCH + Vector2(0, -80)), "other", "Let go of the winch")
		return
	var top: Vector2 = _screen(player.shown_position()) + Vector2(0, -115)
	var job: Dictionary = {} if player.climbing else fix_here()
	# If something here is broken, only show how to fix it. The other controls still work.
	var broken_here: bool = String(job.get("key", "")).begins_with("patch")
	match "broken" if broken_here else here():
		"winch":
			match flight.boiler:
				Flight.Boiler.ON_WRECK, Flight.Boiler.HAULING:
					if wreck_in_reach():
						_prompt(top, "use", "Hold to winch the boiler over", flight.boiler_share)
				Flight.Boiler.HANGING:
					_prompt(top, "use", "Move the boiler")
				Flight.Boiler.PLACED:
					if flight.laid == 0 and not next_seen:
						_prompt(top, "use", "Lift the boiler again")
		"wheel":
			_prompt(top, "use", "Take the wheel")
		"crank_left", "crank_right":
			_prompt(top, "use", "Hold to turn this burner up")
			_prompt(top, "other", "Hold to turn it down")
		"valve":
			_prompt(top, "use", "Shut the workshop's valve" if flight.open_workshop else "Open the workshop's valve")
		"bench":
			_prompt(top, "use", "Make a piece of pipe (a little heat)")
			_prompt(top, "other", "Make a new part (more heat)")
		"scoop":
			if flight.scoop_out <= 0.0:
				_prompt(top, "use", "Lower the scoop")
			else:
				_prompt(top, "use", "Hold to reel in the scoop", 1.0 - flight.scoop_out)
				if flight.scoop_out < 1.0 and not flight.scoop_dropping and not flight.scoop_shut:
					_prompt(top, "other", "Lower it again")
		"tank":
			var out: int = flight.pieces_for(Flight.Route.OUTSIDE)
			var inside: int = flight.pieces_for(Flight.Route.INSIDE)
			if flight.route == Flight.Route.NONE:
				_prompt(top, "other", "Inside: %d pieces, and storms can't break it" % inside)
				_prompt(top, "use", "Outside: %d pieces, but storms can break it" % out)
			elif not flight.connected():
				_prompt(top, "other", "Switch to the inside route (%d pieces)" % inside if flight.route == Flight.Route.OUTSIDE
					else "Switch to the outside route (%d pieces)" % out)
		"":
			if absf(player.position.x - Ship.LADDER_X) < 24.0 and not player.climbing and player.feet().y > -8.0:
				_prompt(top, "climb", "Climb")
	if not player.climbing:
		if not job.is_empty():
			_prompt(top, "fix", job["text"], _fix_time / float(job["seconds"]) if _fix_time > 0.0 else -1.0)
		if can_take():
			_prompt(top, "take", "Hold to take back the last piece", _take_time / 0.5 if _take_time > 0.0 else -1.0)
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
