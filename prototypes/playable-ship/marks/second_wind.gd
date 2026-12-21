extends RefCounted
## The Second Wind, the Mark 2: the First Gasp grown round a salvaged tender's hull.
## One long open deck under one big balloon, with a wheelhouse at the stern, an iron tank amidships, a forge under
## an awning, and a reel at the bow that lowers the scoop from her crane arm. Her boiler sits in the hull below.
## She has no hold and no bridge yet, and you still throw a line by hand to bring a wreck alongside.

const Ship := preload("res://ship.gd")
const Flight := preload("res://flight.gd")
const Pipes := preload("res://pipes.gd")
const Place := preload("res://place.gd")
const Crate := preload("res://crate.gd")

const NAME := "Second Wind"
## Somewhere well off the ship, for the things she doesn't have.
const NOWHERE := 90000.0


static func fit() -> void:
	# Her deck, and where everything stands.
	Ship.DECK_LEFT = -322.0
	Ship.DECK_RIGHT = 322.0
	Ship.DECK_THICK = 24.0
	Ship.UPPER_Y = -9000.0
	Ship.UPPER_LEFT = -NOWHERE
	Ship.UPPER_RIGHT = -NOWHERE
	Ship.UPPER_THICK = 14.0
	Ship.HATCH_LEFT = -NOWHERE
	Ship.HATCH_RIGHT = -NOWHERE
	Ship.LADDER_X = -NOWHERE
	# Below deck: a row of three room slots, the standard size, and a ladder down at the bow end of the row.
	# The row sits inside her hull's curve, and the ladder comes down through the bow bay's own ceiling hatch.
	Ship.ROOM_SLOTS = [Rect2(-102, 22, 110, 100), Rect2(8, 22, 110, 100), Rect2(118, 22, 110, 100)]
	Ship.ROOM_START = [{"room": "boiler", "class": "d"}, {}, {}]
	Ship.BEST_CLASS = "b"
	# Without a cargo hold room, six crates' worth lashed amidships, room for a loose room to come home. The first hold she's given adds to it.
	Ship.HOLD_SPACE = 6.0
	Ship.FITTINGS = ["balloon", "burner", "scoop", "propeller", "plating"]
	Ship.HOLD = Rect2(-102, 22, 330, 95)
	Ship.HOLD_FLOOR = 117.0
	Ship.DOWN_LEFT = 158.0
	Ship.DOWN_RIGHT = 192.0
	# No hatch for dropping crates through: they go down the ladder in your arms.
	Ship.HOLD_HATCH_LEFT = 192.0
	Ship.HOLD_HATCH_RIGHT = 192.0
	Ship.LADDERS = [Vector3(175, 0, 117)]
	Ship.HOLD_LADDER = 0
	Ship.RAIL_H = 34.0
	Ship.BENCH = Rect2(69, -52, 90, 52)
	Ship.DECK_AREA = Rect2(-340, -900, 680, 930)
	Ship.LAMPS = []
	Ship.CRANK_LEFT = Vector2(-80, 0)
	Ship.CRANK_RIGHT = Vector2(NOWHERE, 0)
	Ship.WORKBENCH = Vector2(112, 0)
	Ship.VALVE_WORKSHOP = Vector2(56, 0)
	Ship.HELM = Vector2(-208, 0)
	Ship.HELM_RISE = 67.0
	Ship.HELM_R = 29.0
	Ship.WINCH = Vector2(NOWHERE, 0)
	Ship.LINE_AT = Vector2(302, 0)
	Ship.BUBBLE_MACHINE = Vector2(-130, 0)
	Ship.SONAR = Vector2(-128, 0)
	Ship.SIGNAL = Vector2(-164, 0)
	Ship.SCOOP_HANDLE = Vector2(250, 0)
	Ship.TANK_AT = Vector2(-4, 0)
	# Her heat tank is glass, painted into the hull in place of the old iron stove (art/heat_tanks).
	Ship.TANK_GLASS = Rect2(-47, -149, 89, 131)
	Ship.TANK_PICTURE = ""
	Ship.TANK_FRONT = "res://pictures/props/heat_tank_second_wind_front.png"
	Ship.TANK_PICTURE_AT = Rect2(-54.9, -165.1, 110, 164)
	Ship.TANK_ROUND = true
	Ship.HELM_POST = false
	Ship.ENGINE = Vector2(NOWHERE, 0)
	Ship.BAGS = [Vector2(30, -342)]
	Ship.BAG_SIZE = [Vector2(262, 140)]
	Ship.BAG_BURNER = [56.0]
	Ship.BURNER_LIFT = 0.0
	Ship.BAG_COUNT = 1
	# The scoop's chain hangs from the tip of the crane arm.
	Ship.BEAM_Y = -128.0
	Ship.BEAM_LEFT = NOWHERE
	Ship.BEAM_END = NOWHERE + 400.0
	Ship.HANG_Y = -120.0
	Ship.KEEL = Rect2(-280, 120, 10, 10)
	Ship.PROPELLER_AT = Vector2(-343, 89)
	Ship.PART_POINT = {
		Flight.Part.PIPE_LEFT: Vector2(-19, -170), Flight.Part.PIPE_RIGHT: Vector2(-19, -170),
		Flight.Part.PIPE_SCOOP: Vector2(310, -80), Flight.Part.PIPE_WORKSHOP: Vector2(58, -14),
		Flight.Part.BURNER_LEFT: Vector2(86, -208), Flight.Part.BURNER_RIGHT: Vector2(86, -208),
		Flight.Part.PROPELLER: Vector2(-330, 70), Flight.Part.SCOOP: Vector2(362, -60),
	}
	Ship.PART_STAND = {
		Flight.Part.PIPE_LEFT: Ship.CRANK_LEFT, Flight.Part.PIPE_RIGHT: Ship.CRANK_LEFT,
		Flight.Part.PIPE_SCOOP: Vector2(286, 0), Flight.Part.PIPE_WORKSHOP: Ship.VALVE_WORKSHOP,
		Flight.Part.BURNER_LEFT: Ship.CRANK_LEFT, Flight.Part.BURNER_RIGHT: Ship.CRANK_LEFT,
		Flight.Part.PROPELLER: Vector2(-300, 0), Flight.Part.SCOOP: Ship.SCOOP_HANDLE,
	}
	Ship.BALLOON_Y = -342.0
	Ship.LEDGER = Rect2(-92, 50, 24, 34)
	Ship.NAME_PLATE = Rect2()
	Ship.START_STORES = {}
	Ship.BOILER_BERTHS = []
	Ship.HELM_PAINTED = true
	Ship.HELM_SQUASH = 0.5
	Ship.BENCH_PAINTED = true
	Ship.ANVIL_AT = Vector2(124, -53)
	Ship.PROP_SCALE = 0.78
	Ship.ROD_AT = Vector2(-300, -138)
	Ship.BATTERY_AT = Vector2(-300, 0)
	Crate.SCALE = 0.82
	Ship.SCOOP_VALVE = Vector2(206, 0)
	Ship.WHEEL_WHERE = "in the wheelhouse"
	Ship.WHEEL_GO = "Go to the wheel in the wheelhouse at the stern"
	Ship.NAME = "The Second Wind"
	Ship.PAINTED_FILE = "res://pictures/second_wind.png"
	Ship.HOSES = 1
	Ship.DAVITS = []
	Ship.FRONT_FILE = "res://pictures/second_wind_front.png"
	Ship.FRONT_OPEN = true
	Ship.PAINTED_AT = Rect2(-358.4, -492.1, 735.7, 694.4)
	Ship.CARGO_START = [
		[Crate.Kind.APPLES, Vector2(-150, 0)],
		[Crate.Kind.BOTTLES, Vector2(-265, 0)],
	]
	Ship.DOCK = Vector2(884, 14)
	# The oxygen tank feeds the wheelhouse, so that's where you can breathe.
	Ship.INDOORS = [Rect2(-330, -150, 160, 152), Rect2(-102, 22, 330, 95)]
	Ship.AIR_NAME = "Oxygen tank"
	Ship.WAKE_AT = Vector2(-250, 0)
	Ship.PLAYER_START = Vector2(-150, 0)
	Ship.LINE_ANCHORS = [Vector2(326, -18), Vector2(-320, -50)]
	Ship.WINCH_START_X = NOWHERE + 200.0
	Ship.VIEW_REST = Vector2(10, -140)
	Ship.HAS_UPPER = false
	Ship.HAS_HOLD = true
	Ship.HAS_CRANE = false
	Ship.HAS_BENCH = true
	Ship.HAS_ENGINE = false
	Ship.HAS_REEL = true
	# Her pipes are painted on, so the game draws none of its own.
	Ship.PIPE_ROUTES = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	var at: Vector2 = Ship.PAINTED_AT.position
	var k: Vector2 = Ship.PAINTED_AT.size / Vector2(1471, 1389)
	Ship.TRACE_ROUTES = [
		PackedVector2Array([at + Vector2(702, 681) * k, at + Vector2(710, 641) * k, at + Vector2(746, 623) * k, at + Vector2(812, 663) * k, at + Vector2(871, 659) * k, at + Vector2(889, 630) * k, at + Vector2(889, 600) * k]),
		PackedVector2Array([at + Vector2(702, 681) * k, at + Vector2(710, 641) * k, at + Vector2(746, 623) * k, at + Vector2(812, 663) * k, at + Vector2(871, 659) * k, at + Vector2(889, 630) * k, at + Vector2(889, 600) * k]),
		PackedVector2Array(),
		PackedVector2Array(),
		PackedVector2Array()]
	# Where pipe can run.
	Pipes.LEFT = -16
	Pipes.RIGHT = 16
	Pipes.TOP = -8
	Pipes.BOTTOM = 3
	Pipes.CABIN_RIGHT = -NOWHERE
	Pipes.CABIN_CEILING = -9000.0
	Pipes.TANK = Rect2(-50, -149, 94, 149)
	Pipes.SOLID = []
	Pipes.HULL = [
		Vector2(-345, 22), Vector2(335, 22), Vector2(318, 70), Vector2(250, 125),
		Vector2(-280, 125), Vector2(-340, 70)]
	# Where the weather hits her.
	Flight.ZONES = [
		[Vector2(30, -342), [Flight.Part.BURNER_LEFT, Flight.Part.PIPE_LEFT]],
		[Vector2(34, -165), [Flight.Part.PIPE_LEFT, Flight.Part.BURNER_LEFT]],
		[Vector2(-343, 89), [Flight.Part.PROPELLER]],
		[Vector2(100, 40), [Flight.Part.PIPE_WORKSHOP, Flight.Part.PIPE_SCOOP]],
		[Vector2(340, -80), [Flight.Part.PIPE_SCOOP, Flight.Part.SCOOP]],
		[Vector2.ZERO, [Flight.Part.SCOOP, Flight.Part.PIPE_SCOOP]],   # The scoop itself. It moves, so scoop_at() finds it.
	]
	Flight.SCOOP_ANCHOR = Vector2(362, -60)
	Ship.BOOM = Rect2()
	# How near a wreck has to be before a thrown line will reach it.
	Flight.WINCH_REACH = Rect2(392, -480, 780, 720)
	Flight.ONE_BAG = true
	Flight.HULL_WARMTH = 0.6
	Flight.AIR_HOLDS = 360.0
	# A small ember gas tank beside the big one, for a hard climb when she needs it.
	# And one for foul air, which catches it before it spoils the oxygen.
	Flight.SCOOP_FIXED = false
	Flight.FIRST_TANK = 3
	# What has to stay clear, and her one floor.
	Place.KEEP_CLEAR = [
		Rect2(-330, -150, 160, 150),	 # The wheelhouse
		Rect2(-104, -110, 48, 110),	  # The burner's crank
		Rect2(-52, -150, 130, 150),	  # The tank and the forge's valve
		Rect2(65, -60, 98, 60),		  # The forge
		Rect2(222, -60, 62, 60),		 # The scoop's reel
		Rect2(284, -40, 40, 40),		 # The grappling line
	]
	Place.FLOORS = [
		Vector3(0.0, Ship.DECK_LEFT, Ship.DOWN_LEFT),
		Vector3(0.0, Ship.DOWN_RIGHT, Ship.DECK_RIGHT),
		Vector3(Ship.HOLD_FLOOR, Ship.HOLD.position.x, Ship.HOLD.end.x),
	]
	Place.CABIN_CEILING = -9000.0
