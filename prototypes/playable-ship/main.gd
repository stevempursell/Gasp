extends Node2D
## Puts the pieces together and runs one trip.
##
## flight.gd works out how the ship flies. Here, the floors stay put and "down" swings around as the
## ship leans. The camera then shows the ship tipping, or keeps the ship still and tips the sky in
## the steady view. Because the floors never move under anyone's feet, walking doesn't jitter.

const Marks := preload("res://marks.gd")
const T := preload("res://tuning.gd")
const World := preload("res://world.gd")
const Planet := preload("res://planet.gd")
const Flight := preload("res://flight.gd")
const Storm := preload("res://storm.gd")
const Ship := preload("res://ship.gd")
const StormView := preload("res://storm_view.gd")
const AirGrid := preload("res://air_grid.gd")
const Weather := preload("res://weather.gd")
const Crate := preload("res://crate.gd")
const Player := preload("res://player.gd")
const Sounds := preload("res://sounds.gd")
const Music := preload("res://music.gd")
const Fx := preload("res://fx.gd")
const Hud := preload("res://hud.gd")
const Hands := preload("res://hands.gd")
const Winch := preload("res://winch.gd")
const WreckDeck := preload("res://wreck_deck.gd")
const City := preload("res://city.gd")
const Cities := preload("res://cities.gd")
const Shield := preload("res://effects/shield.gd")
const Place := preload("res://place.gd")
const Pipes := preload("res://pipes.gd")
const Save := preload("res://save.gd")
const Tech := preload("res://tech.gd")
const Jobs := preload("res://jobs.gd")
const OpenSky := preload("res://open_sky.gd")
const Settings := preload("res://settings.gd")
const PaintedSky := preload("res://sky/sky.gd")
const FRONT := preload("res://sky/front.gdshader")

