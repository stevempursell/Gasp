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
const Hands := preload("res://hands.gd")
const Winch := preload("res://winch.gd")
const Place := preload("res://place.gd")
const PaintedSky := preload("res://sky/sky.gd")
const FRONT := preload("res://sky/front.gdshader")

## The cargo at the start: what it is, then where its bottom edge sits.
const START: Array[Array] = [
	[Crate.Kind.PUMPKIN, Vector2(-490, Ship.UPPER_Y)],
	[Crate.Kind.BOOKS, Vector2(-244, 0)],
	[Crate.Kind.FISH, Vector2(358, Ship.HOLD_FLOOR)],
	[Crate.Kind.BOTTLES, Vector2(84, 0)],
	[Crate.Kind.APPLES, Vector2(392, 0)],
]
const SPOT_WORDS: Array[String] = [
	"Put it here: least pipe, but tips you left",
	"Put it here: stays level, but most pipe",
	"Put it here: gathers more, but tips you towards the gap",
]
## What broke, what that's doing to the ship, and where to fit a new one. In the same order as Flight.Part.
const BROKE: Array[Array] = [
	["The left balloon's pipe burst", "Most of its heat sprays out on the way.", "inside the cabin"],
	["The right balloon's pipe burst", "Most of its heat sprays out on the way.", "beside the winch"],
	["The scoop's pipe burst", "Most of the scoop's heat sprays out on the way.", "on deck, near the gap"],
	["The workshop's pipe burst", "Most of its heat sprays out on the way.", "beside the workbench"],
	["The boiler's pipe burst", "The boiler can't help much, and heat sprays out.", "along the boiler's pipe"],
	["The left burner broke", "It uses far more heat for the same lift.", "on the cabin roof"],
	["The right burner broke", "It uses far more heat for the same lift.", "at the right crank"],
	["The propeller broke", "It's slow, and it uses far more heat.", "at the engine in the cabin"],
	["The scoop got bent", "It gathers heat very slowly.", "at the scoop's handle"],
]

var flight: Flight
var steady: bool = false
var crates: Array[Crate] = []
var player: Player
var ship: Ship
var hud: Hud
var hands: Hands
var winch: Winch
var at_wheel: bool:
	get:
		return hands.is_holding("wheel")

## How the trip went, for the last screen.
var gathered: bool = false
var breaks: int = 0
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
var _sky: PaintedSky
var _front: ColorRect
var _drift: float = 0.0
var _look: Vector2 = Vector2(50, -110)
var _zoom: float = T.ZOOM_HOME
## How far players have zoomed in at the wheel. It's remembered for next time, even after starting again.
var wheel_zoom: float = 1.0
var _zoom_quick: float = 0.0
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
var _nudging: float = 0.0
var _steam_wait: float = 0.0
var _ping_wait: float = 1.0
var _hook_was: Vector2 = Vector2.ZERO
var _trolley_was: Vector2 = Vector2.ZERO
var _steered: bool = false
## What was in the stores last time, so changes can be shown.
var _stores_was: String = ""
## What the ship weighed at the start: its cargo and its stores.
var _start_weight: float = 0.0
var _warned: Dictionary[Storm.Patch, bool] = {}
var _was_rough: bool = false
var _first_break: bool = false


func _ready() -> void:
	_add_controls()
	var behind: CanvasLayer = CanvasLayer.new()
	behind.layer = -10
	add_child(behind)
	_sky = PaintedSky.new()
	behind.add_child(_sky)
	_front = _near_clouds()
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


## Thin clouds that pass in front of the ship.
func _near_clouds() -> ColorRect:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	var holder: Node2D = Node2D.new()
	holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	layer.add_child(holder)
	var rect: ColorRect = ColorRect.new()
	rect.size = Vector2(3600, 3600)
	rect.position = -rect.size * 0.5
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FRONT
	rect.material = mat
	holder.add_child(rect)
	return rect


