extends RefCounted
## Your hands. One button grabs the thing that's lit up, and pressing it again lets go.
## While you're holding something, the movement controls work it and the jump button confirms.
##
## This decides what you'd grab and what it does. player.gd moves the body, winch.gd moves the hook,
## and flight.gd does the rest.

const T := preload("res://tuning.gd")
const Flight := preload("res://flight.gd")
const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")
const Player := preload("res://player.gd")
const Winch := preload("res://winch.gd")
const StormView := preload("res://storm_view.gd")
const Sounds := preload("res://sounds.gd")
const Fx := preload("res://fx.gd")
const Hud := preload("res://hud.gd")
const Place := preload("res://place.gd")

## Something you can grab.
class Thing:
	var key: String
	## Where you stand to reach it. Crates use their own shape instead.
	var stand: Vector2
	## What lights up.
	var at: Vector2
	var size: Vector2
	var turn: float = 0.0
	var crate: Crate = null
	var part: int = -1
	var ladder: int = -1

var flight: Flight
var ship: Ship
var player: Player
var winch: Winch
var crates: Array[Crate] = []
var sounds: Sounds
var fx: Fx
var hud: Hud

## What you'd grab now, or null.
var target: Thing = null
## What you're holding, or null.
var held: Thing = null
## What's highlighted on the workbench: a Flight.Make.
var making: int = Flight.Make.PIPE
## The highlighted route while you're choosing one.
var picking: int = Flight.Route.OUTSIDE
## How far along its next piece the open end of the pipe is, in pixels.
var pulled: float = 0.0
## Counts up while you fit something, from 0 to 1.
var fitting: float = 0.0
## The wheel: which way you're steering, with up and right positive. The game reads these.
var steering: Vector2 = Vector2.ZERO
## How many parts have been replaced.
var replaced: int = 0
var next_seen: bool = false
## Where the crate you're carrying would go: {"feet", "why"}.
var spot: Dictionary = {}

var _wanted: float = 0.0
var _side_free: bool = false
var _ran_in: float = 0.0
var _away: float = 0.0
var _click_wait: float = 0.0
var _back_time: float = 0.0
var _rope_wait: float = 0.0
## What holding up or down is doing to the crate you've got: "tie", "open" or "".
var _job: String = ""
## Stops a held direction doing a second thing straight after the first.
var _latch: bool = false

## Something worth saying once per trip. The game decides whether to.
signal tip(key: String, text: String, seconds: float)
signal bumped(amount: float)
signal opened(crate: Crate)


func is_holding(key: String) -> bool:
	return held != null and held.key == key


# --- What you'd grab ---

func near(place: Vector2, reach: float = T.GRAB_REACH) -> bool:
	# You can still reach it over any cargo that's slid in front of it.
	for c: Crate in crates:
		var lift: float = place.y - c.position.y
		if not c.gone() and not c.carried and absf(c.position.x - place.x) < 90.0 and lift > 0.0 and lift < 110.0:
			reach = minf(maxf(reach, 110.0), reach + c.size.x)
	var above: float = place.y - player.feet().y
	return absf(player.position.x - place.x) < reach and above > -14.0 and above < 110.0


func _thing(key: String, stand: Vector2, middle: Vector2, size: Vector2) -> Thing:
	var t: Thing = Thing.new()
	t.key = key
	t.stand = stand
	t.at = middle
	t.size = size
	return t


