extends RigidBody2D
## The sailor. A real body with limited leg strength, so crates can shove back.

const T := preload("res://tuning.gd")
const Crate := preload("res://crate.gd")
const Ship := preload("res://ship.gd")

signal stepped
signal jumped
signal landed(speed: float)
signal bonked
signal grabbed(crate: Crate)
signal tie_started
signal tied_down(crate: Crate)
signal untied(crate: Crate)
signal line_caught
signal hauled_in
signal climbed_on

const HALF := 28.0
const RADIUS := 13.0

var facing: float = 1.0
## The crate in your hands: carried, or tied down while you untie it. hands.gd decides what you do with it.
var held: Crate = null
var tie_progress: float = 0.0
## The ladder you've grabbed, or -1.
var ladder: int = -1
var hauling: bool = false
var grounded: bool = false
var overboard: bool = false
## In the hold, or on its ladder. You walk in front of crates down there, so they can't trap you.
var in_hold: bool = false
## Holding something that uses the movement controls, so they don't make you walk.
var busy: bool = false
## Standing still while the inventory screen is open. Up and down move through it instead of climbing.
var still: bool = false
## Where to wander to while you're busy, such as when you're guiding pipe. NAN to stay put.
var follow_x: float = NAN
## What you're hanging on to. It stops you quickly, even in mid-air, and keeps you there. NAN for nothing.
var anchor_x: float = NAN
## Where your hands are when you're holding part of the ship, or Vector2.INF.
var hold_at: Vector2 = Vector2.INF
## You were holding something when this step started, so jump confirmed something instead.
var no_jump: bool = false

## Fitting something.
var fixing: bool = false
var crates: Array[Crate] = []
var gravity_dir: Vector2 = Vector2.DOWN

var _was_at: Vector2 = Vector2.ZERO
var _now_at: Vector2 = Vector2.ZERO
var _move: float = 0.0
var _climb: float = 0.0
var _coyote: float = 0.0
var _jump_wait: float = 0.0
var _bonk: float = 0.0
## Seconds left of being well fed, from eating. You run and climb faster, carry heavy crates easily, and sliding
## crates can't knock you over.
var well_fed: float = 0.0
## The crate you've just leaned on, until you turn or step away from it.
var leaned: Crate = null

var _lean_time: float = 0.0
var _pushing: Crate = null
var _push_time: float = 0.0
var _floor_v: Vector2 = Vector2.ZERO
var _arm_force: Vector2 = Vector2.ZERO
var _hold_offset: Vector2 = Vector2.ZERO
var _fall_speed: float = 0.0
var _haul_t: float = 0.0
var _haul_from: Vector2 = Vector2.ZERO
var _haul_to: Vector2 = Vector2.ZERO

# Only for drawing.
var _phase: float = 0.0
var _art_t: float = 0.0
var _tilt: float = 0.0
var _squash: float = 0.0
var _scarf: PackedVector2Array = PackedVector2Array()


func setup(feet_at: Vector2) -> void:
	position = feet_at - Vector2(0, HALF)
	_was_at = position
	_now_at = position
	mass = T.PLAYER_WEIGHT
	lock_rotation = true
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 10
	collision_layer = Ship.L_PLAYER
	collision_mask = Ship.L_WALL | Ship.L_GRATING | Ship.L_CRATE | Ship.L_PLANK
	var mat: PhysicsMaterial = PhysicsMaterial.new()
	mat.friction = 0.0
	physics_material_override = mat
	var shape: CollisionShape2D = CollisionShape2D.new()
	var cap: CapsuleShape2D = CapsuleShape2D.new()
	cap.radius = RADIUS
	cap.height = HALF * 2.0
	shape.shape = cap
	add_child(shape)
	z_index = 6
	for i: int in 8:
		_scarf.append(position)


## Where the player is drawn, part way between two physics steps.
func shown_position() -> Vector2:
	return _was_at.lerp(_now_at, Engine.get_physics_interpolation_fraction())


func feet() -> Vector2:
	return position + Vector2(0, HALF)


