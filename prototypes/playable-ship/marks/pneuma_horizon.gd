extends RefCounted
## The Pneuma Horizon, the Mark 3: three decks, two gas bags, a hold and a crane.
## Everything about her shape is here. Another ship is another file like this one.

const Ship := preload("res://ship.gd")
const Flight := preload("res://flight.gd")
const Pipes := preload("res://pipes.gd")
const Place := preload("res://place.gd")
const Crate := preload("res://crate.gd")

const NAME := "Pneuma Horizon"


static func fit() -> void:
	# Her decks, ladders, and where everything stands.
	Ship.DECK_LEFT = -432.0
	Ship.DECK_RIGHT = 430.0
	Ship.DECK_THICK = 24.0
	Ship.UPPER_Y = -168.0
	Ship.UPPER_LEFT = -263.0
	Ship.UPPER_RIGHT = 68.0
	Ship.UPPER_THICK = 14.0
	Ship.HATCH_LEFT = -64.0
	Ship.HATCH_RIGHT = 6.0
	Ship.LADDER_X = -29.0
	Ship.HOLD = Rect2(-351, 24, 601, 143)
	Ship.HOLD_FLOOR = 167.0
	Ship.HOLD_HATCH_LEFT = 150.0
	Ship.HOLD_HATCH_RIGHT = 240.0
	Ship.DOWN_LEFT = -56.0
	Ship.DOWN_RIGHT = -2.0
	Ship.LADDERS = [Vector3(Ship.LADDER_X, Ship.UPPER_Y, 0), Vector3(Ship.LADDER_X, 0, Ship.HOLD_FLOOR)]
	Ship.HOLD_LADDER = 1
	Ship.RAIL_H = 46.0
	Ship.BENCH = Rect2(-432, -60, 74, 60)
	Ship.DECK_AREA = Rect2(-446, -900, 890, 930)
	# The drawn hanging lamps were placed for the old drawn hull; her painting has its own lamps.
	Ship.LAMPS = []
	Ship.CRANK_LEFT = Vector2(-215, Ship.UPPER_Y)
	Ship.CRANK_RIGHT = Vector2(270, 0)
	Ship.WORKBENCH = Vector2(-336, 0)
	Ship.VALVE_WORKSHOP = Vector2(-110, 0)
	Ship.HELM = Vector2(-120, Ship.UPPER_Y)
	# No winch and hook any more: she throws a line from the bow like the smaller ships, and cargo is carried across.
	Ship.WINCH = Vector2(99999.0, 0)
	Ship.BUBBLE_MACHINE = Vector2(46, 0)
	Ship.SONAR = Vector2(50, Ship.UPPER_Y - 38)
	Ship.SIGNAL = Vector2(-20, Ship.UPPER_Y - 38)
	Ship.SCOOP_HANDLE = Vector2(318, 0)
	Ship.TANK_AT = Vector2(-170, 0)
	Ship.ENGINE = Vector2(-262, 0)
	Ship.BAGS = [Vector2(-434, -349), Vector2(346, -324)]
	Ship.BAG_SIZE = [Vector2(148, 112), Vector2(238, 128)]
	Ship.BAG_BURNER = [-30.0, -60.0]
	Ship.BURNER_LIFT = 0.0
	Ship.BEAM_Y = -200.0
	Ship.BEAM_LEFT = 80.0
	Ship.BEAM_END = 560.0
	Ship.HANG_Y = -120.0
	Ship.KEEL = Rect2(-432, 400, 10, 10)
	Ship.PROPELLER_AT = Vector2(-470, 120)
	Ship.PART_POINT = {
		Flight.Part.PIPE_LEFT: Vector2(-420, -96), Flight.Part.PIPE_RIGHT: Vector2(118, -92),
		Flight.Part.PIPE_SCOOP: Vector2(275, 20), Flight.Part.PIPE_WORKSHOP: Vector2(-394, 46),
		Flight.Part.BURNER_LEFT: Vector2(-464, -245), Flight.Part.BURNER_RIGHT: Vector2(286, -205),
		Flight.Part.PROPELLER: Vector2(-288, -58), Flight.Part.SCOOP: Vector2(454, -74),
	}
	Ship.PART_STAND = {
		Flight.Part.PIPE_LEFT: Vector2(-405, 0), Flight.Part.PIPE_RIGHT: Vector2(118, 0),
		Flight.Part.PIPE_SCOOP: Vector2(275, 0), Flight.Part.PIPE_WORKSHOP: Vector2(-394, 0),
		Flight.Part.BURNER_LEFT: Ship.CRANK_LEFT, Flight.Part.BURNER_RIGHT: Ship.CRANK_RIGHT,
		Flight.Part.PROPELLER: Ship.ENGINE, Flight.Part.SCOOP: Ship.SCOOP_HANDLE,
	}
	Ship.BALLOON_Y = -478.0
	Ship.LEDGER = Rect2(100, 98, 34, 50)
	Ship.NAME_PLATE = Rect2(280, 16, 138, 75)
	Ship.START_STORES = {}
	# Her own hold below, before any cargo hold room is fitted.
	Ship.HOLD_SPACE = 8.0
	if preload("res://world.gd").open:
		# In the open sky her three compartments below deck are bays for rooms (docs/progression-proposal.md): two in
		# the big one aft, one round the ladder, and one forward, where her boiler room is. How many is Steve's to set.
		Ship.ROOM_SLOTS = [Rect2(-352, 32, 117, 140), Rect2(-235, 32, 117, 140), Rect2(-102, 32, 182, 140), Rect2(98, 32, 150, 140)]
		Ship.ROOM_START = [{}, {"room": "tank", "class": "c"}, {}, {"room": "boiler", "class": "d"}]
		Ship.BEST_CLASS = "a"
		Ship.FITTINGS = ["balloon", "burner", "scoop", "propeller", "plating"]
	Ship.BOILER_BERTHS = [Vector2(-106, 167), Vector2(394, 0)]
	Ship.HELM_PAINTED = false
	Ship.HELM_SQUASH = 1.0
	Ship.BENCH_PAINTED = false
	Ship.PROP_SCALE = 1.0
	Ship.ROD_AT = Vector2(-238, Ship.UPPER_Y - 150.0)
	Ship.BATTERY_AT = Vector2(-236, 0)
	Crate.SCALE = 1.0
	Ship.SCOOP_VALVE = Vector2(90000, 0)
	Ship.WHEEL_WHERE = "on the bridge"
	Ship.WHEEL_GO = "Climb up to the wheel on the bridge"
	Ship.NAME = "The Pneuma Horizon"
	Ship.CARGO_START = [
		[Crate.Kind.PUMPKIN, Vector2(-62, Ship.UPPER_Y)],
		[Crate.Kind.BOTTLES, Vector2(-300, 0)],
		[Crate.Kind.FISH, Vector2(-260, Ship.HOLD_FLOOR)],
		[Crate.Kind.BOTTLES, Vector2(-180, Ship.HOLD_FLOOR)],
		[Crate.Kind.APPLES, Vector2(200, 0)],
	]
	Ship.DOCK = Vector2(990, 14)
	Ship.INDOORS = [Rect2(-270, -262, 345, 96), Rect2(-440, -170, 515, 172), Rect2(-360, 2, 620, 170)]
	Ship.WAKE_AT = Vector2(-110, 0)
	Ship.PLAYER_START = Vector2(140, 0)
	Ship.LINE_ANCHORS = [Vector2(392, -108), Vector2(-500, Ship.UPPER_Y - 50.0)]
	Ship.WINCH_START_X = 230.0
	Ship.VIEW_REST = Vector2(50, -110)
	Ship.PAINTED_FILE = "res://pictures/ship.png"
	Ship.HOSES = 2
	Ship.DAVITS = [Vector3(118, -186, 300), Vector3(316, -203, 472), Vector3(-420, -222, -500)]
	Ship.FRONT_FILE = ""
	Ship.FRONT_OPEN = false
	Ship.PAINTED_AT = Rect2(-734, -459, 1376, 768)
	Ship.HAS_UPPER = true
	Ship.HAS_HOLD = true
	Ship.HAS_CRANE = false
	Ship.HAS_BENCH = true
	Ship.HAS_ENGINE = true
	Ship.HAS_REEL = true
	Ship.BAG_COUNT = 2
	Ship.HELM_RISE = 44.0
	Ship.HELM_R = 32.0
	# Her heat tank is the grandest glass one, in a steel cradle against the cabin wall (art/heat_tanks).
	Ship.TANK_PICTURE = "res://pictures/props/heat_tank_pneuma.png"
	Ship.TANK_FRONT = "res://pictures/props/heat_tank_pneuma_front.png"
	Ship.TANK_PICTURE_AT = Rect2(-220, -128, 100, 128)
	Ship.TANK_GLASS = Rect2(-202, -103, 63, 94)
	Ship.TANK_ROUND = true
	Ship.HELM_POST = true
	Ship.LINE_AT = Vector2(396, 0)
	Ship.AIR_NAME = "Cabin air"
	Ship.TRACE_ROUTES = []
	Ship.PIPE_ROUTES = [
		PackedVector2Array([Vector2(-170, 34), Vector2(-420, 34), Vector2(-420, -215), Vector2(-464, -240)]),
		PackedVector2Array([Vector2(-170, 34), Vector2(118, 34), Vector2(118, -178), Vector2(286, -178), Vector2(286, -204)]),
		PackedVector2Array([Vector2(-170, 48), Vector2(-394, 48), Vector2(-394, -20)]),
		PackedVector2Array([Vector2(-170, 58), Vector2(-262, 58), Vector2(-262, -10)]),
		PackedVector2Array([Vector2(478.5, -193), Vector2(316, -193), Vector2(316, -8), Vector2(275, 20), Vector2(-150, 20), Vector2(-150, -6)]),
	]
	# Where pipe can run.
	Pipes.LEFT = -24
	Pipes.RIGHT = 24
	Pipes.TOP = -17
	Pipes.BOTTOM = 8
	Pipes.CABIN_RIGHT = -166.0
	Pipes.CABIN_CEILING = -156.0
	Pipes.TANK = Rect2(-154, -116, 84, 116)
	Pipes.SOLID = [
		Rect2(-30, 28, 200, 88),        # The iron keel
		Rect2(-520, -60, 74, 60),       # The workshop
		Rect2(-318, -52, 60, 52),       # The engine
	]
	Pipes.HULL = [
		Vector2(-534, 22), Vector2(520, 22), Vector2(505, 62), Vector2(440, 138),
		Vector2(340, 172), Vector2(-390, 172), Vector2(-480, 132), Vector2(-528, 70)]
	# Where the weather hits her, and what the crane can reach.
	Flight.ZONES = [
		[Vector2(-262, -478), [Flight.Part.BURNER_LEFT, Flight.Part.PIPE_LEFT]],
		[Vector2(262, -478), [Flight.Part.BURNER_RIGHT, Flight.Part.PIPE_RIGHT]],
		[Vector2(-500, 60), [Flight.Part.PROPELLER, Flight.Part.PIPE_LEFT, Flight.Part.PIPE_WORKSHOP]],
		[Vector2(0, 150), [Flight.Part.PIPE_SCOOP, Flight.Part.PIPE_RIGHT, Flight.Part.PROPELLER]],
		[Vector2(500, 60), [Flight.Part.PIPE_RIGHT, Flight.Part.PIPE_SCOOP, Flight.Part.BURNER_RIGHT]],
		[Vector2.ZERO, [Flight.Part.SCOOP, Flight.Part.PIPE_SCOOP]],   # The scoop itself. It moves, so scoop_at() finds it.
	]
	Flight.SCOOP_ANCHOR = Vector2(470, 110)
	Ship.BOOM = Rect2()
	Flight.WINCH_REACH = Rect2(500, -480, 780, 720)
	Flight.ONE_BAG = false
	# Her boiler room keeps her warm in the open sky. On the old route you fit her a boiler yourself.
	Flight.HULL_WARMTH = 0.0 if Ship.ROOM_SLOTS.is_empty() else 0.6
	Flight.AIR_HOLDS = 0.0
	Flight.SCOOP_FIXED = false
	Flight.FIRST_TANK = 0
	# What has to stay clear, and her floors.
	Place.KEEP_CLEAR = [
		Rect2(-432, -60, 74, 60),        # The workbench
		Rect2(-292, -52, 60, 52),        # The engine
		Rect2(-234, -124, 170, 124),     # The tank and the workshop's valve
		Rect2(-64, -170, 70, 170),       # The ladder up to the wheelhouse
		Rect2(-64, -250, 70, 82),        # The top of that ladder
		Rect2(-64, 0, 70, 170),          # The ladder down into the hold
		Rect2(-156, -260, 72, 92),       # The wheel
		Rect2(-243, -278, 56, 110),      # The left crank, in the wheelhouse
		Rect2(22, -66, 48, 66),          # The Breath Bubble machine
		Rect2(74, -54, 52, 54),          # The winch
		Rect2(242, -110, 56, 110),       # The right crank
		Rect2(288, -58, 62, 58),         # The scoop's handle
		Rect2(100, 98, 34, 69),          # The stores ledger, in the hold
	]
	Place.FLOORS = [
		Vector3(0.0, Ship.DECK_LEFT, Ship.HOLD_HATCH_LEFT),
		Vector3(0.0, Ship.HOLD_HATCH_RIGHT, Ship.DECK_RIGHT),
		Vector3(Ship.UPPER_Y, Ship.UPPER_LEFT, Ship.HATCH_LEFT),
		Vector3(Ship.HOLD_FLOOR, Ship.HOLD.position.x, Ship.HOLD.end.x),
	]
	Place.CABIN_CEILING = Ship.UPPER_Y + Ship.UPPER_THICK