func _add_controls() -> void:
	# One button grabs and lets go. The movement controls do the rest, and jump confirms.
	_bind("move_left", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_bind("move_right", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_bind("climb_up", [KEY_W, KEY_UP], [], JOY_AXIS_LEFT_Y, -1.0)
	_bind("climb_down", [KEY_S, KEY_DOWN], [], JOY_AXIS_LEFT_Y, 1.0)
	_bind("jump", [KEY_SPACE], [JOY_BUTTON_A])
	_bind("grab", [KEY_E], [JOY_BUTTON_Y])
	_bind("zoom_in", [], [JOY_BUTTON_DPAD_UP])
	_bind("zoom_out", [], [JOY_BUTTON_DPAD_DOWN])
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


## The scroll wheel zooms a little at the wheel. Godot sends each click of it as a press.
func _unhandled_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or not at_wheel:
		return
	if click.button_index == MOUSE_BUTTON_WHEEL_UP:
		_change_zoom(T.ZOOM_STEP)
	elif click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_change_zoom(-T.ZOOM_STEP)


func _change_zoom(by: float) -> void:
	wheel_zoom = clampf(wheel_zoom + by, T.ZOOM_OUT, T.ZOOM_IN)
	_zoom_quick = 0.6


func _bind(action: String, keys: Array, buttons: Array, axis: int = -1, way: float = 0.0) -> void:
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
	_view.flight = flight
	_view.next_seen = 0.0
	hud.flight = flight
	gathered = false
	breaks = 0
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
	_first_break = false
	_stores_was = flight.stores.describe()
	_choice_time = 0.0
	_lean_was = 0.0
	_shake = 0.0
	_reveal = 0.0
	_flash = 0.0
	_fx.clear()
	_set_gravity(Vector2.DOWN)
	_nudging = 0.0
	_level_moment = 0.0
	_start_weight = flight.stores.weight()
	for item: Array in START:
		var c: Crate = _add_crate(item[0], item[1])
		_level_moment += c.mass * c.trim_x
		_start_weight += c.mass
	player = Player.new()
	player.setup(Vector2(-60, 0))
	player.crates = crates
	_connect_player()
	add_child(player)
	winch = Winch.new()
	winch.flight = flight
	winch.crates = crates
	winch.make_crate = _bring_salvage
	winch.salvage_left.assign(range(T.SALVAGE.size()))
	_view.salvage_left = winch.salvage_left
	ship.winch = winch
	_hook_was = winch.hook()
	_trolley_was = winch.at
	hands = Hands.new()
	hands.flight = flight
	hands.ship = ship
	hands.player = player
	hands.winch = winch
	hands.crates = crates
	hands.sounds = _sounds
	hands.fx = _fx
	hands.hud = hud
	hands.tip.connect(_tell)
	hands.bumped.connect(_bump)
	hands.opened.connect(_on_opened)
	_place_boiler(0.0)
	_boiler_was = _boiler_at
	hud.new_run()
	hud.say("Wreck detected! There isn't enough heat to reach it, but there's plenty down in the storm.", 8.0)


func _add_crate(kind: Crate.Kind, feet: Vector2) -> Crate:
	var c: Crate = Crate.new()
	c.setup(kind, feet)
	c.thumped.connect(_on_thump)
	c.broke_loose.connect(_on_broke_loose)
	add_child(c)
	crates.append(c)
	return c


## Makes a real crate out of one on the wreck, where the hook caught it.
func _bring_salvage(i: int, top: Vector2, turn: float) -> Crate:
	var kind: Crate.Kind = (Crate.Kind.PIPE + T.SALVAGE[i][0]) as Crate.Kind
	var c: Crate = _add_crate(kind, top + Vector2(0, Crate.SIZES[kind].y))
	c.rotation = turn
	c.position = top + Vector2(0, c.size.y * 0.5).rotated(turn)
	c.fill({"pipe" if T.SALVAGE[i][0] == 0 else "part": T.SALVAGE[i][2]})
	c.reset_physics_interpolation()
	_tell("salvage", "It's heavy, but you can open it and use what's inside. The hold will keep it aboard.", 6.0)
	return c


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


# --- What the player's holding ---

func _use_things(dt: float) -> void:
	hands.next_seen = next_seen
	winch.boiler_stays = flight.laid > 0 or next_seen
	hands.step(dt, choice != "")
	if at_wheel and choice == "":
		if hands.steering.y > 0.15 and flight.tank < 0.05:
			_tell("no_heat", "The tank's empty, so there's no heat to send to the balloons.", 4.0)
		flight.steer(dt, hands.steering.x, hands.steering.y)
		_step_choice(dt, hands.steering.x, hands.steering.y)
	elif choice == "":
		_steered = false
		going = 0.0
		diving = 0.0
	var push: Vector2 = Vector2.ZERO
	if hands.is_holding("winch") and choice == "":
		push = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("climb_up", "climb_down"))
	winch.step(dt, push, Vector2.DOWN.rotated(-flight.lean))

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
	elif flight.how_many_broken() > 0:
		lines.append("The storm did some damage, and you're limping along.")
	elif hands.replaced > 0:
		lines.append("The storm did some damage, and you made new parts to fix it all.")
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
	_lean_was = flight.lean
	_boiler_was = _boiler_at
	_hook_was = winch.hook()
	_trolley_was = winch.at
	_use_things(dt)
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
		if c.gone() or c.tied or c.carried:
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
	var now: float = flight.stores.weight()
	for c: Crate in crates:
		# The ship is trimmed for its starting cargo. If a crate goes overboard, it's lighter and the trim is reset.
		# Once a crate's opened, its weight is in the stores, in the middle. A swinging crate rocks the ship more.
		if c.unpacked:
			continue
		var off: bool = c.lost or c.over_edge
		if not off:
			moment += c.mass * c.position.x * (T.HOOK_WEIGHT if c.hung else 1.0)
			now += c.mass
		elif not c.is_salvage():
			moment += c.mass * c.trim_x
	if not player.overboard:
		moment += player.position.x * T.PLAYER_WEIGHT
	flight.cargo_moment = moment
	flight.cargo_lost = _start_weight - now
	# The ship is trimmed for its first tank, so only the difference tips it.
	var first: Dictionary = T.TANKS[T.START_TANK_KIND]
	flight.tank_moment = (flight.tank_weight() - first["weight"] - first["gas_weight"] * T.START_TANK) * Ship.TANK_AT.x


func _place_boiler(dt: float) -> void:
	match flight.boiler:
		Flight.Boiler.ON_WRECK:
			_boiler_at = StormView.boiler_spot(flight).rotated(-flight.lean)
		Flight.Boiler.HAULING, Flight.Boiler.HANGING:
			_boiler_at = winch.boiler_at()
		Flight.Boiler.PLACED:
			var to: Vector2 = Ship.SPOTS[flight.spot]
			var was: float = _boiler_at.y
			# It waits just above any crates while they're nudged out of the way.
			var lowest: float = to.y
			if was < to.y and _nudge_crates(flight.spot) and _nudging < 3.0:
				_nudging += dt
				lowest = maxf(was, to.y - 62.0)
			_boiler_at = Vector2(move_toward(_boiler_at.x, to.x, dt * 60.0), move_toward(_boiler_at.y, lowest, dt * 190.0))
			if was < to.y and _boiler_at.y >= to.y:
				_nudging = 0.0
				ship.set_boiler_solid(flight.spot)
				_sounds.play("boom", 0.9)
				_bump(0.4)
				_fx.dust(to, 14, 1.1)


## Pushes loose crates out from under the boiler. Returns whether any are still there.
func _nudge_crates(spot: int) -> bool:
	var room: Rect2 = Ship.boiler_room(spot)
	var any: bool = false
	for c: Crate in crates:
		var half: float = c.size.x * 0.5 + 3.0
		if (not c.gone() and not c.tied and not c.hung and not c.carried and absf(c.position.y - room.get_center().y) < room.size.y * 0.5 + c.size.y * 0.5 - 3.0
				and c.position.x + half > room.position.x and c.position.x - half < room.end.x):
			any = true
			c.break_free()
			c.bumped = 0.4
			# Always inwards at either end of the ship, so it never pushes one overboard.
			var way: float = 1.0 if c.position.x > room.get_center().x else -1.0
			if spot != Flight.Spot.MIDDLE:
				way = -signf(room.get_center().x)
			c.linear_velocity.x = 110.0 * way
	return any


func _check_overboard(c: Crate, down: Vector2) -> void:
	if c.carried or c.gone():
		return
	# On the hook, it's safe wherever it is.
	var outside: bool = not Ship.aboard(c.position) and not c.hung
	if c.hung:
		c.over_edge = false
		return
	if outside and not c.over_edge:
		c.over_edge = true
		_sounds.play("whoosh", 0.5, 0.8)
	elif not outside and c.over_edge and c.supported:
		c.over_edge = false
	if outside and c.position.dot(down) > T.LOST_DEPTH:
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
	if not flight.just_broke.is_empty():
		_first_break = true
	flight.just_broke.clear()
	if _first_break:
		_tell("broken", "Broken parts still work, but badly. Make a replacement in the workshop, then fit it.", 6.0)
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
	if flight.tank < 0.05 and absf(flight.set_speed) > 0.1:
		_tell("no_power", "The tank's empty, so the propeller's stopped. The ship's coasting.", 4.5)
	if (at_wheel and flight.height > T.STORM_TOP + 4.0 and absf(flight.set_speed) > 0.5
			and flight.parts.has(Flight.State.BROKEN) and absf(beacon_place().x - flight.x) > 110.0):
		_tell("time", "The ship will keep going without you. You've got time to make new parts on the way.", 5.5)
	if flight.tank < 0.05 and flight.in_storm() > 0.05 and flight.flow_scoop < 0.01:
		_tell("floor", "The tank's empty. The glowing clouds at the very bottom always have heat for the scoop.", 6.0)
	if absf(rad_to_deg(flight.lean)) > 8.0 and flight.rough <= 0.0 and flight.route != Flight.Route.NONE:
		_tell("level", "The boiler's tipping the ship. Turning up the burner on the low side will level it.", 6.0)
	if flight.tank < 8.0 and flight.flow_scoop_pipe > 0.05 and flight.flow_propeller > flight.flow_scoop_pipe:
		_tell("hungry", "The propeller's using more heat than the scoop gathers. You can stop it at the wheel.", 6.0)
	var stock: String = flight.stores.describe()
	if stock != _stores_was:
		hud.show_stores(flight.stores)
		_sounds.play("bell", 0.3, 1.7)
		_stores_was = stock
	var on: bool = flight.connected()
	if on and not _was_connected:
		_sounds.play("boom", 0.8)
		_sounds.play("bell", 0.8)
		_bump(0.4)
		_fx.splinters(_boiler_at + Vector2(0, -35), 16, Color("ffe9a0"))
		if not next_seen:
			hud.say("The boiler's alight! Home's warmer, and the ship's lighter and quicker.", 5.0)
	_was_connected = on
	if on and not next_seen and flight.warmth >= flight.boiler_helps() - 0.02:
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
	ship.boiler_turn = winch.swing * 0.8 if hung else lerp_angle(ship.boiler_turn, 0.0, 1.0 - exp(-9.0 * dt))
	ship.hook_at = _hook_was.lerp(winch.hook(), part)
	ship.hook_from = _trolley_was.lerp(winch.at, part)
	ship.choosing_spot = winch.spot_below()
	ship.home_glow = move_toward(ship.home_glow, flight.warmth, dt / 2.5)
	_update_held()
	_view.rotation = -lean_now
	_view.next_seen = move_toward(_view.next_seen, 1.0 if next_seen else 0.0, dt)
	var wreck_near: bool = flight.boiler == Flight.Boiler.ON_WRECK and StormView.boiler_spot(flight).length() < 1900.0
	_view.show_winch_reach = move_toward(_view.show_winch_reach, 1.0 if wreck_near else 0.0, dt * 2.0)
	_view.wreck_ready = flight.boiler == Flight.Boiler.ON_WRECK and hands.wreck_in_reach()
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
	_sky.show_at(dt, flight.x, flight.height, _look, _zoom, shown, lean_now, flash, steady)
	var holder: Node2D = _front.get_parent()
	holder.position = get_viewport_rect().size * 0.5
	holder.rotation = shown - lean_now
	holder.scale = Vector2.ONE * sqrt(_zoom / T.ZOOM_HOME)
	var mat: ShaderMaterial = _front.material
	mat.set_shader_parameter("drift", Vector2(_drift + flight.x * T.UNIT * 0.7, 0) + _look)
	mat.set_shader_parameter("lift", (flight.height - T.START_HEIGHT) * 8.0)
	mat.set_shader_parameter("storm", storm)
	mat.set_shader_parameter("cover", _cover)
	_update_hud()
	_update_prompts()


## Shows what's lit up, and what's happening to whatever's being held.
func _update_held() -> void:
	var t: Hands.Thing = hands.held if hands.held != null else hands.target
	ship.is_held = hands.held != null
	ship.lit = {}
	if t != null and choice == "":
		ship.lit = {"at": t.at, "size": t.size, "turn": t.turn}
		if t.crate != null:
			ship.lit = {"at": t.crate.position, "size": t.size, "turn": t.crate.rotation}
	ship.outline = {}
	var c: Crate = hands.carrying()
	if c != null and not hands.spot.is_empty() and choice == "":
		ship.outline = {"rect": Place.box(hands.spot["feet"], c.size), "fits": hands.spot["why"] == Place.OK}
	ship.hook_lit = {}
	if hands.is_holding("winch") and winch.can_hook != null:
		var l: Winch.Load = winch.can_hook
		ship.hook_lit = {"at": l.at + Vector2(0, l.box.y * 0.5).rotated(l.turn), "size": l.box, "turn": l.turn}
	ship.making = hands.making if hands.is_holding("bench") else -1
	ship.picking_route = hands.picking if hands.is_picking_route() else -1
	ship.pipe_pulled = hands.pulled
	ship.pipe_held_by = Vector2.INF
	if hands.is_holding("pipe") and flight.route != Flight.Route.NONE:
		ship.lit = {}
		ship.pipe_held_by = player.shown_position() + Vector2(14.0 * player.facing, -6.0)


## At the wheel, you see a lot more sky, and more of it ahead of you. Walking around, the ship's closer.
func _move_camera(dt: float, shown: float, storm: float) -> void:
	if at_wheel:
		var push: float = Input.get_axis("zoom_out", "zoom_in")
		if push != 0.0:
			_change_zoom(push * T.ZOOM_HOLD * dt)
	var want_zoom: float = T.ZOOM_HOME
	if at_wheel or choice != "":
		want_zoom = T.ZOOM_WHEEL * wheel_zoom
	elif (storm > 0.02 or flight.scoop_out > 0.05 or _view.show_winch_reach > 0.0 or winch.at.x > Ship.BEAM_END or not hud.warnings.is_empty()
			or player.overboard or player.hauling):
		want_zoom = T.ZOOM_WATCH
	if hands.is_holding("winch") and choice == "":
		want_zoom = T.ZOOM_WATCH
	_reveal = maxf(0.0, _reveal - dt)
	if _reveal > 0.0 and not at_wheel and choice == "":
		want_zoom = T.ZOOM_WATCH * 0.8
	_zoom_quick = maxf(0.0, _zoom_quick - dt)
	_zoom = lerpf(_zoom, want_zoom, 1.0 - exp(-(T.ZOOM_QUICK if _zoom_quick > 0.0 else T.ZOOM_SPEED) * dt))
	_camera.zoom = Vector2(_zoom, _zoom)
	var at: Vector2 = player.shown_position().rotated(shown)
	var want: Vector2 = Vector2(50.0 + at.x * T.LOOK_AHEAD, -110.0)
	if at_wheel or choice != "":
		want = Vector2(flight.speed / T.FULL_SPEED * 520.0, -110.0 - flight.climb_speed * 32.0 + 160.0 * flight.scoop_out)
	elif hands.is_holding("winch"):
		want = Vector2(clampf(winch.hook().x * 0.55, -60.0, 520.0), -130.0)
	elif flight.scoop_out > 0.05:
		want = Vector2(120.0 + at.x * 0.2, -10.0)
	elif _view.show_winch_reach > 0.0 or winch.at.x > Ship.BEAM_END:
		want.x += 300.0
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
	hud.holding = hands.held != null
	hud.next_seen = next_seen
	hud.goal = beacon_place()
	hud.going = going
	hud.diving = diving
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


## Before you grab something, all you see is the button above it. Once you have, you see what it does.
func _update_prompts() -> void:
	hud.prompts.clear()
	hud.grab_at = Vector2.INF
	if player.hauling or choice != "":
		return
	if hands.target != null:
		var t: Hands.Thing = hands.target
		var up: Vector2 = Vector2.UP.rotated(-ship.lean if steady else 0.0)
		var tall: float = maxf(absf((t.size * 0.5).rotated(t.turn).y), absf((t.size * Vector2(-0.5, 0.5)).rotated(t.turn).y))
		hud.grab_at = _screen((ship.lit["at"] as Vector2) + Vector2(0, -tall) if ship.lit.has("at") else t.at) + up * 36.0
	if hands.held == null or at_wheel:
		return
	var h: Hands.Thing = hands.held
	var above: Vector2 = _screen(player.shown_position()) + Vector2(0, -120)
	# Under the ship, so it doesn't cover what you're choosing or where the pipe goes.
	var below: Vector2 = _screen(Vector2(player.shown_position().x, 190.0)) + Vector2(0, 40)
	match h.key:
		"crank_left", "crank_right":
			_prompt(above, "up_down", "More or less heat")
		"valve":
			_prompt(above, "up_down", "Open or shut")
		"scoop":
			_prompt(above, "up_down", "Reel in or lower")
		"ladder":
			_prompt(above, "up_down", "Climb")
		"bench":
			_prompt(below, "left_right", "Choose")
			_prompt(below, "jump", "Make pipe (a little heat)" if hands.making == Flight.Make.PIPE else "Make a new part (more heat)")
		"part":
			_prompt(above, "", "Fitting it", hands.fitting)
		"pipe":
			_prompt_pipe(below)
		"winch":
			_prompt_winch(above)
		"crate":
			_prompt_crate(h.crate, below)


func _prompt_pipe(below: Vector2) -> void:
	if hands.is_picking_route():
		_prompt(below, "left_right", "Choose a route")
		var count: int = flight.pieces_for(hands.picking)
		_prompt(below, "jump", "Outside: %d pieces, and storms can break it" % count if hands.picking == Flight.Route.OUTSIDE
			else "Inside: %d pieces, and it's safe from storms" % count)
		return
	if flight.connected():
		_prompt(below, "move_all", "Pull back to pick up the pipe")
	elif flight.stores.has("pipe"):
		_prompt(below, "move_all", "Guide the pipe, or pull it back")
	elif flight.laid > 0:
		_prompt(below, "move_all", "Pull back to pick up the pipe")
	else:
		_prompt(below, "move_all", "Pull back to choose another route")


func _prompt_winch(above: Vector2) -> void:
	_prompt(above, "move_all", "Move the hook")
	if winch.has_boiler():
		var spot: int = winch.spot_below()
		if spot >= 0:
			_prompt(_screen(ship.boiler_at) + Vector2(0, 46), "jump", SPOT_WORDS[spot])
	elif winch.crate != null:
		if winch.is_resting():
			_prompt(_screen(winch.crate.position + Vector2(0, 40)) + Vector2(0, 34), "jump", "Unhook it")
	elif not ship.hook_lit.is_empty():
		_prompt(_screen((ship.hook_lit["at"] as Vector2) + Vector2(0, 50)) + Vector2(0, 34), "jump", "Hook it")

func _prompt_crate(c: Crate, below: Vector2) -> void:
	var at: Vector2 = below if player.in_hold else _screen(c.position) + Vector2(0, -c.size.y * 0.5 - 84.0)
	var progress: float = player.tie_progress if player.tying() else -1.0
	if c.tied:
		_prompt(at, "down", "Untie it (hold)", progress)
		return
	var fits: bool = hands.spot.get("why", "x") == ""
	_prompt(at, "jump", "Put it down" if fits else "No room here")
	_prompt(at, "down", "Tie it down here (hold)", progress if hands._job == "tie" else -1.0)
	_prompt(at, "up", "Open it (hold)", progress if hands._job == "open" else -1.0)


func _on_opened(c: Crate) -> void:
	if c.is_salvage():
		hud.say("You opened the %s. It's in the stores now." % Crate.NAMES[c.kind], 3.5)
	else:
		hud.say("You opened the %s. It's in the stores, in the middle of the ship." % Crate.NAMES[c.kind], 3.5)
