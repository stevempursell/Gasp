extends Node2D
## The ship. The solid parts and the picture use the same measurements, so you stand on what you see.
## Heat, lift, damage and pipe come from flight.gd. This file shows them.

const T := preload("res://tuning.gd")
const Flight := preload("res://flight.gd")
const Crate := preload("res://crate.gd")
const Winch := preload("res://winch.gd")
const Art := preload("res://art.gd")
const PixelFx := preload("res://effects/pixelfx.gd")
const Pipes := preload("res://pipes.gd")

static var DECK_LEFT := -432.0
static var DECK_RIGHT := 430.0
static var DECK_THICK := 24.0
static var UPPER_Y := -168.0
## The bridge is the upper level. It runs from here to here.
static var UPPER_LEFT := -263.0
static var UPPER_RIGHT := 68.0
static var UPPER_THICK := 14.0
static var HATCH_LEFT := -64.0
static var HATCH_RIGHT := 6.0
static var LADDER_X := -29.0
## The hold: a small room under the deck, to the right of the iron keel. Its hatch is open to the sky, so the
## winch can reach in. You can walk across the grating over it, but crates fall through.
static var HOLD := Rect2(-351, 24, 601, 143)
static var HOLD_FLOOR := 167.0
static var HOLD_HATCH_LEFT := 150.0
static var HOLD_HATCH_RIGHT := 240.0
## The ladder down to the lower rooms comes up through the deck here.
static var DOWN_LEFT := -56.0
static var DOWN_RIGHT := -2.0
## Each ladder: where it is, its top and its bottom. The first goes to the cabin roof, and the second to the hold.
static var LADDERS: Array[Vector3] = [Vector3(LADDER_X, UPPER_Y, 0), Vector3(LADDER_X, 0, HOLD_FLOOR)]
static var HOLD_LADDER := 1
## What bumps into what. Players walk across the grating over the hold, but crates fall through it.
const L_WALL := 1
const L_GRATING := 2
const L_CRATE := 4
const L_PLAYER := 8
const L_BOILER := 16
const L_PLANK := 32
const L_RAIL := 64      # The rails at each end of the deck. They stop you, but cargo still goes over the side.
const L_IN_HOLD := 128   # A player in the hold. Nothing bumps into them there, so they can't get stuck.
static var RAIL_H := 46.0
## How tall the rails at each end of the deck are to you: taller than the painted rail, so you don't stumble over,
## but you can still jump it if you mean to.
const RAIL_TALL := 64.0
## The bow gate: a hinged gangplank that stands up as the bow rail and folds down onto a pier or the wreck's plank.
## How long it is, from its hinge at the deck's end.
static var GATE_LEN := 80.0
## Where its hinge and board are in its picture, as shares of it, and how much flatter it's drawn than painted.
const GATE_HINGE := Vector2(0.054, 0.372)
const GATE_REACH := 0.937
const GATE_SQUASH := 0.75
static var BENCH := Rect2(-432, -60, 74, 60)
static var DECK_AREA := Rect2(-446, -900, 890, 930)
static var LAMPS: Array[Vector2] = [Vector2(-250, -156), Vector2(40, -104), Vector2(-200, 24), Vector2(170, 24)]

# Things you can use, by where you stand.
static var CRANK_LEFT := Vector2(-215, UPPER_Y)
static var CRANK_RIGHT := Vector2(270, 0)
static var WORKBENCH := Vector2(-336, 0)
static var VALVE_WORKSHOP := Vector2(-110, 0)
static var HELM := Vector2(-120, UPPER_Y)
static var WINCH := Vector2(100, 0)
## Where the Breath Bubble machine stands, in the cabin (the middle of its feet).
static var BUBBLE_MACHINE := Vector2(46, 0)
static var SONAR := Vector2(50, UPPER_Y - 38)
## The signal lamp stands on the bridge by the chart desk, at the window where a raft can see it.
static var SIGNAL := Vector2(-20, UPPER_Y - 38)
static var SCOOP_HANDLE := Vector2(318, 0)
static var TANK_AT := Vector2(-170, 0)
static var ENGINE := Vector2(-262, 0)

# The beam the winch runs along.
## The painted gas bags: where each is, how big, and how far along its belly the burner sits.
static var BAGS: Array[Vector2] = [Vector2(-434, -349), Vector2(346, -324)]
static var BAG_SIZE: Array[Vector2] = [Vector2(148, 112), Vector2(238, 128)]
static var BAG_BURNER: Array[float] = [-30.0, -60.0]
## How far above the bag's underside the burner's mouth sits, for a burner hung up inside the netting.
static var BURNER_LIFT: float = 0.0
static var BEAM_Y := -200.0
## The boom at her bow that the scoop hangs from, if she has one: where its picture goes, and where under it the
## pulley's lowest point is, as a fraction of the picture.
static var BOOM := Rect2()
const BOOM_PULLEY := Vector2(0.864, 0.498)
var _boom_pic: Texture2D
static var BEAM_LEFT := 80.0
static var BEAM_END := 560.0
static var HANG_Y := -120.0
const BOILER_SIZE := Art.BOILER_SIZE
static var KEEL := Rect2(-432, 400, 10, 10)
static var PROPELLER_AT := Vector2(-470, 120)

## Where each pipe bursts, and where you stand to mend each part. The boiler's pipe is wherever you laid it.
static var PART_POINT: Dictionary[int, Vector2] = {
	Flight.Part.PIPE_LEFT: Vector2(-420, -96), Flight.Part.PIPE_RIGHT: Vector2(118, -92),
	Flight.Part.PIPE_SCOOP: Vector2(275, 20), Flight.Part.PIPE_WORKSHOP: Vector2(-394, 46),
	Flight.Part.BURNER_LEFT: Vector2(-464, -245), Flight.Part.BURNER_RIGHT: Vector2(286, -205),
	Flight.Part.PROPELLER: Vector2(-288, -58), Flight.Part.SCOOP: Vector2(454, -74),
}
static var PART_STAND: Dictionary[int, Vector2] = {
	Flight.Part.PIPE_LEFT: Vector2(-405, 0), Flight.Part.PIPE_RIGHT: Vector2(118, 0),
	Flight.Part.PIPE_SCOOP: Vector2(275, 0), Flight.Part.PIPE_WORKSHOP: Vector2(-394, 0),
	Flight.Part.BURNER_LEFT: CRANK_LEFT, Flight.Part.BURNER_RIGHT: CRANK_RIGHT,
	Flight.Part.PROPELLER: ENGINE, Flight.Part.SCOOP: SCOOP_HANDLE,
}

static var BALLOON_Y := -478.0

const DARK := Color("231a26")
const IRON := Color("6f6468")
const STEEL := Color("b9aa94")
const WOOD := Color("7c5238")
const WOOD_HI := Color("c08a55")
const COPPER := Color("b36a43")
const PAPER := Color("fff4dc")
const HOT := Color("ffb347")
const HOTTER := Color("ffe9a0")
## Whatever you're using right now turns teal: steering, cranking, a menu open on it, a crate you're carrying.
## At rest, everything has its own colours.
const USE := Color("e6b85c")
const USE_PALE := Color("fff0c8")
## The stores' ledger, on the wall of the hold until the store room's built.
static var LEDGER := Rect2(100, 98, 34, 50)
## Which of PIPE_ROUTES each control works, so the pipe can light up when you're at it.
## Where a painted pipe or hose runs, for ships whose pipes are part of the painting, so it can still light up
## when you stand at its control. Same order as PIPE_ROUTES, and empty where there is nothing to light.
static var TRACE_ROUTES: Array[PackedVector2Array] = []
static var TRACES: Dictionary[String, int] = {"crank_left": 0, "crank_right": 1, "valve": 2, "wheel": 3, "scoop": 4}
## What's at the far end of each of PIPE_ROUTES, for the tag that shows there.
const FEEDS: Array[String] = ["Left balloon", "Right balloon", "Forge", "Propeller", "Tank"]
## How the pipes are drawn: 0 all rigid, 1 the feeds up to the balloons hang as hoses and sway, 2 every pipe is a hose.
static var HOSES: int = 1
## Painted davit posts that hoses and the scoop's chain hang from, so no pipe has to hold anything up. Each is
## where its post stands, how high its arm is, and where the arm's tip is (to the left of the post turns it round).
static var DAVITS: Array[Vector3] = []
## The pipe that's lit because you're at its control, or -1.
var trace: int = -1
## Where the painted name plate hangs, chains and all. No area means this ship has none yet.
static var NAME_PLATE := Rect2(280, 16, 138, 75)
static var NAME := "The Pneuma Horizon"

## The cargo at the start: what it is, then where its bottom edge sits.
static var CARGO_START: Array[Array] = [
	[Crate.Kind.PUMPKIN, Vector2(-180, UPPER_Y)],
	[Crate.Kind.BOTTLES, Vector2(-300, 0)],
	[Crate.Kind.FISH, Vector2(-260, HOLD_FLOOR)],
	[Crate.Kind.BOTTLES, Vector2(-180, HOLD_FLOOR)],
	[Crate.Kind.APPLES, Vector2(200, 0)],
]
## Where the wreck's middle sits once it's alongside, from the middle of the ship.
static var DOCK := Vector2(990, 14)
## The sealed parts of the ship, where you can breathe: the bridge, the machine deck and the hold.
static var INDOORS: Array[Rect2] = [Rect2(-270, -262, 345, 96), Rect2(-440, -170, 515, 172), Rect2(-360, 2, 620, 170)]
## Where you come to after blacking out.
static var WAKE_AT := Vector2(-110, 0)
## Where you stand when a voyage begins.
static var PLAYER_START := Vector2(140, 0)
## Where your safety line is made fast: for the bow side, then for the stern side.
static var LINE_ANCHORS: Array[Vector2] = [Vector2(392, -108), Vector2(-500, UPPER_Y - 50.0)]
## How far along the beam the trolley starts.
static var WINCH_START_X := 230.0
## Where the view rests when nothing is pulling it.
static var VIEW_REST := Vector2(50, -110)

## What this ship has. A small one does without some of it.
static var HAS_UPPER := true	 # A bridge deck above the main one.
static var HAS_HOLD := true	  # A hold below, with a hatch and a ladder.
## Room slots below deck (modules.gd), each the standard size, and what's in them when she's new: {"room", "class"}
## each, or {} for an empty slot. A ship with none takes no rooms. BEST_CLASS is the best she can take.
static var ROOM_SLOTS: Array[Rect2] = []
## The layout of a ship you built yourself (design.gd), or null on one with a fixed shape. Her slots are her rooms.
static var BUILT: RefCounted = null
static var ROOM_START: Array[Dictionary] = []
static var BEST_CLASS := ""
## How many crates' worth she can carry without a cargo hold room: lashed on deck, or in her own small hold.
## A cargo hold room in one of her bays adds its own space (modules.gd).
static var HOLD_SPACE := 4.0
## The fittings on her deck that can be swapped for better ones (modules.gd). The First Gasp has none.
static var FITTINGS: Array[String] = []


## Her fittings as she comes from the yard: class D, every one.
static func start_fittings() -> Dictionary:
	var out: Dictionary = {}
	for k: String in FITTINGS:
		out[k] = "d"
	return out
static var HAS_CRANE := true	 # The beam, trolley and hook.
static var HAS_BENCH := true	 # The forge and its valve.
static var HAS_ENGINE := true	# An engine and propeller drawn by the game, not painted.
static var HAS_REEL := true	  # A scoop you lower on a reel. Without one the scoop is bolted on.
static var BAG_COUNT := 2
## Where the wheel's hub is above the deck, and how big the wheel is.
static var HELM_RISE := 44.0
static var HELM_R := 32.0
## True when the ship's painting already has her wheel in it, so the game draws no wheel of its own on top: only the
## glow when you can use it and a brass marker that travels round its rim as you steer. HELM_SQUASH is how side-on
## the painted wheel is (1 is face-on).
static var HELM_PAINTED := false
static var HELM_SQUASH := 1.0
## True when the painting already has her workbench and anvil. ANVIL_AT is where the painted anvil stands.
static var BENCH_PAINTED := false
static var ANVIL_AT := Vector2.ZERO
## How big the fittings drawn onto the painting are (gauges, valves, the lever, the gramophone), so their pixels
## match the painting's. 1 is the size they are on the Pneuma Horizon.
static var PROP_SCALE := 1.0
## Where the lightning rod's foot and the storm battery stand once they're fitted.
static var ROD_AT := Vector2(99999, 0)
static var BATTERY_AT := Vector2(99999, 0)
## A painted glass tank the game fills with light, if she has one. Empty means the game draws the tank.
static var TANK_GLASS := Rect2()
## A painted heat tank drawn over the hull, for a ship whose hull picture hasn't one (empty if it has), and the
## tank's front (its bands, frame and the glass's shine) drawn over the heat liquid, so the liquid shows only through
## the glass. Both are drawn at TANK_PICTURE_AT, in the ship's units.
static var TANK_PICTURE := ""
static var TANK_FRONT := ""
static var TANK_PICTURE_AT := Rect2()
## Whether the glass is a tall round-ended tank (true) or a square window with eased corners (false).
static var TANK_ROUND := false
## Whether the game draws a post under the wheel, for a ship whose painting has none.
static var HELM_POST := false
## The grappling line you throw by hand when there's no crane.
static var LINE_AT := Vector2.ZERO
## The sinking weight: how far across its drum is, where the chain leaves it, and where her keel is under it.
static var SINKER := Vector3.ZERO
## The foot of the mast, for a ship that has a sail.
static var SAIL := Vector2.ZERO
const SINKER_CHAIN := 330.0
## The pipes the ship is built with: to the left burner, the right burner, the forge, the engine, and from the scoop.
static var PIPE_ROUTES: Array[PackedVector2Array] = [
	PackedVector2Array([Vector2(-170, 34), Vector2(-420, 34), Vector2(-420, -215), Vector2(-464, -240)]),
	PackedVector2Array([Vector2(-170, 34), Vector2(118, 34), Vector2(118, -178), Vector2(286, -178), Vector2(286, -204)]),
	PackedVector2Array([Vector2(-170, 48), Vector2(-394, 48), Vector2(-394, -20)]),
	PackedVector2Array([Vector2(-170, 58), Vector2(-262, 58), Vector2(-262, -10)]),
	PackedVector2Array([Vector2(478.5, -193), Vector2(316, -193), Vector2(316, -8), Vector2(275, 20), Vector2(-150, 20), Vector2(-150, -6)]),
]
## What the air's called where you can breathe aboard her.
static var AIR_NAME := "Cabin air"

var flight: Flight
var lean: float = 0.0
## The trolley and the hook, part way between two physics steps.
var hook_from: Vector2 = Vector2.ZERO
var hook_at: Vector2 = Vector2.ZERO
var home_glow: float = 0.0
## On the title screen she's shown idling: her burners low and her propeller turning slowly.
var idling: bool = false
## The ship's fixed structure, painted. It covers this much of the world.
static var PAINTED_FILE := "res://pictures/ship.png"
## Where her wheel is, in words: "Take the wheel <where>", and "<go> and press E to take it".
static var WHEEL_WHERE := "on the bridge"
## Where the valve on the scoop's pipe stands, on ships with an oxygen tank.
static var SCOOP_VALVE := Vector2(90000, 0)
## Where a boiler can stand on a ship with built-in pipe (the middle of its bottom edge). Empty on a ship with none.
static var BOILER_BERTHS: Array[Vector2] = []
## What's in her stores at the start of a voyage, besides the scrap every ship starts with.
static var START_STORES: Dictionary[String, int] = {}
## The shipwright's board is out, and whether you've everything the next ship needs.
var refit_ready: bool = false
var refit_can: bool = false
static var WHEEL_GO := "Climb up to the wheel on the bridge"
## The picture is 2752 x 1536, and goes in the world at half a unit to each of its pixels.
static var PAINTED_AT := Rect2(-734, -459, 1376, 768)
var _painted: Texture2D = null
static var _props: Dictionary = {}
## What to draw: 0 everything, 1 only the parts that never move (for a picture to paint over), 2 everything but those (the painted picture stands in).
var show: int = 0
## While you're laying pipe: where its end is, and the next piece you'd lay or take up. {"end", "next", "fits", "take"}
var pipe_aim: Dictionary = {}
## The places pipe could start from, while you're choosing one. The one you'd choose is first.
var pipe_starts: Array[Vector2] = []
## Where you are, so a pole can reach the end of the pipe.
var pipe_held_by: Vector2 = Vector2.INF
var at_wheel: bool = false
## Seconds of flashing left on the signal lamp. The game sets it when you signal a raft.
var signalling: float = 0.0
var winch: Winch
## What the player would grab, or is holding: {"at", "size", "turn"}. Then what the hook would pick up.
var lit: Dictionary = {}
var is_held: bool = false
var hook_lit: Dictionary = {}
## What you're using now, such as "wheel", "bench" or "stores", or "". It's drawn in teal.
var using: String = ""
## The piece of pipe whose valve you're using, if it's one of those.
var using_piece: Pipes.Piece = null
## The outline of something you're about to put down: {"rect", "fits"}, or empty.
var outline: Dictionary = {}

var _t: float = 0.0
var _swing: float = 0.0
var _swing_v: float = 0.0
var _sway: float = 0.0
var _sway_v: float = 0.0
var _flow: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _prop_turn: float = 0.0
var _wheel_turn: float = 0.0
var _glow: GradientTexture2D
var _lights: Node2D
var _bag_glow: Node2D
## The parts of the painting nearest the viewer (near rail, hull, near ropes), drawn again over whoever is on deck.
static var FRONT_FILE: String = ""
## The front layer has the openings onto the rooms painted into it (see art/blender), so it's drawn whole.
static var FRONT_OPEN := false
var _front: Node2D
var _front_pic: Texture2D = null
var _front_from: String = ""
var _bag_glow_mat: ShaderMaterial
const BAG_GLOW_CODE := """
shader_type canvas_item;
render_mode blend_add;
uniform vec2 at_a; uniform vec2 at_b; uniform float power_a; uniform float power_b;
uniform vec2 size; uniform float reach;
float lit(vec2 uv, vec2 at, float power) {
	vec2 d = (uv - at) * size;
	float above = smoothstep(6.0, -14.0, d.y);
	return power * above * exp(-dot(d * vec2(1.0, 0.8), d * vec2(1.0, 0.8)) / (reach * reach));
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float g = lit(UV, at_a, power_a) + lit(UV, at_b, power_b);
	COLOR = vec4(vec3(1.0, 0.6, 0.26) * (0.35 + t.rgb), clamp(g, 0.0, 1.0) * t.a);
}
"""
var _marks: Node2D
var _boiler_shape: CollisionShape2D
var _bow_rail: CollisionShape2D
var _gate_pic: Texture2D
## Whether the bow gate should be down, and how far down it is, from 0 standing to 1 flat.
var gate_down: bool = false
var gate: float = 0.0
var _room_walls: Array[CollisionShape2D] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rebuild()
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([Color(1, 0.86, 0.55, 0.75), Color(1, 0.66, 0.3, 0.25), Color(1, 0.5, 0.2, 0.0)])
	_glow = GradientTexture2D.new()
	_glow.gradient = grad
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 256
	_glow.height = 256
	_lights = Node2D.new()
	_lights.z_index = 8
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = mat
	_lights.draw.connect(_draw_lights)
	add_child(_lights)
	_front = Node2D.new()
	_front.z_index = 7
	_front.draw.connect(_draw_front)
	add_child(_front)
	# The burner's firelight on the underside of the balloon: the painting drawn again, lit only near the flame.
	_bag_glow = Node2D.new()
	_bag_glow.z_index = 7
	var glow_shader: Shader = Shader.new()
	glow_shader.code = BAG_GLOW_CODE
	_bag_glow_mat = ShaderMaterial.new()
	_bag_glow_mat.shader = glow_shader
	_bag_glow.material = _bag_glow_mat
	_bag_glow.draw.connect(_draw_bag_glow)
	add_child(_bag_glow)
	# In front of everything on the ship, so it's never hidden.
	_marks = Node2D.new()
	_marks.z_index = 9
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