## Measured from the whole body, not its middle, so things near a hand or foot are in reach.
func distance_to(c: Crate) -> float:
	var p: Vector2 = c.closest(position)
	var spine: Vector2 = Vector2(position.x, clampf(p.y, position.y - HALF + RADIUS, position.y + HALF - RADIUS))
	return spine.distance_to(c.closest(spine)) - RADIUS


func step(dt: float) -> void:
	_was_at = _now_at
	_now_at = position
	_jump_wait = maxf(0.0, _jump_wait - dt)
	_bonk = maxf(0.0, _bonk - dt)
	well_fed = maxf(0.0, well_fed - dt)
	_coyote = T.COYOTE if grounded else maxf(0.0, _coyote - dt)
	_arm_force = Vector2.ZERO
	if hauling:
		_step_haul(dt)
		return
	_move = Input.get_axis("move_left", "move_right")
	_climb = Input.get_axis("climb_up", "climb_down")
	if still:
		_move = 0.0
		_climb = 0.0
	elif busy:
		_move = 0.0
		_climb = 0.0
		if not is_nan(follow_x) and absf(follow_x - position.x) > 12.0:
			_move = clampf((follow_x - position.x) / 60.0, -0.8, 0.8)
	elif not no_jump and held == null and ladder < 0 and Input.is_action_just_pressed("jump"):
		_jump_wait = T.JUMP_BUFFER
	if absf(_move) > 0.15 and (held == null or held.carried):
		facing = signf(_move)
	_step_ladder()
	_step_carry()
	_step_push(dt)
	if not Ship.aboard(position):
		overboard = true
	elif grounded:
		overboard = false
	if position.dot(gravity_dir) > T.LINE_LENGTH:
		_start_haul()


func stunned() -> bool:
	return _bonk > 0.0 or hauling


# --- Ladders ---

func take_ladder(which: int) -> void:
	ladder = which
	_jump_wait = 0.0


func leave_ladder() -> void:
	ladder = -1


## Which ladder pressing up or down would climb from here, or -1. You have to be right at it, with your hands
## free (or carrying a light crate), and pushing more up or down than sideways, so running past one never grabs it.
func ladder_here(climb: float, move: float) -> int:
	if busy or held != null and not can_climb_with(held) or hauling or overboard or _bonk > 0.0:
		return -1
	if absf(climb) < 0.5 or absf(climb) < absf(move) * 1.2:
		return -1
	var f: float = feet().y
	for i: int in Ship.LADDERS.size():
		var l: Vector3 = Ship.LADDERS[i]
		if absf(position.x - l.x) > T.LADDER_CATCH:
			continue
		if climb < 0.0 and f > l.y + 2.0 and f <= l.z + 6.0:
			return i
		if climb > 0.0 and f < l.z - 2.0 and f >= l.y - 6.0:
			return i
	return -1


func _step_ladder() -> void:
	var f: float = feet().y
	# Landing can push you a few pixels into the grating, and that shouldn't drop you back through it.
	var in_hatch: bool = (f > Ship.UPPER_Y + 5.0 and position.y - HALF < Ship.UPPER_Y + Ship.UPPER_THICK
		and position.x + RADIUS > Ship.HATCH_LEFT and position.x - RADIUS < Ship.HATCH_RIGHT)
	if ladder < 0:
		# Standing at a ladder, up or down climbs it straight away.
		var start: int = ladder_here(_climb, _move)
		if start >= 0:
			take_ladder(start)
			climbed_on.emit()
	if ladder >= 0:
		var l: Vector3 = Ship.LADDERS[ladder]
		var at_end: bool = f <= l.y + 4.0 or f >= l.z - 8.0
		if absf(position.x - l.x) > 70.0 or _bonk > 0.0:
			leave_ladder()
		elif f <= l.y - 1.5 and _climb < -0.1:
			leave_ladder()
			linear_velocity = Vector2.ZERO
		elif f >= l.z - 1.0 and _climb > 0.1:
			leave_ladder()
		elif at_end and absf(_move) > 0.5 and absf(_move) > absf(_climb):
			# Step off sideways at the top or the bottom.
			leave_ladder()
	# You only leave the hold by its ladder, so a hard landing on the plank can't drop you through it.
	if ladder == Ship.HOLD_LADDER:
		in_hold = f > 2.0
	elif in_hold and f < -4.0 and grounded:
		in_hold = false
	var want: int = Ship.L_WALL | Ship.L_CRATE | Ship.L_PLANK
	if in_hold or ladder == Ship.HOLD_LADDER:
		want = Ship.L_WALL
	elif ladder < 0 and not in_hatch:
		want |= Ship.L_GRATING
	if collision_mask != want:
		collision_mask = want
	var layer: int = Ship.L_IN_HOLD if in_hold else Ship.L_PLAYER
	if collision_layer != layer:
		collision_layer = layer


