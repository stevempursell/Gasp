extends RefCounted
## The ship you build yourself. She has no fixed shape: everything here is worked out from her layout (design.gd), so
## a room put anywhere becomes floor to walk on, a ladder to climb, weight to lift and air to breathe.
##
## Her painted pieces are drawn at half size, so a room is 110 x 100 in the game, the same as the Second Wind's bays.

const Ship := preload("res://ship.gd")
const Flight := preload("res://flight.gd")
const Pipes := preload("res://pipes.gd")
const Place := preload("res://place.gd")
const Crate := preload("res://crate.gd")
const Design := preload("res://design.gd")
const View := preload("res://ship_view.gd")
const Stats := preload("res://stats.gd")

const NAME := "ship"
const NOWHERE := 90000.0
const ROOM := Vector2(110, 100)
const SCALE := 0.5
## How much of what her balloons lift she can weigh before it starts to hold her down. Over that, up to all of it,
## she flies lower and lower.
const EASY := 0.8
## How much flying with hardly any load helps her. It wears off bit by bit as she's loaded up to EASY, so every room
## costs a little heat to lift.
const LIGHT := 6.0
const EMPTY := 0.3

## Her layout. It belongs to the voyage, so it's saved with it.
static var design: Design = null


## Her layout as a new voyage starts, or one of the bigger ones for a check.
static func begin(which: int = 0) -> void:
	design = Design.new()
	design.begin(which)


## Where her first column's left edge is, so that she sits with her middle at 0.
static func shift() -> float:
	return -(design.first() + design.last() + 1) * 0.5 * ROOM.x


static func middle(col: int) -> float:
	return (col + 0.5) * ROOM.x + shift()


static func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c) * ROOM + Vector2(shift(), 0), ROOM)