## Builds everything solid for the ship that's fitted now. Call it again after fitting a different one.
func rebuild() -> void:
	for b: StaticBody2D in _solids:
		b.queue_free()
	_solids.clear()
	_room_walls.clear()
	_painted = null
	_build_view()
	if BUILT != null:
		_build_floors()
	elif HAS_HOLD:
		_solid(Rect2(DECK_LEFT - 14, 0, DOWN_LEFT - DECK_LEFT + 14, DECK_THICK), L_WALL)
		if HOLD_HATCH_LEFT > DOWN_RIGHT:
			_solid(Rect2(DOWN_RIGHT, 0, HOLD_HATCH_LEFT - DOWN_RIGHT, DECK_THICK), L_WALL)
		# Cargo rests on the ladder well's cover. The fore hatch is the one you drop things through.
		_solid(Rect2(DOWN_LEFT - 2, 0, DOWN_RIGHT - DOWN_LEFT + 4, 8), L_PLANK | L_GRATING)
		_solid(Rect2(HOLD_HATCH_RIGHT, 0, DECK_RIGHT - HOLD_HATCH_RIGHT, DECK_THICK), L_WALL)
		_solid(Rect2(HOLD.position.x - 12, DECK_THICK - 4, 12, HOLD.size.y + 18), L_WALL)
		_solid(Rect2(HOLD.end.x, DECK_THICK - 4, 12, HOLD.size.y + 18), L_WALL)
		_solid(Rect2(HOLD.position.x - 12, HOLD_FLOOR, HOLD.size.x + 24, 14), L_WALL)
		if HOLD_HATCH_RIGHT > HOLD_HATCH_LEFT:
			_solid(Rect2(HOLD_HATCH_LEFT - 2, 0, HOLD_HATCH_RIGHT - HOLD_HATCH_LEFT + 4, 8), L_PLANK)
	else:
		_solid(Rect2(DECK_LEFT - 14, 0, DECK_RIGHT - DECK_LEFT + 14, DECK_THICK), L_WALL)
	if HAS_UPPER:
		_solid(Rect2(DECK_LEFT - 14, UPPER_Y, 14, -UPPER_Y), 1)
		_solid(Rect2(UPPER_LEFT, UPPER_Y, HATCH_LEFT - UPPER_LEFT, UPPER_THICK), 1)
		_solid(Rect2(HATCH_LEFT, UPPER_Y, HATCH_RIGHT - HATCH_LEFT, UPPER_THICK), 2)
		_solid(Rect2(HATCH_RIGHT, UPPER_Y, UPPER_RIGHT - HATCH_RIGHT, UPPER_THICK), 1)
		_solid(Rect2(UPPER_LEFT - 12, UPPER_Y - 150, 12, 150), 1)
		_solid(Rect2(UPPER_RIGHT, UPPER_Y - 150, 12, 150), 1)
	if HAS_BENCH and BUILT == null:
		_solid(BENCH, 1)
	# The rails at the stern and the bow. The bow one is the gate, and it's open while it's down.
	_solid(Rect2(DECK_LEFT - 14.0, -RAIL_TALL, 14.0, RAIL_TALL), L_RAIL)
	_bow_rail = _solid(Rect2(DECK_RIGHT - 8.0, -RAIL_TALL, 12.0, RAIL_TALL), L_RAIL)
	_bow_rail.disabled = gate > 0.5
	# You can walk in front of the boiler, but it stops crates.
	_boiler_shape = _solid(Rect2(Vector2.ZERO, BOILER_SIZE), 16)
	_boiler_shape.disabled = true
	# The store room's walls keep crates in, but you walk straight through them.
	for i: int in 2:
		var wall: CollisionShape2D = _solid(Rect2(Vector2.ZERO, Vector2(10, T.ROOM_SIZE.y)), L_BOILER)
		wall.disabled = true
		_room_walls.append(wall)
	queue_redraw()


## A built ship is drawn from her layout, behind the crew, with her near rope and balloons in front of them.
const View := preload("res://ship_view.gd")
var _view: Node2D


func _build_view() -> void:
	if _view != null:
		_view.queue_free()
		_view = null
	if BUILT == null:
		return
	const Built := preload("res://marks/built.gd")
	_view = View.new()
	_view.ship = BUILT
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_view.scale = Vector2.ONE * Built.SCALE
	_view.position = Vector2(Built.shift(), 0)
	_view.z_index = -1
	_view.front_z = 8
	_view.inboard = _draw_inboard
	add_child(_view)
	_view.rebuild()


## Her deck, every room's floor and every roof, each with a gap that only a ladder goes through, and walls where a
## stretch of rooms below deck ends.
func _build_floors() -> void:
	const Built := preload("res://marks/built.gd")
	for line: int in range(Built.Design.HIGHEST, Built.Design.DEEPEST + 2):
		var y: float = line * Built.ROOM.y
		var holes: Array[float] = []
		for l: Vector3 in LADDERS:
			if absf(l.y - y) < 1.0:
				holes.append(l.x)
		holes.sort()
		for run: Vector2 in Built.runs(line):
			var from: float = run.x - (14.0 if line == 0 else 0.0)
			for x: float in holes:
				if x > run.x and x < run.y:
					_solid(Rect2(from, y, x - 17.0 - from, DECK_THICK), L_WALL)
					# Cargo rests on the cover over a ladder. Above deck it's only a grating, so you climb up through it.
					_solid(Rect2(x - 19.0, y, 38, 8), L_GRATING if line < 0 else L_PLANK | L_GRATING)
					from = x + 17.0
			_solid(Rect2(from, y, run.y - from, DECK_THICK), L_WALL)
			if line > 0:
				for x: float in [run.x - 8.0, run.y - 4.0]:
					_solid(Rect2(x, y - Built.ROOM.y + DECK_THICK, 12, Built.ROOM.y - DECK_THICK), L_WALL)


## Where you stand to read the stores' board.
func stores_floor() -> float:
	if BUILT != null:
		return ceilf(stores_spot().end.y / 100.0) * 100.0
	return stores_spot().end.y if flight.room_built else HOLD_FLOOR


## Whether a ladder goes down below deck.
static func goes_below(which: int) -> bool:
	return which >= 0 and LADDERS[which].z > 0.0 if BUILT != null else HOLD_LADDER >= 0 and which == HOLD_LADDER


var _solids: Array[StaticBody2D] = []


func _solid(r: Rect2, layer: int) -> CollisionShape2D:
	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var mat: PhysicsMaterial = PhysicsMaterial.new()
	mat.friction = 1.0
	body.physics_material_override = mat
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	body.position = r.get_center()
	body.add_child(shape)
	add_child(body)
	_solids.append(body)
	return shape


## Makes what's been built solid to crates. The boiler stops them, and the store room's walls keep them in.
func refresh_built() -> void:
	_boiler_shape.set_deferred("disabled", not flight.boiler_built)
	if flight.boiler_built:
		(_boiler_shape.get_parent() as Node2D).position = boiler_box().get_center()
	for i: int in 2:
		_room_walls[i].set_deferred("disabled", not flight.room_built)
		if flight.room_built:
			var r: Rect2 = room_box()
			(_room_walls[i].get_parent() as Node2D).position = Vector2(r.position.x + 5.0 if i == 0 else r.end.x - 5.0, r.get_center().y)


func boiler_box() -> Rect2:
	return Rect2(flight.boiler_at - Vector2(BOILER_SIZE.x * 0.5, BOILER_SIZE.y), BOILER_SIZE)


func room_box() -> Rect2:
	return Rect2(flight.room_at - Vector2(T.ROOM_SIZE.x * 0.5, T.ROOM_SIZE.y), T.ROOM_SIZE)


## On the ship, above it, or in the hold.
## A wreck lashed alongside: its deck and the plank across count as aboard.
static var extra_deck: Rect2 = Rect2()
## The rooms you can go down into on her, and the ladder down to them. The ladder's in LADDERS too while she's alongside.
static var extra_hold: Rect2 = Rect2()
static var extra_ladder: Vector3 = Vector3.ZERO
## On a deep wreck, the ladders from each of her decks down to the next.
static var extra_ladders: Array[Vector3] = []


## Opens the way below on a wreck, or shuts it again with no rect.
static func open_below(rooms: Rect2 = Rect2(), ladder: Vector3 = Vector3.ZERO, deeper: Array[Vector3] = []) -> void:
	if extra_hold.has_area():
		LADDERS.erase(extra_ladder)
		for l: Vector3 in extra_ladders:
			LADDERS.erase(l)
	extra_hold = rooms
	extra_ladder = ladder
	extra_ladders = deeper.duplicate()
	if rooms.has_area():
		LADDERS.append(ladder)
		LADDERS.append_array(deeper)


## Whether something's down inside the wreck alongside.
static func in_wreck(p: Vector2) -> bool:
	return extra_hold.has_area() and p.y > 14.0 and extra_hold.grow(14.0).has_point(p)


static func aboard(p: Vector2) -> bool:
	return DECK_AREA.has_point(p) or HOLD.grow(14.0).has_point(p) or extra_deck.has_point(p) or in_wreck(p)


## On your own ship: her decks or her rooms, but not a wreck, an island or a pier alongside.
static func on_her(p: Vector2) -> bool:
	return p.x < DECK_RIGHT and not in_wreck(p) and (DECK_AREA.has_point(p) or HOLD.grow(14.0).has_point(p))


static func in_hold(p: Vector2) -> bool:
	return p.y > 14.0 and HOLD.grow(14.0).has_point(p) or in_wreck(p)


## You can't tie a crate over the top of the ladder, so the way up can't be blocked for good.
static func over_hatch(x: float, half: float, floor_y: float) -> bool:
	return floor_y < -100.0 and x + half > HATCH_LEFT - 4.0 and x - half < HATCH_RIGHT + 4.0


# --- Where things are ---

## Where you stand to reach something. You reach anything above the cabin roof from the roof, and the rest from
## the deck.
static func stand_for(at: Vector2) -> Vector2:
	var from_roof: bool = at.y < UPPER_Y and at.x > UPPER_LEFT and at.x < UPPER_RIGHT
	return Vector2(clampf(at.x, DECK_LEFT + 20.0, DECK_RIGHT - 30.0), UPPER_Y if from_roof else 0.0)


## Where the stores' ledger is: in the store room once it's built, or on the wall of the hold.
func stores_spot() -> Rect2:
	if flight.room_built:
		return Rect2(flight.room_at + Vector2(-20, -50), Vector2(40, 50))
	# With a cargo hold below deck, the stores board hangs in it.
	for i: int in mini(ROOM_SLOTS.size(), flight.rooms.size()):
		if String(flight.rooms[i].get("room", "")) == "cargo":
			return Rect2(ROOM_SLOTS[i].position + Vector2(16, 28 if BUILT != null else LEDGER.position.y - ROOM_SLOTS[i].position.y), LEDGER.size)
	return LEDGER


func part_point(part: int) -> Vector2:
	if part == Flight.Part.PIPE_BOILER:
		var p: Pipes.Piece = flight.broken_pipe()
		return (Pipes.at(p.a) + Pipes.at(p.b)) * 0.5 if p != null else flight.boiler_at
	return PART_POINT[part]


func part_stand(part: int) -> Vector2:
	if part == Flight.Part.PIPE_BOILER:
		return stand_for(part_point(part))
	return PART_STAND[part]


func _process(dt: float) -> void:
	signalling = maxf(0.0, signalling - dt)
	# A better balloon, propeller or plating fitted shows on the ship you build.
	if flight != null and not View.fitted.recursive_equal(flight.fittings, 1):
		View.fitted = flight.fittings.duplicate()
		if _view != null:
			_view.rebuild()
	_t += dt
	if _view != null and _view.inboard_layer != null:
		_view.inboard_layer.queue_redraw()
	var was: float = gate
	gate = move_toward(gate, 1.0 if gate_down else 0.0, dt / 0.9)
	if (was > 0.5) != (gate > 0.5) and _bow_rail != null:
		_bow_rail.set_deferred("disabled", gate > 0.5)
	# Lamps and balloons try to hang straight, but take a moment to catch up.
	var h: float = minf(dt, 0.05) / 4.0
	for i: int in 4:
		_swing_v += ((-lean - _swing) * 30.0 - _swing_v * 1.3 - flight.lean_v * 2.0) * h
		_swing += _swing_v * h
		_sway_v += ((-lean - _sway) * 5.0 - _sway_v * 1.5) * h
		_sway += _sway_v * h
	_flow[0] += flight.flow_left * dt * 9.0
	_flow[1] += flight.flow_right * dt * 9.0
	_flow[2] += flight.flow_workshop * dt * 14.0
	_flow[3] += flight.flow_scoop * dt * 10.0
	_flow[4] += flight.flow_propeller * dt * 40.0
	_flow[5] += minf(30.0, flight.flow_boiler * 12.0) * dt
	var power: float = flight.set_speed * flight.propeller_power * (T.BROKEN_PROPELLER if flight.broken(Flight.Part.PROPELLER) else 1.0)
	_prop_turn += (0.18 if idling else power) * dt * 22.0
	_wheel_turn = lerpf(_wheel_turn, flight.set_speed * 2.6, 1.0 - exp(-12.0 * dt))
	queue_redraw()
	_lights.queue_redraw()
	_bag_glow.queue_redraw()
	_front.queue_redraw()
	_marks.queue_redraw()


func tank_size() -> Vector2:
	return T.TANKS[flight.tank_kind]["size"]


func tank_top() -> Vector2:
	return TANK_AT + Vector2(0, -tank_size().y)


## Where the scoop is, in the ship's frame.
func scoop_point() -> Vector2:
	return flight.scoop_offset().rotated(-lean)


func _lamp_end(i: int) -> Vector2:
	var a: float = _swing * (1.0 + 0.1 * float(i)) + sin(_t * 1.3 + float(i)) * 0.03
	return LAMPS[i] + Vector2(0, 30).rotated(a)


func _light(at: Vector2, r: float, color: Color) -> void:
	_lights.draw_texture_rect(_glow, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, color)


func _draw_front() -> void:
	if _front_from != FRONT_FILE:
		_front_from = FRONT_FILE
		_front_pic = load(FRONT_FILE) if FRONT_FILE != "" and ResourceLoader.exists(FRONT_FILE) else null
	if _front_pic != null and _painted != null and not ROOM_SLOTS.is_empty() and not FRONT_OPEN:
		# The rooms below deck show through a window cut in her side, so you can see yourself walk through them.
		var hole: Rect2 = Rect2(ROOM_SLOTS[0].position, Vector2(ROOM_SLOTS[-1].end.x - ROOM_SLOTS[0].position.x, ROOM_SLOTS[0].size.y))
		var k: Vector2 = _front_pic.get_size() / PAINTED_AT.size
		for r: Rect2 in [Rect2(PAINTED_AT.position, Vector2(PAINTED_AT.size.x, hole.position.y - PAINTED_AT.position.y)),
				Rect2(PAINTED_AT.position.x, hole.end.y, PAINTED_AT.size.x, PAINTED_AT.end.y - hole.end.y),
				Rect2(PAINTED_AT.position.x, hole.position.y, hole.position.x - PAINTED_AT.position.x, hole.size.y),
				Rect2(hole.end.x, hole.position.y, PAINTED_AT.end.x - hole.end.x, hole.size.y)]:
			_front.draw_texture_rect_region(_front_pic, r, Rect2((r.position - PAINTED_AT.position) * k, r.size * k))
	elif _front_pic != null and _painted != null:
		_front.draw_texture_rect(_front_pic, PAINTED_AT, false)
	elif _painted != null:
		# No front layer painted for this ship, so at least each balloon goes over its burner's flame and pipe end.
		for i: int in BAG_COUNT:
			var ring: PackedVector2Array = PackedVector2Array()
			var uvs: PackedVector2Array = PackedVector2Array()
			for j: int in 40:
				var a: float = TAU * float(j) / 40.0
				var p: Vector2 = BAGS[i] + Vector2(cos(a) * BAG_SIZE[i].x, sin(a) * BAG_SIZE[i].y) * 0.96
				ring.append(p)
				uvs.append((p - PAINTED_AT.position) / PAINTED_AT.size)
			_front.draw_polygon(ring, PackedColorArray([Color.WHITE]), uvs, _painted)


func _burner_at(s: float) -> Vector2:
	var i: int = 0 if s < 0.0 else 1
	return BAGS[i] + Vector2(BAG_BURNER[i], BAG_SIZE[i].y * 0.9 - BURNER_LIFT)


func _draw_bag_glow() -> void:
	if _painted == null or flight == null:
		return
	var dark: float = 1.0 + flight.in_storm() * 0.6
	for s: float in ([-1.0] if BAG_COUNT == 1 else [-1.0, 1.0]) as Array[float]:
		var flame: float = clampf((flight.flow_left if s < 0.0 else flight.flow_right) / T.BURNER_SPEED, 0.0, 1.0)
		if idling:
			flame = maxf(flame, 0.35)
		var flicker: float = 1.0 + 0.07 * sin(_t * 11.0 + s) + 0.05 * sin(_t * 23.0 + s * 2.0)
		var key: String = "a" if s < 0.0 else "b"
		_bag_glow_mat.set_shader_parameter("at_" + key, (_burner_at(s) - PAINTED_AT.position) / PAINTED_AT.size)
		_bag_glow_mat.set_shader_parameter("power_" + key, (0.28 + 0.6 * flame) * flicker * dark)
	if BAG_COUNT == 1:
		_bag_glow_mat.set_shader_parameter("power_b", 0.0)
	_bag_glow_mat.set_shader_parameter("size", PAINTED_AT.size)
	_bag_glow_mat.set_shader_parameter("reach", 105.0)
	_bag_glow.draw_texture_rect(_painted, PAINTED_AT, false)


func _draw_lights() -> void:
	var dark_boost: float = 1.0 + flight.in_storm() * 0.9
	_room_lights(dark_boost)
	for i: int in LAMPS.size():
		var r: float = (150.0 if i == 0 else 110.0) * (1.0 + 0.8 * home_glow) * (1.0 + sin(_t * 9.0 + float(i) * 4.0) * 0.02)
		_light(_lamp_end(i), r, Color(1, 1, 1, (0.35 + 0.2 * home_glow) * dark_boost))
	var full: float = flight.tank / flight.tank_holds()
	if full > 0.02:
		# A glass tank glows from its liquid; the game's drawn tank from partway up.
		var glow_at: Vector2 = TANK_AT + Vector2(0, -tank_size().y * (0.1 + 0.4 * full))
		if TANK_GLASS.has_area():
			glow_at = Vector2(TANK_GLASS.get_center().x, TANK_GLASS.end.y - TANK_GLASS.size.y * minf(full, 1.0) * 0.5)
		# A tall glass tank holds so much liquid that a full glow would wash its orange out to pale yellow.
		_light(glow_at, 90.0 + 120.0 * full, Color(1, 0.8, 0.6, (0.3 + 0.35 * full) * dark_boost * (0.35 if TANK_ROUND else 1.0)))
	for s: float in ([-1.0] if BAG_COUNT == 1 else [-1.0, 1.0]) as Array[float]:
		var heat: float = fullness(s)
		# A painted ship's balloon is lit from its burner by the bag glow instead, and this big soft light
		# only washed over her deck.
		if _painted == null:
			_light(_balloon_at(s) + Vector2(0, 70), 130.0, Color(1, 0.8, 0.6, heat * heat * 0.5))
		var flame: float = clampf((flight.flow_left if s < 0.0 else flight.flow_right) / T.BURNER_SPEED, 0.0, 1.0)
		if idling:
			flame = maxf(flame, 0.35)
		var burner: Vector2 = Vector2(s * T.BALLOON_X, BEAM_Y - 24.0)
		if _painted != null:
			burner = _burner_at(s)
			# Just a little firelight round the flame, so it doesn't flare white over the painting.
			_light(burner, 24.0 + 30.0 * flame, Color(1, 0.7, 0.4, 0.12 + 0.25 * flame))
		else:
			_light(burner, 60.0 + 70.0 * flame, Color(1, 0.8, 0.5, 0.3 + 0.6 * flame))
	if flight.flow_scoop > 0.05:
		_light(scoop_point(), 130.0 + 14.0 * flight.flow_scoop, Color(1, 0.8, 0.5, 0.75 + 0.1 * sin(_t * 13.0)))
	for p: int in flight.leaks.size():
		if flight.leaks[p] > 0.02:
			_light(part_point(p), 110.0, Color(1, 0.75, 0.45, 0.7 + 0.2 * sin(_t * 19.0)))
	if flight.flow_workshop > 0.01:
		_light(BENCH.get_center(), 130.0, Color(1, 0.7, 0.5, 0.8 + 0.2 * sin(_t * 17.0)))
	# The string of fairy lights and the boiler's glow were placed for the old drawn ship. A painted ship has her
	# own lit windows, and on her these hung off both ends of the hull and washed the deck orange.
	if flight.warmth > 0.01 and _painted == null:
		_light(flight.boiler_at + Vector2(0, -35), 250.0, Color(1, 0.85, 0.6, home_glow * (0.85 + 0.08 * sin(_t * 5.0))))
		for i: int in 14:
			_light(_fairy_light(i), 26.0, Color(1, 0.9, 0.7, home_glow * (0.7 + 0.3 * sin(_t * 2.0 + float(i)))))


## Teal while you're using this, and its own colour the rest of the time.
func _trim(key: String, own: Color) -> Color:
	return USE if using == key else own


func _box(r: Rect2, col: Color, edge: float = 2.0) -> void:
	draw_rect(r.grow(edge), DARK)
	draw_rect(r, col)


func _beam(a: Vector2, b: Vector2, col: Color, w: float, edge: float = 3.0) -> void:
	draw_line(a, b, DARK, w + edge)
	draw_line(a, b, col, w)


func _planks(r: Rect2, col: Color, gap: float, line: Color) -> void:
	draw_rect(r, col)
	var x: float = r.position.x + gap
	var i: int = 0
	while x < r.end.x:
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), line, 1.5)
		if i % 3 == 0:
			draw_rect(Rect2(x - gap, r.position.y, gap, r.size.y), Color(1, 1, 1, 0.04))
		x += gap
		i += 1


