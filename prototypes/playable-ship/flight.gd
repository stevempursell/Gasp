extends RefCounted
## How the ship flies: heat, pipes, lift, weight, speed, lean and damage. It doesn't draw anything.
##
## Heat comes in through the scoop and sits in the tank and the two balloons. It only leaves in the
## ways listed in "Out", and the game shows every one of them.

const T := preload("res://tuning.gd")
const Storm := preload("res://storm.gd")

enum Boiler { ON_WRECK, HAULING, HANGING, PLACED }
enum Spot { NONE = -1, ROOF, MIDDLE, SCOOP }
enum Route { NONE = -1, OUTSIDE, INSIDE }
enum State { FINE, PATCHED, BROKEN }
enum Make { PIPE, PART }
## Everything that can break. The pipes come first.
enum Part { PIPE_LEFT, PIPE_RIGHT, PIPE_SCOOP, PIPE_WORKSHOP, PIPE_BOILER, BURNER_LEFT, BURNER_RIGHT, PROPELLER, SCOOP }
## Every way heat can leave.
enum Out { COOLING, PROPELLER, WORKSHOP, LEAK, VENT }

## Where the weather can hit the ship, and what might break there.
const ZONES: Array[Array] = [
	[Vector2(-262, -478), [Part.BURNER_LEFT, Part.PIPE_LEFT]],
	[Vector2(262, -478), [Part.BURNER_RIGHT, Part.PIPE_RIGHT]],
	[Vector2(-500, 60), [Part.PROPELLER, Part.PIPE_LEFT, Part.PIPE_WORKSHOP]],
	[Vector2(0, 150), [Part.PIPE_SCOOP, Part.PIPE_RIGHT, Part.PROPELLER]],
	[Vector2(500, 60), [Part.PIPE_RIGHT, Part.PIPE_SCOOP, Part.BURNER_RIGHT]],
	[Vector2.ZERO, [Part.SCOOP, Part.PIPE_SCOOP]],   # The scoop itself. It moves, so scoop_at() finds it.
]
const SCOOP_ZONE := 5
const SCOOP_ANCHOR := Vector2(470, 110)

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
var tank_kind: int = T.START_TANK_KIND
var tank: float = T.START_TANK
var left: float = T.START_BALLOON
var right: float = T.START_BALLOON
var set_left: float = T.START_BALLOON
var set_right: float = T.START_BALLOON
var open_workshop: bool = true

# --- The scoop ---
var scoop_out: float = 0.0       # 0 is stowed, and 1 is all the way down.
var scoop_dropping: bool = false
var scoop_shut: bool = false     # Knocked shut. Reel it all the way in to open it again.

# --- Damage, parts and pipe ---
var parts: Array[int] = []       # A State for each Part.
var rough: float = 0.0           # How hard the weather is hitting the ship, from 0 to 1.
var beating: float = 0.0
var safe_left: float = 0.0
var just_broke: Array[int] = []  # The game reads these, says what happened, then empties the list.
var scoop_knocked: bool = false
var queue: Array[int] = []       # What the workshop is making. It works on the first one.
var made: float = 0.0            # Heat that's gone into the first one so far.
var rack_pipes: int = 0
var rack_parts: int = 0

# --- The boiler ---
var boiler: Boiler = Boiler.ON_WRECK
var boiler_share: float = 0.0    # How much of its weight the ship is carrying, from 0 to 1.
var boiler_x: float = 0.0
var spot: Spot = Spot.NONE
var route: Route = Route.NONE
var laid: int = 0
var warmth: float = 0.0          # How much the boiler is helping, from 0 to 1.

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
var cooling_left: float = 0.0
var cooling_right: float = 0.0
var leaks: Array[float] = []     # One for each Part.

# Everything that has come in and gone out, so a check can make sure no heat goes missing.
var total_in: float = 0.0
var outs: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]


func _init() -> void:
	parts.resize(Part.size())
	leaks.resize(Part.size())


# --- Questions ---

func tank_holds() -> float:
	return T.TANKS[tank_kind]["holds"]


func tank_weight() -> float:
	return T.TANKS[tank_kind]["weight"] + T.TANKS[tank_kind]["gas_weight"] * tank


func stored() -> float:
	return tank + left + right


func total_out() -> float:
	var sum: float = 0.0
	for o: float in outs:
		sum += o
	return sum


func lift_per_heat() -> float:
	return 1.0 + T.WARM_LIFT * warmth


func extra_weight() -> float:
	var usual: float = T.TANKS[T.START_TANK_KIND]["weight"] + T.TANKS[T.START_TANK_KIND]["gas_weight"] * T.START_TANK
	return boiler_share * T.BOILER_WEIGHT - cargo_lost * T.CARGO_WEIGHT + tank_weight() - usual