## What broke, what that's doing to the ship, and where to fit a new one. In the same order as Flight.Part.
const BROKE: Array[Array] = [
	["The left balloon's pipe burst", "Most of its heat sprays out on the way.", "inside the cabin"],
	["The right balloon's pipe burst", "Most of its heat sprays out on the way.", "up by the bow"],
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
## Counts down to telling you about a side wreck the sonar has found.
var _echo_note: float = 0.0
## Counts down to the job board coming up after you stop beside a raft.
var _jobs_wait: float = 0.0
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
var _look: Vector2 = Ship.VIEW_REST
var _zoom: float = T.ZOOM_HOME
## How far players have zoomed in at the wheel. It's remembered for next time, even after starting again.
var wheel_zoom: float = 1.0
## For taking pictures: hold the view at this zoom.
var zoom_fixed: float = 0.0
## Where the robot aims the camera for a picture; INF leaves it to the game.
var look_fixed: Vector2 = Vector2.INF
var _zoom_quick: float = 0.0
## Counts down while the camera pulls back to show the new wreck.
var _reveal: float = 0.0
## How much near cloud to show below the ship.
var _cover: float = 1.0
var _shake: float = 0.0
var _t: float = 0.0
var _lean_was: float = 0.0
var _level_moment: float = 0.0
var _told: Dictionary[String, bool] = {}
var _was_connected: bool = false
## How long the boiler's been connected. The new wreck shows up once it's warm, or after a while if it's waiting for heat.
var _connected_for: float = 0.0
var _choice_time: float = 0.0
var _creak_wait: float = 1.0
var _flash: float = 0.0
var _flash_wait: float = 3.0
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
## A check is running, so the restart key works and nothing is saved or loaded.
var checking: bool = false
## A robot play-through recorded as a video: moments that checks skip play as they do for a person.
var filming: bool = false
## The checks can turn this off to play as a new player does, with no scope until the Sonar set is built.
var scope_at_start: bool = true
var music: Music
var settings: Settings = Settings.new()
## You've read the first end card and carried on, so the voyage goes on from place to place.
var _carried_on: bool = false
var _save_wait: float = 0.0
var _ending_shown: bool = false


func _ready() -> void:
	# The release name. The project keeps its old name inside, so everyone's saves stay where they are.
	get_window().title = "Skies of Hesper"
	Marks.fit(World.mark)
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
	_kin.z_index = 5
	_kin.draw.connect(_draw_kin)
	add_child(_kin)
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
	music = Music.new()
	add_child(music)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	hud = Hud.new()
	hud.flight = ship.flight
	hud.to_screen = _screen
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--check") or arg.begins_with("--demo"):
			settings.live = false
	settings.load_file()
	settings.apply_all()
	hud.settings = settings
	music.is_title = hud.is_title
	layer.add_child(hud)
	set_steady(settings.steady)
	hud.restart_chosen.connect(new_voyage)
	hud.yard_chosen.connect(_on_yard)
	hud.ship_named.connect(_on_ship_named)
	hud.room_chosen.connect(_on_room_row)
	hud.ship_changed.connect(_on_ship_changed)
	hud.continue_chosen.connect(_on_continue)
	hud.new_voyage_chosen.connect(_on_new_voyage)
	hud.title_chosen.connect(_on_title)
	hud.jobs_asked.connect(func() -> void:
		var tied_up: bool = at_home()
		Jobs.where = "city" if tied_up else "raft"
		hud.show_jobs(tied_up or World.at_station(), City.NAME if tied_up else (String(World.place()["name"]) if World.at_station() else "")))
	hud.job_taken.connect(func(key: String) -> void:
		_sounds.play("click", 0.5, 1.0)
		_job_taken(key)
		save_now())
	hud.job_handed_in.connect(func(key: String) -> void:
		_sounds.play("bell", 0.6, 1.3)
		_job_done(key)
		save_now())
	hud.blueprint_worked.connect(func(key: String) -> void:
		ship.refresh_built()
		_sounds.play("bell", 0.6, 1.1)
		_sounds.play("clang", 0.5, 1.2)
		if Tech.card(key).get("fit", false):
			hud.say(World.UPGRADES[key]["fitted"], 6.0)
		save_now())
	hud.quit_chosen.connect(func() -> void:
		hands.let_go()
		if not checking:
			Save.write(self, save_file)
		get_tree().quit())
	hud.end_closed.connect(_carry_on)
	hud.talk_over.connect(_on_talk_over)
	hud.jobs_closed.connect(_on_jobs_closed)
	hud.steady_chosen.connect(set_steady)
	mate = Mate.new()
	mate.sounds = _sounds
	add_child(mate)
	scene = Cutscene.new()
	scene.game = self
	scene.behind = behind
	add_child(scene)
	hud.scene = scene
	music.is_title = func() -> bool: return hud.is_title() or scene.on and scene.tune == "title"
	hud.spoke.connect(mate.speak)
	hud.robot_asked.connect(_on_robot_asked)
	hud.refused.connect(func() -> void: _sounds.play("knock", 0.22, 1.7))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--check") or arg.begins_with("--demo"):
			checking = true
	if not checking:
		start_mark = Marks.NEW_VOYAGE
		open_sky = true
	restart()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--check") or arg.begins_with("--demo"):
			var robot: Node = (load("res://checks/robot.gd") as GDScript).new()
			robot.set("game", self)
			robot.set("mode", arg)
			add_child(robot)
	if not checking:
		get_tree().paused = true
		hud.show_title(Save.summary())
		_title_view()
		# After the studio's boot splash, the game's own splash for a moment, fading into the title.
		add_child((load("res://splash_card.gd") as GDScript).new())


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
	# One use key uses whatever is highlighted, and does what the thing you're at is for. Jump only jumps, or steps
	# off what you're at. Back puts things down and cancels.
	_bind("move_left", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_bind("move_right", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_bind("climb_up", [KEY_W, KEY_UP], [], JOY_AXIS_LEFT_Y, -1.0)
	_bind("climb_down", [KEY_S, KEY_DOWN], [], JOY_AXIS_LEFT_Y, 1.0)
	_bind("jump", [KEY_SPACE], [JOY_BUTTON_A])
	_bind("grab", [KEY_E], [JOY_BUTTON_X])
	# Hold to see the name of everything you can use nearby.
	_bind("labels", [KEY_ALT], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_bind("build", [KEY_B], [JOY_BUTTON_Y])
	# Holding the use key mends too. F still does it on its own, for anyone who learned it.
	_bind("mend", [KEY_F], [])
	_bind("inventory", [KEY_TAB, KEY_I], [JOY_BUTTON_LEFT_SHOULDER])
	_bind("logbook", [KEY_L], [JOY_BUTTON_RIGHT_SHOULDER])
	# Opens and shuts the note of what to do next, which otherwise tucks itself behind its "!".
	_bind("objective", [KEY_O], [JOY_BUTTON_DPAD_RIGHT])
	# The next thing somebody has to say.
	_bind("next", [KEY_Q], [JOY_BUTTON_DPAD_LEFT])
	_bind("zoom_in", [], [JOY_BUTTON_DPAD_UP])
	_bind("zoom_out", [], [JOY_BUTTON_DPAD_DOWN])
	_bind("restart", [KEY_R], [JOY_BUTTON_BACK])
	_bind("menu", [KEY_ESCAPE], [JOY_BUTTON_START])
	# Start pauses too, while a menu's open: Esc or B closes it there.
	_bind("pause", [KEY_P], [JOY_BUTTON_START])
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


## Where the mouse is on the screen, once it's been moved. The thing under it is highlighted, if you can reach it.
var _mouse_screen: Vector2 = Vector2.INF


func _input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		_mouse_screen = motion.position
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_mouse_screen = click.position
		if not click.pressed and hands != null:
			hands.mouse_down = false


## The scroll wheel zooms a little at the wheel. Godot sends each click of it as a press. A left click on what's
## highlighted under the mouse uses it, like the use key: tap or hold.
func _unhandled_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_LEFT:
		if hands.by_mouse and hands.target != null or hands.held != null and hands.held.key not in ["menu", "place", "pipe", "fit_valve", "mend"]:
			hands.mouse_down = true
		return
	if not at_wheel:
		return
	if click.button_index == MOUSE_BUTTON_WHEEL_UP:
		_change_zoom(T.ZOOM_STEP)
	elif click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_change_zoom(-T.ZOOM_STEP)


## Tells the hands where the mouse is on the ship, while the keyboard and mouse are what's being used.
func _update_mouse() -> void:
	var view: Rect2 = get_viewport_rect()
	if hud.device == Hud.Device.KEYS and _mouse_screen != Vector2.INF and view.has_point(_mouse_screen) and not hud.is_menu_open():
		hands.mouse_at = get_viewport().get_canvas_transform().affine_inverse() * _mouse_screen
	else:
		hands.mouse_at = Vector2.INF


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


## The ship a new voyage starts in.
var start_mark: int = Marks.FIRST
## A new voyage starts in the open sky, at the city (open_sky.gd). The robot's older checks fly the fixed route.
var open_sky: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Starts again in a particular ship. The save uses this when it holds a different one from the one that's fitted.
func refit(mark: int) -> void:
	start_mark = mark
	_keep_design = true
	restart()


## Set while a saved layout is being put back, so starting again doesn't lay out a new ship.
var _keep_design: bool = false
## Which layout a new voyage starts with (design.gd). The robot tries bigger ones.
var start_design: int = 0
const Built := preload("res://marks/built.gd")


## Her layout has changed: everything about her is worked out again, and whoever and whatever is aboard stays where it
## was on her. Anything ashore stays where it was on the quay.
func relayout(layout: RefCounted) -> void:
	hands.let_go()
	var was_shift: float = Built.shift()
	var was_end: float = Ship.DECK_RIGHT
	Built.design = layout
	Marks.fit(World.mark)
	ship.rebuild()
	ship.refresh_built()
	flight.rooms.assign(Built.design.room_list())
	flight._fit_holds()
	var aboard: float = Built.shift() - was_shift
	var ashore: float = Ship.DECK_RIGHT - was_end
	for c: Crate in crates:
		if c.gone():
			continue
		c.position.x += ashore if c.position.x > was_end + 30.0 else aboard
		if c.position.x <= Ship.DECK_RIGHT + 30.0:
			c.position = _stands_on(c.position, 14.0)
		c.linear_velocity = Vector2.ZERO
		if c.tied:
			c.place_rings()
		c.reset_physics_interpolation()
	var was_ashore: bool = player.position.x > was_end + 30.0
	player.position.x += ashore if was_ashore else aboard
	if not was_ashore:
		var feet: Vector2 = _stands_on(player.feet(), 2.0)
		player.wake_at(feet)
		player.in_hold = feet.y > 12.0
	player.leave_ladder()
	player.reset_physics_interpolation()
	if at_city and docked:
		_moor()


## The same place aboard if there's still a floor there, or else on deck over it, if the room it was in has gone.
func _stands_on(at: Vector2, up: float) -> Vector2:
	at.x = clampf(at.x, Ship.DECK_LEFT + 20.0, Ship.DECK_RIGHT - 20.0)
	var line: int = ceili((at.y - 8.0) / Built.ROOM.y)
	for run: Vector2 in Built.runs(line):
		if at.x >= run.x + 16.0 and at.x <= run.y - 16.0:
			return at
	return Vector2(at.x, -up)


func restart() -> void:
	if hands != null:
		hands.unhook()
	World.reset()
	World.open = open_sky
	World.mark = start_mark
	if World.mark == Marks.BUILT and not _keep_design:
		Built.begin(start_design)
	_keep_design = false
	if Marks.fitted != World.mark or Marks.fitted_open != World.open or World.mark == Marks.BUILT:
		# A different ship from the one that's built: fit her and build her solid parts again.
		Marks.fit(World.mark)
		ship.rebuild()
	_carried_on = false
	_ending_shown = false
	_save_wait = T.SAVE_EVERY
	hud.end_carries_on = not checking
	hud.end_pictures = true
	hud.log_pages.clear()
	get_tree().paused = false
	for c: Crate in crates:
		c.queue_free()
	crates.clear()
	if player != null:
		player.queue_free()
	Flight.LIGHTNING = not checking or lightning_in_checks
	flight = Flight.new()
	Pipes.PREBUILT = not Ship.BOILER_BERTHS.is_empty() and (not checking or prebuilt_in_checks)
	if Pipes.PREBUILT:
		flight.pipes.prelay(Ship.BOILER_BERTHS, Ship.BOILER_SIZE, Ship.valve_reachable)
	# The robot's checks were written with the scope there from the start.
	flight.sonar_built = checking and scope_at_start
	flight.rooms.assign(Ship.ROOM_START.duplicate(true))
	flight.air_tank = flight.air_holds()
	flight.fittings = Ship.start_fittings()
	if World.mark == Marks.BUILT:
		flight.cut_rank = 1   # The shipwright shows you how to cut a room loose before you leave.
	ship.flight = flight
	ship.home_glow = 0.0
	ship.refresh_built()
	flight.stores.add("scrap", T.START_SCRAP)
	if World.open:
		flight.debt = OpenSky.DEBT
		Jobs.refresh_board(flight, _rng)
	for k: String in Ship.START_STORES:
		flight.stores.add(k, Ship.START_STORES[k])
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
	_end_night()
	hud.forget_talks()
	_talk_gap = 0.0
	_after_talk.clear()
	_warned = {}
	_was_connected = false
	_connected_for = 0.0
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
	_level_moment = 0.0
	_start_weight = flight.stores.weight()
	for item: Array in Ship.CARGO_START:
		var c: Crate = _add_crate(item[0], item[1])
		_level_moment += c.mass * c.trim_x
		_start_weight += c.mass
	player = Player.new()
	player.setup(Ship.PLAYER_START)
	player.crates = crates
	_connect_player()
	add_child(player)
	mate.you = player.position
	mate.facing = player.facing
	mate.come()
	_piped = {}
	_static_wait = 0.0
	winch = Winch.new()
	winch.flight = flight
	winch.crates = crates
	winch.make_crate = _bring_salvage
	winch.salvage_left.assign(range(World.salvage().size()))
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
	hands.hook(hud.panel)
	hands.tip.connect(_tell)
	hands.bumped.connect(_bump)
	hands.opened.connect(_on_opened)
	hands.sealed.connect(_on_sealed)
	hands.room_used.connect(_on_room)
	hands.trade_asked.connect(func() -> void:
		_at_raft())
	hands.grapple.connect(_grapple)
	hands.mended_outside.connect(_on_mended_outside)
	hands.door_forced.connect(_on_door_forced)
	hands.refit.connect(_on_refit)
	hands.cast_off.connect(_cast_off)
	hud.back_held = hands.back
	hands.grapple_city.connect(_grapple_city)
	hands.grapple_vender.connect(_grapple_vender)
	hands.hoist.connect(_on_hoist)
	hands.city_use.connect(_on_city)
	boarding = not checking or boarding_in_checks
	bubble = 0.0
	if is_instance_valid(_bubble_view):
		_bubble_view.queue_free()
	_bubble_view = null
	winch.board_mode = boarding
	hands.boarding = boarding
	grappled = false
	docked = false
	_wreck_crates.clear()
	Ship.extra_deck = Rect2()
	_view.hide_wreck = false
	if _wreck == null:
		_wreck = WreckDeck.new()
		add_child(_wreck)
	_wreck.set_docked(false)
	hands.stuck_doors.clear()
	_wreck.visible = false
	at_city = false
	_hoisting = false
	_rumour_in = -1.0
	_news = ""
	_chapter_lines.clear()
	_chapter_who = {}
	_passer = {}
	_passer_gap = 0.0
	flight.sheltered = false
	if _piers.is_empty():
		for c: Dictionary in Cities.CITIES:
			# The top street first, so each one's shaft goes down behind the street under it.
			var streets: Array = (c["piers"] as Array).duplicate()
			streets.reverse()
			for p: Dictionary in streets:
				var node: City = City.new()
				node.pier = p["key"]
				node.town = c
				add_child(node)
				node.crackled.connect(_on_crackle)
				_piers[p["key"]] = node
	for key: String in _piers:
		_piers[key].steady = steady
		_piers[key].set_docked(false)
		_piers[key].grappled = false
		_piers[key].visible = false
	_city = _piers["ember"]
	hands.built.connect(_on_built)
	hands.gained.connect(hud.pop)
	hands.fitted.connect(_on_fitted)
	hud.new_run()
	if not World.open:
		hud.say("There's a wreck out there, but you don't have the heat to reach it yet. Dive into the storm for more.", 8.0)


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
	var kind: Crate.Kind = Winch.salvage_kind(i)
	var c: Crate = _add_crate(kind, top + Vector2(0, Crate.size_of(kind).y))
	c.tag = _tag_for(i)
	_fill_cache(c)
	c.rotation = turn
	c.position = top + Vector2(0, c.size.y * 0.5).rotated(turn)
	c.reset_physics_interpolation()
	if kind == Crate.Kind.JUNK:
		_tell("junk", "Junk is heavy to carry, but once you open it it's scrap for the forge.", 5.0)
	return c


func set_steady(on: bool) -> void:
	steady = on
	if settings.steady != on:
		settings.steady = on
		settings.save_file()
	hud.steady = on
	for key: String in _piers:
		_piers[key].steady = on


## Says something once per trip.
func _tell(key: String, text: String, seconds: float = 5.0, how: String = "chat") -> void:
	if not _told.has(key) and choice == "" and not hud.has_alert():
		if TIP_TALKS.has(key) and _talking():
			# Good air's no news while the oxygen tank's full.
			if key == "oxygen_seen" and flight.air_tank > flight.air_holds() * 0.8:
				return
			# You're only nearly home once you've been somewhere.
			if key == "city" and not _told.has("ev_away"):
				return
			_told[key] = true
			start_talk(TIP_TALKS[key])
			return
		_told[key] = true
		hud.say(text, seconds, how)
		if key.begins_with("oxygen_") and how == "danger":
			hud.warn("oxygen")


# --- The people, talking (people.gd, and docs/story) ---

const People := preload("res://people.gd")
## The tips somebody now explains instead, in the open sky.
const TIP_TALKS: Dictionary[String, String] = {"gathering": "josie_current", "vent": "josie_vent", "warn": "josie_rough",
	"oxygen_seen": "josie_oxygen", "oxygen_stale": "josie_smoke", "keeps_going": "josie_wheel", "time": "josie_wheel",
	"home_heat": "josie_home_heat", "foul_air": "josie_foul", "ember_gas": "josie_ember", "no_power": "josie_sinking",
	"floor": "josie_sinking", "slip": "josie_slip", "city": "josie_pier"}
## How near you have to be for somebody in the street to speak to you.
const TALK_NEAR := 75.0
## The checks play without anybody talking, unless they ask for it.
var talks_in_checks: bool = false
## What to do once a talk's over: somebody behind a counter says their piece first, and then the counter opens.
var _after_talk: Dictionary[String, Callable] = {}
## Between one talk over the radio and the next, unless it's something that's no use later.
const TALK_GAP := 45.0
## How far you can wander from somebody before they stop.
const TALK_FAR := 260.0
var _talk_gap: float = 0.0
var _talk_from: Vector2 = Vector2.INF


## One of the talks in people.gd, once a voyage. Returns whether they'll say it out loud. One that can wait goes straight
## on their card if somebody's talking or has only just stopped.
##
## "leave" is the boxes that don't hold just now, by their places in the list.
func start_talk(key: String, leave: Array = []) -> bool:
	if _told.has("talk_" + key) or choice != "" or not _talking():
		return false
	_told["talk_" + key] = true
	var t: Dictionary = People.TALKS[key]
	var lines: Array[String] = []
	for i: int in t["lines"].size():
		if not i in leave:
			lines.append(String(t["lines"][i]).replace("{debt}", OpenSky.money(flight.debt)).replace("{speed}", str(int(round(flight.pace() * 100.0)))))
	if t["when"] == "later" and (_talk_gap > 0.0 or not hud.dialogue.is_empty()):
		hud.note_talk(t["who"], lines)
		return false
	_talk_from = player.global_position
	_talk_gap = TALK_GAP
	hud.talk(key, t["who"], lines, t["when"] != "city", t["when"] == "aboard")
	return true


func _talking() -> bool:
	return World.open and (not checking or talks_in_checks)


## Has somebody say their piece, and then does something, such as opening their counter. If they've nothing new to say,
## it's done at once.
func _say_then(key: String, then: Callable) -> void:
	if start_talk(key):
		_after_talk[key] = then
	else:
		then.call()


func _on_talk_over(key: String) -> void:
	var then: Callable = _after_talk.get(key, Callable())
	_after_talk.erase(key)
	# If you walked away, the counter stays shut.
	if then.is_valid() and player.global_position.distance_to(_talk_from) <= TALK_FAR:
		# So the key that shuts the counter isn't taken for a new press, which would open it again.
		hands._down_was = true
		then.call()


## You're standing by somebody on the pier.
func _by(who: String) -> bool:
	return at_city and docked and absf(player.position.y - _city.position.y) < 90.0 and absf(player.position.x - _city.position.x - _city.where(who)) < TALK_NEAR


## The people in the street speak up when you come near them.
func _step_people() -> void:
	if not at_home() or not World.open or not hud.dialogue.is_empty() or get_tree().paused:
		return
	if _by("greta"):
		_greta_speaks()
	elif _by("sen"):
		if not _speaks_of("reading", "sen_deep", "sen_read") and _told.has("foul_air"):
			start_talk("sen_foul")
	elif _by("odile"):
		_speaks_of("soup", "odile_soup", "odile_fed")
	elif _by("elias"):
		_speaks_of("strikes", "elias_strikes", "elias_caught")


# --- Passers-by (passers.gd) ---

const Passers := preload("res://passers.gd")
const PASSER_NEAR := 62.0
## Nobody else pipes up for this long after somebody has, so a busy street isn't all talking at you at once.
const PASSER_GAP := 5.0
## Whoever's saying something now, and which pier they're on.
var _passer: Dictionary = {}
var _passer_pier: String = ""
var _passer_gap: float = 0.0
## News of another city. The next person you walk past tells you.
var _news: String = ""


func _step_passers(dt: float) -> void:
	_passer_gap = maxf(0.0, _passer_gap - dt)
	var ashore: bool = at_city and docked and player.position.x > Ship.DECK_RIGHT and absf(player.position.y - _city.position.y) < 90.0
	var x: float = player.position.x - _city.position.x if at_city else 0.0
	if not _chapter_lines.is_empty() or hud.passer != "" and _passer_pier in [ABOARD, CHAPTER]:
		return
	if hud.passer != "":
		if not ashore or _passer_pier != _city.pier or not hud.dialogue.is_empty() or absf(float(_passer["x"]) - x) > TALK_FAR:
			hud.hush_passer()
		else:
			hud.passer_at = _screen(_city.position + Vector2(float(_passer["x"]), 8.0 - _city.height_of(_passer)))
		return
	if not ashore or _passer_gap > 0.0 or not _talking() or choice != "" or get_tree().paused or Jobs.first_flight(flight) or not hud.dialogue.is_empty() or hud.talk_held():
		return
	var who: Dictionary = _city.passer(x, PASSER_NEAR)
	if who.is_empty():
		return
	var text: String = ""
	if _news != "" and not int(who["who"]) in Passers.KIDS:
		text = _news
		_news = ""
	else:
		var l: Dictionary = Passers.line(_city.pier, int(who["who"]), _told, _passer_when)
		if l.is_empty():
			return
		_told["pass_" + String(l["key"])] = true
		text = l["text"]
	_passer = who
	_passer_pier = _city.pier
	var seconds: float = hud.passer_says(text)
	hud.passer_at = _screen(_city.position + Vector2(float(who["x"]), 8.0 - _city.height_of(who)))
	_city.stop_passer(who, seconds + 0.6, x)
	_passer_gap = seconds + PASSER_GAP


## Whether something a passer-by would mention is true just now (the "if" in passers.gd).
func _passer_when(what: String) -> bool:
	match what:
		"hoist":
			return _hoist_works()
		"fire_ice", "crystal":
			return flight.stores.count[what] > 0
		"food":
			return _goods_aboard("fish") + _goods_aboard("apples") + _goods_aboard("pumpkin") > 0
		"broken":
			return flight.how_many_broken() > 0
		"under":
			return Planet.under(flight.deepest) > 0.3
		"not_under":
			return Planet.under(flight.deepest) <= 0.3
		"again":
			return _told.has("elsewhere_again")
		"c_air", "c_cold", "e_sail", "page_else":
			return Jobs.state(flight, what) == Jobs.DONE
	return false


## Somebody has a word about the work they've given you (one of OpenSky.TRIPS), or about how it went.
func _speaks_of(trip: String, before: String, after: String) -> bool:
	var key: String = Jobs.trip_taken(flight, trip)
	if key != "" and Jobs.missing(flight, key) != "":
		return start_talk(before)
	return key == "" and Jobs.trips_done(flight, trip) > 0 and start_talk(after)


func _greta_speaks() -> void:
	if Jobs.first_flight(flight):
		if Jobs.state(flight, "test_flight") == Jobs.NEW:
			start_talk("greta_hello", [0] if _told.has("talk_greta_deal") else [])
			_take_test_flight()
		elif Jobs.missing(flight, "test_flight") == "":
			# She pays you herself, out on the pier.
			if Jobs.hand_in(flight, "test_flight"):
				start_talk("greta_flown")
				hud.job_handed_in.emit("test_flight")
				Jobs.refresh_board(flight, _rng)
		elif _told.has("ev_flown"):
			start_talk("greta_early")
		return
	if _city.greta_waits:
		return
	if _greta_on_speed():
		return
	if Jobs.state(flight, "first_piece") == Jobs.DONE and start_talk("greta_piece"):
		return
	if Jobs.state(flight, "tams_keel") == Jobs.DONE and Jobs.state(flight, "first_piece") != Jobs.DONE and start_talk("greta_horizon"):
		return
	if not _crated_rooms().is_empty() and start_talk("greta_crate"):
		return
	if _told.has("ev_fitted") and start_talk("greta_fitted", [] if Jobs.state(flight, "first_room") == Jobs.TAKEN and Jobs.missing(flight, "first_room") == "" else [1]):
		return
	if flight.debt <= 0 and start_talk("greta_paid_off") or flight.debt > 0 and _told.has("ev_paid") and start_talk("greta_debt"):
		return
	match Jobs.state(flight, "first_room"):
		Jobs.NEW:
			if Jobs.state(flight, "survey_kit") == Jobs.DONE:
				start_talk("greta_hold")
		Jobs.TAKEN:
			if not _told.has("ev_fitted") and _crated_rooms().is_empty():
				start_talk("greta_cutting")
	if _told.has("ev_too_good"):
		start_talk("greta_lesson")


## Greta asks for it on the pier, but you've as good as said yes if you cast off without stopping to talk.
func _take_test_flight() -> void:
	if World.open and Jobs.first_flight(flight) and Jobs.take(flight, "test_flight"):
		save_now()


## What Josie and the Holloways have to say that no tip says already.
func _step_radio() -> void:
	if not World.open or (at_city and docked):
		return
	if Jobs.state(flight, "test_flight") == Jobs.TAKEN and Jobs.missing(flight, "test_flight") == "" and not _told.has("ev_full"):
		_told["ev_full"] = true
		_sounds.play("bell", 0.6, 1.3)
		hud.say("That's her full. Home, then?", 6.0, "news")
		start_talk("josie_full")
	if at_wheel and not at_city:
		start_talk("josie_hello")
	if absf(flight.x - City.AT.x) > 60.0 or absf(flight.height - City.AT.y) > 22.0:
		_told["ev_away"] = true
	for trip: String in ["reading", "strikes"]:
		var key: String = Jobs.trip_taken(flight, trip)
		if key != "" and Jobs.missing(flight, key) == "" and not _told.has("got_" + key):
			_told["got_" + key] = true
			_sounds.play("bell", 0.6, 1.3)
			hud.say("That's what %s wanted. Home, then?" % Jobs.job(key)["short"], 6.0, "news")
	if _raft < 0 and World.target == World.raft_target("holloway") and absf(World.at().x - flight.x) < 45.0 and absf(World.at().y - flight.height) < 40.0:
		start_talk("josie_raft")
	if _told.has("struck") and flight.charge < 0.05 and flight.rough <= 0.0:
		start_talk("josie_struck")
	if not docked and not grappled and not _told.has("talk_josie_random") and _random_seen(true) != Vector2.INF:
		start_talk("josie_random")
	# Fig calls once you're well away from the city, after each turn in the story.
	if _told.has("ev_away") and not at_city and not docked and _raft < 0 and hud.dialogue.is_empty():
		if Jobs.state(flight, "notebook") == Jobs.DONE:
			# Josie's checked their sums by the time you're out again, and Fig hears about it after.
			if not start_talk("josie_sums") and _told.has("talk_josie_sums") and _talk_gap <= TALK_GAP - 20.0:
				start_talk("fig_sums")
		elif Jobs.state(flight, "tams_keel") == Jobs.DONE:
			start_talk("fig_hello")
	# Your gran comes through on Josie's long set once you're high enough.
	if Jobs.state(flight, "call_home") == Jobs.TAKEN and Jobs.missing(flight, "call_home") == "" and not docked:
		start_talk("nora_call")


## Whoever's on the raft you've stopped beside.
func _raft_speaks() -> void:
	if String(OpenSky.RAFTS[_raft]["key"]) != "holloway":
		return
	if Jobs.state(flight, "holloway_heat") == Jobs.TAKEN:
		start_talk("bess_cold")
	elif Jobs.state(flight, "tams_keel") == Jobs.TAKEN:
		start_talk("tam_gesta")
	elif flight.band_reached >= 2 and (_told.has("talk_bess_hello") or _told.has("talk_bess_thanks")):
		start_talk("tam_bands")
	elif not _told.has("talk_bess_thanks"):
		start_talk("bess_hello")


## The job that has the beacon on a raft, or "".
func _job_for_raft() -> String:
	for key: String in flight.jobs:
		if Jobs.state(flight, key) == Jobs.TAKEN and Jobs.job(key).has("raft") and World.raft_target(String(Jobs.job(key)["raft"])) == World.target:
			return key
	return ""


## The job that's waiting to be handed over at the raft you're beside, or "".
func _raft_job() -> String:
	if _raft >= 0:
		for key: String in flight.jobs:
			if Jobs.state(flight, key) == Jobs.TAKEN and String(Jobs.job(key).get("raft", "")) == String(OpenSky.RAFTS[_raft]["key"]):
				return key
	return ""


## What a raft's job wants handed over, in a word: "heat", or "scrap" for Tam's keel.
func _gives(key: String) -> String:
	var give: Dictionary = Jobs.job(key).get("give", {})
	if Jobs.job(key).has("patches"):
		return "repair parts"
	return "heat" if give.is_empty() or give.has("heat") else String(Jobs.WORDS[give.keys()[0]])


func _raft_word() -> String:
	if _post_here() != "":
		return "Pass them the %s" % Chapters.step(_post_here(), int(flight.chapter.get(_post_here(), 0)))["gives"]
	if _raft_job() != "":
		return "Pass them the %s" % Jobs.job(_raft_job()).get("carry", _gives(_raft_job()))
	return "Trade with %s" % OpenSky.RAFTS[_raft]["folk"]


## A raft job that wants its keel patched shows the hands where the split is: just past the bow, below the rail.
func _point_at_keel() -> void:
	var key: String = _raft_job()
	if key != "" and Jobs.job(key).has("patches") and flight.patched < int(Jobs.job(key)["patches"]):
		hands.outside_mend = Vector2(Ship.LINE_AT.x + 34.0, 40.0)
		hands.outside_stand = Vector2(Ship.LINE_AT.x - 64.0, 0.0)
	elif _joint_near() >= 0:
		hands.outside_mend = _joint_at(_joint_near())
		hands.outside_stand = Vector2(Ship.LINE_AT.x - 64.0, 0.0)
	else:
		hands.outside_mend = Vector2.INF
		hands.outside_stand = Vector2.INF


func _on_mended_outside() -> void:
	if _joint_near() >= 0:
		_mend_joint(_joint_near())
		return
	var key: String = _raft_job()
	if key == "" or not Jobs.job(key).has("patches"):
		return
	flight.patched += 1
	var left: int = int(Jobs.job(key)["patches"]) - flight.patched
	if left > 0:
		hud.say("That's one patch on. %s more to go." % ("One" if left == 1 else str(left)), 4.0, "done")
		return
	_point_at_keel()
	_at_raft()


## What the Holloways add for taking your whole tank.
const HOLLOWAY_SORRY := 15


## What the key does at the bow beside a raft: hands over what you promised them, or opens the trade.
func _at_raft() -> void:
	if _raft < 0:
		return
	if _post_here() != "":
		_hand_over_post()
		return
	var key: String = _raft_job()
	if key == "":
		_show_market(String(OpenSky.RAFTS[_raft]["key"]))
		return
	var short: String = Jobs.missing(flight, key)
	if short != "":
		if key != "holloway_heat" or not start_talk("bess_short"):
			hud.no("You need %s" % short)
		return
	var soup: bool = Jobs.job(key).get("carry", "") == "soup"
	if soup:
		hud.say(["They had the lid off before you'd let go of the pot, and it was still steaming.", "It's only warm, but they've put it straight on the stove and they're getting the bowls out.",
			"It's stone cold. They've put it on the stove, and they say they've had worse."][Jobs.soup_is(flight)], 8.0, "done")
	Jobs.hand_in(flight, key)
	if key == "holloway_heat":
		# Tam leaves the valve open and has the lot. This is where you find out what an empty tank does, with Josie
		# on the radio to talk you down to the heat at the bottom.
		flight.tank = 0.0
		flight.money += HOLLOWAY_SORRY
	_sounds.play("clunk", 0.6, 0.9)
	_fx.poof(Vector2(Ship.LINE_AT.x, -40.0))
	if not soup:
		hud.end_talk()
		if key == "holloway_heat":
			# Josie comes on as soon as Bess has finished saying sorry.
			_say_then("bess_thanks", func() -> void: start_talk("josie_sinking"))
		else:
			start_talk("tam_tale" if key == "tams_keel" else "bess_thanks")
	hud.job_handed_in.emit(key)
	hands.raft_trade = _raft_word()


func _step_talks(dt: float) -> void:
	_step_people()
	_step_parents(dt)
	_step_family(dt)
	_step_chapters()
	_step_glooms(dt)
	_step_passers(dt)
	_step_rider()
	_step_radio()
	if hud.dialogue.is_empty():
		_talk_gap = maxf(0.0, _talk_gap - dt)
	elif not hud.dialogue["radio"] and player.global_position.distance_to(_talk_from) > TALK_FAR:
		# You've walked off, so they leave it there. It's all on their card.
		hud.end_talk()
	elif not hud.dialogue["radio"] and hud.dialogue["who"] in ["bess", "tam"] and _raft < 0:
		hud.end_talk()


func _connect_player() -> void:
	player.stepped.connect(func() -> void: _sounds.play("step", 0.22))
	player.jumped.connect(func() -> void: _sounds.play("step", 0.3, 0.8))
	player.landed.connect(func(speed: float) -> void:
		_sounds.play("knock", clampf(speed / 1500.0, 0.1, 0.5), 0.8)
		_fx.dust(player.feet(), 5, 0.7))
	player.bonked.connect(func() -> void:
		_sounds.play("knock", 0.7, 1.4)
		_fx.splinters(player.position, 4, Color("fff1a8"))
		_bump(0.35))
	player.grabbed.connect(func(_c: Crate) -> void: _sounds.play("knock", 0.25, 1.5))
	player.climbed_on.connect(func() -> void: _sounds.play("knock", 0.2, 1.6))
	player.tie_started.connect(func() -> void: _sounds.play("rope", 0.35))
	player.tied_down.connect(func(c: Crate) -> void:
		_sounds.play("rope", 0.6, 1.3)
		_sounds.play("clunk", 0.6, 1.5)
		_fx.dust(c.position + Vector2(0, c.size.y * 0.5), 7, 0.8))
	player.untied.connect(func(_c: Crate) -> void: _sounds.play("unrope", 0.5))
	player.line_caught.connect(func() -> void:
		_sounds.play("rope", 0.6, 0.7)
		_bump(0.3))
	player.hauled_in.connect(func() -> void: hud.say("Got you! That's what the line's for.", 2.2, "chat"))


func _set_gravity(dir: Vector2) -> void:
	var space: RID = get_world_2d().space
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR, dir)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, T.GRAVITY)


func _bump(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)


# --- What the player's holding ---

func _use_things(dt: float) -> void:
	hands.next_seen = next_seen
	hands.step(dt, choice != "")
	if at_wheel and choice == "":
		if hands.steering.y > 0.15 and flight.tank < 0.05:
			_tell("no_heat", "The tank's empty, so the balloons get nothing.", 4.0, "chat")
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
	# The proof of concept ended its one trip here with a card about which way you went. The game doesn't ask any
	# more (Steve, 2026-12-09). Only the four old trip checks still end their trips this way.
	if not checking:
		return
	if not next_seen or choice != "" or _carried_on or World.index != 0:
		return
	if absf(sideways) > 0.15 or absf(up) > 0.15:
		_steered = true
	if not _steered:
		return
	var way: float = signf(World.next_at().x - flight.x)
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
	hud.say("You're heading for the new wreck." if what == "go" else "You're diving for more heat first.", 4.0, "done")


func _step_ending(dt: float) -> void:
	if choice == "" or hud.is_ended() or _ending_shown:
		return
	_choice_time += dt
	if _choice_time < 4.0:
		return
	var lines: Array[String] = []
	var title: String = "You headed for the new wreck" if choice == "go" else "You dived for more heat first"
	var enough: bool = flight.reach(World.next_at().x) > World.next_at().y
	if choice == "go":
		lines.append("You've got enough heat to get there." if enough else "You don't have enough heat yet, so you'll have to find more on the way.")
	else:
		lines.append("You already had enough to get there, and now you'll have some to spare." if enough else "You needed more heat to get there, and now you'll have a better chance.")
	lines.append("Its strongbox should have something for the blueprints at the forge.")
	lines.append(_boiler_words())
	lines.append(_pipe_words())
	if flight.room_built:
		lines.append("You built a store room from the wreck's plans.")
	if breaks == 0:
		lines.append("The storm didn't break anything.")
	elif flight.how_many_broken() > 0:
		lines.append("The storm did some damage, and you're limping along.")
	elif hands.replaced > 0:
		lines.append("The storm did some damage, and you made repair parts to fix it all.")
	if not lost.is_empty():
		lines.append("The %s went overboard." % _list(lost))
	hud.show_end(title, lines)


func _list(words: Array[String]) -> String:
	if words.size() == 1:
		return words[0]
	return ", ".join(words.slice(0, -1)) + " and " + words[-1]


# --- Every step ---

func _physics_process(dt: float) -> void:
	if hud.is_ended() and hud.end_carries_on and hud.end_age() > 1.2 and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("grab")):
		hud.close_end()
	if checking and Input.is_action_just_pressed("restart"):
		restart()
		return
	_lean_was = flight.lean
	_hook_was = winch.hook()
	_trolley_was = winch.at
	if not scene.on:
		_use_things(dt)
	_weigh_cargo()
	if not scene.holds:
		flight.step(dt)
	_step_dock(dt)
	var down: Vector2 = Vector2.DOWN.rotated(-flight.lean)
	_set_gravity(down)
	_fx.gravity_dir = down
	player.gravity_dir = down
	player.step(dt)
	_step_air(dt)
	var moving: float = 0.0
	var rattle: float = 0.0
	for c: Crate in crates:
		c.step(dt, down)
		if c.gone() or c.tied or c.carried:
			continue
		if c.trembling():
			rattle = maxf(rattle, 0.4 + 0.6 * c.strain)
			_tell("slip", "The cargo's slipping! Tie it down if you can get to it.", 4.0, "danger")
		var fast: float = c.linear_velocity.length()
		if c.supported:
			moving += clampf((fast - 15.0) / 300.0, 0.0, 1.0) * sqrt(c.mass)
		_check_overboard(c, down)
	_sounds.set_loop("scrape", minf(0.5, moving * 0.3), 0.75 + minf(0.5, moving * 0.25))
	_sounds.set_loop("rattle", maxf(rattle * 0.22, maxf(flight.rough * 0.3, flight.buffet * 0.12)))
	var storm: float = minf(1.0, flight.in_storm() * 1.8) * (1.0 - flight.storm.hush)
	if _night != null and absf(flight.x - Night.AT_X) < 200.0:
		storm = maxf(storm, _night.fury())
	music.choose(on_wreck(), flight.in_storm())
	var rushing: float = Vector2(flight.speed, flight.climb_speed).length()
	_sounds.set_loop("wind", 0.08 + storm * 0.4 + rushing * 0.02 + flight.rough * 0.3, 0.8 + storm * 0.3 + rushing * 0.03)
	_sounds.set_loop("roll", maxf(storm * 0.16 + flight.rough * 0.4, scene.roar * 0.8), 0.6)
	var flowing: float = absf(flight.flow_left) + absf(flight.flow_right) + flight.flow_workshop + flight.flow_scoop * 2.0
	for leak: float in flight.leaks:
		flowing += leak * 3.0
	_sounds.set_loop("flow", maxf(minf(0.2, (flowing + flight.flow_vent * 2.0) * 0.016), scene.roar * 0.45), 0.5)
	_step_story(dt)
	_step_mood(dt, storm)
	_step_ending(dt)
	_step_voyage(dt)


func _weigh_cargo() -> void:
	var moment: float = -_level_moment
	var now: float = flight.stores.weight()
	for c: Crate in crates:
		# The ship is trimmed for its starting cargo. If a crate goes overboard, it's lighter and the trim is reset.
		# Once a crate's opened, its weight is in the stores, in the middle. A swinging crate rocks the ship more.
		if c.unpacked:
			continue
		# What stands on the wreck is the wreck's to carry, not yours.
		if docked and c.position.x > Ship.DECK_RIGHT + 150.0 and not c.hung:
			continue
		var off: bool = c.lost or c.over_edge
		if not off:
			moment += c.mass * c.position.x * (T.HOOK_WEIGHT if c.hung else 1.0)
			now += c.mass
		elif not c.is_salvage():
			moment += c.mass * c.trim_x
	if flight.room_built:
		now += T.ROOM_WEIGHT
		moment += T.ROOM_WEIGHT * flight.room_at.x
	if not player.overboard and not on_wreck():
		moment += player.position.x * T.PLAYER_WEIGHT
	flight.cargo_moment = moment
	flight.cargo_lost = _start_weight - now
	# The ship is trimmed for its first tank, so only the difference tips it.
	var first: Dictionary = T.TANKS[T.START_TANK_KIND]
	flight.tank_moment = (flight.tank_weight() - first["weight"] - first["gas_weight"] * T.START_TANK) * Ship.TANK_AT.x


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
		if c.kind == Crate.Kind.SHIP_PLANS and World.open:
			# Not now: this runs while the crates are being gone through.
			_plans_drift_back.call_deferred(c)
		elif choice == "":
			hud.say("There go the %s, over the side." % Crate.NAMES[c.kind], 3.0)


## Short messages when something changes. They say what happened, not what to do next.
func _step_story(dt: float) -> void:
	# Static: sparks climb the rigging as the charge builds, faster as it nears a strike.
	hud.charge = flight.charge
	_crackle -= get_process_delta_time()
	if flight.charge > 0.25 and _crackle <= 0.0:
		_crackle = lerpf(0.5, 0.07, flight.charge)
		var where: Vector2 = Vector2(randf_range(Ship.DECK_LEFT, Ship.DECK_RIGHT), randf_range(-320.0, -40.0))
		_fx.dust(where, 2, 0.5 + flight.charge, Color("cfd8ff"))
		if flight.charge > 0.6:
			_sounds.play("click", 0.25 + 0.3 * flight.charge, randf_range(1.6, 2.4))
	if flight.charge > 0.3 and flight.shelter == Vector2.INF:
		if _static_wait <= 0.0:
			_static_wait = T.MATE_STATIC
			_piped.erase("static")
			_pipe_up("static", "Lightning's about to hit us! Get away from that dark cloud!", true)
		_tell("static", "My antenna's tingling. Lightning's about to hit us, so get away from that dark cloud!", 7.0, "danger")
	_step_ice(dt)
	for hit: Dictionary in flight.just_struck:
		if String(hit["kind"]) == "city":
			_needle_struck(hit["from"])
			continue
		_view.strike(hit["from"])
		hud.flash = 1.0
		_sounds.play("thunder", 1.0, 1.3)
		_sounds.play("boom", 1.0, 1.6)
		match String(hit["kind"]):
			"battery":
				_bump(0.3)
				_fx.sparkle(Vector2(0, -200), 18)
				hud.say("The storm battery caught that one! %d more heat in the tank." % int(hit["heat"]), 4.0)
			"rod":
				_bump(0.3)
				_fx.sparkle(Vector2(0, -200), 10)
				hud.say("That one hit the lightning rod, and no harm done.", 3.5, "chat")
			_:
				_bump(1.0)
				_fx.splinters(Vector2(0, -160), 16, Color("dfe6ff"))
				hud.alert("We've been struck! That knocked %d heat out of the tank." % int(T.STRIKE_HEAT), 5.0)
				_tell("struck", "It comes out of those dark knots of cloud. A lightning rod would stop it hurting us, and a storm battery would turn it into heat.", 8.0, "chat")
	flight.just_struck.clear()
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
		if flight.parts.has(Flight.State.BROKEN):
			_pipe_up("broken", "Something's broken. Hold %s by my lamp to mend it." % hud.word_for("mend"))
		_tell("broken", "It's where my lamp's pointing. Hold %s beside it to mend it." % hud.word_for("mend"), 6.0, "news")
	if flight.scoop_knocked:
		flight.scoop_knocked = false
		_sounds.play("clang", 0.7, 1.5)
		hud.alert("The scoop's been knocked shut! Reel it all the way in, then lower it again.", 4.5)
	var hit: bool = flight.rough > 0.02
	if hit and not _was_rough:
		_sounds.play("boom", 0.5 + 0.4 * flight.rough, 0.7)
		_bump(0.5)
		_tell("rough", "This is rough air. Stay in it and something will break.", 5.0, "danger")
	_was_rough = hit
	if hit:
		_bump(flight.rough * dt * 4.0)
	else:
		_bump(flight.buffet * dt * 0.9)
	if flight.flow_scoop > 0.1:
		_tell("gathering", "There, that's a hot current. Follow it and the tank fills up.", 4.5, "chat")
		gathered = true
	elif flight.scoop_out >= 1.0 and not flight.scoop_shut and not gathered and flight.height > T.STORM_TOP:
		_tell("too_high", "There's no hot air up here. It's all down in the storm.", 5.0, "chat")
	if flight.flow_vent > 0.05 and flight.tank > flight.tank_holds() - 0.5:
		_tell("vent", "The tank's full, so the rest is blowing out of the vent.", 4.5, "chat")
	if flight.flow_scoop < 0.01 and boiler_on_wreck() and gathered and flight.reach(World.at().x) > World.at().y + 2.0:
		_tell("enough", "That's enough heat to reach the wreck.", 5.5, "news")
	if boiler_on_wreck() and StormView.boiler_spot(flight).length() < 1900.0:
		_tell("wreck", "There she is! Stop beside her and throw the line from the bow.", 6.0, "news")
	if flight.tank < 0.05 and absf(flight.set_speed) > 0.1:
		_tell("no_power", "The tank's empty, so the propeller's stopped and we're coasting.", 4.5, "news")
	if (at_wheel and flight.height > T.STORM_TOP + 4.0 and absf(flight.set_speed) > 0.5
			and flight.parts.has(Flight.State.BROKEN) and absf(beacon_place().x - flight.x) > 110.0):
		_tell("time", "She'll keep going without you, so there's time to mend things.", 5.5, "chat")
	if flight.tank < 0.05 and flight.in_storm() > 0.05 and flight.flow_scoop < 0.01:
		_tell("floor", "We're out of heat. There's always some right at the bottom, in the glowing clouds.", 6.0, "news")
	if absf(rad_to_deg(flight.lean)) > 8.0 and flight.rough <= 0.0 and flight.boiler_built:
		_tell("level", "We're tipping. Turn up the burner on the low side.", 6.0, "chat")
	if flight.tank < 8.0 and flight.flow_scoop_pipe > 0.05 and flight.flow_propeller > flight.flow_scoop_pipe:
		_tell("hungry", "The propeller's burning heat faster than we're finding it.", 6.0, "chat")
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
		_fx.splinters(flight.boiler_at + Vector2(0, -35), 16, Color("ffe9a0"))
		if not next_seen:
			if flight.tank > 0.5:
				hud.say("The boiler's alight. She'll be warmer now, and quicker.", 5.0)
			else:
				hud.say("The boiler's connected, so it only wants some heat in the tank.", 5.0)
	_was_connected = on
	_connected_for = _connected_for + dt if on else 0.0
	if on and next_seen and _connected_for > 18.0 and not flight.pipes.pieces.any(func(p: Pipes.Piece) -> bool: return p.valve):
		_tell("boiler_valve", "The boiler burns a little heat all the time. Shut its valve if we run short.", 7.0, "chat")
	if on and not next_seen and World.index == 0 and (flight.warmth >= flight.boiler_helps() * 0.8 or _connected_for > T.WARM_UP + 3.0):
		next_seen = true
		_reveal = 9.0
		_sounds.play("bell", 0.7, 1.2)
		hud.say("There's another wreck up ahead, and I've put her on the dial.", 8.0)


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
	if flight.warmth > 0.3:
		_steam_wait -= dt
		if _steam_wait <= 0.0:
			_steam_wait = 0.22
			_fx.steam(flight.boiler_at + Vector2(14, -Ship.BOILER_SIZE.y - 14.0))
	if choice == "" and not World.ended and (boiler_on_wreck() or next_seen or not World.is_wreck()):
		_ping_wait -= dt
		if _ping_wait <= 0.0:
			var strong: float = beacon_strength()
			_ping_wait = lerpf(4.5, 1.2, strong)
			# The beacon used to ping here, a thin high tone every few seconds. It only shows on the scope now.


func beacon_place() -> Vector2:
	return World.next_at() if next_seen else World.at()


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


# --- Under the fire ---

var _chime_wait: float = 0.0
var _gem_wait: float = 0.0
var _full_told: bool = false

## Fire ice knocks on her hull as it comes down on it, and what the scoop catches goes in the hold.
func _step_ice(dt: float) -> void:
	_chime_wait -= dt * (0.4 + flight.hail)
	if flight.hail > 0.05 and _chime_wait <= 0.0:
		_chime_wait = randf_range(0.08, 0.3)
		_sounds.play("knock", 0.2 + 0.3 * flight.hail, randf_range(0.8, 1.4))
		_fx.dust(Vector2(randf_range(Ship.DECK_LEFT, Ship.DECK_RIGHT), randf_range(-60.0, 0.0)), 3, 0.7, Color("a8d8c8"))
		_bump(0.08 * flight.hail)
	_step_gems(dt)
	if flight.may_sink and flight.sinker <= 0.0 and at_wheel and flight.climb_speed > -1.0:
		_tell("may_sink", "This is as low as she'll float. Press down again and the weight will pull us on through the fire.", 7.0, "chat")
	if flight.just_caught == 0:
		return
	var room: float = float(preload("res://stores.gd").BULK["fire_ice"])
	var n: int = flight.just_caught
	flight.just_caught = 0
	if not World.open or not hold_fits(room * n):
		if not _full_told:
			_full_told = true
			hud.say("The hold's full, so the fire ice is bouncing straight back out of the scoop.", 5.0)
		return
	_full_told = false
	flight.stores.add("fire_ice", n)
	_sounds.play("clink", 0.6, 0.7)
	_tell("fire_ice", "We've caught a lump! Pell will buy it, or you can burn it from the hold when the tank's low. It's the only heat down here.", 8.0, "news")


## The notes the diamonds ring on her hull, as how much higher than the lowest. They all go together.
const GEM_NOTES: Array[float] = [0.5, 0.5625, 0.625, 0.75, 0.8333, 1.0, 1.125, 1.25]

## The core's diamonds ring on her hull, and the scoop catches them like it catches fire ice.
func _step_gems(dt: float) -> void:
	_gem_wait -= dt
	if flight.ringing > 0.05 and _gem_wait <= 0.0:
		_gem_wait = randf_range(0.12, 0.75) / flight.ringing
		_sounds.play("chime", 0.10 + 0.16 * randf() * flight.ringing, GEM_NOTES[randi() % GEM_NOTES.size()], true)
		_fx.dust(Vector2(randf_range(Ship.DECK_LEFT, Ship.DECK_RIGHT), randf_range(-20.0, 0.0)), 2, 0.5, Color("9cc4ee"))
	if flight.just_gems == 0:
		return
	var n: int = flight.just_gems
	flight.just_gems = 0
	if not World.open or not hold_fits(float(preload("res://stores.gd").BULK["diamond"]) * n):
		return
	flight.stores.add("diamond", n)
	_sounds.play("clink", 0.4, 1.3)
	# They keep on coming, so the stores are only shown now and then, and never while you're looking round the Horizon.
	var have: int = flight.stores.count["diamond"]
	if on_wreck() or (have > n and have / 10 == (have - n) / 10):
		_stores_was = flight.stores.describe()


# --- What you see ---

func _process(dt: float) -> void:
	_t += dt
	_shake = maxf(0.0, _shake - dt * 2.2)
	var part: float = Engine.get_physics_interpolation_fraction()
	var lean_now: float = lerpf(_lean_was, flight.lean, part)
	var shown: float = 0.0 if steady else lean_now
	# Where the view is in the sky. It's where the ship is, but for a scene that climbs a city or drifts along with one.
	var high: float = flight.height + scene.up()
	var along: float = flight.x + scene.slide
	var storm: float = minf(1.0, (scene.in_storm() if scene.aloft else scene.storm_at(high) if scene.climbs else flight.in_storm()) * 1.8)
	ship.lean = lean_now
	ship.at_wheel = at_wheel
	ship.hook_at = _hook_was.lerp(winch.hook(), part)
	ship.hook_from = _trolley_was.lerp(winch.at, part)
	ship.home_glow = move_toward(ship.home_glow, flight.warmth, dt / 2.5)
	_update_mouse()
	_update_held()
	_view.rotation = -lean_now
	_view.next_seen = move_toward(_view.next_seen, 1.0 if next_seen else 0.0, dt)
	var wreck_near: bool = boiler_on_wreck() and not grappled and StormView.boiler_spot(flight).length() < 1900.0
	_view.show_winch_reach = move_toward(_view.show_winch_reach, 1.0 if wreck_near else 0.0, dt * 2.0)
	_view.wreck_ready = boiler_on_wreck() and not grappled and hands.wreck_in_reach()
	_update_warnings()
	_move_camera(dt, shown, storm)
	_drift += dt * 14.0
	var in_the_way: bool = at_wheel or choice != "" or storm > 0.0 or flight.scoop_out > 0.05
	_cover = move_toward(_cover, 0.0 if in_the_way else 1.0, dt * 1.5)
	var flash: float = _flash * _flash * (0.25 if steady else 0.6)
	var under: float = Planet.under(flight.height)
	_dark.color = Color.WHITE.lerp(Color(0.62, 0.6, 0.78), storm).lerp(Color(0.56, 0.62, 0.84), under).lerp(Color.WHITE, flash * 0.4)
	_weather.under = under
	var parts: bool = flight.storm.stretches
	_weather.rain = flight.storm.sky("rain", flight.x)
	_weather.snow = float(Planet.sky("snow", flight.x)) if parts else 0.0
	_weather.thunder = flight.storm.sky("strike", flight.x)
	_sky.tint = Planet.sky("tint", flight.x) if parts else Color.WHITE
	_sky.tint_deep = float(Planet.sky("deep", flight.x)) if parts else 0.0
	_sky.tint_glow = float(Planet.sky("glow", flight.x)) if parts else 1.0
	# Down in the storm the light on the ship takes a little of it too.
	_dark.color *= Color.WHITE.lerp(_sky.tint, _sky.tint_deep * 0.6 * storm * (1.0 - under))
	_weather.storm = storm * 0.8
	_weather.deep = clampf((T.FLOOR_TOP + 14.0 - flight.height) / 14.0, 0.0, 1.0) * (1.0 - under)
	_weather.rise = flight.climb_speed
	_weather.speed = flight.speed
	_sky.moons_near = Jobs.moons_near(flight) if open_sky else 0.0
	if _night != null:
		var gone: float = flight.storm.hush
		var fury: float = _night.fury() * clampf(1.0 - absf(flight.x - Night.AT_X) / 200.0, 0.0, 1.0)
		_sky.moons_near = 0.95 if _night.stage == "far" else 1.0
		_weather.storm = maxf(_weather.storm, fury) * (1.0 - gone)
		_weather.thunder = lerpf(_weather.thunder, 5.0, fury) * (1.0 - gone)
		_weather.rain = maxf(_weather.rain, fury * 1.5) * (1.0 - gone)
		_weather.snow *= 1.0 - gone
		var lit: float = Planet.core(flight.height)
		_sky.tint = _sky.tint.lerp(Color(1.0, 0.93, 0.82), lit)
		_sky.tint_deep = lerpf(_sky.tint_deep, 0.85, lit)
		_sky.tint_glow = lerpf(_sky.tint_glow, 9.0, lit)
		storm *= 1.0 - lit
		_dark.color = _dark.color.lerp(Color(1.0, 0.97, 0.92), lit)
		under *= 1.0 - lit
	if scene.aloft:
		# Up with the ferry, a long way from your own ship.
		_sky.show_at(dt, scene.fly_x, scene.fly_h, Vector2.ZERO, scene.sky_zoom(), shown, lean_now, flash, steady)
		scene.match_sky(_sky)
	else:
		_sky.show_at(dt, along, high, Vector2(_look.x, 0.0) if scene.climbs else _look, _zoom, shown, lean_now, flash, steady)
	var holder: Node2D = _front.get_parent()
	holder.position = get_viewport_rect().size * 0.5
	holder.rotation = shown - lean_now
	holder.scale = Vector2.ONE * sqrt(_zoom / T.ZOOM_HOME)
	var mat: ShaderMaterial = _front.material
	mat.set_shader_parameter("drift", Vector2(_drift + along * T.UNIT * 0.7, 0) + _look)
	mat.set_shader_parameter("lift", (high - T.START_HEIGHT) * 8.0)
	# The storm's fog stays up in the storm. Under the fire the air's clearer.
	mat.set_shader_parameter("storm", storm * (1.0 - 0.85 * under))
	mat.set_shader_parameter("cover", _cover)
	mat.set_shader_parameter("flash", flash)
	if scene.aloft:
		holder.scale = Vector2.ONE * sqrt(scene.sky_zoom() / T.ZOOM_HOME)
		mat.set_shader_parameter("drift", Vector2(_drift + scene.fly_x * T.UNIT * 0.7, 0))
		mat.set_shader_parameter("lift", (scene.fly_h - T.START_HEIGHT) * 8.0)
	mat.set_shader_parameter("tint", Vector3(_sky.tint.r, _sky.tint.g, _sky.tint.b))
	mat.set_shader_parameter("tint_deep", _sky.tint_deep * (1.0 - under))
	mat.set_shader_parameter("tint_glow", _sky.tint_glow)
	holder.modulate = Color(Color(1, 1, 1).lerp(Color(0.5, 0.62, 0.95), under))
	_update_hud()
	_update_prompts()
	_update_mate(dt)


# --- The little robot: it keeps you company, says what matters, and shows you where things are (mate.gd) ---

const Mate := preload("res://mate.gd")
var mate: Mate
## The short scenes: the opening, your first hot current and wreck, and the first time at each of the other cities.
const Cutscene := preload("res://cutscene.gd")
var scene: Cutscene
## The warnings he's given, until each can be given again, and how long before he can warn you of lightning again.
var _piped: Dictionary[String, bool] = {}
var _static_wait: float = 0.0


## The checks play without them, unless they ask.
var scenes_in_checks: bool = false
var guide_in_checks: bool = false


## Plays a scene the first time there's a reason to. Returns whether it did.
func _play_once(which: String) -> bool:
	if not World.open or checking and not scenes_in_checks or scene.on or _told.has("scene_" + which):
		return false
	_told["scene_" + which] = true
	var steering: bool = at_wheel
	scene.play(which)
	if steering:
		_back_to_wheel()
	return true


## You had the wheel when the scene started, so you've still got it afterwards.
func _back_to_wheel() -> void:
	if scene.on:
		await scene.over
	for t: Hands.Thing in hands.things(true):
		if t.key == "wheel" and hands.held == null and hands.near(t.stand):
			hands._grab(t)


## A voyage from before there were scenes and hints: whatever you've done already isn't shown to you as if it were new.
func _guided_already() -> void:
	if _told.has("guide_on"):
		return
	_told["guide_on"] = true
	if Jobs.first_flight(flight):
		return
	for key: String in ["scene_current", "scene_wreck", "guide_across", "guide_air", "guide_heat"]:
		_told[key] = true
	for t: Hands.Thing in hands.things(true):
		_told["guide_" + Guide.kind_of(self, t)] = true
	for key: String in Chapters.JOBS:
		if Jobs.state(flight, key) != Jobs.NEW:
			_told["scene_" + String(Chapters.JOBS[key]["town"])] = true
	if _told.has("elsewhere_been"):
		_told["scene_elsewhere"] = true


# --- P4.RR.0T showing you how, and answering when you ask (guide.gd) ---

const Guide := preload("res://guide.gd")
## He says it this long after there's a reason to, and again after this long if you still haven't. After that his lamp's enough.
const HINT_AFTER := 1.4
const HINT_AGAIN := 20.0
const HINT_TIMES := 3
var _hint: Dictionary = {}
var _hint_age: float = 0.0
var _hint_times: int = 0
## What he's pointing at because you asked, and for how long.
var _asked_at: Vector2 = Vector2.INF
var _asked_left: float = 0.0


func _step_guide(dt: float) -> void:
	_asked_left = maxf(0.0, _asked_left - dt)
	var now: Dictionary = {}
	if World.open and settings.hints and (not checking or guide_in_checks) and not scene.on and choice == "" and hud.dialogue.is_empty() and not hud.is_menu_open() and not player.overboard and not player.hauling:
		now = Guide.hint(self)
	# Using a thing is all it takes, whether he'd got round to showing you or not.
	if hands.held != null and Guide.THINGS.has(Guide.kind_of(self, hands.held)):
		_told["guide_" + Guide.kind_of(self, hands.held)] = true
	if now.get("key", "") != _hint.get("key", ""):
		if not _hint.is_empty():
			hud.hush_robot(_hint["text"])
			if _hint_times > 0 and hud.dialogue.is_empty() and not hud.is_menu_open():
				_told["guide_" + String(_hint["key"])] = true
		_hint_age = 0.0
		_hint_times = 0
	_hint = now
	if now.is_empty():
		return
	_hint_age += dt
	if _hint_times < HINT_TIMES and _hint_age > HINT_AFTER + HINT_AGAIN * _hint_times and not hud.is_talking():
		_hint_times += 1
		hud.robot_shows(now["text"])
	elif _hint_times > 0 and now["key"] in ["ask", "across"] and not hud.is_talking():
		# There's nothing to do about these, so once is enough.
		_told["guide_" + String(now["key"])] = true


## You asked him what to do.
func _on_robot_asked() -> void:
	if not World.open or scene.on or choice != "":
		return
	var a: Dictionary = Guide.answer(self)
	hud.robot_shows(a["text"])
	_asked_at = a["at"]
	_asked_left = 8.0
	_told["guide_ask"] = true


func _update_mate(dt: float) -> void:
	# He never leaves the ship. When you do, he waits by the bow and watches you.
	var off: bool = player.position.x > Ship.DECK_RIGHT - 10.0 or player.overboard or player.hauling
	hud.away = off
	mate.you = Vector2(Ship.DECK_RIGHT - 20.0, -28.0) if off else player.shown_position()
	mate.facing = 1.0 if off else player.facing
	mate.low_ceiling = player.in_hold and not off
	mate.look = 1.0 if off else (signf(beacon_place().x - flight.x) if at_wheel and World.target >= 0 else 0.0)
	_step_guide(dt)
	mate.show_at = Vector2.INF if at_city or choice != "" else nearest_broken()
	if mate.show_at == Vector2.INF and choice == "" and not scene.on:
		mate.show_at = _asked_at if _asked_left > 0.0 else _hint.get("at", Vector2.INF)
	mate.talking = hud.is_talking()
	hud.mate_at = _screen(mate.position)
	_static_wait = maxf(0.0, _static_wait - dt)
	if not scene.on:
		_step_talks(dt)
		_step_wind()
	# Filling the oxygen tank again means he can warn you the next time it runs low.
	if flight.air_tank > flight.air_holds() * 0.5:
		_piped.erase("oxygen")


## P4.RR.0T says something out loud, once for each key. These and what's in guide.gd are the only things he says (agreed with Steve,
## 2026-12-13): something's broken, lightning, oxygen low, heat to get home, your mask, and a starved burner.
func _pipe_up(key: String, text: String, danger: bool = false) -> void:
	if not _piped.has(key) and not _told.has("piped_" + key) and choice == "" and hud.robot(text, danger):
		if danger:
			_piped[key] = true
		else:
			# The lessons are once a voyage, so they go in the save.
			_told["piped_" + key] = true


## What he wants you to see: the nearest thing on her that's broken.
func nearest_broken() -> Vector2:
	var best: Vector2 = Vector2.INF
	for p: int in flight.parts.size():
		if flight.broken(p):
			var at: Vector2 = ship.part_point(p)
			if best == Vector2.INF or at.distance_to(player.position) < best.distance_to(player.position):
				best = at
	return best


## Shows what's lit up, and what's happening to whatever's being held.
func _update_held() -> void:
	var t: Hands.Thing = hands.held
	if t == null:
		t = hands.pressing if hands.pressing != null else hands.target
	ship.is_held = t != null
	ship.lit = {}
	# Whatever you're using, or is highlighted for the use key, turns teal. Only one thing at a time.
	ship.using = ""
	ship.using_piece = null
	# Stand by a valve or a burner's crank, or work one, and the pipe it controls lights up all the way to what it feeds.
	ship.trace = Ship.TRACES.get(t.key, -1) if t != null and choice == "" else -1
	var in_use: Crate = null
	# Only what you're actually holding or working is marked. Something merely in reach has its key above it and nothing else.
	if t != null and choice == "" and hands.held != null:
		in_use = t.crate
		if t.key == "menu":
			ship.using = {"forge": "bench", "stores": "stores"}.get(t.menu, "")
		else:
			ship.using = t.key
			ship.using_piece = t.piece
	for c: Crate in crates:
		if c.in_use != (c == in_use):
			c.in_use = c == in_use
			c.queue_redraw()
	if t != null and choice == "" and not hands.is_building() and t.menu != "build":
		ship.lit = {"at": t.at, "size": t.size, "turn": t.turn}
		if t.crate != null:
			ship.lit = {"at": t.crate.position, "size": t.size, "turn": t.crate.rotation}
	ship.outline = {}
	ship.pipe_aim = {}
	ship.pipe_starts.clear()
	ship.pipe_held_by = Vector2.INF
	if hands.is_holding("place") and not hands.place_spot.is_empty():
		var size: Vector2 = Ship.BOILER_SIZE if hands.placing == "boiler" else T.ROOM_SIZE
		ship.outline = {"rect": Place.box(hands.place_spot["feet"], size), "fits": hands.place_spot["why"] == Place.OK,
			"tip": hands.place_spot["tip"]}
	if hands.is_holding("fit_valve") and hands.valve_on != null:
		var mid: Vector2 = (Pipes.at(hands.valve_on.a) + Pipes.at(hands.valve_on.b)) * 0.5
		ship.outline = {"rect": Rect2(mid - Vector2(24, 24), Vector2(48, 48)), "fits": true}
	if hands.is_holding("mend") and hands.mending >= 0:
		ship.outline = {"rect": Rect2(ship.part_point(hands.mending) - Vector2(30, 30), Vector2(60, 60)), "fits": true}
	if hands.is_holding("pipe"):
		if hands.has_end:
			ship.pipe_aim = {"end": Pipes.at(hands.pipe_end)}
			var next: Dictionary = hands.pipe_next()
			if not next.is_empty():
				ship.pipe_aim["next"] = Pipes.at(next["next"])
				ship.pipe_aim["fits"] = next["why"] == ""
				ship.pipe_aim["take"] = next["take"]
			ship.pipe_held_by = player.shown_position() + Vector2(14.0 * player.facing, -6.0)
		else:
			for s: Dictionary in hands.starts:
				ship.pipe_starts.append(s["at"])
	ship.hook_lit = {}
	if hands.is_holding("winch") and winch.can_hook != null:
		var l: Winch.Load = winch.can_hook
		ship.hook_lit = {"at": l.at + Vector2(0, l.box.y * 0.5).rotated(l.turn), "size": l.box, "turn": l.turn}


## At the wheel, you see a lot more sky, and more of it ahead of you. Walking around, the ship's closer.
func _move_camera(dt: float, shown: float, storm: float) -> void:
	if scene.on:
		_zoom = scene.zoom
		_look = scene.look
		_camera.zoom = Vector2(_zoom, _zoom)
		_camera.position = _look.rotated(-shown)
		_camera.rotation = -shown
		_camera.force_update_scroll()
		return
	if at_wheel:
		var push: float = Input.get_axis("zoom_out", "zoom_in")
		if push != 0.0:
			_change_zoom(push * T.ZOOM_HOLD * dt)
	var want_zoom: float = T.ZOOM_HOME
	# Walking about a city, the view stays with you, whatever the weather's doing to the ship.
	var ashore: bool = at_city and docked and player.position.x > Ship.DECK_RIGHT
	if at_wheel or choice != "":
		want_zoom = T.ZOOM_WHEEL * wheel_zoom
	elif not ashore and (storm > 0.02 or flight.scoop_out > 0.05 or _view.show_winch_reach > 0.0 or winch.at.x > Ship.BEAM_END or not hud.warnings.is_empty()
			or player.overboard or player.hauling):
		want_zoom = T.ZOOM_WATCH
	if hands.is_holding("winch") and choice == "":
		want_zoom = T.ZOOM_WATCH
	if on_wreck():
		want_zoom = T.ZOOM_HOME * 0.85
	_reveal = maxf(0.0, _reveal - dt)
	if _reveal > 0.0 and not at_wheel and choice == "":
		want_zoom = T.ZOOM_WATCH * 0.8
	if zoom_fixed > 0.0:
		want_zoom = zoom_fixed
	_zoom_quick = maxf(0.0, _zoom_quick - dt)
	_zoom = lerpf(_zoom, want_zoom, 1.0 - exp(-(T.ZOOM_QUICK if _zoom_quick > 0.0 else T.ZOOM_SPEED) * dt))
	_camera.zoom = Vector2(_zoom, _zoom)
	var at: Vector2 = player.shown_position().rotated(shown)
	# Close in, the view stays on you. Far out, it shows the whole ship and only leans your way.
	var close: float = clampf((_zoom - 0.8) / 0.8, 0.0, 1.0)
	var want: Vector2 = Vector2(Ship.VIEW_REST.x + at.x * T.LOOK_AHEAD, Ship.VIEW_REST.y).lerp(Vector2(at.x, at.y - 50.0), close)
	if on_wreck():
		# Down inside her, the view comes down with you, so what's said on screen isn't over the room you're in.
		want = Vector2(at.x - 60.0, maxf(100.0, at.y) if Ship.in_wreck(player.position) else -90.0)
	elif at_wheel or choice != "":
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
	if look_fixed != Vector2.INF:
		want = look_fixed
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
	# The nearest oxygen pocket, for the scope: how far across and how far up it is from the ship.
	hud.pocket = Vector2.INF
	if Flight.AIR_HOLDS > 0.0:
		var best: float = 160.0
		for k: Storm.Pocket in flight.storm.pockets:
			var to: Vector2 = Vector2(Storm.gap(flight.x, k.x), k.h - flight.height)
			if to.length() < best:
				best = to.length()
				hud.pocket = to
		if best < 34.0 and flight.height < T.STORM_TOP and not checking:
			_tell("oxygen_seen", "See that pale patch in the cloud? That's good air. Pull the lever by the tank over to oxygen and fly the scoop through it, then put it back to heat.", 10.0, "chat")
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
			_tell("warn", "There's rough air ahead, but there's time to go round it.", 4.0, "chat")
	hud.warnings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["seconds"] < b["seconds"])
	if hud.warnings.size() > 2:
		hud.warnings.resize(2)