static func fit() -> void:
	if design == null:
		begin()
	var view := View.new()
	view.ship = design
	view.measure()
	var left: float = design.first() * ROOM.x + shift()
	var right: float = (design.last() + 1) * ROOM.x + shift()
	Ship.BUILT = design
	Ship.DECK_LEFT = left - 59.0
	Ship.DECK_RIGHT = right + 64.0
	Ship.DECK_THICK = 12.0
	Ship.UPPER_Y = -9000.0
	Ship.UPPER_LEFT = -NOWHERE
	Ship.UPPER_RIGHT = -NOWHERE
	Ship.UPPER_THICK = 14.0
	Ship.HATCH_LEFT = -NOWHERE
	Ship.HATCH_RIGHT = -NOWHERE
	Ship.LADDER_X = -NOWHERE
	_rooms()
	Ship.RAIL_H = 34.0
	Ship.DECK_AREA = Rect2(Ship.DECK_LEFT - 18.0, -1400, Ship.DECK_RIGHT - Ship.DECK_LEFT + 36.0, 1430)
	Ship.LAMPS = []
	# What stands on deck, or on a roof.
	var helm: Vector2 = _stand("wheelhouse", Vector2(left - 25.0, 0))
	var tank: Vector2 = _stand("tank", Vector2(right + 10.0, 0))
	var bench: Vector2 = _stand("bench", Vector2(NOWHERE, 0))
	var reel: Vector2 = _stand("winch", Vector2(NOWHERE, 0))
	Ship.HELM = helm + Vector2(6.5, 0)
	Ship.HELM_RISE = 73.0
	Ship.HELM_R = 20.0
	Ship.HELM_PAINTED = true
	Ship.HELM_SQUASH = 1.0
	Ship.HELM_POST = false
	Ship.SONAR = helm + Vector2(-38, 0)
	Ship.SIGNAL = helm + Vector2(44, 0)
	Ship.TANK_AT = tank + Vector2(0, -13)
	Ship.TANK_GLASS = Rect2(tank.x - 25.5, tank.y - 134.0, 51, 107)
	Ship.TANK_PICTURE = ""
	Ship.TANK_FRONT = "res://pictures/parts/tank_front.png"
	Ship.TANK_PICTURE_AT = Rect2(tank.x - 27.75, tank.y - 144.0, 55.5, 131)
	Ship.TANK_ROUND = true
	Ship.CRANK_LEFT = tank + Vector2(46, 0)
	Ship.CRANK_RIGHT = Vector2(NOWHERE, 0)
	Ship.SCOOP_VALVE = tank + Vector2(-46, 0)
	Ship.HAS_BENCH = bench.x < NOWHERE
	Ship.BENCH_PAINTED = true
	Ship.BENCH = Rect2(bench.x - 34.0, bench.y - 50.0, 68, 50)
	Ship.WORKBENCH = bench
	Ship.ANVIL_AT = bench + Vector2(5, -61)
	Ship.VALVE_WORKSHOP = bench + Vector2(-48, 0)
	Ship.HAS_REEL = reel.x < NOWHERE
	Ship.SCOOP_HANDLE = reel + Vector2(38, 0)
	Ship.LINE_AT = Vector2(right + 34.0, 0)
	Ship.BUBBLE_MACHINE = Vector2(left - 34.0, 0)
	Ship.WINCH = Vector2(NOWHERE, 0)
	Ship.ENGINE = Vector2(NOWHERE, 0)
	Ship.ROD_AT = Vector2(Ship.DECK_LEFT + 10.0, 0)
	Ship.BATTERY_AT = Vector2(Ship.DECK_LEFT + 22.0, 0)
	Ship.PROP_SCALE = 0.78
	Crate.SCALE = 0.82
	# Her balloons all fill together, from one burner crank. The first one's burner is the one that's lit and broken.
	var bag: Rect2 = Rect2(0, -300, 200, 100)
	if not design.balloons.is_empty():
		bag = view.balloon_rect(design.balloons[0]["size"], design.balloons[0]["at"])
		bag = Rect2(bag.position * SCALE + Vector2(shift(), 0), bag.size * SCALE)
		Ship.PAINTED_FILE = "res://pictures/parts/balloon_%s.png" % design.balloons[0]["size"]
	Ship.PAINTED_AT = bag
	Ship.BAGS = [bag.position + bag.size * Vector2(0.55, 0.46)]
	Ship.BAG_SIZE = [bag.size * Vector2(0.43, 0.42)]
	Ship.BAG_BURNER = [bag.size.x * 0.0185]
	Ship.BURNER_LIFT = -bag.size.y * 0.15
	Ship.BAG_COUNT = 1
	Ship.BALLOON_Y = Ship.BAGS[0].y
	var burner := Vector2(bag.position.x + bag.size.x * 0.5685, bag.end.y)
	var bow: float = right + view.bow_length() * SCALE
	var deep: float = view.deep * SCALE
	Ship.BEAM_Y = -52.0
	Ship.BEAM_LEFT = NOWHERE
	Ship.BEAM_END = NOWHERE + 400.0
	Ship.HANG_Y = -120.0
	Ship.KEEL = Rect2(left - 40.0, deep + 10.0, 10, 10)
	Ship.PROPELLER_AT = Vector2(left - 80.0, clampf(deep * 0.42, 35.0, 95.0))
	Ship.PART_POINT = {
		Flight.Part.PIPE_LEFT: Vector2(tank.x, tank.y - 150.0), Flight.Part.PIPE_RIGHT: Vector2(tank.x, tank.y - 150.0),
		Flight.Part.PIPE_SCOOP: Vector2(right + 50.0, -30), Flight.Part.PIPE_WORKSHOP: Ship.VALVE_WORKSHOP + Vector2(0, -14),
		Flight.Part.BURNER_LEFT: burner, Flight.Part.BURNER_RIGHT: burner,
		Flight.Part.PROPELLER: Ship.PROPELLER_AT + Vector2(12, -10), Flight.Part.SCOOP: Vector2(bow - 14.0, -20),
	}
	# Without a forge, the forge's pipe is never asked for; it's mended from the tank.
	Ship.PART_STAND = {
		Flight.Part.PIPE_LEFT: Ship.CRANK_LEFT, Flight.Part.PIPE_RIGHT: Ship.CRANK_LEFT,
		Flight.Part.PIPE_SCOOP: Vector2(right + 20.0, 0), Flight.Part.PIPE_WORKSHOP: Ship.VALVE_WORKSHOP if Ship.HAS_BENCH else Ship.CRANK_LEFT,
		Flight.Part.BURNER_LEFT: Ship.CRANK_LEFT, Flight.Part.BURNER_RIGHT: Ship.CRANK_LEFT,
		Flight.Part.PROPELLER: Vector2(Ship.DECK_LEFT + 22.0, 0), Flight.Part.SCOOP: Vector2(right + 50.0, 0),
	}
	if not Ship.HAS_BENCH:
		Ship.PART_POINT[Flight.Part.PIPE_WORKSHOP] = Ship.PART_POINT[Flight.Part.PIPE_LEFT]
	Ship.NAME_PLATE = Rect2()
	# Until she has a forge she carries repair parts, and scrap goes to the yard.
	Ship.START_STORES = {"part": 2}
	Ship.BOILER_BERTHS = []
	Ship.WHEEL_WHERE = "in the wheelhouse"
	Ship.WHEEL_GO = "Go to the wheel in the wheelhouse"
	Ship.NAME = "Your ship"
	Ship.HOSES = 1
	Ship.DAVITS = []
	Ship.FRONT_FILE = ""
	Ship.FRONT_OPEN = true
	Ship.CARGO_START = [[Crate.Kind.APPLES, Vector2(left - 20.0, 0)]]
	Ship.DOCK = Vector2(Ship.DECK_RIGHT + 562.0, 14)
	Ship.AIR_NAME = "Oxygen tank"
	Ship.WAKE_AT = helm
	Ship.PLAYER_START = helm + Vector2(30, 0)
	Ship.LINE_ANCHORS = [Vector2(Ship.DECK_RIGHT, -18), Vector2(Ship.DECK_LEFT, -50)]
	Ship.WINCH_START_X = NOWHERE + 200.0
	Ship.VIEW_REST = Vector2(10, -120)
	Ship.HAS_UPPER = false
	Ship.HAS_HOLD = true
	Ship.HAS_CRANE = false
	Ship.HAS_ENGINE = false
	var none: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	Ship.PIPE_ROUTES = none
	var hose: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in view.hose_curve():
		hose.append(p * SCALE + Vector2(shift(), 0))
	Ship.TRACE_ROUTES = [hose, hose, PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	if design.column_of("sinker") != Design.NOWHERE.x:
		# Its chain comes off the drum, down outside her hull and under her keel.
		var drum: Vector2 = _stand("sinker", Vector2.ZERO)
		Ship.SINKER = Vector3(drum.x, drum.y - 32.0, view.keel_y((drum.x - shift()) / SCALE) * SCALE)
	if design.column_of("sail") != Design.NOWHERE.x:
		Ship.SAIL = _stand("sail", Vector2.ZERO)
	view.free()
	# Where pipe can run.
	Pipes.LEFT = floori(Ship.DECK_LEFT / 20.0)
	Pipes.RIGHT = ceili(Ship.DECK_RIGHT / 20.0)
	Pipes.TOP = -8
	Pipes.BOTTOM = 3
	Pipes.CABIN_RIGHT = -NOWHERE
	Pipes.CABIN_CEILING = -9000.0
	Pipes.TANK = Rect2(tank.x - 30.0, tank.y - 149.0, 60, 149)
	Pipes.SOLID = []
	Pipes.HULL = [Vector2(left - 70.0, 22), Vector2(right + 70.0, 22), Vector2(right, deep), Vector2(left, deep)]
	# Where the weather hits her: it's a bigger target the more there is of her.
	Flight.ZONES = [
		[Ship.BAGS[0], [Flight.Part.BURNER_LEFT, Flight.Part.PIPE_LEFT]],
		[Vector2(tank.x, tank.y - 160.0), [Flight.Part.PIPE_LEFT, Flight.Part.BURNER_LEFT]],
		[Ship.PROPELLER_AT, [Flight.Part.PROPELLER]],
		[Vector2(0, 50), [Flight.Part.PIPE_WORKSHOP, Flight.Part.PIPE_SCOOP] if Ship.HAS_BENCH else [Flight.Part.PIPE_SCOOP]],
		[Vector2(bow, -40), [Flight.Part.PIPE_SCOOP, Flight.Part.SCOOP]],
		[Vector2.ZERO, [Flight.Part.SCOOP, Flight.Part.PIPE_SCOOP]],   # The scoop itself.
	]
	# The boom's post stands inside her stem, and its arm reaches out past it to hang the scoop clear of her.
	Ship.BOOM = Rect2(bow - 52.0, -72.0, 78.0, 75.0)
	Flight.SCOOP_ANCHOR = Ship.BOOM.position + Ship.BOOM.size * Ship.BOOM_PULLEY + Vector2(0, 16)
	Flight.WINCH_REACH = Rect2(Ship.DECK_RIGHT + 70.0, -480, 780, 720)
	Flight.ONE_BAG = true
	Flight.STATS = Stats.adds(design)
	Flight.BUILT_WEIGHT = design.weight()
	Flight.BUILT_LIFT = design.lift()
	Flight.HAS_SINKER = design.column_of("sinker") != Design.NOWHERE.x
	Flight.HAS_SAIL = design.column_of("sail") != Design.NOWHERE.x
	Flight.HULL_WARMTH = float(Flight.STATS["warm"]) / 100.0
	Flight.AIR_HOLDS = Stats.base("air")
	Flight.SCOOP_FIXED = not Ship.HAS_REEL
	Flight.FIRST_TANK = 2
	Place.KEEP_CLEAR = [Rect2(helm.x - 50.0, helm.y - 90.0, 110, 90), Rect2(tank.x - 60.0, tank.y - 140.0, 130, 140),
		Rect2(Ship.LINE_AT.x - 20.0, -40, 44, 40)]
	if Ship.HAS_BENCH:
		Place.KEEP_CLEAR.append(Rect2(bench.x - 60.0, bench.y - 60.0, 120, 60))
	if Ship.HAS_REEL:
		Place.KEEP_CLEAR.append(Rect2(reel.x - 35.0, reel.y - 60.0, 90, 60))
	for l: Vector3 in Ship.LADDERS:
		Place.KEEP_CLEAR.append(Rect2(l.x - 24.0, l.y - 60.0, 48, l.z - l.y + 60.0))
	Place.FLOORS = []
	for line: int in range(Design.HIGHEST, Design.DEEPEST + 2):
		for run: Vector2 in runs(line):
			Place.FLOORS.append(Vector3(line * ROOM.y, run.x, run.y))
	Place.CABIN_CEILING = -9000.0


## What she's built to weigh, beyond what stands on deck: the rooms her balloons carry easily. She flies lower for each
## bit over that, and a little higher the further she is under it.
static func easy_weight() -> float:
	var load_now: float = design.weight() / maxf(design.lift(), 0.1)
	var over: float = design.weight() - design.lift() * EASY
	if load_now < EASY:
		over = -LIGHT * clampf((EASY - load_now) / (EASY - EMPTY), 0.0, 1.0)
	return design.weight() - over - design.parts_weight()


static func _stand(kind: String, otherwise: Vector2) -> Vector2:
	var col: int = design.column_of(kind)
	return otherwise if col == Design.NOWHERE.x else Vector2(middle(col), design.top(col) * ROOM.y)


## Her rooms, the air in them, and the ladders between them.
static func _rooms() -> void:
	Ship.ROOM_SLOTS = []
	Ship.INDOORS = []
	var below: Rect2 = Rect2()
	for c: Vector2i in design.cells():
		var r: Rect2 = cell_rect(c)
		Ship.ROOM_SLOTS.append(r)
		Ship.INDOORS.append(r.grow(4.0))
		if c.y >= 0:
			below = r if not below.has_area() else below.merge(r)
	Ship.ROOM_START = design.room_list()
	Ship.BEST_CLASS = "a"
	Ship.HOLD_SPACE = Stats.base("space")
	Ship.FITTINGS = ["balloon", "burner", "scoop", "propeller", "plating"]
	Ship.HOLD = below
	Ship.HOLD_FLOOR = ROOM.y
	Ship.LEDGER = Rect2(Ship.ROOM_SLOTS[0].position + Vector2(16, 28), Vector2(24, 34))
	var wheelhouse: Vector2 = _stand("wheelhouse", Vector2(NOWHERE, 0))
	Ship.INDOORS.append(Rect2(wheelhouse.x - 60.0, wheelhouse.y - 150.0, 120, 152))
	Ship.LADDERS = []
	Ship.HOLD_LADDER = -1
	Ship.DOWN_LEFT = NOWHERE
	Ship.DOWN_RIGHT = NOWHERE
	for c: Vector2i in design.ladders():
		var x: float = c.x * ROOM.x + shift() + 90.0
		if c.y == 0:
			Ship.HOLD_LADDER = Ship.LADDERS.size()
			Ship.DOWN_LEFT = x - 17.0
			Ship.DOWN_RIGHT = x + 17.0
		Ship.LADDERS.append(Vector3(x, c.y * ROOM.y, (c.y + 1) * ROOM.y))
	Ship.HOLD_HATCH_LEFT = Ship.DOWN_RIGHT
	Ship.HOLD_HATCH_RIGHT = Ship.DOWN_RIGHT


## The unbroken stretches you can stand on at a line: the deck is 0, a room's floor is the line under it.
static func runs(line: int) -> Array[Vector2]:
	if line == 0:
		return [Vector2(Ship.DECK_LEFT, Ship.DECK_RIGHT)]
	var out: Array[Vector2] = []
	for col: int in range(design.first(), design.last() + 1):
		if not design.stands(col, line):
			continue
		var a: float = col * ROOM.x + shift()
		if not out.is_empty() and absf(out[-1].y - a) < 0.5:
			out[-1].y = a + ROOM.x
		else:
			out.append(Vector2(a, a + ROOM.x))
	return out


## The ends of the stretch of rooms someone below deck is in, so what they carry doesn't go through the hull.
static func span_at(p: Vector2) -> Vector2:
	if Ship.in_wreck(p - Vector2(0, 10)):
		return Vector2(Ship.extra_hold.position.x, Ship.extra_hold.end.x)
	for run: Vector2 in runs(ceili((p.y - 1.0) / ROOM.y)):
		if p.x >= run.x - 2.0 and p.x <= run.y + 2.0:
			return run
	return Vector2(Ship.HOLD.position.x, Ship.HOLD.end.x)
