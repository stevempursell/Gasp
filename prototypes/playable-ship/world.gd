extends RefCounted
## The voyage: the places you fly to, one after another, and what each one gives you.
##
## Everything about a place lives in PLACES, so adding one means adding a row here. The game only ever deals with
## two of them at a time: the place you're heading for now (its beacon points there, and you can winch from it),
## and the next one, which shows far away once you've earned it.
##
## A new voyage is in the open sky instead (sky.gd): it starts at the city, and the places in the sky are the ones
## the jobs you take have put there, held in "live". "target" says which of them the beacon's on, and place() and
## the rest answer for that one, so the code that flies you to a wreck and salvages it works the same for both.
## Old saves keep the fixed route.

## What kind of place it is. You winch salvage from a wreck. You only have to reach a light.
const OpenSky := preload("res://open_sky.gd")
const Night := preload("res://night.gd")
const Cities := preload("res://cities.gd")
const WRECK := "wreck"
const LIGHT := "light"

## Each place:
##   name     what the logbook calls it
##   at       how far across, then how high (the safe clouds are around 50, and the storm's top is 32)
##   kind     WRECK or LIGHT
##   salvage  the crates on it: what each is, then where it sits on the wreck
##   key      which of those crates is the one that matters
##   gives    what's in the key crate: "boiler", or "finds" for a strongbox
##   finds    the findings its key crate holds, for the blueprint wall (tech.gd)
##   found    what the logbook says when you find it
##   log      the page you bring home from it
const PLACES: Array[Dictionary] = [
	{
		"name": "The Marrow", "at": Vector2(300.0, 84.0), "kind": WRECK,
		"salvage": [["junk", -150.0], ["boiler", -75.0], ["junk", 10.0], ["plans", 96.0]], "key": 1, "gives": "boiler",
		"finds": {"instrument": 2, "sample": 1},
		"found": "She's a tender like yours, and her boiler looks sound.",
		"log": "To whoever finds the Marrow: we were the last stores tender in the supply line, and we couldn't keep up when the convoy went down the Staircase after the light. Please take the boiler, because a cold ship sinks and ours is no use to us now. Ada Finch, mate.",
	},
	{
		"name": "The Calliope", "at": Vector2(780.0, 108.0), "kind": WRECK,
		"salvage": [["junk", -150.0], ["finds", -70.0], ["junk", 20.0], ["junk", 96.0]], "key": 1, "gives": "finds",
		"finds": {"drawing": 2, "instrument": 1, "sample": 1},
		"found": "She was a music hall with balloons, and her strongbox is still lashed to the stage.",
		"log": "Nell, if this reaches you: the captain has taken the Calliope up so high that we can't hear the other ships any more. He swears the light below is singing back to our organ. I've listened every night and I can't hear it. The tank is full and there's nobody left aboard who'll burn it, so I'm going down in the tender to find you.",
	},
	{
		"name": "The Sparrowhawk", "at": Vector2(1010.0, 92.0), "kind": WRECK,
		"salvage": [["junk", -150.0], ["finds", -70.0], ["junk", -10.0], ["junk", 50.0], ["junk", 100.0]], "key": 1, "gives": "finds",
		"finds": {"drawing": 1, "instrument": 1},
		"found": "She's a repair tender with her decks stacked with spares nobody came back for.",
		"log": "Repair log, Sparrowhawk. We patched the Calliope's envelope twice this month and she still won't come down for a proper refit. I've got drawings for every hull in the convoy rolled up in the strongbox, and not one of those hulls is left up here to mend. Help yourself to whatever's useful.",
	},
	{
		"name": "The Wren's Errand", "at": Vector2(1250.0, 66.0), "kind": WRECK,
		"salvage": [["junk", -150.0], ["finds", -72.0], ["junk", 14.0], ["junk", 96.0]], "key": 1, "gives": "finds",
		"finds": {"drawing": 2, "instrument": 2, "sample": 1},
		"found": "She's a fast courier that has stopped dead, and her papers will be in the strongbox.",
		"log": "Carried by the courier Wren's Errand, for any ship that will take it: please don't follow the flagship thinking she is lost. She went down on purpose and took the convoy's lamp with her. My engine quit before I could tell anyone who mattered.",
	},
	{
		"name": "The Lantern Moth", "at": Vector2(1490.0, 46.0), "kind": WRECK,
		"salvage": [["junk", -150.0], ["finds", -72.0], ["junk", 14.0], ["junk", 96.0]], "key": 1, "gives": "finds",
		"finds": {"sample": 2},
		"found": "She's a survey ship sitting low over the storm with her sample racks still full.",
		"log": "Survey notes, Lantern Moth. The air changes as you go down. The ninth jar burns blue, and the twelfth you can almost breathe. The flagship asked for all our jars and never sent any back, so these few are the last we have.",
	},
	{
		"name": "The Halcyon", "at": Vector2(1720.0, 27.0), "kind": WRECK,
		"salvage": [["junk", -150.0], ["finds", -72.0], ["junk", 14.0], ["junk", 96.0]], "key": 1, "gives": "finds",
		"finds": {"drawing": 3, "sample": 2, "instrument": 1},
		"found": "She's an escort plated in iron, drifting at the storm's edge.",
		"log": "Captain's log, escort Halcyon. We followed the flagship into the weather as far as a timber hull could go, and the iron plates held. My crew didn't want to go any further and I didn't make them. I've seen the light for myself now. It's warm, and it's right below us.",
	},
	{
		"name": "The Deep Light", "at": Vector2(2180.0, -58.0), "kind": LIGHT,
		"salvage": [], "key": -1, "gives": "",
		"found": "Something is glowing at the bottom of the storm.",
		"log": "You've found the flagship Ardent Lamp. She's still afloat, moored to the warm heart of the storm with her lamp lit, and her log reads: \"We found where the heat comes from, and it's enough to keep us all. Tell the others it's safe to come down, and tell them to bring their homes.\"",
	},
]