func _update_hud() -> void:
	hud.at_wheel = at_wheel
	hud.holding = hands.held != null
	hud.fed = player.well_fed
	hud.stores = flight.stores
	hands.refresh_panel()
	hud.next_seen = next_seen
	hud.goal = beacon_place()
	var echo: int = World.side_here()
	var raft_ahead: bool = echo >= 0 and World.SIDES[echo].get("station", false)
	hud.echo = World.SIDES[echo]["at"] if echo >= 0 and next_seen and World.index > 0 and (flight.sonar_built or raft_ahead) else Vector2.INF
	if World.open:
		hud.echo = _random_seen()
	if _jobs_wait > 0.0:
		_jobs_wait -= get_process_delta_time()
		if _jobs_wait <= 0.0 and World.at_station():
			Jobs.where = "raft"
			hud.show_jobs(true, String(World.place()["name"]))
	if _echo_note > 0.0:
		_echo_note -= get_process_delta_time()
		if _echo_note <= 0.0 and raft_ahead:
			hud.say("Somebody is flashing a lamp off the route ahead, a little lower down. It looks like ships moored together, and you could stop beside them.", 8.0)
		elif _echo_note <= 0.0 and echo >= 0:
			hud.say("The sonar has picked up a second, fainter echo from a wreck off the route and lower down. If you want what's aboard, stop beside it.", 8.0)
	hud.going = going
	hud.diving = diving
	hud.cards.clear()
	for p: int in Flight.Part.size():
		if flight.parts[p] == Flight.State.BROKEN:
			hud.cards.append(BROKE[p])
	hud.scope_unlocked = flight.sonar_built
	hud.show_beacon = choice == "" and not World.ended and (boiler_on_wreck() or next_seen or not World.is_wreck())
	if World.open:
		# The beacon's on the wreck you're working, and when there isn't one it points you home.
		hud.show_beacon = choice == "" and flight.draught == 0.0 and not (at_city and docked) and not (docked and World.is_wreck()) and not Horizon.here(World.place()) and (_night == null or World.target != World.NIGHT or _night.stage == "far")
	hud.choosing = next_seen and not _carried_on and World.index == 0
	hud.objective = objective()
	hud.pin = Tech.pin_line(flight) if choice == "" and not hud.is_title() else ""
	var promised: String = Jobs.line(flight)
	if promised != "" and choice == "" and not hud.is_title():
		hud.pin = promised if hud.pin == "" else hud.pin + " " + promised
	var target: Dictionary = World.next_place() if next_seen else World.place()
	hud.beacon_words = "Wreck detected" if checking or World.index == 0 else String(target["name"])
	if World.open:
		hud.beacon_words = _capital(String(target["name"]))
		if promised != "":
			# The logbook already says what you've promised.
			hud.pin = Tech.pin_line(flight) if choice == "" and not hud.is_title() else ""
		hud.purse = [flight.money, flight.debt]
		hud.hold = [hold_used(), hold_space()]
		hands.hold_line = "%s of %s" % [_crates_word(hold_used()), _crates_word(hold_space())]
		hands.hold_left = hold_space() - hold_used()
		_count_aboard()
	hud.beacon_gives = String(World.next_place()["gives"])
	hud.beacon_at = _sky_to_screen(StormView.offset_to(flight, beacon_place()))
	hud.beacon_strength = beacon_strength()


## What each thing you can use is called, for the labels you see while holding Alt.
const THING_NAMES: Dictionary[String, String] = {
	"wheel": "Wheel", "winch": "Winch", "crank_left": "Left burner", "crank_right": "Right burner",
	"bench": "Forge", "valve": "Forge valve", "scoop": "Scoop", "line": "Grappling line", "sail": "Sail", "refit": "Shipwright's board", "scoop_valve": "Scoop valve", "stores": "Stores", "boiler": "Boiler door",
	"pipe_valve": "Valve"}


func _thing_name(t: Hands.Thing) -> String:
	if t.key.begins_with("city_"):
		return String(_city.stall(t.key.substr(5)).get("name", ""))
	if t.crate != null:
		return "Boiler crate" if t.crate.kind == Crate.Kind.BOILER else Crate.NAMES[t.crate.kind].capitalize()
	return THING_NAMES.get(t.key, t.key.capitalize())


## The top of something on the screen, where its prompt or label goes.
func _top_of(t: Hands.Thing) -> Vector2:
	var at: Vector2 = t.crate.position if t.crate != null else t.at
	var turn: float = t.crate.rotation if t.crate != null else t.turn
	var tall: float = maxf(absf((t.size * 0.5).rotated(turn).y), absf((t.size * Vector2(-0.5, 0.5)).rotated(turn).y))
	return _screen(at + Vector2(0, -tall))


## One prompt above what's highlighted, naming what the use key does: "E Close valve". Once you're holding something,
## the bar at the bottom shows what the controls do, in one short line. Holding Alt labels everything nearby.
func _update_prompts() -> void:
	hud.prompts.clear()
	hud.grab_at = Vector2.INF
	hud.grab_items.clear()
	hud.labels.clear()
	if player.hauling or choice != "":
		return
	var a: Vector2 = _screen(player.position + Vector2(-18, -36))
	var b: Vector2 = _screen(player.position + Vector2(18, 30))
	hud.grab_avoid = Rect2(a, Vector2.ZERO).expand(b)
	# A panel goes beside the machine it's for. The build list goes beside you.
	hud.panel_near = Rect2()
	if hands.in_menu() and hands.held.menu != "build":
		var m: Hands.Thing = hands.held
		var half: Vector2 = m.size * 0.5
		hud.panel_near = Rect2(_screen(m.at - half), Vector2.ZERO).expand(_screen(m.at + half)).expand(
			_screen(m.at + Vector2(half.x, -half.y))).expand(_screen(m.at + Vector2(-half.x, half.y)))
	# The mend key floats over a break you could fix from here, and fills as you hold it.
	hud.mend_item = {}
	hud.goal_line = grow_line() if choice == "" else ""
	# The depth ladder: say so the first time she gets down into each band.
	var band: int = Planet.band_at(flight.height)
	if band > flight.band_reached and flight.height < T.STORM_TOP:
		flight.band_reached = band
		if not checking or bands_in_checks:
			var words: String = String(Planet.BANDS[band - 1].get("say", ""))
			if words != "":
				hud.say(words, 7.0 if band < 4 else 10.0)
	# On a ship with a forge or a boiler sharing the pipe with her burners, say so the first time they go short.
	if Ship.HAS_BENCH and not checking and (flight.branch_short[0] > 0.15 or flight.branch_short[1] > 0.15) and (flight.branch_load[3] > 0.05 or flight.branch_load[4] > 0.01):
		_pipe_up("pipes", "The %s's taking heat the burners need. Shut its valve." % ("forge" if flight.branch_load[3] > 0.05 else "boiler"))
		_tell("pipes_full", "The %s is taking heat the burners want. Shut its valve when we need to climb fast." % ("forge" if flight.branch_load[3] > 0.05 else "boiler"), 9.0)
	hud.goal_ready = hud.goal_line != "" and grow_missing() == ""
	var spot: Dictionary = hands.mend_spot()
	if spot.has("door"):
		_tell("stuck_door", "Her doors have swollen shut in the damp. Hold %s by one to force it open." % hud.word_for("mend"), 7.0)
	if not spot.is_empty() and choice == "" and not hud.is_menu_open():
		hud.mend_item = {"point": _screen(spot["at"]), "fill": hands.mend_fill, "ready": spot["ready"], "needs": spot["needs"], "count": spot["count"]}
	var t: Hands.Thing = hands.pressing if hands.pressing != null else hands.target
	if t != null and hands.held == null:
		var p: Vector2 = _top_of(t)
		hud.grab_items.append({"action": "grab", "name": hands.action_words(t), "hold": hands.hold_words(t),
			"fill": hands.press_fill(), "point": p, "title": t.crate.describe() if t.crate != null else ""})
		hud.grab_at = Vector2(p.x, p.y - 14.0)
	if Input.is_action_pressed("labels") and not hud.is_menu_open():
		for o: Hands.Thing in hands.things(true):
			if t != null and o.same(t) or hands.held != null and o.same(hands.held):
				continue
			var at: Vector2 = o.crate.position if o.crate != null else o.at
			if at.distance_to(player.position) < T.LABEL_REACH:
				hud.labels.append({"name": _thing_name(o), "point": _top_of(o)})
	if hands.held == null:
		return
	var h: Hands.Thing = hands.held
	match h.key:
		"wheel":
			_prompt("up_down", "Weight in or out" if flight.sinker > 0.0 or flight.may_sink else "Up and down")
			_prompt("left_right", "Speed")
			_prompt("zoom", "Zoom")
			if docked:
				_prompt("grab", "Cast off from the pier" if at_city else "Cast off the wreck")
				if hands.hoist_up or hands.hoist_down:
					_prompt("up_down", "Ride the hoist %s" % ("up or down" if hands.hoist_up and hands.hoist_down else "up" if hands.hoist_up else "down"))
				_prompt("jump", "Step off")
				return
		"crank_left", "crank_right":
			_prompt("up_down", "More or less heat")
		"menu":
			return
		"winch":
			_prompt("move_all", "Move the hook")
			if boarding and winch.crate == null and winch.can_hook == null:
				if not grappled and hands.wreck_close():
					_prompt("grab", "Haul the wreck alongside")
			if winch.crate != null and winch.is_resting():
				_prompt("grab", "Unhook it")
			elif winch.crate == null and winch.can_hook != null:
				_prompt("grab", "Hook it")
		"crate":
			_prompt_crate(h.crate)
			return
		"fit_valve":
			if hands.valve_on != null:
				_prompt("grab", "Build the valve here")
			else:
				_prompt("", "Walk to some pipe you've laid that you can reach")
			_prompt("back", "Cancel")
			return
		"place":
			_prompt_place()
			_prompt("back", "Cancel")
			return
		"mend":
			if hands.mending >= 0:
				_prompt("grab", "Fit the repair part")
			else:
				_prompt("", "Walk to something that's broken")
			_prompt("back", "Cancel")
			return
		"pipe":
			_prompt_pipe()
			_prompt("back", "Stop")
			return
	_prompt("grab", "Let go")


func _prompt(action: String, text: String, progress: float = -1.0) -> void:
	var p: Hud.Prompt = Hud.Prompt.new()
	p.action = action
	p.text = text
	p.progress = progress
	hud.prompts.append(p)


## Carrying a crate: the prompt above it says the use key lets go of it, and jump lets go and ties it where it lands.
## Letting go always works, so there's never a reason it can't.
func _prompt_crate(c: Crate) -> void:
	var p: Vector2 = _screen(c.position + Vector2(0, -c.size.y * 0.5))
	hud.grab_items.append({"action": "grab", "name": "Put it down", "hold": "", "fill": -1.0, "point": p,
		"title": c.describe()})
	hud.grab_at = Vector2(p.x, p.y - 14.0)


func _prompt_place() -> void:
	var s: Dictionary = hands.place_spot
	if s.is_empty():
		return
	if s["why"] != "":
		_prompt("", s["why"])
		return
	_prompt("grab", "Build it here")
	var tip: float = s["tip"]
	_prompt("", "Keeps you level" if absf(tip) < 0.15 else ("Tips you left" if tip < 0.0 else "Tips you right"))
	if int(s["pipe"]) > 0:
		_prompt("", "Needs about %d pieces of pipe" % int(s["pipe"]))


func _prompt_pipe() -> void:
	if not hands.has_end:
		if hands.starts.is_empty():
			_prompt("", "Walk to the tank, the boiler or the end of a pipe")
		else:
			var s: Dictionary = hands.starts[0]
			_prompt("grab", "Start here" if s.has("node") else "Lay a new piece here")
		return
	var next: Dictionary = hands.pipe_next()
	_prompt("move_all", "Aim")
	if next.is_empty():
		return
	if next["take"]:
		_prompt("grab", "Take it up")
	elif next["why"] == "":
		_prompt("grab", "Lay a piece (hold for more)")
	else:
		_prompt("", next["why"])


func _on_opened(c: Crate) -> void:
	if c.kind == Crate.Kind.FINDS and World.open:
		var bits: PackedStringArray = PackedStringArray()
		if c.crowns > 0:
			bits.append(OpenSky.money(c.crowns))
		for k: String in c.contents:
			bits.append("%d %s" % [c.contents[k], Crate.STORE_WORDS[k]])
		var said: String = ", ".join(bits.slice(0, bits.size() - 1)) + " and " + bits[bits.size() - 1] if bits.size() > 1 else ("".join(bits) if not bits.is_empty() else "nothing at all")
		hud.say("Somebody hid that strongbox out here long ago and never came back for it. It had %s in it." % said, 7.0)
		var found: Array[String] = []
		found.assign(bits)
		hud.pop(c.position + Vector2(0, -20.0), found)
		return
	if c.kind >= Crate.Kind.BOILER:
		# A strongbox belongs to the side wreck you're at, or else the earliest wreck whose page you haven't got yet.
		if c.kind == Crate.Kind.FINDS and World.detour >= 0 and not World.at_station() and not World.pages.has(World.page_id()):
			World.sides_done.append(World.detour)
			_add_page(World.page_id())
		else: for i: int in World.index + 1:
			if World.PLACES[i]["gives"] == Crate.NAMES[c.kind] and not World.pages.has(i):
				_add_page(i)
				break
	match c.kind:
		Crate.Kind.BOILER:
			hud.say("The boiler's in the stores now. Press %s when you've decided where it should go." % hud.word_for("build"), 5.0)
		Crate.Kind.PLANS:
			hud.say("Plans for a store room! I've put it on the build list.", 4.5)
		Crate.Kind.JUNK:
			hud.say("The junk is scrap in the stores now.", 4.0, "done")
		Crate.Kind.FINDS:
			hud.say("Papers and instruments. The blueprints at the forge can use those.", 6.0)
			_show_next()
		Crate.Kind.TANK, Crate.Kind.PROPELLER, Crate.Kind.PLATES:
			hud.say("You've got the %s now, and you can fit it from the inventory, which opens with %s." % [World.UPGRADES[Crate.NAMES[c.kind]]["name"], hud.word_for("inventory")], 6.0)
		_:
			hud.say("The %s are in the stores now." % Crate.NAMES[c.kind], 3.5, "done")


func _on_built(what: String) -> void:
	if what == "valve":
		hud.say("That's a valve. Tap %s to open or shut it, or hold to turn it a little at a time, because the boiler only burns heat while the valve is open." % hud.word_for("grab"), 6.0)
	elif what == "boiler":
		if Pipes.PREBUILT:
			hud.say("The boiler's on its bed and the pipe's already run to it. There's a valve on that pipe, and the boiler only burns heat while it's open, so shut it when you're short.", 8.0)
		else:
			hud.say("The boiler needs a pipe from the tank, so press %s and choose pipe." % hud.word_for("build"), 5.5)
	elif what == "chart":
		hud.say("You've started a chart, and you'll find it in the logbook, which opens with %s." % hud.word_for("logbook"), 6.5)
	elif what == "sonar":
		hud.say("The Sonar set is listening now. Its dial shows where the wreck is and warns you of rough weather before it reaches you.", 6.5)
	elif what == "bubble":
		hud.say("The Breath Bubble is running, and while there's heat in the tank the whole ship is good air.", 6.0)
	else:
		hud.say("The store room's built, and crates you put in there can't slide out.", 4.5)


## The boiler's crate is still on the wreck.
func boiler_on_wreck() -> bool:
	if not World.is_wreck():
		return false
	if winch.salvage_left.has(World.key_crate()):
		return true
	# Alongside, it's a real crate. It's still on the wreck until it's over your own deck.
	for c: Crate in _wreck_crates:
		if _wreck_crates[c] == World.key_crate() and is_instance_valid(c) and not c.gone() and c.position.x > Ship.DECK_RIGHT + 30.0:
			return true
	return false


# --- Growing the ship: build the next one round a wreck's hull ---

## The ship you could grow into next, or 0.
func grow_to() -> int:
	return Marks.next(World.mark)


## Whether the wreck alongside could carry the next ship. In the open sky ships are built at the shipyard instead.
func grow_here() -> bool:
	if World.open:
		return false
	var to: int = grow_to()
	return to > 0 and docked and not at_city and World.detour < 0 and World.is_wreck() and not World.consumed.has(World.index) \
		and World.index >= int(Marks.GROW[to]["from"])


## What the next ship needs of each thing, and how much of it you have: [name, have, need].
func grow_needs() -> Array:
	var to: int = grow_to()
	if to == 0:
		return []
	var out: Array = []
	var needs: Dictionary = Marks.GROW[to]["needs"]
	for k: String in needs:
		out.append([Marks.NEED_WORDS[k], int(flight.tank) if k == "heat" else flight.stores.count[k], int(needs[k])])
	return out


## What you're still short of for the next ship, in words, or "".
func grow_missing() -> String:
	var bits: PackedStringArray = PackedStringArray()
	for row: Array in grow_needs():
		if int(row[1]) < int(row[2]):
			bits.append("%d more %s" % [int(row[2]) - int(row[1]), row[0]])
	return " and ".join(bits)


## One short line for the corner of the screen about the next ship, or "".
func grow_line() -> String:
	var to: int = grow_to()
	if to == 0 or World.ended:
		return ""
	if World.open:
		return _plans_line()
	var bits: PackedStringArray = PackedStringArray()
	for row: Array in grow_needs():
		bits.append("%s %d of %d" % [row[0], mini(int(row[1]), int(row[2])), int(row[2])])
	var hull: String = "a big enough wreck"
	if grow_here():
		hull = "this wreck"
	elif World.index == int(Marks.GROW[to]["from"]) and not World.consumed.has(World.index):
		hull = "the wreck ahead"
	return "A bigger ship needs %s, %s" % [hull, ", ".join(bits)]


func _on_refit() -> void:
	if not grow_here():
		return
	var miss: String = grow_missing()
	if miss != "":
		hud.no("These are plans for a bigger ship, built from this wreck. You still need %s." % miss)
		_sounds.play("knock", 0.4, 0.7)
		return
	# Once your hands have finished with the board, so nothing's half-held when the ship changes under you.
	grow.call_deferred()


## Builds the next ship round the wreck alongside. Everything you have comes with you: the heat, the stores, the
## cargo, what you've researched and fitted. Whatever was left on the wreck comes too, and she is gone from the sky.
func grow() -> bool:
	var to: int = grow_to()
	if not grow_here() or grow_missing() != "":
		return false
	var needs: Dictionary = Marks.GROW[to]["needs"]
	hands.let_go()
	for c: Crate in _wreck_crates.keys():
		if is_instance_valid(c) and not c.gone() and c.position.x > Ship.DECK_RIGHT + 30.0:
			flight.stores.unpack(c.contents, c.mass)
			flight.money += c.crowns
			_on_opened(c)
			crates.erase(c)
			c.queue_free()
	_wreck_crates.clear()
	for k: String in needs:
		if k == "heat":
			flight.tank = maxf(0.0, flight.tank - float(needs[k]))
		else:
			flight.stores.take(k, int(needs[k]))
	_add_page(World.index)
	World.consumed.append(World.index)
	Ship.extra_deck = Rect2()
	grappled = false
	docked = false
	_wreck.set_docked(false)
	hands.stuck_doors.clear()
	_wreck.visible = false
	winch.salvage_left.clear()
	_rebuild_as(to, "You salvaged enough of that wreck to turn your ship into something new.")
	_show_next()
	return true


## Moves the voyage as it stands into a new ship: she's whole, her own pipes are her own, and the cargo is set down
## along her deck. Her name comes up with "why" under it, then what she is.
func _rebuild_as(to: int, why: String) -> void:
	var d: Dictionary = Save.pack(self)
	d["world"]["mark"] = to
	d["flight"]["parts"] = Flight.new().parts.duplicate()
	d["flight"]["pipes"] = []
	d["flight"]["lean"] = 0.0
	d["flight"]["set_speed"] = 0.0
	d["flight"]["speed"] = 0.0
	var old_rooms: Array = d["flight"].get("rooms", []).duplicate(true)
	d["flight"]["rooms"] = []
	var old_fittings: Dictionary = (d["flight"].get("fittings", {}) as Dictionary).duplicate()
	d["flight"]["fittings"] = {}
	var kept: Array = d["crates"]
	Save.unpack(self, d)
	var rooms_words: String = _move_rooms(old_rooms, old_fittings)
	var spread: float = (Ship.DECK_RIGHT - Ship.DECK_LEFT - 160.0) / float(maxi(1, kept.size()))
	for i: int in mini(kept.size(), crates.size()):
		crates[i].position = Vector2(Ship.DECK_LEFT + 80.0 + spread * (float(i) + 0.5), -20.0)
		crates[i].rotation = 0.0
		crates[i].reset_physics_interpolation()
	flight.air_tank = minf(flight.air_tank, flight.air_holds())
	flight.tank_kind = 1 if flight.fitted.has("tank") else Flight.FIRST_TANK
	flight.tank = minf(flight.tank, flight.tank_holds())
	if to == 3 and not World.open and not flight.boiler_built and flight.stores.count["boiler"] == 0:
		flight.stores.add("boiler", 1)
	player.position = Ship.PLAYER_START - Vector2(0, player.HALF)
	player.linear_velocity = Vector2.ZERO
	player.reset_physics_interpolation()
	hands.let_go()
	hands._wanted = 0.0
	# The key that used the board is still down, and it mustn't take hold of whatever is beside you now.
	hands._down_was = true
	hands._quiet = 0.4
	_view.hide_wreck = true
	_reveal = 9.0
	_sounds.play("boom", 0.8)
	_sounds.play("bell", 0.9, 0.8)
	_bump(0.5)
	# Sparks and shavings the whole length of her new deck, and a run of hammer knocks dying away.
	for k: int in 9:
		var along: float = lerpf(Ship.DECK_LEFT + 30.0, Ship.DECK_RIGHT - 30.0, float(k) / 8.0)
		_fx.sparkle(Vector2(along, -50.0 - 30.0 * float(k % 3)), 14)
		_fx.splinters(Vector2(along, -20.0), 7, Color("ffe9a0"))
	if not checking or filming:
		for k: int in 6:
			get_tree().create_timer(0.25 + 0.22 * float(k) + 0.05 * float(k * k)).timeout.connect(
				func() -> void: _sounds.play("knock", 0.5 - 0.06 * float(k), 0.9 + 0.08 * float(k % 3)))
	hud.christen("The " + Marks.name_of(to) if not Marks.name_of(to).begins_with("The ") else Marks.name_of(to), why)
	# What she is comes after her name has had its moment.
	var words: String = (String(GREW_SKY.get(to, GREW[to]) if World.open else GREW[to]) + " " + rooms_words).strip_edges()
	if to == 2 and flight.cut_rank >= 1:
		words += " The shipwright's shown you how to cut a class D room free from a wreck, too."
	if checking and not filming:
		hud.say(words, 12.0)
	else:
		get_tree().create_timer(5.2).timeout.connect(func() -> void: hud.say(words, 12.0))
	save_now()


## What the logbook says about the new ship once her name has had its moment.
const GREW: Dictionary[int, String] = {
	2: "Your new ship has a real tank, a forge to make repair parts, and a scoop you can lower on a reel from the bow.",
	3: "Your new ship has two balloons, a bridge, a cabin and a hold, and room for a boiler, which is waiting in the stores.",
}
const GREW_SKY: Dictionary[int, String] = {
	3: "Your new ship has two balloons, a bridge and an engine, a boiler room below and three more bays for rooms, and she'll take them up to class A.",
}


# --- Boarding: get a line on the wreck, haul it alongside, and walk across ---

const HAUL_IN := 150.0
var boarding: bool = false
var boarding_in_checks: bool = false
var grappled: bool = false
var docked: bool = false
var _wreck: WreckDeck
var _wreck_crates: Dictionary[Crate, int] = {}


## Whether you're standing on the wreck, or on the plank across to it.
func on_wreck() -> bool:
	return docked and not at_city and player != null and player.position.x > Ship.DECK_RIGHT + 150.0


func _grapple() -> void:
	if grappled or not boarding or (World.detour < 0 and World.consumed.has(World.index)):
		return
	grappled = true
	_wreck.place = World.place() if World.open else {}
	_wreck.position = StormView.offset_to(flight, World.at()).rotated(-flight.lean)
	_wreck.visible = true
	_wreck.reset_physics_interpolation()
	_view.hide_wreck = true
	_sounds.play("clang", 0.5, 0.8)
	_bump(0.15)
	hud.say("The line's on, and the wreck's coming alongside.", 4.0, "done")


## While there's a line on the wreck, the two hulls move as one: the winch decides where the ship sits.
func _step_dock(dt: float) -> void:
	hands.grappled = grappled
	hands.docked = docked
	var board: bool = grow_here()
	hands.refit_ready = board
	hands.refit_name = Marks.name_of(grow_to()) if board else ""
	ship.refit_ready = board
	ship.refit_can = board and grow_missing() == ""
	# Tied up to a wreck or the city, her bow gate is down as the way across.
	ship.gate_down = docked
	_step_city(dt)
	if at_city:
		return
	if not grappled:
		_view.hide_wreck = World.detour < 0 and World.consumed.has(World.index)
		return
	if not World.is_wreck():
		_cast_off(true)
		return
	if not docked:
		_wreck.position = _wreck.position.move_toward(Ship.DOCK, HAUL_IN * dt)
		if _wreck.position.distance_to(Ship.DOCK) < 0.5:
			_dock()
	var off: Vector2 = _wreck.position.rotated(flight.lean)
	flight.x = World.at().x - off.x / T.UNIT
	flight.height = World.at().y + off.y / T.UNIT
	flight.speed = 0.0
	flight.climb_speed = 0.0
	if docked:
		# Lashed together, the two hulls steady each other, so nothing slides while you work.
		flight.lean = lerpf(flight.lean, 0.0, 1.0 - exp(-4.0 * dt))
		flight.lean_v = 0.0


## A stuck door on a deep wreck's been forced open.
func _on_door_forced(i: int) -> void:
	_wreck.force(i)
	_bump(0.12)


## How much was aboard when you tied up to the wreck you're beside.
var _had_aboard: float = 0.0


func _dock() -> void:
	docked = true
	if not World.place().get("island", false) and not Horizon.here(World.place()):
		start_talk("josie_mask")
	_left_told = false
	_had_aboard = hold_used()
	_wreck.place = World.place() if World.open else {}
	_wreck.position = Ship.DOCK
	_wreck.set_docked(true)
	hands.stuck_doors = _wreck.shut_doors()
	Ship.extra_deck = Rect2(Ship.DECK_RIGHT - 10.0, -900.0, Ship.DOCK.x + _wreck.deck_right() - Ship.DECK_RIGHT + 10.0, 930.0)
	var below: Dictionary = _wreck.Wrecks.below(World.place()) if World.open else {}
	for i: int in winch.salvage_left.duplicate():
		var c: Crate = _add_crate(Winch.salvage_kind(i), Ship.DOCK + Vector2(World.salvage()[i][1], -14.0))
		c.tag = _tag_for(i)
		var row: Array = World.salvage()[i]
		if World.open and _wreck.Wrecks.deep(World.place()) and row.size() == 3:
			# On a deep wreck, some of it's down on one of her decks below.
			c.position.y += _wreck.Wrecks.floor_of(int(row[2])) - _wreck.Wrecks.FLOOR
		if Horizon.here(World.place()):
			# Every room on her is part of her until it's cut out.
			c.position.y = Ship.DOCK.y + float(row[5])
			c.visible = String(row[4]) == "cut"
			c.collision_layer = 4 if c.visible else 0
		if below.get("i", -1) == i:
			# It's one of her rooms until it's cut out, and then it's a crate standing in the empty bay.
			c.position += Vector2(float(below["x"]) - float(World.salvage()[i][1]), _wreck.Wrecks.FLOOR_BELOW - _wreck.Wrecks.FLOOR)
			c.visible = below["cut"]
			c.collision_layer = 4 if below["cut"] else 0
		_fill_cache(c)
		c.reset_physics_interpolation()
		_bolt(c)
		_wreck_crates[c] = i
	winch.salvage_left.clear()
	_sounds.play("thump", 0.5, 0.7)
	_bump(0.3)
	if Horizon.here(World.place()):
		return
	if World.open and World.place().get("island", false):
		hud.say("This is %s. The iron makes scrap and the amber crystals sell, but it's all heavy, so don't be greedy." % World.place()["name"], 8.0)
		return
	if World.open:
		# Her logbook's in the wheelhouse: it goes in yours as soon as you're alongside.
		_add_page(World.page_id())
		var job: Dictionary = Jobs.job(String(World.place()["job"]))
		if job.get("fetch", false):
			var words: String = String(job.get("crate_say", "The sealed crate with %s's mark is the one we want. Watch your air over there." % String(job.get("short", job["from"]))))
			if _wreck.Wrecks.deep(World.place()) and Flight.AIR_HOLDS > 0.0 and flight.air_tank < flight.air_holds() * 0.25:
				# On a deep wreck you may need more than one go, and only the oxygen tank fills your mask between them.
				hud.say(words + " Your oxygen's nearly gone, mind, so your mask won't fill up again between goes. Scoop some from a pale patch first if you can.", 11.0, "danger")
				_told["deep_no_oxygen"] = true
			else:
				hud.say(words, 7.0)
			if String(World.place()["job"]) == "second_piece":
				start_talk("vender_hail")
			return
		if job.get("type", "") == "plans":
			hud.say("The plans are in the long crate amidships. Grab the scrap too, if you can.", 7.0)
			return
		if job.get("type", "") == "module":
			if not _wreck_crates.keys().any(func(c: Variant) -> bool: return is_instance_valid(c) and not c.gone() and c.tag.begins_with("fixed-")):
				hud.say("Our crate's where we left it.", 5.0)
				return
			hud.say("The %s is still whole. It's the room with a light on." % Modules.named(String(job["room"][0]), String(job["room"][1])), 7.0)
			return
	if World.open:
		for row: Variant in World.salvage():
			if String(row[0]) == "module":
				var m: Array = [String(row[2]), String(row[3])]
				var can: bool = flight.cut_rank > Modules.class_index(m[1])
				hud.say("There's a %s still whole %s! %s" % [Modules.named(m[0], m[1]), "on her deck" if below.is_empty() else "below deck",
					"Look for the light." if can else "It's too good for us to cut loose yet, though."], 7.0)
				if not can:
					_told["ev_too_good"] = true
				return
	hud.say("She's alongside. Help yourself, but watch your air.", 6.0)


# --- The hold: everything aboard takes up space, and she can only carry so much ---

## How many crates' worth she can carry: her own space, and whatever her cargo hold rooms add.
func hold_space() -> float:
	return Ship.HOLD_SPACE + (float(Flight.STATS["space"]) if not Flight.STATS.is_empty() else Modules.space_all(flight.rooms))


## How many crates' worth is aboard: the shut crates on her (not on a wreck's deck or the quay), and the stores.
func hold_used() -> float:
	var used: float = flight.stores.space()
	for c: Crate in crates:
		if c.gone() or c.over_edge or c.tag.begins_with("fixed-"):
			continue
		if docked and c.position.x > Ship.DECK_RIGHT + 150.0 and not c.hung:
			continue
		used += Crate.SPACE[c.kind]
	return used


## Whether this much more would still fit.
func hold_fits(more: float) -> bool:
	return hold_used() + more <= hold_space() + 0.01


## "3 crates", "half a crate", "2½ crates", for what's in the hold.
static func _crates_word(n: float) -> String:
	var halves: int = int(round(n * 2.0))
	if halves == 1:
		return "half a crate"
	var whole: String = str(halves / 2)
	var word: String = whole + ("½" if halves % 2 == 1 else "")
	return "%s %s" % [word, "crate" if halves == 2 else "crates"]


# --- Ember Reach: the city you tie up at ---

## Tied up at the city, or hauling in to it.
var at_city: bool = false
## The pier you're tied up at, or the nearest one. They're all in _piers, by key (cities.gd).
var _city: City
var _piers: Dictionary[String, City] = {}
## The hoist has her, between one street and the next. How fast it goes, in pixels a second.
var _hoisting: bool = false
const HOIST := 420.0


## Tied up at Ember Reach, where the mission office and the yard are.
func at_home() -> bool:
	return at_city and docked and _city.home()
## A check can turn the city on, to try it.
var city_in_checks: bool = false


## Close enough that her bow gate, folded down, reaches the pier.
func _city_dock() -> Vector2:
	return Vector2(Ship.DECK_RIGHT + Ship.GATE_LEN - 40.0, 0.0)


## The city floats where it is until there's a line on its pier. Then the ship hauls itself in, and the two are one floor.
func _step_city(dt: float) -> void:
	flight.sheltered = at_city
	if checking and not city_in_checks:
		for key: String in _piers:
			_piers[key].visible = false
		hands.city_close = false
		hands.city_docked = false
		return
	hands.city_at = _city.position
	hands.city_stalls = _city.stalls()
	hands.city_docked = at_city and docked
	hands.hoist_up = hands.city_docked and _hoist_works() and Cities.next_pier(_city.pier, 1) != ""
	hands.hoist_down = hands.city_docked and _hoist_works() and Cities.next_pier(_city.pier, -1) != ""
	hands.hoisting = _hoisting
	hud.haven = City.AT
	if not at_city:
		_pass_cities()
		return
	hands.city_close = false
	# Tied up or hauling in, she's right beside it. Out of reach it was hidden, so it has to be shown again here.
	_city.visible = not scene.aloft
	if not docked:
		_city.position = _city.position.move_toward(_city_dock(), (HOIST if _hoisting else HAUL_IN * 2.0) * dt)
		if _city.position.distance_to(_city_dock()) < 0.5:
			_dock_city()
	# The other streets keep their places over and under this one.
	for key: String in _piers:
		var other: City = _piers[key]
		if other != _city:
			other.visible = World.open and other.town["key"] == _city.town["key"]
			if other.visible:
				other.position = _city.position + (other.place() - _city.place()) * Vector2(T.UNIT, -T.UNIT)
	var at: Vector2 = _city.position.rotated(flight.lean)
	flight.x = _city.place().x - at.x / T.UNIT
	flight.height = _city.place().y + at.y / T.UNIT
	flight.speed = 0.0
	flight.climb_speed = 0.0
	flight.set_speed = 0.0
	if docked:
		flight.lean = lerpf(flight.lean, 0.0, 1.0 - exp(-4.0 * dt))
		flight.lean_v = 0.0


## Flying free: every pier floats where it is. The nearest one is the one the line goes to.
func _pass_cities() -> void:
	hands.city_close = false
	var nearest: float = INF
	for key: String in _piers:
		var c: City = _piers[key]
		var where: Vector2 = c.place()
		if not where.is_finite() or not World.open and not c.home():
			c.visible = false
			continue
		var off: Vector2 = StormView.offset_to(flight, where).rotated(-flight.lean)
		c.position = off
		c.visible = absf(off.x) < 9000.0 and absf(off.y) < 5000.0
		var bow: Vector2 = off - Vector2(Ship.DECK_RIGHT, 0.0)
		if bow.length() < nearest:
			nearest = bow.length()
			_city = c
			hands.city_close = not grappled and bow.x > -200.0 and bow.x < City.REACH.x and absf(bow.y) < City.REACH.y
	for key: String in _piers:
		var c: City = _piers[key]
		if c.visible:
			_fend_off_city(c, StormView.offset_to(flight, c.place()).rotated(-flight.lean))
	if hands.city_close and _city.pier in ["high_mid", "high_top"] and not _hoist_works():
		hands.city_close = false
		if not _told.has("pier_shut"):
			_told["pier_shut"] = true
			hud.tell("There's nobody up here to catch your line. The hoist's crew do that, and they're all down on Low Street.")
	if hands.city_close and _city.home() and absf(flight.speed) < flight.full_speed() * 0.5:
		_tell("city", "There's home. Stop beside the pier and throw the line from the bow.", 7.0)