func height_with(balloon_heat: float) -> float:
	# The air at the bottom is thick enough to hold even a heavy ship.
	return maxf(T.EMPTY_HEIGHT, T.EMPTY_HEIGHT + T.HEIGHT_PER_LIFT * (balloon_heat * lift_per_heat() - extra_weight()))


func in_storm() -> float:
	return clampf((T.STORM_TOP - height) / T.STORM_DEPTH, 0.0, 1.0)


func works(part: Part) -> float:
	match parts[part]:
		State.BROKEN:
			return 0.0
		State.PATCHED:
			return T.PATCH_WORKS
	return 1.0


func is_pipe(part: Part) -> bool:
	return part <= Part.PIPE_BOILER


func how_many_broken() -> int:
	return parts.count(State.BROKEN)


func pieces_for(a_route: Route) -> int:
	return T.ROUTE_PIECES[maxi(0, spot)][a_route] if a_route >= 0 else 0


func connected() -> bool:
	return boiler == Boiler.PLACED and route != Route.NONE and laid >= pieces_for(route)


## Turns a point on the ship into a place in the sky: how far across, then how high.
func place_of(p: Vector2) -> Vector2:
	var turned: Vector2 = p.rotated(lean) / T.UNIT
	return Vector2(x + turned.x, height - turned.y)


## Where the scoop is, with the sky the right way up. It hangs straight down and trails behind a little.
func scoop_offset() -> Vector2:
	var trail: float = clampf(speed / T.FULL_SPEED, -1.0, 1.0) * -0.22
	return SCOOP_ANCHOR.rotated(lean) + Vector2(0, scoop_out * T.SCOOP_LENGTH).rotated(-trail)


func scoop_at() -> Vector2:
	var p: Vector2 = scoop_offset() / T.UNIT
	return Vector2(x + p.x, height - p.y)


func scoop_rate() -> float:
	if scoop_out < 0.3 or scoop_shut:
		return 0.0
	var at: Vector2 = scoop_at()
	var boost: float = T.SCOOP_BOOST if connected() and works(Part.PIPE_BOILER) > 0.0 and spot == Spot.SCOOP else 1.0
	return storm.heat_at(at.x, at.y) * works(Part.SCOOP) * boost


# --- The wheel, the cranks and the scoop ---

## Sideways changes the speed, and up changes both balloons by the same amount, so the balance stays the same.
func steer(dt: float, sideways: float, up: float) -> void:
	if absf(sideways) > 0.15:
		# It has to stop before it can go the other way.
		var still_turning: bool = set_speed == 0.0 and speed * sideways < -0.35 * absf(sideways)
		if not still_turning:
			var was: float = set_speed
			set_speed = clampf(was + sideways * T.SPEED_CHANGE * dt, -1.0, 1.0)
			if was * set_speed < 0.0:
				set_speed = 0.0
	if absf(up) > 0.15:
		_change_lift(up * T.LIFT_CHANGE * dt)


func _can_flow(side: int) -> bool:
	if side == 0:
		return works(Part.PIPE_LEFT) > 0.0 and works(Part.BURNER_LEFT) > 0.0
	return works(Part.PIPE_RIGHT) > 0.0 and works(Part.BURNER_RIGHT) > 0.0


func _change_lift(change: float) -> void:
	# If the balloons have fallen behind their settings, start from where they are now.
	# Otherwise the wheel would seem to do nothing while the settings caught up.
	var behind: Array[float] = []
	for side: int in 2:
		if _can_flow(side):
			behind.append(set_left - left if side == 0 else set_right - right)
	if behind.is_empty():
		return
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
	if side == 0:
		set_left = clampf(set_left + change, 0.0, T.BALLOON_FULL)
	else:
		set_right = clampf(set_right + change, 0.0, T.BALLOON_FULL)


func lower_scoop() -> void:
	scoop_dropping = true


func reel_scoop(dt: float) -> void:
	scoop_dropping = false
	scoop_out = maxf(0.0, scoop_out - dt / T.SCOOP_REEL_TIME)
	if scoop_out <= 0.0:
		scoop_shut = false


# --- Repairs, the workshop and laying pipe ---

## A quick patch. It's free, and it works anywhere, however bad things are.
func patch(part: Part) -> void:
	if parts[part] == State.BROKEN:
		parts[part] = State.PATCHED


## A proper repair. The player has already used up the new part or piece of pipe.
func fit_new(part: Part) -> void:
	parts[part] = State.FINE


func add_to_queue(what: Make) -> bool:
	if queue.size() >= T.MOST_QUEUED:
		return false
	queue.append(what)
	return true