## Wrecks off the main route. Each lies a little past the story wreck numbered "after", lower down. Nothing makes
## you go: stop beside one and it becomes the wreck you're at, or fly on and leave it. The Sonar set picks them up.
const SIDES: Array[Dictionary] = [
	{
		"name": "The Gull's Rest", "at": Vector2(885.0, 62.0), "kind": WRECK, "after": 1,
		"salvage": [["junk", -150.0], ["finds", -70.0], ["junk", -5.0], ["junk", 50.0], ["junk", 100.0]], "key": 1, "gives": "finds",
		"finds": {"drawing": 1, "instrument": 1},
		"found": "She's a fishing ketch riding low, with her nets still out.",
		"log": "Fishing ketch Gull's Rest. We caught fish off the cloud tops for the convoy's table. When the others went down we stayed for one more haul, and the wind took our gas while the nets were out. They're full, so somebody ought to eat.",
	},
	{
		"name": "The Tin Canary", "at": Vector2(1355.0, 40.0), "kind": WRECK, "after": 3,
		"salvage": [["junk", -150.0], ["finds", -72.0], ["junk", 14.0], ["junk", 96.0]], "key": 1, "gives": "finds",
		"finds": {"sample": 1, "drawing": 1},
		"found": "She's a little air-tester painted yellow, hanging just over the weather.",
		"log": "Air tester Tin Canary. Our job is to go ahead and breathe the air first so the others know what they're flying into. Today it was sweet and then it wasn't, and I've marked the height on the jar. Please don't come this low without a helmet.",
	},
	{
		"name": "The Ember Wake", "at": Vector2(1900.0, 12.0), "kind": WRECK, "after": 5,
		"salvage": [["junk", -150.0], ["finds", -72.0], ["junk", 14.0], ["junk", 60.0], ["junk", 104.0]], "key": 1, "gives": "finds",
		"finds": {"drawing": 2, "sample": 2, "instrument": 1},
		"found": "She's the flagship's own pinnace, down in the weather with her lockers shut tight.",
		"log": "Pinnace Ember Wake, from the Ardent Lamp. I was sent up to fetch the stragglers and none of them would come. I've got the flagship's drawings aboard and no way back down to her. If you're reading this, she's still waiting for you.",
	},
	# Rafts: families of the convoy who stayed up here, moored together. Nothing to salvage. They have jobs.
	{
		"name": "the Holloway raft", "at": Vector2(1115.0, 84.0), "kind": WRECK, "after": 2, "station": true,
		"salvage": [], "key": -1, "gives": "", "finds": {},
		"found": "Three small ships are lashed together here with washing strung between them, and somebody is waving.",
		"log": "",
	},
	{
		"name": "the Long Table", "at": Vector2(1595.0, 60.0), "kind": WRECK, "after": 4, "station": true,
		"salvage": [], "key": -1, "gives": "", "finds": {},
		"found": "A raft of old barges is moored low here, with one long table set out on the biggest deck.",
		"log": "",
	},
]
## How close across you must stop to a side wreck for it to become the one you're at.
const SIDE_NEAR := 40.0