## The city is solid. A ship that would fly into it is eased back out the nearest way by the harbour's fenders.
func _fend_off_city(c: City, off: Vector2) -> void:
	var town: Rect2 = c.solid()
	town.position += off
	var hull: Rect2 = Rect2(Ship.DECK_LEFT - 60.0, -420.0, Ship.DECK_RIGHT - Ship.DECK_LEFT + 60.0, 700.0)
	if not town.intersects(hull):
		return
	# How far she'd have to move each way to be clear: left, right, up, down.
	var left: float = hull.end.x - town.position.x
	var right: float = town.end.x - hull.position.x
	var up: float = hull.end.y - town.position.y
	var down: float = town.end.y - hull.position.y
	var least: float = minf(minf(left, right), minf(up, down))
	if least == left:
		flight.x -= left / T.UNIT
		flight.speed = minf(flight.speed, 0.0)
		flight.set_speed = minf(flight.set_speed, 0.0)
	elif least == right:
		flight.x += right / T.UNIT
		flight.speed = maxf(flight.speed, 0.0)
		flight.set_speed = maxf(flight.set_speed, 0.0)
	elif least == up:
		flight.height += up / T.UNIT
		flight.climb_speed = maxf(flight.climb_speed, 0.0)
	else:
		flight.height -= down / T.UNIT
		flight.climb_speed = minf(flight.climb_speed, 0.0)
	if c.home() and _talking() and World.target != 0 and World.at().x > City.AT.x + 30.0 and least == left:
		start_talk("josie_under")
		return
	_tell("city_fender", "Careful! Stop beside the pier, and throw the line from the bow.", 6.0)


func _grapple_city() -> void:
	if grappled:
		return
	grappled = true
	at_city = true
	_city.grappled = true
	_city.reset_physics_interpolation()
	_sounds.play("clang", 0.5, 0.8)
	_bump(0.15)
	hud.say("The line's on the pier.", 4.0, "done")


## Makes the ship and the pier one floor. Tying up does this, and so does opening a voyage saved at the pier.
func _moor() -> void:
	_left_told = false
	grappled = true
	at_city = true
	docked = true
	_city.grappled = true
	_city.position = _city_dock()
	_city.set_docked(true)
	_city.greta_waits = _city.home() and World.open and Jobs.first_flight(flight)
	_city.reset_physics_interpolation()
	_hoisting = false
	Ship.extra_deck = Rect2(Ship.DECK_RIGHT - 10.0, -900.0, _city_dock().x + _city.quay() - Ship.DECK_RIGHT + 10.0, 930.0)


func _dock_city() -> void:
	var rode: bool = _hoisting
	_moor()
	if not _city.home():
		_dock_away(rode)
		return
	hud.leave_talks(true)
	_home_warned = 0
	_sounds.play("thump", 0.5, 0.7)
	_sounds.play("bell", 0.5, 1.2)
	_bump(0.2)
	if _told.has("night_out"):
		_play_once("homecoming")
	if World.open:
		_rumour_in = RUMOUR_AFTER
		Jobs.refresh_board(flight, _rng)
		if Jobs.trip_taken(flight, "soup") != "" and Jobs.soup_is(flight) > 0:
			hud.say("Odile's taken the old pot back and sent down a hot one.", 6.0, "news")
		var home: PackedStringArray = PackedStringArray()
		for key: String in flight.jobs:
			if Jobs.state(flight, key) == Jobs.TAKEN and Jobs.missing(flight, key) == "" and not Jobs.job(key).has("with"):
				home.append(String(Jobs.job(key)["from"]))
		if not home.is_empty():
			hud.say("We've got what %s wanted. That's money waiting at the mission office." % " and ".join(home), 7.0)
			save_now()
			return
	var crated: Crate = _loose_room()
	if crated != null and not Modules.is_fitting(Modules.from_tag(crated.tag)[0]):
		hud.say("Home again. Take that crate to the shipwright, or hold %s on it, and you can choose where the room goes." % hud.word_for("grab"), 7.0)
		save_now()
		return
	hud.say("Back at %s. The air's good here, so you can take that mask off." % City.NAME, 7.0, "chat")
	save_now()


## Tied up at one of the other cities, or let off by the hoist.
func _dock_away(rode: bool) -> void:
	hud.leave_talks(true)
	_home_warned = 0
	_sounds.play("thump", 0.5, 0.7)
	_sounds.play("bell", 0.5, 1.2)
	_bump(0.1 if rode else 0.2)
	if rode:
		# The hoist's crew see to her balloons, so she doesn't drop back down or shoot up when you cast off.
		flight.trim_to(_city.place().y)
	else:
		_rumour_in = RUMOUR_AFTER
	if _city.town.get("wanders", false):
		World.wander["met"] = true
		World.wander["known"] = (World.wander["at"] as Array).duplicate()
		var was: Array = World.wander["at"]
		var spot: String = "elsewhere_at_%d_%d" % [roundi(float(was[0])), roundi(float(was[1]))]
		if _told.has("elsewhere_been") and not _told.has(spot):
			_told["elsewhere_again"] = true
		_told["elsewhere_been"] = true
		_told[spot] = true
	if not rode:
		_play_once(_city.town["key"])
	# You've got where the beacon was sending you.
	if World.target == Cities.target_of(_city.town["key"]):
		_chosen = -1
		_aim(_next_target())
	hud.say(String(Cities.pier(_city.pier)["says"]), 9.0)
	save_now()


## The hoist: it lifts or lowers the whole ship to the next street, while you stay at the wheel.
func _on_hoist(way: int) -> void:
	if not at_city or not docked:
		return
	var to: String = Cities.next_pier(_city.pier, way)
	if to == "" or not _hoist_works():
		return
	for c: Crate in crates:
		if not c.gone() and not c.carried and c.position.x > Ship.DECK_RIGHT + 30.0:
			hud.no("There's a crate of ours still on the pier")
			return
	_city.set_docked(false)
	_city.grappled = false
	Ship.extra_deck = Rect2()
	docked = false
	_hoisting = true
	_city = _piers[to]
	_city.grappled = true
	_sounds.play("clang", 0.6, 0.7)
	_sounds.play("whoosh", 0.4, 0.6)
	_bump(0.15)


# --- Word of the other cities ---

## Seconds after you tie up before somebody on the pier tells you something. Below 0 there's nothing coming.
const RUMOUR_AFTER := 12.0
var _rumour_in: float = -1.0


func _step_cities(dt: float) -> void:
	var marks: Array[Vector2] = []
	for c: Dictionary in World.known_cities():
		if not c.get("wanders", false):
			marks.append(World.pier_at(c["piers"][0]["key"]))
	_step_elsewhere(dt)
	if World.wander.has("at") and World.pier_at("elsewhere").distance_to(Vector2(flight.x, flight.height)) < Cities.WANDER_UNSEEN:
		marks.append(World.pier_at("elsewhere"))
	hud.towns = marks
	if not at_city:
		# The first sight of one.
		for key: String in _piers:
			var node: City = _piers[key]
			if node.home() or not node.visible or absf(node.position.x) > 4200.0 or absf(node.position.y) > 2200.0:
				continue
			var name: String = node.town["key"]
			if name == "elsewhere":
				World.wander["known"] = (World.wander["at"] as Array).duplicate()
				if not World.wander["met"]:
					World.wander["met"] = true
					if not start_talk("josie_elsewhere"):
						hud.say(String(node.town["found"]), 8.0)
			elif not _told.has("found_" + name):
				_told["found_" + name] = true
				if not start_talk("josie_" + name):
					hud.say(String(node.town["found"]), 9.0)
			if not World.heard.has(name):
				World.heard.append(name)
	if _rumour_in >= 0.0 and hud.dialogue.is_empty() and not scene.on:
		_rumour_in -= dt
		if _rumour_in < 0.0 and (docked and at_city or _raft >= 0):
			_hear_rumour()


## Elsewhere moves on once you've been and gone, or when it's waited long enough, but never while you could see it go.
func _step_elsewhere(dt: float) -> void:
	if not World.wander.has("at"):
		return
	var here: Vector2 = Vector2(flight.x, flight.height)
	World.wander["wait"] = float(World.wander["wait"]) - dt
	if here.distance_to(World.pier_at("elsewhere")) > Cities.WANDER_UNSEEN and (bool(World.wander["met"]) or float(World.wander["wait"]) <= 0.0 or _elsewhere_in_the_way()):
		_move_elsewhere()
	if World.wander.has("known") and not at_city:
		var known: Vector2 = Vector2(float(World.wander["known"][0]), float(World.wander["known"][1]))
		if here.distance_to(known) < 45.0 and known.distance_to(World.pier_at("elsewhere")) > 1.0:
			World.wander.erase("known")
			hud.say("It was here. There's nothing left but a cut mooring rope. Somebody at a pier or a raft might know where it went.", 8.0)
			if World.target == Cities.target_of("elsewhere"):
				_chosen = -1
				_aim(_next_target())


## A job's wreck has been put where it's floating, so it has to let you get at her.
func _elsewhere_in_the_way() -> bool:
	var at: Vector2 = World.pier_at("elsewhere")
	for p: Dictionary in World.live:
		var off: Vector2 = (p["at"] as Vector2) - at
		if off.x > -45.0 and off.x < Cities.WIDE + 35.0 and off.y > -Cities.UNDER - 12.0 and off.y < Cities.OVER + 12.0:
			return true
	return false


func _move_elsewhere() -> void:
	var off: Array[Vector2] = [City.AT]
	for c: Dictionary in Cities.CITIES:
		if not c.get("wanders", false):
			for p: Dictionary in c["piers"]:
				off.append(World.pier_at(p["key"]))
	for r: Dictionary in OpenSky.RAFTS + OpenSky.ISLANDS:
		off.append(Vector2(float(r["at"][0]), float(r["at"][1])))
	for p: Dictionary in World.live:
		off.append(p["at"])
	World.wander = Cities.wander(World.wander, off, Vector2(flight.x, flight.height), _rng)
	_stock.erase("elsewhere_market")
	if Jobs.state(flight, "e_post") == Jobs.DONE:
		# They send you word now.
		World.wander["known"] = (World.wander["at"] as Array).duplicate()


## Somebody on the pier or the raft has news: a city you hadn't heard of, or where Elsewhere's got to.
func _hear_rumour() -> void:
	if Jobs.learning(flight):
		return
	for c: Dictionary in Cities.CITIES:
		if c["key"] == "ember" or World.heard.has(c["key"]):
			continue
		World.heard.append(c["key"])
		var more: String = ""
		if c.get("wanders", false):
			more = " " + _word_of_elsewhere()
		_bring_news(String(c["word"]) + more)
		return
	if at_city and _city.town.get("wanders", false):
		return
	if not World.wander.has("known") or World.wander["known"] != World.wander["at"]:
		_bring_news(_word_of_elsewhere())


## It comes from whoever you walk past next on a pier. On a raft there's only the one lot of people, so they say it there and then.
func _bring_news(text: String) -> void:
	if _raft >= 0 and not docked:
		hud.tell(text)
	elif _talking():
		_news = text
	else:
		hud.say(text, 10.0)


## Where it is just now. It'll stay there for a good while after this.
func _word_of_elsewhere() -> String:
	if not World.wander.has("at"):
		_move_elsewhere()
	World.wander["known"] = (World.wander["at"] as Array).duplicate()
	World.wander["wait"] = Cities.WANDER_WAIT
	if World.target == 0:
		_aim(_next_target())
	return "Somebody saw Elsewhere %s." % Cities.whereabouts(World.pier_at("elsewhere"))


## What a stall in one of the other cities does (its "does" in cities.gd).
func _on_stall(s: Dictionary) -> void:
	match String(s["does"]):
		"market":
			_show_market(s["key"])
			return
		"odd":
			_show_odd()
			return
		"mend":
			var broken: int = flight.parts.count(Flight.State.BROKEN)
			if broken == 0:
				hud.no("There's nothing to mend")
				return
			if flight.money < OpenSky.MEND_PRICE:
				hud.no("They want %s for each break" % OpenSky.money(OpenSky.MEND_PRICE))
				return
			var mended: int = 0
			for part: int in flight.parts.size():
				if flight.parts[part] == Flight.State.BROKEN and flight.money >= OpenSky.MEND_PRICE:
					flight.fit_new(part)
					flight.money -= OpenSky.MEND_PRICE
					mended += 1
			_sounds.play("clang", 0.6, 1.2)
			hud.tell("%s mended, for %s." % ["One break" if mended == 1 else "%d breaks" % mended, OpenSky.money(mended * OpenSky.MEND_PRICE)])
		"heat":
			if flight.tank >= flight.tank_holds() - 0.5:
				hud.no("Her heat tank's full")
				return
			flight.tank = flight.tank_holds()
			_sounds.play("clunk", 0.6, 0.9)
			hud.say("They opened a hatch in the floor and let the fire in. Her heat tank's full, and nobody wants paying for it.", 6.0)
		"fill" when _city.pier == "high_low" and not _furnace_lit():
			hud.no("The heat pump's stone cold. The furnace is out")
			return
		"fill":
			if flight.tank >= flight.tank_holds() - 0.5 and (Flight.AIR_HOLDS <= 0.0 or flight.air_tank >= flight.air_holds() - 0.5):
				hud.no("Her tanks are full")
				return
			if flight.money < Cities.FILL_PRICE:
				hud.no("A fill's %s here" % OpenSky.money(Cities.FILL_PRICE))
				return
			flight.money -= Cities.FILL_PRICE
			_city.draw_off(0.45 * clampf(1.0 - flight.tank / maxf(flight.tank_holds(), 0.01), 0.0, 1.0))
			flight.tank = flight.tank_holds()
			if Flight.AIR_HOLDS > 0.0:
				flight.air_tank = flight.air_holds()
				flight.stale = 0.0
			_sounds.play("clunk", 0.6, 0.9)
			hud.say("Tanks filled, for %s." % OpenSky.money(Cities.FILL_PRICE), 6.0, "done")
	save_now()


## Elsewhere's odd stall: one crated room, a different one each time it moves.
func _show_odd(note: String = "") -> void:
	hands.let_go()
	var rows: Array[Dictionary] = []
	var odd: Dictionary = World.wander.get("odd", {})
	var line: String = "\"That was the only one, and I've nothing else worth your money. Try me next time.\""
	if not odd.is_empty():
		line = "\"I've one good thing today. Don't ask where it came from, because I honestly couldn't tell you.\""
		var price: int = int(odd["price"])
		rows.append({"title": "Buy the %s" % Modules.named(String(odd["room"]), String(odd["class"])), "do": "odd", "ready": flight.money >= price, "price": price, "per": "in its crate",
			"words": "%s Greta can fit it at home." % String(Modules.ROOMS[String(odd["room"])]["does"]), "why": "You can't afford it yet."})
	hud.show_yard(line, rows)
	hud.yard.title = "The odd stall"
	hud.yard.note = note


func _buy_odd() -> void:
	var odd: Dictionary = World.wander.get("odd", {})
	if odd.is_empty() or flight.money < int(odd["price"]):
		return
	flight.money -= int(odd["price"])
	World.wander["odd"] = {}
	var c: Crate = _add_crate(Crate.Kind.MODULE, Vector2(player.position.x + 70.0, -2.0))
	c.tag = Modules.tag(String(odd["room"]), String(odd["class"]))
	c._pack()
	c.position.y = -c.size.y * 0.5 - 2.0
	c.reset_physics_interpolation()
	_sounds.play("clink", 0.6, 1.1)
	_show_odd("It's on the pier beside you. Carry it aboard before we go.")


## What each stall does. A shut one only tells you why.
func _on_city(key: String) -> void:
	if not _city.home():
		var other: Dictionary = _city.stall(key)
		if not other.is_empty():
			_on_stall(other)
		return
	var s: Dictionary = City.service(key)
	if s.is_empty():
		return
	if not City.is_open(s, World.open):
		hud.no(String(s["shut"]))
		return
	match key:
		"chandler", "kettle":
			var hello: String = "odile_hello" if key == "kettle" else "pell_hello"
			if key == "chandler" and _told.has("talk_pell_hello") and _told.has("ember_gas") and flight.ember_holds() <= 0.0:
				hello = "pell_ember"
			_say_then(hello, _show_market.bind("city" if key == "chandler" else "kettle"))
			return
		"jobs":
			Jobs.where = "city"
			# Once you've handed one in, the next of the first jobs can go straight up.
			if Jobs.board_behind(flight):
				Jobs.refresh_board(flight, _rng)
			var first: String = "marlow_kit" if World.board.has("survey_kit") and Jobs.state(flight, "survey_kit") == Jobs.NEW else "marlow_board" if World.board.has("holloway_heat") else ""
			if first != "" and not _told.has("talk_" + first) and _talking():
				_say_then(first, hud.show_jobs.bind(true, City.NAME))
				return
			hud.show_jobs(true, City.NAME)
		"repair" when World.open:
			if flight.parts.has(Flight.State.BROKEN):
				_say_then("greta_broken", _show_yard)
			else:
				_show_yard()
			return
		"repair":
			var mended: int = 0
			for part: int in flight.parts.size():
				if flight.parts[part] == Flight.State.BROKEN:
					flight.fit_new(part)
					mended += 1
			_sounds.play("clang", 0.6, 1.2)
			if mended == 0:
				hud.no("There's nothing to mend")
			else:
				hud.tell("%s mended, and the city's paying." % ("One break" if mended == 1 else "%d breaks" % mended))
		"fuel" when World.open and Jobs.first_flight(flight):
			if not start_talk("elias_wait"):
				hud.no("He won't fill her until Greta's seen you do it yourself")
			return
		"fuel":
			var full: bool = flight.tank >= flight.tank_holds() - 0.5 and (Flight.AIR_HOLDS <= 0.0 or flight.air_tank >= flight.air_holds() - 0.5)
			# The station's own tanks go down by what she takes.
			_city.draw_off(0.45 * clampf(1.0 - flight.tank / maxf(flight.tank_holds(), 0.01), 0.0, 1.0))
			flight.tank = flight.tank_holds()
			if Flight.AIR_HOLDS > 0.0:
				flight.air_tank = flight.air_holds()
				flight.stale = 0.0
			_sounds.play("clunk", 0.6, 0.9)
			if full:
				hud.no("Her tanks are full")
			elif Flight.AIR_HOLDS > 0.0:
				hud.say("Both tanks filled.", 6.0, "done")
			else:
				hud.say("Heat tank filled.", 6.0, "done")
			if not start_talk("elias_fill") and _told.has("struck") and not Jobs.has_room(flight, "storm"):
				start_talk("elias_struck")
	save_now()


## Marlow has a word as you turn away from the board.
func _on_jobs_closed() -> void:
	if not at_home():
		return
	if _greta_on_speed():
		return
	if Jobs.state(flight, "getting_ready") == Jobs.DONE:
		start_talk("josie_where")
	elif Jobs.state(flight, "page_high") == Jobs.DONE and Jobs.state(flight, "call_home") == Jobs.NEW and not _told.has("talk_josie_page"):
		start_talk("josie_page")
	elif Jobs.state(flight, "page_cinder") == Jobs.DONE and Jobs.state(flight, "call_home") == Jobs.NEW and not _told.has("talk_josie_deep"):
		start_talk("josie_deep")
	elif Jobs.state(flight, "page_else") == Jobs.DONE and Jobs.state(flight, "call_home") == Jobs.NEW and not _told.has("talk_josie_drift"):
		start_talk("josie_drift")
	elif Jobs.state(flight, "page_else") == Jobs.DONE and Jobs.state(flight, "call_home") == Jobs.NEW and not _told.has("talk_josie_gran"):
		start_talk("josie_gran")
	elif Jobs.state(flight, "second_piece") == Jobs.DONE:
		start_talk("marlow_vender")
	elif Jobs.state(flight, "survey_kit") == Jobs.DONE and Jobs.state(flight, "first_room") == Jobs.NEW:
		start_talk("marlow_paid")
	elif Jobs.state(flight, "holloway_heat") == Jobs.TAKEN and not _told.has("talk_elias_fill"):
		start_talk("marlow_fill")


## The wires in town snap and fizz, if you're standing near enough to hear them.
func _on_crackle(at: Vector2) -> void:
	if at_city and docked and player != null and not get_tree().paused:
		var near: float = clampf(1.0 - player.position.distance_to(_city.position + at) / 420.0, 0.0, 1.0)
		if near > 0.0:
			_sounds.play("zap", 0.22 * near, randf_range(0.8, 1.25))


func _leave_city() -> void:
	_after_talk.clear()
	hud.leave_talks(false)
	_take_test_flight()
	_told["ev_flown"] = true
	Ship.extra_deck = Rect2()
	grappled = false
	docked = false
	at_city = false
	_city.set_docked(false)
	_city.grappled = false
	flight.set_speed = 0.0
	hud.say("You've cast off from %s." % _city.called(), 3.5, "done")


## Whether you've been told there's a crate of yours ashore, since you tied up here.
var _left_told: bool = false


## Whether a crate of yours is still ashore. What was on the wreck when you came doesn't count, as it stays with her.
func _left_ashore() -> bool:
	return crates.any(func(c: Crate) -> bool: return not c.gone() and not c.carried and not c.hung and not _wreck_crates.has(c) and c.position.x > Ship.DECK_RIGHT + 30.0)


## Lets the wreck go. Anything left on its deck stays with it. She won't go with more aboard than her hold takes,
## unless the wreck's gone from under you.
func _cast_off(forced: bool = false) -> void:
	if not grappled:
		return
	if not forced and not _left_told and _left_ashore():
		# Once is a warning. Cast off again and it stays behind.
		_left_told = true
		_sounds.play("click", 0.5, 0.8)
		hud.no("There's a crate of ours still on %s. Cast off again to leave it." % ("the pier" if at_city else "the rock" if World.place().get("island", false) else "the wreck"))
		return
	if at_city:
		_leave_city()
		return
	if not forced and Horizon.aboard and not Horizon.all_there():
		_sounds.play("click", 0.5, 0.8)
		hud.no("Your mum and dad aren't aboard yet.")
		return
	if not forced and World.open and hold_used() > hold_space() + 0.01:
		_sounds.play("click", 0.5, 0.8)
		hud.no("She's too full to cast off. We've %s aboard and she takes %s, so something has to stay behind." % [_crates_word(hold_used()), _crates_word(hold_space())])
		start_talk("josie_too_full", [1] if Jobs.has_room(flight, "cargo") else [])
		# Once a crate's open there's nothing to carry back, so show what could go over the side.
		hands.open_throwing()
		return
	for c: Crate in _wreck_crates:
		if is_instance_valid(c) and not c.gone() and not c.hung and not c.carried and c.position.x > Ship.DECK_RIGHT + 30.0:
			winch.salvage_left.append(_wreck_crates[c])
			crates.erase(c)
			c.queue_free()
	_wreck_crates.clear()
	Ship.extra_deck = Rect2()
	grappled = false
	docked = false
	if Ship.in_wreck(player.position) or player.ladder >= 0 and player.position.x > Ship.DECK_RIGHT:
		# She's gone from round you, so you're out in the open on the end of your line.
		player.leave_ladder()
		player.in_hold = false
	_wreck.set_docked(false)
	hands.stuck_doors.clear()
	_wreck.visible = false
	_view.hide_wreck = false
	flight.set_speed = 0.0
	hud.say("You've cast off.", 3.5, "done")
	if World.open and hold_used() > _had_aboard + 0.01:
		start_talk("josie_heavy")


## Where the boiler went, and what that means.
func _boiler_words() -> String:
	var x: float = flight.boiler_x
	if flight.near_scoop:
		return "With your boiler by the scoop you'll gather more heat, but it tips you towards the gap."
	if absf(x) < 130.0:
		return "Your boiler's in the middle, so it keeps you level."
	return "Your boiler's on the %s, so it tips you that way." % ("left" if x < 0.0 else "right")


## Whether the boiler's pipe is inside the ship, where storms can't break it.
func _pipe_words() -> String:
	var outside: int = 0
	for p: Pipes.Piece in flight.pipes.pieces:
		if not Pipes.piece_inside(p.a, p.b):
			outside += 1
	if outside == 0:
		return "Its pipe runs inside, so storms can't break it."
	if outside == flight.pipes.pieces.size():
		return "Its pipe runs outside, which keeps it short but leaves it where storms can break it."
	return "Some of its pipe runs outside, where storms can break it."


# --- The voyage: from place to place, with the logbook and the save file ---

## What the logbook says to do now.
func objective() -> String:
	if World.open:
		return _sky_objective()
	if at_city and docked:
		return "You're tied up at %s. The mission office, the shipwright and the Flue station are along the boardwalk, and you can cast off from the wheel when you're ready." % City.NAME
	if World.ended:
		return _after_voyage()
	var p: Dictionary = World.place()
	if not World.is_wreck():
		return "Follow the beacon down to %s, at the bottom of the storm." % p["name"]
	var gives: String = p["gives"]
	if grow_here():
		var miss: String = grow_missing()
		if miss == "":
			return "You've salvaged enough to build a bigger ship out of this wreck. Go to the shipwright's board on the gangway and press %s." % hud.word_for("grab")
		return "This wreck is big enough to build a bigger ship from, and you still need %s. The crates on its deck are scrap once you've carried them across and opened them, and its strongbox will have papers in it." % miss
	if World.detour < 0 and World.consumed.has(World.index):
		return "Head for %s. %s" % [World.next_place()["name"], World.next_place()["found"]]
	if boiler_on_wreck():
		if docked:
			return "Cross to %s and open its big crate where it stands by holding %s, keeping an eye on your air." % [p["name"], hud.word_for("grab")]
		if grappled:
			return "Hauling %s alongside." % p["name"]
		var short: bool = flight.reach(World.at().x) < World.at().y
		var step: String = _first_dive(short)
		if step != "":
			return step
		if short:
			return "You don't have the heat to reach %s yet, so dive into the storm and scoop some up." % World.said(p["name"])
		if not Ship.HAS_CRANE:
			return "Follow the beacon to %s, then stop beside it and throw the line from the bow." % p["name"]
		return "Follow the beacon to %s, then stop beside it and throw the line from the bow." % p["name"]
	if next_seen:
		return "Head for %s. %s" % [World.next_place()["name"], World.next_place()["found"]]
	if gives == "boiler":
		if flight.boiler_built:
			return "Lay pipe from the tank to the boiler by pressing %s and choosing pipe." % hud.word_for("build")
		if flight.stores.has("boiler"):
			if Pipes.PREBUILT:
				return "Take the boiler to one of her two bed plates, in the hold by the tank or at the bow by the scoop, and press %s to bolt it down." % hud.word_for("build")
			return "Press %s to build the boiler wherever you want it." % hud.word_for("build")
		return "Unpack the boiler's crate: hold %s on it." % hud.word_for("grab")
	if World.pages.has(World.page_id()):
		return "Look for the next beacon."
	return "Unpack the crate from %s: hold %s on it." % [p["name"], hud.word_for("grab")]


## The first dive of a new voyage, one thing at a time: take the wheel, sink into the storm, lower the scoop, fill
## the tank, come back up. Each line is there until you've done what it says. After the first wreck the logbook
## goes back to its short lines, because by then you know how.
func _first_dive(short: bool) -> String:
	if World.index != 0 or World.detour >= 0:
		return ""
	var use: String = hud.word_for("grab")
	var keys: bool = hud.device == hud.Device.KEYS
	var sink: String = ("hold %s" % hud.word_for("down")) if keys else "pull the stick down"
	var rise: String = ("hold %s" % hud.word_for("up")) if keys else "push the stick up"
	var deep: bool = flight.in_storm() > 0.02
	var scoop: bool = flight.scoop_going_out()
	if Flight.SCOOP_FIXED:
		# Her scoop is bolted on, so there's nothing to lower: you fly the boat herself into the heat.
		if not short:
			if deep and Flight.AIR_HOLDS > 0.0 and flight.air_tank < flight.air_holds() * 0.7 and not _told.has("topped_up"):
				if flight.scoop_to == 1:
					if flight.flow_air > 0.05:
						_told["topped_up"] = true
					return "The lever's on oxygen. Steer her bow through a pale pocket of cloud to fill the oxygen tank, then pull the lever back to heat."
				return "That's enough heat to reach %s, but her oxygen's getting down. Before you climb, pull the lever by the tank over to oxygen and steer through a pale pocket of cloud." % World.said(World.place()["name"])
			return ("That's enough heat to reach %s. Take the wheel and %s to climb out of the storm." % [World.said(World.place()["name"]), rise]) if deep else ""
		if deep:
			if at_wheel:
				return "Her scoop's bolted under the bow, so steer the whole boat through the glowing currents and the tank will fill. Keep clear of the dark knots of cloud."
			return "Take the wheel and steer her through the glowing currents to fill the tank."
		if at_wheel:
			return "The heat is in the storm below, so %s to sink into it." % sink
		return "You don't have the heat to reach %s yet. %s and press %s to take it." % [World.said(World.place()["name"]), Ship.WHEEL_GO, use]
	if not short:
		if deep or scoop:
			if scoop:
				return "That's enough heat to reach %s. Tap %s on the scoop's reel to bring it in, then take the wheel and %s to climb out." % [World.said(World.place()["name"]), use, rise]
			return "That's enough heat to reach %s. Take the wheel and %s to climb out of the storm." % [World.said(World.place()["name"]), rise]
		return ""
	if scoop:
		if deep:
			if at_wheel:
				return "Steer so the scoop trails through the glowing currents, and the tank will fill. Keep clear of the dark knots of cloud."
			return "The scoop's down. Take the wheel and steer it through the glowing currents to fill the tank."
		if at_wheel:
			return "The scoop's down, but the heat is in the storm below, so %s to sink into it." % sink
		return "The scoop's down, but the heat is in the storm below. Take the wheel %s and %s to sink into it." % [Ship.WHEEL_WHERE, sink]
	if deep:
		if at_wheel:
			return "You're in the storm. Press %s to leave the wheel, then tap %s on the scoop's reel, out on the deck, to lower it." % [use, use]
		return "Tap %s on the scoop's reel, out on the deck, to lower it into the storm." % use
	if at_wheel:
		return "The heat is in the storm below, so %s to sink into it." % sink
	return "You don't have the heat to reach %s yet. %s and press %s to take it." % [World.said(World.place()["name"]), Ship.WHEEL_GO, use]


func _add_page(i: int) -> void:
	if not World.add_page(i):
		return
	# The wreck's findings come with its page.
	var finds: Dictionary = World.page_place(i).get("finds", {})
	for k: String in finds:
		flight.stores.add(k, int(finds[k]))
	_refresh_pages()


func _refresh_pages() -> void:
	hud.log_pages.clear()
	for i: int in World.pages:
		hud.log_pages.append({"name": World.page_place(i)["name"], "text": World.page_place(i)["log"]})


## Fitting what a wreck gave you shows the way to the next one.
func _on_fitted(_what: String) -> void:
	save_now()


## Opening a wreck's strongbox shows the way to the next one.
func _show_next() -> void:
	var ahead: int = World.side_here()
	if ahead >= 0 and World.index > 0 and (flight.sonar_built or World.SIDES[ahead].get("station", false)):
		_echo_note = 9.5
	if World.has_next() and not next_seen:
		next_seen = true
		_reveal = 9.0
		_sounds.play("bell", 0.7, 1.2)
		hud.say("There's a new beacon, for %s. %s" % [World.next_place()["name"], World.next_place()["found"]], 8.0)
	save_now()


var air_in_checks: bool = false
var bands_in_checks: bool = false
## The robot's older checks fly close to rough patches and were written before lightning.
var lightning_in_checks: bool = false
var _crackle: float = 0.0
## The robot's older checks lay their own pipe. A check that wants the built-in pipe sets this.
var prebuilt_in_checks: bool = false
var _air_warned: bool = false
var _blackout: float = 0.0


## Outside the cabin the storm mask goes on and its air runs down. Indoors it comes off and fills again.
func _step_air(dt: float) -> void:
	var whole: int = 0
	for part: int in Flight.Part.size():
		if not flight.broken(part):
			whole += 1
	hud.integrity = float(whole) / float(Flight.Part.size())
	_step_bubble(dt)
	hud.air_tank = flight.air_tank / flight.air_holds() if Flight.AIR_HOLDS > 0.0 else -1.0
	hud.air_tank_filling = flight.flow_air > 0.05
	if flight.flow_filter > 0.05:
		_tell("filter_room", "The filter room's cleaning up that foul air for us to breathe. It burns a little heat to do it.", 8.0, "chat")
	if flight.flow_foul > 0.05:
		_tell("foul_tank", "The foul air's going into its own tank, the green one. It's heavy, but the chemists in the city pay well for it.", 10.0)
	if flight.foul_holds() > 0.0 and flight.foul >= flight.foul_holds() - 0.01 and flight.scoop_to == 1 and flight.storm.foul_at(flight.scoop_at().x, flight.scoop_at().y) > 0.05:
		_tell("foul_full", "The foul air tank's full, and it's getting into our oxygen! Get the scoop out of the green.", 7.0, "danger")
	if flight.flow_ember > 0.05:
		_tell("ember_tank", "That's ember gas going into its own tank. Turn the burner all the way up and it burns for a hard climb, or the chandler will buy it.", 9.0, "chat")
	if flight.boost > 0.5:
		_tell("ember_boost", "Ember gas! Hold on!", 6.0, "chat")
	_ember_glow(dt)
	hud.air_stale = flight.stale > T.STALE_FREE
	hud.scoop_to = flight.scoop_to if Flight.AIR_HOLDS > 0.0 else -1
	if checking and not air_in_checks:
		return
	var at: Vector2 = player.feet() + Vector2(0, -12)
	var indoors: bool = false
	var helmet: bool = flight.fitted.has("helmet")
	var from: String = "Diving helmet" if helmet else "Storm mask"
	if in_bubble(at):
		indoors = true
		from = "Breath Bubble"
	for r: Rect2 in Ship.INDOORS:
		if r.has_point(at):
			indoors = true
			from = Ship.AIR_NAME
	# Under the city's bubble the air is good everywhere, on its promenade and on your own deck.
	if at_city and docked:
		indoors = true
		from = "%s's air" % _city.called()
	# The core has good air of its own, everywhere.
	if Planet.core(flight.height) > 0.9:
		indoors = true
		from = "Good air"
	# A ship with an oxygen tank: the good air by the tank is the tank's, and it runs down as you breathe it.
	var tanked: bool = Flight.AIR_HOLDS > 0.0 and indoors and from == Ship.AIR_NAME
	if tanked and flight.air_tank <= 0.0:
		tanked = false
		indoors = false
		from = "Diving helmet" if helmet else "Storm mask"
		_tell("oxygen_out", "The oxygen tank's empty! There's good air in the pale patches down in the storm. Pull the lever by the tank over to oxygen, and fly the scoop through one.", 9.0, "danger")
	elif tanked:
		flight.air_tank = maxf(0.0, flight.air_tank - dt * flight.stale_cost())
		if flight.in_storm() > 0.02 and World.index == 0:
			_tell("oxygen_start", "We're breathing from her oxygen tank now, the pale bar under the heat. Only those pale patches in the storm will fill it up again.", 8.0, "chat")
		if flight.air_tank < flight.air_holds() * T.AIR_TANK_LOW:
			_pipe_up("oxygen", "The oxygen's getting low!", true)
			_tell("oxygen_low", "The oxygen's getting low! Pull the lever by the tank over to oxygen, and fly the scoop through a pale patch in the storm.", 9.0, "danger")
		if flight.stale > 0.6:
			_tell("oxygen_stale", "The air tastes of smoke. We've scooped heat into the oxygen tank, and it'll clear if you keep out of the hot currents for a bit.", 8.0, "news")
	hud.air_from = from
	player.outside = not indoors
	_blackout = maxf(0.0, _blackout - dt)
	hud.blackout = _blackout
	if indoors:
		var gain: float = minf(1.0 - player.air, dt / T.AIR_REFILL)
		if tanked:
			# Topping your mask up comes out of the tank too.
			gain = minf(gain, flight.air_tank / T.AIR_SECONDS)
			flight.air_tank = maxf(0.0, flight.air_tank - gain * T.AIR_SECONDS)
		player.air = minf(1.0, player.air + gain)
		if player.air > 0.99:
			_air_warned = false
	else:
		player.air = maxf(0.0, player.air - dt / (T.AIR_SECONDS * (T.HELMET_AIR if helmet else 1.0)))
		if player.air < T.AIR_LOW and not _air_warned:
			_air_warned = true
			hud.robot("Your %s's nearly empty! Get back inside!" % ("helmet" if helmet else "mask"), true)
			hud.say("Your %s is nearly empty! Get back inside!" % ("helmet" if helmet else "mask"), 4.0, "danger")
		if player.air <= 0.0 and not player.overboard and not player.hauling:
			# Out of air: everything goes dark, and you come to on the cabin floor.
			player.wake_at(Ship.WAKE_AT)
			player.air = T.AIR_WAKE
			_blackout = 2.5
			hud.say("You blacked out out there, and I had to drag you in.", 5.0)
	player.head_kind = 0 if indoors else (2 if helmet else 1)
	hud.air = player.air
	hud.air_shown = not indoors or player.air < 0.99
	hud.air_outside = not indoors


