extends RefCounted
## How the ship flies: heat, pipes, lift, weight, speed, lean and damage. It doesn't draw anything.
##
## Heat comes in through the scoop and sits in the tank and the two balloons. It only leaves in the
## ways listed in "Out", and the game shows every one of them.

const T := preload("res://tuning.gd")
const Storm := preload("res://storm.gd")
const Stores := preload("res://stores.gd")
const Pipes := preload("res://pipes.gd")

enum State { FINE, BROKEN }
enum Make { PIPE, PART }
## Everything that can break. The pipes come first.
enum Part { PIPE_LEFT, PIPE_RIGHT, PIPE_SCOOP, PIPE_WORKSHOP, PIPE_BOILER, BURNER_LEFT, BURNER_RIGHT, PROPELLER, SCOOP }
## Every way heat can leave.
enum Out { COOLING, BURNER, PROPELLER, WORKSHOP, LEAK, VENT, BOILER }

## Where the weather can hit the ship, and what might break there.
static var ZONES: Array[Array] = [
	[Vector2(-262, -478), [Part.BURNER_LEFT, Part.PIPE_LEFT]],
	[Vector2(262, -478), [Part.BURNER_RIGHT, Part.PIPE_RIGHT]],
	[Vector2(-500, 60), [Part.PROPELLER, Part.PIPE_LEFT, Part.PIPE_WORKSHOP]],
	[Vector2(0, 150), [Part.PIPE_SCOOP, Part.PIPE_RIGHT, Part.PROPELLER]],
	[Vector2(500, 60), [Part.PIPE_RIGHT, Part.PIPE_SCOOP, Part.BURNER_RIGHT]],
	[Vector2.ZERO, [Part.SCOOP, Part.PIPE_SCOOP]],   # The scoop itself. It moves, so scoop_at() finds it.
]
const SCOOP_ZONE := 5
static var SCOOP_ANCHOR := Vector2(470, 110)
## One gas bag: both halves fill and empty together, and one crank does it.
static var ONE_BAG := false
## What the rooms she was built with weigh (modules.gd). Rooms heavier than those weigh her down.
static var ROOMS_BASE := 0.0
## What the ship you built weighs and what her balloons lift (design.gd), or 0 for the older ships. The heavier she is
## for her balloons, the faster their heat cools away (Steve, 2026-12-21), so a bigger balloon brings more home.
static var BUILT_WEIGHT := 0.0
static var BUILT_LIFT := 0.0
## Whether she carries a sinking weight, which can take her down through the fire (planet.gd).
static var HAS_SINKER := false
const Planet := preload("res://planet.gd")
## What the ship you built has over a bare one (stats.gd), or empty for the older ships.
static var STATS: Dictionary = {}
## The scoop's bolted on. It gathers wherever the ship itself is, so you fly her into the current.
static var SCOOP_FIXED := false
## Whether rough patches throw lightning at the ship. The robot's older checks were written before they did.
static var LIGHTNING := true
## How much breathing time her oxygen tank holds, in seconds. 0 means she has none, and the old cabin air rules apply.
static var AIR_HOLDS := 0.0
## Her ember gas tank (docs/progression-proposal.md, deep gas harvesting), or 0 if she has none. Ember gas scooped
## with the lever on heat goes in it, and the burner, cranked all the way up, burns it for a hard climb.
static var EMBER_HOLDS := 0.0
## Her foul air tank, or 0 if she has none. With the lever on oxygen it catches the foul air before it reaches the
## oxygen tank, until it's full. Foul air is heavy, and the city pays well for it.
static var FOUL_HOLDS := 0.0
## A boiler built into the hull keeps the ship this warm whenever there's heat in the tank, with nothing to lay or
## light. The Second Wind has one. From 0 to 1, on the same scale as a boiler you build yourself.
static var HULL_WARMTH := 0.0
## Which tank she starts with.
static var FIRST_TANK: int = T.START_TANK_KIND

var storm: Storm = Storm.new()

# --- Where the ship is, and how it's moving ---
var x: float = 0.0
var height: float = T.START_HEIGHT
var speed: float = 0.0           # Positive is right.
var climb_speed: float = 0.0
var lean: float = 0.0            # Positive is the right side down.
var lean_v: float = 0.0
var set_speed: float = 0.0       # Where the player left the wheel, from -1 to 1.
var propeller_power: float = 1.0 # How much of the heat the propeller wants is getting there.

# --- Heat. The burners hold each balloon at its setting, as long as there's heat to do it. ---
var tank_kind: int = FIRST_TANK
var tank: float = T.START_TANK
var left: float = T.START_BALLOON
var right: float = T.START_BALLOON
var set_left: float = T.START_BALLOON
var set_right: float = T.START_BALLOON
## How far open the forge's valve is, from 0 (shut) to 1 (wide open). The forge works that much of its full speed.
var workshop_amount: float = 1.0
var open_workshop: bool:
	get:
		return workshop_amount > 0.01
	set(v):
		workshop_amount = 1.0 if v else 0.0
## The boiler's fire door. Shut, the boiler takes no heat from the pipe and slowly goes cold.
var boiler_door_open: bool = true

# --- The scoop ---
var scoop_out: float = 0.0       # 0 is stowed, and 1 is all the way down.
var scoop_dropping: bool = false
var scoop_reeling: bool = false  # Coming all the way in by itself.
var scoop_shut: bool = false     # Knocked shut. Reel it all the way in to open it again.
## The oxygen tank, in seconds of breathing. It only fills from pockets in the storm.
var air_tank: float = 0.0
## Where the valve on the scoop's pipe sends what it gathers: 0 the heat tank, 1 the oxygen tank.
var scoop_to: int = 0
## How stale the oxygen is from heat scooped into it, from 0 to 1. It clears by itself.
var stale: float = 0.0
## What each branch of pipe is carrying, as a share of all the pipes can carry (0 to 1), and how far short of what
## it asked for it's going (0 to 1). In order: left burner, right burner, propeller, forge, boiler.
var branch_load: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var branch_short: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var flow_air: float = 0.0        # Good air reaching the oxygen tank each second.