func _draw() -> void:
	if show == 1:
		_draw_hull()
		_draw_cabin()
		_draw_rungs(LADDERS[0])
		_box(Rect2(-171, UPPER_Y, 6, -UPPER_Y), WOOD)
		_draw_back_rail()
		_draw_crane()
		_draw_solid_wood()
		_draw_gap()
		return
	if not ResourceLoader.exists(PAINTED_FILE):
		for s: float in [-1.0, 1.0]:
			for k: float in [0.35, 1.0]:
				var foot: Vector2 = Vector2(s * (500.0 if k > 0.5 else 130.0), BEAM_Y if k < 0.5 else (UPPER_Y if s < 0.0 else -4.0))
				_beam(_balloon_at(s) + Vector2(s * 120.0 * (k - 0.6), 90.0).rotated(_sway * 0.5), foot, Color("a88a66"), 1.4, 2.0)
	if HAS_ENGINE:
		_draw_propeller()
	if _painted == null and ResourceLoader.exists(PAINTED_FILE):
		_painted = load(PAINTED_FILE)
	if _painted != null:
		draw_texture_rect(_painted, PAINTED_AT, false)
		if not ROOM_SLOTS.is_empty():
			_draw_rooms()
		elif HAS_HOLD:
			_draw_hold_light()
	else:
		_draw_hull()
		_draw_cabin()
		_draw_rungs(LADDERS[0])
		_box(Rect2(-171, UPPER_Y, 6, -UPPER_Y), WOOD)
		_draw_back_rail()
		_draw_crane()
	if flight.room_built:
		_draw_room(room_box())
	_draw_pipes()
	_draw_laid()
	var sides: Array[float] = [-1.0, 1.0]
	if BAG_COUNT == 1:
		sides = [-1.0]
	for s: float in sides:
		if _painted != null:
			_draw_bag(s)
		else:
			_draw_burner(s)
			_draw_balloon(s)
	_draw_tank()
	if HAS_ENGINE:
		_draw_engine()
	if flight.boiler_built:
		if flight.boiler_at.y > 60.0:
			# Down in the hold it stands in a cleared bay, so it reads against the clutter.
			var bay: Rect2 = boiler_box().grow_individual(8, 6, 8, 0)
			draw_rect(bay, Color("5a4638", 0.94))
			draw_rect(Rect2(bay.position, Vector2(bay.size.x, 10)), Color("f2c079", 0.22))
			draw_rect(bay, Color("6a4a32"), false, 2.0)
		Art.draw_boiler(self, flight.boiler_at, 0.0, flight.warmth > 0.05, flight.warmth, _t)
		_draw_boiler_door()
	if BUILT != null:
		pass
	elif _painted != null:
		# The decks and the cabin's end wall go over the pipes and the tank, as the drawn ones did.
		for r: Rect2 in [Rect2(UPPER_LEFT - 12, UPPER_Y - 2, UPPER_RIGHT - UPPER_LEFT + 24, UPPER_THICK + 6), Rect2(DECK_LEFT - 16, -2, DECK_RIGHT - DECK_LEFT + 40, DECK_THICK + 4)]:
			if r.position.y > -2000.0:
				_draw_painted_part(r)
	else:
		_draw_solid_wood()
	if not ROOM_SLOTS.is_empty():
		_draw_room_hatch()
	if HAS_HOLD and (ROOM_SLOTS.is_empty() or HOLD_HATCH_RIGHT > HOLD_HATCH_LEFT + 1.0):
		_draw_hold_hatch()
	if HAS_UPPER:
		_draw_name_plate()
	_draw_hook()
	if _painted == null:
		_draw_gap()
	if Flight.HAS_SINKER:
		_draw_sinker()
	if Flight.HAS_SAIL:
		_draw_sail()
	if HAS_REEL:
		_draw_scoop()
	else:
		_draw_fixed_scoop()
	if HAS_BENCH:
		_draw_bench()
	_draw_helm()
	if HAS_CRANE:
		_draw_winch()
	else:
		_draw_line_coil()
	_draw_refit()
	_draw_storm_kit()
	_fitting(SCOOP_VALVE, 20.0)
	_draw_scoop_valve()
	_fitting_done()
	_draw_berths()
	_draw_bubble_machine()
	_fitting(SONAR, 16.0)
	_draw_sonar()
	_fitting_done()
	_fitting(SIGNAL, 12.0)
	_draw_signal()
	_fitting_done()
	_draw_great_lamp()
	if HAS_HOLD and _painted != null and flight != null and not flight.room_built:
		# The stores ledger hangs on the hold's wall, by the hammock.
		_draw_ledger(stores_spot())
	_fitting(CRANK_LEFT, 20.0)
	_draw_crank(CRANK_LEFT, flight.set_left, flight.left)
	_fitting_done()
	if BAG_COUNT > 1:
		_draw_crank(CRANK_RIGHT, flight.set_right, flight.right)
	if HAS_BENCH:
		_fitting(VALVE_WORKSHOP, 16.0)
		_draw_valve(VALVE_WORKSHOP, flight.workshop_amount)
		_fitting_done()
	if HAS_REEL:
		_draw_scoop_handle()
	_draw_damage()
	if _view == null or _view.inboard_layer == null:
		_draw_gate(self)
	for i: int in LAMPS.size():
		var p: Vector2 = _lamp_end(i)
		draw_line(LAMPS[i], p, DARK, 2.5)
		draw_circle(p, 10.0, DARK)
		draw_circle(p, 7.5, Color("b99b62").lerp(Color("ffdf8f"), 0.4 + 0.6 * home_glow))
		draw_circle(p, 4.0, Color("fff8e0"))
		var up: Vector2 = (LAMPS[i] - p).normalized()
		draw_line(p + up * 9.0 - up.orthogonal() * 8.0, p + up * 9.0 + up.orthogonal() * 8.0, DARK, 4.0)


## The bow gate, swinging on its hinge at the deck's end: upright it's the bow rail, flat it's the way across.
func _draw_gate(on: CanvasItem) -> void:
	if _gate_pic == null:
		_gate_pic = load("res://pictures/props/bow_gate.png")
	var size: Vector2 = _gate_pic.get_size()
	var wide: float = GATE_LEN / GATE_REACH
	var tall: float = wide * size.y / size.x * GATE_SQUASH
	# It eases down and lands with a little bounce.
	var k: float = 1.0 - pow(1.0 - gate, 3.0)
	on.draw_set_transform(Vector2(DECK_RIGHT - 4.0, 0.0), lerpf(-PI * 0.5, 0.0, k), Vector2.ONE)
	on.draw_texture_rect(_gate_pic, Rect2(-GATE_HINGE.x * wide, -GATE_HINGE.y * tall, wide, tall), false)
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## What stands inside her bulwark: the bow gate on its hinge and the post of the scoop's boom, both fixed to her deck
## so her near rail runs in front of them.
func _draw_inboard(on: CanvasItem) -> void:
	if BOOM.size != Vector2.ZERO:
		if _boom_pic == null:
			_boom_pic = load("res://pictures/props/bow_boom.png")
		on.draw_texture_rect(_boom_pic, BOOM, false)
	_draw_gate(on)


## A point on the boom, as a fraction of its picture.
func _on_boom(f: Vector2) -> Vector2:
	return BOOM.position + BOOM.size * f


## The scoop's hose on a ship with a boom: in through a brass fitting in her bow wall, up the post, along under the
## arm, and down from near the tip to the top of the scoop, hanging beside the chain that takes the weight.
func _boom_hose(end: Vector2, across: Vector2, belly: float) -> PackedVector2Array:
	var into: Vector2 = Vector2(_on_boom(Vector2(0.31, 0.0)).x, _hull_top(_on_boom(Vector2(0.31, 0.0)).x) + 12.0)
	var pts: PackedVector2Array = PackedVector2Array([into, _on_boom(Vector2(0.33, 0.52)), _on_boom(Vector2(0.38, 0.40))])
	for k: int in range(1, 6):
		pts.append(_on_boom(Vector2(0.38, 0.40)).lerp(_on_boom(Vector2(0.78, 0.29)), float(k) / 5.0))
	var tip: Vector2 = pts[-1]
	for k: int in range(1, 15):
		var q: float = float(k) / 14.0
		pts.append(tip.lerp(end, q) + across * (belly + 5.0) * sin(PI * q))
	return pts


## Brass bands holding the hose under the boom's arm, and the fitting where it goes in through her bow wall.
func _draw_boom_clips() -> void:
	const BRASS := Color("c9a04a")
	for f: float in [0.25, 0.6, 0.95]:
		var at: Vector2 = _on_boom(Vector2(0.38, 0.40)).lerp(_on_boom(Vector2(0.78, 0.29)), f)
		var up: Vector2 = (_on_boom(Vector2(0.78, 0.29)) - _on_boom(Vector2(0.38, 0.40))).normalized().orthogonal()
		draw_line(at - up * 6.0, at + up * 6.0, DARK, 4.5)
		draw_line(at - up * 5.0, at + up * 5.0, BRASS, 2.2)
	var into: Vector2 = Vector2(_on_boom(Vector2(0.31, 0.0)).x, _hull_top(_on_boom(Vector2(0.31, 0.0)).x) + 12.0)
	draw_circle(into, 8.0, DARK)
	draw_circle(into, 6.5, BRASS)
	draw_circle(into, 3.5, BRASS.darkened(0.45))


## How high her hull's top edge is at x on the ship you build, in the ship's own measure.
func _hull_top(x: float) -> float:
	if _view == null:
		return 0.0
	return _view.sheer((x - _view.position.x) / _view.scale.x) * _view.scale.y


## Where the scoop's line comes off the boom's pulley, or off the crane beam if she has no boom.
func scoop_top(base: Vector2) -> Vector2:
	if BOOM.size != Vector2.ZERO:
		return BOOM.position + BOOM.size * BOOM_PULLEY
	return Vector2(base.x + 4.0, BEAM_Y)


## Hot gas in the air. The scoop, leaks, the vent, the propeller and the balloons all use this, so it always
## looks like the same stuff. Pass where it starts and where it ends up.
## A soft round puff: solid in the middle, fading to nothing at the edge. Smoke, gas and soot are all drawn with it.
static var _soft_puff: GradientTexture2D


static func soft_puff() -> GradientTexture2D:
	if _soft_puff == null:
		var g: Gradient = Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		_soft_puff = GradientTexture2D.new()
		_soft_puff.gradient = g
		_soft_puff.fill = GradientTexture2D.FILL_RADIAL
		_soft_puff.fill_from = Vector2(0.5, 0.5)
		_soft_puff.fill_to = Vector2(1.0, 0.5)
		_soft_puff.width = 64
		_soft_puff.height = 64
	return _soft_puff


func _puff(p: Vector2, r: float, col: Color) -> void:
	draw_texture_rect(soft_puff(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


func _gas(from: Vector2, to: Vector2, amount: float, spread: float, size: float = 7.0, hurry: float = 1.2, seed_by: float = 0.0) -> void:
	if amount < 0.004:
		return
	# Lots of soft, overlapping wisps, so it reads as a plume of vapour. It's bright where it comes out, and
	# cools and thins as it spreads.
	var puffs: int = clampi(int(ceilf(amount * 16.0)), 0, 34)
	var across: Vector2 = (to - from).normalized().orthogonal()
	for k: int in puffs:
		var q: float = fmod(_t * hurry * (0.8 + 0.4 * fmod(float(k) * 0.37, 1.0)) + float(k) / float(puffs) + seed_by, 1.0)
		var side: float = sin(float(k) * 2.4 + seed_by * 9.0) * spread * q + sin(_t * 3.0 + float(k) * 1.7) * 7.0 * q
		var p: Vector2 = from.lerp(to, q * q * 0.35 + q * 0.65) + across * side
		var r: float = size * (0.8 + q * 2.4)
		var fade: float = (1.0 - q) * minf(1.0, q * 8.0)
		_puff(p, r, Color(HOT.lerp(Color("b5563a"), q), fade * 0.30))
		if q < 0.4:
			_puff(p, r * 0.55, Color(HOTTER, (1.0 - q / 0.4) * 0.5))


func _fairy_light(i: int) -> Vector2:
	var k: float = fmod(float(i), 7.0) / 6.0
	var from: float = -250.0 if i < 7 else 10.0
	return Vector2(from + k * 240.0, BEAM_Y + 14.0 + sin(k * PI) * 26.0)


# --- Balloons and burners: they swell and glow with heat, and sag without it ---

func fullness(s: float) -> float:
	return clampf((flight.left if s < 0.0 else flight.right) / (T.BALLOON_FULL * 0.86), 0.0, 1.1)


func _balloon_at(s: float) -> Vector2:
	if _painted != null:
		return BAGS[0 if s < 0.0 else 1] + Vector2(0, sin(_t * 0.8 + s) * 2.0)
	var middle: Vector2 = Vector2(0, BALLOON_Y).rotated(_sway * 0.35)
	return middle + Vector2(s * T.BALLOON_X, (1.0 - fullness(s)) * 34.0 + sin(_t * 0.8 + s) * 4.0)


## A painted gas bag: it glows warm as it fills with heat and goes grey and dull as it cools.
func _draw_bag(s: float) -> void:
	var i: int = 0 if s < 0.0 else 1
	var heat: float = clampf(fullness(s), 0.0, 1.0)
	var at: Vector2 = BAGS[i]
	var size: Vector2 = BAG_SIZE[i]
	for k: int in 3:
		var ring: PackedVector2Array = PackedVector2Array()
		var by: float = 1.0 - 0.22 * float(k)
		for j: int in 28:
			var a: float = TAU * float(j) / 28.0
			ring.append(at + Vector2(cos(a) * size.x, sin(a) * size.y + size.y * 0.12 * float(k)) * by)
		draw_colored_polygon(ring, Color(1.0, 0.5, 0.15, 0.11 * heat * (1.0 + 0.1 * sin(_t * 3.0 + s))))
		if k == 0:
			draw_colored_polygon(ring, Color(0.12, 0.16, 0.3, 0.3 * (1.0 - heat)))
	# The burner under it: a small flame that roars while heat goes up.
	var flow: float = flight.flow_left if s < 0.0 else flight.flow_right
	var under: Vector2 = at + Vector2(BAG_BURNER[i], size.y * 0.93 - BURNER_LIFT)
	if flight.broken(Flight.Part.BURNER_LEFT if s < 0.0 else Flight.Part.BURNER_RIGHT):
		var waste: float = flight.waste_left if s < 0.0 else flight.waste_right
		_gas(under, under + Vector2(-150, 60), clampf(waste * 1.2, 0.0, 2.0), 40.0, 11.0, 1.8, 0.2)
		_gas(under, under + Vector2(150, 60), clampf(waste * 1.2, 0.0, 2.0), 40.0, 11.0, 1.8, 0.7)
		flow *= 0.5 + 0.5 * sin(_t * 31.0)
	if (flight.left if s < 0.0 else flight.right) >= 0.3 or flow > 0.01:
		var tall: float = 12.0 + 40.0 * clampf(flow / T.BURNER_SPEED, 0.0, 1.0) + 4.0 * sin(_t * 23.0 + s)
		_flame(under + Vector2(0, 10), tall + 12.0, s)
	if flow < -0.05:
		_gas(under + Vector2(0, -40), under + Vector2(0, 20), -flow * 0.2, 12.0, 6.0, 1.6)


## A burner's flame, standing on "base", taller as more heat goes up.
func _flame(base: Vector2, tall: float, s: float) -> void:
	if _painted == null:
		for k: int in 3:
			var w: float = 13.0 - 4.0 * float(k)
			var t: float = tall * (1.0 - 0.28 * float(k))
			draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(w, 0), base + Vector2(sin(_t * 17.0 + s) * 3.0, -t)]), [Color("d9622f"), HOT, HOTTER][k])
		return
	# Pixel fire: three tongues, licks coming off them and embers (ported from Sprite Fusion's fire effect).
	PixelFx.fire(self, base, tall, _t, 1 if s > 0.0 else 0, 1.5)


func _draw_burner(s: float) -> void:
	var at: Vector2 = Vector2(s * T.BALLOON_X, BEAM_Y - 6.0)
	var broken: bool = flight.broken(Flight.Part.BURNER_LEFT if s < 0.0 else Flight.Part.BURNER_RIGHT)
	var flow: float = flight.flow_left if s < 0.0 else flight.flow_right
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-24, -14), at + Vector2(24, -14), at + Vector2(13, 6), at + Vector2(-13, 6)]), DARK)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-20, -12), at + Vector2(20, -12), at + Vector2(10, 3), at + Vector2(-10, 3)]), IRON)
	if broken:
		# It coughs out flames and sooty gas that never reach the balloon.
		var waste: float = flight.waste_left if s < 0.0 else flight.waste_right
		_gas(at + Vector2(-20, -8), at + Vector2(-150, -70), clampf(waste * 1.2, 0.0, 2.0), 40.0, 11.0, 1.8, 0.2)
		_gas(at + Vector2(20, -8), at + Vector2(150, -70), clampf(waste * 1.2, 0.0, 2.0), 40.0, 11.0, 1.8, 0.7)
		flow *= 0.5 + 0.5 * sin(_t * 31.0)
	# A small flame keeps going. It roars when heat goes up, and the gas comes back down when it drains.
	var tall: float = 14.0 + 46.0 * clampf(flow / T.BURNER_SPEED, 0.0, 1.0) + 4.0 * sin(_t * 23.0 + s)
	if (flight.left if s < 0.0 else flight.right) < 0.3 and flow <= 0.01:
		return
	_flame(at + Vector2(0, -12), tall + 10.0, s)
	if flow < -0.05:
		_gas(at + Vector2(0, -60), at + Vector2(0, -4), -flow * 0.2, 12.0, 6.0, 1.6)


func _balloon_point(t: float, across: float, heat: float) -> Vector2:
	# t goes from the bottom (0) to the top (PI). A cold balloon is thin, with a droopy skirt.
	var r: float = 128.0
	var width: float = lerpf(0.42, 1.18, heat) * sin(t)
	width += (1.0 - heat) * 0.2 * sin(t * 2.0) * -1.0
	var y: float = cos(t) * lerpf(0.92, 1.0, heat)
	var ripple: float = (1.0 - heat) * 0.05 * sin(t * 9.0 + _t * 2.2)
	width = maxf(width + ripple * sin(t), 0.14 * sin(t))
	return Vector2(width * across, y) * r


