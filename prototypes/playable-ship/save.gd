extends RefCounted
## Saving and loading a voyage.
##
## One voyage is one file in the user's folder. It holds everything that makes the ship yours: where it is, its
## heat, what's broken, what's built, every piece of pipe, every crate, the stores, what you've fitted and how far
## the voyage has got. Before a save replaces the file, the old one is kept as a backup, and loading falls back to
## the backup if the main file can't be read.

const T := preload("res://tuning.gd")
const World := preload("res://world.gd")
const Flight := preload("res://flight.gd")
const Pipes := preload("res://pipes.gd")
const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")
const Marks := preload("res://marks.gd")

## Goes up when the file's layout changes. _migrate() brings older files up to date.
const VERSION := 1
const FILE := "user://voyage.json"
const BACKUP := "user://voyage.backup.json"

## Flight values that are saved just as they are.
const FLIGHT_PLAIN: Array[String] = [
	"x", "height", "speed", "climb_speed", "lean", "set_speed", "tank_kind", "tank", "left", "right", "set_left",
	"set_right", "workshop_amount", "boiler_door_open", "made", "boiler_built", "boiler_share", "boiler_x",
	"near_scoop", "room_built", "bubble_built", "sonar_built", "chart_built", "warmth", "cargo_lost", "total_in",
]


static func exists(file: String = FILE) -> bool:
	return FileAccess.file_exists(file) or (file == FILE and FileAccess.file_exists(BACKUP))


## A line about the saved voyage for the title screen, or "" if there isn't one.
static func summary(file: String = FILE) -> String:
	var d: Dictionary = read(file)
	if d.is_empty():
		return ""
	var where: String = World.PLACES[clampi(int(d["world"].get("index", 0)), 0, World.PLACES.size() - 1)]["name"]
	if bool(d["world"].get("open", false)):
		where = String(preload("res://cities.gd").city_of(String(d["trip"].get("pier", "ember"))).get("name", "Ember Reach")) if bool(d["trip"].get("at_city", false)) else "Out in the open sky"
		# Once she's been named, the log's headed with it.
		var called: String = String(d.get("design", {}).get("called", ""))
		if called != "":
			where = "%s\n%s" % [called, where]
	return "%s  ·  %s" % [where if not bool(d["world"].get("ended", false)) else "Voyage complete", written(String(d.get("when", "")))]


const MONTHS: Array[String] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

## A save's date as you'd write it in a logbook: "2026-12-20 11:27" becomes "20 December, 11:27".
static func written(when: String) -> String:
	var bits: PackedStringArray = when.get_slice(" ", 0).split("-")
	if bits.size() != 3 or not bits[1].is_valid_int() or int(bits[1]) < 1 or int(bits[1]) > 12:
		return when
	return "%d %s, %s" % [int(bits[2]), MONTHS[int(bits[1]) - 1], when.get_slice(" ", 1)]


# --- Writing ---