## The things wrecks give you that make the ship better: what they're called, what fitting one says, and how heavy
## it is in the stores (on the same scale as the cargo).
const UPGRADES: Dictionary[String, Dictionary] = {
	"tank": {"name": "Bigger tank", "weight": 9.0,
		"fitted": "The bigger tank's in, and it holds more than twice the heat."},
	"propeller": {"name": "Brass propeller", "weight": 5.0,
		"fitted": "The brass propeller's on, so the ship is faster and uses less heat to get there."},
	"helmet": {"name": "Diving helmet", "weight": 1.0,
		"fitted": "The diving helmet's yours now. It goes on whenever you step outside, and it holds air for more than twice as long as the mask."},
	"signal": {"name": "Signal lamp", "weight": 1.0,
		"fitted": "The signal lamp's standing at the bridge window. Stop beside a raft when you've news for them, and it'll carry it across."},
	"scoop": {"name": "Wide-mouth scoop", "weight": 2.0,
		"fitted": "The wide-mouth scoop's on. Every pass through a current or a pocket of air brings in half as much again."},
	"rod": {"name": "Lightning rod", "weight": 1.0,
		"fitted": "The lightning rod's up. Lightning will still find you near a rough patch, but it runs down the rod and does no harm."},
	"battery": {"name": "Storm battery", "weight": 4.0,
		"fitted": "The storm battery's wired to the rod, so every strike she takes now goes into the tank as heat. Rough patches are worth skirting."},
	"plates": {"name": "Hull plates", "weight": 8.0,
		"fitted": "The iron plates are on, and rough weather will have a much harder time breaking things."},
}

## Where the city is in the open sky, and what the beacon says when it's pointing you home. It matches city.gd.
const HOME: Dictionary = {"name": "Ember Reach", "at": Vector2(62.0, 52.0), "kind": "home", "salvage": [], "key": -1,
	"gives": "", "finds": {}, "found": "", "log": ""}

## A voyage in the open sky (see the top of this file).
static var open: bool = false
## The places in the open sky now: rows like PLACES', with "id", "job" (the job that put it there) and "left" (which
## of its crates are still aboard her).
static var live: Array[Dictionary] = []
## The id of the live place the beacon's on, or 0 for the city.
static var target: int = 0
static var next_id: int = 1
## The jobs on the city's board now, by key, and every job made up so far, so a taken one can be looked up again.
static var board: Array[String] = []
static var made: Dictionary = {}
static var made_count: int = 0
## The logbook pages of places that have gone from the sky, by page number, so the logbook can still show them.
static var gone: Dictionary = {}
## The cities you've heard of or seen, by key (cities.gd), besides Ember Reach.
static var heard: Array[String] = []
## Where Elsewhere is now, everywhere it's been, what it's trading, and where you last heard it was ("known"). Empty until you hear of it.
static var wander: Dictionary = {}

## Which place you're heading for now. The save file keeps it.
static var index: int = 0
## The voyage is over: you've reached the last place.
static var ended: bool = false
## Which places' pages are in the logbook.
static var pages: Array[int] = []
## The side wreck you've turned aside to (its place in SIDES), or -1. While it's set, it is the place you're at.
static var detour: int = -1
## The side wrecks whose strongboxes you've opened.
static var sides_done: Array[int] = []
## The rafts you've signalled that it's safe to come down (their places in SIDES).
static var told: Array[int] = []
## The rafts have followed you down to the Deep Light, and you've met them there.
static var home: bool = false
## Which ship you fly: 1 the First Gasp, 2 the Second Wind, 3 the Pneuma Horizon.
static var mark: int = 3
## The wrecks whose hulls you've built a bigger ship round (their places in PLACES). They're gone from the sky.
static var consumed: Array[int] = []