## How big the Breath Bubble is now, from 0 (none) to 1. The storm squeezes it, and it needs heat in the tank.
var bubble: float = 0.0
var _bubble_view: Node2D
var _bubble_hit_wait: float = 0.0


func in_bubble(at: Vector2) -> bool:
	if bubble < 0.05:
		return false
	var off: Vector2 = (at - T.BUBBLE_AT) / (T.BUBBLE_SIZE * 0.5 * bubble)
	return off.length() < 0.96


func _step_bubble(dt: float) -> void:
	var want: float = 0.0
	if flight.bubble_built and flight.tank > 0.05:
		want = clampf(1.0 - T.BUBBLE_STORM * clampf(flight.in_storm() * 1.5, 0.0, 1.0) - T.BUBBLE_ROUGH * flight.rough, 0.3, 1.0)
		flight.tank = maxf(0.0, flight.tank - T.BUBBLE_HEAT * dt)
	bubble = move_toward(bubble, want, dt * 0.35)
	if want > 0.0 and not is_instance_valid(_bubble_view):
		_bubble_view = Shield.new()
		_bubble_view.size = T.BUBBLE_SIZE
		_bubble_view.pixel = 2.5
		_bubble_view.position = T.BUBBLE_AT
		_bubble_view.z_index = 7
		add_child(_bubble_view)
	elif want <= 0.0 and is_instance_valid(_bubble_view) and bubble < 0.06:
		_bubble_view.drop()
		_bubble_view = null
	if is_instance_valid(_bubble_view):
		_bubble_view.scale = Vector2.ONE * maxf(bubble, 0.05)
		# The storm drums on it.
		_bubble_hit_wait -= dt * (flight.rough * 3.0 + flight.in_storm())
		if _bubble_hit_wait <= 0.0:
			_bubble_hit_wait = randf_range(0.5, 1.4)
			if flight.rough > 0.05 or flight.in_storm() > 0.1:
				_bubble_view.hit(Vector2.from_angle(randf() * TAU) * T.BUBBLE_SIZE * 0.42)


func _step_voyage(dt: float) -> void:
	if checking and not voyage_in_checks:
		return
	if World.open:
		if not grappled and at_wheel and flight.in_storm() > 0.02 and flight.tank < flight.tank_holds() * 0.9 and flight.rough < 0.01:
			_play_once("current")
		if docked and not at_city and not _wreck_crates.is_empty() and not World.place().get("island", false) and hud.dialogue.is_empty():
			_play_once("wreck")
		_step_sky(dt)
		return
	# The first new beacon ends with a card. After you carry on, getting near the next place makes it the one you're at.
	# A side wreck on the way: stop beside it and it's the wreck you're at. Fly on and it's left behind.
	var side: int = World.side_here()
	if side >= 0 and next_seen and World.index > 0:
		var s_at: Vector2 = World.SIDES[side]["at"]
		if absf(s_at.x - flight.x) < World.SIDE_NEAR and absf(flight.speed) < flight.full_speed() * 0.4:
			_turn_aside(side)
	# Fly away from a raft and you're no longer moored to it. Come back and stop beside it, and you are again.
	if World.at_station() and absf(World.at().x - flight.x) > World.SIDE_NEAR + 20.0:
		World.detour = -1
		# Whatever was still on the wreck you'd left is there again.
		winch.salvage_left.assign(_salvage_kept)
		_salvage_kept.clear()
	if World.detour < 0 and absf(flight.speed) < flight.full_speed() * 0.4:
		for raft: int in World.stations():
			if (World.sides_done.has(raft) or int(World.SIDES[raft]["after"]) < World.index) and absf(float(World.SIDES[raft]["at"].x) - flight.x) < World.SIDE_NEAR:
				_moor_again(raft)
				break
	if World.ended and not World.home and World.detour < 0 and World.untold().is_empty():
		var down: Vector2 = Vector2(World.at().x - flight.x, World.at().y - flight.height)
		if absf(down.x) < T.LIGHT_NEAR and absf(down.y) < T.LIGHT_NEAR:
			_homecoming()
	var clear_of_side: bool = World.detour < 0 or absf(World.at().x - flight.x) > World.SIDE_NEAR + 20.0
	if (next_seen or World.detour >= 0) and clear_of_side and (_carried_on or World.index > 0 or not checking) and World.has_next() and absf(World.next_at().x - flight.x) < T.ARRIVE:
		_arrive()
	if not World.is_wreck() and not World.ended:
		var off: Vector2 = Vector2(World.at().x - flight.x, World.at().y - flight.height)
		if absf(off.x) < T.LIGHT_NEAR and absf(off.y) < T.LIGHT_NEAR:
			_finish()
	_save_wait -= dt
	if _save_wait <= 0.0 and can_save():
		save_now()


## A check can turn the voyage on, to try it.
var voyage_in_checks: bool = false


func _turn_aside(side: int) -> void:
	World.detour = side
	if World.at_station():
		# A raft has nothing to salvage, so the beacon stays on the next wreck. Its job board comes up in a moment.
		World.sides_done.append(side)
		_salvage_kept.assign(winch.salvage_left)
		winch.salvage_left.clear()
		_jobs_wait = 3.0
		_sounds.play("bell", 0.5, 1.6)
		if not _signal(side):
			hud.say("This is %s. %s" % [World.place()["name"], World.place()["found"]], 7.0)
		save_now()
		return
	next_seen = false
	winch.salvage_left.assign(range(World.salvage().size()))
	_told.erase("wreck")
	_told.erase("enough")
	_sounds.play("bell", 0.5, 1.6)
	hud.say("This is %s. %s" % [World.place()["name"], World.place()["found"]], 7.0)
	save_now()


## What was still on the wreck you're on the way from, kept while you're moored at a raft (a raft has no salvage).
var _salvage_kept: Array[int] = []


## Stopping beside a raft you've been to before moors you there again, so you can hand in what you promised.
func _moor_again(raft: int) -> void:
	World.detour = raft
	_salvage_kept.assign(winch.salvage_left)
	winch.salvage_left.clear()
	if not World.sides_done.has(raft):
		World.sides_done.append(raft)
	_jobs_wait = 3.0
	_sounds.play("bell", 0.5, 1.6)
	if not _signal(raft):
		hud.say("You're back beside %s, and somebody's waving you in." % World.place()["name"], 5.0)
	save_now()


## With the signal lamp, and the Deep Light found, a raft you stop beside is told it's safe to come down.
func _signal(raft: int) -> bool:
	if not World.ended or not flight.fitted.has("signal") or World.told.has(raft):
		return false
	World.told.append(raft)
	_jobs_wait = 9.0
	ship.signalling = 7.0
	_sounds.play("click", 0.6, 1.5)
	_sounds.play("bell", 0.7, 1.0)
	var left: Array[int] = World.untold()
	if left.is_empty():
		hud.say("You flash it across: it's warm below, it's safe, bring your homes. %s answers, and they're casting off to follow the others down." % _capital(String(World.SIDES[raft]["name"])), 9.0)
	else:
		hud.say("You flash it across: it's warm below, it's safe, bring your homes. %s answers, and they're casting off. That leaves %s to tell." % [_capital(String(World.SIDES[raft]["name"])), World.SIDES[left[0]]["name"]], 9.0)
	return true


## What the logbook says once the Deep Light is found: there are still people up here to tell.
func _after_voyage() -> String:
	if World.home:
		return "Everyone who stayed behind is moored at the Deep Light now, and you're free to keep flying, salvaging and building for as long as you like."
	var left: Array[int] = World.untold()
	if left.is_empty():
		return "The rafts have cast off for the Deep Light. Go back down and meet them there."
	if not flight.fitted.has("signal"):
		return "The flagship asked you to tell the others it's safe to come down. A signal lamp could carry that to the rafts, so look for one on the blueprints."
	var names: PackedStringArray = PackedStringArray()
	for raft: int in left:
		names.append(String(World.SIDES[raft]["name"]))
	return "Fly back up and stop beside %s, and your lamp will tell them it's safe to come down." % " and ".join(names)


func _capital(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1)


## Everyone you told has come down, and you've met them at the Deep Light.
func _homecoming() -> void:
	World.home = true
	_sounds.play("bell", 0.9, 0.8)
	_sounds.play("bell", 0.7, 1.2)
	var lines: Array[String] = _wrap("The rafts are here before you, lashed alongside the Ardent Lamp with their washing strung out in the warm air. Bess Holloway's little ones are running the flagship's deck, and Old Tam has a line over the side. The long table is set, and somebody has kept you a place.", 62)
	lines.append("")
	lines.append("You went down after the convoy, and then you went back for the rest.")
	lines.append("Everyone's home.")
	hud.end_pictures = false
	hud.end_carries_on = true
	choice = "end"
	hud.show_end("Home", lines)
	save_now()


func _arrive() -> void:
	World.advance()
	next_seen = false
	choice = ""
	winch.salvage_left.assign(range(World.salvage().size()))
	_told.erase("wreck")
	_told.erase("enough")
	_sounds.play("bell", 0.6, 1.4)
	hud.say("This is %s. %s" % [World.place()["name"], World.place()["found"]], 7.0)
	save_now()


## You've reached the last place. The voyage is done, and you can keep flying.
func _finish() -> void:
	World.ended = true
	_ending_shown = true
	_add_page(World.index)
	_sounds.play("bell", 0.9, 0.8)
	_sounds.play("boom", 0.5, 0.6)
	var lines: Array[String] = _wrap(World.place()["log"], 62)
	lines.append("")
	lines.append("You followed the convoy all the way down, and brought your home with you.")
	lines.append("Thank you for playing.")
	hud.end_pictures = false
	hud.end_carries_on = true
	choice = "end"
	hud.show_end(World.place()["name"], lines)
	save_now()


## Breaks a long line into shorter ones, at spaces.
func _wrap(text: String, most: int) -> Array[String]:
	var out: Array[String] = []
	var line: String = ""
	for word: String in text.split(" "):
		if line.length() + word.length() + 1 > most and line != "":
			out.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	if line != "":
		out.append(line)
	return out


## Closes the end card, and the voyage goes on.
func _carry_on() -> void:
	if checking and not voyage_in_checks:
		return
	choice = ""
	_carried_on = true
	going = 0.0
	diving = 0.0
	save_now()


## Nothing's in your hands, on the hook or half done, so the ship can be put back just as it is.
func can_save() -> bool:
	return (not checking and not hud.is_title_open() and hands != null and hands.held == null and hands.carrying() == null
		and not winch.is_loaded() and not grappled and not player.overboard and not player.hauling and choice == "")


func save_now() -> void:
	_save_wait = T.SAVE_EVERY
	if checking and not voyage_in_checks:
		return
	if hands != null and (hands.carrying() != null or winch.is_loaded()):
		# A crate in your hands or on the hook would be lost, so wait until it's down.
		_save_wait = 3.0
		return
	Save.write(self, save_file)


## Where the voyage is saved. A check uses a file of its own.
var save_file: String = Save.FILE


## What's kept about the trip itself, besides the ship: what you've been told, and what the ship's balanced for.
func trip_to_save() -> Dictionary:
	return {"next_seen": next_seen, "gathered": gathered, "breaks": breaks, "told": _told.keys(), "carried_on": _carried_on,
		"start_weight": _start_weight, "level_moment": _level_moment, "replaced": hands.replaced, "steady": steady,
		"at_city": at_city and docked, "pier": _city.pier, "talks": hud.talks_to_save()}


func trip_from_save(d: Dictionary) -> void:
	next_seen = bool(d.get("next_seen", false))
	gathered = bool(d.get("gathered", false))
	breaks = int(d.get("breaks", 0))
	_carried_on = bool(d.get("carried_on", false))
	_start_weight = float(d.get("start_weight", _start_weight))
	_level_moment = float(d.get("level_moment", _level_moment))
	hands.replaced = int(d.get("replaced", 0))
	if bool(d.get("at_city", false)):
		_city = _piers.get(String(d.get("pier", "ember")), _piers["ember"])
		_moor()
	_told = {}
	for k: Variant in d.get("told", []):
		_told[String(k)] = true
	hud.talks_from_save(d.get("talks", {}))
	_was_connected = flight.connected()
	_connected_for = 99.0 if _was_connected else 0.0
	_stores_was = flight.stores.describe()
	_ending_shown = World.ended
	_view.next_seen = 1.0 if next_seen else 0.0
	# The steady view is one of the settings now. Only the robot's checks still take it from the voyage.
	if not settings.live:
		set_steady(bool(d.get("steady", false)))
	_refresh_pages()


## Swaps the crates for the saved ones: {"kind", "at", "turn", "tied", "trim_x", "contents"} each.
func load_crates(rows: Array) -> void:
	for c: Crate in crates:
		c.queue_free()
	crates.clear()
	_wreck_crates.clear()
	for row: Variant in rows:
		var kind: Crate.Kind = Crate.NAMES.find(String(row["kind"])) as Crate.Kind
		var at: Vector2 = Vector2(float(row["at"][0]), float(row["at"][1]))
		var c: Crate = _add_crate(kind, at + Vector2(0, Crate.size_of(kind).y * 0.5))
		c.rotation = float(row["turn"])
		c.trim_x = float(row["trim_x"])
		c.tag = String(row.get("tag", ""))
		c.position = at
		if kind == Crate.Kind.FINDS and World.open:
			c.fill(row.get("contents", {}))
			c.crowns = int(row.get("crowns", 0))
		_bolt(c)
		if bool(row["tied"]):
			c.tie()
		c.reset_physics_interpolation()


# --- The title screen ---

func _on_continue() -> void:
	restart()
	if not Save.load_into(self, save_file):
		hud.tell("The saved voyage couldn't be read, so this is a new one.")
	else:
		_guided_already()
		hud.say("You're back! The logbook's on %s if you've forgotten where we were." % hud.word_for("logbook"), 5.0)
	get_tree().paused = false


func _on_new_voyage() -> void:
	Save.erase(save_file)
	new_voyage()
	get_tree().paused = false
	_play_once("opening")


## A fresh voyage. In the open sky it starts tied up at the city, in the ship you've just bought on credit.
func new_voyage() -> void:
	restart()
	if not World.open:
		return
	_moor()
	_told["guide_on"] = true
	hud.say("P4.RR.0T here. She's ours! Well, once we've paid off the %s." % OpenSky.money(flight.debt), 9.0)


## Saves, then goes back to the title screen.
func _on_title() -> void:
	hands.let_go()
	Save.write(self, save_file)
	get_tree().paused = true
	hud.show_title(Save.summary(save_file))
	_title_view()


## The game is stopped behind the title screen, so this keeps the sky alive there: the clouds drift, the planet
## sits where the title wants it, and the ship idles, rising and falling and rolling gently with her lamps
## swinging, her burners low and her propeller turning over.
func _title_tick() -> void:
	var on: bool = hud.is_title()
	_sky.title = 1.0 if on else 0.0
	ship.idling = on
	ship.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT
	if not on:
		return
	var dt: float = get_process_delta_time()
	_drift += dt * 14.0
	_dark.color = Color.WHITE
	var secs: float = Time.get_ticks_msec() * 0.001
	# With the steady view on, she stays level, as she does in flight.
	var roll: float = 0.0 if steady else deg_to_rad(2.2) * sin(secs * 0.55) + deg_to_rad(0.6) * sin(secs * 1.3)
	ship.lean = roll
	_sky.show_at(dt, flight.x, flight.height, Vector2.ZERO, _zoom, roll, roll, 0.0, true)
	var holder: Node2D = _front.get_parent()
	holder.position = get_viewport_rect().size * 0.5
	holder.rotation = 0.0
	holder.scale = Vector2.ONE * sqrt(_zoom / T.ZOOM_HOME)
	var mat: ShaderMaterial = _front.material
	mat.set_shader_parameter("drift", Vector2(_drift, 0))
	mat.set_shader_parameter("lift", 0.0)
	mat.set_shader_parameter("storm", 0.0)
	mat.set_shader_parameter("cover", 1.0)
	mat.set_shader_parameter("flash", 0.0)
	_camera.position = Vector2(560.0, 60.0 + sin(secs * 0.7) * 18.0)
	_camera.rotation = -roll
	_camera.force_update_scroll()


## The title screen looks at the whole ship from far off, on the left, with the sky around it.
func _title_view() -> void:
	_zoom = 0.5
	_camera.zoom = Vector2(_zoom, _zoom)
	_camera.rotation = 0.0
	_camera.position = Vector2(560.0, 60.0)
	if not get_tree().process_frame.is_connected(_title_tick):
		get_tree().process_frame.connect(_title_tick)
	_camera.force_update_scroll()


# --- The open sky: jobs from the city's board, wrecks they put in the sky, money, and the shipyard ---

## A strongbox on an island in the open sky is the cache somebody left there: it's filled with what the island's
## "cache" says (open_sky.gd).
func _fill_cache(c: Crate) -> void:
	if not World.open or c.kind != Crate.Kind.FINDS:
		return
	var cache: Dictionary = World.place().get("cache", {})
	if cache.is_empty():
		return
	c.fill(cache.get("stores", {}))
	c.crowns = int(cache.get("crowns", 0))


## A crate from the wreck you're working that's kept whole: the patron's crate, or the ship plans.
func _tag_for(i: int) -> String:
	if not World.open or i >= World.salvage().size():
		return ""
	match String(World.salvage()[i][0]):
		"module":
			return StormView._module_tag(World.salvage()[i])
		"parcel":
			return "job:" + String(World.place()["job"])
		"ship_plans":
			return "ship:%d" % int(World.place().get("plans", 0))
	return ""


## Which kept-whole crates you have with you: aboard, in your hands, or set down on the city's quay. Ones still
## standing on a wreck's deck don't count yet.
func _count_aboard() -> void:
	Jobs.aboard.clear()
	for c: Crate in crates:
		if c.gone() or c.tag == "":
			continue
		if _wreck_crates.has(c) and c.position.x > Ship.DECK_RIGHT + 30.0 and not c.carried:
			continue
		Jobs.aboard.append(c.tag)


## Points the beacon at another place in the sky (0 is home), keeping count of what's left on the one you leave.
func _aim(id: int) -> void:
	if id == World.target:
		return
	var was: Dictionary = World.live_place(World.target)
	if not was.is_empty():
		was["left"] = winch.salvage_left.duplicate()
	World.target = id
	winch.salvage_left.clear()
	var p: Dictionary = World.live_place(id)
	if not p.is_empty():
		for i: Variant in p["left"]:
			winch.salvage_left.append(int(i))
	_told.erase("wreck")
	_told.erase("enough")


## The place the beacon should be on next: the first job still waiting on something from its wreck, or home.
func _next_target() -> int:
	for key: String in flight.jobs:
		if Jobs.state(flight, key) == Jobs.TAKEN and Jobs.job(key).has("raft"):
			return World.raft_target(String(Jobs.job(key)["raft"]))
	for key: String in Jobs.errands(flight):
		if Jobs.job(key)["city"] != "ember":
			return _errand_target(key)
	for p: Dictionary in World.live:
		var key: String = String(p["job"])
		if Chapters.JOBS.has(key) and not _chapter_at_wreck(key):
			continue
		if Jobs.state(flight, key) == Jobs.TAKEN and Jobs.to_fetch(flight, key):
			return int(p["id"])
	if _chapter_on("kite") != "":
		return World.KITE
	if Jobs.state(flight, "the_night") == Jobs.TAKEN and _told.has("night_won") and Planet.core(flight.height) > 0.5:
		for p: Dictionary in World.live:
			if Horizon.here(p):
				return int(p["id"])
	if Jobs.state(flight, "the_night") == Jobs.TAKEN and Jobs.missing(flight, "the_night") != "":
		return World.NIGHT
	if _chapter_on("raft") != "":
		return World.raft_target(_post_raft())
	# The story waits its turn behind a job you've picked up.
	for key: String in Chapters.JOBS:
		var town: String = Chapters.JOBS[key]["town"]
		if Jobs.state(flight, key) == Jobs.TAKEN and Jobs.missing(flight, key) != "" and World.heard.has(town) and (town != "elsewhere" or World.wander.has("known")):
			return Cities.target_of(town)
	return 0


## Which way a place lies from the city, in a few words.
func _bearing(at: Vector2) -> String:
	var side: String = "east" if at.x > City.AT.x else "west"
	var depth: String = "above the city" if at.y > City.AT.y + 15.0 else ("well down in the weather" if at.y < T.STORM_TOP else "a little below the city")
	return "out to the %s, %s" % [side, depth]


func _job_taken(key: String) -> void:
	if not World.open:
		return
	var j: Dictionary = Jobs.job(key)
	if j.has("raft"):
		_aim(World.raft_target(String(j["raft"])))
		hud.say("I've put %s on the dial, %s." % [String(World.place()["name"]), _bearing(World.at())], 8.0)
		return
	if not j.has("wreck") or Chapters.JOBS.has(key):
		return
	var before: int = World.target
	var id: int = World.add_job_place(j)
	World.target = before
	_aim(id)
	hud.say("I've put %s on the dial, %s." % [String(World.place()["name"]), _bearing(World.at())], 8.0)


func _job_done(key: String) -> void:
	if not World.open:
		return
	for c: Crate in crates:
		if c.tag == "job:" + key and not c.gone():
			crates.erase(c)
			_wreck_crates.erase(c)
			if player.held == c:
				hands.let_go()
			c.queue_free()
			break
	var p: Dictionary = World.place_for_job(key)
	if not p.is_empty():
		if World.target == int(p["id"]):
			_aim(0)
		World.remove_place(int(p["id"]))
	_aim(_next_target())


## The soup's hot when you leave, because Odile keeps it on the stove while you're at the pier. After that it cools.
func _step_soup(dt: float) -> void:
	if at_home():
		flight.soup = 1.0
	elif Jobs.trip_taken(flight, "soup") != "":
		flight.soup = maxf(0.0, flight.soup - dt / OpenSky.SOUP_COLD_IN * (OpenSky.SOUP_KEEPS if flight.height < T.STORM_TOP else 1.0))


# --- Chapters: the trouble each city's in, and what you came for (chapters.gd) ---

const Chapters := preload("res://chapters.gd")
const Design := preload("res://design.gd")
const CHAPTER := "chapter"
## What somebody still has to say, a bubble at a time, and who they are.
var _chapter_lines: Array[String] = []
var _chapter_who: Dictionary = {}
## They say they still need something once each time you come up to them.
var _chapter_short: String = ""


## Voyages that were past this part of the story before it was written find everything working.
func _past_highstair() -> bool:
	return Jobs.state(flight, "call_home") != Jobs.NEW or not World.open


func _furnace_lit() -> bool:
	return Jobs.state(flight, "h_furnace") == Jobs.DONE or _past_highstair()


func _hoist_works() -> bool:
	return Jobs.state(flight, "h_hoist") == Jobs.DONE or _past_highstair()


func _air_brought() -> bool:
	return Jobs.state(flight, "c_air") == Jobs.DONE or _past_highstair()


## Whether a chapter job's been seen to. A ship that already has a weight or a sail doesn't need to be given one.
func _chapter_has(key: String) -> bool:
	return Jobs.state(flight, key) == Jobs.DONE or key == "c_weight" and Flight.HAS_SINKER or key == "e_sail" and Flight.HAS_SAIL


## Whether the step you're on in a chapter job is out at its wreck.
func _chapter_at_wreck(key: String) -> bool:
	var at: int = int(flight.chapter.get(key, 0))
	if at >= Chapters.JOBS[key]["steps"].size():
		return Chapters.JOBS[key].get("board", false) and Jobs.job(key).get("fetch", false)
	var step: Dictionary = Chapters.step(key, at)
	return step["kind"] == "rescue" or step.get("bring", false) and not Jobs.aboard.has("job:" + key)


## What to do about a step. Once you've got what they want aboard, it's to take it to them.
func _chapter_todo(key: String, step: Dictionary) -> String:
	if step.get("bring", false) and not _chapter_at_wreck(key):
		return step["then"]
	return step["dark"] if step.has("dark") and not _has_lamp() else step["todo"]


## The job you've taken that's on a step of this kind now, or "".
func _chapter_on(kind: String) -> String:
	for key: String in Chapters.JOBS:
		if Jobs.state(flight, key) == Jobs.TAKEN and Chapters.step(key, int(flight.chapter.get(key, 0))).get("kind", "") == kind:
			return key
	return ""


## The raft something's to be passed across to, or "".
func _post_raft() -> String:
	var key: String = _chapter_on("raft")
	return "" if key == "" else String(Chapters.step(key, int(flight.chapter.get(key, 0)))["raft"])


## The job with something for the raft you're beside, or "".
func _post_here() -> String:
	return _chapter_on("raft") if _raft >= 0 and String(OpenSky.RAFTS[_raft]["key"]) == _post_raft() else ""


## The neighbour's got their parcel, and they've been watching to see which way home went.
func _hand_over_post() -> void:
	var key: String = _post_here()
	var says: String = Chapters.step(key, int(flight.chapter.get(key, 0)))["says"]
	_sounds.play("clunk", 0.6, 0.9)
	_fx.poof(Vector2(Ship.LINE_AT.x, -40.0))
	hud.tell(says + " " + _word_of_elsewhere())
	_rumour_in = -1.0
	_next_chapter_step(key)
	hands.raft_trade = _raft_word()


# --- The night the storm opens (night.gd) ---

const Night := preload("res://night.gd")
const Horizon := preload("res://horizon.gd")
var _night: Night = null


func _step_night(dt: float) -> void:
	if Jobs.state(flight, "the_night") != Jobs.TAKEN:
		if _night != null:
			_end_night()
		return
	var at: Vector2 = Vector2(flight.x, flight.height)
	if _night == null:
		_night = Night.new()
		_view.night = _night
		if _told.has("night_open"):
			_night.already_open(_told.has("night_won"), at)
		if _told.has("night_out"):
			_night.already_out()
			if not _told.has("scene_homecoming"):
				Horizon.stand_aboard(_dads_spot(), _mums_spot())
		elif _told.has("night_won"):
			_light_the_lamp()
			if _told.has("night_shuts"):
				_night.towing = _told.has("vender_towed")
				_night.vender = at + Night.ASTERN
				_night.shut()
				Horizon.stand_aboard(_dads_spot(), _mums_spot())
	if get_tree().paused:
		return
	if not docked and flight.height > Night.LOWEST_WAIT and flight.x < -500.0:
		start_talk("nora_night")
	match _night.step(dt, at, flight.pace(), docked):
		"gathers":
			hud.say("This is the place. The storm doesn't look like it's going to stop for anybody.", 7.0, "chat")
		"opens":
			_told["night_open"] = true
			start_talk("josie_opens")
			save_now()
		"vender":
			start_talk("vender_night")
		"race":
			_sounds.play("bell", 0.6, 1.0)
		"won":
			_told["night_won"] = true
			_light_the_lamp()
			start_talk("vender_lost")
			save_now()
		"lost":
			_night_lost()
			return
		"hurry":
			start_talk("gesta_hurry")
		"reached":
			_carried_out()
		"climb":
			_sounds.play("thunder", 1.0, 0.8)
			_bump(0.6)
			start_talk("gesta_climb")
		"caught":
			_thrown_back()
			return
		"out":
			_told["night_out"] = true
			flight.draught = 0.0
			flight.sinker = 0.0
			flight.trim_to(flight.height + 6.0)
			_sounds.play("thunder", 1.0, 0.7)
			_bump(0.8)
			start_talk("gesta_out")
			start_talk("artimus_soup")
			if _night.towing:
				_sounds.play("unrope", 0.6, 0.9)
				start_talk("vender_thanks")
			_aim(_next_target())
			save_now()
	var clear: float = _night.keep(at)
	if absf(clear - flight.x) > 0.01:
		var way: float = signf(clear - flight.x)
		if _night.clipped <= 0.0 and _night.stage in ["race", "climb"]:
			_sounds.play("boom", 0.6, 1.2)
			_bump(0.35)
		_night.clipped = Night.CLIP_TIME
		flight.x = clear
		flight.speed = way * maxf(2.0, absf(flight.speed) * 0.4)
		flight.set_speed = 0.0
	flight.storm.hush = _night.hush_at(flight.x)
	flight.way_down = _night.over()
	flight.ground = Planet.CORE if flight.way_down or flight.height < Planet.GROUND - 1.0 else Planet.GROUND
	flight.draught = _night.fall(at, flight.pace()) * (1.0 if _night.stage == "race" else -1.0) if _night.stage in ["race", "climb"] else 0.0
	_step_shutting(dt)
	hands.vender_close = not docked and not grappled and _night.can_tow(at)
	music.quiet = flight.storm.hush > 0.3


## His parents' ship is down there, and she's what you can tie up to. Nothing points at her: you look for her lamp.
func _light_the_lamp() -> void:
	World.add_horizon()
	Horizon.settle(_met_parents())
	_aim(_next_target())


# --- His mum and dad, aboard the Pneuma Horizon (horizon.gd) ---

## What they say when you first come aboard, one after the other. Walk off in the middle and they pick it up when you're back.
const MEETING: Array[String] = ["artimus_p4", "gesta_look", "artimus_chin", "gesta_ansel", "artimus_pumpkin"]
## And what each of them has to say afterwards, where you find them.
const THEN: Dictionary[String, String] = {"gesta": "gesta_stuck", "artimus": "artimus_gems"}


func _met_parents() -> bool:
	return _told.has("talk_" + MEETING[-1])


func _step_parents(dt: float) -> void:
	if Horizon.aboard or not docked or _wreck == null or not Horizon.here(World.place()):
		return
	var you: float = player.position.x - _wreck.position.x
	Horizon.walk(dt, you if on_wreck() else INF)
	# They're up in the cabin and on the deck, so they don't talk to you through the floor.
	if not on_wreck() or not hud.dialogue.is_empty() or get_tree().paused or absf(player.feet().y - _wreck.position.y - Horizon.FLOOR) > 40.0:
		return
	if not _met_parents():
		for key: String in MEETING:
			if _told.has("talk_" + key):
				continue
			if absf(you - Horizon.folk_at["artimus"]) < (TALK_NEAR if key == MEETING[0] else TALK_FAR * 0.6) and start_talk(key):
				if key == MEETING[0]:
					mate.speak("happy")
					Horizon.folk_to["gesta"] = Horizon.COMES_TO
				elif key == MEETING[-1]:
					_after_talk[key] = _parents_part
			return
		return
	if THEN.values().all(func(key: String) -> bool: return _told.has("talk_" + key)):
		if _night != null and _night.stage == "down":
			_start_shutting()
		return
	# In case you walked off before the end of it.
	if Horizon.folk_to != Horizon.AFTER:
		_parents_part()
	for who: String in THEN:
		if absf(you - Horizon.folk_at[who]) < TALK_NEAR and absf(Horizon.folk_to[who] - Horizon.folk_at[who]) < 2.0 and start_talk(THEN[who]):
			return


## She goes back to the forge, and he goes out on deck.
func _parents_part() -> void:
	Horizon.folk_to = Horizon.AFTER.duplicate()


# --- The way out (night.gd) ---

var _rumble: float = 0.0
## His mum and dad, when they're on your ship.
var _kin: Node2D = Node2D.new()


func _draw_kin() -> void:
	var t: float = Time.get_ticks_msec() * 0.001
	if _night != null and Horizon.aboard or _told.has("scene_homecoming"):
		Horizon.draw_folk(_kin, 1.0, t)
	if _night != null and _night.towing and _night.stage != "out":
		# The line goes over your bow and down to Vender's deck.
		var from: Vector2 = Ship.LINE_AT + Vector2(6.0, -16.0)
		var to: Vector2 = (StormView.offset_to(flight, _night.vender) + Vector2(80.0, 58.0)).rotated(-flight.lean)
		var sag: Vector2 = (from + to) * 0.5 + Vector2(26.0 + sin(t * 1.7) * 7.0, 20.0)
		var rope: PackedVector2Array = PackedVector2Array()
		for i: int in 17:
			var q: float = float(i) / 16.0
			rope.append(from.lerp(sag, q).lerp(sag.lerp(to, q), q))
		_kin.draw_polyline(rope, Color("2a1d22"), 5.0)
		_kin.draw_polyline(rope, Color("b89a6a"), 2.5)


## They live in the city now. They're on the pier whenever it's in sight, with something to say the first time you stop by them.
func _step_family(dt: float) -> void:
	if not scene.on and _piers.has("ember"):
		_piers["ember"].lander.here = World.open and _told.has("scene_homecoming")
	if scene.on or not World.open or not _told.has("scene_homecoming"):
		return
	var home: Node2D = _piers["ember"]
	if not Horizon.folk_at.has("nora"):
		Horizon.go_home()
	_kin.position = home.position
	_kin.visible = home.visible
	var near: bool = at_home() and absf(player.position.y - home.position.y) < 90.0
	var you: float = player.position.x - home.position.x
	Horizon.walk(dt, you if near else INF)
	_kin.queue_redraw()
	if not at_home() or not hud.dialogue.is_empty() or get_tree().paused:
		return
	if near:
		for who: String in Horizon.AT_HOME:
			if absf(you - Horizon.folk_at[who]) < TALK_NEAR and start_talk(who + "_home"):
				return
	# It's a call, so it waits until you're back at your own radio.
	if not hud.away and Jobs.state(flight, "the_night") == Jobs.DONE:
		_vender_squares_up()


const VENDER_PAYS := 300


## He can't stand owing people. If you left him down there, he only lets you know he got out.
func _vender_squares_up() -> void:
	if not _told.has("vender_towed"):
		start_talk("vender_back")
	elif _told.has("vender_paid"):
		return
	elif flight.debt > 0:
		if start_talk("vender_debt"):
			_told["vender_paid"] = true
			_told["ev_paid"] = true
			flight.debt = 0
			_sounds.play("clang", 0.5, 1.3)
			save_now()
	elif start_talk("vender_coin"):
		_told["vender_paid"] = true
		flight.money += VENDER_PAYS
		_sounds.play("clink", 0.6, 1.1)
		save_now()


## Where his mum and dad stand on your ship.
func _dads_spot() -> float:
	return Ship.LINE_AT.x - 112.0


func _mums_spot() -> float:
	return Ship.WAKE_AT.x + 62.0


## Once they've both said their piece, it starts to shut and they come over to your ship.
func _start_shutting() -> void:
	_told["night_shuts"] = true
	_night.shut()
	_rumble = 6.0
	_sounds.play("thunder", 0.9, 0.6)
	_bump(0.5)
	Horizon.come_aboard(_wreck.position.x, _dads_spot(), _mums_spot())
	start_talk("gesta_shutting")
	save_now()


## It gets louder the longer you leave it.
func _step_shutting(dt: float) -> void:
	if Horizon.aboard:
		_kin.position = Vector2.ZERO
		_kin.visible = true
		_kin.queue_redraw()
		Horizon.walk(dt, player.position.x if not on_wreck() else INF)
		if _night.stage == "shuts" and Horizon.all_there() and hud.dialogue.is_empty():
			start_talk("artimus_aboard")
		if _night.stage == "shuts" and not docked and not grappled:
			_vender_calls()
	if not _night.stage in ["shuts", "climb"]:
		return
	_rumble -= dt
	if _rumble <= 0.0:
		var near: float = 1.0 if _night.stage == "climb" else 1.0 - _night.left() / Night.STAYS
		_rumble = lerpf(16.0, 2.5, near) * _rng.randf_range(0.8, 1.2)
		_sounds.play("thunder", lerpf(0.35, 1.0, near), lerpf(0.55, 0.8, near))
		_bump(lerpf(0.08, 0.4, near))