# --- Damage, parts and pipe ---
var parts: Array[int] = []       # A State for each Part.
## How hard the storm band itself is knocking the ship about, from 0 to 1. Only rough patches do damage.
var buffet: float = 0.0
var rough: float = 0.0           # How hard the weather is hitting the ship, from 0 to 1.
var beating: float = 0.0
var safe_left: float = 0.0
## She's in under a city's bubble, where the weather can't get at her.
var sheltered: bool = false
## Static building up on the ship from a rough patch close by, from 0 to 1. At 1 it strikes.
var charge: float = 0.0
## Strikes the game hasn't shown yet: {"from": where the patch is in the sky, "kind": "hit", "rod" or "battery"}.
var just_struck: Array[Dictionary] = []
var strikes: int = 0
## How many strikes the storm battery has kept, and the lowest the ship has ever been.
var caught: int = 0
var deepest: float = 999.0
## The highest she's been since somebody asked you to climb.
var highest: float = -999.0
## For a job that wants you high and far out: how far east you have to be, and the highest you've been out there.
var far_line: float = INF
var high_out: float = -999.0
## Crowns taken selling goods at a market since a job that asks for it was taken.
var sold: int = 0
## Repair parts fitted to a raft's keel for the job that asks for it.
var patched: int = 0
## The fullest her tank's been since somebody asked you to fill it, from 0 to 1.
var fullest: float = 0.0
## How hot the soup you're carrying for somebody still is, from 1 to 0.
var soup: float = 1.0
## How well each thing you're carrying between the cities has kept (errands.gd), by its job's key, from 1 to 0.
var kept: Dictionary = {}
## Which step you're on of each of the chapters' jobs (chapters.gd), and the hoist's joints you've mended, by their places in the list.
var chapter: Dictionary = {}
var joints: Array[int] = []
## Which band of the storm the ship has reached so far: 0 none, then 1, 2, 3.
var band_reached: int = 0
## How far the sinking weight's been let out, from 0 (wound in) to 1.
var sinker: float = 0.0
## How low that is. The night the storm opens there's a way on down (night.gd), and "way_down" is while it's under her.
var ground: float = Planet.GROUND
var way_down: bool = false
## How fast the air in the shaft is taking her down, in the race to the core. 0 when it isn't.
var draught: float = 0.0
var _held_back: float = 0.0          # She answers the wheel quicker in it too.
## The sail: whether you've let it out, how far out it is, and what the wind's adding to her speed. Rough air takes it in for you.
static var HAS_SAIL: bool = false
const SAIL_TIME := 1.4
const SAIL_BLOWN := 0.35
var sail_up: bool = false
var sail: float = 0.0
var sail_blown: bool = false
var wind: float = 0.0
## She's come to rest in the fire and you've let go of the wheel's down key, so pressing it again lets the weight out.
var may_sink: bool = false
## Bits of fire ice in the scoop, not yet a whole one, and how many whole ones have just come aboard.
var dust: float = 0.0
var just_caught: int = 0
var flow_ice: float = 0.0
## How hard fire ice is coming down on her hull, from 0 to 1.
var hail: float = 0.0
## The same for the diamonds at the core, which do her no harm, and how many have just come aboard.
var ringing: float = 0.0
var gem_dust: float = 0.0
var just_gems: int = 0
var just_broke: Array[int] = []  # The game reads these, says what happened, then empties the list.
var scoop_knocked: bool = false
var queue: Array[int] = []       # What the workshop is making. It works on the first one.
var made: float = 0.0            # Heat that's gone into the first one so far.
## The ship's stores, in the hold. The workshop puts what it makes in here.
var stores: Stores = Stores.new()

# --- The boiler, and the pipe you lay to it ---
var boiler_built: bool = false
var boiler_share: float = 0.0    # How much of its weight the ship is carrying where it's built, from 0 to 1.
var boiler_x: float = 0.0
var near_scoop: bool = false     # Built close enough to the scoop to help it.
var boiler_at: Vector2 = Vector2.ZERO   # The middle of its bottom edge, on the ship.
var room_built: bool = false
## The Breath Bubble machine: it holds a bubble of air round the ship while there's heat in the tank.
var bubble_built: bool = false
## The Sonar set is built, so the scope shows wrecks and rough weather.
var sonar_built: bool = false
## The chart instruments are on the map table, so the logbook has a chart of the voyage.
var chart_built: bool = false
var room_at: Vector2 = Vector2.ZERO
var pipes: Pipes = Pipes.new()
var warmth: float = 0.0          # How much the boiler is helping, from 0 to 1.
## What you've fitted from the wrecks: "tank", "propeller" or "plates". World.UPGRADES says what each is.
var fitted: Dictionary[String, bool] = {}
## The blueprints you've worked out at the forge (tech.gd), and the one you've pinned.
var known: Dictionary[String, bool] = {}
var pinned: String = ""
## Jobs from the rafts (jobs.gd): 1 for taken, 2 for done. And how many you've finished.
var jobs: Dictionary[String, int] = {}
var standing: int = 0
## Money, from job wages and selling goods (sky.gd names it), and what's still owed on the ship. Money isn't carried,
## so it weighs nothing.
var money: int = 0
var debt: int = 0
## What's in each of the ship's room slots below deck (modules.gd): {"room", "class"}, or {} for an empty one.
var rooms: Array[Dictionary] = []
## Her fittings on deck (modules.gd), by kind, with each one's class: {"balloon": "d", ...}. A ship with none has {}.
var fittings: Dictionary = {}
## The ember gas in her tank, how hard it's burning (0 to 1), and how fast it's coming in a second.
var ember: float = 0.0
## How far out she is in the open sky, from 0 by the city to 1 at the far edge. The weather's rougher out there.
var far: float = 0.0
var boost: float = 0.0
var flow_ember: float = 0.0
## The foul air in its tank, and how fast it's coming in a second.
var foul: float = 0.0
var flow_foul: float = 0.0
## How fast the filter room is scrubbing foul air into the oxygen tank, a second.
var flow_filter: float = 0.0
## The best class of module you can cut free from a wreck: 0 none, 1 for D up to 4 for A.
var cut_rank: int = 0

# The cargo and the player. The game updates these.
var cargo_lost: float = 0.0
var cargo_moment: float = 0.0

# How fast heat is moving, for drawing. Positive means away from the tank.
var flow_left: float = 0.0
var flow_right: float = 0.0
var flow_workshop: float = 0.0
var flow_propeller: float = 0.0
var flow_scoop: float = 0.0      # What the scoop is gathering.
var flow_scoop_pipe: float = 0.0 # How much of that reaches the tank end of the pipe.
var flow_vent: float = 0.0
var flow_boiler: float = 0.0     # Heat going along your pipe to the boiler.
## How much of the heat the boiler wants is getting there, from 0 to 1. It's 0 while a valve on its pipe is shut.
var boiler_fed: float = 0.0
var waste_left: float = 0.0      # What a broken burner burns without adding any lift.
var waste_right: float = 0.0
var cooling_left: float = 0.0
var cooling_right: float = 0.0
var leaks: Array[float] = []     # One for each Part.

# Everything that has come in and gone out, so a check can make sure no heat goes missing.
var total_in: float = 0.0
var outs: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


func _init() -> void:
	air_tank = AIR_HOLDS
	parts.resize(Part.size())
	leaks.resize(Part.size())