static func reset() -> void:
	index = 0
	ended = false
	pages = []
	detour = -1
	sides_done = []
	told = []
	home = false
	mark = 3
	consumed = []
	open = false
	live = []
	target = 0
	next_id = 1
	board = []
	made = {}
	made_count = 0
	gone = {}
	heard = []
	wander = {}


## A place's name as it reads in the middle of a sentence: "The Marrow" becomes "the Marrow".
static func said(name: String) -> String:
	return "the " + name.substr(4) if name.begins_with("The ") else name


## The beacon's number for the kite from Elsewhere while it's loose, and where that is (chase.gd).
const KITE := -50
## And for where the storm opens, on the night (night.gd).
const NIGHT := -51
static var kite_at: Vector2 = Vector2.ZERO


static func place() -> Dictionary:
	if open and target <= -100:
		return city_place(Cities.by_target(target))
	if open and target == KITE:
		return {"name": "the kite", "at": kite_at, "kind": "kite", "job": "", "salvage": [], "key": -1, "gives": "", "finds": {}, "found": "", "log": ""}
	if open and target == NIGHT:
		return {"name": "the place on Josie's chart", "at": Vector2(Night.AT_X, Night.WAIT_HIGH), "kind": "night", "job": "", "salvage": [], "key": -1, "gives": "", "finds": {}, "found": "", "log": ""}
	if open and target < 0:
		return _raft_place(-1 - target)
	if open:
		var p: Dictionary = live_place(target)
		return p if not p.is_empty() else HOME
	return SIDES[detour] if detour >= 0 else PLACES[index]


# --- The open sky ---

## The beacon can be put on a raft, too. Those aren't in "live", as there's nothing to tie up to: "target" is -1 for the
## first in open_sky.gd's RAFTS, -2 for the second, and so on.
static func raft_target(key: String) -> int:
	for i: int in OpenSky.RAFTS.size():
		if OpenSky.RAFTS[i]["key"] == key:
			return -1 - i
	return 0


static func raft_name(key: String) -> String:
	return String(_raft_place(-1 - raft_target(key))["name"])


## A city as a place for the beacon: its lowest pier, or where Elsewhere was last seen.
static func city_place(c: Dictionary) -> Dictionary:
	if c.is_empty():
		return HOME
	var at: Vector2 = pier_at(c["piers"][0]["key"])
	if c.get("wanders", false):
		at = Vector2(float(wander["known"][0]), float(wander["known"][1])) if wander.has("known") else HOME["at"]
	return {"name": c["name"], "at": at, "kind": "city", "job": "", "salvage": [], "key": -1, "gives": "", "finds": {},
		"found": c["found"], "log": ""}


## Where a pier is now. Elsewhere's is INF until it's somewhere.
static func pier_at(key: String) -> Vector2:
	if Cities.city_of(key).get("wanders", false):
		return Vector2(float(wander["at"][0]), float(wander["at"][1])) if wander.has("at") else Vector2.INF
	var p: Dictionary = Cities.pier(key)
	return Vector2(float(p["at"][0]), float(p["at"][1]))


## The cities that go on the chart: the ones you've heard of, and Elsewhere only while there's word of where it is.
static func known_cities() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in heard:
		var c: Dictionary = Cities.city(key)
		if not c.is_empty() and (not c.get("wanders", false) or wander.has("known")):
			out.append(c)
	return out


static var _raft_places: Dictionary[int, Dictionary] = {}


static func _raft_place(i: int) -> Dictionary:
	if not _raft_places.has(i):
		var r: Dictionary = OpenSky.RAFTS[clampi(i, 0, OpenSky.RAFTS.size() - 1)]
		_raft_places[i] = {"name": r["name"], "at": Vector2(r["at"][0], r["at"][1]), "kind": "raft", "job": "", "salvage": [],
			"key": -1, "gives": "", "finds": {}, "found": r["found"], "log": ""}
	return _raft_places[i]


static func live_place(id: int) -> Dictionary:
	for p: Dictionary in live:
		if int(p["id"]) == id:
			return p
	return {}


## The live place a job put in the sky, or {}.
static func place_for_job(key: String) -> Dictionary:
	for p: Dictionary in live:
		if String(p["job"]) == key:
			return p
	return {}