# --- Crates ---

func tying() -> bool:
	return tie_progress > 0.0


## Hands the crate back to the ship, wherever it is now. The crate's put down first if it's carried.
func let_go() -> void:
	if held != null:
		held.held = false
		if held.carried:
			# Dropped where it is, and it falls.
			held.drop(drop_point(held))
			held.loose = true
	held = null
	tie_progress = 0.0


## Lets go of a crate that's just been put down or opened, so it isn't dropped again.
func hands_free() -> void:
	if held != null:
		held.held = false
	held = null
	tie_progress = 0.0


## Picks up a crate, or takes hold of one that's tied down so you can untie it.
func take_crate(c: Crate) -> void:
	held = c
	held.held = true
	var away: Vector2 = held.position - position
	if absf(away.x) > 4.0:
		facing = signf(away.x)
	if not c.tied:
		c.pick_up()
	grabbed.emit(held)


## How fast you can walk with this crate. Heavy ones slow you right down.
static func carry_speed(c: Crate) -> float:
	return clampf(T.CARRY_LIGHT * sqrt(1.2 / maxf(0.5, c.mass)), T.CARRY_HEAVY, T.CARRY_LIGHT)


## How fast you run now. Being well fed makes you faster, and heavy crates hardly slow you down.
func top_speed() -> float:
	if held == null:
		return T.RUN_SPEED * _fed_boost()
	var carry: float = carry_speed(held)
	if well_fed > 0.0:
		carry = T.CARRY_LIGHT - (T.CARRY_LIGHT - carry) * T.FED_CARRY
	return carry * _fed_boost()


func _fed_boost() -> float:
	return T.FED_SPEED if well_fed > 0.0 else 1.0


## Whether you can climb a ladder carrying this crate. Light ones go up over your head, and heavy ones need the winch.
func can_climb_with(c: Crate) -> bool:
	return c.carried and c.mass <= T.CLIMB_CARRY


## Where a carried crate goes: held up in front of you, or over your head on a ladder. It never goes through the
## ship's walls.
func carry_at(c: Crate) -> Vector2:
	if ladder >= 0:
		return Vector2(position.x, position.y - HALF - c.size.y * 0.5 - 2.0)
	var x: float = position.x + facing * (RADIUS + c.size.x * 0.5 + 3.0)
	var half: float = c.size.x * 0.5 + 2.0
	if in_hold:
		x = clampf(x, Ship.HOLD.position.x + half, Ship.HOLD.end.x - half)
	else:
		x = clampf(x, Ship.DECK_LEFT + half, Ship.DECK_RIGHT - half)
	return Vector2(x, position.y + HALF - 12.0 - c.size.y * 0.5)


## Where a crate you let go of starts to fall from: where it's held, or in front of you if you're on a ladder.
func drop_point(c: Crate) -> Vector2:
	if ladder < 0:
		return carry_at(c)
	return Vector2(position.x + facing * (RADIUS + c.size.x * 0.5 + 3.0), position.y + HALF - 12.0 - c.size.y * 0.5)


func _step_carry() -> void:
	if held == null:
		return
	if held.gone() or overboard:
		let_go()
		return
	if held.tied:
		if distance_to(held) > T.REACH + 12.0:
			let_go()
		return
	held.position = carry_at(held)
	held.rotation = 0.0


