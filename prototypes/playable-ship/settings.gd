extends RefCounted
## The player's settings: the window, the sound, the steady view and which keys do what. They're kept in their own
## file, apart from the voyage, so they last from one voyage to the next.

const FILE := "user://settings.cfg"
const WINDOW_MODES: Array[String] = ["Windowed", "Borderless window", "Fullscreen"]
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2560, 1440)]
## Frames a second. 0 is no limit.
const FPS: Array[int] = [30, 60, 120, 144, 0]
## The keys you can change, in the order the controls screen lists them, and what each starts as.
const KEY_ACTIONS: Array[String] = ["move_left", "move_right", "climb_up", "climb_down", "grab", "mend", "jump", "next", "build", "inventory", "logbook", "labels", "pause"]
const DEFAULT_KEYS: Dictionary[String, int] = {
	"move_left": KEY_A, "move_right": KEY_D, "climb_up": KEY_W, "climb_down": KEY_S, "grab": KEY_E, "mend": KEY_F, "jump": KEY_SPACE, "next": KEY_Q,
	"build": KEY_B, "inventory": KEY_TAB, "logbook": KEY_L, "labels": KEY_ALT, "pause": KEY_P}
## Keys that always work as well, unless you've given them to something else.
const EXTRA_KEYS: Dictionary[String, Array] = {
	"move_left": [KEY_LEFT], "move_right": [KEY_RIGHT], "climb_up": [KEY_UP], "climb_down": [KEY_DOWN], "inventory": [KEY_I]}
## Keys the menus need, so they can't be given away.
const KEPT_KEYS: Array[int] = [KEY_ESCAPE, KEY_ENTER]

var window_mode: int = 0
var size: int = 1
var vsync: bool = true
var fps: int = 120
var master: float = 1.0
var music: float = 0.7
var effects: float = 1.0
var ambience: float = 1.0
var steady: bool = false
## How much P4.RR.0T, the little robot, says out loud: 0 his few things, 1 only danger, 2 nothing.
const TALK: Array[String] = ["speaks up when it matters", "only warns you of danger", "silent (he still points things out)"]
var talk: int = 0
## Whether he shows you how things work (guide.gd). You can ask him either way.
var hints: bool = true
var keys: Dictionary[String, int] = DEFAULT_KEYS.duplicate()
## Off while the robot checks the game: nothing is read from or written to the player's file, and the window is
## left alone.
var live: bool = true


func load_file() -> void:
	if not live:
		return
	var f: ConfigFile = ConfigFile.new()
	if f.load(FILE) != OK:
		return
	window_mode = clampi(int(f.get_value("display", "window_mode", window_mode)), 0, WINDOW_MODES.size() - 1)
	size = clampi(int(f.get_value("display", "size", size)), 0, SIZES.size() - 1)
	vsync = bool(f.get_value("display", "vsync", vsync))
	fps = int(f.get_value("display", "fps", fps))
	if not FPS.has(fps):
		fps = 120
	master = clampf(float(f.get_value("sound", "master", master)), 0.0, 1.0)
	music = clampf(float(f.get_value("sound", "music", music)), 0.0, 1.0)
	effects = clampf(float(f.get_value("sound", "effects", effects)), 0.0, 1.0)
	ambience = clampf(float(f.get_value("sound", "ambience", ambience)), 0.0, 1.0)
	steady = bool(f.get_value("game", "steady", steady))
	talk = clampi(int(f.get_value("game", "robot", talk)), 0, TALK.size() - 1)
	hints = bool(f.get_value("game", "hints", hints))
	for action: String in KEY_ACTIONS:
		var code: int = int(f.get_value("keys", action, keys[action]))
		if code > 0 and not KEPT_KEYS.has(code):
			keys[action] = code


func save_file() -> void:
	if not live:
		return
	var f: ConfigFile = ConfigFile.new()
	f.set_value("display", "window_mode", window_mode)
	f.set_value("display", "size", size)
	f.set_value("display", "vsync", vsync)
	f.set_value("display", "fps", fps)
	f.set_value("sound", "master", master)
	f.set_value("sound", "music", music)
	f.set_value("sound", "effects", effects)
	f.set_value("sound", "ambience", ambience)
	f.set_value("game", "steady", steady)
	f.set_value("game", "robot", talk)
	f.set_value("game", "hints", hints)
	for action: String in KEY_ACTIONS:
		f.set_value("keys", action, keys[action])
	f.save(FILE)


func apply_all() -> void:
	apply_display()
	apply_sound()
	apply_keys()


func apply_display() -> void:
	if not live or DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	match window_mode:
		0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var screen: int = DisplayServer.window_get_current_screen()
			var room: Rect2i = DisplayServer.screen_get_usable_rect(screen)
			var want: Vector2i = Vector2i(mini(SIZES[size].x, room.size.x), mini(SIZES[size].y, room.size.y))
			DisplayServer.window_set_size(want)
			DisplayServer.window_set_position(room.position + (room.size - want) / 2)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)


## The sound goes through four sliders: everything, the music, the one-off sounds, and the wind and other
## constant ones.
static func make_buses() -> void:
	for bus: String in ["Music", "Effects", "Ambience"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


func apply_sound() -> void:
	make_buses()
	for pair: Array in [["Master", master], ["Music", music], ["Effects", effects], ["Ambience", ambience]]:
		var i: int = AudioServer.get_bus_index(pair[0])
		var v: float = pair[1]
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


func apply_keys() -> void:
	for action: String in KEY_ACTIONS:
		if not InputMap.has_action(action):
			continue
		for e: InputEvent in InputMap.action_get_events(action):
			if e is InputEventKey:
				InputMap.action_erase_event(action, e)
		var codes: Array[int] = [keys[action]]
		for extra: int in EXTRA_KEYS.get(action, []):
			if not keys.values().has(extra):
				codes.append(extra)
		for code: int in codes:
			var e: InputEventKey = InputEventKey.new()
			e.physical_keycode = code as Key
			InputMap.action_add_event(action, e)


## Gives an action a new key. If something else had that key, the two swap. Returns false for a key that's kept.
func set_key(action: String, code: int) -> bool:
	if KEPT_KEYS.has(code) or code <= 0:
		return false
	for other: String in KEY_ACTIONS:
		if other != action and keys[other] == code:
			keys[other] = keys[action]
	keys[action] = code
	apply_keys()
	save_file()
	return true


func reset_keys() -> void:
	keys = DEFAULT_KEYS.duplicate()
	apply_keys()
	save_file()


func key_name(action: String) -> String:
	var words: String = OS.get_keycode_string(keys[action] as Key)
	return words if words != "" else "?"