# --- Questions ---

func tank_holds() -> float:
	return T.TANKS[tank_kind]["holds"] + _room_holds("heat")


## How much oxygen she holds: her own tank, if she has one, and more with a tank room.
func air_holds() -> float:
	return AIR_HOLDS + _room_holds("air") if AIR_HOLDS > 0.0 else 0.0


## How much ember gas she holds: none without a class B tank room or better, unless she's built with a tank.
func ember_holds() -> float:
	return EMBER_HOLDS + _room_holds("ember")


## How much foul air she holds: none without a class C tank room or better, unless she's built with a tank.
func foul_holds() -> float:
	return FOUL_HOLDS + _room_holds("foul")


func _room_holds(gas: String) -> float:
	if not STATS.is_empty():
		return float(STATS[gas])
	return preload("res://modules.gd").tank_room_holds(rooms, gas) if not rooms.is_empty() else 0.0


## With a tank room swapped out, what no longer fits goes.
func _fit_holds() -> void:
	tank = minf(tank, tank_holds())
	air_tank = minf(air_tank, air_holds())
	ember = minf(ember, ember_holds())
	foul = minf(foul, foul_holds())


func tank_weight() -> float:
	return T.TANKS[tank_kind]["weight"] + T.TANKS[tank_kind]["gas_weight"] * tank


## How quick the ship you built is, as a multiple of a bare one.
func _swift() -> float:
	return 1.0 + float(STATS.get("speed", 0.0)) / 100.0


## How fast the ship goes at full speed. The brass propeller is quicker.
func full_speed() -> float:
	return T.FULL_SPEED * _swift() * (T.BRASS_SPEED if fitted.has("propeller") else 1.0)


## Her speed as it's shown in the yard, where 1 is 100%.
func pace() -> float:
	return full_speed() / T.FULL_SPEED


## What the propeller burns at full speed. The brass one needs less.
func propeller_use() -> float:
	return T.PROPELLER_USE * (T.BRASS_USE if fitted.has("propeller") else 1.0)


## How much of a beating it takes to break something. Iron plates take much more.
func breaks_at() -> float:
	return T.BREAKS_AT * (T.PLATES_HOLD if fitted.has("plates") else 1.0) * fitting("plating") * (1.0 + float(STATS.get("tough", 0.0)) / 100.0)


## What one of her fittings does for her, as a multiple of a class D one (modules.gd). 1 if she hasn't got it.
func fitting(kind: String) -> float:
	return preload("res://modules.gd").effect(kind, String(fittings.get(kind, "")))


## Fits something from a wreck. It can't be taken off again.
func fit_upgrade(what: String) -> void:
	fitted[what] = true
	if what == "tank":
		tank_kind = 1


func stored() -> float:
	return tank + left + right


func total_out() -> float:
	var sum: float = 0.0
	for o: float in outs:
		sum += o
	return sum


func lift_per_heat() -> float:
	return (1.0 + T.WARM_LIFT * warmth) * fitting("balloon") * (1.0 + T.EMBER_LIFT * boost)


## The filter room scrubs foul air out of its tank into good air for the oxygen tank, while there's foul air, room in
## the oxygen tank and heat to run it.
func _filter(dt: float) -> void:
	flow_filter = 0.0
	if rooms.is_empty() or foul <= 0.0 or AIR_HOLDS <= 0.0 or air_tank >= air_holds() - 0.5 or tank <= 0.5:
		return
	var rate: float = float(STATS["rate"]) if not STATS.is_empty() else preload("res://modules.gd").filter_rate(rooms)
	if rate <= 0.0:
		return
	var done: float = minf(minf(rate * dt, foul), (air_holds() - air_tank) / T.FILTER_AIR)
	foul -= done
	air_tank = minf(air_holds(), air_tank + done * T.FILTER_AIR)
	tank = maxf(0.0, tank - done * T.FILTER_HEAT)
	flow_filter = done / dt


## The burner's cranked all the way up and there's ember gas to burn.
func boosting() -> bool:
	return ember > 0.01 and ember_holds() > 0.0 and maxf(set_left, set_right) >= T.BALLOON_FULL * 0.97


## How many times faster than usual her balloons lose heat for what she's carrying: no faster until she weighs more
## than T.EASY_LOAD of what they lift, rooms, crates and stores together.
func load_cooling() -> float:
	if BUILT_LIFT <= 0.0:
		return 1.0
	var heavy: float = (BUILT_WEIGHT + maxf(0.0, -cargo_lost)) / BUILT_LIFT
	return 1.0 + T.LOAD_COOLING * maxf(0.0, heavy - T.EASY_LOAD)


func extra_weight() -> float:
	var usual: float = T.TANKS[T.START_TANK_KIND]["weight"] + T.TANKS[T.START_TANK_KIND]["gas_weight"] * T.START_TANK
	var rooms_extra: float = preload("res://modules.gd").weight_all(rooms) - ROOMS_BASE if not rooms.is_empty() else 0.0
	rooms_extra += preload("res://modules.gd").fittings_weight(fittings)
	rooms_extra += foul * T.FOUL_WEIGHT
	return boiler_share * T.BOILER_WEIGHT - cargo_lost * T.CARGO_WEIGHT + tank_weight() - usual + rooms_extra * T.CARGO_WEIGHT


func height_with(balloon_heat: float) -> float:
	return floats_at(balloon_heat) - sinker * (floats_at(0.0) - ground)


## The same with the weight wound in, which is always there for the doing and takes no heat.
func floats_at(balloon_heat: float) -> float:
	# The air at the bottom is thick enough to hold even a heavy ship.
	return maxf(T.EMPTY_HEIGHT, T.EMPTY_HEIGHT + T.HEIGHT_PER_LIFT * (balloon_heat * lift_per_heat() - extra_weight()))


## Sets her balloons to float level at a height, as well as they can hold it.
func trim_to(at: float) -> void:
	var each: float = minf(usable(), ((at - T.EMPTY_HEIGHT) / T.HEIGHT_PER_LIFT + extra_weight()) / lift_per_heat()) * 0.5
	left = maxf(0.0, each)
	right = left
	set_left = left
	set_right = left


func in_storm() -> float:
	return clampf((T.STORM_TOP - height) / T.STORM_DEPTH, 0.0, 1.0)


func broken(part: int) -> bool:
	return parts[part] == State.BROKEN


## How much heat gets through a pipe, and then through whatever is on the end of it.
## "end" is the part there (-1 for none), and "end_works" is how well that part works when it's broken.
func gets_through(pipe: int, end: int = -1, end_works: float = 1.0) -> float:
	var end_broken: bool = end >= 0 and broken(end)
	if broken(pipe) and end_broken:
		return minf(T.BROKEN_PIPE, end_works) * T.BOTH_BROKEN
	if broken(pipe):
		return T.BROKEN_PIPE
	return end_works if end_broken else 1.0