## Everything on the ship you could grab, wherever you are.
func things() -> Array[Thing]:
	# While you're carrying something, only the places it can go light up.
	if carrying() != null:
		return []
	var out: Array[Thing] = [
		_thing("wheel", Ship.HELM, Ship.HELM + Vector2(0, -44), Vector2(70, 92)),
		_thing("winch", Ship.WINCH, Ship.WINCH + Vector2(2, -28), Vector2(56, 60)),
		_thing("crank_left", Ship.CRANK_LEFT, Ship.CRANK_LEFT + Vector2(0, -53), Vector2(54, 108)),
		_thing("crank_right", Ship.CRANK_RIGHT, Ship.CRANK_RIGHT + Vector2(0, -53), Vector2(54, 108)),
		_thing("bench", Ship.WORKBENCH, Ship.BENCH.get_center(), Ship.BENCH.size),
		_thing("valve", Ship.VALVE_WORKSHOP, Ship.VALVE_WORKSHOP + Vector2(0, -34), Vector2(48, 66)),
		_thing("scoop", Ship.SCOOP_HANDLE, Ship.SCOOP_HANDLE + Vector2(4, -28), Vector2(62, 60)),
	]
	for i: int in Ship.LADDERS.size():
		var l: Vector3 = Ship.LADDERS[i]
		var from_top: bool = absf(player.feet().y - l.y) < absf(player.feet().y - l.z)
		var t: Thing = _thing("ladder", Vector2(l.x, l.y if from_top else l.z), Vector2(l.x, (l.y + l.z) * 0.5 - 17.0), Vector2(36, l.z - l.y + 34.0))
		t.ladder = i
		out.append(t)
	if flight.boiler == Flight.Boiler.PLACED and not flight.broken(Flight.Part.PIPE_BOILER):
		out.append(_pipe_end())
	for p: int in Flight.Part.size():
		if flight.broken(p) and flight.stores.has("pipe" if flight.is_pipe(p) else "part"):
			var t: Thing = _thing("part", ship.part_stand(p), ship.part_point(p), Vector2(52, 52))
			t.part = p
			out.append(t)
	for c: Crate in crates:
		if not c.gone() and not c.hung and not c.over_edge and not c.carried:
			var t: Thing = _thing("crate", c.position, c.position, c.size + Vector2(6, 6))
			t.turn = c.rotation
			t.crate = c
			out.append(t)
	return out


## The open end of the boiler's pipe. Before you've chosen a route, it's the tank.
func _pipe_end() -> Thing:
	if flight.route == Flight.Route.NONE:
		var tank: Vector2 = ship.tank_size()
		return _thing("pipe", Ship.TANK_AT, Ship.TANK_AT - Vector2(0, tank.y * 0.5), tank + Vector2(10, 10))
	return _thing("pipe", Ship.end_stand(flight.spot, flight.route, flight.laid), pipe_end_at(), Vector2(40, 40))


func pipe_end_at() -> Vector2:
	if flight.route == Flight.Route.NONE:
		return Ship.TANK_AT + Vector2(0, -60)
	return Ship.route_point(flight.spot, flight.route, float(flight.laid) * _piece_length() + pulled)


func _piece_length() -> float:
	return Ship.line_length(Ship.ROUTES[flight.spot][flight.route]) / float(flight.pieces_for(flight.route))


## Lower is better, and INF is out of reach. What you're touching or facing comes first.
func _score(t: Thing) -> float:
	var across: float = t.at.x - player.position.x
	var gap: float = 0.0
	if t.crate != null:
		gap = player.distance_to(t.crate)
		if gap > T.REACH or Ship.in_hold(t.crate.position) != player.in_hold:
			return INF
		if player.in_hold:
			# You can be right in front of one down there.
			gap = minf(gap, 0.0) * 0.5
		# You can stand on a crate to get at what's behind it.
		if t.crate.position.y > player.position.y + 24.0:
			gap += 40.0
	else:
		if not near(t.stand):
			return INF
		across = t.stand.x - player.position.x
		gap = maxf(0.0, absf(across) - 29.0) - 3.0
	var score: float = gap + absf(across) * 0.4
	# Where you're standing matters most, so loose cargo never gets between you and the wheel. Turning towards
	# something helps too. Lean on a crate for a moment to choose it, even when it's beside something else.
	if absf(across) < 16.0 or signf(across) == player.facing:
		score -= 14.0
	if t.crate != null:
		score += -60.0 if t.crate == player.leaned else (0.0 if player.in_hold else 10.0)
	elif t.ladder >= 0 and player.in_hold:
		# A crate can be right at the ladder too. Stand in the middle of the ladder to choose it.
		score += -40.0 if absf(across) < 9.0 else 6.0
	match t.key:
		"part":
			score -= 16.0
		"pipe":
			score += -6.0 if flight.stores.has("pipe") and not flight.connected() else 12.0
	if target != null and t.key == target.key and t.crate == target.crate and t.part == target.part and t.ladder == target.ladder:
		score -= 6.0
	return score