## Walking into a crate does nothing much at first. Keep going and it starts to move, slowly.
func _step_push(dt: float) -> void:
	if leaned != null and (leaned.gone() or distance_to(leaned) > 26.0 or signf(leaned.position.x - position.x) != facing):
		leaned = null
	# Contacts come and go as it moves, so go by distance instead.
	var on: Crate = null
	for c: Crate in crates:
		if (absf(_move) > 0.3 and not in_hold and not c.gone() and not c.carried and distance_to(c) < 5.0 and signf(c.position.x - position.x) == signf(_move)
				and absf(c.position.y - position.y) < HALF + c.size.y * 0.5 - 4.0):
			on = c
	_lean_time = _lean_time + dt if on != null else 0.0
	if _lean_time > T.PUSH_DELAY:
		leaned = on
	if _pushing == null or _pushing.gone() or _pushing.tied or held != null:
		_push_time = 0.0
		return
	_push_time += dt
	if _push_time > T.PUSH_DELAY:
		_pushing.break_free()


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if hauling:
		return
	var dt: float = state.step
	var was_grounded: bool = grounded
	grounded = false
	_floor_v = Vector2.ZERO
	_pushing = null
	for i: int in state.get_contact_count():
		var n: Vector2 = state.get_contact_local_normal(i)
		if n.y < -0.55:
			grounded = true
			_floor_v = state.get_contact_collider_velocity_at_position(i)
		else:
			var c: Crate = state.get_contact_collider_object(i) as Crate
			if c != null and absf(n.x) > 0.6 and absf(_move) > 0.3 and signf(_move) != signf(n.x):
				_pushing = c
			if _bonk <= 0.0 and well_fed <= 0.0 and c != null and c != held and n.dot(c.before_hit) > T.BONK_SPEED:
				_bonk = T.BONK_TIME
				let_go()
				bonked.emit()
	if grounded and not was_grounded and _fall_speed > 180.0:
		_squash = clampf(_fall_speed / 900.0, 0.15, 0.5)
		landed.emit(_fall_speed)
	_fall_speed = 0.0 if grounded else maxf(0.0, state.linear_velocity.y)

	var v: Vector2 = state.linear_velocity
	var pull: Vector2 = gravity_dir * T.GRAVITY
	if ladder >= 0:
		var to_middle: float = (Ship.LADDERS[ladder].x - position.x) * 14.0
		state.linear_velocity = Vector2(to_middle, _climb * T.CLIMB_SPEED * _fed_boost()) - pull * dt
		return
	if _bonk > 0.0:
		return
	var want: float = 0.0
	if held != null and (tying() or held.tied):
		# Busy with it: tying it down, opening it or untying it.
		want = 0.0
	else:
		var top: float = top_speed()
		want = _move * top * (1.0 + gravity_dir.x * signf(_move) * T.UPHILL_COST)
		if grounded:
			want += _floor_v.x
		if _pushing != null:
			var slow: float = T.PUSH_SPEED / sqrt(_pushing.mass * 0.5) if _pushing.loose else 0.0
			want = clampf(want, -slow, slow)
	if not is_nan(anchor_x):
		var arms: float = T.HANG_ON * dt
		v.x += clampf((anchor_x - position.x) * 9.0 - v.x, -arms, arms)
	elif grounded:
		var legs: float = T.LEG_PUSH * dt
		var need: float = want - v.x - (pull.x + _arm_force.x / mass) * dt
		v.x += clampf(need, -legs, legs)
	elif absf(_move) > 0.1 and v.x * signf(_move) < absf(want):
		# Steering never slows you down if you're already flying that way.
		var air: float = T.AIR_PUSH * dt
		v.x += clampf(want - v.x, -air, air)
	if _jump_wait > 0.0 and _coyote > 0.0:
		v.y = minf(v.y, _floor_v.y) - T.JUMP_SPEED
		_jump_wait = 0.0
		_coyote = 0.0
		grounded = false
		_squash = -0.3
		jumped.emit()
	if v.y < 0.0 and not grounded and not overboard and not Input.is_action_pressed("jump"):
		v.y += T.GRAVITY * 0.9 * dt
	state.linear_velocity = v