## How much of the heat going up to one side ends up in its balloon.
func burner_gets(side: int) -> float:
	var share: float = gets_through(Part.PIPE_LEFT, Part.BURNER_LEFT, T.BROKEN_BURNER) if side == 0 else gets_through(Part.PIPE_RIGHT, Part.BURNER_RIGHT, T.BROKEN_BURNER)
	return share * (1.0 - boiler_spray())


func boiler_spray() -> float:
	return T.BOILER_SPRAY if connected() and broken(Part.PIPE_BOILER) else 0.0


## How much the boiler can help: 0 if it isn't connected, 1 if it is, or only a little if its pipe is broken.
func boiler_helps() -> float:
	if not connected():
		return 0.0
	return T.BROKEN_BOILER_PIPE if broken(Part.PIPE_BOILER) else 1.0


## The most heat the balloons could have, if everything in the tank went to them now.
func usable() -> float:
	return left + right + tank * (burner_gets(0) + burner_gets(1)) * 0.5


func is_pipe(part: Part) -> bool:
	return part <= Part.PIPE_BOILER


func how_many_broken() -> int:
	return parts.count(State.BROKEN)


func connected() -> bool:
	return boiler_built and pipes.joined()


## Connected, with every valve on the way open, so heat can get to the boiler.
func boiler_open() -> bool:
	return connected() and boiler_door_open and pipes.joined(false, true)


## How warm the boiler is trying to get: as warm as its pipe lets it, if it's getting the heat it needs.
func warmth_wanted() -> float:
	return boiler_helps() * boiler_fed * boiler_throttle()


## How far open the boiler's way is: its door and every valve on its pipe. A half-open valve lets half through.
func boiler_throttle() -> float:
	if not connected() or not boiler_door_open:
		return 0.0
	return pipes.throttle()


## Turns a point on the ship into a place in the sky: how far across, then how high.
func place_of(p: Vector2) -> Vector2:
	var turned: Vector2 = p.rotated(lean) / T.UNIT
	return Vector2(x + turned.x, height - turned.y)


## Where the scoop is, with the sky the right way up. It hangs straight down and trails behind a little.
func scoop_offset() -> Vector2:
	if SCOOP_FIXED:
		return SCOOP_ANCHOR.rotated(lean)
	var trail: float = clampf(speed / T.FULL_SPEED, -1.0, 1.0) * -0.22
	return SCOOP_ANCHOR.rotated(lean) + Vector2(0, scoop_out * T.SCOOP_LENGTH).rotated(-trail)


func scoop_at() -> Vector2:
	var p: Vector2 = scoop_offset() / T.UNIT
	return Vector2(x + p.x, height - p.y)


## The good air an undamaged scoop would gather here.
func scoop_air_here() -> float:
	if scoop_shut or (scoop_out < 0.3 and not SCOOP_FIXED):
		return 0.0
	var at: Vector2 = scoop_at()
	return storm.air_at(at.x, at.y) * (T.WIDE_SCOOP if fitted.has("scoop") else 1.0)


## How much faster stale air is used up: 1 when it's fresh enough not to notice.
func stale_cost() -> float:
	return 1.0 + T.STALE_COST * clampf((stale - T.STALE_FREE) / (1.0 - T.STALE_FREE), 0.0, 1.0)


## What an undamaged scoop would gather here.
func scoop_could_gather() -> float:
	if scoop_shut or (scoop_out < 0.3 and not SCOOP_FIXED):
		return 0.0
	var at: Vector2 = scoop_at()
	var boost: float = lerpf(1.0, T.SCOOP_BOOST, boiler_helps()) if near_scoop else 1.0
	return storm.heat_at(at.x, at.y) * boost * (T.WIDE_SCOOP if fitted.has("scoop") else 1.0)


# --- The wheel, the cranks and the scoop ---

## Sideways changes the speed, and up changes both balloons by the same amount, so the balance stays the same.
func steer(dt: float, sideways: float, up: float) -> void:
	if absf(sideways) > 0.15:
		# It has to stop before it can go the other way.
		var still_turning: bool = set_speed == 0.0 and speed * sideways < -0.35 * absf(sideways) and draught == 0.0
		if not still_turning:
			var was: float = set_speed
			set_speed = clampf(was + sideways * T.SPEED_CHANGE * (3.0 if draught != 0.0 else 1.0) * dt, -1.0, 1.0)
			if was * set_speed < 0.0:
				set_speed = 0.0
	_held_back = clampf(up * signf(draught), 0.0, 1.0)
	if draught != 0.0:
		return
	if up > -0.15 or way_down:
		may_sink = (HAS_SINKER or way_down) and (sinker > 0.0 or height < floats_at(0.0) + Planet.SINK_NEAR) and set_left + set_right < 0.5
	if up > 0.15 and sinker > 0.0:
		sinker = maxf(0.0, sinker - up * dt / Planet.HAUL_TIME)
	elif up < -0.15 and may_sink:
		sinker = minf(1.0, sinker - up * dt / (Planet.SINK_TIME * (floats_at(0.0) - ground) / (floats_at(0.0) - Planet.GROUND)))
	elif absf(up) > 0.15:
		_change_lift(up * T.LIFT_CHANGE * dt)


func _change_lift(change: float) -> void:
	# If the balloons have fallen behind their settings, start from where they are now.
	# Otherwise the wheel would seem to do nothing while the settings caught up.
	var behind: Array[float] = [set_left - left, set_right - right]
	var least: float = behind.min()
	var most: float = behind.max()
	if change < 0.0 and least > 1.5:
		change -= least - 1.5
	elif change > 0.0 and most < -1.5:
		change -= most + 1.5
	elif change > 0.0 and (tank < 0.05 and most > 0.3 or most > 6.0):
		return
	change = clampf(change, -minf(set_left, set_right), T.BALLOON_FULL - maxf(set_left, set_right))
	set_left += change
	set_right += change


## Turns one burner's crank. It stays where it's left.
func crank(side: int, change: float) -> void:
	if ONE_BAG:
		set_left = clampf(set_left + change, 0.0, T.BALLOON_FULL)
		set_right = set_left
	elif side == 0:
		set_left = clampf(set_left + change, 0.0, T.BALLOON_FULL)
	else:
		set_right = clampf(set_right + change, 0.0, T.BALLOON_FULL)


## The scoop goes all the way down by itself.
func lower_scoop() -> void:
	scoop_dropping = true
	scoop_reeling = false


## The scoop comes all the way in by itself.
func reel_scoop() -> void:
	scoop_dropping = false
	scoop_reeling = true


