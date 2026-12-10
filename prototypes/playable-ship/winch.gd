extends RefCounted
## The winch. A trolley runs along the beam, and a boom slides out from its end to reach a wreck. A hook hangs
## from the trolley on a rope, and it really swings. It can lift any crate, on the wreck, on deck or in the hold,
## and put it down anywhere it rests. Crates are solid, so they bump into things on the way.

const T := preload("res://tuning.gd")
const World := preload("res://world.gd")
const Flight := preload("res://flight.gd")
const Ship := preload("res://ship.gd")
const StormView := preload("res://storm_view.gd")
const Crate := preload("res://crate.gd")

const SHORTEST := 50.0
const LONGEST := 640.0
const BOOM_END := 1420.0
const BOOM_TOP := -700.0

## Something the hook could pick up: where to hook it, and what it is.
class Load:
	var at: Vector2
	var box: Vector2
	var turn: float = 0.0
	var crate: Crate = null
	## Which crate on the wreck, or -1 if it's already aboard.
	var salvage: int = -1
	var on_wreck: bool = false

var flight: Flight
var crates: Array[Crate] = []
## Where the trolley is. Out on the boom, it can go higher than the beam.
var at: Vector2 = Vector2(Ship.WINCH_START_X, Ship.BEAM_Y)
var length: float = SHORTEST
## How far the rope is from straight down the ship, and how fast that's changing.
var swing: float = 0.0
var swing_v: float = 0.0
## The crate on the hook.
var crate: Crate = null
## Which crates are still on the wreck.
var salvage_left: Array[int] = []
## The game makes a real crate out of one on the wreck: make_crate(salvage, its top, how it's turned).
var make_crate: Callable
## What the hook would pick up now.
var can_hook: Load = null
var moving: bool = false
## When you board wrecks, the hook leaves what's on them alone until the wreck is alongside.
var board_mode: bool = false

var _v: Vector2 = Vector2.ZERO
var _since_rest: float = 9.0


func is_loaded() -> bool:
	return crate != null


func hook() -> Vector2:
	if crate != null:
		return crate.top()
	return at + Vector2(0, length).rotated(swing)


## Whether a crate can be let go here. It has to be resting on something, so it never drops by accident.
func is_resting() -> bool:
	return crate != null and _since_rest >= 0.0 and _since_rest < 0.4


## How far down there's nothing in the way. Outside the ship, there's no floor.
static func floor_at(x: float) -> float:
	if x > Ship.DECK_RIGHT and x < Ship.extra_deck.end.x:
		return 0.0
	if x < Ship.DECK_LEFT - 20.0 or x > Ship.DECK_RIGHT + 10.0:
		return 900.0
	if x < Ship.HATCH_RIGHT:
		return Ship.UPPER_Y
	if x > Ship.HOLD_HATCH_LEFT + 8.0 and x < Ship.HOLD_HATCH_RIGHT - 8.0:
		return Ship.HOLD_FLOOR
	return 0.0


## "move" is which way the player's pushing: right and down are positive.
func step(dt: float, move: Vector2, down: Vector2) -> void:
	var top: float = T.HOOK_SPEED
	if crate != null:
		# Heavy crates are slower to haul.
		top = T.CRATE_SPEED * clampf(sqrt(4.0 / maxf(1.0, crate.mass)), 0.55, 1.0)
		if absf(move.x) > 0.15:
			# It's slower going uphill.
			top *= clampf(1.0 + sin(flight.lean) * signf(move.x) * 1.5, 0.4, 1.4)
	if move.length() < 0.15:
		move = Vector2.ZERO
	var was: Vector2 = _v
	_v = _v.move_toward(move.limit_length(1.0) * top, (T.LOAD_PUSH if is_loaded() else T.HOOK_PUSH) * dt)
	_move_trolley(dt)
	_move_rope(dt)
	moving = _v.length() > 20.0
	if crate != null:
		if crate.gone():
			let_go()
		else:
			_pull(dt)
	else:
		var rest: float = Vector2.DOWN.angle_to(down)
		# The empty hook barely swings, so it's easy to aim.
		var push: float = (_v.x - was.x) / dt * T.EMPTY_SWING
		swing_v += (-sin(swing - rest) * T.GRAVITY + cos(swing) * push) / (length + 60.0) * dt
		swing_v *= exp(-5.0 * dt)
		swing = clampf(swing + swing_v * dt, -1.2, 1.2)
	_find_load()


func _move_trolley(dt: float) -> void:
	var to: float = clampf(at.x + _v.x * dt, Ship.BEAM_LEFT + 40.0, BOOM_END)
	if to == at.x:
		return
	# The boom folds back down to the beam before it comes aboard.
	if to < Ship.BEAM_END and to < at.x and at.y < Ship.BEAM_Y - 2.0:
		at.y = minf(Ship.BEAM_Y, at.y + absf(_v.x) * dt)
		return
	if crate == null:
		# Lift the hook over anything in its way.
		var there: float = floor_at(to + sin(swing) * -length)
		if hook().y > there - 4.0 and there < floor_at(hook().x) - 4.0:
			length = maxf(SHORTEST, length - T.HOOK_SPEED * dt)
			return
	else:
		# If the crate's caught on something, lift it instead of pulling harder.
		var stretch: float = at.distance_to(crate.top()) - length
		if stretch > 16.0 and absf(to - crate.top().x) > absf(at.x - crate.top().x):
			if stretch < 40.0:
				length = maxf(SHORTEST, length - T.CRATE_SPEED * 0.6 * dt)
			_v.x = 0.0
			return
	at.x = to


