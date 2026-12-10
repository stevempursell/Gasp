extends RefCounted
## The voyage: the places you fly to, one after another, and what each one gives you.
##
## Everything about a place lives in PLACES, so adding one means adding a row here. The game only ever deals with
## two of them at a time: the place you're heading for now (its beacon points there, and you can winch from it),
## and the next one, which shows far away once you've earned it.

## What kind of place it is. You winch salvage from a wreck. You only have to reach a light.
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


static func place() -> Dictionary:
	return SIDES[detour] if detour >= 0 else PLACES[index]


## The side wreck on this leg of the voyage that you haven't been to, or -1.
static func side_here() -> int:
	if detour >= 0:
		return -1
	for i: int in SIDES.size():
		if int(SIDES[i]["after"]) == index and not sides_done.has(i):
			return i
	return -1


## The number a place's logbook page goes by. Side wrecks count from 100.
static func page_id() -> int:
	return 100 + detour if detour >= 0 else index


static func page_place(id: int) -> Dictionary:
	return SIDES[id - 100] if id >= 100 else PLACES[id]


static func has_next() -> bool:
	return index + 1 < PLACES.size()


static func next_place() -> Dictionary:
	return PLACES[mini(index + 1, PLACES.size() - 1)]


## Where the place you're heading for is.
static func at() -> Vector2:
	return place()["at"]


static func next_at() -> Vector2:
	return next_place()["at"]


## The rafts, by their places in SIDES.
static func stations() -> Array[int]:
	var out: Array[int] = []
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
		"told": told.duplicate(), "home": home, "mark": mark, "consumed": consumed.duplicate()}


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