## Vender's in trouble. You hear about it once you've let go of the Horizon.
func _vender_calls() -> void:
	if start_talk("vender_hit"):
		start_talk("artimus_vender")
		start_talk("gesta_line")


## You've thrown him a line, and he comes up with you.
func _grapple_vender() -> void:
	_night.towing = true
	_told["vender_towed"] = true
	_sounds.play("clang", 0.5, 0.8)
	_bump(0.2)
	start_talk("vender_line")
	save_now()


## You stopped too long. His dad's carried you aboard and they've let her go.
func _carried_out() -> void:
	hands.let_go()
	_cast_off(true)
	Horizon.stand_aboard(_dads_spot(), _mums_spot())
	player.wake_at(Ship.WAKE_AT)
	_blackout = 2.5
	start_talk("artimus_carried")


## It caught you on the way up. It goes dark, and you're back at the bottom with everything you had, and full tanks.
func _thrown_back() -> void:
	hands.let_go()
	_sounds.play("boom", 0.9, 0.8)
	_bump(0.8)
	_blackout = 3.0
	flight.draught = 0.0
	flight.speed = 0.0
	flight.climb_speed = 0.0
	flight.set_speed = 0.0
	flight.height = Night.FINISH
	flight.x = Night.centre(flight.height)
	flight.left = 0.0
	flight.right = 0.0
	flight.set_left = 0.0
	flight.set_right = 0.0
	flight.sinker = clampf((flight.floats_at(0.0) - flight.height) / (flight.floats_at(0.0) - Planet.CORE), 0.0, 1.0)
	flight.tank = flight.tank_holds()
	flight.air_tank = flight.air_holds()
	_night.shut()
	player.wake_at(Ship.WAKE_AT)
	for key: String in ["talk_gesta_caught", "talk_gesta_climb"]:
		_told.erase(key)
	start_talk("gesta_caught")


## Puts the sky back as it was.
func _end_night() -> void:
	_night = null
	_view.night = null
	Horizon.aboard = false
	if hands != null:
		hands.vender_close = false
	_kin.queue_redraw()
	flight.storm.hush = 0.0
	flight.ground = Planet.GROUND
	flight.way_down = false
	flight.draught = 0.0
	music.quiet = false


## He got there first. It goes dark, and you're tied up at home before you set off, with everything you had.
func _night_lost() -> void:
	start_talk("vender_won")
	_end_night()
	hands.let_go()
	_blackout = 4.0
	for key: String in ["night_open", "talk_nora_night", "talk_josie_opens", "talk_vender_night", "talk_vender_won", "talk_greta_slow", "talk_greta_ready"]:
		_told.erase(key)
	flight.sinker = 0.0
	flight.speed = 0.0
	flight.climb_speed = 0.0
	flight.set_speed = 0.0
	flight.x = City.AT.x
	flight.height = City.AT.y
	flight.tank = flight.tank_holds()
	flight.air_tank = flight.air_holds()
	flight.trim_to(City.AT.y)
	_city = _piers["ember"]
	_moor()
	player.wake_at(Ship.WAKE_AT)
	save_now()
	hud.talk_over.connect(func(_key: String) -> void: _greta_on_speed(), CONNECT_ONE_SHOT)


## Greta tells you whether she's fast enough yet.
func _greta_on_speed() -> bool:
	if Jobs.state(flight, "the_night") != Jobs.TAKEN or not at_home() or _told.has("night_won"):
		return false
	return start_talk("greta_ready" if flight.pace() >= Night.VENDER - 0.005 else "greta_slow")


## What to do about it.
func _night_step() -> String:
	match _night.stage:
		"gathers":
			return "Wait up here, over the weather."
		"open":
			if not _night.over():
				return "Get back up over the way down. It's far out west."
			return "Take her down the shaft. Captain Vender goes when you do."
		"race":
			return "Get to the bottom before Captain Vender. Stay in the middle, where the air's quickest."
		"shuts":
			if docked:
				return "The storm's shutting. Get what you can carry back to your ship, and cast off."
			if _night.towing:
				return "Take her up the shaft. You've Captain Vender on a line."
			return "Get under the shaft and go up. Captain Vender's there, if you want to throw him a line."
		"climb":
			return "Stay ahead of the storm. The air's quickest in the middle."
		"out":
			return "Tell Josie what's past the bottom of her chart." if _told.has("scene_homecoming") else "Take your mum and dad home to Ember Reach."
		"down":
			if docked and Horizon.here(World.place()):
				if not on_wreck():
					return "Go aboard her."
				for who: String in THEN:
					if not _told.has("talk_" + THEN[who]):
						return "Talk to your mum and dad."
				return "Take whatever rooms you can carry."
			if absf(World.at().x - flight.x) < 45.0 and Horizon.here(World.place()):
				return "Stop beside her and throw the line."
			return "Look for a light."
	return "Fly far out west, past Highstair, and wait up high over the weather."


# --- The fast winds, and the race for the kite (planet.gd's WINDS, chase.gd) ---

const Chase := preload("res://chase.gd")
var _chase: Chase = null


func _step_wind() -> void:
	if not World.open:
		return
	_step_night(get_process_delta_time())
	if flight.sail_blown:
		flight.sail_blown = false
		_sounds.play("unrope", 0.7, 0.6)
		hud.say("That blew the sail in. It wants smoother air than this.", 5.0, "chat")
	var blows: float = Planet.wind(flight.height)
	if absf(blows) > 0.5 and not docked and not grappled:
		var side: String = "east" if blows > 0.0 else "west"
		if Flight.HAS_SAIL:
			_tell("wind_sail_" + side, "This is the wind that blows %s. Let the sail out at the mast and it'll carry us." % side, 7.0, "chat")
		else:
			_tell("wind_" + side, "There's a fast wind up here, blowing %s. It'd take us right across the sky if we had something to catch it with." % side, 8.0, "chat")
	_step_chase(get_process_delta_time())


func _step_chase(dt: float) -> void:
	var key: String = _chapter_on("kite")
	if key == "":
		_chase = null
		_view.chase = null
		return
	if get_tree().paused or not _chapter_lines.is_empty():
		return
	if _chase == null:
		_chase = Chase.new()
		# It goes up from the end of the pier, or it's a little way ahead if you've come back to a voyage half way through.
		var pier: Vector2 = World.pier_at("elsewhere")
		_chase.wait_at(pier.x + 90.0 if pier != Vector2.INF and absf(pier.x - flight.x) < 300.0 else flight.x + 130.0)
		_view.chase = _chase
	if docked or grappled:
		World.kite_at = _chase.at
		return
	match _chase.step(dt, Vector2(flight.x, flight.height)):
		"off":
			_sounds.play("whoosh", 0.7, 1.4)
			if not start_talk("vender_race"):
				hud.say("There it goes! Keep up with it!", 4.0, "news")
		"turned":
			hud.say("The other wind's caught it, and it's coming back over the top! It's blowing west up there.", 7.0, "news")
		"gust":
			_sounds.play("whoosh", 0.7, 1.4)
			hud.say("I had my fingers on it! That was a gust, and there it goes again.", 5.0, "news")
		"tail":
			_sounds.play("unrope", 0.7, 1.4)
			hud.say("Vender nearly had it! He's only got a bit of its tail, and it's away again.", 6.0, "news")
		"lost":
			hud.say("We've lost sight of the kite. It'll be further along in the wind that blows east.", 6.0, "chat")
		"caught":
			_sounds.play("bell", 0.6, 1.3)
			_bump(0.15)
			_fx.poof(Vector2(Ship.LINE_AT.x, -60.0))
			hud.say("Got it! It's got sums all over it, and two moons in the corner. Josie will want to see this.", 8.0, "news")
			_next_chapter_step(key)
			_chase = null
			_view.chase = null
			start_talk("vender_beaten")
			return
	World.kite_at = _chase.at


## What to do about the kite just now.
func _kite_step(key: String) -> String:
	if not _chapter_lines.is_empty():
		return "Hear what the child with the kite has to say."
	if docked or _chase == null:
		return Chapters.step(key, int(flight.chapter.get(key, 0)))["todo"]
	var blows: float = Planet.wind(flight.height) * _chase.way
	if blows <= 0.0:
		return "The kite's in the wind that blows %s, at about %s feet. Get up there after it." % ["east" if _chase.way > 0.0 else "west", "6,000" if _chase.way > 0.0 else "6,400"]
	if Flight.HAS_SAIL and not flight.sail_up:
		return "Let the sail out at the mast, and the wind will carry you."
	return "Catch the kite up, and keep right beside it until you've got hold of it."


## Whoever you've fetched off a cold ship, until you've taken them in: their painted number, or -1.
func _chapter_rider() -> int:
	for key: String in Chapters.JOBS:
		if Jobs.state(flight, key) != Jobs.TAKEN:
			continue
		var at: int = int(flight.chapter.get(key, 0))
		if at > 0 and Chapters.step(key, at - 1).get("kind", "") == "rescue":
			return int(Chapters.step(key, at - 1)["rider"])
	return -1


## The chapter job that has something for you to do now, or "". The page comes last, when you've asked for it and they can see who you are.
func _chapter_job(town: String) -> String:
	if Jobs.learning(flight):
		return ""
	for key: String in Chapters.JOBS:
		var c: Dictionary = Chapters.JOBS[key]
		if _past_highstair() and (not key in ["h_lamp", "c_weight", "c_rod", "c_battery", "e_post", "e_mast", "e_sail"] or key == "c_weight" and Flight.HAS_SINKER):
			continue
		# A ship that has the thing already isn't offered another.
		var begun: bool = int(flight.chapter.get(key, 0)) > 0
		if not begun and (key == "c_rod" and flight.fitted.has("rod") or key == "c_battery" and Jobs.has_room(flight, "storm") or key in ["c_drum", "c_weight"] and Flight.HAS_SINKER or key in ["e_mast", "e_sail"] and Flight.HAS_SAIL):
			continue
		if c["town"] != town or Jobs.state(flight, key) == Jobs.DONE or int(flight.chapter.get(key, 0)) >= c["steps"].size():
			continue
		if c.get("board", false) and Jobs.state(flight, key) != Jobs.TAKEN:
			continue
		if c["after"] != "" and not _chapter_has(c["after"]) and (not _past_highstair() or c["town"] == "elsewhere") or c.has("needs") and not _chapter_has(c["needs"]):
			continue
		return key
	return ""


func _step_chapters() -> void:
	_step_clues()
	var low: City = _piers.get("high_low")
	if low != null:
		low.cold = World.open and not _furnace_lit()
		low.spits.clear()
		for i: int in _joints_left():
			low.spits.append(Vector2(Chapters.RAIL_X, -(Chapters.JOINTS[i] - low.place().y) * T.UNIT))
	var fire: City = _piers.get("cinder")
	if fire != null:
		fire.faint = World.open and not _air_brought()
	# Greta hasn't got a sinking weight to sell until Cinder's made you one.
	Design.LOCKED.assign([] if not World.open or _past_highstair() or _chapter_has("c_weight") else ["sinker"])
	# Nor a sail until somebody in Elsewhere has.
	if World.open and not _chapter_has("e_sail"):
		Design.LOCKED.append("sail")
	_step_rescue()
	_step_needle()
	var here: String = _city.town["key"] if at_city and docked else ""
	var job: String = _chapter_job(here) if here != "" else ""
	var step: Dictionary = Chapters.step(job, int(flight.chapter.get(job, 0))) if job != "" else {}
	var talking: bool = not _chapter_lines.is_empty() or hud.passer != "" and _passer_pier == CHAPTER
	for key: String in _piers:
		var c: City = _piers[key]
		c.waiting = {}
		if talking and c == _city and not _chapter_who.is_empty():
			c.waiting = {"who": _chapter_who["who"], "x": _chapter_who["x"], "busy": true}
		elif not talking and step.get("kind", "") == "talk" and step["pier"] == key:
			c.waiting = {"who": step["who"], "x": step["x"]}
	if here == "" or player.position.x <= Ship.DECK_RIGHT or absf(player.position.y - _city.position.y) > 180.0:
		if talking:
			_chapter_lines.clear()
			hud.hush_passer()
		_chapter_short = ""
		return
	if hud.passer != "" and _passer_pier == CHAPTER:
		hud.passer_at = _over_head(_chapter_who)
		return
	if not _chapter_lines.is_empty():
		_chapter_says(_chapter_lines.pop_front())
		return
	if step.get("kind", "") != "talk" or step["pier"] != _city.pier or choice != "" or get_tree().paused or not hud.dialogue.is_empty() or hud.talk_held():
		return
	var who: Dictionary = _city.person(int(step["who"]))
	var gap: float = absf(float(who.get("x", INF)) - (player.position.x - _city.position.x))
	if gap > PASSER_NEAR:
		if gap > PASSER_NEAR * 2.5:
			_chapter_short = ""
		return
	if hud.passer != "":
		hud.hush_passer()
		return
	_chapter_who = who
	who["v"] = 0.0
	who["face"] = signf(player.position.x - _city.position.x - float(who["x"]) + 0.01)
	var lacks: bool = step.get("bring", false) and _chapter_at_wreck(job)
	for k: String in step.get("give", {}):
		lacks = lacks or Jobs.have(flight, k) < int(step["give"][k])
	if lacks:
		if _chapter_short != job:
			_chapter_short = job
			_chapter_says(step["short"])
		return
	var fitted: String = _fit_gift(String(step["fit"])) if step.has("fit") else ""
	if fitted in ["full", "heavy"]:
		if _chapter_short != job:
			_chapter_short = job
			_chapter_says(step[fitted])
		return
	_chapter_lines.assign(step["had"] if fitted == "had" else step["lines"])
	_do_chapter_step(job, step)


## Somebody bolts a fitting to her deck, in the first clear space. "" if it's on, "had" if she has one, and otherwise why not:
## her deck's "full", or it's too "heavy" for her balloons.
func _fit_gift(part: String) -> String:
	if World.mark != Marks.BUILT:
		return "full"
	var d: RefCounted = Built.design
	if d.column_of(part) != Design.NOWHERE.x:
		return "had"
	var was: Dictionary = d.copy()
	for col: int in range(d.first(), d.last() + 1):
		if d.no_part(col) != "":
			continue
		d.parts[col] = part
		if not d.must().is_empty():
			d.become(was)
			return "heavy"
		relayout(d)
		_sounds.play("clang", 0.6, 0.8)
		_bump(0.3)
		return ""
	return "full"


## Tied up to a ship that's come down cold: whoever's aboard comes across, and goes below.
func _step_rescue() -> void:
	for key: String in Chapters.JOBS:
		if Jobs.state(flight, key) != Jobs.TAKEN:
			continue
		var step: Dictionary = Chapters.step(key, int(flight.chapter.get(key, 0)))
		# What they asked for is still out there.
		if step.get("bring", false) and _chapter_at_wreck(key) and World.place_for_job(key).is_empty():
			_put_chapter_wreck(key)
		if step.get("kind", "") != "rescue":
			continue
		var p: Dictionary = World.place_for_job(key)
		if p.is_empty():
			_put_chapter_wreck(key)
		elif docked and not at_city and World.target == int(p["id"]) and hud.dialogue.is_empty():
			# The beacon stays on her until you've cast off: moving it would let go of her.
			_seat_rider(int(step["rider"]))
			flight.chapter[key] = int(flight.chapter.get(key, 0)) + 1
			_sounds.play("click", 0.5, 1.0)
			_passer_pier = ABOARD
			hud.passer_says(step["says"])
			save_now()
	var on: String = String(World.live_place(World.target).get("job", ""))
	if not docked and not grappled and Chapters.JOBS.has(on) and not _chapter_at_wreck(on):
		_chosen = -1
		_done_with = World.target
		_aim(_next_target())


## Cinder's great rod. Lightning hits it every few seconds, and a ship close under it is left alone.
const NEEDLE_SHELTERS := 85.0
const NEEDLE_SEEN := 320.0
var _needle_wait: float = 3.0


func _step_needle() -> void:
	flight.shelter = Vector2.INF
	var c: City = _piers.get("cinder")
	if c == null or not World.open or c.rod_tip() == Vector2.INF:
		return
	var pier: Vector2 = World.pier_at("cinder")
	var off: float = pier.distance_to(Vector2(flight.x, flight.height))
	if off < NEEDLE_SHELTERS:
		flight.shelter = pier
	if off > NEEDLE_SEEN:
		return
	_needle_wait -= get_process_delta_time() * flight.storm.sky("strike", pier.x)
	if _needle_wait <= 0.0:
		_needle_wait = randf_range(5.0, 11.0)
		_needle_struck(pier + Vector2(randf_range(-45.0, 45.0), randf_range(45.0, 70.0)))


## A bolt from somewhere in the sky to the top of the Needle.
func _needle_struck(from: Vector2) -> void:
	var c: City = _piers.get("cinder")
	if c == null or c.rod_tip() == Vector2.INF:
		return
	var near: float = clampf(1.0 - World.pier_at("cinder").distance_to(Vector2(flight.x, flight.height)) / NEEDLE_SEEN, 0.15, 1.0)
	_view.strike(from, c.position + c.rod_tip())
	c.rod_flash = 1.0
	hud.flash = maxf(hud.flash, 0.45 * near)
	_sounds.play("thunder", near, 1.3)


## A chapter job's wreck goes in the sky. The beacon stays where it was.
func _put_chapter_wreck(key: String) -> void:
	var was: int = World.target
	World.add_job_place(Jobs.job(key))
	World.target = was
	# Any old wreck that happened to be lying in the same place makes way for her.
	var at: Vector2 = World.place_for_job(key)["at"]
	for p: Dictionary in World.live.duplicate():
		if p.get("random", false) and int(p["id"]) != World.target and absf((p["at"] as Vector2).x - at.x) < Planet.RESTING_APART and absf((p["at"] as Vector2).y - at.y) < 40.0:
			World.remove_place(int(p["id"]))


## Fig knows what a clue in the notebook means. Then it's on the chart, and the beacon's on it.
func _step_clues() -> void:
	for key: String in Chapters.CLUES:
		if Jobs.state(flight, key) != Jobs.TAKEN or _told.has("clue_" + key) or at_city or docked or _raft >= 0 or not hud.dialogue.is_empty():
			continue
		_told["clue_" + key] = true
		var town: String = Chapters.CLUES[key]["town"]
		if not World.heard.has(town):
			World.heard.append(town)
		start_talk(Chapters.CLUES[key]["talk"])
		if town == "elsewhere":
			hud.say(_word_of_elsewhere(), 9.0, "news")
		if World.target == 0:
			_aim(Cities.target_of(town))


func _over_head(who: Dictionary) -> Vector2:
	return _screen(_city.position + Vector2(float(who["x"]), 8.0 - _city.height_of(who)))


func _chapter_says(text: String) -> void:
	_passer_pier = CHAPTER
	hud.passer_says(text)
	hud.passer_at = _over_head(_chapter_who)


## They take what they asked for and hand over what they've got, and it's on to the next thing.
func _do_chapter_step(job: String, step: Dictionary) -> void:
	for k: String in step.get("give", {}):
		if k == "heat":
			flight.tank -= float(step["give"][k])
			_sounds.play("whoosh", 0.8, 0.6)
			_bump(0.25)
		elif k == "air":
			flight.air_tank -= float(step["give"][k])
			_sounds.play("whoosh", 0.7, 1.3)
		else:
			flight.stores.take(k, int(step["give"][k]))
			_sounds.play("clink", 0.6, 1.0)
	for k: String in step.get("lend", {}):
		flight.stores.add(k, int(step["lend"][k]))
		_sounds.play("clink", 0.6, 1.2)
	if step.has("kit"):
		flight.fit_upgrade(String(step["kit"]))
		_sounds.play("clang", 0.6, 1.1)
	if step.has("crate"):
		# On the far side of whoever's giving it to you, so it doesn't land on your toes.
		var beside: float = _city.position.x + float(_chapter_who["x"])
		var c: Crate = _add_crate(Crate.Kind.MODULE, Vector2(beside - 95.0 * (1.0 if player.position.x >= beside else -1.0), -2.0))
		c.tag = Modules.tag(String(step["crate"]), "d")
		c._pack()
		c.position.y = -c.size.y * 0.5 - 2.0
		c.reset_physics_interpolation()
		_sounds.play("clink", 0.6, 1.1)
	if Jobs.state(flight, job) == Jobs.NEW:
		flight.jobs[job] = Jobs.TAKEN
	_next_chapter_step(job)


## The last step pays you, unless it's one you take home to Josie.
func _next_chapter_step(job: String) -> void:
	flight.chapter[job] = int(flight.chapter.get(job, 0)) + 1
	if _chapter_at_wreck(job):
		_put_chapter_wreck(job)
	if Jobs.missing(flight, job) != "":
		_sounds.play("click", 0.5, 1.0)
	elif Chapters.JOBS[job].get("board", false):
		_sounds.play("bell", 0.6, 1.3)
	elif Jobs.hand_in(flight, job):
		hud.job_handed_in.emit(job)
	_chosen = -1
	_aim(_next_target())
	save_now()


## The hoist's joints that still need mending, by their places in the list.
func _joints_left() -> Array[int]:
	var out: Array[int] = []
	if _hoist_works() or int(flight.chapter.get("h_hoist", 0)) > 1:
		return out
	for i: int in Chapters.JOINTS.size():
		if not i in flight.joints:
			out.append(i)
	return out


## Where one is, from the ship.
func _joint_at(i: int) -> Vector2:
	var low: City = _piers["high_low"]
	return StormView.offset_to(flight, Vector2(low.place().x, Chapters.JOINTS[i])).rotated(-flight.lean) + Vector2(Chapters.RAIL_X, 0.0)


## The joint you could reach from the bow, or -1.
func _joint_near() -> int:
	if at_city or docked or grappled or int(flight.chapter.get("h_hoist", 0)) != 1:
		return -1
	for i: int in _joints_left():
		var off: Vector2 = _joint_at(i) - Vector2(Ship.LINE_AT.x, -10.0)
		if absf(off.x) < Chapters.REACH.x and absf(off.y) < Chapters.REACH.y:
			return i
	return -1


func _mend_joint(i: int) -> void:
	flight.joints.append(i)
	_bump(0.15)
	if _joints_left().is_empty():
		_sounds.play("bell", 0.5, 0.8)
		_next_chapter_step("h_hoist")
	else:
		save_now()
	_point_at_keel()


## What to do next in a chapter, if you're there or on the way, or "".
func _chapter_step() -> String:
	if at_home():
		for key: String in Chapters.CLUES:
			if Jobs.state(flight, key) == Jobs.TAKEN and not _told.has("clue_" + key):
				return "Cast off, and ask your uncle Fig what your %s note means." % Chapters.CLUES[key]["whose"]
		return ""
	var there: bool = at_city and docked
	if _chapter_on("kite") != "" and (World.target == World.KITE or there):
		return _kite_step(_chapter_on("kite"))
	var post: String = _chapter_on("raft")
	if post != "" and (World.target == World.raft_target(_post_raft()) or there and _city.town["key"] == Chapters.JOBS[post]["town"]):
		return Chapters.step(post, int(flight.chapter.get(post, 0)))["todo"]
	# Out at a cold ship, with the beacon on her.
	for key: String in Chapters.JOBS:
		var at: int = int(flight.chapter.get(key, 0))
		if Jobs.state(flight, key) == Jobs.TAKEN and at < Chapters.JOBS[key]["steps"].size() and _chapter_at_wreck(key) and not there and not (docked and Chapters.step(key, at).get("bring", false)):
			if World.target == int(World.place_for_job(key).get("id", -999)):
				return _chapter_todo(key, Chapters.step(key, at))
	# The town you're in, or the one the beacon's on, or one you're right beside.
	var town: String = _city.town["key"] if there else String(Cities.by_target(World.target).get("key", ""))
	if not there and town == "" and not docked and not grappled:
		for t: String in Chapters.WAYS:
			if World.pier_at(Cities.city(t)["piers"][0]["key"]).distance_to(Vector2(flight.x, flight.height)) < 90.0:
				town = t
	if town == "":
		return ""
	# What you came for is out at a wreck, and that comes before anybody else's errand.
	for key: String in Chapters.JOBS:
		if there and Chapters.JOBS[key]["town"] == town and Chapters.JOBS[key].has("then") and Jobs.state(flight, key) == Jobs.TAKEN and Jobs.to_fetch(flight, key) and _chapter_at_wreck(key):
			return Chapters.JOBS[key]["then"]
	var job: String = _chapter_job(town)
	if job == "":
		return ""
	if not there and Jobs.state(flight, job) == Jobs.NEW:
		for key: String in Chapters.CLUES:
			if Chapters.CLUES[key]["town"] == town and Jobs.state(flight, key) == Jobs.TAKEN and int(flight.chapter.get(key, 0)) == 0:
				return Chapters.WAYS[town]
		return ""
	var step: Dictionary = Chapters.step(job, int(flight.chapter.get(job, 0)))
	if step["kind"] != "joints":
		return _chapter_todo(job, step)
	if not flight.stores.has("part", 1):
		return "You're out of repair parts, and the rail needs %d more. Greta sells them at her yard." % _joints_left().size()
	return step["todo"] % [hud.word_for("mend"), _joints_left().size()]


# --- The dark places, and the great lamp (glooms.gd) ---

const Glooms := preload("res://glooms.gd")
var _gloom: ColorRect = null
## Whether the robot's lighting your way, which he does when you're on your feet and not while you steer.
var _by_hand: float = 0.0


func _has_lamp() -> bool:
	return World.open and Jobs.state(flight, "h_lamp") == Jobs.DONE


func _step_glooms(dt: float) -> void:
	var here: Vector2 = Vector2(flight.x, flight.height)
	var deep: float = Glooms.inside(here) if World.open and not at_city else 0.0
	ship.great_lamp = _has_lamp()
	# It burns low until it's wanted.
	ship.lamp_burns = move_toward(ship.lamp_burns, clampf(deep * 1.5, 0.12, 1.0) if ship.great_lamp else 0.0, dt * 0.8)
	_by_hand = move_toward(_by_hand, 0.0 if at_wheel else 1.0, dt * 1.5)
	mate.dark = _by_hand * clampf(deep * 3.0, 0.0, 1.0)
	_draw_glooms()
	if not World.open or at_city:
		return
	for g: Dictionary in Glooms.GLOOMS:
		var at: Vector2 = Vector2(g["at"][0], g["at"][1])
		var off: Vector2 = here - at
		if absf(off.x) < float(g["size"][0]) + 45.0 and absf(off.y) < float(g["size"][1]) + 30.0 and not _has_lamp() and not docked:
			start_talk("josie_gloom")
		if _has_lamp() and off.length() < Glooms.NEAR and not _told.has("gloom_" + String(g["key"])):
			# She's been lying there all along, but there was no way to find her.
			_told["gloom_" + String(g["key"])] = true
			var w: Dictionary = (g["ship"] as Dictionary).duplicate(true)
			w["at"] = at
			w["life"] = 999.0
			var p: Dictionary = World.live_place(World.add_random_place(w))
			p["rest"] = true
			p["gloom"] = g["key"]
	if deep > 0.6 and _has_lamp() and not docked:
		start_talk("josie_lit")


func _draw_glooms() -> void:
	var near: Array[Vector4] = []
	var size: Vector2 = get_viewport_rect().size
	var scale_now: float = get_viewport().get_canvas_transform().get_scale().x
	if World.open:
		for g: Dictionary in Glooms.GLOOMS:
			var at: Vector2 = _screen(StormView.offset_to(flight, Vector2(g["at"][0], g["at"][1])).rotated(-flight.lean))
			var reach: Vector2 = Vector2(g["size"][0], g["size"][1]) * T.UNIT * scale_now
			if absf(at.x - size.x * 0.5) < reach.x * 1.5 + size.x * 0.5 and absf(at.y - size.y * 0.5) < reach.y * 1.5 + size.y * 0.5:
				near.append(Vector4(at.x, at.y, reach.x, reach.y))
	if near.is_empty():
		if _gloom != null:
			_gloom.visible = false
		return
	if _gloom == null:
		var layer: CanvasLayer = CanvasLayer.new()
		layer.layer = 2
		add_child(layer)
		_gloom = ColorRect.new()
		_gloom.set_anchors_preset(Control.PRESET_FULL_RECT)
		_gloom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var paint: ShaderMaterial = ShaderMaterial.new()
		paint.shader = preload("res://effects/gloom.gdshader")
		_gloom.material = paint
		layer.add_child(_gloom)
	_gloom.visible = true
	var mat: ShaderMaterial = _gloom.material
	while near.size() < 4:
		near.append(Vector4(-99999.0, -99999.0, 1.0, 1.0))
	mat.set_shader_parameter("view", size)
	mat.set_shader_parameter("banks", near)
	mat.set_shader_parameter("count", 4)
	mat.set_shader_parameter("now", fmod(Time.get_ticks_msec() * 0.001, 4000.0))
	mat.set_shader_parameter("zoom", scale_now)
	mat.set_shader_parameter("lean", flight.lean)
	mat.set_shader_parameter("ship", _screen(Vector2(0.0, 0.0)))
	mat.set_shader_parameter("you", _screen(player.global_position))
	mat.set_shader_parameter("bot", _screen(mate.global_position))
	mat.set_shader_parameter("by_hand", _by_hand)
	mat.set_shader_parameter("lamp", _screen(ship.lamp_glass()))
	mat.set_shader_parameter("lit", ship.lamp_burns if ship.great_lamp else 0.0)


# --- Work from the other cities (errands.gd) ---

const Errands := preload("res://errands.gd")
## Where a passenger's bubble belongs, instead of a pier.
const ABOARD := "aboard"
var _handing: float = 0.0
var _rider: Sprite2D = null


## The beacon's number for where one's going.
func _errand_target(key: String) -> int:
	var to: String = Jobs.job(key)["city"]
	return 0 if to == "ember" else Cities.target_of(String(Cities.city_of(to)["key"]))


## The one this market has for you just now, made into a job, or {}. You take one of each at a time.
func _errand_at(market: String) -> Dictionary:
	if Jobs.learning(flight):
		return {}
	for e: Dictionary in Errands.ERRANDS:
		if e["stall"] == market and not Jobs.errands(flight).any(func(k: String) -> bool: return Jobs.job(k)["errand"] == e["key"]):
			if e["at"] == "high_low" and not _furnace_lit():
				return {}
			var shut: Array = [] if _hoist_works() else ["high_mid", "high_top"]
			return Errands.make(e, World.made_count + 1, Jobs.errands_done(flight, e["key"]), Errands.bound_for(e, World.wander, shut))
	return {}


func _take_errand(market: String) -> String:
	var j: Dictionary = _errand_at(market)
	if j.is_empty():
		return ""
	World.made_count += 1
	World.made[j["key"]] = j
	Jobs.take(flight, j["key"])
	flight.kept[j["key"]] = 1.0
	var town: String = Cities.city_of(String(j["city"]))["key"]
	if town != "ember" and not World.heard.has(town):
		World.heard.append(town)
	_chosen = -1
	_aim(_errand_target(j["key"]))
	_sounds.play("click", 0.5, 1.0)
	return "They've gone aboard. The beacon's on %s." % Errands.street(j["city"]) if j.has("rides") else "They've lashed it down in your hold. The beacon's on %s." % Errands.street(j["city"])


func _step_errands(dt: float) -> void:
	Jobs.pier = _city.pier if at_city and docked else ""
	var rider: int = -1
	var there: String = ""
	for key: String in Jobs.errands(flight):
		var j: Dictionary = Jobs.job(key)
		if Jobs.missing(flight, key) == "":
			there = key
		if j.has("rides"):
			rider = int(j["rides"])
		if at_city and docked:
			continue
		var worse: float = 0.0
		match String(Errands.errand(j["errand"])["spoils"]):
			"rough":
				worse = flight.rough / Errands.ROUGH_BREAKS
			"no_air":
				# There are two of you breathing it, wherever you are on the ship.
				flight.air_tank = maxf(0.0, flight.air_tank - dt * flight.stale_cost())
				if flight.air_tank <= 0.0:
					worse = 1.0 / Errands.NO_AIR_LASTS
		if worse > 0.0:
			var was: int = Jobs.errand_is(flight, key)
			flight.kept[key] = maxf(0.0, float(flight.kept.get(key, 1.0)) - worse * dt)
			if Jobs.errand_is(flight, key) != was and String(j["errand"]) == "glass":
				_sounds.play("clink", 0.7, 0.7)
	_seat_rider(rider if rider >= 0 else _chapter_rider())
	# It's handed over a moment after you tie up, once the bump's died down.
	_handing = _handing + dt if there != "" and hud.dialogue.is_empty() and not hud.panel.is_open() else 0.0
	if _handing > 1.2:
		_handing = 0.0
		var is_now: int = Jobs.errand_is(flight, there)
		var words: String = Errands.errand(Jobs.job(there)["errand"])["there"][is_now]
		var pay: int = Jobs.pays(flight, Jobs.job(there))
		if Jobs.hand_in(flight, there):
			flight.kept.erase(there)
			hud.tell("%s (%s)" % [words, OpenSky.money(pay)])
			hud.job_handed_in.emit(there)


## Somebody riding home with you waits below deck.
func _seat_rider(who: int) -> void:
	if who < 0 or Ship.INDOORS.is_empty():
		if _rider != null:
			_rider.visible = false
		return
	if _rider == null:
		_rider = Sprite2D.new()
		_rider.centered = false
		_rider.scale = Vector2.ONE * 0.178
		_rider.z_index = 5
		add_child(_rider)
	var pic: Texture2D = load("res://pictures/city/person_%d.png" % who)
	_rider.texture = pic
	_rider.offset = Vector2(-pic.get_width() * 0.5, -pic.get_height())
	_rider.visible = true
	_rider.position = _rider_spot()


## In the room nearest the bow that hasn't got a ladder in it, or in the cabin of a ship that hasn't got rooms.
func _rider_spot() -> Vector2:
	var rooms: Array[Rect2] = Ship.ROOM_SLOTS.duplicate()
	rooms.sort_custom(func(p: Rect2, q: Rect2) -> bool: return p.position.x > q.position.x)
	for r: Rect2 in rooms:
		if not Ship.LADDERS.any(func(l: Vector3) -> bool: return l.x > r.position.x and l.x < r.end.x):
			return Vector2(r.position.x + r.size.x * 0.4, r.end.y)
	return Vector2(Ship.INDOORS[0].position.x + 34.0, Ship.INDOORS[0].end.y - 2.0)


## What they say on the way home, once each a ride.
func _step_rider() -> void:
	if hud.passer != "" and _passer_pier == ABOARD:
		if _rider == null or not _rider.visible or not hud.dialogue.is_empty():
			hud.hush_passer()
		else:
			hud.passer_at = _screen(_rider.position + Vector2(0, -54.0))
		return
	if hud.passer != "" or not _talking() or choice != "" or (at_city and docked) or not hud.dialogue.is_empty() or hud.talk_held():
		return
	for key: String in Jobs.errands(flight):
		if not Jobs.job(key).has("rides"):
			continue
		var says: Dictionary = Errands.errand(Jobs.job(key)["errand"])["says"]
		for when: String in says:
			var now: bool = false
			match when:
				"off":
					now = true
				"sky":
					now = flight.height > T.STORM_TOP + 4.0
				"near":
					now = World.pier_at(String(Jobs.job(key)["city"])).distance_to(Vector2(flight.x, flight.height)) < 55.0
				"no_air":
					now = flight.air_tank <= 0.0
			var once: String = "ride_%s_%s" % [key, when]
			if now and not _told.has(once):
				_told[once] = true
				_passer_pier = ABOARD
				hud.passer_says(says[when])
				return


## What to do about something you're taking to another city, if the beacon's on it, or "".
func _carry_step() -> String:
	for key: String in Jobs.errands(flight):
		var j: Dictionary = Jobs.job(key)
		var e: Dictionary = Errands.errand(j["errand"])
		if _errand_target(key) != World.target:
			continue
		var is_now: String = e["is_now"][mini(Jobs.errand_is(flight, key), e["is_now"].size() - 1)]
		if at_city and docked and _city.town == Cities.city_of(String(j["city"])):
			return "The %s is for %s. Stay at the wheel and ride the hoist." % [j["carry"], Cities.pier(String(j["city"]))["name"]]
		if at_city and docked:
			return ""
		var far: float = flight.heat_to_reach(World.pier_at(String(j["city"])))
		if far < 0.0 or flight.tank < far:
			return "%s Scoop some heat on the way to %s." % [is_now, Errands.street(j["city"])]
		return "%s %s %s." % [is_now, {"rough": "Keep out of rough air on the way to", "no_air": "Scoop some more if it runs low, and get to"}.get(e["spoils"], "Follow the beacon to"), Errands.street(j["city"])]
	return ""