## Puts a job's wreck in the sky, and points the beacon at it. Returns its id.
static func add_job_place(job: Dictionary) -> int:
	var had: Dictionary = place_for_job(String(job["key"]))
	if not had.is_empty():
		target = int(had["id"])
		return target
	var w: Dictionary = job["wreck"]
	var salvage: Array = job["salvage"].duplicate(true)
	var key: int = -1
	var gives: String = ""
	for i: int in salvage.size():
		if String(salvage[i][0]) in ["parcel", "ship_plans"]:
			key = i
			gives = String(salvage[i][0])
	var p: Dictionary = {"id": next_id, "job": String(job["key"]), "name": String(w["name"]),
		"at": Cities.clear_of(Vector2(float(w["at"][0]), float(w["at"][1]))), "kind": WRECK, "salvage": salvage, "key": key, "gives": gives,
		"finds": {}, "found": String(w["found"]), "log": String(w["log"]), "plans": int(job.get("plans", 0)),
		"left": range(salvage.size()), "deep": bool(w.get("deep", false)), "forced": []}
	next_id += 1
	live.append(p)
	target = int(p["id"])
	return target


## A wreck with no job turns up in the sky (open_sky.gd's make_random). It doesn't change where the beacon points.
static func add_random_place(w: Dictionary) -> int:
	var p: Dictionary = {"id": next_id, "job": "", "name": String(w["name"]), "at": Cities.clear_of(w["at"]), "kind": WRECK,
		"salvage": w["salvage"], "key": -1, "gives": "", "finds": {}, "found": String(w["found"]), "log": String(w["log"]),
		"plans": 0, "left": range(w["salvage"].size()), "random": true, "life": float(w["life"])}
	next_id += 1
	live.append(p)
	return int(p["id"])


## A floating island (open_sky.gd's ISLANDS): always in the sky, never sinking, and never anybody's job.
static func add_island(w: Dictionary) -> int:
	var salvage: Array = w["salvage"].duplicate(true)
	var p: Dictionary = {"id": next_id, "job": "", "name": String(w["name"]), "at": Vector2(float(w["at"][0]), float(w["at"][1])),
		"kind": WRECK, "salvage": salvage, "key": -1, "gives": "", "finds": {}, "found": String(w["found"]), "log": "",
		"plans": 0, "left": range(salvage.size()), "island": true, "regrow": 0.0, "cache": (w.get("cache", {}) as Dictionary).duplicate(true)}
	next_id += 1
	live.append(p)
	return int(p["id"])


## The Pneuma Horizon, at the core (horizon.gd). She's there from when the race is won, and the beacon stays off her: you look for her lamp.
static func add_horizon() -> int:
	const Horizon := preload("res://horizon.gd")
	for p: Dictionary in live:
		if Horizon.here(p):
			return int(p["id"])
	var salvage: Array = Horizon.salvage()
	var p: Dictionary = {"id": next_id, "job": "", "name": Horizon.NAME, "at": Vector2(Night.AT_X + Horizon.ALONG, Horizon.HEIGHT), "kind": WRECK,
		"salvage": salvage, "key": -1, "gives": "", "finds": {}, "found": "", "log": "", "plans": 0, "left": range(salvage.size()), "horizon": true}
	next_id += 1
	live.append(p)
	return int(p["id"])


## A place leaves the sky: its job's done. Its logbook page is kept.
static func remove_place(id: int) -> void:
	var p: Dictionary = live_place(id)
	if p.is_empty():
		return
	gone[1000 + id] = {"name": p["name"], "log": p["log"], "finds": {}}
	live.erase(p)
	if target == id:
		target = 0


## The side wreck on this leg of the voyage that you haven't been to, or -1.
static func side_here() -> int:
	if detour >= 0 or open:
		return -1
	for i: int in SIDES.size():
		if int(SIDES[i]["after"]) == index and not sides_done.has(i):
			return i
	return -1


## The number a place's logbook page goes by. Side wrecks count from 100.
static func page_id() -> int:
	if open:
		return 1000 + target
	return 100 + detour if detour >= 0 else index


## Side wrecks' pages count from 100, and the open sky's from 1000.
static func page_place(id: int) -> Dictionary:
	if id >= 1000:
		var p: Dictionary = live_place(id - 1000)
		return p if not p.is_empty() else gone.get(id, {"name": "", "log": "", "finds": {}})
	return SIDES[id - 100] if id >= 100 else PLACES[id]