# --- The safety line. You can't lose the sailor. ---

func _start_haul() -> void:
	hauling = true
	ladder = -1
	_haul_t = 0.0
	_haul_from = position
	let_go()
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector2.ZERO
	freeze = true
	_haul_to = _clear_landing(signf(position.x))
	line_caught.emit()


func _clear_landing(side: float) -> Vector2:
	var y: float = -150.0 if side > 0.0 else Ship.UPPER_Y - 130.0
	for i: int in 6:
		var x: float = side * (350.0 - 60.0 * float(i))
		if side < 0.0 and x > Ship.HATCH_LEFT - 60.0:
			break
		var clear: bool = true
		for c: Crate in crates:
			if not c.gone() and absf(c.position.x - x) < 75.0 and absf(c.position.y - y) < 80.0:
				clear = false
		if clear:
			return Vector2(x, y)
	return Vector2(side * 400.0, y - 80.0)


func _step_haul(dt: float) -> void:
	_haul_t = minf(1.0, _haul_t + dt / T.HAUL_TIME)
	var side: float = signf(_haul_from.x)
	var outside: Vector2 = Vector2(side * 625.0, _haul_to.y - 30.0)
	if _haul_t < 0.22:
		# The line stretches, then springs back.
		position = _haul_from + gravity_dir * sin(_haul_t / 0.22 * PI) * 46.0
	else:
		var k: float = smoothstep(0.0, 1.0, (_haul_t - 0.22) / 0.78)
		position = _haul_from.bezier_interpolate(_haul_from.lerp(outside, 0.6), outside, _haul_to, k)
	if _haul_t >= 1.0:
		_end_haul()


func _end_haul() -> void:
	hauling = false
	overboard = false
	freeze = false
	linear_velocity = Vector2.ZERO
	in_hold = false
	let_go()
	hauled_in.emit()


func line_anchor() -> Vector2:
	if position.x > 0.0:
		return Vector2(392, -108)
	return Vector2(-500, Ship.UPPER_Y - 50.0)


# --- Drawing ---

func _process(dt: float) -> void:
	_art_t += dt
	var g: Vector2 = shown_position()
	var run: float = linear_velocity.x - _floor_v.x
	var climbing: bool = ladder >= 0
	if climbing:
		_phase += absf(linear_velocity.y) * dt * 0.05
	elif grounded:
		var old: float = _phase
		_phase += absf(run) * dt * 0.052
		if absf(run) > 40.0 and int(old / PI) != int(_phase / PI):
			stepped.emit()
	_squash = lerpf(_squash, 0.0, 1.0 - exp(-12.0 * dt))
	# Sailors stand up straight, whatever the deck is doing.
	var want_tilt: float = -atan2(gravity_dir.x, gravity_dir.y) * 0.85
	if held != null:
		want_tilt -= facing * 0.22
	elif grounded:
		want_tilt += clampf(run / 1500.0, -0.22, 0.22)
	if climbing:
		want_tilt = 0.0
	if _bonk > 0.0:
		want_tilt -= facing * 0.6
	_tilt = lerp_angle(_tilt, want_tilt, 1.0 - exp(-10.0 * dt))
	_step_scarf(dt, g)
	queue_redraw()


func _step_scarf(dt: float, g: Vector2) -> void:
	_scarf[0] = g + Vector2(0, HALF) + Vector2(0, -42).rotated(_tilt)
	var wind: Vector2 = Vector2(-330.0 + sin(_art_t * 5.0) * 110.0, sin(_art_t * 8.0) * 90.0)
	var blow: Vector2 = (gravity_dir * 190.0 + wind - linear_velocity * 1.4) * minf(dt, 0.05)
	for i: int in range(1, _scarf.size()):
		var d: Vector2 = _scarf[i] + blow * (0.8 + 0.2 * float(i)) - _scarf[i - 1]
		if d.length() < 0.01:
			d = Vector2.LEFT
		_scarf[i] = _scarf[i - 1] + d.normalized() * 5.0