## What to do about the work that isn't at any one place, or "".
func _errand_step() -> String:
	if Jobs.state(flight, "call_home") == Jobs.TAKEN and Jobs.missing(flight, "call_home") != "":
		return "Climb high over the weather and fly east past the Long Table until Josie's long set reaches your gran."
	if Jobs.state(flight, "getting_ready") == Jobs.TAKEN and Jobs.missing(flight, "getting_ready").contains("amber crystals"):
		return "Greta wants two amber crystals. They grow on the Lantern Rock, far out east and down in the deep. Tie up to it and dig them out."
	var key: String = Jobs.trip_taken(flight, "reading")
	if key != "" and Jobs.missing(flight, key) != "":
		return "Doctor Sen wants a reading. Take her down to the third band, where the currents run white."
	key = Jobs.trip_taken(flight, "under")
	if key != "" and Jobs.missing(flight, key) != "":
		if not Flight.HAS_SINKER:
			return "Josie wants to know what's under the fire. You'll need a sinking weight, and they make those in Cinder."
		return "Josie wants to know what's under the fire. Come to rest in it with cold balloons, then press down again to let the weight out."
	key = Jobs.trip_taken(flight, "strikes")
	if key != "" and Jobs.missing(flight, key) != "":
		var n: int = Jobs.strikes_left(flight, Jobs.job(key))
		return "Elias wants %s more %s. Stay close to a dark cloud and let the battery catch %s." % [["", "one", "two", "three"][n], "strike" if n == 1 else "strikes", "it" if n == 1 else "them"]
	return ""


## The first time she's well into a stretch of sky, say what it is, and it goes on the chart.
func _new_stretch() -> void:
	preload("res://chart.gd").sight = _sight()
	for s: Dictionary in Planet.SKIES:
		preload("res://chart.gd").been[s["key"]] = _told.has("sky_" + String(s["key"]))
	var i: int = Planet.sky_index(flight.x)
	var key: String = "sky_" + String(Planet.SKIES[i]["key"])
	if String(Planet.SKIES[i]["name"]) == "" or _told.has(key) or absf(flight.x - City.AT.x) < 60.0:
		return
	if Planet.sky_index(flight.x - 25.0) != i or Planet.sky_index(flight.x + 25.0) != i:
		return
	_told[key] = true
	hud.say(String(Planet.SKIES[i]["say"]), 9.0)


func _step_sky(dt: float) -> void:
	_step_home(dt)
	_step_soup(dt)
	_step_errands(dt)
	_step_random(dt)
	_step_trade(dt)
	_step_islands(dt)
	_step_cities(dt)
	flight.storm.stretches = true
	_new_stretch()
	if flight.storm.grid == null:
		# The open sky's air is on a grid, and it's had a while to settle before you get there.
		flight.storm.grid = AirGrid.new()
		flight.storm.grid.settle(flight.storm, 60.0)
	# The first time the scoop's mouth is in foul air or ember gas, say what it is and what to do with it.
	var mouth: Vector2 = flight.scoop_at()
	if flight.storm.foul_at(mouth.x, mouth.y) > 0.2:
		_tell("foul_air", "That green haze is foul air. Keep the scoop out of it while the lever's on oxygen, unless she has a class C tank room to catch it.", 9.0, "chat")
	if flight.storm.grid.rich("ember", mouth.x, mouth.y) > 0.2:
		_tell("ember_gas", "That rose glow is ember gas, and it burns hotter than anything. Scoop it with the lever on heat.", 9.0, "chat")
	# The one you've just finished with doesn't take the beacon back until you've been clear of her.
	var done: Dictionary = World.live_place(_done_with)
	if done.is_empty() or absf(done["at"].x - flight.x) > World.SIDE_NEAR + 5.0 or absf(done["at"].y - flight.height) > 30.0:
		_done_with = -1
	# Stopping beside a wreck in the sky makes her the one you're working. Being blown past one doesn't.
	if not grappled and flight.draught == 0.0 and absf(flight.speed) < flight.full_speed() * 0.4:
		for p: Dictionary in World.live:
			var at: Vector2 = p["at"]
			if int(p["id"]) != World.target and int(p["id"]) != _done_with and absf(at.x - flight.x) < World.SIDE_NEAR and absf(at.y - flight.height) < 25.0:
				_aim(int(p["id"]))
				hud.say("That's %s. %s" % [p["name"], p["found"]], 7.0)
				break
	var here: Dictionary = World.live_place(World.target)
	if not here.is_empty():
		var off: Vector2 = Vector2(World.at().x - flight.x, World.at().y - flight.height)
		if absf(off.x) < T.ARRIVE and absf(off.y) < 40.0:
			_tell("reached_%d" % int(here["id"]), "That's %s. %s" % [here["name"], here["found"]], 7.0, "news")
			if not here.get("island", false):
				start_talk("josie_wreck")
		# Once you've what you came for and you're clear of her, the beacon turns for home or the next job.
		var key: String = String(here["job"])
		if absf(off.x) < World.SIDE_NEAR:
			_chosen = -1
		if key == "" and World.target != _chosen and not grappled and absf(off.x) > World.SIDE_NEAR * 2.0:
			# Flying on from a wreck with no job: the beacon goes back to what you were doing.
			_aim(_next_target())
		elif not grappled and Jobs.state(flight, key) == Jobs.TAKEN and not Jobs.to_fetch(flight, key):
			var next: int = _next_target()
			if next != World.target:
				_done_with = World.target
				_aim(next)
				hud.say("That's what we came for. %s" % ("Home, then?" if next == 0 else "Next is %s." % String(World.place()["name"])), 6.0)
	_save_wait -= dt
	if _save_wait <= 0.0 and can_save():
		save_now()


## The first trip of all, one step at a time.
func _test_flight_step() -> String:
	var rise: String = ("hold %s" % hud.word_for("up")) if hud.device == hud.Device.KEYS else "push the stick up"
	var sink: String = ("hold %s" % hud.word_for("down")) if hud.device == hud.Device.KEYS else "pull the stick down"
	var full: bool = Jobs.state(flight, "test_flight") == Jobs.TAKEN and Jobs.missing(flight, "test_flight") == ""
	if at_home():
		if full:
			return "Greta's waiting on the pier."
		if Jobs.state(flight, "test_flight") == Jobs.NEW:
			return "Greta wants a word. She's on the pier."
		return "%s and press %s to cast off, then take her down into the storm." % [Ship.WHEEL_GO, hud.word_for("grab")]
	if grappled:
		return "Hauling in to the pier."
	if not at_wheel:
		return "%s and press %s to take it." % [Ship.WHEEL_GO, hud.word_for("grab")]
	if full:
		if flight.height < City.AT.y - 12.0:
			return "That's a full tank. %s to climb, and head for the city." % _capital(rise)
		return "Stop beside the pier and throw the line from the bow."
	if flight.in_storm() > 0.02:
		return "Steer her bow through the glowing currents until the tank's full. Keep clear of the dark knots of cloud."
	return "The heat is in the storm below, so %s to sink into it." % sink


## What the logbook says to do now, in the open sky.
## A job that wants some trading done, once what it sent you for is aboard: where the goods are cheap and where they sell.
func _selling_step() -> String:
	for key: String in flight.jobs:
		var j: Dictionary = Jobs.job(key)
		if Jobs.state(flight, key) != Jobs.TAKEN or not j.get("proof", {}).has("sold"):
			continue
		var want: int = int(j["proof"]["sold"]) - flight.sold
		if want <= 0 or (j.get("fetch", false) and not Jobs.aboard.has("job:" + key)):
			continue
		if _market != "":
			return "Buy what's cheap here and sell what's dear until you've made %s more for %s." % [OpenSky.money(want), j["short"]]
		if flight.stores.count["pumpkin"] > 0:
			return "Take the pumpkins to the Long Table, far out east, and sell them from your bow (%s more to make)." % OpenSky.money(want)
		return "Buy pumpkins from the Holloways out west, then sell them to the Long Table far out east (%s more to make)." % OpenSky.money(want)
	return ""


func _sky_objective() -> String:
	var ready: PackedStringArray = PackedStringArray()
	var waiting: PackedStringArray = PackedStringArray()
	for key: String in flight.jobs:
		if Jobs.state(flight, key) != Jobs.TAKEN or Jobs.job(key).is_empty():
			continue
		if Jobs.missing(flight, key) == "":
			ready.append(String(Jobs.job(key)["from"]))
		else:
			waiting.append("\"%s\"" % Jobs.job(key)["title"])
	if Jobs.first_flight(flight):
		return _test_flight_step()
	var plans: int = _plans_aboard()
	var loose: Crate = _loose_room()
	if loose != null and at_yard():
		return _module_step()
	if _hoisting:
		return "Riding the hoist to %s." % Cities.pier(_city.pier)["name"]
	if _chapter_step() != "":
		return _chapter_step()
	if at_city and docked and not at_home():
		if _carry_step() != "":
			return _carry_step()
		return "You're tied up at %s. Look round the stalls, and cast off from the wheel when you're ready." % Cities.pier(_city.pier)["name"]
	if at_home():
		if not ready.is_empty():
			return "Hand in what %s asked for at the mission office." % " and ".join(ready)
		if plans > 0:
			return "Show the %s's plans to the shipwright at her yard." % Marks.name_of(plans)
		if waiting.is_empty():
			return "Take a job at the mission office."
		return "You've taken on %s. Cast off from the wheel." % " and ".join(waiting)
	if _night != null and not at_city and (World.target == World.NIGHT or _night.stage in ["race", "down", "shuts", "climb", "out"]):
		return _night_step()
	if World.target < 0 and Jobs.trip_taken(flight, "soup") != "" and World.target == World.raft_target("long_table"):
		var is_now: String = ["The soup's piping hot.", "The soup's only warm now.", "The soup's gone cold."][Jobs.soup_is(flight)]
		if _raft_job() != "":
			return is_now + " Pass it across from the bow."
		var far: float = flight.heat_to_reach(World.at())
		if far < 0.0 or flight.tank < far:
			return is_now + " Scoop some heat on the way to the Long Table."
		return is_now + " Follow the beacon to the Long Table and stop beside them."
	if not at_home() and not docked and _carry_step() != "":
		return _carry_step()
	var selling: String = _selling_step()
	if selling != "":
		return selling
	if World.target < 0 and _raft_job() != "" and Jobs.job(_raft_job()).has("patches") and Jobs.missing(flight, _raft_job()) != "":
		var left: int = int(Jobs.job(_raft_job())["patches"]) - flight.patched
		if not flight.stores.has("part", 1):
			return "You're out of repair parts. Greta sells them at her yard."
		return "Stand at the bow and hold %s to fit a repair part to the split in their keel (%d to go)." % [hud.word_for("mend"), left]
	if World.target < 0 and _raft_job() != "":
		var need: String = Jobs.missing(flight, _raft_job())
		if need == "":
			return "Pass them the %s from the bow." % _gives(_raft_job())
		return "You need %s. Dive for some and come back." % need if _gives(_raft_job()) == "heat" else "You need %s." % need
	if World.target <= -100:
		if World.target == Cities.target_of("elsewhere"):
			return "Follow the beacon to where Elsewhere was last seen."
		return "Follow the beacon to %s." % World.place()["name"]
	if World.target < 0:
		# They want some of it, so there has to be enough for them on top of getting there.
		var wants: float = float((Jobs.job(_job_for_raft()).get("give", {}) as Dictionary).get("heat", 0.0))
		var takes: float = flight.heat_to_reach(World.at())
		if takes < 0.0 or flight.tank < takes + wants:
			return "You won't have %d heat to spare by the time you get to %s. Scoop some more on the way." % [wants, World.place()["name"]]
		return "Follow the beacon to %s and stop beside them." % World.place()["name"]
	if World.target == 0:
		if ready.size() == 1 and plans == 0 and loose == null and Jobs.state(flight, "call_home") == Jobs.TAKEN and Jobs.missing(flight, "call_home") == "":
			return "Head home to %s and tell Josie you've spoken to your gran." % City.NAME
		if not ready.is_empty() or plans > 0 or loose != null:
			return "Head home to %s with what you've got." % City.NAME
		if _errand_step() != "":
			return _errand_step()
		return "Head home to %s for more work." % City.NAME
	var p: Dictionary = World.place()
	var job: Dictionary = Jobs.job(String(p["job"]))
	if p.get("random", false):
		if docked:
			return "Take what you can from %s, then cast off at the bow." % p["name"]
		if grappled:
			return "Hauling %s alongside." % p["name"]
		if p.has("gloom"):
			return "%s is lost in the dark. Stop beside her and throw the line, or fly on." % _capital(String(p["name"]))
		if p.get("rest", false):
			return "%s is lying under the fire. Stop beside her and throw the line, or fly on." % _capital(String(p["name"]))
		return "%s is sinking. Stop beside her and throw the line, or fly on." % _capital(String(p["name"]))
	if p.get("island", false):
		if docked:
			return "Carry what you want off %s, then cast off at the bow." % p["name"]
		if grappled:
			return "Hauling in to %s." % p["name"]
		return "Stop beside %s and throw the line, or fly on." % p["name"]
	# A crate you've cut free, still over on the wreck.
	if docked and loose != null and loose.position.x > Ship.DECK_RIGHT + 30.0:
		return _module_step()
	if docked:
		if job.get("fetch", false) and Jobs.missing(flight, String(p["job"])) != "" and not (Chapters.JOBS.has(p["job"]) and Jobs.aboard.has("job:" + String(p["job"]))):
			return "Carry %s back from %s." % [String(job.get("crate", "the sealed crate")), p["name"]]
		if job.get("type", "") == "plans" and plans == 0:
			return "Carry the long crate of ship plans back aboard."
		if job.get("type", "") == "module" and Jobs.to_fetch(flight, String(p["job"])):
			return _module_step()
		if job.get("type", "") == "bulk" and Jobs.missing(flight, String(p["job"])) != "":
			return "Carry her junk aboard and hold %s on it for scrap. You still need %s." % [hud.word_for("grab"), Jobs.missing(flight, String(p["job"]))]
		# Whoever was aboard a cold ship has come across.
		var on: String = String(p["job"])
		if Chapters.JOBS.has(on) and not _chapter_at_wreck(on) and Jobs.state(flight, on) == Jobs.TAKEN:
			return "Cast off at the bow. " + _chapter_todo(on, Chapters.step(on, int(flight.chapter.get(on, 0))))
		return "Cast off at the bow and head home to %s." % City.NAME
	if grappled:
		return "Hauling %s alongside." % p["name"]
	var short: bool = flight.reach(World.at().x) < World.at().y
	if flight.standing == 0:
		var step: String = _first_dive(short)
		if step != "":
			return step
	if short:
		return "Dive into the storm for enough heat to reach %s." % World.said(p["name"])
	return "Follow the beacon to %s, stop beside her and throw the line." % p["name"]


## Held on a crate that's kept whole.
func _on_sealed(c: Crate) -> void:
	if c.kind == Crate.Kind.MODULE:
		if c.tag.begins_with("fixed-"):
			_cut_free(c)
		else:
			_show_install(c)
		return
	if c.kind == Crate.Kind.SHIP_PLANS:
		var to: int = int(c.tag.get_slice(":", 1))
		if at_home():
			_show_plans(to)
			return
		hud.say("Plans for the %s! Only the shipwright can build her, so let's get them home." % Marks.name_of(to), 6.0)
		return
	var job: Dictionary = Jobs.job(c.tag.get_slice(":", 1))
	hud.no("It's sealed, and it belongs to %s" % String(job.get("short", job.get("from", "its owner"))))


var _ember_wait: float = 0.0
var _boost_was: bool = false


## While the burner's burning ember gas, rose sparks blow off it, and it roars as it catches.
func _ember_glow(dt: float) -> void:
	var on: bool = flight.boost > 0.05
	if on and not _boost_was:
		_sounds.play("whoosh", 0.7, 0.6)
		_sounds.play("boom", 0.3, 1.4)
	_boost_was = on
	if not on:
		return
	_ember_wait -= dt
	if _ember_wait <= 0.0:
		_ember_wait = 0.12
		var at: Vector2 = Ship.PART_POINT.get(Flight.Part.BURNER_LEFT, Vector2(0, -200))
		_fx.sparkle(at + Vector2(randf_range(-10.0, 10.0), -10.0), 3)


## Ship plans lost over the side aren't gone for good: the long crate is sealed and floats, and it drifts back to the
## wreck it came from, so the job can still be done.
func _plans_drift_back(c: Crate) -> void:
	var to: int = int(c.tag.get_slice(":", 1))
	crates.erase(c)
	_wreck_crates.erase(c)
	c.queue_free()
	var key: String = ""
	for s: Dictionary in OpenSky.STORY:
		if int(s.get("plans", 0)) == to:
			key = String(s["key"])
	if key == "" or Jobs.state(flight, key) != Jobs.TAKEN:
		return
	var p: Dictionary = World.place_for_job(key)
	if p.is_empty():
		var was: int = World.target
		World.add_job_place(Jobs.job(key))
		World.target = was
		p = World.place_for_job(key)
	var i: int = -1
	for n: int in (p["salvage"] as Array).size():
		if String(p["salvage"][n][0]) == "ship_plans":
			i = n
	if i < 0:
		return
	if int(p["id"]) == World.target and docked:
		# You're still tied up to her: it fetches up on her deck again.
		var back: Crate = _add_crate(Crate.Kind.SHIP_PLANS, Ship.DOCK + Vector2(World.salvage()[i][1], -14.0))
		back.tag = _tag_for(i)
		back.reset_physics_interpolation()
		_wreck_crates[back] = i
	elif int(p["id"]) == World.target:
		if not winch.salvage_left.has(i):
			winch.salvage_left.append(i)
	elif not (p["left"] as Array).has(i):
		(p["left"] as Array).append(i)
	hud.say("The plans went over the side! The crate floats, though, so it'll drift back to %s." % p["name"], 7.0, "danger")


## The ship plans you've brought with you, by the ship they're for, or 0.
func _plans_aboard() -> int:
	for tag: String in Jobs.aboard:
		if tag.begins_with("ship:"):
			return int(tag.get_slice(":", 1))
	return 0


## What a ship needs, against what you have: [name, have, need] for each.
func _needs_for(to: int) -> Array:
	var out: Array = []
	if not Marks.GROW.has(to):
		return out
	var needs: Dictionary = Marks.needs(to)
	for k: String in needs:
		out.append([Marks.NEED_WORDS[k], int(flight.tank) if k == "heat" else flight.stores.count[k], int(needs[k])])
	return out


## The corner line about the plans you're carrying, or "".
func _plans_line() -> String:
	var to: int = _plans_aboard()
	if to == 0:
		return ""
	var bits: PackedStringArray = PackedStringArray()
	for row: Array in _needs_for(to):
		bits.append("%s %d of %d" % [row[0], mini(int(row[1]), int(row[2])), int(row[2])])
	return "The %s needs %s" % [Marks.name_of(to), ", ".join(bits)]


func _can_build(to: int) -> bool:
	for row: Array in _needs_for(to):
		if int(row[1]) < int(row[2]):
			return false
	return Marks.GROW.has(to)


func _show_plans(to: int) -> void:
	hands.let_go()
	hud.show_yard("", [], to, _needs_for(to))


## The shipwright's counter: pay what you owe, buy repair parts, have her mended, and build from plans.
func _show_yard(note: String = "") -> void:
	var broken: int = 0
	for part: int in flight.parts.size():
		if flight.parts[part] == Flight.State.BROKEN:
			broken += 1
	var rows: Array[Dictionary] = []
	var off: int = mini(OpenSky.PAYS_OFF, mini(flight.money, flight.debt))
	if flight.debt > 0:
		rows.append({"title": "Pay some of what you owe", "do": "pay", "ready": off > 0, "price": off if off > 0 else mini(OpenSky.PAYS_OFF, flight.debt),
			"words": "You owe her %d. Once it's all paid, she'll do everything for you a fifth cheaper." % flight.debt,
			"why": "You've nothing to pay her with yet. The mission office has work."})
	var part_price: int = OpenSky.at_yard(OpenSky.PART_PRICE, flight.debt)
	var mend_price: int = OpenSky.at_yard(OpenSky.MEND_PRICE, flight.debt)
	rows.append({"title": "Buy a repair part", "do": "part", "ready": flight.money >= part_price, "price": part_price,
		"words": "You have %d. Hold %s on a break to mend it with one." % [flight.stores.count["part"], hud.word_for("mend")],
		"why": "You can't afford one yet."})
	var mends: int = clampi(flight.money / mend_price, 1, maxi(1, broken))
	rows.append({"title": "Have her mended", "do": "mend", "ready": broken > 0 and flight.money >= mend_price,
		"words": ("Nothing's broken." if broken == 0 else "One thing's broken." if broken == 1 else "%d things are broken." % broken if mends >= broken else "%d things are broken, and you can pay for %d of them." % [broken, mends]),
		"why": "She's sound." if broken == 0 else "That's more than you have."})
	if broken > 0:
		rows[-1]["price"] = mends * mend_price
	if World.mark == Marks.BUILT:
		rows.push_front({"title": "Work on your ship", "do": "ship", "ready": true,
			"words": "Move her rooms about, and buy balloons and things for the deck. A bigger balloon carries more before she starts to burn through her heat."})
		rows.append({"title": "Name your ship" if Built.design.called == "" else "Give her a new name", "do": "name", "ready": true,
			"words": "She hasn't got one yet." if Built.design.called == "" else "She's %s for now." % Built.design.called})
		if flight.cut_rank < OpenSky.LESSONS.size():
			var lesson: int = OpenSky.at_yard(OpenSky.LESSONS[flight.cut_rank], flight.debt)
			var next: String = Modules.class_word(Modules.CLASSES[flight.cut_rank])
			rows.append({"title": "Learn to cut class %s rooms" % next, "do": "lesson", "ready": flight.money >= lesson, "price": lesson,
				"words": "Then you can bring home any class %s room you find on a wreck." % next,
				"why": "You can't afford the lesson yet."})
		# A room you've no use for is worth money, and every one you cut free is worth bringing home.
		var seen: Array[String] = []
		for id: String in _crated_rooms():
			if id in seen:
				continue
			seen.append(id)
			var kind: String = id.get_slice("_", 0)
			var wanted: bool = _job_wants(kind)
			rows.append({"title": "Sell your crated %s" % Modules.named(kind, id.get_slice("_", 1)), "do": "sellroom:" + id, "ready": not wanted, "price": -_room_worth(id),
				"words": "You've promised to fit this one for a job." if wanted else "She'll find somebody who wants it, if you don't.",
				"why": "That one's for a job. Fit it on your ship, then hand the job in."})
	var to: int = _plans_aboard()
	if to > 0 and World.mark != Marks.BUILT:
		rows.append({"title": "Build the %s" % Marks.name_of(to), "do": "plans", "ready": true,
			"words": "Show her the plans you brought home, and she'll tell you what the %s needs." % Marks.name_of(to)})
	var line: String = "The shipwright wipes her hands. \"What can I do for you?\""
	hud.show_yard(line, rows)
	hud.yard.title = "Shipwright's yard"
	hud.yard.note = note


func _room_worth(id: String) -> int:
	return OpenSky.ROOM_WORTH[maxi(0, Modules.class_index(id.get_slice("_", 1)))]


## Whether a job you've taken is waiting for this kind of room to be fitted.
func _job_wants(kind: String) -> bool:
	for key: String in flight.jobs:
		var j: Dictionary = Jobs.job(key)
		if Jobs.state(flight, key) == Jobs.TAKEN and j.get("type", "") == "module" and String(j["room"][0]) == kind and not Jobs.has_room(flight, kind):
			return true
	return false


## The name comes back from the box at the yard: "" if you backed out, and then nothing changes.
func _on_ship_named(called: String) -> void:
	get_tree().paused = false
	if called == "" or called == Built.design.called:
		_show_yard()
		return
	Built.design.called = called
	ship.rebuild()
	_sounds.play("clang", 0.5, 1.3)
	hud.christen(called, "is her name now")


func _on_yard(what: String) -> void:
	var note: String = ""
	match what:
		"pay":
			var n: int = mini(OpenSky.PAYS_OFF, mini(flight.money, flight.debt))
			flight.money -= n
			flight.debt -= n
			_sounds.play("clink", 0.6, 1.1)
			_told["ev_paid"] = true
			note = "You've paid her %s. %s" % [OpenSky.money(n), "She's yours outright now, and the yard's a fifth cheaper for you from here on." if flight.debt == 0 else "You still owe %s." % OpenSky.money(flight.debt)]
			if n > 0 and flight.debt == 0:
				_sounds.play("clang", 0.5, 1.3)
				hud.say("She's all paid off! She really is ours now.", 6.0)
		"part":
			flight.money -= OpenSky.at_yard(OpenSky.PART_PRICE, flight.debt)
			flight.stores.add("part", 1)
			_sounds.play("clink", 0.5, 1.3)
			note = "That's a repair part in your stores."
		"mend":
			var mended: int = 0
			for part: int in flight.parts.size():
				if flight.parts[part] == Flight.State.BROKEN and flight.money >= OpenSky.at_yard(OpenSky.MEND_PRICE, flight.debt):
					flight.fit_new(part)
					flight.money -= OpenSky.at_yard(OpenSky.MEND_PRICE, flight.debt)
					mended += 1
			_sounds.play("clang", 0.6, 1.2)
			note = "The yard's arms were over her before you'd finished asking. %s mended." % ("One break is" if mended == 1 else "%d breaks are" % mended)
		"ship":
			hud.close_yard()
			hud.show_fitter(Built.design, _crated_rooms())
			return
		"name":
			hud.close_yard()
			hud.show_naming(Built.design.called)
			return
		"lesson":
			flight.money -= OpenSky.at_yard(OpenSky.LESSONS[flight.cut_rank], flight.debt)
			flight.cut_rank += 1
			_sounds.play("clang", 0.5, 1.1)
			note = "You can cut class %s rooms loose now." % Modules.class_word(Modules.CLASSES[flight.cut_rank - 1])
		"odd":
			_buy_odd()
			save_now()
			return
		"plans":
			_show_plans(_plans_aboard())
			return
		"build":
			var to: int = hud.yard.plans
			hud.close_yard()
			build_ship.call_deferred(to)
			return
		var old when old.begins_with("sellroom:"):
			var id: String = old.get_slice(":", 1)
			for c: Crate in crates:
				if not c.gone() and Crate.is_packed(c.tag) and "%s_%s" % [Modules.from_tag(c.tag)[0], Modules.from_tag(c.tag)[1]] == id:
					if player.held == c:
						hands.let_go()
					crates.erase(c)
					_wreck_crates.erase(c)
					c.queue_free()
					flight.money += _room_worth(id)
					_sounds.play("clink", 0.6, 1.1)
					note = "She's chalked a price on the crate already, and paid you %s." % OpenSky.money(_room_worth(id))
					break
		var slot when slot.begins_with("slot:"):
			hud.close_yard()
			_install(int(slot.get_slice(":", 1)))
			return
		"fitting":
			hud.close_yard()
			_install_fitting()
			return
		var buy when buy.begins_with("buy:"):
			_show_market(_market, _buy(buy.get_slice(":", 1)))
			save_now()
			return
		"errand":
			_show_market(_market, _take_errand(_market))
			save_now()
			return
		var sell when sell.begins_with("sell:"):
			_show_market(_market, _sell(sell.get_slice(":", 1)))
			save_now()
			return
	_show_yard(note)
	save_now()


## Builds a new ship on the city's slip from the plans you brought home. Your ship now is broken up for scrap, and
## everything aboard her comes across.
func build_ship(to: int) -> bool:
	if not at_home() or not _can_build(to):
		return false
	hands.let_go()
	var needs: Dictionary = Marks.needs(to)
	for k: String in needs:
		if k == "heat":
			flight.tank = maxf(0.0, flight.tank - float(needs[k]))
		else:
			flight.stores.take(k, int(needs[k]))
	flight.stores.add("scrap", int(Marks.ABOUT.get(World.mark, {}).get("scrap_back", 0)))
	# Whoever builds her shows you how her rooms come out of a wreck, and go back in.
	if String(Marks.ABOUT.get(to, {}).get("class", "None")) != "None":
		flight.cut_rank = maxi(flight.cut_rank, 1)
	for c: Crate in crates:
		if c.tag == "ship:%d" % to and not c.gone():
			crates.erase(c)
			c.queue_free()
			break
	# Building her finishes the job that sent you for her plans, if you hadn't handed it in already.
	for s: Dictionary in OpenSky.STORY:
		if int(s.get("plans", 0)) == to and Jobs.state(flight, s["key"]) == Jobs.TAKEN:
			flight.jobs[s["key"]] = Jobs.DONE
			flight.standing += 1
			flight.money += int(s.get("pay", 0))
			var p: Dictionary = World.place_for_job(s["key"])
			if not p.is_empty():
				World.remove_place(int(p["id"]))
	_rebuild_as(to, "The shipwright's crew built her on the slip from your plans, and broke your old ship up for scrap.")
	return true


# --- Rooms below deck: cutting them free from wrecks, carrying them home and fitting them ---

const Modules := preload("res://modules.gd")
## The room you're fitting, while the menu's open.
var _fitting_room: Crate = null


## A room still bolted into a wreck can't be picked up or pushed about.
func _bolt(c: Crate) -> void:
	if c.tag.begins_with("fixed-"):
		c.freeze_mode = RigidBody2D.FREEZE_MODE_STATIC
		c.freeze = true


## The wreck you've just got what you came for from, until you've flown clear of her. -1 for none.
var _done_with: int = -1


## Whether you're at a shipyard, the only place a crated room can be unpacked.
func at_yard() -> bool:
	return at_home()


## The rooms you've brought to the yard in their crates, such as ["cargo_d"].
func _crated_rooms() -> Array[String]:
	var out: Array[String] = []
	for c: Crate in crates:
		if not c.gone() and Crate.is_packed(c.tag):
			var m: Array = Modules.from_tag(c.tag)
			out.append("%s_%s" % [m[0], m[1]])
	return out


## A room you've cut free and brought aboard, not yet fitted.
func _loose_room() -> Crate:
	for c: Crate in crates:
		if not c.gone() and c.tag.begins_with("room:"):
			return c
	return null


## How to get at the room on the wreck alongside.
func _cut_words() -> String:
	if not Ship.extra_hold.has_area():
		return "Hold %s on it to cut it free, then carry it across." % hud.word_for("grab")
	if Ship.in_wreck(player.position):
		return "Hold %s on the lit room to cut it free." % hud.word_for("grab")
	return "Climb down her ladder and hold %s on the lit room to cut it free." % hud.word_for("grab")


## What to do next with a room: cut it free, bring its crate home, or unpack it at the yard.
func _module_step() -> String:
	var c: Crate = _loose_room()
	if c == null:
		for w: Crate in _wreck_crates:
			if is_instance_valid(w) and not w.gone() and w.tag.begins_with("fixed-"):
				return _cut_words()
		return "Cross over to her and cut the room free."
	var fit: Array = Modules.from_tag(c.tag)
	var what: String = "fitting" if not fit.is_empty() and Modules.is_fitting(fit[0]) else "room"
	if c.position.x > Ship.DECK_RIGHT + 30.0 and docked and not at_city:
		return "Carry %s across to your ship." % ("the fitting" if what == "fitting" else "the crate")
	if what == "fitting":
		return "Hold %s on the %s to fit it in place of her own." % [hud.word_for("grab"), String(Modules.info(fit[0])["name"]).to_lower()]
	if not at_yard():
		return "Cast off at the bow and take the room home to %s." % City.NAME
	if World.mark == Marks.BUILT:
		return "Hold %s on the crate to unpack the room, or see the shipwright." % hud.word_for("grab")
	if not player.in_hold and not Ship.in_hold(c.position):
		return "Carry the crate down the ladder below deck, set it down, and hold %s on it to fit it in a bay." % hud.word_for("grab")
	return "Hold %s on the crate to fit the room in one of her bays." % hud.word_for("grab")


## Cuts a room loose from the wreck it's bolted into, if you know how to cut one that good.
func _cut_free(c: Crate) -> void:
	var m: Array = Modules.from_tag(c.tag)
	if m.is_empty():
		return
	var need: int = Modules.class_index(m[1]) + 1
	if flight.cut_rank < need and not (docked and Horizon.here(World.place())):
		hud.no("You can't cut a class %s room loose yet" % Modules.class_word(m[1]))
		return
	c.tag = Modules.tag(m[0], m[1])
	c.freeze = false
	if _wreck_crates.has(c):
		# The wreck remembers it's been cut, so it comes loose the same if you leave it and come back.
		var row: Array = World.salvage()[_wreck_crates[c]]
		while row.size() < 5:
			row.append("")
		row[4] = "cut"
		if not c.visible:
			c.visible = true
			c.collision_layer = 4
			_wreck.place = World.place()
	_sounds.play("clang", 0.7, 0.8)
	_sounds.play("scrape", 0.5, 1.1)
	_fx.splinters(c.position, 10, Color("e0a060"))
	_bump(0.25)
	if Modules.is_fitting(m[0]):
		hud.say("That's the %s free. Get it aboard and hold %s on it to fit it." % [Modules.named(m[0], m[1]), hud.word_for("grab")], 6.0)
	else:
		hud.say("It's loose, and all crated up! Get it aboard, and the shipyard can unpack it.", 6.0)


## The fitting menu: which bay the room goes in.
func _show_install(c: Crate) -> void:
	var m: Array = Modules.from_tag(c.tag)
	if m.is_empty():
		return
	if Modules.is_fitting(m[0]):
		_show_fitting(c, m)
		return
	if not at_yard():
		hud.no("Only a shipyard can unpack this")
		return
	if World.mark == Marks.BUILT:
		hands.let_go()
		hud.show_fitter(Built.design, _crated_rooms(), "%s_%s" % [m[0], m[1]])
		return
	if Ship.ROOM_SLOTS.is_empty():
		hud.no("She has no bays for a room")
		return
	if not Ship.in_hold(c.position):
		hud.no("Take it below deck first")
		return
	if Modules.class_index(m[1]) > Modules.class_index(Ship.BEST_CLASS):
		hud.no("She can only take up to class %s" % Modules.class_word(Ship.BEST_CLASS))
		return
	_fitting_room = c
	var rows: Array[Dictionary] = []
	for i: int in Ship.ROOM_SLOTS.size():
		var r: Dictionary = flight.rooms[i] if i < flight.rooms.size() else {}
		var where: String = ["The stern bay", "The middle bay", "The bow bay"][mini(i, 2)] if Ship.ROOM_SLOTS.size() == 3 else "Bay %d" % (i + 1)
		if r.is_empty():
			rows.append({"title": "%s, empty" % where, "do": "slot:%d" % i, "ready": true, "words": "It's bare hull. The room goes straight in."})
		else:
			var old: String = Modules.words(String(r["room"]), String(r["class"]))
			rows.append({"title": "%s: %s" % [where, old], "do": "slot:%d" % i, "ready": true,
				"words": "Swap it out. The old room's broken up for %d scrap." % Modules.scrap_of(String(r["room"]), String(r["class"]))})
	hud.show_yard("Where should the %s go?" % Modules.named(m[0], m[1]), rows)
	hud.yard.title = "Fit a room"
	# Start on an empty bay, so a quick press never scraps a room by mistake.
	hud.yard.pick = maxi(0, flight.rooms.find({}))


## The building screen is done: she's changed to the new layout, and it's paid for. The crates whose rooms were built in
## are gone.
func _on_ship_changed(layout: RefCounted, bill: Dictionary) -> void:
	var fitted: Array = []
	for id: String in bill.get("unpacked", []):
		for c: Crate in crates:
			if not c.gone() and c.tag == Modules.tag(id.get_slice("_", 0), id.get_slice("_", 1)):
				fitted = Modules.from_tag(c.tag)
				if player.held == c:
					hands.let_go()
				crates.erase(c)
				_wreck_crates.erase(c)
				c.queue_free()
				break
	flight.money -= int(bill["crowns"])
	var cost: int = int(bill["scrap"])
	if cost > 0:
		flight.stores.count["scrap"] -= cost
	relayout(layout)
	if cost < 0:
		flight.stores.add("scrap", -cost)
	_sounds.play("clang", 0.8, 0.7)
	_sounds.play("thump", 0.6, 0.8)
	_bump(0.35)
	ship.queue_redraw()
	if fitted.is_empty():
		hud.say("The yard's finished with her.", 4.0, "done")
	else:
		_told["ev_fitted"] = true
		hud.say("She has a %s now. %s" % [Modules.named(fitted[0], fitted[1]), Modules.info(fitted[0])["does"]], 7.0)
	_count_aboard()
	save_now()