func _find_target() -> void:
	var best: Thing = null
	var best_score: float = INF
	if not player.hauling and not player.overboard and not player.stunned():
		for t: Thing in things():
			var score: float = _score(t)
			if score < best_score:
				best_score = score
				best = t
	target = best


# --- Grabbing and letting go ---

func step(dt: float, locked: bool) -> void:
	_click_wait = maxf(0.0, _click_wait - dt)
	_rope_wait = maxf(0.0, _rope_wait - dt)
	_wanted = maxf(0.0, _wanted - dt)
	steering = Vector2.ZERO
	# So the press that confirms something never makes you jump too.
	player.no_jump = held != null
	var pressed: bool = Input.is_action_just_pressed("grab")
	if locked:
		target = null
		return
	if held != null:
		target = null
		if pressed:
			_release()
			_find_target()
			return
		_use(dt)
		return
	_find_target()
	if pressed:
		# Press a little early on the way to something, and you'll grab it when you get there.
		_wanted = T.GRAB_EARLY
		if target == null:
			_say_why_not()
	if _wanted > 0.0 and target != null:
		_wanted = 0.0
		_grab(target)


func _say_why_not() -> void:
	for p: int in Flight.Part.size():
		if flight.broken(p) and near(ship.part_stand(p)):
			hud.say("There %s in the stores. The workbench can make one." % ("isn't any pipe" if flight.is_pipe(p) else "isn't a new part"), 3.0)
			return


func _grab(t: Thing) -> void:
	held = t
	target = null
	fitting = 0.0
	pulled = 0.0
	_side_free = false
	_ran_in = signf(Input.get_axis("move_left", "move_right"))
	_away = 0.0
	_back_time = 0.0
	player.busy = t.crate == null and t.ladder < 0
	if t.crate != null:
		player.take_crate(t.crate)
	elif t.ladder >= 0:
		player.take_ladder(t.ladder)
		sounds.play("knock", 0.2, 1.6)
	else:
		player.hold_at = t.at
		if t.key != "pipe":
			player.anchor_x = clampf(player.position.x, t.stand.x - 26.0, t.stand.x + 26.0)
		if absf(t.at.x - player.position.x) > 4.0:
			player.facing = signf(t.at.x - player.position.x)
		sounds.play("clunk", 0.45, 1.25)
	if t.key == "pipe" and flight.route != Flight.Route.NONE and not flight.stores.has("pipe") and not flight.connected():
		_say_pieces_left()


func let_go() -> void:
	if held == null:
		return
	if held.key == "wheel" and absf(flight.set_speed) > 0.1:
		tip.emit("keeps_going", "The ship keeps its speed while you're away from the wheel.", 4.0)
	if held.crate != null:
		player.let_go()
	elif held.ladder >= 0:
		player.leave_ladder()
	else:
		sounds.play("clunk", 0.3, 0.9)
	held = null
	fitting = 0.0
	pulled = 0.0
	player.busy = false
	player.fixing = false
	player.follow_x = NAN
	player.anchor_x = NAN
	player.hold_at = Vector2.INF


## Turning away from something that doesn't use left and right lets go of it too, so you can just run.
## It has to be a new push, so running up and grabbing something doesn't drop it again.
func _walked_off(dt: float, move: Vector2) -> bool:
	_away = _away + dt if _side_free and absf(move.x) > 0.6 and absf(move.y) < 0.5 else 0.0
	return _away > 0.03


# --- Using what you're holding ---