func _draw_balloon(s: float) -> void:
	var heat: float = minf(1.0, fullness(s))
	var at: Vector2 = _balloon_at(s)
	_beam(Vector2(s * T.BALLOON_X, BEAM_Y), at + Vector2(0, 118).rotated(_sway * 0.4), COPPER, 5.0)
	draw_set_transform(at, _sway * 0.4, Vector2.ONE)
	var edge: PackedVector2Array = PackedVector2Array()
	for j: int in 25:
		edge.append(_balloon_point(PI * float(j) / 24.0, 1.0, heat))
	for j: int in range(1, 25):
		edge.append(_balloon_point(PI * float(24 - j) / 24.0, -1.0, heat))
	for k: int in 6:
		var a: float = -1.0 + float(k) / 3.0
		var b: float = a + 1.0 / 3.0
		var panel: PackedVector2Array = PackedVector2Array()
		for j: int in 17:
			panel.append(_balloon_point(PI * float(j) / 16.0, a, heat))
		for j: int in range(1, 16):
			panel.append(_balloon_point(PI * float(16 - j) / 16.0, b, heat))
		var col: Color = Color("b8553d") if k % 2 == 0 else Color("e0ad6a")
		col = col.darkened(0.34 - 0.06 * float(k)).lerp(Color("6f6a7a"), (1.0 - heat) * 0.45)
		# A strip of triangles, because a nearly empty panel is too thin to draw as one shape.
		var strip: PackedVector2Array = PackedVector2Array()
		var order: PackedInt32Array = PackedInt32Array()
		for j: int in 17:
			strip.append(_balloon_point(PI * float(j) / 16.0, a, heat))
			strip.append(_balloon_point(PI * float(j) / 16.0, b, heat))
			if j > 0:
				order.append_array(PackedInt32Array([j * 2 - 2, j * 2 - 1, j * 2, j * 2 - 1, j * 2 + 1, j * 2]))
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, strip, PackedColorArray([col]))
		draw_polyline(panel, Color(0.2, 0.1, 0.16, 0.5), 1.5)
	draw_polyline(edge, DARK, 4.0)
	if heat < 0.6:
		for k: int in 3:
			var y: float = 10.0 + 24.0 * float(k)
			var w: float = 26.0 * (1.0 - heat)
			draw_arc(Vector2(0, y - 20.0), w, 0.5, PI - 0.5, 10, Color(0.15, 0.08, 0.14, 0.6), 2.5)
	draw_rect(Rect2(20 * s - 14, 30, 28, 24), Color("d9c49a"))
	for k: int in 3:
		var x: float = 20.0 * s - 10.0 + 10.0 * float(k)
		draw_line(Vector2(x, 27), Vector2(x, 33), DARK, 2.0)
		draw_line(Vector2(x, 51), Vector2(x, 57), DARK, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Heat drifting off as it cools. There's more of it up high, where the air's colder.
	var cooling: float = flight.cooling_left if s < 0.0 else flight.cooling_right
	var top: Vector2 = at + Vector2(0, -118).rotated(_sway * 0.4)
	var up: Vector2 = Vector2.UP.rotated(-lean)
	_gas(top, top + up * (40.0 + 160.0 * cooling), cooling * 2.0, 34.0, 5.0, 0.5, s)


# --- The hull, the propeller and the engine ---

func _draw_hull() -> void:
	var hull: PackedVector2Array = PackedVector2Array([
		Vector2(-534, 22), Vector2(520, 22), Vector2(505, 62), Vector2(440, 138),
		Vector2(340, 172), Vector2(-390, 172), Vector2(-480, 132), Vector2(-528, 70)])
	draw_colored_polygon(hull, Color("5f4150"))
	for k: int in 3:
		var y: float = 58.0 + float(k) * 38.0
		draw_line(Vector2(-520 + k * 34, y), Vector2(500 - k * 42, y), Color("46303f"), 2.0)
	for p: Rect2 in [Rect2(-506, 62, 54, 34), Rect2(-440, 112, 44, 30), Rect2(360, 124, 34, 24)]:
		_box(p, Color("8a7468"), 1.5)
		for c: Vector2 in [p.position, Vector2(p.end.x, p.position.y), p.end, Vector2(p.position.x, p.end.y)]:
			draw_circle(c.lerp(p.get_center(), 0.2), 1.8, DARK)
	var edge: PackedVector2Array = hull.duplicate()
	edge.append(hull[0])
	draw_polyline(edge, DARK, 4.0)
	_draw_hold()
	# The iron keel under the middle of the deck. Pipe has to go around it.
	_box(KEEL, Color("4d5563"), 3.0)
	for k: int in 6:
		for y: float in [KEEL.position.y + 9.0, KEEL.end.y - 9.0]:
			draw_circle(Vector2(KEEL.position.x + 18.0 + 33.0 * float(k), y), 2.6, DARK)
	draw_line(KEEL.position + Vector2(6, 4), Vector2(KEEL.end.x - 6, KEEL.position.y + 4), Color("6d7686"), 3.0)


func _draw_hold() -> void:
	var wall: Color = Color("3a2f3c").lerp(Color("5a3c36"), home_glow)
	_box(HOLD.grow(6.0), WOOD.darkened(0.15), 3.0)
	_planks(HOLD, wall, 25.0, wall.darkened(0.3))
	# Daylight comes down through the hatch.
	draw_colored_polygon(PackedVector2Array([
		Vector2(HOLD_HATCH_LEFT, HOLD.position.y), Vector2(HOLD_HATCH_RIGHT, HOLD.position.y),
		Vector2(HOLD_HATCH_RIGHT + 24, HOLD.end.y), Vector2(HOLD_HATCH_LEFT - 8, HOLD.end.y)]), Color(1, 0.94, 0.8, 0.13))
	# A net on the wall, and a floor you can see.
	for k: int in 3:
		var x: float = 352.0 + 14.0 * float(k)
		draw_line(Vector2(x, 34), Vector2(x - 14.0, 66), Color("a3814d", 0.5), 1.5)
		draw_line(Vector2(x - 14.0, 34), Vector2(x, 66), Color("a3814d", 0.5), 1.5)
	draw_line(Vector2(HOLD.position.x, HOLD_FLOOR), Vector2(HOLD.end.x, HOLD_FLOOR), WOOD_HI, 4.0)
	_draw_rungs(LADDERS[HOLD_LADDER])
	if not flight.room_built:
		_draw_ledger(LEDGER)


## The stores' ledger: a board with a list pinned to it. Use it to see what's in the stores.
## The ship's name on a painted plate. Each mark has her own name on the same plate.
func _draw_name_plate() -> void:
	var plate: Texture2D = _prop("plate")
	if plate == null or not NAME_PLATE.has_area():
		return
	draw_texture_rect(plate, NAME_PLATE, false)
	var font: Font = ThemeDB.fallback_font
	var words: PackedStringArray = NAME.split(" ")
	var lines: Array[String] = [NAME]
	if words.size() > 2:
		lines = [" ".join(words.slice(0, words.size() - 1)), words[words.size() - 1]]
	var fs: int = 15
	var lh: float = font.get_height(fs) - 3.0
	var y: float = NAME_PLATE.position.y + NAME_PLATE.size.y * 0.59 - lh * float(lines.size()) * 0.5 + font.get_ascent(fs)
	for line: String in lines:
		var w: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x: float = NAME_PLATE.get_center().x - w * 0.5
		draw_string(font, Vector2(x + 1.0, y + 1.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("2a1a14", 0.8))
		draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f3dfb0"))
		y += lh


func _draw_ledger(r: Rect2) -> void:
	var board: Texture2D = _prop("ledger")
	if board != null:
		# The painted stores board, a little bigger than the spot it hangs on so it reads from across the hold.
		var h: float = r.size.y * 1.5
		var w: float = h * board.get_width() / board.get_height()
		draw_texture_rect(board, Rect2(r.get_center().x - w * 0.5, r.position.y - 6.0, w, h), false)
		return
	draw_rect(r.grow(3.0), DARK)
	draw_rect(r, _trim("stores", WOOD_HI))
	var page: Rect2 = r.grow(-5.0)
	draw_rect(page, PAPER)
	var y: float = page.position.y + 8.0
	while y < page.end.y - 4.0:
		draw_line(Vector2(page.position.x + 4.0, y), Vector2(page.end.x - 4.0, y), Color(DARK, 0.45), 2.0)
		y += 8.0
	draw_circle(Vector2(r.get_center().x, r.position.y + 2.0), 4.0, DARK)


## The hatch, with an open grating over it. You can walk on it, and see and drop things through it.
## The rooms below deck, each in its slot with its own picture, and the ladder down into them.
var _room_pictures: Dictionary = {}


func _room_picture(path: String) -> Texture2D:
	if not _room_pictures.has(path):
		_room_pictures[path] = load(path) if ResourceLoader.exists(path) else null
	return _room_pictures[path]


## Which part of a room picture shows in a bay: a bay a different shape from the picture shows the middle of
## it, so it's never stretched, and a wider bay keeps the floor and loses a little of the ceiling.
static func _shown_part(size: Vector2, r: Rect2) -> Rect2:
	var want: float = r.size.x / r.size.y
	if size.x / size.y > want + 0.01:
		return Rect2((size.x - size.y * want) * 0.5, 0.0, size.y * want, size.y)
	if size.x / size.y < want - 0.01:
		return Rect2(0.0, size.y - size.x / want, size.x, size.x / want)
	return Rect2(Vector2.ZERO, size)


## The lanterns and fires painted in her rooms give off a little light, and the fires flicker.
func _room_lights(dark_boost: float) -> void:
	const RoomLights := preload("res://room_lights.gd")
	for i: int in ROOM_SLOTS.size():
		var m: Dictionary = flight.rooms[i] if i < flight.rooms.size() else {}
		if m.is_empty():
			continue
		var spots: Array = RoomLights.SPOTS.get("%s_%s" % [m["room"], m["class"]], [])
		if spots.is_empty():
			continue
		var r: Rect2 = ROOM_SLOTS[i]
		var src: Rect2 = _shown_part(RoomLights.SIZE, r)
		var k: Vector2 = r.size / src.size
		for j: int in spots.size():
			var at: Vector2 = r.position + (Vector2(spots[j][0]) - src.position) * k
			if not r.grow(-2.0).has_point(at):
				continue
			if spots[j][1] == "fire":
				var flick: float = PixelFx.flick(_t + float(i * 3 + j))
				_light(at, 70.0 * k.x * (0.9 + 0.15 * flick), Color(1, 0.6, 0.3, 0.42 * flick * dark_boost))
			else:
				var sway: float = 0.92 + 0.08 * sin(_t * 2.3 + float(i * 5 + j))
				_light(at, 38.0 * k.x, Color(1, 0.82, 0.55, 0.3 * sway * dark_boost))


func _draw_rooms() -> void:
	const Modules := preload("res://modules.gd")
	for i: int in ROOM_SLOTS.size():
		var r: Rect2 = ROOM_SLOTS[i]
		var m: Dictionary = flight.rooms[i] if flight != null and i < flight.rooms.size() else {}
		var pic: Texture2D = _room_picture(Modules.EMPTY_PICTURE if m.is_empty() else Modules.picture(String(m["room"]), String(m["class"])))
		if pic != null:
			# A built ship's rooms are drawn with the rest of her, so only what moves in them is drawn here.
			# A bay a different shape from the picture shows the middle of it, so it's never stretched.
			var src: Rect2 = _shown_part(pic.get_size(), r)
			if BUILT == null:
				draw_texture_rect_region(pic, r, src)
			if not m.is_empty() and String(m["room"]) == "tank" and flight != null:
				var glasses: Dictionary = Modules.ROOMS["tank"]["glass"][Modules.class_index(String(m["class"]))]
				for kind: String in glasses:
					var px: Rect2 = glasses[kind]
					var holds: float = flight.ember_holds() if kind == "ember" else flight.foul_holds()
					var have: float = flight.ember if kind == "ember" else flight.foul
					# From the picture's pixels to the bay, through the part of the picture that shows.
					var k: Vector2 = r.size / src.size
					var g: Rect2 = Rect2(r.position + (px.position - src.position) * k, px.size * k)
					_draw_gas_level(kind, g, clampf(have / holds, 0.0, 1.0) if holds > 0.0 else 0.0)
		else:
			draw_rect(r, Color("3a2c26"))
	if BUILT == null:
		_draw_rungs(LADDERS[HOLD_LADDER])


## The opening in the deck where the ladder goes down.
func _draw_room_hatch() -> void:
	var wide: float = DOWN_RIGHT - DOWN_LEFT
	draw_rect(Rect2(DOWN_LEFT - 3, -2, wide + 6, 9), DARK)
	draw_rect(Rect2(DOWN_LEFT, 0, wide, 6), Color("2a201e"))
	draw_rect(Rect2(DOWN_LEFT, 1, wide, 4), Color(1.0, 0.75, 0.4, 0.18 + 0.15 * home_glow))
	for x: float in [DOWN_LEFT - 2.0, DOWN_RIGHT + 2.0]:
		_beam(Vector2(x, 4), Vector2(x, -22), WOOD_HI, 3.0)
	_beam(Vector2(DOWN_LEFT - 2, -18), Vector2(DOWN_RIGHT + 2, -18), WOOD_HI.lightened(0.15), 2.5)


func _draw_hold_hatch() -> void:
	if _painted != null:
		# An iron grating let into the fore deck, with the hold's light coming up through it.
		var wide: float = HOLD_HATCH_RIGHT - HOLD_HATCH_LEFT
		draw_rect(Rect2(HOLD_HATCH_LEFT - 2, -1, wide + 4, 8), DARK)
		draw_rect(Rect2(HOLD_HATCH_LEFT, 0, wide, 6), Color("3a2c2a"))
		draw_rect(Rect2(HOLD_HATCH_LEFT, 1, wide, 4), Color(1.0, 0.75, 0.4, 0.25 + 0.2 * home_glow))
		var bar: float = HOLD_HATCH_LEFT + 3.0
		while bar < HOLD_HATCH_RIGHT - 3.0:
			draw_rect(Rect2(bar, 0, 4, 6), Color("6a5a58"))
			bar += 9.0
		draw_line(Vector2(HOLD_HATCH_LEFT, 0.5), Vector2(HOLD_HATCH_RIGHT, 0.5), Color("8a7468"), 1.0)
		return
	draw_rect(Rect2(HOLD_HATCH_LEFT, -2, HOLD_HATCH_RIGHT - HOLD_HATCH_LEFT, DECK_THICK + 4), Color("241b28"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(HOLD_HATCH_LEFT, 0), Vector2(HOLD_HATCH_RIGHT, 0), Vector2(HOLD_HATCH_RIGHT, DECK_THICK + 2),
		Vector2(HOLD_HATCH_LEFT, DECK_THICK + 2)]), Color(1, 0.94, 0.8, 0.13))
	for x: float in [LADDERS[HOLD_LADDER].x - 13.0, LADDERS[HOLD_LADDER].x + 13.0]:
		_beam(Vector2(x, DECK_THICK + 4), Vector2(x, -30), WOOD_HI, 4.0)
	_beam(Vector2(LADDERS[HOLD_LADDER].x - 13, -14), Vector2(LADDERS[HOLD_LADDER].x + 13, -14), WOOD_HI.lightened(0.15), 3.0)
	draw_rect(Rect2(HOLD_HATCH_LEFT, 0, HOLD_HATCH_RIGHT - HOLD_HATCH_LEFT, 5).grow(1.0), Color(DARK, 0.6))
	var x: float = HOLD_HATCH_LEFT + 4.0
	while x < HOLD_HATCH_RIGHT - 4.0:
		draw_rect(Rect2(x, 0, 5, 5), WOOD_HI.darkened(0.15))
		x += 12.0
	draw_line(Vector2(HOLD_HATCH_LEFT, 1), Vector2(HOLD_HATCH_RIGHT, 1), WOOD_HI, 2.0)


func _draw_rungs(l: Vector3) -> void:
	for x: float in [l.x - 13.0, l.x + 13.0]:
		_beam(Vector2(x, l.z), Vector2(x, l.y - 34), WOOD_HI, 4.0)
	var y: float = l.z - 12.0
	while y > l.y - 30.0:
		_beam(Vector2(l.x - 13, y), Vector2(l.x + 13, y), WOOD_HI.lightened(0.15), 3.0)
		y -= 18.0


func _draw_propeller() -> void:
	var p: Vector2 = PROPELLER_AT
	var power: float = flight.flow_propeller / flight.propeller_use()   # More than 1 when it's broken.
	var way: float = -signf(flight.set_speed)
	_gas(p + Vector2(way * 12.0, 0), p + Vector2(way * (60.0 + 130.0 * power), 0), power * 1.3, 34.0, 6.0, 1.7, 0.3)
	_beam(Vector2(-520, p.y), p, IRON, 8.0)
	var broken: bool = flight.broken(Flight.Part.PROPELLER)
	var painted: Texture2D = _prop("propeller")
	if painted != null:
		# The painted propeller, seen nearly edge-on from the side of the ship, turning about its hub.
		var r: float = 64.0
		draw_set_transform_matrix(Transform2D(Vector2(0.3, 0.0), Vector2(0.0, 1.0), p) * Transform2D(_prop_turn, Vector2.ZERO))
		draw_texture_rect(painted, Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(0.7, 0.62, 0.6) if broken else Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	for k: int in 3:
		var a: float = _prop_turn + TAU * float(k) / 3.0
		var tip: float = cos(a) * 62.0
		if broken and k == 1:
			tip *= 0.4
		var w: float = 5.0 + 6.0 * absf(sin(a))
		_beam(p, p + Vector2(0, tip), WOOD_HI if sin(a) > 0.0 else WOOD, w, 4.0)
	draw_circle(p, 11.0, DARK)
	draw_circle(p, 8.0, Color("c9a25a"))


func _draw_engine() -> void:
	var painted: Texture2D = _prop("engine")
	if painted != null:
		draw_texture_rect(painted, Rect2(ENGINE.x - 21.0, -54.0, 42.0, 54.0), false)
		# Two bolts on the flywheel go round with the propeller, so you can see it turning.
		var hub: Vector2 = ENGINE + Vector2(0.0, -31.0)
		for k: int in 2:
			var d: Vector2 = Vector2.from_angle(_prop_turn + PI * float(k))
			draw_circle(hub + d * 9.5, 2.2, DARK)
			draw_circle(hub + d * 9.5, 1.3, Color("f0d08a"))
		return
	var r: Rect2 = Rect2(ENGINE.x - 30, -52, 60, 52)
	_box(r, Color("5f5148"))
	var c: Vector2 = ENGINE + Vector2(0, -28)
	draw_circle(c, 19.0, DARK)
	draw_circle(c, 15.5, Color("c9a25a"))
	for k: int in 6:
		var d: Vector2 = Vector2.from_angle(_prop_turn + TAU * float(k) / 6.0)
		draw_line(c + d * 6.0, c + d * 15.0, DARK, 3.5)
	draw_circle(c, 4.0, DARK)


# --- The sinking weight: a great iron bob on a chain, off a drum on deck ---

func _draw_sinker() -> void:
	var from: Vector2 = Vector2(SINKER.x, SINKER.y)
	var keel: Vector2 = Vector2(SINKER.x, SINKER.z + 4.0)
	# Wound in, it hangs snug under her keel. Let out, it swings a little and always hangs straight down.
	var out: float = 10.0 + SINKER_CHAIN * flight.sinker
	var swing: float = -lean + (sin(_t * 0.9) * 0.02 - clampf(flight.speed * 0.012, -0.12, 0.12)) * flight.sinker
	var ring: Vector2 = keel + Vector2(0, out).rotated(swing)
	for run: Array in [[from, keel], [keel, ring]]:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var way: Vector2 = (b - a).normalized()
		var links: int = maxi(1, int(a.distance_to(b) / 7.0))
		for k: int in links + 1:
			var at: Vector2 = a.lerp(b, float(k) / float(links))
			draw_line(at - way * 3.6, at + way * 3.6, DARK, 6.0 if k % 2 == 0 else 4.4)
			draw_line(at - way * 2.4, at + way * 2.4, Color("8a6a5c") if k % 2 == 0 else Color("6a4d44"), 3.2 if k % 2 == 0 else 1.8)
	draw_set_transform(ring, swing, Vector2.ONE)
	draw_texture_rect(preload("res://pictures/props/sinker_bob.png"), Rect2(-20.0, -5.0, 40.0, 73.0), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- The sail: it's rolled up under the yard in her painting, and drops down over that when you let it out ---

const SAIL_CLOTH := preload("res://pictures/props/sail_cloth.png")
const SAIL_SIZE := Vector2(88.0, 98.0)
const SAIL_HANGS := 138.0        # How far up the mast its top edge is.

func _draw_sail() -> void:
	if flight == null or flight.sail < 0.03:
		return
	var out: float = smoothstep(0.0, 1.0, flight.sail)
	var top: Vector2 = SAIL + Vector2(-SAIL_SIZE.x * 0.5, -SAIL_HANGS)
	# It fills the way the wind blows, and flaps a bit when there isn't any.
	var full: float = clampf(flight.wind / 8.0, -1.0, 1.0)
	const ROWS := 9
	var last_left: Vector2
	var last_right: Vector2
	for k: int in ROWS + 1:
		var down: float = float(k) / float(ROWS)
		var belly: float = sin(down * PI * 0.8) * 17.0 * full + sin(_t * 5.0 + down * 5.0) * down * lerpf(3.0, 1.2, absf(full))
		var y: float = top.y + SAIL_SIZE.y * down * out * (1.0 - 0.07 * absf(full))
		var a: Vector2 = Vector2(top.x + belly, y)
		var b: Vector2 = Vector2(top.x + SAIL_SIZE.x + belly, y)
		if k > 0:
			var before: float = float(k - 1) / float(ROWS)
			var light: float = 1.0 - 0.13 * absf(full) * sin(down * PI)
			var tint: Color = Color(light, light, light)
			draw_polygon(PackedVector2Array([last_left, last_right, b, a]), PackedColorArray([tint, tint, tint, tint]),
				PackedVector2Array([Vector2(0, before), Vector2(1, before), Vector2(1, down), Vector2(0, down)]), SAIL_CLOTH)
		last_left = a
		last_right = b


# --- The scoop: a wide mouth on a hose ---

func _draw_scoop() -> void:
	var base: Vector2 = Flight.SCOOP_ANCHOR
	var end: Vector2 = scoop_point()
	var out: float = flight.scoop_out
	var down: Vector2 = Vector2.DOWN.rotated(-lean)
	if out < 0.03:
		end = base + down * 14.0
	# The bell hangs on a chain from the crane beam, so nothing stiff holds it up.
	var top: Vector2 = scoop_top(base)
	var hang: Vector2 = end + Vector2(0, -8.0).rotated(-lean)
	# Chain and hose are lashed together, so one curve serves both: it bellies out with the wind of the ship's own
	# speed and sways a little, most in the middle.
	var across: Vector2 = (hang - top).normalized().orthogonal()
	var long: float = top.distance_to(hang)
	var belly: float = (sin(_t * 1.3) * 2.5 + sin(_t * 2.9) * 1.0 + clampf(flight.speed * 0.05, -9.0, 9.0) + flight.rough * sin(_t * 7.0) * 5.0) * long / 300.0
	var links: int = maxi(2, int(long / 7.0))
	var line: PackedVector2Array = PackedVector2Array()
	for k: int in links + 1:
		var q: float = float(k) / float(links)
		line.append(top.lerp(hang, q) + across * belly * sin(PI * q))
	draw_polyline(line, Color(DARK, 0.9), 1.6)
	for k: int in links + 1:
		draw_circle(line[k], 2.4, DARK)
		draw_circle(line[k], 1.3, Color("8c8478") if k % 2 == 0 else Color("5e574f"))
	var hose: PackedVector2Array = PackedVector2Array()
	if BOOM.size != Vector2.ZERO:
		hose = _boom_hose(end, across, belly)
	else:
		for k: int in 25:
			var q: float = float(k) / 24.0
			hose.append(top.lerp(end, q) + across * (belly * sin(PI * q) + 4.5 * (1.0 - q)))
		# Lashings hold the hose to the chain.
		for k: int in range(3, 24, 4):
			draw_line(hose[k] - across * 1.0, hose[k] - across * 6.0, Color("d8c9a0"), 2.0)
	_draw_pipe(hose, _flow[3], flight.flow_scoop, out > 0.02, -1.0, true)
	if BOOM.size != Vector2.ZERO:
		_draw_boom_clips()
	var ok: bool = not flight.broken(Flight.Part.SCOOP)
	var big: float = 1.35 if flight.warmth > 0.0 and flight.near_scoop else 1.0
	var wide: float = lerpf(20.0, 46.0, minf(1.0, out * 2.0)) * big
	if flight.scoop_shut:
		wide = 15.0
	draw_set_transform(end, -lean, Vector2.ONE)
	var mouth: PackedVector2Array = PackedVector2Array([
		Vector2(-10, -6), Vector2(10, -6), Vector2(wide, 40), Vector2(-wide, 40)])
	if not ok:
		mouth = PackedVector2Array([Vector2(-10, -6), Vector2(10, -6), Vector2(wide * 0.4, 18), Vector2(wide * 0.9, 34), Vector2(-wide, 24)])
	var edge: PackedVector2Array = mouth.duplicate()
	edge.append(mouth[0])
	var bell: Texture2D = _scoop()
	if ok and bell != null:
		draw_texture_rect(bell, Rect2(-wide, -10.0, wide * 2.0, 52.0), false, Color(1.25, 1.12, 0.95) if big > 1.0 else Color.WHITE)
	else:
		draw_colored_polygon(mouth, Color("e0a45a") if big > 1.0 else Color("b5813f"))
		draw_polyline(edge, DARK, 4.0)
		if ok:
			for k: int in 3:
				draw_line(Vector2(0, 2), Vector2((float(k) - 1.0) * wide * 0.6, 38), DARK, 2.0)
	if flight.scoop_shut:
		# Shut tight, with a big cross so you can tell from far away.
		for s: float in [-1.0, 1.0]:
			draw_line(Vector2(-20 * s, 46), Vector2(20 * s, 86), DARK, 13.0)
			draw_line(Vector2(-20 * s, 46), Vector2(20 * s, 86), PAPER, 7.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_scoop_handle() -> void:
	var c: Vector2 = SCOOP_HANDLE + Vector2(0, -34)
	if _prop("valve") != null:
		draw_line(SCOOP_HANDLE, c, DARK, 7.0)
		draw_line(SCOOP_HANDLE, c, Color("6f5a4c"), 4.0)
		if _trim("scoop", DARK) != DARK:
			draw_arc(c, 19.0, 0.0, TAU, 24, USE, 4.0)
		_spin_prop(_prop("valve"), c, 17.0, flight.scoop_out * 14.0, Color(1.0, 0.86, 0.5))
		return
	_box(Rect2(SCOOP_HANDLE.x - 17, -18, 34, 18), IRON)
	draw_line(c, Vector2(SCOOP_HANDLE.x, 24), DARK, 5.0)
	draw_circle(c, 18.0, DARK)
	draw_circle(c, 14.5, _trim("scoop", COPPER.lightened(0.15)))
	draw_circle(c, 10.0, COPPER)
	for k: int in 2:
		draw_arc(c, 4.0 + 3.0 * float(k), 0.0, TAU, 16, DARK, 1.5)
	var arm: Vector2 = Vector2(22, 0).rotated(flight.scoop_out * 14.0)
	_beam(c, c + arm, STEEL, 4.0)
	draw_circle(c + arm, 5.5, Color("d4453c"))


# --- The tank: everything comes in and goes out from here ---

func _draw_tank() -> void:
	if TANK_GLASS.has_area():
		_draw_glass_tank()
		return
	var size: Vector2 = tank_size()
	var full: float = clampf(flight.tank / flight.tank_holds(), 0.0, 1.0)
	draw_tank(self, TANK_AT, size, full, _t)
	# The vent on top. It only opens when there's no room left.
	var top: Vector2 = TANK_AT + Vector2(0, -size.y)
	var venting: bool = flight.flow_vent > 0.02
	_box(Rect2(top + Vector2(22, -12), Vector2(12, 12)), IRON, 1.5)
	_beam(top + Vector2(20, -14), top + Vector2(38, -14 if not venting else -26), COPPER, 4.0)
	if venting:
		var up: Vector2 = Vector2.UP.rotated(-lean)
		_gas(top + Vector2(28, -18), top + Vector2(28, -18) + up * 190.0, clampf(flight.flow_vent * 0.5, 0.5, 2.0), 40.0, 9.0, 1.5)


## The painted tank's glass, filled from the bottom with glowing heat.
## A level in a tank room's sight glass, g in the ship's units: ember gas glows rose and sparks, foul air is a murky
## green that drifts.
func _draw_gas_level(kind: String, g: Rect2, full: float) -> void:
	if full > 0.01:
		var low: Color = Color("d0455e") if kind == "ember" else Color("5f8a3a")
		var high: Color = Color("ffd0b8") if kind == "ember" else Color("c4ec7c")
		if kind == "ember" and flight.boost > 0.05:
			high = high.lerp(Color("fff0c0"), 0.5 + 0.5 * sin(_t * 14.0))
		var top: float = g.end.y - g.size.y * full
		var slosh: float = sin(_t * (1.9 if kind == "ember" else 0.9)) * 0.6 - lean * 8.0
		var glass: PackedVector2Array = _capsule(g, g.size.x * 0.45)
		var level: PackedVector2Array = PackedVector2Array([Vector2(g.position.x - 1, top - slosh), Vector2(g.end.x + 1, top + slosh), Vector2(g.end.x + 1, g.end.y + 1), Vector2(g.position.x - 1, g.end.y + 1)])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(glass, level):
			if part.size() < 3:
				continue
			var shades: PackedColorArray = PackedColorArray()
			for v: Vector2 in part:
				shades.append(low.lerp(high, clampf((g.end.y - v.y) / maxf(1.0, g.end.y - top), 0.0, 1.0)))
			draw_polygon(part, shades)
		draw_line(Vector2(g.position.x + 0.5, top - slosh * 0.8), Vector2(g.end.x - 0.5, top + slosh * 0.8), Color(high.lightened(0.4), 0.8), 1.0)
		# Ember gas sparks as it rises; foul air drifts in slow blobs.
		for k: int in 3:
			var q: float = fmod(_t * ((0.5 if kind == "ember" else 0.12) + 0.07 * float(k)) + float(k) * 0.37, 1.0)
			var b: Vector2 = Vector2(g.get_center().x + sin(_t * 1.3 + float(k) * 2.0) * g.size.x * 0.25, g.end.y - (g.end.y - top) * q)
			if b.y > top + 1.5:
				draw_circle(b, 0.6 if kind == "ember" else 1.1, Color(high.lightened(0.5), 0.7 * (1.0 - q)))
		var glow: float = g.size.y * (0.4 + 0.4 * full)
		draw_texture_rect(soft_puff(), Rect2(g.get_center() - Vector2(glow * 0.6, glow * 0.5), Vector2(glow * 1.2, glow)), false, Color(high, 0.22 * full))


var _tank_pics: Dictionary[String, Texture2D] = {}


func _tank_pic(path: String) -> Texture2D:
	if not _tank_pics.has(path):
		_tank_pics[path] = load(path)
	return _tank_pics[path]


func _draw_glass_tank() -> void:
	var g: Rect2 = TANK_GLASS
	var full: float = clampf(flight.tank / flight.tank_holds(), 0.0, 1.0)
	if TANK_PICTURE != "":
		draw_texture_rect(_tank_pic(TANK_PICTURE), TANK_PICTURE_AT, false)
	# A long tank has round ends, and so does a tall round one. A tall window is a square with its corners eased.
	var glass: PackedVector2Array = _capsule(g, g.size.y * 0.5 if g.size.x >= g.size.y else g.size.x * (0.5 if TANK_ROUND else 0.2))
	if full > 0.01:
		var top: float = g.end.y - g.size.y * full
		var slosh: float = sin(_t * 1.7) * 1.2 - lean * 30.0
		var level: PackedVector2Array = PackedVector2Array([Vector2(g.position.x - 2, top - slosh), Vector2(g.end.x + 2, top + slosh), Vector2(g.end.x + 2, g.end.y + 2), Vector2(g.position.x - 2, g.end.y + 2)])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(glass, level):
			if part.size() >= 3:
				# Deep orange at the bottom up to a bright yellow surface, never one flat colour.
				var shades: PackedColorArray = PackedColorArray()
				for v: Vector2 in part:
					var up_it: float = clampf((g.end.y - v.y) / maxf(1.0, g.end.y - top), 0.0, 1.0)
					# A tall tank keeps its orange most of the way up, so it doesn't wash out to pale yellow.
					var warm: float = up_it * up_it if TANK_ROUND else up_it
					shades.append(Color(Color(0.86, 0.33, 0.1).lerp(HOTTER if not TANK_ROUND else HOT, warm * (0.8 + 0.15 * sin(_t * 2.3))), 0.78 if not TANK_ROUND else 0.88))
				draw_polygon(part, shades)
		# The surface catches the light, and a few bubbles rise through it.
		draw_line(Vector2(g.position.x + 3.0, top - slosh * 0.8), Vector2(g.end.x - 3.0, top + slosh * 0.8), Color(1.0, 0.95, 0.7, 0.7), 1.2)
		for k: int in 4:
			var q: float = fmod(_t * (0.22 + 0.05 * float(k)) + float(k) * 0.31, 1.0)
			var b: Vector2 = Vector2(g.position.x + g.size.x * (0.2 + 0.2 * float(k)) + sin(_t * 2.0 + float(k)) * 1.5, g.end.y - (g.end.y - top) * q)
			if b.y > top + 2.0:
				draw_circle(b, 1.0 + 0.5 * float(k % 2), Color(1.0, 0.93, 0.65, 0.55 * (1.0 - q)))
		var r: float = g.size.x * (0.5 + 0.4 * full)
		draw_texture_rect(soft_puff(), Rect2(g.get_center() - Vector2(r, r * 0.7), Vector2(r, r * 0.7) * 2.0), false, Color(1.0, 0.7, 0.3, 0.14 * full))
	if TANK_FRONT != "":
		draw_texture_rect(_tank_pic(TANK_FRONT), TANK_PICTURE_AT, false)
	if flight.flow_vent > 0.02:
		var up: Vector2 = Vector2.UP.rotated(-lean)
		var vent: Vector2 = Vector2(g.get_center().x, g.position.y - 6.0)
		_gas(vent, vent + up * 150.0, clampf(flight.flow_vent * 0.5, 0.5, 2.0), 34.0, 8.0, 1.5)


## A scoop bolted under the bow. Heat streams into its mouth when you fly it through a current.
func _draw_fixed_scoop() -> void:
	var mouth: Vector2 = Flight.SCOOP_ANCHOR
	if BUILT != null and _scoop() != null:
		# Hers hangs on a short chain from the boom's pulley, and her hose takes the air back along the boom.
		var top: Vector2 = scoop_top(mouth + Vector2(0, -36))
		draw_line(top, mouth + Vector2(0, -8), DARK, 4.0)
		draw_line(top, mouth + Vector2(0, -8), Color("8c8478"), 1.6)
		if BOOM.size != Vector2.ZERO:
			_draw_pipe(_boom_hose(mouth + Vector2(-4, -8), Vector2.LEFT, 0.0), _flow[3], flight.flow_scoop, true, -1.0, true)
			_draw_boom_clips()
		draw_texture_rect(_scoop(), Rect2(mouth + Vector2(-22, -10), Vector2(44, 40)), false)
	if flight.flow_scoop > 0.02:
		for k: int in clampi(int(4.0 + flight.flow_scoop * 4.0), 0, 22):
			var q: float = fmod(_t * 1.1 + float(k) * 0.618, 1.0)
			var a: float = float(k) * 2.4 + q * 3.2
			var p: Vector2 = mouth + Vector2(22.0, 6.0) + Vector2.from_angle(a) * lerpf(150.0, 6.0, q) * Vector2(1.0, 0.7)
			draw_circle(p, lerpf(11.0, 4.0, q), Color(HOT.lerp(HOTTER, q), 0.1 + 0.75 * q))
	if flight.broken(Flight.Part.SCOOP):
		draw_line(mouth + Vector2(-8, -10), mouth + Vector2(10, 12), DARK, 3.0)
		draw_line(mouth + Vector2(8, -10), mouth + Vector2(-6, 12), DARK, 2.0)


var _line_pic: Texture2D = null


## The grappling line: a coil of rope and a hook, made fast at the bow.
func _draw_line_coil() -> void:
	var at: Vector2 = LINE_AT
	if BUILT != null:
		# Painted: wound round a post that's bolted to her deck, with the hook on its end.
		if _line_pic == null:
			_line_pic = load("res://pictures/props/line_coil.png")
		var tall: float = 44.0
		var wide: float = tall * _line_pic.get_width() / _line_pic.get_height()
		draw_texture_rect(_line_pic, Rect2(at.x - wide * 0.5, at.y - tall + 1.0, wide, tall), false, Color(1.35, 1.25, 1.0) if using == "line" else Color.WHITE)
		return
	var rope: Color = _trim("line", Color("c9a878"))
	for k: int in 3:
		draw_arc(at + Vector2(0, -5.0 - 2.5 * float(k)), 10.0 - 1.5 * float(k), 0.0, TAU, 16, DARK, 4.5)
		draw_arc(at + Vector2(0, -5.0 - 2.5 * float(k)), 10.0 - 1.5 * float(k), 0.0, TAU, 16, rope, 2.5)
	draw_line(at + Vector2(9, -8), at + Vector2(16, -20), DARK, 3.0)
	draw_arc(at + Vector2(19, -22), 4.5, PI * 0.2, PI * 1.5, 8, IRON, 2.5)


## A tank, with its bottom edge at "at". The next wreck's tank uses this too.
static func draw_tank(ci: CanvasItem, at: Vector2, size: Vector2, full: float, t: float, alpha: float = 1.0) -> void:
	var r: float = size.x * 0.5
	var feet: float = 10.0
	var body: Rect2 = Rect2(at.x - r, at.y - size.y, size.x, size.y - feet)
	for x: float in [-0.7, 0.5]:
		ci.draw_rect(Rect2(at.x + x * r, at.y - feet - 4.0, 8, feet + 4.0), Color(DARK, alpha))
	var shell: PackedVector2Array = _capsule(body.grow(6.0), r * 0.7)
	var glass: PackedVector2Array = _capsule(body, r * 0.62)
	ci.draw_colored_polygon(shell, Color(DARK, alpha))
	ci.draw_colored_polygon(_capsule(body.grow(3.0), r * 0.66), Color(Color("7d5e4e"), alpha))
	ci.draw_colored_polygon(glass, Color(Color("241b2b"), alpha))
	var level: float = body.size.y * full
	if level > 2.0:
		var surface: float = body.end.y - level
		var liquid: PackedVector2Array = PackedVector2Array()
		for k: int in 9:
			var wx: float = body.position.x - 2.0 + (body.size.x + 4.0) * float(k) / 8.0
			liquid.append(Vector2(wx, surface + sin(t * 2.2 + wx * 0.08) * 1.5))
		liquid.append(body.end + Vector2(2, 2))
		liquid.append(Vector2(body.position.x - 2.0, body.end.y + 2.0))
		for filled: PackedVector2Array in Geometry2D.intersect_polygons(glass, liquid):
			ci.draw_colored_polygon(filled, Color(Color("d9622f"), alpha))
		# Swirls of hot gas, going round and round.
		for k: int in int(6.0 + 16.0 * full):
			var a: float = t * (0.9 + 0.12 * fmod(float(k), 5.0)) + float(k) * 2.4
			var q: float = fmod(float(k) * 0.618, 1.0)
			var size_now: float = 5.0 + 5.0 * (0.5 + 0.5 * sin(a))
			var y: float = body.end.y - 10.0 - maxf(0.0, level - 20.0) * q + sin(a * 0.7) * 3.0
			var edge_room: float = r - 14.0
			ci.draw_circle(Vector2(at.x + cos(a) * edge_room, y), minf(size_now, level * 0.4), Color(HOT.lerp(HOTTER, 0.5 + 0.5 * sin(a)), (0.35 + 0.35 * sin(a)) * alpha + 0.1 * alpha))
		ci.draw_line(Vector2(body.position.x + 5.0, surface), Vector2(body.end.x - 5.0, surface), Color(HOTTER, alpha), 3.0)
	for k: int in [1, 2, 3]:
		var y: float = body.position.y + body.size.y * float(k) / 4.0
		ci.draw_line(Vector2(body.position.x, y), Vector2(body.position.x + 13.0, y), Color(PAPER, 0.8 * alpha), 2.5)
	ci.draw_line(Vector2(at.x - r * 0.62, body.position.y + r * 0.6), Vector2(at.x - r * 0.62, body.end.y - r * 0.6), Color(1, 1, 1, 0.2 * alpha), 6.0)


static func _capsule(b: Rect2, corner: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var corners: Array[Vector2] = [
		Vector2(b.end.x - corner, b.end.y - corner), Vector2(b.position.x + corner, b.end.y - corner),
		Vector2(b.position.x + corner, b.position.y + corner), Vector2(b.end.x - corner, b.position.y + corner)]
	for i: int in 4:
		for k: int in 6:
			pts.append(corners[i] + Vector2.from_angle(PI * 0.5 * (float(i) + float(k) / 5.0)) * corner)
	return pts


## Small pictures used on the tank and the height chart.
static func draw_mark(ci: CanvasItem, mark: String, p: Vector2, s: float, col: Color) -> void:
	match mark:
		"wreck", "next":
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-1.0, 0.1) * s, p + Vector2(1.0, -0.15) * s, p + Vector2(0.6, 0.8) * s, p + Vector2(-0.5, 0.8) * s]), col)
			ci.draw_line(p + Vector2(0.1, 0.0) * s, p + Vector2(-0.15, -1.0) * s, col, 0.22 * s)
			if mark == "next":
				ci.draw_colored_polygon(PackedVector2Array([
					p + Vector2(-0.15, -1.0) * s, p + Vector2(0.75, -0.65) * s, p + Vector2(-0.05, -0.35) * s]), col)
		"fix":
			ci.draw_line(p + Vector2(-0.7, 0.7) * s, p + Vector2(0.35, -0.35) * s, col, 0.42 * s)
			ci.draw_arc(p + Vector2(0.45, -0.45) * s, 0.42 * s, -0.2, PI + 1.2, 12, col, 0.32 * s)
		"storm":
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(0.3, -1.0) * s, p + Vector2(-0.55, 0.2) * s, p + Vector2(-0.02, 0.2) * s]), col)
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(0.55, -0.2) * s, p + Vector2(-0.3, 1.0) * s, p + Vector2(0.0, -0.2) * s]), col)
		"cloud":
			for c: Vector3 in [Vector3(-0.55, 0.2, 0.42), Vector3(0.0, -0.1, 0.58), Vector3(0.55, 0.2, 0.42)]:
				ci.draw_circle(p + Vector2(c.x, c.y) * s, c.z * s, col)
		"ship":
			ci.draw_circle(p + Vector2(0, -0.4) * s, 0.62 * s, col)
			for x: float in [-0.45, 0.45]:
				ci.draw_line(p + Vector2(x, -0.1) * s, p + Vector2(x * 0.8, 0.65) * s, col, 0.14 * s)
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-0.7, 0.6) * s, p + Vector2(0.7, 0.6) * s, p + Vector2(0.45, 1.05) * s, p + Vector2(-0.45, 1.05) * s]), col)