static func write(game: Node, file: String = FILE) -> bool:
	var text: String = JSON.stringify(pack(game), "\t")
	if FileAccess.file_exists(file) and file == FILE:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(file), ProjectSettings.globalize_path(BACKUP))
	var f: FileAccess = FileAccess.open(file + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	# Written whole to a spare file first, so a crash part-way never leaves half a save.
	var dir: DirAccess = DirAccess.open("user://")
	if dir == null:
		return false
	return dir.rename(file + ".tmp", file) == OK


static func pack(game: Node) -> Dictionary:
	var f: Flight = game.flight
	# Crates still standing on a wreck that's alongside belong to her, not to your ship: they're saved as hers.
	var left: Array[int] = game.winch.salvage_left.duplicate()
	var on_wreck: Array[Crate] = []
	if game.docked and not game.at_city:
		for c: Crate in game._wreck_crates:
			if is_instance_valid(c) and not c.gone() and not c.carried and c.position.x > Ship.DECK_RIGHT + 30.0:
				on_wreck.append(c)
				left.append(game._wreck_crates[c])
	# The wreck you're working keeps its own count of what's left aboard her, for when you go back to her.
	if World.open and not World.live_place(World.target).is_empty():
		World.live_place(World.target)["left"] = left.duplicate()
	var flight: Dictionary = {}
	for k: String in FLIGHT_PLAIN:
		flight[k] = f.get(k)
	flight["parts"] = f.parts.duplicate()
	flight["queue"] = f.queue.duplicate()
	flight["outs"] = f.outs.duplicate()
	flight["boiler_at"] = _v(f.boiler_at)
	flight["room_at"] = _v(f.room_at)
	flight["charge"] = f.charge
	flight["caught"] = f.caught
	flight["deepest"] = f.deepest
	flight["highest"] = f.highest
	flight["patched"] = f.patched
	flight["sold"] = f.sold
	flight["far_line"] = f.far_line if f.far_line < INF else -1.0
	flight["high_out"] = f.high_out
	flight["fullest"] = f.fullest
	flight["soup"] = f.soup
	flight["kept"] = f.kept.duplicate()
	flight["chapter"] = f.chapter.duplicate()
	flight["joints"] = f.joints.duplicate()
	flight["band_reached"] = f.band_reached
	flight["sinker"] = f.sinker
	flight["sail_up"] = f.sail_up
	flight["dust"] = f.dust
	flight["air_tank"] = f.air_tank
	flight["scoop_to"] = f.scoop_to
	flight["stale"] = f.stale
	flight["fitted"] = f.fitted.keys()
	flight["known"] = f.known.keys()
	flight["pinned"] = f.pinned
	flight["jobs"] = f.jobs.duplicate()
	flight["standing"] = f.standing
	flight["money"] = f.money
	flight["debt"] = f.debt
	flight["rooms"] = f.rooms.duplicate(true)
	flight["ember"] = f.ember
	flight["foul"] = f.foul
	flight["fittings"] = f.fittings.duplicate()
	flight["cut_rank"] = f.cut_rank
	flight["stores"] = {"count": f.stores.count.duplicate(), "supplies": f.stores.supplies}
	var pieces: Array = []
	for p: Pipes.Piece in f.pipes.pieces:
		pieces.append({"a": [p.a.x, p.a.y], "b": [p.b.x, p.b.y], "broken": p.broken, "valve": p.valve, "amount": p.amount})
	flight["pipes"] = pieces
	var currents: Array = []
	for c: Variant in f.storm.currents:
		currents.append(c.x)
	var patches: Array = []
	for p: Variant in f.storm.patches:
		patches.append(p.x)
	flight["storm"] = {"time": f.storm.time, "currents": currents, "patches": patches}
	var crates: Array = []
	for c: Crate in game.crates:
		if c.gone() or on_wreck.has(c):
			continue
		crates.append({"kind": Crate.NAMES[c.kind], "at": _v(c.position), "turn": c.rotation, "tied": c.tied,
			"trim_x": c.trim_x, "contents": c.contents.duplicate(), "tag": c.tag, "crowns": c.crowns})
	return {
		"version": VERSION,
		"when": Time.get_datetime_string_from_system(false, true).left(16),
		"world": World.to_save(),
		"design": game.Built.design.to_save() if World.mark == Marks.BUILT else {},
		"flight": flight,
		"crates": crates,
		"player": {"at": _v(game.player.position), "well_fed": game.player.well_fed},
		"winch": {"salvage_left": left, "at": _v(game.winch.at)},
		"trip": game.trip_to_save(),
	}


# --- Reading ---

## The saved voyage, brought up to date, or {} if there isn't one that can be read.
static func read(file: String = FILE) -> Dictionary:
	for path: String in ([file, BACKUP] if file == FILE else [file]):
		if not FileAccess.file_exists(path):
			continue
		var json: JSON = JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK or not (json.data is Dictionary):
			continue
		var parsed: Dictionary = json.data
		var d: Dictionary = _migrate(parsed)
		if _sound(d):
			return d
	return {}


## Brings an older file's layout up to this version's. There's only one version so far.
static func _migrate(d: Dictionary) -> Dictionary:
	if int(d.get("version", 0)) > VERSION:
		return {}
	return d


## Whether a file has everything loading needs, so a damaged one is refused instead of half-loaded.
static func _sound(d: Dictionary) -> bool:
	for k: String in ["version", "world", "flight", "crates", "player", "winch", "trip"]:
		if not d.has(k):
			return false
	var flight: Dictionary = d["flight"]
	for k: String in FLIGHT_PLAIN:
		if not flight.has(k):
			return false
	for k: String in ["parts", "stores", "pipes", "storm", "fitted", "queue", "boiler_at", "room_at"]:
		if not flight.has(k):
			return false
	return (flight["parts"] as Array).size() == Flight.Part.size()


## Puts a saved voyage into a game that has just been started fresh. Returns false if there's nothing to load.
static func load_into(game: Node, file: String = FILE) -> bool:
	var d: Dictionary = read(file)
	if d.is_empty():
		return false
	return unpack(game, d)


## Puts a packed voyage into the game. Growing the ship uses this too, with the voyage as it stands.
static func unpack(game: Node, d: Dictionary) -> bool:
	game.hud.wallet.forget()
	# A voyage saved in a different ship: start fresh in that one first, so everything's built to her shape.
	var mark: int = int((d["world"] as Dictionary).get("mark", 3))
	if mark == Marks.BUILT:
		# The ship you built comes back as you laid her out.
		var layout: Dictionary = d.get("design", {})
		var was: RefCounted = game.Built.design
		game.Built.design = game.Built.Design.new()
		if not game.Built.design.from_save(layout):
			game.Built.design.begin(0)
		if World.mark != mark or was == null or was.to_save() != game.Built.design.to_save():
			game.refit(mark)
	elif World.mark != mark:
		game.refit(mark)
	World.from_save(d["world"])
	if Marks.fitted_open != World.open:
		# Saved on the old route, or in the open sky, and her layout differs between them: fit her the right way.
		Marks.fit(World.mark)
		game.ship.rebuild()
	var f: Flight = game.flight
	var flight: Dictionary = d["flight"]
	for k: String in FLIGHT_PLAIN:
		var was: Variant = f.get(k)
		f.set(k, int(flight[k]) if was is int else (bool(flight[k]) if was is bool else float(flight[k])))
	for i: int in f.parts.size():
		f.parts[i] = int(flight["parts"][i])
	f.queue.clear()
	for q: Variant in flight["queue"]:
		f.queue.append(int(q))
	for i: int in mini(f.outs.size(), (flight.get("outs", []) as Array).size()):
		f.outs[i] = float(flight["outs"][i])
	f.boiler_at = _to_v(flight["boiler_at"])
	f.scoop_to = int(flight.get("scoop_to", 0)) if Flight.AIR_HOLDS > 0.0 else 0
	f.stale = float(flight.get("stale", 0.0))
	f.charge = float(flight.get("charge", 0.0))
	f.caught = int(flight.get("caught", 0))
	f.deepest = float(flight.get("deepest", 999.0))
	f.highest = float(flight.get("highest", -999.0))
	f.patched = int(flight.get("patched", 0))
	f.sold = int(flight.get("sold", 0))
	f.far_line = float(flight.get("far_line", -1.0))
	if f.far_line < 0.0:
		f.far_line = INF
	f.high_out = float(flight.get("high_out", -999.0))
	f.fullest = float(flight.get("fullest", 0.0))
	f.soup = float(flight.get("soup", 1.0))
	f.kept = (flight.get("kept", {}) as Dictionary).duplicate()
	f.chapter.clear()
	for k: Variant in flight.get("chapter", {}):
		f.chapter[String(k)] = int(flight["chapter"][k])
	f.joints.clear()
	for n: Variant in flight.get("joints", []):
		f.joints.append(int(n))
	f.band_reached = int(flight.get("band_reached", 0))
	f.sinker = float(flight.get("sinker", 0.0))
	f.sail_up = bool(flight.get("sail_up", false))
	f.sail = 1.0 if f.sail_up else 0.0
	f.dust = float(flight.get("dust", 0.0))
	f.room_at = _to_v(flight["room_at"])
	f.fitted.clear()
	for k: Variant in flight["fitted"]:
		if World.UPGRADES.has(String(k)):
			f.fitted[String(k)] = true
	# Saves from before the blueprint wall: whatever is built or fitted counts as worked out.
	f.known.clear()
	for k: Variant in flight.get("known", []):
		f.known[String(k)] = true
	for k: String in f.fitted:
		f.known[k] = true
	for k: String in ["bubble", "sonar", "chart"]:
		if bool(f.get(k + "_built")):
			f.known[k] = true
	f.pinned = String(flight.get("pinned", ""))
	f.jobs.clear()
	var jobs: Dictionary = flight.get("jobs", {})
	for k: Variant in jobs:
		f.jobs[String(k)] = int(jobs[k])
	f.standing = int(flight.get("standing", 0))
	f.money = int(flight.get("money", 0))
	f.debt = int(flight.get("debt", 0))
	f.cut_rank = int(flight.get("cut_rank", 0))
	# The rooms she has, slot by slot. A save from a ship with a different layout starts with what she's built with.
	var rooms: Array = flight.get("rooms", [])
	f.rooms.clear()
	if rooms.size() == Ship.ROOM_SLOTS.size():
		for r: Variant in rooms:
			f.rooms.append((r as Dictionary).duplicate())
	else:
		f.rooms.assign(Ship.ROOM_START.duplicate(true))
	# What her tanks hold depends on her tank room. Saves from before the oxygen tank start with a full one.
	f.air_tank = clampf(float(flight.get("air_tank", f.air_holds())), 0.0, f.air_holds())
	f.ember = minf(float(flight.get("ember", 0.0)), f.ember_holds())
	f.foul = minf(float(flight.get("foul", 0.0)), f.foul_holds())
	# Her fittings: what was saved for the ones she has, and class D for any that wasn't.
	f.fittings = Ship.start_fittings()
	var fits: Dictionary = flight.get("fittings", {})
	for k: String in f.fittings:
		if fits.has(k):
			f.fittings[k] = String(fits[k])
	var stores: Dictionary = flight["stores"]
	for k: String in f.stores.count:
		f.stores.count[k] = int((stores["count"] as Dictionary).get(k, 0))
	f.stores.supplies = float(stores.get("supplies", 0.0))
	f.pipes.pieces.clear()
	for row: Variant in flight["pipes"]:
		var p: Pipes.Piece = Pipes.Piece.new()
		p.a = Vector2i(int(row["a"][0]), int(row["a"][1]))
		p.b = Vector2i(int(row["b"][0]), int(row["b"][1]))
		p.broken = bool(row["broken"])
		p.valve = bool(row["valve"])
		p.amount = float(row["amount"])
		f.pipes.pieces.append(p)
	if Pipes.PREBUILT and f.pipes.pieces.is_empty():
		f.pipes.prelay(Ship.BOILER_BERTHS, Ship.BOILER_SIZE, Ship.valve_reachable)
	f.pipes.boiler.clear()
	f.pipes.built.clear()
	if f.boiler_built:
		f.pipes.boiler = Pipes.places_in(game.ship.boiler_box())
	if f.room_built:
		f.pipes.built.append(game.ship.room_box())
	var storm: Dictionary = flight["storm"]
	f.storm.time = float(storm["time"])
	for i: int in mini(f.storm.currents.size(), (storm["currents"] as Array).size()):
		f.storm.currents[i].x = float(storm["currents"][i])
	for i: int in mini(f.storm.patches.size(), (storm["patches"] as Array).size()):
		f.storm.patches[i].x = float(storm["patches"][i])
	# The scoop's always reeled in, and nothing's moving, when you come back.
	f.scoop_out = 0.0
	f.scoop_dropping = false
	f.scoop_reeling = false
	f.scoop_shut = false
	f.beating = 0.0
	f.safe_left = T.SAFE_TIME
	game.ship.refresh_built()
	var crates: Array = []
	for row: Variant in d["crates"]:
		var kind: int = Crate.NAMES.find(String(row["kind"]))
		if kind >= 0:
			crates.append(row)
	game.load_crates(crates)
	game.player.position = _to_v(d["player"]["at"])
	game.player.reset_physics_interpolation()
	game.player.well_fed = float(d["player"].get("well_fed", 0.0))
	game.winch.salvage_left.clear()
	for i: Variant in d["winch"]["salvage_left"]:
		if int(i) < World.salvage().size():
			game.winch.salvage_left.append(int(i))
	game.trip_from_save(d["trip"])
	if not game.docked:
		# Crates used to tie themselves down on a pier too, and then hung in the air beside the ship when she left.
		for c: Crate in game.crates:
			if not c.gone() and c.position.x > Ship.DECK_RIGHT:
				c.position = game._stands_on(c.position, c.size.y * 0.5)
				c.reset_physics_interpolation()
	return true


static func erase(file: String = FILE) -> void:
	for path: String in ([FILE, BACKUP] if file == FILE else [file]):
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _v(v: Vector2) -> Array:
	return [v.x, v.y]


static func _to_v(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))