func _use(dt: float) -> void:
	var move: Vector2 = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("climb_up", "climb_down"))
	var confirm: bool = Input.is_action_just_pressed("jump")
	if absf(move.x) < 0.3 or signf(move.x) != _ran_in:
		_side_free = true
	if held.crate != null:
		_use_crate(dt, move, confirm)
		return
	if held.ladder >= 0:
		var l: Vector3 = Ship.LADDERS[held.ladder]
		var at_end: bool = player.feet().y < l.y + 4.0 or player.feet().y > l.z - 8.0
		var walked: bool = _walked_off(dt, move)
		if player.ladder < 0 or at_end and walked:
			let_go()
		return
	if player.overboard or player.hauling or not near(held.stand, 110.0) and held.key != "pipe":
		let_go()
		return
	match held.key:
		"wheel":
			steering = Vector2(move.x, -move.y)
		"crank_left", "crank_right":
			if absf(move.y) > 0.15:
				_crank(dt, 0 if held.key == "crank_left" else 1, -move.y)
			elif _walked_off(dt, move):
				let_go()
		"valve":
			if absf(move.y) > 0.5 and flight.open_workshop != (move.y < 0.0):
				flight.open_workshop = move.y < 0.0
				sounds.play("clunk", 0.5, 1.4)
				sounds.play("creak2", 0.3, 1.6)
			elif _walked_off(dt, move):
				let_go()
		"scoop":
			_use_scoop(dt, move)
		"bench":
			if absf(move.x) > 0.5 and making != (Flight.Make.PIPE if move.x < 0.0 else Flight.Make.PART):
				making = Flight.Make.PIPE if move.x < 0.0 else Flight.Make.PART
				sounds.play("click", 0.4, 1.2)
			if confirm:
				_make(making)
		"part":
			player.fixing = true
			fitting += dt / T.FIT_TIME
			_click()
			if fitting >= 1.0:
				_fit(held.part)
				let_go()
		"winch":
			_use_winch(confirm)
		"pipe":
			_use_pipe(dt, move, confirm)


func _click() -> void:
	if _click_wait <= 0.0:
		_click_wait = 0.11
		sounds.play("click", 0.3)


func _crank(dt: float, side: int, up: float) -> void:
	flight.crank(side, up * T.CRANK_SPEED * dt)
	_click()
	if up > 0.0 and flight.tank < 0.05:
		tip.emit("crank_empty", "The tank's empty, so turning this up won't help yet. You could turn the other side down.", 5.0)


func _use_scoop(dt: float, move: Vector2) -> void:
	if move.y > 0.5 and flight.scoop_out < 1.0 and not flight.scoop_dropping:
		flight.lower_scoop()
		sounds.play("unrope", 0.7, 0.6)
	elif move.y < -0.15 and flight.scoop_out > 0.0:
		flight.reel_scoop(dt)
		_click()
	elif _walked_off(dt, move):
		let_go()


# --- Making pipe and parts, and fitting them ---

func _make(what: int) -> void:
	if not flight.add_to_queue(what):
		hud.say("The workshop's got plenty to make already.", 2.5)
		return
	sounds.play("clunk", 0.6, 1.5)
	if not flight.open_workshop:
		hud.say("The workshop's valve is shut. Open it to start.", 3.5)
	elif flight.tank < 0.5:
		hud.say("The tank's empty. The workshop will start when there's heat.", 3.5)


# --- Crates: carry them, put them down where they fit, tie them down, or open them ---

## The crate you're carrying, or null.
func carrying() -> Crate:
	return player.held if player.held != null and player.held.carried else null


## Where the crate you're carrying would go: {"feet", "why"}. "why" is "" if it fits.
func crate_spot(c: Crate) -> Dictionary:
	var want: Vector2 = Vector2(player.carry_at(c).x, Place.floor_of(player.feet().y))
	return Place.near_spot(want, c.size, Place.crate_boxes(crates, c) + ship.built_boxes())


## Grab lets go. A crate you're carrying is put down if there's room, and you keep it if there isn't.
func _release() -> void:
	var c: Crate = carrying()
	if c != null and held != null and held.crate == c:
		var spot: Dictionary = crate_spot(c)
		if spot["why"] != Place.OK:
			hud.say(spot["why"], 2.5)
			return
		_set_down(c, spot["feet"])
		return
	let_go()


func _set_down(c: Crate, feet: Vector2) -> void:
	c.put_down(feet)
	player.hands_free()
	sounds.play("thump", 0.4, 1.4 - sqrt(c.mass) * 0.1)
	fx.dust(feet, 5, 0.6)
	let_go()