# --- Pipes ---

func _draw_pipe(pts: PackedVector2Array, phase: float, flow: float, open: bool, way: float = 1.0, soft: bool = false) -> void:
	if soft:
		# A canvas hose with a wire rib wound round it.
		var cloth: Color = Color("6b5a48") if open else Color("4c4640")
		draw_polyline(pts, DARK, 9.0)
		draw_polyline(pts, cloth.darkened(0.25), 6.5)
		draw_polyline(pts, cloth, 4.0)
		for k: int in range(1, pts.size() - 1):
			var across: Vector2 = (pts[k + 1] - pts[k - 1]).normalized().orthogonal()
			draw_line(pts[k] - across * 3.6, pts[k] + across * 3.6, cloth.lightened(0.28), 1.3)
	elif _painted != null:
		var body: Color = Color("9a5a3c") if open else Color("54484c")
		draw_polyline(pts, DARK, 10.0)
		draw_polyline(pts, body.darkened(0.28), 7.0)
		draw_polyline(pts, body, 4.5)
		var shine: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in pts:
			shine.append(p + Vector2(-1.2, -1.2))
		draw_polyline(shine, body.lightened(0.3), 1.2)
		# A riveted collar at every bend and end.
		if pts.size() < 8:
			for p: Vector2 in pts:
				draw_circle(p, 6.0, DARK)
				draw_circle(p, 4.4, body.darkened(0.1))
				draw_circle(p + Vector2(-1.0, -1.0), 1.3, body.lightened(0.35))
	else:
		draw_polyline(pts, DARK, 12.0)
		draw_polyline(pts, COPPER if open else Color("5d5560"), 8.0)
	if absf(flow) < 0.02:
		return
	# Bright beads show which way heat is going.
	var total: float = 0.0
	for i: int in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var strength: float = clampf(0.45 + absf(flow) * 0.2, 0.0, 1.0)
	var d: float = fposmod(phase * 9.0 * way, 30.0)
	while d < total:
		var walk: float = d
		for i: int in pts.size() - 1:
			var part: float = pts[i].distance_to(pts[i + 1])
			if walk <= part:
				draw_circle(pts[i].lerp(pts[i + 1], walk / part), 2.4 if _painted != null else 4.4, Color(HOTTER, strength))
				break
			walk -= part
		d += 30.0


func _whole(part: Flight.Part) -> bool:
	return not flight.broken(part)


static var _davit: Texture2D = null