func _move_rope(dt: float) -> void:
	var by: float = _v.y * dt
	if by == 0.0:
		return
	if by < 0.0:
		if crate != null and at.distance_to(crate.top()) - length > 40.0:
			return
		# Out on the boom, it can keep going up.
		var rest: float = minf(0.0, by + length - SHORTEST)
		length = maxf(SHORTEST, length + by)
		if at.x > Ship.BEAM_END:
			at.y = maxf(BOOM_TOP, at.y + rest)
	elif at.y < Ship.BEAM_Y:
		at.y = minf(Ship.BEAM_Y, at.y + by)
	else:
		length = minf(LONGEST, length + by)
		if crate != null:
			# Once it's down, only a little slack comes out.
			length = minf(length, maxf(SHORTEST, at.distance_to(crate.top()) + 10.0))
		else:
			var deepest: float = floor_at(hook().x) - 4.0
			if hook().y > deepest:
				length = maxf(SHORTEST, length - (hook().y - deepest))


## Pulls the crate towards the trolley when the rope's tight. The rope's tied to its top, so it hangs level.
func _pull(dt: float) -> void:
	if _since_rest < 0.0:
		_since_rest = 9.0 if _since_rest + dt >= 0.0 else _since_rest + dt
	else:
		_since_rest = 0.0 if crate.supported else _since_rest + dt
	var top: Vector2 = crate.top()
	var line: Vector2 = top - at
	var gap: float = line.length()
	var along: Vector2 = line / maxf(1.0, gap)
	swing = Vector2.DOWN.angle_to(along)
	swing_v = 0.0
	var arm: Vector2 = top - crate.position
	var v: Vector2 = crate.linear_velocity + arm.orthogonal() * -crate.angular_velocity
	if gap > length:
		var pull: float = crate.mass * ((gap - length) * T.ROPE_STIFFNESS * T.ROPE_STIFFNESS + (v.dot(along) - _v.y) * 1.6 * T.ROPE_STIFFNESS)
		crate.apply_force(-along * clampf(pull, 0.0, T.ROPE_STRENGTH * crate.mass), arm)
	# The edges of the hatch help guide it in, so a little swing doesn't catch on them.
	var half: float = absf(crate.size.x * 0.5 * cos(crate.rotation)) + absf(crate.size.y * 0.5 * sin(crate.rotation))
	var edge: Vector2 = Vector2(Ship.HOLD_HATCH_LEFT + half + 5.0, Ship.HOLD_HATCH_RIGHT - half - 5.0)
	if edge.x <= edge.y and crate.position.y > -100.0 and crate.position.x > edge.x - 34.0 and crate.position.x < edge.y + 34.0:
		var off: float = clampf(crate.position.x, edge.x, edge.y) - crate.position.x
		crate.apply_central_force(Vector2(off * 90.0 - (crate.linear_velocity.x * 6.0 if off != 0.0 else 0.0), 0.0) * crate.mass)
	var across: Vector2 = along.orthogonal()
	crate.apply_central_force(-across * (v.dot(across) - _v.x * across.x) * crate.mass * T.HOOK_SETTLE)


func _find_load() -> void:
	can_hook = null
	if is_loaded():
		return
	var best: float = T.HOOK_REACH
	for l: Load in loads():
		var gap: float = l.at.distance_to(hook())
		if gap < best:
			best = gap
			can_hook = l


## Everything the winch could lift, wherever the hook is.
func loads() -> Array[Load]:
	var out: Array[Load] = []
	for c: Crate in crates:
		if not c.gone() and not c.tied and not c.held and not c.carried and not c.over_edge:
			var l: Load = Load.new()
			l.at = c.top()
			l.box = c.size
			l.turn = c.rotation
			l.crate = c
			out.append(l)
	for i: int in ([] if board_mode else salvage_left):
		var s: Load = Load.new()
		var size: Vector2 = Crate.size_of(salvage_kind(i))
		s.at = (StormView.salvage_spot(flight, i) - Vector2(0, size.y)).rotated(-flight.lean)
		s.turn = -flight.lean
		s.box = size
		s.salvage = i
		s.on_wreck = true
		out.append(s)
	return out


static func salvage_kind(i: int) -> Crate.Kind:
	var what: String = String(World.salvage()[i][0])
	# The smaller ships have nowhere to stand a boiler, and its wreck's hull is what they're after: it's scrap to them.
	if what == "boiler" and World.mark < 3:
		what = "junk"
	return Crate.Kind.get(what.to_upper()) as Crate.Kind


## Hooks whatever's in reach.
func hook_it() -> void:
	if can_hook == null:
		return
	crate = can_hook.crate
	if crate == null:
		salvage_left.erase(can_hook.salvage)
		crate = make_crate.call(can_hook.salvage, can_hook.at, can_hook.turn)
	crate.set_hung(true)
	# Start with the rope just tight.
	length = maxf(SHORTEST, at.distance_to(crate.top()))
	# So pressing twice by mistake doesn't drop it.
	_since_rest = -1.0
	_v *= 0.3
	can_hook = null


func let_go() -> void:
	if crate != null:
		crate.set_hung(false)
		length = maxf(SHORTEST, at.distance_to(crate.top()) - 6.0)
	crate = null
	_since_rest = 9.0