func _use_crate(dt: float, move: Vector2, confirm: bool) -> void:
	var c: Crate = held.crate
	# The body lets go by itself if the crate gets away from you.
	if player.held != c:
		let_go()
		return
	if move.y < 0.5 and move.y > -0.5:
		_latch = false
	if c.tied:
		_job = ""
		if move.y > 0.5 and not _latch:
			player.tie_progress += dt / T.UNTIE_TIME
			if player.tie_progress >= 1.0:
				player.tie_progress = 0.0
				_latch = true
				c.untie()
				c.pick_up()
				player.untied.emit(c)
		else:
			player.tie_progress = 0.0
			if _walked_off(dt, move):
				let_go()
		return
	spot = crate_spot(c)
	var job: String = ""
	if not _latch:
		job = "tie" if move.y > 0.5 else ("open" if move.y < -0.5 else "")
	if job != _job:
		player.tie_progress = 0.0
		_job = job
		if job == "tie":
			player.tie_started.emit()
	if job == "tie":
		if spot["why"] != Place.OK:
			player.tie_progress = 0.0
			_latch = true
			hud.say(spot["why"], 2.5)
			return
		player.tie_progress += dt / T.TIE_TIME
		if player.tie_progress >= 1.0:
			_latch = true
			c.put_down(spot["feet"])
			c.tie()
			player.hands_free()
			player.tied_down.emit(c)
			let_go()
		return
	if job == "open":
		player.tie_progress += dt / T.OPEN_TIME
		_click()
		if player.tie_progress >= 1.0:
			_open(c)
		return
	if confirm:
		if spot["why"] == Place.OK:
			_set_down(c, spot["feet"])
		else:
			hud.say(spot["why"], 2.5)


## Opens a crate. Everything inside goes into the stores, and the empty crate's gone.
func _open(c: Crate) -> void:
	flight.stores.unpack(c.contents, c.mass)
	sounds.play("knock", 0.6, 0.8)
	sounds.play("clink", 0.4, 0.6)
	fx.splinters(c.position, 10, Crate.WOOD[c.kind].lightened(0.2))
	c.unpack()
	player.hands_free()
	let_go()
	opened.emit(c)


func _fit(part: int) -> void:
	flight.stores.take("pipe" if flight.is_pipe(part) else "part")
	flight.fit_new(part)
	replaced += 1
	sounds.play("clang", 0.5, 1.3)
	fx.splinters(ship.part_point(part), 8, Color("ffe9a0"))
	hud.say("That's as good as new.", 2.5)


# --- Laying pipe: guide its open end along the route ---

func is_picking_route() -> bool:
	return is_holding("pipe") and flight.route == Flight.Route.NONE


func pieces_left() -> int:
	return flight.pieces_for(flight.route) - flight.laid


func _say_pieces_left() -> void:
	var left: int = pieces_left()
	hud.say("It needs %d more %s of pipe. The workbench can make it." % [left, "piece" if left == 1 else "pieces"], 4.0)


func _use_pipe(dt: float, move: Vector2, confirm: bool) -> void:
	if flight.boiler != Flight.Boiler.PLACED or flight.broken(Flight.Part.PIPE_BOILER) or player.stunned():
		let_go()
		return
	if flight.route == Flight.Route.NONE:
		if absf(move.x) > 0.5 and picking != (Flight.Route.OUTSIDE if move.x < 0.0 else Flight.Route.INSIDE):
			picking = Flight.Route.OUTSIDE if move.x < 0.0 else Flight.Route.INSIDE
			sounds.play("click", 0.4, 1.2)
		if confirm:
			flight.choose_route(picking as Flight.Route)
			sounds.play("clunk", 0.6, 1.2)
			_back_time = 0.0
			if not flight.stores.has("pipe"):
				_say_pieces_left()
		return
	var each: float = _piece_length()
	var along: float = float(flight.laid) * each + pulled
	var push: Vector2 = move.limit_length(1.0)
	var forward: Vector2 = Ship.route_way(flight.spot, flight.route, along + 0.5)
	var back: Vector2 = -Ship.route_way(flight.spot, flight.route, along - 0.5)
	if pieces_left() > 0 and flight.stores.has("pipe") and push.dot(forward) > 0.5:
		_back_time = 0.0
		pulled += T.PIPE_PULL * dt
		_rope_click()
		if pulled >= each:
			pulled = 0.0
			_lay()
			if flight.connected():
				let_go()
				return
	elif push.dot(back) > 0.5:
		if pulled > 0.0:
			pulled = maxf(0.0, pulled - T.PIPE_PULL * dt)
			_rope_click()
		elif flight.laid > 0:
			_take_back()
			pulled = each - 1.0
		else:
			# Back at the tank, so you can choose again.
			_back_time += dt
			if _back_time > 0.4:
				flight.choose_route(Flight.Route.NONE)
				sounds.play("clunk", 0.5, 0.8)
	else:
		_back_time = 0.0
		if push.dot(forward) > 0.5 and not flight.stores.has("pipe") and pieces_left() > 0:
			tip.emit("more", "There's no more pipe in the stores.", 3.0)
	if flight.route != Flight.Route.NONE:
		var end: Vector2 = pipe_end_at()
		player.hold_at = end
		player.follow_x = clampf(end.x, -500.0, -254.0) if player.feet().y < Ship.UPPER_Y + 20.0 else clampf(end.x, -420.0, 490.0)