## Fits the room you're carrying into a bay. Whatever was there is broken up for scrap.
func _install(slot: int) -> void:
	var c: Crate = _fitting_room
	_fitting_room = null
	if c == null or not is_instance_valid(c) or c.gone() or slot < 0 or slot >= Ship.ROOM_SLOTS.size():
		return
	var m: Array = Modules.from_tag(c.tag)
	if m.is_empty():
		return
	while flight.rooms.size() < Ship.ROOM_SLOTS.size():
		flight.rooms.append({})
	var old: Dictionary = flight.rooms[slot]
	var scrap: int = 0
	if not old.is_empty():
		scrap = Modules.scrap_of(String(old["room"]), String(old["class"]))
		flight.stores.add("scrap", scrap)
	flight.rooms[slot] = {"room": m[0], "class": m[1]}
	if player.held == c:
		hands.let_go()
	crates.erase(c)
	_wreck_crates.erase(c)
	c.queue_free()
	_sounds.play("clang", 0.8, 0.7)
	_sounds.play("thump", 0.6, 0.8)
	_bump(0.35)
	_fx.dust(Ship.ROOM_SLOTS[slot].get_center() + Vector2(0, 40), 14, 1.0)
	ship.queue_redraw()
	var said: String = "The %s is fitted. %s" % [Modules.named(m[0], m[1]), Modules.info(m[0])["does"]]
	if scrap > 0:
		said += " The old room came out as %d scrap." % scrap
	hud.say(said, 7.0)
	save_now()


## The menu for a fitting you've brought aboard: swap it for her own, which is broken up for scrap.
func _show_fitting(c: Crate, m: Array) -> void:
	var kind: String = m[0]
	var cls: String = m[1]
	if not flight.fittings.has(kind):
		hud.no("There's nowhere on her for a %s" % String(Modules.info(kind)["name"]).to_lower())
		return
	if not Ship.aboard(c.position) or c.position.x > Ship.DECK_RIGHT + 30.0:
		hud.no("Carry it aboard first")
		return
	if Modules.class_index(cls) > Modules.class_index(Ship.BEST_CLASS):
		hud.no("She can only take up to class %s" % Modules.class_word(Ship.BEST_CLASS))
		return
	_fitting_room = c
	var old: String = String(flight.fittings[kind])
	var info: Dictionary = Modules.info(kind)
	var gain: String = String(info["better"]) if Modules.class_index(cls) > Modules.class_index(old) else "It's no better than hers, but it'll do."
	if not Modules.FITTINGS_THAT_COUNT.has(kind):
		gain = "It's only her looks that change."
	var rows: Array[Dictionary] = [{"title": "Fit it in place of her class %s %s" % [Modules.class_word(old), String(info["name"]).to_lower()], "do": "fitting", "ready": true,
		"words": "%s Her old one's broken up for %d scrap." % [gain, Modules.scrap_of(kind, old)]}]
	hud.show_yard("A %s." % Modules.named(kind, cls), rows)
	hud.yard.title = "Fit on deck"


## Swaps the fitting you've brought aboard for her own, which is broken up for scrap.
func _install_fitting() -> void:
	var c: Crate = _fitting_room
	_fitting_room = null
	if c == null or not is_instance_valid(c) or c.gone():
		return
	var m: Array = Modules.from_tag(c.tag)
	if m.is_empty() or not flight.fittings.has(m[0]):
		return
	var old: String = String(flight.fittings[m[0]])
	var scrap: int = Modules.scrap_of(m[0], old)
	flight.stores.add("scrap", scrap)
	flight.fittings[m[0]] = m[1]
	if player.held == c:
		hands.let_go()
	crates.erase(c)
	_wreck_crates.erase(c)
	c.queue_free()
	_sounds.play("clang", 0.8, 0.9)
	_sounds.play("knock", 0.5, 1.0)
	_bump(0.3)
	_fx.sparkle(c.position + Vector2(0, -30), 12)
	ship.queue_redraw()
	hud.say("That's the %s fitted, and %d scrap from the old one." % [Modules.named(m[0], m[1]), scrap], 5.0)
	save_now()


## Looking round a room below deck tells you what it does for her.
func _on_room(slot: int) -> void:
	if slot < 0 or slot >= flight.rooms.size() or flight.rooms[slot].is_empty():
		return
	if World.mark == Marks.BUILT:
		_room_open = slot
		if String(flight.rooms[slot]["room"]) == "sonar":
			_sounds.play("bell", 0.4, 1.6)
		_show_room()
		return
	var r: Dictionary = flight.rooms[slot]
	var room: Dictionary = Modules.ROOMS[String(r["room"])]
	if String(r["room"]) == "sonar":
		_ping()
		return
	var best: String = "" if String(r["class"]) == Ship.BEST_CLASS else " " + String(room["better"])
	hud.tell("%s. %s%s" % [Modules.words(String(r["room"]), String(r["class"])), room["does"], best])


## The room whose screen is open, by its place in her list.
var _room_open: int = -1
## The place you set the beacon on yourself, so it stays there until you've been.
var _chosen: int = -1


func _show_room(note: String = "") -> void:
	var r: Dictionary = flight.rooms[_room_open]
	var kind: String = r["room"]
	var info: Dictionary = Modules.ROOMS[kind]
	var rows: Array[Dictionary] = []
	var line: String = info["does"]
	match kind:
		"map":
			rows.append(_aim_row(0, City.NAME, "Home, with the mission office and the yard."))
			for c: Dictionary in World.known_cities():
				rows.append(_aim_row(Cities.target_of(c["key"]), String(c["name"]), String(c["lies"])))
			for p: Dictionary in World.live:
				var known: bool = not p.get("random", false) or _off(p) < _sight()
				if known:
					rows.append(_aim_row(int(p["id"]), _capital(String(p["name"])), _lies(p)))
		"sonar":
			for p: Dictionary in World.live:
				if p.get("random", false) and _off(p) < _sight() * 1.5:
					if p.has("gloom"):
						rows.append(_aim_row(int(p["id"]), _capital(String(p["name"])), "%s She's in one of the black clouds, and she isn't going anywhere." % _lies(p)))
						continue
					if p.get("rest", false):
						rows.append(_aim_row(int(p["id"]), _capital(String(p["name"])), "%s She's lying under the fire, and she isn't going anywhere." % _lies(p)))
						continue
					var mins: int = maxi(1, int(round(float(p["life"]) / 60.0)))
					rows.append(_aim_row(int(p["id"]), _capital(String(p["name"])), "%s She has about %d %s before she's gone." % [_lies(p), mins, "minute" if mins == 1 else "minutes"]))
			line += "\n\nChoose a wreck to set the beacon on her." if not rows.is_empty() else "\n\nThere's nothing out there just now."
		"forge":
			var makes: Array = info["makes"][Modules.class_index(r["class"])]
			var scrap: int = flight.stores.count["scrap"]
			rows.append({"title": "Make %s" % ("a repair part" if int(makes[1]) == 1 else "%d repair parts" % int(makes[1])), "do": "make", "ready": scrap >= int(makes[0]),
				"words": "It takes %d scrap. You have %d scrap and %d repair parts." % [makes[0], scrap, flight.stores.count["part"]], "why": "You need more scrap."})
		"tank":
			line += "\n\nShe's carrying %d heat and %d seconds of oxygen." % [roundi(flight.tank), roundi(flight.air_tank)]
			if flight.foul_holds() > 0.0:
				rows.append({"title": "Let the foul air out", "do": "vent", "ready": flight.foul > 0.5, "words": "She has %d of %d. The chemists in the city pay for it, but it's heavy." % [roundi(flight.foul), roundi(flight.foul_holds())], "why": "There isn't any."})
		"filter":
			line += "\n\n" + ("It's scrubbing now." if flight.flow_filter > 0.0 else "She needs a class C tank room to catch foul air for it." if flight.foul_holds() <= 0.0 else "There's no foul air for it to work on." if flight.foul <= 0.0 else "Her oxygen's full, so it's resting.")
		"storm":
			line += "\n\n" + ("She hasn't been struck yet." if flight.caught == 0 else "It's caught %d %s so far." % [flight.caught, "strike" if flight.caught == 1 else "strikes"])
		"cargo":
			rows.append({"title": "See what's aboard", "do": "stores", "ready": true, "words": "Her hold has %s of %s." % [_crates_word(hold_used()), _crates_word(hold_space())]})
	if String(r["class"]) != Ship.BEST_CLASS and kind != "map":
		line += "\n\n" + String(info["better"])
	hud.show_room("%s_%s" % [kind, r["class"]], Modules.words(kind, r["class"]), line, preload("res://stats.gd").total(Built.design), rows, note)


func _aim_row(id: int, name: String, words: String) -> Dictionary:
	var on: bool = World.target == id
	return {"title": name + ("  (beacon)" if on else ""), "do": "aim:%d" % id, "ready": not on and not docked and not grappled, "words": words,
		"why": "The beacon's on it already." if on else "Cast off first."}


func _off(p: Dictionary) -> float:
	return Vector2(p["at"].x - flight.x, p["at"].y - flight.height).length()


## Which way somewhere lies from the ship.
func _lies(p: Dictionary) -> String:
	var at: Vector2 = p["at"]
	var side: String = "to the east" if at.x > flight.x else "to the west"
	var level: String = "below you" if at.y < flight.height - 8.0 else ("above you" if at.y > flight.height + 8.0 else "level with you")
	return "%d away %s, %s." % [roundi(_off(p)), side, level]


## How far off you can see a wreck nobody's told you about.
func _sight() -> float:
	if not Flight.STATS.is_empty():
		return preload("res://stats.gd").base("sight") + float(Flight.STATS["sight"])
	return OpenSky.SEEN_BY_SONAR if _has_room("sonar") else OpenSky.SEEN_BY_EYE


func _on_room_row(what: String) -> void:
	var note: String = ""
	match what.get_slice(":", 0):
		"aim":
			var id: int = int(what.get_slice(":", 1))
			_aim(id)
			_chosen = id
			_sounds.play("click", 0.6, 0.9)
			note = "The beacon's on %s now." % (City.NAME if id == 0 else String(World.place()["name"]))
		"make":
			var makes: Array = Modules.ROOMS["forge"]["makes"][Modules.class_index(flight.rooms[_room_open]["class"])]
			flight.stores.count["scrap"] -= int(makes[0])
			flight.stores.add("part", int(makes[1]))
			_sounds.play("clang", 0.6, 1.1)
			note = "That's %s for your stores." % ("a repair part" if int(makes[1]) == 1 else "%d repair parts" % int(makes[1]))
		"vent":
			flight.foul = 0.0
			_sounds.play("whoosh", 0.7, 0.6)
			note = "The foul air hisses away below her."
		"stores":
			hud.close_room()
			hands._toggle_inventory()
			return
	_show_room(note)


## Changing ship: class B and A rooms are unbolted and come across into her free bays, loose ones too, and the rest
## are broken up for scrap with the old hull. Says what happened to them.
func _move_rooms(old_rooms: Array, old_fittings: Dictionary = {}) -> String:
	var scrap: int = 0
	var moved: PackedStringArray = PackedStringArray()
	# Her fittings: a class B or A one replaces the new ship's own if she can take it. The rest are scrap.
	for k: String in old_fittings:
		var cls: String = String(old_fittings[k])
		var good: bool = Modules.class_index(cls) >= 2 and Modules.class_index(cls) <= Modules.class_index(Ship.BEST_CLASS)
		if good and flight.fittings.has(k) and Modules.class_index(cls) > Modules.class_index(String(flight.fittings[k])):
			flight.fittings[k] = cls
			moved.append(Modules.named(k, cls))
		else:
			scrap += Modules.scrap_of(k, cls)
	var going: Array = []
	for r: Variant in old_rooms:
		if not (r as Dictionary).is_empty():
			going.append(r)
	for c: Crate in crates.duplicate():
		var m: Array = Modules.from_tag(c.tag)
		if m.is_empty() or c.tag.begins_with("fixed-"):
			continue
		if Modules.class_index(m[1]) >= 2 and Modules.class_index(m[1]) <= Modules.class_index(Ship.BEST_CLASS):
			continue   # A good loose room rides along in the new ship's hold.
		scrap += Modules.scrap_of(m[0], m[1])
		crates.erase(c)
		c.queue_free()
	for r: Variant in going:
		var room: String = String(r["room"])
		var cls: String = String(r["class"])
		var slot: int = flight.rooms.find({})
		if Modules.class_index(cls) >= 2 and Modules.class_index(cls) <= Modules.class_index(Ship.BEST_CLASS) and slot >= 0:
			flight.rooms[slot] = {"room": room, "class": cls}
			moved.append(Modules.named(room, cls))
		else:
			scrap += Modules.scrap_of(room, cls)
	if scrap > 0:
		flight.stores.add("scrap", scrap)
	var said: String = ""
	if not moved.is_empty():
		said = "The %s came across. " % " and the ".join(moved)
	if scrap > 0:
		said += "What couldn't come across was broken up for %d scrap." % scrap
	return said.strip_edges()


# --- Wrecks with no job: they turn up as you fly, sink slowly, and are gone if you leave them ---

var _random_wait: float = 40.0
var _rest_wait: float = 3.0


func _step_random(dt: float) -> void:
	_step_resting(dt)
	for p: Dictionary in World.live.duplicate():
		if not p.get("random", false) or p.get("rest", false):
			continue
		# Lashed to your ship, she doesn't go anywhere.
		if int(p["id"]) == World.target and (grappled or docked):
			continue
		p["life"] = float(p["life"]) - dt
		p["at"] = (p["at"] as Vector2) - Vector2(0.0, OpenSky.SINK_SPEED * dt)
		if float(p["life"]) > 0.0:
			continue
		var near: bool = absf((p["at"] as Vector2).x - flight.x) < OpenSky.SEEN_BY_SONAR
		if int(p["id"]) == World.target:
			_aim(_next_target())
		_lay_to_rest(p)
		if near:
			hud.say("%s has gone down through the fire, and everything aboard went with her." % _capital(String(p["name"])), 6.0)
	if at_city or grappled or docked:
		return
	_random_wait -= dt
	if _random_wait > 0.0:
		return
	_random_wait = _rng.randf_range(OpenSky.RANDOM_EVERY[0], OpenSky.RANDOM_EVERY[1])
	var count: int = 0
	for p: Dictionary in World.live:
		if p.get("random", false) and not p.get("rest", false):
			count += 1
	if count >= OpenSky.RANDOM_MAX:
		return
	# Somewhere ahead, the way you're going, or further out from the city if you're stopped.
	var way: float = signf(flight.speed) if absf(flight.speed) > 0.5 else (1.0 if flight.x >= City.AT.x else -1.0)
	var x: float = flight.x + way * _rng.randf_range(90.0, 170.0)
	var h: float = clampf(flight.height + _rng.randf_range(-25.0, 10.0), T.STORM_TOP + 6.0, 95.0)
	last_random = World.add_random_place(OpenSky.make_random(x, h, _rng))
	if _has_room("sonar"):
		hud.say("I can hear a wreck up ahead, and she's sinking. Quick, if we're going.", 6.0)


## A wreck that's sunk lies under the fire from then on, where she went down, with whatever was left aboard. Only the
## last few are kept.
func _lay_to_rest(p: Dictionary) -> void:
	p["rest"] = true
	p["sunk"] = true
	var x: float = (p["at"] as Vector2).x
	for i: int in Planet.SUNK_KEPT + Planet.RESTING_MAX + 1:
		for q: Dictionary in World.live:
			if q != p and q.get("rest", false) and absf((q["at"] as Vector2).x - x) < Planet.RESTING_APART:
				x = (q["at"] as Vector2).x + Planet.RESTING_APART + 1.0
	p["at"] = Vector2(x, _rng.randf_range(Planet.RESTING_AT[0], Planet.RESTING_AT[1]))
	var lying: Array[int] = []
	for q: Dictionary in World.live:
		if q.get("sunk", false) and int(q["id"]) != World.target:
			lying.append(int(q["id"]))
	if lying.size() > Planet.SUNK_KEPT:
		World.remove_place(lying[0])


## The old wrecks under the fire. They're only put there once you're low enough, with a weight to get down to them.
func _step_resting(dt: float) -> void:
	if grappled or docked or at_city or not Flight.HAS_SINKER or flight.height > Planet.RESTING_FROM:
		return
	_rest_wait -= dt
	if _rest_wait > 0.0:
		return
	_rest_wait = 4.0
	var near: int = 0
	for p: Dictionary in World.live.duplicate():
		if not p.get("rest", false) or p.has("gloom"):
			continue
		var off: float = absf((p["at"] as Vector2).x - flight.x)
		if off < Planet.RESTING_FAR:
			near += 1
		elif not p.get("sunk", false) and int(p["id"]) != World.target:
			World.remove_place(int(p["id"]))
	if near >= Planet.RESTING_MAX:
		return
	var way: float = signf(flight.speed) if absf(flight.speed) > 0.5 else (1.0 if _rng.randf() < 0.5 else -1.0)
	if near == 1:
		way = -way
	# She lies as clear of the fire ice as there's space for, so there's time to work before a stream drifts over you.
	var x: float = 0.0
	var clear: float = -1.0
	for i: int in 8:
		var try_x: float = flight.x + way * _rng.randf_range(Planet.RESTING_OFF[0], Planet.RESTING_OFF[1])
		var gap: float = INF
		for s: Storm.Stream in flight.storm.streams:
			gap = minf(gap, absf(Storm.gap(s.x, try_x)) - s.half)
		for q: Dictionary in World.live:
			if (q["at"] as Vector2).y < Planet.FIRE_ENDS:
				gap = minf(gap, absf((q["at"] as Vector2).x - try_x) - Planet.RESTING_APART)
		if gap > clear:
			clear = gap
			x = try_x
	if clear < Planet.RESTING_CLEAR:
		return   # Nowhere good just now. It tries again in a few seconds.
	var w: Dictionary = OpenSky.make_random(x, _rng.randf_range(Planet.RESTING_AT[0], Planet.RESTING_AT[1]), _rng, 2)
	w["found"] = Planet.RESTING_FOUND[_rng.randi() % Planet.RESTING_FOUND.size()]
	var p: Dictionary = World.live_place(World.add_random_place(w))
	p["rest"] = true


## The last wreck with no job that turned up, by its id.
var last_random: int = -1


func _has_room(room: String) -> bool:
	return Jobs.has_room(flight, room)


## The nearest wreck with no job you can see on the scope, further with a sonar room, or nowhere.
func _random_seen(sinking: bool = false) -> Vector2:
	var reach: float = _sight()
	var best: Vector2 = Vector2.INF
	var best_d: float = reach
	for p: Dictionary in World.live:
		if not p.get("random", false) or int(p["id"]) == World.target or sinking and p.get("rest", false):
			continue
		var at: Vector2 = p["at"]
		var d: float = Vector2(at.x - flight.x, at.y - flight.height).length()
		if d < best_d:
			best_d = d
			best = at
	return best


## The sonar room's ping: every wreck with no job in range, which way she lies and how long she has.
func _ping() -> void:
	_sounds.play("bell", 0.4, 1.6)
	var bits: PackedStringArray = PackedStringArray()
	for p: Dictionary in World.live:
		if not p.get("random", false):
			continue
		var at: Vector2 = p["at"]
		var d: float = Vector2(at.x - flight.x, at.y - flight.height).length()
		if d > OpenSky.SEEN_BY_SONAR * 1.5:
			continue
		var side: String = "ahead" if (at.x - flight.x) * (1.0 if flight.x >= City.AT.x else -1.0) > 0.0 else "back towards the city"
		var below: String = "below you" if at.y < flight.height - 8.0 else ("above you" if at.y > flight.height + 8.0 else "level with you")
		if p.has("gloom"):
			bits.append("%s, %s, lost in the dark" % [p["name"], side])
			continue
		if p.get("rest", false):
			bits.append("%s, %s, lying under the fire" % [p["name"], side])
			continue
		var mins: int = maxi(1, int(round(float(p["life"]) / 60.0)))
		bits.append("%s, %s and %s, with about %d %s before she's gone" % [p["name"], side, below, mins, "minute" if mins == 1 else "minutes"])
	if bits.is_empty():
		hud.tell("Ping. Nothing out there yet but weather.")
	else:
		hud.tell("Ping. " + _capital("; ".join(bits)) + ".")


# --- Trade: selling goods in the city and at the rafts, and buying the rafts' goods cheap ---

## The market that's open ("city", "kettle" or a raft's key), the raft you're stopped beside (its place in
## OpenSky.RAFTS, or -1), how many crates each raft has left of what it sells, and the wait for more to come in.
var _market: String = ""
var _raft: int = -1
var _stock: Dictionary = {}
var _restock: float = OpenSky.RAFT_RESTOCK


func _step_trade(dt: float) -> void:
	if _stock.is_empty():
		for r: Dictionary in OpenSky.RAFTS:
			var each: Dictionary = {}
			for good: String in r["sells"]:
				each[good] = OpenSky.RAFT_STOCK
			_stock[r["key"]] = each
	for key: String in Cities.MARKETS:
		if not _stock.has(key):
			var each: Dictionary = {}
			for good: String in _market_sells(key):
				each[good] = OpenSky.RAFT_STOCK
			if Cities.MARKETS[key].has("air"):
				each["air"] = Cities.AIR_BOTTLES
			_stock[key] = each
	_restock -= dt
	if _restock <= 0.0:
		_restock = OpenSky.RAFT_RESTOCK
		for key: String in _stock:
			for good: String in _stock[key]:
				_stock[key][good] = mini(Cities.AIR_BOTTLES if good == "air" else OpenSky.RAFT_STOCK, int(_stock[key][good]) + 1)
	var marks: Array[Vector2] = []
	for r: Dictionary in OpenSky.RAFTS:
		marks.append(Vector2(r["at"][0], r["at"][1]))
	hud.rafts = marks
	# Fly off and you're no longer beside her.
	Jobs.beside = String(OpenSky.RAFTS[_raft]["key"]) if _raft >= 0 else ""
	_point_at_keel()
	if _raft >= 0:
		var was: Vector2 = marks[_raft]
		if absf(was.x - flight.x) > 30.0 or absf(was.y - flight.height) > 25.0:
			_raft = -1
			hands.raft_trade = ""
	if _raft >= 0 or grappled or absf(flight.speed) > flight.full_speed() * 0.4:
		return
	for i: int in marks.size():
		if absf(marks[i].x - flight.x) < 15.0 and absf(marks[i].y - flight.height) < 15.0:
			var r: Dictionary = OpenSky.RAFTS[i]
			_raft = i
			Jobs.beside = String(r["key"])
			hands.raft_trade = _raft_word()
			_rumour_in = RUMOUR_AFTER
			hud.say("These are %s. %s You can trade with them from the bow." % [r["name"], r["found"]], 8.0)
			_raft_speaks()
			break


## The goods crates aboard (not still on a wreck's deck), of one kind.
func _goods_crates(good: String) -> Array[Crate]:
	var out: Array[Crate] = []
	var kind: int = Crate.Kind.get(good.to_upper(), -1)
	for c: Crate in crates:
		if c.kind == kind and not c.gone() and not c.carried and not _wreck_crates.has(c):
			out.append(c)
	return out


## How many of a good you have aboard, opened or still in their crates.
func _goods_aboard(good: String) -> int:
	return flight.stores.count[good] + _goods_crates(good).size() * int(OpenSky.CRATE_OF[good])


func _market_name(where: String) -> String:
	match where:
		"city":
			return "Chandler"
		"kettle":
			return "The Kettle"
	if Cities.MARKETS.has(where):
		return String(Cities.MARKETS[where]["name"])
	for r: Dictionary in OpenSky.RAFTS:
		if r["key"] == where:
			return String(r["name"]).capitalize()
	return ""


## What a market buys and sells, each with its price for one.
func _market_buys(where: String) -> Dictionary:
	match where:
		"city":
			return OpenSky.CITY_BUYS
		"kettle":
			return OpenSky.KETTLE_BUYS
		"elsewhere_market":
			return World.wander.get("buys", {})
	if Cities.MARKETS.has(where):
		return Cities.MARKETS[where]["buys"]
	for r: Dictionary in OpenSky.RAFTS:
		if r["key"] == where:
			return r["buys"]
	return {}


func _market_sells(where: String) -> Dictionary:
	if where == "elsewhere_market":
		return World.wander.get("sells", {})
	if Cities.MARKETS.has(where):
		return Cities.MARKETS[where]["sells"]
	for r: Dictionary in OpenSky.RAFTS:
		if r["key"] == where:
			return r["sells"]
	return {}


## Who else pays the most for a good: home, the rafts, or a city you've heard of. Elsewhere's prices are anybody's guess.
func _best_buyer(good: String, where: String) -> Array:
	var best: Array = OpenSky.best_buyer(good, where)
	for c: Dictionary in World.known_cities():
		if c.get("wanders", false):
			continue
		for p: Dictionary in c["piers"]:
			for s: Dictionary in p["stalls"]:
				var pays: int = int(_market_buys(s["key"]).get(good, 0)) if s["does"] == "market" and s["key"] != where else 0
				if pays > (int(best[1]) if not best.is_empty() else 0):
					best = [String(c["name"]) if (c["piers"] as Array).size() == 1 else "%s in %s" % [p["name"], c["name"]], pays]
	return best


## The counter: one row to sell each good they want, and one to buy a crate of each good they sell. Every row says
## the whole sum, and whether anybody else pays more, so trading never needs any sums.
func _show_market(where: String, note: String = "") -> void:
	hands.let_go()
	_market = where
	var rows: Array[Dictionary] = []
	var buys: Dictionary = _market_buys(where)
	for good: String in buys:
		var n: int = _goods_aboard(good)
		if n == 0 and OpenSky.UNHEARD.has(good):
			continue
		var price: int = int(buys[good])
		var best: Array = _best_buyer(good, where)
		var word: String = "Word is %s pays more." % best[0] if not best.is_empty() and int(best[1]) > price else "Nobody pays better."
		rows.append({"title": "Sell your %s" % OpenSky.goods_word(good), "do": "sell:" + good, "ready": n > 0,
			"price": -price * (n if n > 0 else int(OpenSky.CRATE_OF[good])), "per": "for the lot" if n > 0 else "a crate",
			"words": ("You have %s. %s" % [OpenSky.goods(good, n), word]) if n > 0 else word,
			"why": "You've no %s aboard." % OpenSky.goods_word(good)})
	var errand: Dictionary = _errand_at(where)
	if not errand.is_empty():
		rows.push_front({"title": "%s to %s" % [Errands.errand(errand["errand"])["do"], Errands.street(errand["city"])],
			"do": "errand", "ready": true, "price": -int(errand["pay"]), "per": "when you get there", "words": errand["ask"], "why": ""})
	var pays_air: int = int(Cities.MARKETS.get(where, {}).get("air", 0))
	if pays_air > 0 and Flight.AIR_HOLDS > 0.0:
		var tens: int = _air_tens(where)
		var full: bool = int(_stock.get(where, {}).get("air", 0)) <= 0
		rows.append({"title": "Sell them your air", "do": "sell:air", "ready": tens > 0, "price": -pays_air * maxi(tens, 1), "per": "for %d seconds of it" % (maxi(tens, 1) * 10),
			"words": "You have %d seconds of good air in her tank. You'll need some to get back up." % roundi(flight.air_tank),
			"why": "Their bottles are all full. Come back when they've breathed some." if full else "There isn't enough in her tank."})
	if where == "city" and flight.ember_holds() > 0.0:
		var gas: int = int(flight.ember)
		rows.append({"title": "Sell your ember gas", "do": "sell:ember", "ready": gas > 0, "price": -(gas if gas > 0 else int(flight.ember_holds())) * OpenSky.EMBER_PRICE, "per": "" if gas > 0 else "a full tank",
			"words": "Her ember tank's %d%% full." % int(round(100.0 * flight.ember / flight.ember_holds())),
			"why": "Her ember tank's empty. Scoop ember gas off the cloud tops, with the lever on heat."})
	if where == "city" and flight.foul_holds() > 0.0:
		var bad: int = int(flight.foul)
		rows.append({"title": "Sell your foul air", "do": "sell:foul", "ready": bad > 0, "price": -(bad if bad > 0 else int(flight.foul_holds())) * OpenSky.FOUL_PRICE, "per": "" if bad > 0 else "a full tank",
			"words": "Her foul air tank's %d%% full, and the chemists want it." % int(round(100.0 * flight.foul / flight.foul_holds())),
			"why": "Her foul air tank's empty. Scoop the green haze down in the deep, with the lever on oxygen."})
	var sells: Dictionary = _market_sells(where)
	for good: String in sells:
		var cost: int = int(sells[good]) * int(OpenSky.CRATE_OF[good])
		var left: int = int(_stock.get(where, {}).get(good, 0))
		var best: Array = _best_buyer(good, where)
		var word: String = ""
		if not best.is_empty():
			var more: String = OpenSky.times(int(best[1]), int(sells[good]))
			word = " Word is %s pays %s as much." % [best[0], more] if more != "" else ""
		var room: bool = hold_fits(1.0)
		rows.append({"title": "Buy a crate of %s" % OpenSky.goods_word(good), "do": "buy:" + good, "ready": left > 0 and flight.money >= cost and room, "price": cost, "per": "a crate",
			"words": "They have %s left.%s" % ["%d crates" % left if left != 1 else "one crate", word] if left > 0 else "They've none to spare just now, and more will come in.%s" % word,
			"why": "They've none left. Come back later." if left <= 0 else ("You can't afford it yet." if flight.money < cost else "Your hold's full. Sell something first, or throw something out.")})
	var line: String = ""
	match where:
		"city":
			line = "The chandler leans on the counter. \"I'll take any goods you bring in, at a fair price, and tell you who pays better.\""
		"kettle":
			line = "Odile looks up from her stove. \"Fish! I'll pay well for every one you bring me.\""
		_ when Cities.MARKETS.has(where):
			line = Cities.MARKETS[where]["line"]
		_:
			line = String(OpenSky.RAFTS[maxi(_raft, 0)]["hello"]) if _raft >= 0 else ""
	hud.show_yard(line, rows)
	hud.yard.title = _market_name(where)
	hud.yard.note = note
	_tell("trade_first", "They buy and sell by the crate here. It's all heavy, so a full hold takes more heat to lift.", 7.0, "chat")


## How many tens of seconds of your air a market will take: what's in her tank, or what they've bottles for.
func _air_tens(where: String) -> int:
	return mini(int(flight.air_tank / 10.0), int(_stock.get(where, {}).get("air", 0)))


func _sell(good: String) -> String:
	if good == "air":
		var tens: int = _air_tens(_market)
		var pays: int = tens * int(Cities.MARKETS.get(_market, {}).get("air", 0))
		if pays <= 0:
			return ""
		flight.air_tank -= float(tens) * 10.0
		_stock[_market]["air"] = int(_stock[_market]["air"]) - tens
		flight.money += pays
		_sounds.play("clink", 0.6, 1.1)
		return "They've drawn off your air and paid you %s for it." % OpenSky.money(pays)
	if good == "foul":
		var bad: int = int(flight.foul)
		if bad <= 0:
			return ""
		flight.foul -= float(bad)
		flight.money += bad * OpenSky.FOUL_PRICE
		_sounds.play("clink", 0.6, 1.1)
		return "The chemists have drawn off her foul air into their flasks and paid you %s." % OpenSky.money(bad * OpenSky.FOUL_PRICE)
	if good == "ember":
		var gas: int = int(flight.ember)
		if gas <= 0:
			return ""
		flight.ember -= float(gas)
		flight.money += gas * OpenSky.EMBER_PRICE
		_sounds.play("clink", 0.6, 1.1)
		return "The chandler's emptied her ember tank into his bottles and paid you %s." % OpenSky.money(gas * OpenSky.EMBER_PRICE)
	var n: int = _goods_aboard(good)
	var price: int = int(_market_buys(_market).get(good, 0))
	if n <= 0 or price <= 0:
		return ""
	flight.money += n * price
	flight.sold += n * price
	flight.stores.count[good] = 0
	for c: Crate in _goods_crates(good):
		crates.erase(c)
		c.queue_free()
	_sounds.play("clink", 0.6, 1.1)
	return "You've sold %s for %s." % [OpenSky.goods(good, n), OpenSky.money(n * price)]


func _buy(good: String) -> String:
	var cost: int = int(_market_sells(_market).get(good, 0)) * int(OpenSky.CRATE_OF[good])
	var left: int = int(_stock.get(_market, {}).get(good, 0))
	if left <= 0 or flight.money < cost or not hold_fits(1.0):
		return ""
	flight.money -= cost
	_stock[_market][good] = left - 1
	flight.stores.add(good, int(OpenSky.CRATE_OF[good]))
	_sounds.play("clink", 0.5, 1.3)
	return "They've passed a crate of %s across, and it's in your hold." % OpenSky.goods_word(good)


# --- Getting home: the tank is how far you can go ---

var _home_wait: float = 0.0
var _home_need: float = -1.0
## 1 once you've been told you're getting near the heat it takes to get home, 2 once you're past it. Back to 0 at the city.
var _home_warned: int = 0


## How far out she is sets how rough the weather is, and her heat sets how far she can go and still get home.
func _step_home(dt: float) -> void:
	flight.far = clampf(absf(flight.x - City.AT.x) / T.FAR_EDGE, 0.0, 1.0)
	if at_city:
		_home_need = -1.0
		# So it's worked out afresh the moment you cast off, or the robot shouts about heat you have.
		_home_wait = 0.0
		hud.home_heat = -1.0
		return
	_home_wait -= dt
	if _home_wait <= 0.0:
		_home_wait = 0.25
		_home_need = flight.heat_to_reach(City.AT)
	var holds: float = maxf(flight.tank_holds(), 0.001)
	hud.home_heat = _home_need / holds if _home_need > 0.0 else (1.0 if _home_need < 0.0 else -1.0)
	if flight.draught != 0.0:
		# The air's carrying her, so it doesn't matter what she's got.
		hud.home_heat = -1.0
	if _home_need <= 0.0 and _home_need != -1.0:
		return
	if _home_need > 0.0 and flight.far > 0.2:
		_tell("home_heat", "See the pale mark on the heat bar? That's how much it takes to get home from here.", 9.0)
	var short: bool = _home_need < 0.0 or flight.tank < _home_need
	if short and _home_warned < 2 and flight.flow_scoop < 0.01 and flight.draught == 0.0:
		if _home_warned < 1:
			hud.robot("We don't have the heat to get home! Scoop some up!", true)
		_home_warned = 2
		hud.say("She hasn't the heat left to get home! Find a current and scoop it.", 8.0, "danger")
		hud.warn("heat")
		_sounds.play("bell", 0.4, 0.7)
	elif not short and _home_warned < 1 and flight.tank < _home_need * 1.25 and flight.draught == 0.0:
		hud.robot("We've only just got the heat to get home.", true)
		_home_warned = 1
		hud.say("She's getting near the heat it'd take to get home, so don't go much further.", 7.0, "danger")
		hud.warn("heat", 5.0)
	elif not short and flight.tank > _home_need * 1.6:
		_home_warned = 0


# --- Floating islands ---

## The islands are always in the open sky. What you dig off one comes back a while after you've flown away.
func _step_islands(dt: float) -> void:
	for w: Dictionary in OpenSky.ISLANDS:
		var there: bool = false
		for p: Dictionary in World.live:
			if p.get("island", false) and p["name"] == w["name"]:
				there = true
				break
		if not there:
			World.add_island(w)
	var marks: Array[Vector2] = []
	for w: Dictionary in OpenSky.ISLANDS:
		marks.append(Vector2(w["at"][0], w["at"][1]))
	hud.islands = marks
	for p: Dictionary in World.live:
		if not p.get("island", false) or int(p["id"]) == World.target:
			continue
		# What grows back: everything but a cache that's been taken.
		var back: Array = []
		for i: int in (p["salvage"] as Array).size():
			if String(p["salvage"][i][0]) != "finds" or (p["left"] as Array).has(i):
				back.append(i)
		if (p["left"] as Array).size() >= back.size():
			p["regrow"] = OpenSky.ISLAND_REGROW
			continue
		p["regrow"] = float(p.get("regrow", OpenSky.ISLAND_REGROW)) - dt
		if float(p["regrow"]) <= 0.0:
			p["left"] = back
			p["regrow"] = OpenSky.ISLAND_REGROW