## Whether the scoop is out, or on its way out. The use key reels it in then.
func scoop_going_out() -> bool:
	return scoop_dropping or scoop_out > 0.0 and not scoop_reeling


# --- Repairs, the workshop and laying pipe ---

## Fits a replacement, which is the only way to fix a broken part. The player has already used up the new part or piece of pipe.
func fit_new(part: Part) -> void:
	parts[part] = State.FINE
	# Give players a moment to enjoy it.
	safe_left = T.SAFE_TIME


func add_to_queue(what: Make) -> bool:
	if queue.size() >= T.MOST_QUEUED:
		return false
	queue.append(what)
	return true


## The heat it takes to forge something.
func cost_of(what: int) -> float:
	return T.FORGE[what][1]


# --- Every step ---

func step(dt: float) -> void:
	storm.step(dt)
	storm.look_from(x)
	if not HAS_SINKER and not way_down:
		sinker = 0.0
	_catch_ice(dt)
	deepest = minf(deepest, height)
	highest = maxf(highest, height)
	if x >= far_line:
		high_out = maxf(high_out, height)
	fullest = maxf(fullest, tank / maxf(tank_holds(), 0.001))
	_feel_storm(dt)
	_step_scoop(dt)
	_move_heat(dt)
	_cool(dt)
	if ONE_BAG:
		# It's one bag, so whatever reaches either half spreads through all of it.
		var each: float = (left + right) * 0.5
		left = each
		right = each
		set_right = set_left
	var want: float = warmth_wanted()
	if tank > 0.5:
		want = maxf(want, HULL_WARMTH)
	warmth = move_toward(warmth, want, dt / (T.WARM_UP if want > warmth else T.BOILER_COOLS))
	boost = move_toward(boost, 1.0 if boosting() else 0.0, dt / T.EMBER_RAMP)
	if boost > 0.0:
		ember = maxf(0.0, ember - T.EMBER_BURN * boost * dt)
	_fit_holds()
	_filter(dt)
	_fly(dt)
	_step_lean(dt)


## The scoop catches falling fire ice, whichever way its valve is turned.
func _catch_ice(dt: float) -> void:
	flow_ice = 0.0
	if scoop_shut or (scoop_out < 0.3 and not SCOOP_FIXED):
		return
	var mouth: Vector2 = scoop_at()
	flow_ice = storm.ice_at(mouth.x, mouth.y) * Planet.STREAM_FILL * (T.WIDE_SCOOP if fitted.has("scoop") else 1.0) * (T.BROKEN_SCOOP if broken(Part.SCOOP) else 1.0)
	dust += flow_ice * dt
	while dust >= 1.0:
		dust -= 1.0
		just_caught += 1
	gem_dust += storm.gems_at(mouth.y) * Planet.GEM_FILL * (T.BROKEN_SCOOP if broken(Part.SCOOP) else 1.0) * dt
	while gem_dust >= 1.0:
		gem_dust -= 1.0
		just_gems += 1


func _step_scoop(dt: float) -> void:
	if scoop_dropping:
		scoop_out = minf(1.0, scoop_out + dt / T.SCOOP_DROP_TIME)
		if scoop_out >= 1.0:
			scoop_dropping = false
	elif scoop_reeling:
		scoop_out = maxf(0.0, scoop_out - dt / T.SCOOP_REEL_TIME)
		if scoop_out <= 0.0:
			scoop_reeling = false
			scoop_shut = false


func _fly(dt: float) -> void:
	# On the ship you built, what the boiler gives is in her speed already.
	var warm: float = T.WARM_SPEED * warmth if STATS.is_empty() else 0.0
	var quick: float = (1.0 + warm) * _swift() * (1.0 - T.SCOOP_DULLS * scoop_out)
	var top: float = full_speed() * (T.BROKEN_PROPELLER if broken(Part.PROPELLER) else 1.0) * (1.0 + warm) * (1.0 - T.SCOOP_SLOWS * scoop_out)
	top *= 1.0 + T.CLEAR_AIR * clampf((height - T.STORM_TOP) / 20.0, 0.0, 1.0)
	var turning: bool = propeller_power > 0.05
	var want: float = set_speed * top * propeller_power if turning else 0.0
	speed = lerpf(speed, want, 1.0 - exp(-(T.PUSH * quick * (2.2 if draught != 0.0 else 1.0) if turning else T.COAST) * dt))
	if sail_up and (not HAS_SAIL or rough > SAIL_BLOWN):
		sail_blown = HAS_SAIL
		sail_up = false
	sail = move_toward(sail, 1.0 if sail_up else 0.0, dt / SAIL_TIME)
	wind = lerpf(wind, Planet.wind(height) * (1.0 - storm.hush) * lerpf(Planet.WIND_BARE, Planet.WIND_SAIL, sail), 1.0 - exp(-1.2 * dt))
	x += (speed + wind) * dt
	var up: float = clampf((height_with(left + right) - height) * T.DRIFT, -T.TOP_SPEED, T.TOP_SPEED)
	if draught != 0.0:
		# Pressing the other way holds her back for a bend. Her balloons empty into the tank, and the weight goes down with her.
		up = -draught * (1.0 - 0.5 * _held_back)
		set_left = 0.0
		set_right = 0.0
		sinker = clampf((floats_at(left + right) - height) / (floats_at(0.0) - ground), 0.0, 1.0)
	climb_speed = lerpf(climb_speed, up, 1.0 - exp(-T.HEAVE * quick * dt))
	height += climb_speed * dt


func _lose(way: Out, amount: float) -> void:
	outs[way] += amount

## Pours a bottle of lamp oil into the tank. Returns the heat it added: none if the tank's already full.
func pour_oil() -> float:
	var added: float = minf(tank_holds() * T.LAMP_OIL, tank_holds() - tank)
	if added < tank_holds() * 0.02:
		return 0.0
	tank += added
	return added

## Burns a lump of fire ice in the tank. Returns the heat it gave: none if there's hardly space for any.
func burn_ice() -> float:
	var gave: float = minf(Planet.ICE_HEAT, tank_holds() - tank)
	if gave < Planet.ICE_HEAT * 0.25:
		return 0.0
	tank += gave
	return gave

## Puts heat in the tank. If it's full, the rest comes out of the vent.
func _fill_tank(amount: float) -> void:
	var fits: float = minf(amount, tank_holds() - tank)
	tank += fits
	if amount > fits:
		_lose(Out.VENT, amount - fits)
		flow_vent += amount - fits


