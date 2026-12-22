extends RefCounted
## The ships you can fly, smallest first. Each one's shape is in its own file under marks/.
## fit() makes the whole game use that ship: her decks, ladders, pipes, and where everything stands.

const Ship := preload("res://ship.gd")
const Flight := preload("res://flight.gd")

const SHIPS: Dictionary[int, GDScript] = {
	1: preload("res://marks/first_gasp.gd"),
	2: preload("res://marks/second_wind.gd"),
	3: preload("res://marks/pneuma_horizon.gd"),
	4: preload("res://marks/built.gd"),
}
## The ship you build yourself, room by room (marks/built.gd and design.gd). A new voyage starts in one. The first three
## have fixed shapes; older saves are still flown in them.
const BUILT := 4
## The ship the robot's checks were written in, and the one a missing mark falls back to.
const FIRST := 3
## The ship a player's new voyage starts in.
const NEW_VOYAGE := BUILT
## What it takes to grow into each ship. You build her round a wreck's hull, so you must be alongside one of the
## voyage's wrecks, no earlier than the one numbered "from". What she "needs" comes out of the stores ("heat" would
## come out of the tank). The second asks only for scrap, because the little First Gasp spends her whole tank
## climbing to the Marrow. The third asks for ship drawings too, which the Blueprints at the forge also want.
## In the open sky she's built from plans on the city's slip, and "sky_needs" is what the shipwright asks for there.
const GROW: Dictionary[int, Dictionary] = {
	2: {"needs": {"scrap": 10}, "from": 0},
	3: {"needs": {"scrap": 20, "drawing": 3}, "sky_needs": {"scrap": 36}, "from": 2},
}
## How each ship compares, in words, for the shipyard's build menu, with her picture and the scrap she gives back
## when she's broken up for a bigger one. Slots and class are the rooms below deck (docs/progression-proposal.md).
const ABOUT: Dictionary[int, Dictionary] = {
	1: {"picture": "res://pictures/first_gasp.png", "lift": "Light, with room on deck for a few crates",
		"speed": "Quick", "tough": "Thin planking", "rooms": "None", "class": "None", "scrap_back": 4},
	2: {"picture": "res://pictures/second_wind.png", "lift": "Carries a good deal more, with a crane at the bow",
		"speed": "A little slower to start", "tough": "Sturdier", "rooms": "A boiler room and two empty slots below deck",
		"class": "Up to class B", "scrap_back": 8},
	3: {"picture": "res://pictures/ship.png", "lift": "Carries a whole hold", "speed": "Steady",
		"tough": "Iron-plated", "rooms": "A boiler room and three empty bays below deck", "class": "Up to class A", "scrap_back": 14},
}
## What each of those is called on screen.
const NEED_WORDS: Dictionary[String, String] = {"scrap": "scrap", "heat": "heat", "drawing": "ship drawings"}
static var fitted: int = 0
## Whether she was fitted for the open sky, where some ships have bays below deck they don't have on the old route.
static var fitted_open: bool = false


static func has(mark: int) -> bool:
	return SHIPS.has(mark)


static func name_of(mark: int) -> String:
	return str(SHIPS[mark].NAME) if SHIPS.has(mark) else ""


## What it takes to build her, on the route or in the open sky.
static func needs(mark: int) -> Dictionary:
	if not GROW.has(mark):
		return {}
	var g: Dictionary = GROW[mark]
	return g.get("sky_needs", g["needs"]) if preload("res://world.gd").open else g["needs"]


## The ship after this one, or 0 if she's as big as they come.
static func next(mark: int) -> int:
	return mark + 1 if GROW.has(mark + 1) and SHIPS.has(mark + 1) else 0


static func fit(mark: int) -> void:
	var which: int = mark if SHIPS.has(mark) else FIRST
	# Only a ship that has room slots sets them.
	Ship.BUILT = null
	Ship.ROOM_SLOTS = []
	Ship.ROOM_START = []
	Ship.BEST_CLASS = ""
	Ship.HOLD_SPACE = 4.0
	Ship.FITTINGS = []
	Ship.GATE_LEN = 80.0
	Flight.EMBER_HOLDS = 0.0
	Flight.FOUL_HOLDS = 0.0
	Flight.STATS = {}
	Flight.BUILT_WEIGHT = 0.0
	Flight.BUILT_LIFT = 0.0
	Flight.HAS_SINKER = false
	SHIPS[which].fit()
	fitted_open = preload("res://world.gd").open
	# She's built to fly with the rooms she comes with. Heavier ones put in later weigh her down.
	Flight.ROOMS_BASE = preload("res://modules.gd").weight_all(Ship.ROOM_START)
	if which == BUILT:
		Flight.ROOMS_BASE = SHIPS[BUILT].easy_weight()
	fitted = which