func cost_of(what: int) -> float:
	return T.PIPE_COST if what == Make.PIPE else T.PART_COST


## Choosing a route, or changing to the other one. Returns the pieces that come back.
func choose_route(new_route: Route) -> int:
	var back: int = laid
	route = new_route
	laid = 0
	parts[Part.PIPE_BOILER] = State.FINE
	return back


# --- Every step ---

func step(dt: float) -> void:
	storm.step(dt)
	_feel_storm(dt)
	_step_scoop(dt)
	_move_heat(dt)
	_cool(dt)
	var helping: float = works(Part.PIPE_BOILER) if connected() else 0.0
	warmth = move_toward(warmth, helping, dt / T.WARM_UP)
	_fly(dt)
	_step_lean(dt)


func _step_scoop(dt: float) -> void:
	if scoop_dropping:
		scoop_out = minf(1.0, scoop_out + dt / T.SCOOP_DROP_TIME)
		if scoop_out >= 1.0:
			scoop_dropping = false


func _fly(dt: float) -> void:
	var quick: float = (1.0 + T.WARM_SPEED * warmth) * (1.0 - T.SCOOP_DULLS * scoop_out)
	var top: float = T.FULL_SPEED * works(Part.PROPELLER) * (1.0 + T.WARM_SPEED * warmth) * (1.0 - T.SCOOP_SLOWS * scoop_out)
	top *= 1.0 + T.CLEAR_AIR * clampf((height - T.STORM_TOP) / 20.0, 0.0, 1.0)
	var turning: bool = propeller_power > 0.05 and works(Part.PROPELLER) > 0.0
	var want: float = set_speed * top * propeller_power if turning else 0.0
	speed = lerpf(speed, want, 1.0 - exp(-(T.PUSH * quick if turning else T.COAST) * dt))
	x += speed * dt
	var up: float = clampf((height_with(left + right) - height) * T.DRIFT, -T.TOP_SPEED, T.TOP_SPEED)
	climb_speed = lerpf(climb_speed, up, 1.0 - exp(-T.HEAVE * quick * dt))
	height += climb_speed * dt


func _lose(way: Out, amount: float) -> void:
	outs[way] += amount


## Puts heat in the tank. If it's full, the rest comes out of the vent.
func _fill_tank(amount: float) -> void:
	var fits: float = minf(amount, tank_holds() - tank)
	tank += fits
	if amount > fits:
		_lose(Out.VENT, amount - fits)
		flow_vent += amount - fits


func _move_heat(dt: float) -> void:
	flow_vent = 0.0
	flow_scoop = scoop_rate()
	flow_scoop_pipe = flow_scoop if parts[Part.PIPE_SCOOP] == State.FINE else minf(flow_scoop, T.PATCHED_PIPE)
	total_in += flow_scoop * dt
	for p: int in Part.size():
		leaks[p] = 0.0
	if parts[Part.PIPE_SCOOP] == State.BROKEN:
		flow_scoop_pipe = 0.0
		leaks[Part.PIPE_SCOOP] = flow_scoop
	elif flow_scoop > flow_scoop_pipe:
		# A patched pipe can't carry it all, so the rest blows back out of the scoop.
		_lose(Out.VENT, (flow_scoop - flow_scoop_pipe) * dt)
	_lose(Out.LEAK, leaks[Part.PIPE_SCOOP] * dt)
	_fill_tank(flow_scoop_pipe * dt)
	for p: int in [Part.PIPE_LEFT, Part.PIPE_RIGHT, Part.PIPE_SCOOP, Part.PIPE_WORKSHOP, Part.PIPE_BOILER]:
		if parts[p] == State.BROKEN:
			var leak: float = minf(T.LEAK * dt, tank)
			tank -= leak
			leaks[p] += leak / dt
			_lose(Out.LEAK, leak)

	# Balloons set lower than they are send heat back to the tank.
	var left_speed: float = T.BURNER_SPEED * works(Part.PIPE_LEFT) * works(Part.BURNER_LEFT)
	var right_speed: float = T.BURNER_SPEED * works(Part.PIPE_RIGHT) * works(Part.BURNER_RIGHT)
	var back_left: float = clampf(left - set_left, 0.0, left_speed * dt)
	var back_right: float = clampf(right - set_right, 0.0, right_speed * dt)
	left -= back_left
	right -= back_right
	_fill_tank(back_left + back_right)
	flow_vent /= dt

	# Everything else shares what the pipes can carry. If one needs less, the others get the rest.
	var working: bool = open_workshop and not queue.is_empty()
	var need: Array[float] = [
		clampf(set_left - left, 0.0, left_speed * dt),
		clampf(set_right - right, 0.0, right_speed * dt),
		T.PROPELLER_USE * absf(set_speed) * dt if works(Part.PROPELLER) > 0.0 else 0.0,
		minf(T.WORKSHOP_SPEED * works(Part.PIPE_WORKSHOP) * dt, cost_of(queue[0]) - made) if working else 0.0]
	var got: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var supply: float = minf(T.PIPE_SPEED * dt, tank)
	for pass_number: int in 4:
		var asking: int = 0
		for i: int in 4:
			if need[i] - got[i] > 0.000001:
				asking += 1
		if asking == 0 or supply <= 0.000001:
			break
		var share: float = supply / float(asking)
		for i: int in 4:
			if need[i] - got[i] > 0.000001:
				var more: float = minf(share, need[i] - got[i])
				got[i] += more
				supply -= more
	left += got[0]
	right += got[1]
	made += got[3]
	tank -= got[0] + got[1] + got[2] + got[3]
	_lose(Out.PROPELLER, got[2])
	_lose(Out.WORKSHOP, got[3])
	flow_left = (got[0] - back_left) / dt
	flow_right = (got[1] - back_right) / dt
	flow_propeller = got[2] / dt
	flow_workshop = got[3] / dt
	var power: float = got[2] / need[2] if need[2] > 0.0 else 1.0
	propeller_power = lerpf(propeller_power, power, 1.0 - exp(-3.0 * dt))
	if working and made >= cost_of(queue[0]) - 0.0001:
		if queue.pop_front() == Make.PIPE:
			rack_pipes += 1
		else:
			rack_parts += 1
		made = 0.0