func _rope_click() -> void:
	if _rope_wait <= 0.0:
		_rope_wait = 0.09
		sounds.play("click", 0.22, 0.7)


func _lay() -> void:
	var pts: PackedVector2Array = Ship.route_piece(flight.spot, flight.route, flight.laid)
	flight.laid += 1
	flight.stores.take("pipe")
	sounds.play("clang", 0.35, 0.9 + 0.07 * float(flight.laid))
	sounds.play("clunk", 0.6, 1.1)
	fx.dust(pts[pts.size() - 1], 5, 0.7, Color("ffd98a"))
	bumped.emit(0.08)
	if not flight.stores.has("pipe") and pieces_left() > 0:
		_say_pieces_left()


func _take_back() -> void:
	flight.laid -= 1
	flight.stores.add("pipe")
	sounds.play("clunk", 0.5, 0.8)


# --- The winch ---

## The boiler has to be in the winch's reach, and the ship has to be slow.
func wreck_in_reach() -> bool:
	return boiler_close() and slow_enough()


func boiler_close() -> bool:
	return Flight.WINCH_REACH.has_point(StormView.boiler_spot(flight))


func slow_enough() -> bool:
	return Vector2(flight.speed, flight.climb_speed).length() < T.HAUL_SPEED


## Loose crates get nudged out of the boiler's way, but ones that are tied down don't move.
func _tied_at(spot: int) -> bool:
	var room: Rect2 = Ship.boiler_room(spot)
	for c: Crate in crates:
		if c.tied and not c.gone() and room.grow(c.size.x * 0.5 - 2.0).has_point(c.position):
			return true
	return false


func _use_winch(confirm: bool) -> void:
	player.hold_at = Ship.WINCH + Vector2(0, -30)
	if winch.moving:
		_click()
	if not confirm:
		return
	if winch.has_boiler():
		var spot: int = winch.spot_below()
		if spot >= 0 and _tied_at(spot):
			hud.say("There's a crate tied down there. Untie it first.", 3.5)
		elif spot >= 0:
			flight.boiler = Flight.Boiler.PLACED
			flight.spot = spot as Flight.Spot
			flight.boiler_x = Ship.SPOTS[spot].x
			winch.boiler_put_down()
			sounds.play("clunk", 0.8, 0.8)
			tip.emit("placed", "Now it needs pipe. Grab the tank and choose a route.", 6.0)
		else:
			hud.say("The boiler goes in one of its three marked places.", 3.0)
	elif winch.crate != null:
		if winch.is_resting():
			winch.let_go()
			sounds.play("unrope", 0.5, 1.2)
		else:
			hud.say("Lower it onto something first.", 2.5)
	elif winch.can_hook == null:
		if boiler_close() and flight.boiler == Flight.Boiler.ON_WRECK:
			hud.say("Move the hook down to the boiler.", 3.0)
	elif winch.can_hook.on_wreck and not slow_enough():
		hud.say("You're going too fast to hook anything on the wreck.", 3.5)
	else:
		var boiler: bool = winch.can_hook.is_boiler()
		if boiler and flight.boiler == Flight.Boiler.PLACED:
			flight.stores.add("pipe", flight.choose_route(Flight.Route.NONE))
			ship.set_boiler_solid(-1)
		winch.hook_it()
		sounds.play("clang", 0.5, 0.7 if boiler else 1.1)
		bumped.emit(0.3 if boiler else 0.08)
		if boiler and flight.boiler == Flight.Boiler.HAULING:
			tip.emit("heavy", "It's heavy! Bring it aboard and watch the ship tip. Where should it go?", 5.0)