func _move_heat(dt: float) -> void:
	flow_vent = 0.0
	flow_ember = 0.0
	flow_foul = 0.0
	leaks.fill(0.0)
	# A broken scoop gathers very little. A broken pipe sprays out most of what's left.
	var could: float = scoop_could_gather()
	# The valve on the scoop's pipe: turned to oxygen, good air goes to its tank, and any heat that comes with it
	# makes the air a little stale. Turned to heat, good air just blows through and is lost.
	flow_air = 0.0
	stale = maxf(0.0, stale - dt / T.STALE_CLEARS)
	var grid: RefCounted = storm.grid
	var mouth: Vector2 = scoop_at()
	if AIR_HOLDS > 0.0 and scoop_to == 1:
		flow_air = scoop_air_here() * (T.BROKEN_SCOOP if broken(Part.SCOOP) else 1.0)
		air_tank = minf(air_holds(), air_tank + flow_air * dt)
		stale = minf(1.0, stale + could * dt * T.STALE_PER_HEAT)
		if grid != null and not scoop_shut and (scoop_out >= 0.3 or SCOOP_FIXED):
			# Foul air spoils the oxygen tank, and what you scoop up is gone from the sky. Her foul air tank catches it
			# first, until it's full.
			var thick: float = storm.foul_at(mouth.x, mouth.y)
			if foul < foul_holds() and thick > 0.02:
				flow_foul = thick * T.FOUL_FILL * (T.BROKEN_SCOOP if broken(Part.SCOOP) else 1.0)
				foul = minf(foul_holds(), foul + flow_foul * dt)
			else:
				stale = minf(1.0, stale + thick * grid.FOUL_STALE * dt)
			grid.drain("oxygen", mouth.x, mouth.y, flow_air * dt / grid.OXYGEN_FULL * grid.DRAIN)
			grid.drain("foul", mouth.x, mouth.y, storm.foul_at(mouth.x, mouth.y) * dt * grid.DRAIN)
		could = 0.0
	elif grid != null and could > 0.0:
		var rich: float = storm.grid.rich("ember", mouth.x, mouth.y)
		grid.drain("ember", mouth.x, mouth.y, rich * dt * grid.DRAIN)
		# Ember gas fills its own tank as well as burning hot on the way in.
		if ember_holds() > 0.0 and rich > 0.02:
			flow_ember = rich * T.EMBER_FILL * (T.BROKEN_SCOOP if broken(Part.SCOOP) else 1.0)
			ember = minf(ember_holds(), ember + flow_ember * dt)
	flow_scoop = could * (T.BROKEN_SCOOP if broken(Part.SCOOP) else 1.0)
	flow_scoop_pipe = could * gets_through(Part.PIPE_SCOOP, Part.SCOOP, T.BROKEN_SCOOP)
	total_in += flow_scoop * dt
	_spray(Part.PIPE_SCOOP, (flow_scoop - flow_scoop_pipe) * dt, dt)
	_fill_tank(flow_scoop_pipe * dt)

	# Balloons set lower than they are send heat back to the tank. A broken pipe sprays most of it out.
	var most: float = T.BURNER_SPEED * dt
	var back_left: float = clampf(left - set_left, 0.0, most)
	var back_right: float = clampf(right - set_right, 0.0, most)
	left -= back_left
	right -= back_right
	for row: Array in [[Part.PIPE_LEFT, back_left], [Part.PIPE_RIGHT, back_right]]:
		var arrives: float = float(row[1]) * gets_through(row[0])
		_spray(row[0], float(row[1]) - arrives, dt)
		_fill_tank(arrives)
	flow_vent /= dt

	# Everything else shares what the pipes can carry. If one needs less, the others get the rest.
	# Broken parts need more heat to do the same job, and they can only take it so fast.
	var working: bool = open_workshop and not queue.is_empty()
	var shop_gets: float = gets_through(Part.PIPE_WORKSHOP)
	var propeller: float = propeller_use() * (T.PROPELLER_WASTE if broken(Part.PROPELLER) else 1.0)
	var feeding: bool = boiler_open()
	var throttle: float = boiler_throttle()
	# A better burner heats the balloon faster.
	var hot: float = most * fitting("burner")
	var need: Array[float] = [
		clampf((set_left - left) / burner_gets(0), 0.0, hot),
		clampf((set_right - right) / burner_gets(1), 0.0, hot),
		propeller * absf(set_speed) * dt,
		minf(T.WORKSHOP_SPEED * workshop_amount * dt, (cost_of(queue[0]) - made) / shop_gets) if working else 0.0,
		T.BOILER_USE * throttle * dt if feeding else 0.0]
	var got: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var supply: float = minf(T.PIPE_SPEED * dt, tank)
	for pass_number: int in 5:
		var asking: int = 0
		for i: int in 5:
			if need[i] - got[i] > 0.000001:
				asking += 1
		if asking == 0 or supply <= 0.000001:
			break
		var share: float = supply / float(asking)
		for i: int in 5:
			if need[i] - got[i] > 0.000001:
				var more: float = minf(share, need[i] - got[i])
				got[i] += more
				supply -= more
	for i: int in 5:
		var load: float = got[i] / (T.PIPE_SPEED * dt)
		var short: float = 1.0 - got[i] / need[i] if need[i] > 0.000001 else 0.0
		branch_load[i] = lerpf(branch_load[i], load, 1.0 - exp(-6.0 * dt))
		branch_short[i] = lerpf(branch_short[i], short, 1.0 - exp(-6.0 * dt))
	tank -= got[0] + got[1] + got[2] + got[3] + got[4]
	left += got[0] * burner_gets(0)
	right += got[1] * burner_gets(1)
	waste_left = _send_up(Part.PIPE_LEFT, Part.BURNER_LEFT, got[0], dt)
	waste_right = _send_up(Part.PIPE_RIGHT, Part.BURNER_RIGHT, got[1], dt)
	made += got[3] * shop_gets
	_spray(Part.PIPE_WORKSHOP, got[3] * (1.0 - shop_gets), dt)
	_lose(Out.PROPELLER, got[2])
	_lose(Out.WORKSHOP, got[3] * shop_gets)
	# The boiler burns what it gets to warm the ship. A broken piece of its pipe sprays most of it out on the way.
	var boiler_gets: float = T.BROKEN_PIPE if broken(Part.PIPE_BOILER) else 1.0
	_spray(Part.PIPE_BOILER, got[4] * (1.0 - boiler_gets), dt)
	_lose(Out.BOILER, got[4] * boiler_gets)
	var fed: float = got[4] / need[4] if need[4] > 0.0 else 0.0
	boiler_fed = lerpf(boiler_fed, fed, 1.0 - exp(-4.0 * dt))
	flow_left = (got[0] - back_left) / dt
	flow_right = (got[1] - back_right) / dt
	flow_boiler = got[4] / dt
	flow_propeller = got[2] / dt
	flow_workshop = got[3] / dt
	var power: float = got[2] / need[2] if need[2] > 0.0 else 1.0
	propeller_power = lerpf(propeller_power, power, 1.0 - exp(-3.0 * dt))
	if working and made >= cost_of(queue[0]) - 0.0001:
		var what: int = queue.pop_front()
		stores.add("pipe" if what == Make.PIPE else "part", T.FORGE[what][2])
		made = 0.0


