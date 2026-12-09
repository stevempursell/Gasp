extends RefCounted
## The ships you can fly, smallest first. Each one's shape is in its own file under marks/.
## fit() makes the whole game use that ship: her decks, ladders, pipes, and where everything stands.

const SHIPS: Dictionary[int, GDScript] = {
	1: preload("res://marks/first_gasp.gd"),
	2: preload("res://marks/second_wind.gd"),
	3: preload("res://marks/pneuma_horizon.gd"),
}
## The ship the robot's checks were written in, and the one a missing mark falls back to.
const FIRST := 3
## The ship a player's new voyage starts in.
const NEW_VOYAGE := 1
## What it takes to grow into each ship. You build her round a wreck's hull, so you must be alongside one of the
## voyage's wrecks, no earlier than the one numbered "from". What she "needs" comes out of the stores ("heat" would
## come out of the tank). The second asks only for scrap, because the little First Gasp spends her whole tank
## climbing to the Marrow. The third asks for ship drawings too, which the Blueprints at the forge also want.
const GROW: Dictionary[int, Dictionary] = {
	2: {"needs": {"scrap": 10}, "from": 0},
	3: {"needs": {"scrap": 20, "drawing": 3}, "from": 2},
}
## What each of those is called on screen.
const NEED_WORDS: Dictionary[String, String] = {"scrap": "scrap", "heat": "heat", "drawing": "ship drawings"}
static var fitted: int = 0


static func has(mark: int) -> bool:
	return SHIPS.has(mark)


static func name_of(mark: int) -> String:
	return str(SHIPS[mark].NAME) if SHIPS.has(mark) else ""


## The ship after this one, or 0 if she's as big as they come.
static func next(mark: int) -> int:
	return mark + 1 if GROW.has(mark + 1) and SHIPS.has(mark + 1) else 0


static func fit(mark: int) -> void:
	var which: int = mark if SHIPS.has(mark) else FIRST
	SHIPS[which].fit()
	fitted = which