func _draw_davits() -> void:
	if DAVITS.is_empty() or not ResourceLoader.exists("res://pictures/props/davit.png"):
		return
	# Kept, because a picture loaded and dropped inside one draw is gone before it reaches the screen.
	if _davit == null:
		_davit = load("res://pictures/props/davit.png")
	var tex: Texture2D = _davit
	for dv: Vector3 in DAVITS:
		# In the picture the post's middle is 0.14 across, the pulley 0.88 across, and the arm's middle 0.09 down.
		var wide: float = absf(dv.z - dv.x) / 0.74
		var tall: float = -dv.y / 0.91
		var way: float = signf(dv.z - dv.x)
		draw_set_transform(Vector2(dv.x, 0.0), 0.0, Vector2(way, 1.0))
		draw_texture_rect(tex, Rect2(-0.14 * wide, dv.y - 0.09 * tall, wide, tall), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_pipes() -> void:
	_draw_davits()
	# The pipes from the bottom of the tank. They sit below the deck, then come up to what they feed.
	if not TANK_GLASS.has_area():
		draw_line(TANK_AT + Vector2(0, -6), TANK_AT + Vector2(0, 60), DARK, 18.0)
		draw_line(TANK_AT + Vector2(0, -6), TANK_AT + Vector2(0, 58), COPPER, 13.0)
	var flows: Array[float] = [flight.flow_left, flight.flow_right, flight.flow_workshop, flight.flow_propeller * 3.0, flight.flow_scoop_pipe]
	var open: Array[bool] = [_whole(Flight.Part.PIPE_LEFT), _whole(Flight.Part.PIPE_RIGHT), flight.open_workshop and _whole(Flight.Part.PIPE_WORKSHOP), true, _whole(Flight.Part.PIPE_SCOOP)]
	var phase: Array[int] = [0, 1, 2, 4, 3]
	for k: int in PIPE_ROUTES.size():
		var pts: PackedVector2Array = PIPE_ROUTES[k]
		if pts.size() < 2:
			continue
		if HOSES == 2:
			_draw_pipe(_hose(pts, 0, k), _flow[phase[k]], flows[k], open[k], 1.0, true)
		elif HOSES == 1 and k < 2:
			# Rigid below the deck and up the mast, then a hose for the last run up to the balloon, which moves.
			var cut: int = maxi(1, pts.size() - 3)
			_draw_pipe(pts.slice(0, cut + 1), _flow[phase[k]], flows[k], open[k])
			_draw_pipe(_hose(pts, cut, k), _flow[phase[k]], flows[k], open[k], 1.0, true)
		else:
			_draw_pipe(pts, _flow[phase[k]], flows[k], open[k])
		if k == trace:
			_draw_trace(pts, k)
	if PIPE_ROUTES[0].size() >= 2 and not TANK_GLASS.has_area():
		draw_circle(PIPE_ROUTES[0][0], 8.0, DARK)
		draw_circle(PIPE_ROUTES[0][0], 5.5, Color("9a5a3c"))


## A run of pipe from point "from" on, as a soft hose: it sags between its ends and sways a little, more so the
## longer the run. Its two ends stay where they're fixed.
func _hose(pts: PackedVector2Array, from: int, seed: int) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in range(from, pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var length: float = a.distance_to(b)
		var steps: int = clampi(int(length / 12.0), 2, 24)
		var flat: float = absf((b - a).normalized().x)
		var sag: float = minf(length * 0.07, 16.0) * (0.35 + 0.65 * flat)
		var sway: float = minf(length * 0.02, 5.0) * sin(_t * 1.1 + float(seed) * 1.7 + float(i))
		var side: Vector2 = (b - a).normalized().orthogonal()
		for s: int in steps:
			var q: float = float(s) / float(steps)
			var belly: float = sin(q * PI)
			out.append(a.lerp(b, q) + Vector2(0, sag * belly) + side * sway * belly)
	out.append(pts[pts.size() - 1])
	return out


## Lights a pipe from the tank to what it feeds, with a tag at the far end that names it.
func _draw_trace(pts: PackedVector2Array, k: int, on: CanvasItem = null) -> void:
	if on == null:
		on = self
	var pulse: float = 0.55 + 0.25 * sin(_t * 4.0)
	if on != self:
		# Over a painted hose the light has to be stronger to read.
		pulse = 0.8 + 0.2 * sin(_t * 4.0)
		on.draw_polyline(pts, Color(1.0, 0.8, 0.4, 0.35), 9.0)
	on.draw_polyline(pts, Color(1.0, 0.92, 0.6, pulse * 0.5), 15.0)
	on.draw_polyline(pts, Color(1.0, 0.97, 0.8, pulse), 2.0)
	var end: Vector2 = pts[pts.size() - 1]
	on.draw_arc(end, 13.0 + 2.0 * sin(_t * 4.0), 0.0, TAU, 24, Color(1.0, 0.95, 0.7, 0.9), 2.5)
	var font: Font = ThemeDB.fallback_font
	var words: String = FEEDS[k] if k < FEEDS.size() else ""
	if BAG_COUNT == 1 and k < 2:
		words = "Balloon"
	var w: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var at: Vector2 = end + Vector2(-w * 0.5, -22.0)
	on.draw_rect(Rect2(at + Vector2(-5, -13), Vector2(w + 10.0, 18.0)), Color(0.09, 0.085, 0.11, 0.85))
	on.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("fff4dc"))


## A crank with a dial. The needle is where it's set, and the filled part is how hot the balloon is now.
func _draw_crank(at: Vector2, setting: float, now: float) -> void:
	if _prop("gauge") != null:
		var key: String = "crank_left" if at == CRANK_LEFT else "crank_right"
		var hub: Vector2 = at + Vector2(0, -34)
		draw_line(at, at + Vector2(0, -60), DARK, 7.0)
		draw_line(at, at + Vector2(0, -60), Color("6f5a4c"), 4.0)
		if _trim(key, DARK) != DARK:
			draw_arc(hub, 20.0, 0.0, TAU, 24, USE, 4.0)
		_spin_prop(_prop("valve"), hub, 18.0, setting * 0.7)
		var face: Vector2 = at + Vector2(0, -84)
		draw_texture_rect(_prop("gauge"), Rect2(face.x - 22.5, face.y - 23.0, 45.0, 60.0), false)
		var a0: float = PI * 0.8
		var sweep: float = PI * 1.4
		draw_arc(face, 12.5, a0, a0 + sweep, 20, Color("b8a787"), 4.0)
		if now > 0.4:
			draw_arc(face, 12.5, a0, a0 + sweep * clampf(now / T.BALLOON_FULL, 0.0, 1.0), 20, Color("d9622f"), 4.0)
		var hand: Vector2 = Vector2.from_angle(a0 + sweep * setting / T.BALLOON_FULL)
		draw_line(face, face + hand * 16.0, DARK, 2.5)
		draw_circle(face, 2.6, DARK)
		return
	_beam(at, at + Vector2(0, -50), IRON, 7.0)
	var c: Vector2 = at + Vector2(0, -40)
	var turn: float = setting * 0.7
	draw_circle(c, 19.0, DARK)
	draw_arc(c, 15.0, 0.0, TAU, 20, _trim("crank_left" if at == CRANK_LEFT else "crank_right", Color("d4453c")), 5.0)
	for k: int in 4:
		var d: Vector2 = Vector2.from_angle(turn + TAU * float(k) / 4.0)
		draw_line(c, c + d * 14.0, Color("f3ead2"), 3.0)
	_beam(c + Vector2.from_angle(turn) * 15.0, c + Vector2.from_angle(turn) * 15.0 + Vector2(0, -9), STEEL, 4.0)
	var dial: Vector2 = at + Vector2(0, -82)
	draw_circle(dial, 24.0, DARK)
	draw_circle(dial, 21.0, PAPER)
	var from: float = PI * 0.8
	var all: float = PI * 1.4
	draw_arc(dial, 15.0, from, from + all, 20, Color("cbbfa8"), 7.0)
	if now > 0.4:
		draw_arc(dial, 15.0, from, from + all * clampf(now / T.BALLOON_FULL, 0.0, 1.0), 20, Color("d9622f"), 7.0)
	var needle: Vector2 = Vector2.from_angle(from + all * setting / T.BALLOON_FULL)
	draw_line(dial, dial + needle * 20.0, DARK, 3.5)
	draw_circle(dial, 4.0, DARK)


# --- Damage ---

func _draw_damage() -> void:
	for p: int in Flight.Part.size():
		var state: int = flight.parts[p]
		if state == Flight.State.FINE:
			continue
		if p == Flight.Part.PIPE_BOILER and flight.broken_pipe() == null:
			continue
		var at: Vector2 = part_point(p)
		if flight.leaks[p] > 0.004:
			var strong: float = clampf(0.3 + flight.leaks[p] * 0.6, 0.3, 2.0)
			for a: float in [-0.5, 2.5, 0.7, -2.2]:
				_gas(at, at + Vector2.from_angle(a + sin(_t * 3.0 + a) * 0.15) * (150.0 + 70.0 * strong), strong * 1.6, 38.0, 14.0, 1.9, a)
		# Scorched, split metal, spitting the odd spark.
		_puff(at, 34.0, Color(0.04, 0.03, 0.05, 0.75))
		for k: int in 5:
			var a: float = float(k) * 1.31 + float(p) * 0.7
			var crack: PackedVector2Array = PackedVector2Array([at, at + Vector2.from_angle(a) * 8.0 + Vector2.from_angle(a + 1.3) * 3.0, at + Vector2.from_angle(a + 0.2) * (13.0 + 4.0 * sin(float(k) * 2.1))])
			draw_polyline(crack, Color(0.03, 0.02, 0.04), 2.0)
		_puff(at, 9.0, Color(HOT, 0.35 + 0.25 * sin(_t * 9.0 + float(p))))
		for k: int in 3:
			var q: float = fmod(_t * (1.1 + 0.3 * float(k)) + float(k) * 0.41 + float(p) * 0.23, 1.0)
			if q < 0.35:
				var way: Vector2 = Vector2.from_angle(floorf(_t * (1.1 + 0.3 * float(k)) + float(k) * 0.41) * 2.4 + float(k) * 2.0 - 1.6)
				var sp: Vector2 = at + way * (6.0 + 70.0 * q) + Vector2(0, 160.0 * q * q)
				draw_line(sp, sp - way * 7.0, Color(HOTTER, 1.0 - q / 0.35), 1.6)
	# A small brass tag with a spanner over each broken thing, so you can find it. It's bigger at the wheel, where
	# you see the ship from further away.
	for p: int in Flight.Part.size():
		if flight.parts[p] == Flight.State.BROKEN:
			var big: float = 1.7 if at_wheel else 1.0
			var mark: Vector2 = part_point(p) + Vector2(0, -40.0 * big)
			var glow: float = 0.75 + 0.25 * sin(_t * 2.2 + float(p))
			draw_line(mark + Vector2(0, 11.0 * big), mark + Vector2(0, 24.0 * big), Color("54463a", 0.9), 2.0)
			draw_circle(mark, 13.0 * big, Color("1a2230", 0.92))
			draw_arc(mark, 12.0 * big, 0.0, TAU, 28, Color("a8946e", glow), 2.0 * big)
			draw_mark(self, "fix", mark, 7.5 * big, Color("efe3c6", glow))


## A hand wheel on the pipe. Its spokes turn as you open or shut it, and its middle glows as hot as it's open. Wide
## open, the bar follows the pipe; shut, it crosses it, with a cross above.
func _draw_valve(at: Vector2, amount: float) -> void:
	var p: Vector2 = at + Vector2(0, -42)
	_beam(at, p, IRON, 5.0)
	_hand_wheel(p, Vector2.DOWN, amount, using == "valve", 17.0)
	if amount <= 0.01:
		for k: float in [-1.0, 1.0]:
			draw_line(p + Vector2(-6, -28 - 6 * k), p + Vector2(6, -28 + 6 * k), DARK, 6.0)
			draw_line(p + Vector2(-6, -28 - 6 * k), p + Vector2(6, -28 + 6 * k), Color("fff4dc"), 3.0)


## A valve's hand wheel: a rim, spokes that turn with how far open it is, and a bar that swings from across the pipe
## (shut) to along it (open).
func _hand_wheel(m: Vector2, along: Vector2, amount: float, active: bool, r: float) -> void:
	if _prop("valve") != null:
		if active:
			draw_arc(m, r + 2.0, 0.0, TAU, 22, USE, 4.0)
		var warm: Color = Color(0.62, 0.6, 0.62).lerp(Color.WHITE, clampf(amount, 0.0, 1.0))
		_spin_prop(_prop("valve"), m, r + 1.0, amount * PI * 1.5, warm)
		var way: Vector2 = along.normalized().orthogonal().rotated(-PI * 0.5 * clampf(amount, 0.0, 1.0)) * (r + 2.0)
		draw_line(m - way, m + way, DARK, 5.0)
		draw_line(m - way, m + way, Color("e8d9b4"), 2.5)
		return
	draw_circle(m, r, DARK)
	draw_arc(m, r - 3.0, 0.0, TAU, 22, USE if active else Color("c9a25a"), 4.0)
	draw_circle(m, r - 7.0, Color("5d5560").lerp(HOT, clampf(amount, 0.0, 1.0)))
	var spin: float = amount * PI * 1.5
	for k: int in 3:
		var spoke: Vector2 = Vector2.from_angle(spin + TAU * float(k) / 3.0) * (r - 4.0)
		draw_line(m, m + spoke, Color("c9a25a", 0.8), 2.0)
	var d: Vector2 = along.normalized()
	var h: Vector2 = d.orthogonal().rotated(-PI * 0.5 * clampf(amount, 0.0, 1.0)) * (r + 2.0)
	_beam(m - h, m + h, Color("f3ead2"), 5.0, 3.0)


# --- Rooms ---

func _draw_cabin() -> void:
	var wall: Color = Color("3f3746").lerp(Color("6a4238"), home_glow)
	_planks(Rect2(DECK_LEFT, UPPER_Y + UPPER_THICK, 354, -UPPER_Y - UPPER_THICK), wall, 26.0, wall.darkened(0.3))
	_box(Rect2(-318, -122, 40, 46), Color("7fb0cf").lerp(Color("ffd98a"), home_glow * 0.6), 4.0)
	draw_line(Vector2(-298, -122), Vector2(-298, -76), DARK, 3.0)
	for s: float in [-1.0, 1.0]:
		var x: float = -298.0 + s * 24.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 8, -130), Vector2(x + 8, -130), Vector2(x + 8 + s * 4, -74), Vector2(x - 5 + s * 4, -74)]), Color("8f5a4f").lerp(Color("d4453c"), home_glow))
	# A hanging pointer: another way to see the lean, and it works in the steady view too.
	var p: Vector2 = Vector2(-344, -100)
	draw_circle(p, 17.0, DARK)
	draw_circle(p, 14.5, Color("e8dcc0"))
	for k: int in range(-2, 3):
		var d: Vector2 = Vector2.DOWN.rotated(deg_to_rad(float(k) * 12.0))
		draw_line(p + d * 10.0, p + d * 13.0, DARK, 2.5 if k == 0 else 1.0)
	draw_line(p, p + Vector2(0, 11).rotated(_swing), Color("c0392f"), 3.0)
	# A hammock.
	var a: Vector2 = Vector2(-515, -128)
	var b: Vector2 = Vector2(-405, -134)
	var mid: Vector2 = (a + b) * 0.5 + Vector2(0, 34).rotated(_swing * 0.8)
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in 15:
		pts.append(a.bezier_interpolate(a.lerp(mid, 0.9), b.lerp(mid, 0.9), b, float(k) / 14.0))
	draw_polyline(pts, DARK, 12.0)
	draw_polyline(pts, Color("cfa46a"), 8.0)
	draw_polyline(pts.slice(2, 13), Color("b5543c"), 3.0)



func _draw_back_rail() -> void:
	# This runs along the back of the open deck, behind everything, so nothing hits it.
	var x: float = -140.0
	while x < 480.0:
		draw_line(Vector2(x, 0), Vector2(x, -44), Color("4b3542"), 4.0)
		x += 52.0
	draw_line(Vector2(-165, -44), Vector2(470, -44), Color("5d4350"), 5.0)
	draw_line(Vector2(-165, -24), Vector2(440, -24), Color("4b3542"), 3.0)
	for i: int in [1, 2]:
		var post: float = LAMPS[i].x - 16.0
		_beam(Vector2(post, 0), Vector2(post, LAMPS[i].y - 8.0), WOOD_HI.darkened(0.3), 5.0)
		draw_line(Vector2(post, LAMPS[i].y - 3.0), LAMPS[i] + Vector2(2, -3), DARK, 5.0)


func _draw_crane() -> void:
	for x: float in [-230.0, 138.0, 316.0]:
		_beam(Vector2(x, UPPER_Y if x < 0.0 else 0.0), Vector2(x, BEAM_Y), WOOD.darkened(0.1), 7.0)
	_beam(Vector2(316, -230), Vector2(480, BEAM_Y), WOOD.darkened(0.1), 6.0)
	_beam(Vector2(BEAM_LEFT, BEAM_Y), Vector2(BEAM_END + 25.0, BEAM_Y), Color("8c97a6"), 9.0)
	for i: int in 2:
		var pts: PackedVector2Array = PackedVector2Array()
		for k: int in 7:
			pts.append(_fairy_light(i * 7 + k))
		draw_polyline(pts, DARK, 1.5)
	for i: int in 14:
		draw_circle(_fairy_light(i), 4.0, Color("6b6470").lerp(Color("ffe28f"), home_glow))


func _draw_solid_wood() -> void:
	var wall: Rect2 = Rect2(DECK_LEFT - 14, UPPER_Y, 14, -UPPER_Y + DECK_THICK)
	_box(wall, WOOD)
	for k: int in 5:
		var y: float = UPPER_Y + 34.0 * float(k + 1)
		draw_line(Vector2(wall.position.x, y), Vector2(wall.end.x, y), DARK, 1.5)
	var upper: Rect2 = Rect2(DECK_LEFT - 14, UPPER_Y, HATCH_LEFT - DECK_LEFT + 14, UPPER_THICK)
	var deck: Rect2 = Rect2(DECK_LEFT - 14, 0, DECK_RIGHT - DECK_LEFT + 14, DECK_THICK)
	for r: Rect2 in [upper, deck]:
		draw_rect(r.grow(2.0), DARK)
		_planks(r, WOOD, 41.0, DARK)
		draw_line(r.position + Vector2(0, 1.5), Vector2(r.end.x, r.position.y + 1.5), WOOD_HI, 3.0)
	# The grating at the top of the ladder.
	draw_rect(Rect2(HATCH_LEFT, UPPER_Y, HATCH_RIGHT - HATCH_LEFT, UPPER_THICK).grow(2.0), DARK)
	for k: int in 7:
		draw_rect(Rect2(HATCH_LEFT + 2.0 + 10.0 * float(k), UPPER_Y, 6.0, UPPER_THICK), WOOD_HI)
	# The railing on the cabin roof. It's solid.
	var x: float = DECK_LEFT - 14.0
	_box(Rect2(x, UPPER_Y - RAIL_H, 11, RAIL_H), WOOD_HI)
	_box(Rect2(x - 2, UPPER_Y - RAIL_H - 4, 15, 5), WOOD_HI.lightened(0.2))


func _draw_gap() -> void:
	# A snapped rail and a rag in the wind.
	_beam(Vector2(470, -44), Vector2(495, -29), WOOD_HI, 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(492, -34), Vector2(504, -30), Vector2(495, -21)]), WOOD_HI.lightened(0.3))
	_beam(Vector2(490, 0), Vector2(490, -30), WOOD_HI.darkened(0.2), 5.0)
	# The stripes mark the edge by their shape as well as their colour.
	for k: int in 5:
		var sx: float = DECK_RIGHT - 80.0 + float(k) * 16.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx, 19), Vector2(sx + 8, 19), Vector2(sx + 14, 6), Vector2(sx + 6, 6)]), Color("f3d35a"))
	var rag: PackedVector2Array = PackedVector2Array()
	for k: int in 6:
		var q: float = float(k) / 5.0
		rag.append(Vector2(490 - 34.0 * q, -34 + sin(_t * 8.0 - q * 5.0) * 6.0 * q))
	draw_polyline(rag, DARK, 10.0)
	draw_polyline(rag, Color("e2573f"), 7.0)


func _draw_bench() -> void:
	# The workshop: a stove, tools, and the hen, who likes the warm spot on top.
	var working: bool = flight.flow_workshop > 0.01
	var painted: Texture2D = _prop("bench")
	var fire: Vector2 = BENCH.position + Vector2(26, 35)
	var anvil: Vector2 = BENCH.position + Vector2(57, 40)
	var nest: Vector2 = BENCH.position + Vector2(52, -4)
	if painted != null:
		var r: Rect2 = Rect2(BENCH.position.x - 4.0, -52.0, 93.5, 52.0)
		fire = r.position + Vector2(22.5, 32.0)
		anvil = r.position + Vector2(74.0, 12.0)
		nest = r.position + Vector2(38.0, 3.0)
		if BENCH_PAINTED:
			# Her painting has the bench and anvil in it already: the work glows on the painted anvil.
			fire = ANVIL_AT
			anvil = ANVIL_AT
			nest = Vector2(BENCH.position.x + 14.0, ANVIL_AT.y + 6.0)
		else:
			draw_texture_rect(painted, r, false)
		if using == "bench":
			draw_arc(fire, 10.5, 0.0, TAU, 24, USE, 3.0)
		if working:
			draw_circle(fire, 7.0, Color(1.0, 0.7, 0.28, 0.75 + 0.2 * sin(_t * 9.0)))
			for k: int in 3:
				draw_line(fire + Vector2(-4 + k * 4, -6), fire + Vector2(-4 + k * 4, 6), DARK, 1.6)
	else:
		_box(BENCH, Color("5c4a44"))
		draw_rect(Rect2(BENCH.position, Vector2(BENCH.size.x, 10)), _trim("bench", Color("8a6a4a")))
		if using == "bench":
			draw_circle(fire, 19.0, USE)
		draw_circle(fire, 17.0, DARK)
		draw_circle(fire, 13.0, Color("ffb347") if working else Color("5b3a3a"))
		for k: int in 3:
			draw_line(fire + Vector2(-8 + k * 8, -11), fire + Vector2(-8 + k * 8, 11), DARK, 2.5)
		# The forge: an anvil, with metal on it that glows while it's smelting.
		draw_colored_polygon(PackedVector2Array([anvil + Vector2(-13, -9), anvil + Vector2(13, -9), anvil + Vector2(8, -3),
			anvil + Vector2(5, 10), anvil + Vector2(-5, 10), anvil + Vector2(-8, -3)]), DARK)
	if working:
		var glow: float = 0.6 + 0.4 * sin(_t * 9.0)
		draw_rect(Rect2(anvil + Vector2(-9, -15), Vector2(18, 6)), HOT.lerp(HOTTER, glow))
		for k: int in 5:
			var q: float = fmod(_t * 2.6 + float(k) * 0.2, 1.0)
			draw_circle(fire + Vector2(sin(float(k) * 7.0) * 26.0 * q, -14.0 - 34.0 * q), 2.6 * (1.0 - q) + 0.8, HOTTER)
	var scared: bool = flight.rough > 0.0 or flight.in_storm() > 0.5 or absf(lean) > 0.2
	var bob: float = sin(_t * (17.0 if scared else 2.0)) * (1.6 if scared else 0.7)
	# What's still to make. The first one fills up as it's made.
	for i: int in flight.queue.size():
		var at: Vector2 = Vector2(-330 + 36.0 * float(i), -140.0)
		draw_circle(at, 17.0, DARK)
		draw_circle(at, 14.5, Color("5b6472"))
		if i == 0:
			draw_arc(at, 12.0, -PI * 0.5, -PI * 0.5 + TAU * flight.made / flight.cost_of(flight.queue[0]), 24, HOT, 5.0)
		Art.draw_item(self, flight.queue[i], at, 0.6)


