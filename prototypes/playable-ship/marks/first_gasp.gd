extends RefCounted
## The First Gasp, the Mark 1: an open skiff under one patched balloon.
## One deck, a wheel under an awning, a small glass tank, and a scoop bolted under the bow.
## She has no hold, no crane and no forge. You fly her into the current, and throw a line by hand.

const Ship := preload("res://ship.gd")
const Flight := preload("res://flight.gd")
const Pipes := preload("res://pipes.gd")
const Place := preload("res://place.gd")
const Crate := preload("res://crate.gd")

const NAME := "First Gasp"
## Somewhere well off the ship, for the things she doesn't have.
const NOWHERE := 90000.0


static func fit() -> void:
	# Her deck, and where everything stands.
	Ship.DECK_LEFT = -228.0
	Ship.DECK_RIGHT = 226.0
	Ship.DECK_THICK = 24.0
	Ship.UPPER_Y = -9000.0
	Ship.UPPER_LEFT = -NOWHERE
	Ship.UPPER_RIGHT = -NOWHERE
	Ship.UPPER_THICK = 14.0
	Ship.HATCH_LEFT = -NOWHERE
	Ship.HATCH_RIGHT = -NOWHERE
	Ship.LADDER_X = -NOWHERE
	Ship.HOLD = Rect2(NOWHERE, 24, 0, 143)
	Ship.HOLD_FLOOR = 167.0
	Ship.HOLD_HATCH_LEFT = NOWHERE
	Ship.HOLD_HATCH_RIGHT = NOWHERE
	Ship.DOWN_LEFT = NOWHERE
	Ship.DOWN_RIGHT = NOWHERE
	Ship.LADDERS = []
	Ship.HOLD_LADDER = -1
	Ship.RAIL_H = 30.0
	Ship.BENCH = Rect2()
	Ship.DECK_AREA = Rect2(-242, -900, 482, 930)
	Ship.LAMPS = []
	Ship.CRANK_LEFT = Vector2(104, 0)
	Ship.CRANK_RIGHT = Vector2(NOWHERE, 0)
	Ship.WORKBENCH = Vector2(NOWHERE, 0)
	Ship.VALVE_WORKSHOP = Vector2(NOWHERE, 0)
	Ship.HELM = Vector2(-144, 0)
	Ship.HELM_RISE = 63.0
	Ship.HELM_R = 21.0
	Ship.WINCH = Vector2(NOWHERE, 0)
	Ship.LINE_AT = Vector2(196, 0)
	Ship.BUBBLE_MACHINE = Vector2(150, 0)
	Ship.SONAR = Vector2(-104, 0)
	Ship.SIGNAL = Vector2(178, 0)
	Ship.SCOOP_HANDLE = Vector2(NOWHERE, 0)
	Ship.TANK_AT = Vector2(16, -13)
	Ship.TANK_GLASS = Rect2(-36, -72, 106, 54)
	Ship.TANK_PICTURE = ""
	Ship.TANK_FRONT = ""
	Ship.TANK_PICTURE_AT = Rect2()
	Ship.TANK_ROUND = false
	Ship.HELM_POST = false
	Ship.ENGINE = Vector2(NOWHERE, 0)
	Ship.BAGS = [Vector2(22, -258)]
	Ship.BAG_SIZE = [Vector2(178, 94)]
	Ship.BAG_BURNER = [18.0]
	Ship.BURNER_LIFT = 0.0
	Ship.BAG_COUNT = 1
	Ship.BEAM_Y = -200.0
	Ship.BEAM_LEFT = NOWHERE
	Ship.BEAM_END = NOWHERE + 400.0
	Ship.HANG_Y = -120.0
	Ship.KEEL = Rect2(-200, 90, 10, 10)
	Ship.PROPELLER_AT = Vector2(-239, 55)
	Ship.PART_POINT = {
		Flight.Part.PIPE_LEFT: Vector2(40, -112), Flight.Part.PIPE_RIGHT: Vector2(40, -112),
		Flight.Part.PIPE_SCOOP: Vector2(150, 70), Flight.Part.PIPE_WORKSHOP: Vector2(40, -112),
		Flight.Part.BURNER_LEFT: Vector2(40, -146), Flight.Part.BURNER_RIGHT: Vector2(40, -146),
		Flight.Part.PROPELLER: Vector2(-226, 44), Flight.Part.SCOOP: Vector2(236, 78),
	}
	Ship.PART_STAND = {
		Flight.Part.PIPE_LEFT: Ship.CRANK_LEFT, Flight.Part.PIPE_RIGHT: Ship.CRANK_LEFT,
		Flight.Part.PIPE_SCOOP: Vector2(150, 0), Flight.Part.PIPE_WORKSHOP: Ship.CRANK_LEFT,
		Flight.Part.BURNER_LEFT: Ship.CRANK_LEFT, Flight.Part.BURNER_RIGHT: Ship.CRANK_LEFT,
		Flight.Part.PROPELLER: Vector2(-204, 0), Flight.Part.SCOOP: Vector2(206, 0),
	}
	Ship.BALLOON_Y = -258.0
	Ship.LEDGER = Rect2()
	Ship.NAME_PLATE = Rect2()
	# She has no forge, so she carries two repair parts from the start.
	Ship.START_STORES = {"part": 2}
	# Her hold is the crates lashed on her deck: five crates' worth, with no room below.
	Ship.HOLD_SPACE = 5.0
	Ship.BOILER_BERTHS = []
	Ship.HELM_PAINTED = true
	Ship.HELM_SQUASH = 0.55
	Ship.BENCH_PAINTED = false
	Ship.PROP_SCALE = 0.78
	Ship.ROD_AT = Vector2(-218, 0)
	Ship.BATTERY_AT = Vector2(142, 0)
	Crate.SCALE = 0.82
	Ship.SCOOP_VALVE = Vector2(-60, 0)
	Ship.WHEEL_WHERE = "under the awning"
	Ship.WHEEL_GO = "Go to the wheel under the awning"
	Ship.NAME = "The First Gasp"
	Ship.PAINTED_FILE = "res://pictures/first_gasp.png"
	Ship.HOSES = 1
	Ship.DAVITS = []
	Ship.FRONT_FILE = "res://pictures/first_gasp_front.png"
	Ship.FRONT_OPEN = false
	Ship.PAINTED_AT = Rect2(-259.2, -358.6, 522.0, 483.1)
	Ship.CARGO_START = [
		[Crate.Kind.APPLES, Vector2(-200, 0)],
	]
	Ship.DOCK = Vector2(786, 14)
	# The oxygen tank's hose is under the awning by the wheel, so that's where you can breathe.
	Ship.INDOORS = [Rect2(-236, -130, 124, 132)]
	Ship.AIR_NAME = "Oxygen tank"
	Ship.WAKE_AT = Vector2(-176, 0)
	Ship.PLAYER_START = Vector2(-80, 0)
	Ship.LINE_ANCHORS = [Vector2(206, -18), Vector2(-216, -50)]
	Ship.WINCH_START_X = NOWHERE + 200.0
	Ship.VIEW_REST = Vector2(10, -120)
	Ship.HAS_UPPER = false
	Ship.HAS_HOLD = false
	Ship.HAS_CRANE = false
	Ship.HAS_BENCH = false
	Ship.HAS_ENGINE = false
	Ship.HAS_REEL = false
	# Her pipes are painted on, so the game draws none of its own.
	Ship.PIPE_ROUTES = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	var at: Vector2 = Ship.PAINTED_AT.position
	var k: Vector2 = Ship.PAINTED_AT.size / Vector2(1015, 939)
	Ship.TRACE_ROUTES = [
		PackedVector2Array([at + Vector2(515, 535) * k, at + Vector2(510, 510) * k, at + Vector2(540, 498) * k, at + Vector2(576, 512) * k, at + Vector2(583, 480) * k, at + Vector2(581, 451) * k]),
		PackedVector2Array([at + Vector2(515, 535) * k, at + Vector2(510, 510) * k, at + Vector2(540, 498) * k, at + Vector2(576, 512) * k, at + Vector2(583, 480) * k, at + Vector2(581, 451) * k]),
		PackedVector2Array(),
		PackedVector2Array(),
		PackedVector2Array([at + Vector2(510, 762) * k, at + Vector2(550, 840) * k, at + Vector2(637, 895) * k, at + Vector2(739, 880) * k, at + Vector2(795, 860) * k])]
	# Where pipe can run.
	Pipes.LEFT = -11
	Pipes.RIGHT = 11
	Pipes.TOP = -8
	Pipes.BOTTOM = 3
	Pipes.CABIN_RIGHT = -NOWHERE
	Pipes.CABIN_CEILING = -9000.0
	Pipes.TANK = Rect2(-43, -78, 119, 65)
	Pipes.SOLID = []
	Pipes.HULL = [
		Vector2(-240, 22), Vector2(235, 22), Vector2(215, 60), Vector2(150, 80),
		Vector2(-180, 80), Vector2(-235, 50)]
	# Where the weather hits her. There's less of her to break.
	Flight.ZONES = [
		[Vector2(22, -258), [Flight.Part.BURNER_LEFT, Flight.Part.PIPE_LEFT]],
		[Vector2(40, -140), [Flight.Part.PIPE_LEFT, Flight.Part.BURNER_LEFT]],
		[Vector2(-239, 55), [Flight.Part.PROPELLER]],
		[Vector2(0, 70), [Flight.Part.PIPE_SCOOP]],
		[Vector2(236, 70), [Flight.Part.PIPE_SCOOP, Flight.Part.SCOOP]],
		[Vector2.ZERO, [Flight.Part.SCOOP, Flight.Part.PIPE_SCOOP]],   # The scoop itself.
	]
	Flight.SCOOP_ANCHOR = Vector2(256, 91)
	Ship.BOOM = Rect2()
	# How near a wreck has to be before a thrown line will reach it.
	Flight.WINCH_REACH = Rect2(296, -480, 780, 720)
	Flight.ONE_BAG = true
	Flight.HULL_WARMTH = 0.0
	Flight.AIR_HOLDS = 240.0
	Flight.SCOOP_FIXED = true
	Flight.FIRST_TANK = 2
	# What has to stay clear, and her one floor.
	Place.KEEP_CLEAR = [
		Rect2(-172, -92, 60, 92),		# The wheel
		Rect2(-50, -112, 136, 112),	  # The tank
		Rect2(80, -110, 50, 110),		# The burner's crank
		Rect2(176, -40, 44, 40),		 # The grappling line
	]
	Place.FLOORS = [
		Vector3(0.0, Ship.DECK_LEFT, Ship.DECK_RIGHT),
	]
	Place.CABIN_CEILING = -9000.0
