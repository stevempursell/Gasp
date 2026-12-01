extends RefCounted
## How the ship flies: heat, pipes, lift, weight, height and lean. It doesn't draw anything.
##
## Heat only moves between the tank, the two balloons and the workshop. It comes in through the
## scoop. It leaves when the balloons cool, when the ship climbs, or when the workshop uses it.

const T := preload("res://tuning.gd")

enum Boiler { ON_WRECK, HAULING, HANGING, PLACED }
enum Spot { NONE = -1, ROOF, MIDDLE, SCOOP }

var height: float = T.START_HEIGHT
var climb_speed: float = 0.0
var lean: float = 0.0
var lean_v: float = 0.0

var tank: float = T.START_TANK
var left: float = T.START_BALLOON
var right: float = T.START_BALLOON
var open_left: bool = true
var open_right: bool = true
var open_workshop: bool = false
var diving: bool = false

var boiler: Boiler = Boiler.ON_WRECK
var boiler_share: float = 0.0    # How much of its weight the ship is carrying, from 0 to 1.
var boiler_x: float = 0.0
var spot: Spot = Spot.NONE
var repair: float = 0.0          # Heat the workshop has put into the boiler so far.
var fixed: bool = false

# The cargo and the player. The game updates these.
var cargo_lost: float = 0.0
var cargo_moment: float = 0.0

# How fast heat is moving, for drawing. Positive means away from the tank.
var flow_left: float = 0.0
var flow_right: float = 0.0
var flow_workshop: float = 0.0
var flow_scoop: float = 0.0

# Everything that has come in and gone out, so a check can make sure no heat goes missing.
var total_in: float = 0.0
var total_out: float = 0.0


func copy() -> RefCounted:
	var f: RefCounted = (get_script() as GDScript).new()
	for p: String in ["height", "climb_speed", "lean", "lean_v", "tank", "left", "right", "open_left", "open_right",
			"open_workshop", "diving", "boiler", "boiler_share", "boiler_x", "spot", "repair", "fixed",
			"cargo_lost", "cargo_moment"]:
		f.set(p, get(p))
	return f


func stored() -> float:
	return tank + left + right


func lift_per_heat() -> float:
	return T.FIXED_LIFT if fixed else 1.0


## The height the ship will settle at with the heat that's in the balloons now.
func settle_height() -> float:
	var weight: float = boiler_share * T.BOILER_WEIGHT - cargo_lost * T.CARGO_WEIGHT
	# The air at the bottom is thick enough to hold even a heavy ship.
	return maxf(T.EMPTY_HEIGHT, T.EMPTY_HEIGHT + T.HEIGHT_PER_LIFT * ((left + right) * lift_per_heat() - weight))


func in_storm() -> float:
	return clampf((T.STORM_TOP - height) / T.STORM_DEPTH, 0.0, 1.0)


func repair_cost() -> float:
	return T.REPAIR_COST[spot] if spot >= 0 else T.REPAIR_COST[0]


func repair_left() -> float:
	return 0.0 if fixed else maxf(0.0, repair_cost() - repair)


func workshop_busy() -> bool:
	return boiler == Boiler.PLACED and not fixed


## The scoop catches most when the ship is level and not climbing. It slows down as the tank fills.
func scoop_rate() -> float:
	var level: float = clampf(1.0 - absf(rad_to_deg(lean)) / T.SCOOP_STOPS_AT, 0.25, 1.0)
	# Deeper clouds are hotter, so they can fill the tank further.
	var can_fill: float = T.TANK_FULL * lerpf(T.SHALLOW_FILL, 1.0, in_storm())
	var room: float = 1.0 - pow(clampf(tank / can_fill, 0.0, 1.0), 3.0)
	var boost: float = T.SCOOP_BOOST if fixed and spot == Spot.SCOOP else 1.0
	var rising: float = lerpf(1.0, T.SCOOP_RISING, clampf(climb_speed / 2.0, 0.0, 1.0))
	return T.SCOOP_SPEED * in_storm() * level * rising * room * boost


func step(dt: float) -> void:
	_move_heat(dt)
	var was: float = height
	var target: float = settle_height()
	var want: float = clampf((target - height) * T.DRIFT, -T.TOP_SPEED, T.TOP_SPEED)
	climb_speed = lerpf(climb_speed, want, 1.0 - exp(-T.HEAVE * dt))
	height += climb_speed * dt
	_lose_heat(dt, maxf(0.0, height - was))
	_step_lean(dt)