static func has_next() -> bool:
	return not open and index + 1 < PLACES.size()


static func next_place() -> Dictionary:
	if open:
		return place()
	return PLACES[mini(index + 1, PLACES.size() - 1)]


## Where the place you're heading for is.
static func at() -> Vector2:
	return place()["at"]


static func next_at() -> Vector2:
	return next_place()["at"]


## The rafts, by their places in SIDES.
static func stations() -> Array[int]:
	var out: Array[int] = []
	if open:
		return out
	for i: int in SIDES.size():
		if SIDES[i].get("station", false):
			out.append(i)
	return out


## The rafts that haven't been told yet that it's safe to come down.
static func untold() -> Array[int]:
	var out: Array[int] = []
	for i: int in stations():
		if not told.has(i):
			out.append(i)
	return out


## You're beside one of the rafts.
static func at_station() -> bool:
	return detour >= 0 and SIDES[detour].get("station", false)


static func is_wreck() -> bool:
	return place()["kind"] == WRECK


static func salvage() -> Array:
	return place()["salvage"]


static func key_crate() -> int:
	return place()["key"]


## Moves on to the next place. It's now the one the beacon points to and the winch can reach.
static func advance() -> void:
	if open:
		return
	detour = -1
	if has_next():
		index += 1


static func add_page(i: int) -> bool:
	if pages.has(i):
		return false
	pages.append(i)
	return true


static func to_save() -> Dictionary:
	return {"index": index, "ended": ended, "pages": pages.duplicate(), "detour": detour, "sides_done": sides_done.duplicate(),
		"told": told.duplicate(), "home": home, "mark": mark, "consumed": consumed.duplicate(), "open": open,
		"live": _live_to_save(), "target": target, "next_id": next_id, "board": board.duplicate(), "made": made.duplicate(true),
		"made_count": made_count, "gone": gone.duplicate(true),
		"heard": heard.duplicate(), "wander": wander.duplicate(true)}


static func _live_to_save() -> Array:
	var out: Array = []
	for p: Dictionary in live:
		var row: Dictionary = p.duplicate(true)
		row["at"] = [p["at"].x, p["at"].y]
		out.append(row)
	return out


static func from_save(d: Dictionary) -> void:
	index = clampi(int(d.get("index", 0)), 0, PLACES.size() - 1)
	ended = bool(d.get("ended", false))
	home = bool(d.get("home", false))
	mark = int(d.get("mark", 3))
	consumed = []
	for c: Variant in d.get("consumed", []):
		consumed.append(int(c))
	told = []
	for t: Variant in d.get("told", []):
		told.append(int(t))
	pages = []
	for p: Variant in d.get("pages", []):
		pages.append(int(p))
	detour = clampi(int(d.get("detour", -1)), -1, SIDES.size() - 1)
	sides_done = []
	for p: Variant in d.get("sides_done", []):
		sides_done.append(int(p))
	# Saves from before the open sky are on the fixed route.
	open = bool(d.get("open", false))
	live = []
	for row: Variant in d.get("live", []):
		var p: Dictionary = (row as Dictionary).duplicate(true)
		p["at"] = Vector2(float(row["at"][0]), float(row["at"][1]))
		p["id"] = int(p["id"])
		p["key"] = int(p["key"])
		p["plans"] = int(p.get("plans", 0))
		var left: Array = []
		for i: Variant in p.get("left", []):
			left.append(int(i))
		p["left"] = left
		live.append(p)
	target = int(d.get("target", 0))
	heard = []
	for k: Variant in d.get("heard", []):
		heard.append(String(k))
	wander = (d.get("wander", {}) as Dictionary).duplicate(true)
	# It used to drift higher than this, where the fast winds are now.
	for k: String in ["at", "known"]:
		if wander.has(k):
			wander[k][1] = minf(float(wander[k][1]), Cities.WANDER_Y[1])
	next_id = int(d.get("next_id", 1))
	board = []
	for k: Variant in d.get("board", []):
		board.append(String(k))
	made = (d.get("made", {}) as Dictionary).duplicate(true)
	made_count = int(d.get("made_count", 0))
	gone = {}
	var g: Dictionary = d.get("gone", {})
	for k: Variant in g:
		gone[int(k)] = g[k]