## Heat spraying out of a broken pipe. It only happens while heat is moving through it.
func _spray(pipe: Part, amount: float, dt: float) -> void:
	if amount > 0.0:
		leaks[pipe] += amount / dt
		_lose(Out.LEAK, amount)


## Accounts for everything that went up to one side but didn't reach the balloon: what the boiler's pipe and this
## side's pipe sprayed out, and what a broken burner wasted. Returns the burner's share each second.
func _send_up(pipe: Part, burner: Part, amount: float, dt: float) -> float:
	_spray(Part.PIPE_BOILER, amount * boiler_spray(), dt)
	var rest: float = amount * (1.0 - boiler_spray())
	var arrives: float = rest * gets_through(pipe, burner, T.BROKEN_BURNER)
	var at_burner: float = arrives / (T.BROKEN_BURNER if broken(burner) else 1.0)
	_spray(pipe, rest - at_burner, dt)
	_lose(Out.BURNER, at_burner - arrives)
	return (at_burner - arrives) / dt


func _cool(dt: float) -> void:
	var cold: float = T.COOL_LOW + T.COOL_HIGH * clampf((height - T.STORM_TOP) / 60.0, 0.0, 1.6)
	cold *= lerpf(1.0, T.WARM_COOLING, warmth) * load_cooling() * storm.sky("cold", x)
	cooling_left = left * cold
	cooling_right = right * cold
	left -= cooling_left * dt
	right -= cooling_right * dt
	_lose(Out.COOLING, (cooling_left + cooling_right) * dt)


func _step_lean(dt: float) -> void:
	var lift: float = (left - right) * lift_per_heat() * T.BALLOON_X
	var load: float = boiler_share * T.BOILER_WEIGHT * boiler_x + cargo_moment * T.CARGO_WEIGHT + tank_moment
	var target: float = deg_to_rad(T.MAX_LEAN) * tanh((lift + load) / T.LEAN_WEIGHT)
	lean_v += ((target - lean) * T.LEAN_SPEED * T.LEAN_SPEED - lean_v * 2.0 * T.LEAN_SETTLE * T.LEAN_SPEED) * dt
	lean += lean_v * dt
	var limit: float = deg_to_rad(T.GUST_LEAN)
	if absf(lean) > limit:
		lean = clampf(lean, -limit, limit)
		lean_v *= 0.5


## How much the tank tips the ship. The game sets this, because it knows where the tank is.
var tank_moment: float = 0.0


# --- Rough weather ---

func _feel_storm(dt: float) -> void:
	rough = 0.0
	ringing = storm.gems_at(height)
	if sheltered:
		buffet = 0.0
		hail = 0.0
		charge = maxf(0.0, charge - dt / T.STRIKE_FADES)
		beating = maxf(0.0, beating - T.CALMS_DOWN * dt)
		return
	# The deeper into the band, the harder it knocks you, in gusts that come and go. It pushes as much one way as
	# the other, so it never carries the ship off, and it never breaks anything.
	var deep: float = in_storm()
	var gust: float = 0.5 + 0.5 * sin(storm.time * 0.7) * sin(storm.time * 0.23 + 1.0)
	# Under the fire it's nearly still.
	buffet = pow(deep, 1.5) * (0.35 + 0.65 * gust) * (1.0 - 0.85 * Planet.under(height)) * (1.0 - storm.hush)
	lean_v += (sin(storm.time * 5.3) + sin(storm.time * 8.9 + 2.0) * 0.6) * T.BAND_TIP * buffet * dt
	climb_speed += sin(storm.time * 3.1 + 0.7) * T.BAND_SHOVE * buffet * dt
	speed += sin(storm.time * 2.3) * T.BAND_SHOVE * 0.6 * buffet * dt
	safe_left = maxf(0.0, safe_left - dt)
	var zone: int = -1
	for p: Storm.Patch in storm.patches:
		if absf(Storm.gap(p.x, x)) > p.r + 30.0 or absf(height - p.h) > p.r + 30.0:
			continue
		# Find the part of the ship this patch is hitting hardest.
		var worst: float = 0.0
		var worst_zone: int = -1
		var away: Vector2 = Vector2.ZERO
		for z: int in ZONES.size():
			if z == SCOOP_ZONE and scoop_out < 0.3:
				continue
			var at: Vector2 = scoop_at() if z == SCOOP_ZONE else place_of(ZONES[z][0])
			var off: Vector2 = Vector2(Storm.gap(p.x, at.x), at.y - p.h)
			var hit: float = clampf((p.r - off.length()) / (p.r * 0.6), 0.0, 1.0)
			if hit > worst:
				worst = hit
				worst_zone = z
				away = off.normalized()
		if worst_zone < 0:
			continue
		var local: Vector2 = scoop_offset() if worst_zone == SCOOP_ZONE else ZONES[worst_zone][0]
		speed += away.x * T.SHOVE * worst * dt
		climb_speed += away.y * T.SHOVE * worst * dt
		var twist: float = (-local.x * away.y - local.y * away.x) / 500.0
		lean_v += (clampf(twist, -1.0, 1.0) + sin(storm.time * 6.5) * 0.45) * T.TIP * worst * dt
		if worst > rough:
			rough = worst
			zone = worst_zone
	_feel_lightning(dt)
	hail = storm.ice_at(x, height)
	if hail > 0.05:
		beating += hail * Planet.STREAM_HURT * dt
		if beating > breaks_at() and safe_left <= 0.0:
			_break_something(randi() % SCOOP_ZONE)
		return
	if zone < 0:
		beating = maxf(0.0, beating - T.CALMS_DOWN * dt)
		return
	if scoop_out > 0.3 and not scoop_shut and (zone == SCOOP_ZONE and rough > 0.3 or rough > 0.75):
		scoop_shut = true
		scoop_knocked = true
	# Going faster, going deeper, or leaving the scoop out makes a hit worse.
	var hard: float = 0.5 + 0.5 * absf(speed) / full_speed() + 0.35 * scoop_out + 0.4 * in_storm()
	hard *= 1.0 + T.FAR_ROUGH * far
	beating += rough * hard * dt
	if beating > breaks_at() and safe_left <= 0.0:
		_break_something(zone)


## Where a city's great lightning rod is, while she's close enough for it to take her strikes. main.gd sets it each moment.
var shelter: Vector2 = Vector2.INF