func _cool(dt: float) -> void:
	var cold: float = T.COOL_LOW + T.COOL_HIGH * clampf((height - T.STORM_TOP) / 60.0, 0.0, 1.6)
	cold *= lerpf(1.0, T.WARM_COOLING, warmth)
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
	if zone < 0:
		beating = maxf(0.0, beating - T.CALMS_DOWN * dt)
		return
	if scoop_out > 0.3 and not scoop_shut and (zone == SCOOP_ZONE and rough > 0.3 or rough > 0.75):
		scoop_shut = true
		scoop_knocked = true
	# Going faster, going deeper, or leaving the scoop out makes a hit worse.
	var hard: float = 0.5 + 0.5 * absf(speed) / T.FULL_SPEED + 0.35 * scoop_out + 0.4 * in_storm()
	beating += rough * hard * dt
	if beating > T.BREAKS_AT and safe_left <= 0.0:
		_break_something(zone)


## Breaks the first thing in this part of the ship that isn't already broken.
func _break_something(zone: int) -> void:
	if how_many_broken() >= T.MOST_BROKEN:
		return
	var choices: Array = (ZONES[zone][1] as Array).duplicate()
	if connected() and route == Route.OUTSIDE and zone == _boiler_zone():
		choices.push_front(Part.PIPE_BOILER)
	for p: int in choices:
		if parts[p] != State.BROKEN:
			break_part(p)
			beating = 0.0
			safe_left = T.SAFE_TIME
			return


func _boiler_zone() -> int:
	return [2, 3, 4][maxi(0, spot)]


func break_part(part: int) -> void:
	parts[part] = State.BROKEN
	just_broke.append(part)


# --- Looking ahead ---

## The highest the ship could be by the time it got to a place this far across, using all its heat.
## It allows for the balloons cooling and the propeller running, but not for the weather.
func reach(goal_x: float) -> float:
	var top: float = height_with(minf(stored(), T.BALLOON_FULL * 2.0))
	for i: int in 2:
		var seconds: float = maxf(absf(goal_x - x) / T.FULL_SPEED + 4.0, absf(top - height) / 6.0)
		var cold: float = T.COOL_LOW + T.COOL_HIGH * clampf((maxf(top, height) - T.STORM_TOP) / 60.0, 0.0, 1.6)
		cold *= lerpf(1.0, T.WARM_COOLING, warmth)
		var used: float = stored() * (1.0 - exp(-cold * seconds))
		used += T.PROPELLER_USE * absf(goal_x - x) / T.FULL_SPEED
		# With the tank emptied into the balloons, the ship is a bit lighter too.
		var lighter: float = T.TANKS[tank_kind]["gas_weight"] * tank
		top = height_with(minf(maxf(0.0, stored() - used), T.BALLOON_FULL * 2.0) + lighter)
	return top


# --- The winch ---

## Where the boiler has to be, in pixels from the middle of the ship with the sky the right way up.
const WINCH_REACH := Rect2(430, -480, 780, 720)
## Once the rope's on, the ship can drift a lot further before it slips.
const ROPE_REACH := Rect2(150, -1500, 1500, 2200)