## The Sonar set: a brass box on the upper deck with a horn that turns, listening.
## The signal lamp: a brass lantern on a short post, shuttered until you've something to say.
func _draw_signal() -> void:
	if flight == null or not flight.fitted.has("signal"):
		return
	var at: Vector2 = SIGNAL
	var painted: Texture2D = _prop("signal")
	if painted != null:
		# The painted lamp, with its pane lit in long and short flashes while it's talking.
		var tall: float = 56.0
		var wide: float = tall * float(painted.get_width()) / float(painted.get_height())
		var lamp: Rect2 = Rect2(at.x - wide * 0.42, at.y - tall, wide, tall)
		draw_texture_rect(painted, lamp, false)
		var on: float = 0.18
		if signalling > 0.0:
			var b2: float = fmod(signalling * 2.6, 4.0)
			on = 1.0 if (b2 < 1.4 or (b2 > 2.0 and b2 < 2.5) or (b2 > 3.0 and b2 < 3.5)) else 0.1
		var pane: Rect2 = Rect2(lamp.position + lamp.size * Vector2(0.1, 0.235), lamp.size * Vector2(0.52, 0.225))
		draw_rect(pane, Color(1.0, 0.92, 0.66, 0.15 + 0.8 * on))
		var rr: float = 10.0 + 54.0 * on
		draw_texture_rect(soft_puff(), Rect2(pane.get_center() - Vector2(rr, rr), Vector2(rr, rr) * 2.0), false, Color(1.0, 0.86, 0.5, 0.15 + 0.5 * on))
		return
	var dark: Color = Color("2a2420")
	var brass: Color = Color("c9a25a")
	draw_rect(Rect2(at.x - 2.0, at.y - 22.0, 4.0, 22.0), dark)
	draw_rect(Rect2(at.x - 6.0, at.y - 3.0, 12.0, 3.0), dark)
	var box: Rect2 = Rect2(at.x - 8.0, at.y - 40.0, 16.0, 18.0)
	draw_rect(box.grow(1.5), dark)
	draw_rect(box, Color("8a6a3a"))
	draw_rect(Rect2(box.position, Vector2(box.size.x, 3.0)), brass)
	draw_rect(Rect2(box.position + Vector2(0, box.size.y - 3.0), Vector2(box.size.x, 3.0)), brass)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-9.0, -41.5), at + Vector2(9.0, -41.5), at + Vector2(0, -49.0)]), dark)
	# Long and short flashes while it's talking, and a low pilot flame the rest of the time.
	var lit: float = 0.18
	if signalling > 0.0:
		var beat: float = fmod(signalling * 2.6, 4.0)
		lit = 1.0 if (beat < 1.4 or (beat > 2.0 and beat < 2.5) or (beat > 3.0 and beat < 3.5)) else 0.1
	var glass: Rect2 = Rect2(at.x - 5.0, at.y - 36.0, 10.0, 10.0)
	draw_rect(glass, Color("3a2c1c").lerp(Color("fff0b8"), lit))
	var puff: Texture2D = soft_puff()
	var r: float = 10.0 + 54.0 * lit
	draw_texture_rect(puff, Rect2(glass.get_center() - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.86, 0.5, 0.15 + 0.5 * lit))


## The great lamp from Highstair, on its own post at her bow. Its glass faces ahead.
var great_lamp: bool = false
var lamp_burns: float = 0.0
const LAMP_TALL := 74.0


func lamp_post() -> Vector2:
	return Vector2(BOOM.position.x - 26.0, 0.0) if BOOM.size != Vector2.ZERO else Vector2(DECK_RIGHT - 60.0, 0.0)


func lamp_glass() -> Vector2:
	return lamp_post() + Vector2(4.0, -LAMP_TALL * 0.655)


func _draw_great_lamp() -> void:
	if not great_lamp:
		return
	var painted: Texture2D = _prop("signal")
	var wide: float = LAMP_TALL * float(painted.get_width()) / float(painted.get_height())
	var foot: Vector2 = lamp_post()
	# The picture's glass is on its left, so it's turned round to face ahead.
	draw_set_transform(foot, 0.0, Vector2(-1.0, 1.0))
	draw_texture_rect(painted, Rect2(-wide * 0.5, -LAMP_TALL, wide, LAMP_TALL), false)
	draw_rect(Rect2(-wide * 0.40, -LAMP_TALL * 0.765, wide * 0.52, LAMP_TALL * 0.225), Color(1.0, 0.92, 0.66, 0.25 + 0.7 * lamp_burns))
	draw_set_transform(Vector2.ZERO)
	var r: float = 20.0 + 44.0 * lamp_burns
	draw_texture_rect(soft_puff(), Rect2(lamp_glass() - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.86, 0.5, 0.2 + 0.5 * lamp_burns))


func _draw_sonar() -> void:
	if flight == null or not flight.sonar_built:
		return
	var at: Vector2 = SONAR
	var painted: Texture2D = _prop("sonar")
	if painted != null:
		# The box stands still and the horn swings slowly from side to side, listening.
		var box: Rect2 = Rect2(at.x - 13.5, at.y - 66.0, 27.0, 66.0)
		var cut: float = 0.52
		var tw: float = float(painted.get_width())
		var th: float = float(painted.get_height())
		draw_texture_rect_region(painted, Rect2(box.position.x, box.position.y + box.size.y * cut, box.size.x, box.size.y * (1.0 - cut)), Rect2(0.0, th * cut, tw, th * (1.0 - cut)))
		var neck: Vector2 = box.position + Vector2(box.size.x * 0.42, box.size.y * cut)
		draw_set_transform(_fit_off + neck * _fit_scale, sin(_t * 0.9) * 0.16, Vector2.ONE * _fit_scale)
		draw_texture_rect_region(painted, Rect2(box.position.x - neck.x, box.position.y - neck.y, box.size.x, box.size.y * cut + 0.5), Rect2(0.0, 0.0, tw, th * cut + 2.0))
		draw_set_transform(_fit_off, 0.0, Vector2.ONE * _fit_scale)
		# The green glass, with its sweep going round.
		var glass: Vector2 = at + Vector2(3.5, -13.5)
		draw_line(glass, glass + Vector2.from_angle(_t * 1.6) * 4.5, Color("c8ffe6"), 1.2)
		draw_circle(glass, 6.0, Color(0.6, 1.0, 0.8, 0.10 + 0.06 * sin(_t * 3.0)))
		return
	draw_rect(Rect2(at.x - 13.0, at.y - 24.0, 26.0, 24.0), Color("2a2420"))
	draw_rect(Rect2(at.x - 11.0, at.y - 22.0, 22.0, 20.0), Color("8a6a3a"))
	draw_rect(Rect2(at.x - 11.0, at.y - 22.0, 22.0, 4.0), Color("c9a25a"))
	var dial: Vector2 = at + Vector2(0, -10.0)
	draw_circle(dial, 6.0, Color("1c2a2c"))
	draw_line(dial, dial + Vector2.from_angle(_t * 1.6) * 5.0, Color("9fe6c8"), 1.5)
	draw_rect(Rect2(at.x - 2.0, at.y - 40.0, 4.0, 16.0), Color("2a2420"))
	# The horn swings from side to side.
	var swing: float = sin(_t * 0.9)
	var mouth: Vector2 = at + Vector2(swing * 12.0, -50.0)
	var neck: Vector2 = at + Vector2(0, -40.0)
	var wide: float = 9.0 - 3.0 * absf(swing)
	draw_colored_polygon(PackedVector2Array([neck + Vector2(-2.5, 0), neck + Vector2(2.5, 0), mouth + Vector2(wide, -4.0), mouth + Vector2(-wide, -4.0)]), Color("c9a25a"))
	draw_line(mouth + Vector2(-wide, -4.0), mouth + Vector2(wide, -4.0), Color("2a2420"), 2.0)


## The Breath Bubble machine: an iron drum with a window of pale, slow-turning air.
func _draw_bubble_machine() -> void:
	if flight == null or not flight.bubble_built:
		return
	var tex: Texture2D = _prop("bubble")
	var at: Vector2 = BUBBLE_MACHINE
	if tex != null:
		draw_texture_rect(tex, Rect2(at.x - 22.0, at.y - 82.5, 44.0, 82.5), false)
	else:
		draw_rect(Rect2(at.x - 20.0, at.y - 80.0, 40.0, 80.0), IRON)
	var window: Vector2 = at + Vector2(0, -44.0)
	var on: bool = flight.tank > 0.05
	draw_circle(window, 7.2, Color("cfeaf2") if on else Color("4a5560"))
	if on:
		for k: int in 3:
			var a: float = _t * 1.4 + TAU * float(k) / 3.0
			draw_arc(window, 2.0 + 1.6 * float(k), a, a + 2.2, 8, Color(1, 1, 1, 0.8), 1.2)
		draw_circle(window, 11.0, Color(0.8, 0.95, 1.0, 0.12 + 0.05 * sin(_t * 2.0)))


## The lightning rod and the storm battery, once they're fitted: the rod's cable runs down to the battery's jars.
func _draw_storm_kit() -> void:
	if flight == null or _prop("rod") == null:
		return
	var charged: float = clampf(flight.charge, 0.0, 1.0)
	if flight.fitted.has("rod") and ROD_AT.x < 80000.0:
		_fitting(ROD_AT, 11.0)
		draw_texture_rect(_prop("rod"), Rect2(ROD_AT + Vector2(-12.0, -174.0), Vector2(24.0, 174.0)), false)
		if charged > 0.05:
			var tip: Vector2 = ROD_AT + Vector2(-0.5, -166.0)
			draw_texture_rect(soft_puff(), Rect2(tip - Vector2(14, 14), Vector2(28, 28)), false, Color(0.75, 0.9, 1.0, 0.75 * charged))
		_fitting_done()
	if flight.fitted.has("battery") and BATTERY_AT.x < 80000.0:
		_fitting(BATTERY_AT, 24.0)
		var box: Rect2 = Rect2(BATTERY_AT + Vector2(-22.0, -58.0), Vector2(44.0, 58.0))
		draw_texture_rect(_prop("battery"), box, false)
		# The jars glow while there's a strike building, and flare when one's just been caught.
		var live: float = maxf(charged * 0.6, 0.0)
		for k: int in 3:
			var jar: Vector2 = box.position + Vector2(11.0 + 11.2 * float(k), 30.0)
			draw_texture_rect(soft_puff(), Rect2(jar - Vector2(8, 10), Vector2(16, 20)), false, Color(0.6, 0.85, 1.0, 0.12 + live * (0.7 + 0.3 * sin(_t * 9.0 + float(k)))))
		_fitting_done()


## Starts a fitting that stands on the deck at "at": a soft shadow where it meets the planks, so it sits on the
## painting and not over it, and the ship's own scale for everything drawn until _fitting_done().
var _fit_off: Vector2 = Vector2.ZERO
var _fit_scale: float = 1.0


func _fitting(at: Vector2, wide: float) -> void:
	if _painted == null or at.x > 80000.0 or absf(at.x) > 5000.0:
		return
	var w: float = wide * PROP_SCALE
	draw_texture_rect(soft_puff(), Rect2(at.x - w * 1.5, at.y - 7.0, w * 3.0, 15.0), false, Color(0.05, 0.03, 0.02, 0.6))
	draw_texture_rect(soft_puff(), Rect2(at.x - w * 0.9, at.y - 4.0, w * 1.8, 8.0), false, Color(0.02, 0.01, 0.01, 0.9))
	draw_texture_rect(soft_puff(), Rect2(at.x - w * 0.9, at.y - 4.0, w * 1.8, 8.0), false, Color(0.02, 0.01, 0.01, 0.9))
	_fit_off = at * (1.0 - PROP_SCALE)
	_fit_scale = PROP_SCALE
	draw_set_transform(_fit_off, 0.0, Vector2.ONE * _fit_scale)


func _fitting_done() -> void:
	_fit_off = Vector2.ZERO
	_fit_scale = 1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_helm() -> void:
	# The wheel turns with the speed you've set: left for left, right for right, and straight up when stopped.
	if HELM_PAINTED:
		var c: Vector2 = HELM + Vector2(0, -HELM_RISE)
		var squash: Vector2 = Vector2(HELM_SQUASH, 1.0)
		if _trim("wheel", DARK) != DARK:
			draw_set_transform(c, 0.0, squash)
			draw_arc(Vector2.ZERO, HELM_R + 3.0, 0.0, TAU, 28, USE, 3.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var spot: Vector2 = c + Vector2.from_angle(_wheel_turn - PI * 0.5) * HELM_R * 0.92 * squash
		draw_circle(spot, 3.2, DARK)
		draw_circle(spot, 2.0, Color("f2c230"))
		return
	if _prop("wheel") != null:
		var mid: Vector2 = HELM + Vector2(0, -HELM_RISE)
		if HELM_POST:
			draw_rect(Rect2(HELM.x - 6, HELM.y - 30, 12, 30), DARK)
			draw_rect(Rect2(HELM.x - 4, HELM.y - 30, 8, 30), Color("a8823c"))
		if _trim("wheel", DARK) != DARK:
			draw_arc(mid, HELM_R * 0.78, 0.0, TAU, 28, USE, 4.0)
		_spin_prop(_prop("wheel"), mid, HELM_R, _wheel_turn)
		var top: Vector2 = Vector2.from_angle(_wheel_turn - PI * 0.5)
		draw_circle(mid + top * HELM_R * 0.9, 3.6, DARK)
		draw_circle(mid + top * HELM_R * 0.9, 2.4, Color("f2c230"))
		return
	_box(Rect2(HELM.x - 9, -32, 18, 32), WOOD)
	var c: Vector2 = HELM + Vector2(0, -46)
	draw_circle(c, 25.0, DARK)
	draw_arc(c, 20.0, 0.0, TAU, 28, _trim("wheel", WOOD_HI), 6.0)
	for k: int in 8:
		var d: Vector2 = Vector2.from_angle(_wheel_turn + TAU * float(k) / 8.0 - PI * 0.5)
		draw_line(c + d * 4.0, c + d * 32.0, DARK, 6.0)
		draw_line(c + d * 4.0, c + d * 30.0, Color("f2c230") if k == 0 else WOOD_HI, 3.5)
	draw_circle(c, 6.0, DARK)
	draw_circle(c, 4.0, Color("c9a25a"))


func _draw_winch() -> void:
	var turn: float = hook_from.x / 22.0 + hook_from.distance_to(hook_at) / 22.0
	if _prop("winch") != null:
		if _trim("winch", DARK) != DARK:
			draw_rect(Rect2(WINCH.x - 26, -40, 52, 40), USE, false, 3.0)
		draw_texture_rect(_prop("winch"), Rect2(WINCH.x - 24, -35, 46, 35), false)
		var axle: Vector2 = WINCH + Vector2(-6, -21)
		var crank: Vector2 = Vector2(13, 0).rotated(turn)
		draw_line(axle, axle + crank, DARK, 4.0)
		draw_line(axle, axle + crank, Color("8a7a70"), 2.0)
		draw_circle(axle + crank, 3.4, Color("b5493a"))
		return
	_box(Rect2(WINCH.x - 20, -16, 40, 16), IRON)
	var c: Vector2 = WINCH + Vector2(0, -30)
	draw_circle(c, 20.0, DARK)
	draw_circle(c, 16.5, _trim("winch", Color("c9a25a")))
	draw_circle(c, 7.0, DARK)
	var arm: Vector2 = Vector2(22, 0).rotated(turn)
	_beam(c, c + arm, STEEL, 4.0)
	draw_circle(c + arm, 5.5, Color("d4453c"))


# --- The boiler ---

## The trolley, the boom it rides out on, and the hook on its rope.
## An empty boiler berth: an iron bed plate bolted to the floor, with four studs waiting for the boiler's feet.
func _draw_berths() -> void:
	if not Pipes.PREBUILT:
		return
	for feet: Vector2 in BOILER_BERTHS:
		if flight.boiler_built and feet.distance_to(flight.boiler_at) < 4.0:
			continue
		var w: float = BOILER_SIZE.x
		var bed: Texture2D = _prop("bed")
		if bed != null:
			var tall: float = w * float(bed.get_height()) / float(bed.get_width())
			var where: Rect2 = Rect2(feet + Vector2(-w * 0.5, -tall), Vector2(w, tall))
			draw_texture_rect(soft_puff(), Rect2(feet.x - w * 0.6, feet.y - 4.0, w * 1.2, 9.0), false, Color(0.03, 0.02, 0.01, 0.6))
			draw_texture_rect(bed, where, false)
			if not flight.boiler_built:
				draw_texture_rect(bed, where, false, Color(1.0, 0.85, 0.5, 0.18 + 0.14 * sin(_t * 3.0)))
			continue
		var plate: Rect2 = Rect2(feet + Vector2(-w * 0.5, -7.0), Vector2(w, 7.0))
		draw_rect(plate.grow(2.0), DARK)
		draw_rect(plate, Color("5b5560"))
		draw_rect(Rect2(plate.position, Vector2(w, 2.0)), Color("8a8490"))
		for k: int in 4:
			var stud: Vector2 = feet + Vector2(-w * 0.5 + 12.0 + (w - 24.0) * float(k) / 3.0, -7.0)
			draw_rect(Rect2(stud + Vector2(-3, -6), Vector2(6, 6)), DARK)
			draw_rect(Rect2(stud + Vector2(-2, -5), Vector2(4, 4)), Color("c9954a"))
		if not flight.boiler_built:
			draw_rect(plate.grow(4.0), Color("ffd98a", 0.25 + 0.2 * sin(_t * 3.0)), false, 2.0)


## The scoop's changeover: a lever, not a wheel, so it never reads as one of the heat valves. It leans toward the
## lamp for the tank it's feeding, amber for heat and pale blue for oxygen.
func _draw_scoop_valve() -> void:
	if Flight.AIR_HOLDS <= 0.0 or SCOOP_VALVE.x > 80000.0:
		return
	var stand: Texture2D = _prop("lever")
	if stand != null:
		# The painted stand: an iron post with a brass plate and two lamps. Only the arm and the lit lamp are drawn.
		draw_texture_rect(stand, Rect2(SCOOP_VALVE + Vector2(-20.0, -53.0), Vector2(40.0, 53.0)), false)
		var hub: Vector2 = SCOOP_VALVE + Vector2(0, -30.5)
		var air: bool = flight.scoop_to == 1
		var lit: Vector2 = SCOOP_VALVE + Vector2(7.3 if air else -7.3, -39.5)
		var glow: Color = Color("9fe6ff") if air else Color("ffb347")
		draw_circle(lit, 4.6, Color(glow, 0.85))
		draw_circle(lit + Vector2(-1.2, -1.4), 1.5, Color(1, 1, 1, 0.8))
		draw_texture_rect(soft_puff(), Rect2(lit - Vector2(13, 13), Vector2(26, 26)), false, Color(glow, 0.3 + 0.1 * sin(_t * 4.0)))
		var knob: Vector2 = hub + Vector2(13.0 if air else -13.0, -30.0)
		draw_line(hub, knob, DARK, 5.0)
		draw_line(hub, knob, Color("d9d2c0") if using == "scoop_valve" else Color("6f6a68"), 2.4)
		draw_circle(knob, 5.0, DARK)
		draw_circle(knob, 3.6, Color("c9954a"))
		draw_circle(knob + Vector2(-1.0, -1.2), 1.2, Color("f0d9a0"))
		draw_circle(hub, 2.6, DARK)
		return
	var p: Vector2 = SCOOP_VALVE + Vector2(0, -30)
	_beam(SCOOP_VALVE, p, IRON, 6.0)
	draw_rect(Rect2(p + Vector2(-22, -6), Vector2(44, 12)), DARK)
	draw_rect(Rect2(p + Vector2(-19, -3), Vector2(38, 6)), Color("b8793a"))
	var to_air: bool = flight.scoop_to == 1
	for side: float in [-1.0, 1.0]:
		var lamp: Vector2 = p + Vector2(side * 15.0, 0.0)
		var on: bool = (side > 0.0) == to_air
		var col: Color = Color("9fe6ff") if side > 0.0 else Color("ffb347")
		draw_circle(lamp, 5.5, DARK)
		draw_circle(lamp, 3.8, col if on else col.darkened(0.7))
		if on:
			draw_circle(lamp, 12.0, Color(col, 0.22 + 0.08 * sin(_t * 4.0)))
	var tip: Vector2 = p + Vector2(18.0 if to_air else -18.0, -34.0)
	draw_line(p, tip, DARK, 8.0)
	draw_line(p, tip, Color("d9d2c0") if using == "scoop_valve" else Color("8f8a80"), 4.0)
	draw_circle(tip, 7.5, DARK)
	draw_circle(tip, 5.5, Color("9fe6ff") if to_air else Color("ffb347"))


## Whether somebody standing on the floor below could turn a valve here.
static func valve_reachable(mid: Vector2) -> bool:
	return absf(stand_for(mid).y - mid.y) <= T.VALVE_REACH


## Where the shipwright's board stands while a wreck's alongside: on the gangway between the two hulls.
static func refit_at() -> Vector2:
	return Vector2(DECK_RIGHT + 78.0, 0.0)


## The shipwright's board: a clipboard of plans on a post. It's only there when this wreck's hull could carry the
## next ship. Its lamp is lit once you've everything she needs.
func _draw_refit() -> void:
	if not refit_ready:
		return
	var at: Vector2 = refit_at()
	var board: Texture2D = _prop("board")
	if board != null:
		var r: Rect2 = Rect2(at.x - 36.0, at.y - 73.0, 72.0, 73.0)
		draw_texture_rect(soft_puff(), Rect2(at.x - 44.0, at.y - 4.0, 88.0, 9.0), false, Color(0.03, 0.02, 0.01, 0.6))
		draw_texture_rect(board, r, false)
		var lamp: Vector2 = at + Vector2(-14.0, -49.0)
		if refit_can:
			draw_circle(lamp, 2.6, Color("ffe6a8"))
			draw_texture_rect(soft_puff(), Rect2(lamp - Vector2(20, 20), Vector2(40, 40)), false, Color(1.0, 0.8, 0.4, 0.42 + 0.12 * sin(_t * 5.0)))
		if _trim("refit", DARK) != DARK:
			draw_rect(r.grow(2.0), USE, false, 3.0)
		return
	draw_rect(Rect2(at.x - 3.0, at.y - 46.0, 6.0, 46.0), DARK)
	draw_rect(Rect2(at.x - 1.5, at.y - 46.0, 3.0, 46.0), Color("7a5a3e"))
	_draw_ledger(Rect2(at.x - 17.0, at.y - 86.0, 34.0, 50.0))
	var lit: Color = Color("ffd98a") if refit_can else Color("6a5a48")
	draw_circle(at + Vector2(0, -94.0), 6.5, DARK)
	draw_circle(at + Vector2(0, -94.0), 4.5 + (0.8 * sin(_t * 5.0) if refit_can else 0.0), lit)
	if refit_can:
		draw_circle(at + Vector2(0, -94.0), 15.0, Color(1.0, 0.82, 0.4, 0.16 + 0.08 * sin(_t * 5.0)))
	if _trim("refit", DARK) != DARK:
		draw_rect(Rect2(at.x - 20.0, at.y - 89.0, 40.0, 56.0), USE, false, 3.0)


func _draw_hook() -> void:
	# A ship with no crane has no trolley and no hook to draw.
	if not HAS_CRANE:
		return
	var trolley: Vector2 = hook_from
	if _painted != null:
		# A cable from the bridge roof out to the tip of the bow crane. The trolley runs along it.
		Art.rope(self, Vector2(BEAM_LEFT, BEAM_Y), Vector2(BEAM_END, BEAM_Y), 4.0)
	if trolley.x > BEAM_END:
		# The boom slides out of the end of the beam, and tips up to reach higher.
		var base: Vector2 = Vector2(BEAM_END - 70.0, BEAM_Y)
		var boom: Texture2D = _prop("boom")
		if boom != null:
			# The painted boom: a riveted lattice arm that slides out of the end of the beam.
			var reach: float = base.distance_to(trolley) + 10.0
			var deep: float = 26.0
			draw_set_transform(base, (trolley - base).angle(), Vector2.ONE)
			draw_texture_rect_region(boom, Rect2(0.0, -deep * 0.5, reach, deep), Rect2(0, 0, boom.get_width(), boom.get_height() * 0.62))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			Art.rope(self, Vector2(BEAM_END - 120.0, BEAM_Y - 70.0), trolley, 3.0)
			_beam(Vector2(BEAM_END - 120.0, BEAM_Y), Vector2(BEAM_END - 120.0, BEAM_Y - 72.0), WOOD, 6.0)
			base = trolley
		_beam(base, trolley, Color("c9a25a"), 8.0)
		var steps: int = int(base.distance_to(trolley) / 46.0)
		for k: int in steps:
			var a: Vector2 = base.lerp(trolley, float(k) / float(steps))
			draw_line(a + Vector2(0, -4), a.lerp(trolley, 0.5 / float(steps)) + Vector2(0, 4), DARK, 2.0)
		draw_line(Vector2(BEAM_END - 120.0, BEAM_Y - 70.0), trolley, DARK, 2.5)
		_beam(Vector2(BEAM_END - 120.0, BEAM_Y), Vector2(BEAM_END - 120.0, BEAM_Y - 72.0), WOOD, 6.0)
	# The rope goes from the winch up to the beam, along to the trolley, and down to the hook.
	if _prop("hook") != null:
		Art.rope(self, WINCH + Vector2(-12, -38), Vector2(WINCH.x - 12.0, BEAM_Y), 3.5)
		Art.rope(self, trolley, hook_at, 4.0)
		draw_rect(Rect2(trolley - Vector2(9, 6), Vector2(18, 12)), DARK)
		draw_rect(Rect2(trolley - Vector2(7, 4), Vector2(14, 8)), Color("7a5a48"))
		if not winch.is_loaded():
			draw_texture_rect(_prop("hook"), Rect2(hook_at.x - 8.0, hook_at.y - 36.0, 15.0, 54.0), false)
		else:
			draw_circle(hook_at, 5.0, DARK)
		return
	_beam(trolley, hook_at, Color("f0d9a0"), 3.0)
	_box(Rect2(trolley - Vector2(15, 10), Vector2(30, 20)), Color("c9a25a"))
	draw_circle(hook_at, 8.0, DARK)
	draw_circle(hook_at, 5.5, STEEL)
	if not winch.is_loaded():
		for wide: float in [9.0, 4.5]:
			var col: Color = DARK if wide > 5.0 else Color("f2c230")
			draw_line(hook_at, hook_at + Vector2(0, 14), col, wide)
			draw_arc(hook_at + Vector2(-9, 15), 9.0, -0.3, PI * 0.95, 12, col, wide)


# --- What you'd grab. The shape shows it, as well as the colour. ---

func _draw_marks() -> void:
	if not outline.is_empty():
		var r: Rect2 = outline["rect"]
		_draw_outline(r, outline["fits"])
		if outline.has("tip"):
			_draw_tip(Vector2(r.get_center().x, r.position.y - 22.0), outline["tip"])
	_draw_pipe_aim()
	# A painted hose lights from this layer, over the painting it is part of.
	if trace >= 0 and trace < TRACE_ROUTES.size() and TRACE_ROUTES[trace].size() >= 2 and PIPE_ROUTES[trace].size() < 2:
		_draw_trace(TRACE_ROUTES[trace], trace, _marks)
	# Only what you're using is marked. What's in reach just has its key above it.
	if not lit.is_empty() and is_held and frames:
		_draw_held(lit)
	if not hook_lit.is_empty():
		if frames:
			_draw_lit(hook_lit)
		else:
			_draw_tick(hook_lit)


## Frames round what you're using or about to hook. Off, the screen stays clear and the hook's crate only gets
## four small corner ticks.
var frames: bool = false


func _draw_tick(what: Dictionary) -> void:
	var half: Vector2 = (what["size"] as Vector2) * 0.5 + Vector2.ONE * 3.0
	_marks.draw_set_transform(what["at"], what["turn"], Vector2.ONE)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var p: Vector2 = Vector2(sx, sy) * half
			_marks.draw_polyline(PackedVector2Array([p - Vector2(sx * 6.0, 0), p, p - Vector2(0, sy * 6.0)]), Color(USE_PALE, 0.8), 2.0, true)
	_marks.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Thick corners that breathe in and out, around a soft glow. Only one thing ever has them.
func _draw_lit(what: Dictionary) -> void:
	var half: Vector2 = (what["size"] as Vector2) * 0.5 + Vector2.ONE * (7.0 + 3.0 * sin(_t * 7.0))
	_marks.draw_set_transform(what["at"], what["turn"], Vector2.ONE)
	var r: Rect2 = Rect2(-half, half * 2.0)
	for k: int in 3:
		_marks.draw_rect(r.grow(-2.0 - 3.0 * float(k)), Color(USE, 0.1))
	var arm: Vector2 = Vector2(minf(20.0, half.x * 0.6), minf(20.0, half.y * 0.6))
	for pass_number: int in 2:
		var col: Color = DARK if pass_number == 0 else USE_PALE
		var wide: float = 10.0 if pass_number == 0 else 5.0
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var p: Vector2 = Vector2(sx, sy) * half
				_marks.draw_polyline(PackedVector2Array([p - Vector2(sx * arm.x, 0), p, p - Vector2(0, sy * arm.y)]), col, wide, true)
	_marks.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## What you're holding has a thin, steady line all the way round it.
func _draw_held(what: Dictionary) -> void:
	var half: Vector2 = (what["size"] as Vector2) * 0.5 + Vector2.ONE * 4.0
	_marks.draw_set_transform(what["at"], what["turn"], Vector2.ONE)
	_marks.draw_rect(Rect2(-half, half * 2.0), Color(DARK, 0.7), false, 5.0)
	_marks.draw_rect(Rect2(-half, half * 2.0), USE, false, 2.5)
	_marks.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)



