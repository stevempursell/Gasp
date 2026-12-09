extends RefCounted
## The ships you can fly, smallest first. Each one's shape is in its own file under marks/.
## fit() makes the whole game use that ship: her decks, ladders, pipes, and where everything stands.

const SHIPS: Dictionary[int, GDScript] = {
	1: preload("res://marks/first_gasp.gd"),
	3: preload("res://marks/pneuma_horizon.gd"),
}
## The ship a voyage starts in until the smaller marks are built.
const FIRST := 3
static var fitted: int = 0


static func has(mark: int) -> bool:
	return SHIPS.has(mark)


static func name_of(mark: int) -> String:
	return str(SHIPS[mark].NAME) if SHIPS.has(mark) else ""


static func fit(mark: int) -> void:
	var which: int = mark if SHIPS.has(mark) else FIRST
	SHIPS[which].fit()
	fitted = which