func _limb(a: Vector2, b: Vector2, c: Vector2, w: float, col: Color) -> void:
	draw_line(a, b, col, w)
	draw_line(b, c, col, w)
	for p: Vector2 in [a, b, c]:
		draw_circle(p, w * 0.5, col)


func _draw() -> void:
	var dark: Color = Color("231a26")
	var coat: Color = Color("f2c230")
	var coat_dark: Color = Color("c08a1e")
	var trousers: Color = Color("3d4c66")
	var skin: Color = Color("e0a982")
	var red: Color = Color("d4453c")
	var g: Vector2 = shown_position()
	if overboard or hauling:
		draw_line(Vector2(0, 2), line_anchor() - g, Color("3a2a1c"), 5.0)
		draw_line(Vector2(0, 2), line_anchor() - g, Color("f0d9a0"), 2.5)
	for i: int in range(1, _scarf.size()):
		draw_line(_scarf[i - 1] - g, _scarf[i] - g, red, 7.0 - float(i) * 0.45)
	# Everything below is worked out facing right, from the feet up, then turned and flipped to fit.
	var flip: Transform2D = Transform2D(0.0, Vector2((1.0 + _squash * 0.5) * facing, 1.0 - _squash * 0.5), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(Transform2D(_tilt, Vector2(0, HALF)) * flip)
	var run: float = (linear_velocity.x - _floor_v.x) * facing
	var stride: float = clampf(absf(run) / 260.0, 0.0, 1.0) if grounded else 0.0
	var working: bool = held != null or fixing
	var climbing: bool = ladder >= 0
	var flailing: bool = _bonk > 0.0 or overboard or hauling
	var hip: Vector2 = Vector2(0, -22.0 - absf(sin(_phase)) * 2.5 * stride)
	if working:
		hip.y += 4.0
	var way: float = -1.0 if run < -5.0 else 1.0
	var foot: Array[Vector2] = []
	var hand: Array[Vector2] = []
	var shoulder: Vector2 = hip + Vector2(1.0, -16.0)
	for i: int in 2:
		var first: bool = i == 0
		var ph: float = _phase + PI * float(i)
		var f: Vector2 = Vector2(5.0 if first else -5.0, 0.0)
		if working and stride < 0.2:
			f.x *= 2.4
		f = f.lerp(Vector2(cos(ph * way) * 15.0, minf(0.0, -sin(ph * way) * 9.0)), stride)
		if climbing:
			f = Vector2(4.0, -4.0 - 5.0 * (1.0 + sin(_phase * 2.0 + PI * float(i))))
		elif not grounded:
			f = Vector2(9.0, -8.0) if first else Vector2(-8.0, -1.0)
			if flailing:
				f.x += sin(_art_t * 17.0 + float(i) * 3.0) * 8.0
		foot.append(f)
		var h: Vector2 = shoulder + Vector2(3.0 - cos(ph) * 12.0 * stride, 15.0 - absf(cos(ph)) * 3.0 * stride)
		if tying() or fixing:
			var w: float = _art_t * 26.0 + PI * float(i)
			h = shoulder + Vector2(16.0 + sin(w) * 5.0, 9.0 + cos(w) * 6.0)
		elif held != null and held.carried:
			# Arms under it, holding it up.
			h = shoulder + Vector2(17.0, 6.0 + 7.0 * float(i))
		elif held != null:
			h = shoulder + Vector2(19.0, 2.0 + 9.0 * float(i))
		elif climbing:
			h = shoulder + Vector2(6.0, -12.0 - 7.0 * sin(_phase * 2.0 + PI * float(i)))
		elif flailing:
			h = shoulder + Vector2(13.0, 0).rotated(_art_t * 19.0 + PI * float(i))
		elif not grounded:
			h = shoulder + (Vector2(12.0, -6.0) if first else Vector2(-11.0, -6.0))
		elif absf(gravity_dir.x) > 0.15:
			# Arms out for balance.
			var out: Vector2 = Vector2(13.0 if first else -13.0, 3.0 + sin(_art_t * 6.0 + float(i)) * 3.0)
			h = h.lerp(shoulder + out, 1.0 - stride)
		if hold_at != Vector2.INF and not fixing:
			# Reach for what you're holding.
			var to: Vector2 = (hold_at - g - Vector2(0, HALF)).rotated(-_tilt) * Vector2(facing, 1.0)
			h = shoulder + (to - shoulder).limit_length(24.0) + Vector2(0, 5.0 * float(i) - 2.0)
		hand.append(h)
	_limb(shoulder, (shoulder + hand[1]) * 0.5 + Vector2(-2, 3), hand[1], 6.0, coat_dark)
	for i: int in [1, 0]:
		var knee: Vector2 = (hip + foot[i]) * 0.5 + Vector2(4.0, 0)
		_limb(hip, knee, foot[i] + Vector2(0, -4), 7.5, trousers if i == 0 else trousers.darkened(0.25))
		draw_rect(Rect2(foot[i] + Vector2(-4, -6), Vector2(12, 6)), dark)
	var back: float = -11.0 - 3.0 * stride
	var body: PackedVector2Array = PackedVector2Array([
		shoulder + Vector2(-8, -4), shoulder + Vector2(7, -4), hip + Vector2(10, 3),
		hip + Vector2(8, 10), hip + Vector2(back, 10), hip + Vector2(-9, 0)])
	var outline: PackedVector2Array = body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, dark, 3.5)
	draw_colored_polygon(body, coat)
	draw_line(hip + Vector2(back + 1.0, 8), hip + Vector2(8, 8), coat_dark, 3.0)
	draw_line(shoulder + Vector2(3, 0), hip + Vector2(4, 7), coat_dark, 1.5)
	var head: Vector2 = shoulder + Vector2(2.0, -11.0)
	draw_line(shoulder + Vector2(-7, -4), shoulder + Vector2(8, -4), red, 7.0)
	draw_circle(head, 9.0, dark)
	draw_circle(head, 7.6, skin)
	draw_circle(head + Vector2(8, 1.5), 2.6, skin)
	if _bonk > 0.0:
		draw_line(head + Vector2(2, -2), head + Vector2(6, 2), dark, 1.6)
		draw_line(head + Vector2(6, -2), head + Vector2(2, 2), dark, 1.6)
	else:
		draw_circle(head + Vector2(4, 0), 1.4 if fmod(_art_t, 3.1) > 0.12 else 0.4, dark)
	# A wide rain hat.
	var hat: PackedVector2Array = PackedVector2Array([
		head + Vector2(-16, 3), head + Vector2(-9, -3), head + Vector2(-6, -11), head + Vector2(5, -11),
		head + Vector2(8, -4), head + Vector2(13, -2), head + Vector2(8, -1)])
	draw_colored_polygon(hat, coat)
	draw_polyline(hat, dark, 1.8)
	draw_line(head + Vector2(-8, -4), head + Vector2(8, -4), coat_dark, 2.5)
	_limb(shoulder, (shoulder + hand[0]) * 0.5 + Vector2(-2, 3), hand[0], 6.5, coat.darkened(0.08))
	for h: Vector2 in hand:
		draw_circle(h, 3.6, skin)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _bonk > 0.0:
		for i: int in 3:
			var a: float = _art_t * 9.0 + float(i) * 2.1
			draw_circle(Vector2(cos(a) * 17.0, -38.0 + sin(a) * 5.0), 3.0, Color("fff1a8"))
	if held != null and absf(_arm_force.x) > 1500.0:
		for i: int in 2:
			var k: float = fmod(_art_t * 1.8 + float(i) * 0.5, 1.0)
			var drop: Vector2 = Vector2(-facing * (12.0 + k * 14.0), -30.0 - k * 10.0 + k * k * 20.0)
			draw_circle(drop, 2.4 * (1.0 - k) + 0.6, Color("bfe6ff"))