func _move_heat(dt: float) -> void:
	flow_left = 0.0
	flow_right = 0.0
	flow_workshop = 0.0
	flow_scoop = minf(scoop_rate(), (T.TANK_FULL - tank) / dt)
	tank += flow_scoop * dt
	total_in += flow_scoop * dt
	if diving:
		var space: float = maxf(0.0, (T.TANK_FULL - tank) / dt)
		var out_left: float = minf(T.DRAIN_SPEED, left / dt) if open_left else 0.0
		var out_right: float = minf(T.DRAIN_SPEED, right / dt) if open_right else 0.0
		var fit: float = minf(1.0, space / maxf(0.0001, out_left + out_right))
		flow_left = -out_left * fit
		flow_right = -out_right * fit
		left += flow_left * dt
		right += flow_right * dt
		tank -= (flow_left + flow_right) * dt
	# Dive runs the pipes backwards, towards the tank, so nothing gets heat until you press Rise.
	# Then open branches share what the pipe can carry. If one needs less, the others get the rest.
	var need: Array[float] = [
		(T.BALLOON_FULL - left) / dt if open_left and not diving else 0.0,
		(T.BALLOON_FULL - right) / dt if open_right and not diving else 0.0,
		minf(T.WORKSHOP_SPEED, repair_left() / dt) if open_workshop and workshop_busy() and not diving else 0.0]
	var got: Array[float] = [0.0, 0.0, 0.0]
	var supply: float = minf(T.PIPE_SPEED, tank / dt)
	for pass_number: int in 3:
		var asking: int = 0
		for i: int in 3:
			if need[i] - got[i] > 0.0001:
				asking += 1
		if asking == 0 or supply <= 0.0001:
			break
		var share: float = supply / float(asking)
		for i: int in 3:
			if need[i] - got[i] > 0.0001:
				var more: float = minf(share, need[i] - got[i])
				got[i] += more
				supply -= more
	left += got[0] * dt
	right += got[1] * dt
	repair += got[2] * dt
	tank -= (got[0] + got[1] + got[2]) * dt
	total_out += got[2] * dt
	if not diving:
		flow_left = got[0]
		flow_right = got[1]
	flow_workshop = got[2]
	if workshop_busy() and repair_left() <= 0.001:
		fixed = true


## Climbing cools the balloons. The air is thicker deeper down, so climbing costs more there.
func climb_cost_here() -> float:
	var cost: float = T.CLIMB_COST + maxf(0.0, T.STORM_TOP - height) * T.DEEP_CLIMB_COST
	return cost * (T.FIXED_CLIMB if fixed else 1.0)


func _lose_heat(dt: float, climbed: float) -> void:
	var cold: float = T.COOL_LOW + T.COOL_HIGH * clampf((height - T.STORM_TOP) / 60.0, 0.0, 1.6)
	if fixed:
		cold *= T.FIXED_LOSS
	for side: int in 2:
		var now: float = left if side == 0 else right
		var share: float = now / maxf(0.0001, left + right)
		var lost: float = minf(now, now * cold * dt + climbed * climb_cost_here() * share)
		total_out += lost
		if side == 0:
			left -= lost
		else:
			right -= lost


func _step_lean(dt: float) -> void:
	var lift: float = (left - right) * lift_per_heat() * T.BALLOON_X
	var load: float = boiler_share * T.BOILER_WEIGHT * boiler_x + cargo_moment * T.CARGO_WEIGHT
	var target: float = deg_to_rad(T.MAX_LEAN) * tanh((lift + load) / T.LEAN_WEIGHT)
	lean_v += ((target - lean) * T.LEAN_SPEED * T.LEAN_SPEED - lean_v * 2.0 * T.LEAN_SETTLE * T.LEAN_SPEED) * dt
	lean += lean_v * dt


# --- Looking ahead: what would happen if you pressed Rise now, with the valves as they are? ---

var _look: RefCounted = null
var _look_steps: int = 0
var _look_best: float = 0.0
var _look_spare: float = -1.0

## How high you'd get, and how much heat you'd have left in the tank on reaching the goal (-1 if you wouldn't).
var reach: float = T.START_HEIGHT
var spare: float = -1.0


## Does a little of the work at a time, so it never causes a stutter.
func look_ahead(goal: float, steps: int = 5) -> void:
	if _look == null:
		_look = copy()
		_look.diving = false
		_look_steps = 0
		_look_best = height
		_look_spare = -1.0
	for i: int in steps:
		_look.step(0.25)
		_look_steps += 1
		_look_best = maxf(_look_best, _look.height)
		if _look_spare < 0.0 and _look.height >= goal:
			_look_spare = _look.tank
		if _look_steps >= 280 or (_look_steps > 40 and _look.climb_speed < -0.05):
			reach = _look_best
			spare = _look_spare
			_look = null
			return