## Lightning. Close to a rough patch the ship charges up, and at full charge the patch strikes her. With nothing
## fitted, a strike knocks heat out of the tank and shakes her most of the way to breaking something. A lightning
## rod takes it harmlessly, and a battery behind the rod keeps it as heat.
func _feel_lightning(dt: float) -> void:
	var near: float = 0.0
	var from: Vector2 = Vector2.ZERO
	if LIGHTNING:
		for p: Storm.Patch in storm.patches:
			var off: Vector2 = Vector2(Storm.gap(p.x, x), height - p.h)
			var n: float = clampf((p.r * T.STRIKE_REACH - off.length()) / (p.r * (T.STRIKE_REACH - 1.0)), 0.0, 1.0)
			if n > near:
				near = n
				from = Vector2(p.x, p.h)
	if near <= 0.0:
		charge = maxf(0.0, charge - dt / T.STRIKE_FADES)
		return
	charge += near * dt / T.STRIKE_EVERY * storm.sky("strike", x)
	if charge < 1.0:
		return
	charge = 0.0
	# Close under a city's great rod, the strike goes there and not to her.
	if shelter != Vector2.INF:
		just_struck.append({"from": from, "kind": "city", "heat": 0.0})
		return
	strikes += 1
	var kind: String = "hit"
	var keeps: float = float(STATS.get("strike", 0.0)) * (T.ROD_FEEDS if fitted.has("rod") else 1.0) + (T.STRIKE_GAIN if fitted.has("battery") and fitted.has("rod") else 0.0)
	if keeps > 0.0:
		kind = "battery"
		caught += 1
		tank = minf(tank_holds(), tank + keeps)
	elif fitted.has("rod"):
		kind = "rod"
	else:
		tank = maxf(0.0, tank - T.STRIKE_HEAT)
		beating += breaks_at() * T.STRIKE_BEATING
		if beating > breaks_at() and safe_left <= 0.0:
			_break_something(randi() % ZONES.size())
	just_struck.append({"from": from, "kind": kind, "heat": keeps})


## Breaks the first thing in this part of the ship that isn't already broken.
func _break_something(zone: int) -> void:
	if how_many_broken() >= T.MOST_BROKEN:
		return
	var choices: Array = (ZONES[zone][1] as Array).duplicate()
	var exposed: Pipes.Piece = _exposed_pipe(zone)
	if exposed != null:
		choices.push_front(Part.PIPE_BOILER)
	for p: int in choices:
		if parts[p] != State.BROKEN:
			if p == Part.PIPE_BOILER:
				exposed.broken = true
			break_part(p)
			beating = 0.0
			safe_left = T.SAFE_TIME
			return


## A piece of the boiler's pipe that's outside, in this part of the ship. Pipe inside is safe from storms.
func _exposed_pipe(zone: int) -> Pipes.Piece:
	if not connected() or zone == SCOOP_ZONE:
		return null
	for p: Pipes.Piece in pipes.pieces:
		if p.broken or Pipes.piece_inside(p.a, p.b):
			continue
		var mid: Vector2 = (Pipes.at(p.a) + Pipes.at(p.b)) * 0.5
		var closest: int = 0
		for z: int in SCOOP_ZONE:
			if mid.distance_to(ZONES[z][0]) < mid.distance_to(ZONES[closest][0]):
				closest = z
		if closest == zone:
			return p
	return null


## The broken piece of the boiler's pipe, or null.
func broken_pipe() -> Pipes.Piece:
	for p: Pipes.Piece in pipes.pieces:
		if p.broken:
			return p
	return null


func break_part(part: int) -> void:
	parts[part] = State.BROKEN
	# The boiler's pipe breaks in one place: outside if any of it is, or anywhere if it's all inside.
	if part == Part.PIPE_BOILER and broken_pipe() == null and not pipes.pieces.is_empty():
		var which: Pipes.Piece = pipes.pieces[pipes.pieces.size() >> 1]
		for p: Pipes.Piece in pipes.pieces:
			if not Pipes.piece_inside(p.a, p.b):
				which = p
		which.broken = true
	just_broke.append(part)


# --- Looking ahead ---

## The highest the ship could be by the time it got to a place this far across, using all its heat.
## It allows for the balloons cooling, the propeller running and anything that's broken, but not for the weather.
func reach(goal_x: float) -> float:
	var gets: float = (burner_gets(0) + burner_gets(1)) * 0.5
	var slow: float = T.BROKEN_PROPELLER if broken(Part.PROPELLER) else 1.0
	var hungry: float = T.PROPELLER_WASTE if broken(Part.PROPELLER) else 1.0
	var crossing: float = absf(goal_x - x) / (full_speed() * slow)
	var boiler: float = T.BOILER_USE * boiler_throttle() * crossing if boiler_open() else 0.0
	var spare: float = maxf(0.0, tank - propeller_use() * hungry * crossing - boiler)
	var lighter: float = T.TANKS[tank_kind]["gas_weight"] * tank
	var top: float = floats_at(minf(usable(), T.BALLOON_FULL * 2.0))
	for i: int in 2:
		var seconds: float = maxf(crossing + 4.0, absf(top - height) / 6.0)
		var cold: float = T.COOL_LOW + T.COOL_HIGH * clampf((maxf(top, height) - T.STORM_TOP) / 60.0, 0.0, 1.6)
		cold *= lerpf(1.0, T.WARM_COOLING, warmth) * load_cooling() * (storm.sky("cold", x) + storm.sky("cold", goal_x)) * 0.5
		var left_over: float = (left + right + spare * gets) * exp(-cold * seconds)
		# With the tank emptied into the balloons, the ship is a bit lighter too.
		top = floats_at(minf(left_over, T.BALLOON_FULL * 2.0) + lighter)
	return top


## The least heat in the tank that would still get her up to a place this far across, or -1 if even a full tank
## wouldn't. It allows for what reach() does.
func heat_to_reach(goal: Vector2) -> float:
	var keep: float = tank
	tank = tank_holds()
	if reach(goal.x) < goal.y:
		tank = keep
		return -1.0
	var lo: float = 0.0
	var hi: float = tank_holds()
	for i: int in 12:
		tank = (lo + hi) * 0.5
		if reach(goal.x) >= goal.y:
			hi = tank
		else:
			lo = tank
	tank = keep
	return hi


## The same, if everything broken had been replaced. It doesn't allow for the heat that would take.
func reach_if_fixed(goal_x: float) -> float:
	var keep: Array[int] = parts.duplicate()
	parts.fill(State.FINE)
	var top: float = reach(goal_x)
	parts = keep
	return top


# --- The winch ---

## Where the boiler has to be, in pixels from the middle of the ship with the sky the right way up.
static var WINCH_REACH := Rect2(500, -480, 780, 720)