# --- What you build ---

## The space each thing that's been built takes up. Crates can't go there, and nor can anything else you build.
## Crates can go inside the store room, so only its walls count for them.
func built_boxes(for_crates: bool = true) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if flight.boiler_built:
		out.append(boiler_box())
	if flight.room_built:
		var r: Rect2 = room_box()
		if for_crates:
			out.append(Rect2(r.position, Vector2(10, r.size.y)))
			out.append(Rect2(r.end.x - 10.0, r.position.y, 10, r.size.y))
		else:
			out.append(r)
	return out


## Whether a place on the pipe gets a collar: an open end, a bend, a join, or every third cell of a straight run.
func _collar_at(n: Vector2i) -> bool:
	var here: Array[Pipes.Piece] = flight.pipes.pieces_at(n)
	if here.size() != 2:
		return true
	var a: Vector2i = here[0].other(n) - n
	var b: Vector2i = here[1].other(n) - n
	if a != -b:
		return true
	return posmod(n.x if a.y == 0 else n.y, 3) == 0


## The pipe you've laid. Broken pieces spray, and heat moves along them once the boiler's connected.
func _draw_laid() -> void:
	var lit_up: bool = flight.connected()
	for p: Pipes.Piece in flight.pipes.pieces:
		var a: Vector2 = Pipes.at(p.a)
		var b: Vector2 = Pipes.at(p.b)
		_draw_pipe(PackedVector2Array([a, b]), _flow[5], minf(2.5, flight.flow_boiler * 4.0) if lit_up else 0.0, not p.broken)
		if not p.broken:
			# A brass stripe, so pipe you've laid stands out from the ship's own.
			draw_line(a, b, Color("e8b86a", 0.9), 3.0)
		# A collar at the ends, at bends and joins, and every third cell along a straight run, and a band on some of
		# the pieces that are inside, so you can tell them apart. Pipe looks the same as when pieces were longer.
		for n: Vector2i in [p.a, p.b]:
			if _collar_at(n):
				var e: Vector2 = Pipes.at(n)
				draw_circle(e, 8.0, DARK)
				draw_circle(e, 5.5, Color("c9a25a"))
		if p.valve:
			_draw_pipe_valve((a + b) * 0.5, b - a, p.amount, using == "pipe_valve" and using_piece == p)
		elif Pipes.piece_inside(p.a, p.b) and posmod(mini(p.a.x, p.b.x) + mini(p.a.y, p.b.y), 3) == 1:
			var m: Vector2 = (a + b) * 0.5
			var across: Vector2 = (b - a).normalized().orthogonal() * 8.0
			draw_line(m - across, m + across, DARK, 6.0)
			draw_line(m - across, m + across, IRON, 3.0)


## A valve you've built into your pipe. Wide open, its bar runs along the pipe; shut, it crosses it.
func _draw_pipe_valve(m: Vector2, along: Vector2, amount: float, active: bool) -> void:
	_hand_wheel(m, along, amount, active, 15.0)


## The boiler's fire door. Open, it takes heat from the pipe; shut, it doesn't, and slowly goes cold.
func _draw_boiler_door() -> void:
	var c: Vector2 = boiler_door()
	if using == "boiler":
		draw_arc(c, 13.0, 0.0, TAU, 24, USE, 3.0)
	if not flight.boiler_door_open:
		draw_rect(Rect2(c - Vector2(8.5, 8.5), Vector2(17, 17)), DARK)
		draw_rect(Rect2(c - Vector2(7, 7), Vector2(14, 14)), Color("5d5560"))
		draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), DARK, 2.0)
		draw_circle(c + Vector2(4.5, 0), 1.5, Color("f3ead2"))


func boiler_door() -> Vector2:
	return flight.boiler_at + Art.BOILER_FIRE


## A small room with a roof, shelves and an open front. Crates inside can't slide out.
func _draw_room(r: Rect2) -> void:
	var wall: Color = Color("4a3a44").lerp(Color("6a4238"), home_glow)
	_planks(Rect2(r.position + Vector2(8, 10), r.size - Vector2(16, 10)), wall, 22.0, wall.darkened(0.3))
	for k: int in 2:
		var y: float = r.position.y + 34.0 + 30.0 * float(k)
		_beam(Vector2(r.position.x + 12.0, y), Vector2(r.end.x - 12.0, y), WOOD_HI.darkened(0.2), 3.0, 2.0)
	for x: float in [r.position.x + 5.0, r.end.x - 5.0]:
		_beam(Vector2(x, r.end.y), Vector2(x, r.position.y + 8.0), WOOD_HI, 8.0)
	draw_colored_polygon(PackedVector2Array([
		r.position + Vector2(-10, 12), Vector2(r.end.x + 10.0, r.position.y + 12.0),
		Vector2(r.end.x - 6.0, r.position.y - 6.0), r.position + Vector2(6, -6)]), DARK)
	draw_colored_polygon(PackedVector2Array([
		r.position + Vector2(-6, 9), Vector2(r.end.x + 6.0, r.position.y + 9.0),
		Vector2(r.end.x - 8.0, r.position.y - 3.0), r.position + Vector2(8, -3)]), Color("8f5a4f"))
	# The desk, with the ledger open on it.
	var desk: Rect2 = stores_spot()
	_box(Rect2(desk.position + Vector2(0, 18), Vector2(desk.size.x, 8)), _trim("stores", WOOD_HI), 2.0)
	for x: float in [desk.position.x + 4.0, desk.end.x - 8.0]:
		_box(Rect2(x, desk.position.y + 26.0, 4, desk.size.y - 26.0), WOOD_HI, 1.5)
	_box(Rect2(desk.position + Vector2(5, 6), Vector2(desk.size.x - 10.0, 12)), PAPER, 2.0)
	draw_line(desk.position + Vector2(desk.size.x * 0.5, 6), desk.position + Vector2(desk.size.x * 0.5, 18), DARK, 2.0)


## Where something will go. If it fits, it has a bright, steady edge and a tick. If it doesn't, the edge is
## broken, with a cross in the middle, so you can tell without the colours.
func _draw_outline(r: Rect2, fits: bool) -> void:
	var edge: Color = Color("fff4cf") if fits else Color("ff8a7a")
	_marks.draw_rect(r, Color(edge, 0.16 + 0.06 * sin(_t * 6.0)))
	var corners: PackedVector2Array = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
	_marks.draw_polyline(corners, Color(DARK, 0.7), 6.0)
	var c: Vector2 = r.get_center()
	if fits:
		_marks.draw_polyline(corners, edge, 3.0)
		var tick: PackedVector2Array = PackedVector2Array([c + Vector2(-9, 0), c + Vector2(-2, 7), c + Vector2(10, -7)])
		_marks.draw_polyline(tick, DARK, 7.0)
		_marks.draw_polyline(tick, edge, 3.5)
	else:
		for i: int in 4:
			_marks.draw_dashed_line(corners[i], corners[i + 1], edge, 3.0, 7.0)
		_cross(c, edge)


func _cross(c: Vector2, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		_marks.draw_line(c + Vector2(-9, -9 * s), c + Vector2(9, 9 * s), DARK, 7.0)
		_marks.draw_line(c + Vector2(-9, -9 * s), c + Vector2(9, 9 * s), col, 3.5)


## Which way something you're about to build will tip the ship: a little beam that leans, with the heavy end down.
func _draw_tip(under: Vector2, tip: float) -> void:
	var lean: float = clampf(tip, -1.0, 1.0) * 0.35
	var half: Vector2 = Vector2(30, 0).rotated(lean)
	_marks.draw_line(under - half, under + half, DARK, 9.0)
	_marks.draw_line(under - half, under + half, Color("fff4cf"), 4.0)
	_marks.draw_colored_polygon(PackedVector2Array([under + Vector2(-7, 12), under + Vector2(7, 12), under + Vector2(0, 2)]), Color("fff4cf"))
	if absf(tip) > 0.15:
		var low: Vector2 = under + half * signf(tip)
		_marks.draw_circle(low, 7.0, DARK)
		_marks.draw_circle(low, 4.5, Color("f2c230"))


## While you're laying pipe: the next piece, or the one you'd take up, and a pole from your hands to the end.
func _draw_pipe_aim() -> void:
	for i: int in pipe_starts.size():
		var p: Vector2 = pipe_starts[i]
		var r: float = (16.0 if i == 0 else 10.0) + 2.0 * sin(_t * 6.0)
		_marks.draw_arc(p, r, 0.0, TAU, 20, DARK, 7.0 if i == 0 else 5.0)
		_marks.draw_arc(p, r, 0.0, TAU, 20, Color("fff4cf", 1.0 if i == 0 else 0.55), 3.5 if i == 0 else 2.5)
	if pipe_aim.is_empty():
		return
	var end: Vector2 = pipe_aim["end"]
	if pipe_held_by != Vector2.INF and pipe_held_by.distance_to(end) > 40.0:
		_marks.draw_line(pipe_held_by, end, DARK, 5.0)
		_marks.draw_line(pipe_held_by, end, STEEL, 2.5)
	_marks.draw_circle(end, 11.0, DARK)
	_marks.draw_circle(end, 8.0 + 1.5 * sin(_t * 5.0), HOT)
	if not pipe_aim.has("next"):
		return
	var next: Vector2 = pipe_aim["next"]
	var fits: bool = pipe_aim["fits"]
	var col: Color = Color("fff4cf") if fits else Color("ff8a7a")
	if pipe_aim.get("take", false):
		# Taking a piece up: it's crossed through, with an arrow pointing back.
		_marks.draw_line(end, next, Color(DARK, 0.7), 16.0)
		_marks.draw_dashed_line(end, next, col, 5.0, 9.0)
		_arrow_mark(end.lerp(next, 0.6), (next - end).normalized(), col)
		return
	var from: Vector2 = end.move_toward(next, 9.0)
	var to: Vector2 = next.move_toward(end, 4.0)
	_marks.draw_line(from, to, Color(DARK, 0.7), 16.0)
	if fits:
		_marks.draw_line(from, to, Color(col, 0.35 + 0.15 * sin(_t * 7.0)), 10.0)
		_marks.draw_line(from, to, col, 3.0)
		_marks.draw_circle(next, 7.0, DARK)
		_marks.draw_circle(next, 4.5, col)
	else:
		_marks.draw_dashed_line(from, to, col, 4.0, 8.0)
		_cross(end.lerp(next, 0.5), col)


func _arrow_mark(at: Vector2, way: Vector2, col: Color) -> void:
	var side: Vector2 = way.orthogonal() * 10.0
	var pts: PackedVector2Array = PackedVector2Array([at + way * 12.0, at + side, at - side])
	_marks.draw_colored_polygon(pts, DARK)
	_marks.draw_colored_polygon(PackedVector2Array([at + way * 8.0, at + side * 0.6, at - side * 0.6]), col)


## One piece of the painted structure, drawn again over what\'s in front of the rest.
## A painted prop, or null while the ship is still the drawn one.
## The scoop's bell: the painting for the class that's fitted, on the ship you build.
func _scoop() -> Texture2D:
	var cls: String = String(flight.fittings.get("scoop", "d")) if flight != null else "d"
	if BUILT != null and cls != "d" and cls != "" and ResourceLoader.exists("res://pictures/props/scoop_%s.png" % cls):
		return _prop("scoop_" + cls)
	return _prop("scoop")


func _prop(what: String) -> Texture2D:
	if _painted == null:
		return null
	if not _props.has(what):
		_props[what] = load("res://pictures/props/%s.png" % what)
	return _props[what]


## A round painted prop, turned about its middle.
func _spin_prop(tex: Texture2D, c: Vector2, r: float, turn: float, tint: Color = Color.WHITE) -> void:
	draw_set_transform(_fit_off + c * _fit_scale, turn, Vector2.ONE * _fit_scale)
	draw_texture_rect(tex, Rect2(-r, -r, r * 2.0, r * 2.0), false, tint)
	draw_set_transform(_fit_off, 0.0, Vector2.ONE * _fit_scale)


func _draw_painted_part(r: Rect2) -> void:
	var scale_by: Vector2 = _painted.get_size() / PAINTED_AT.size
	draw_texture_rect_region(_painted, r, Rect2((r.position - PAINTED_AT.position) * scale_by, r.size * scale_by))


## Daylight comes down into the hold through the hatch.
func _draw_hold_light() -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(HOLD_HATCH_LEFT, HOLD.position.y), Vector2(HOLD_HATCH_RIGHT, HOLD.position.y),
		Vector2(HOLD_HATCH_RIGHT + 24, HOLD.end.y), Vector2(HOLD_HATCH_LEFT - 8, HOLD.end.y)]), Color(1, 0.94, 0.8, 0.1))
