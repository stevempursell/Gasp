extends RefCounted
## The night the moons line up. You wait high over the storm, far out west, and it gets worse and worse. Then one moon goes down as the
## other comes up across from it, everything stops, and there's a calm way down through all of it to the core.
##
## Captain Vender's waiting for it as well, and he goes when you go. The air pours down the middle of the shaft, which winds about, and it
## takes a ship down as fast as she's built for (stats.gd's speed). He's got a quick ship and he flies her well, so a slow one can't beat him
## however she's flown. Lose and you're back at home before you set off, to make her faster.

const Planet := preload("res://planet.gd")
const AT_X := -1250.0            # Where the way down opens.
const WAIT_HIGH := 100.0         # Where the beacon puts you to wait for it, just under the fast winds.
const LOWEST_WAIT := 60.0        # You have to be over the weather to see it.
const NEAR := 45.0               # It starts once you're this near.
const GATHERS := 20.0            # Seconds of the worst storm there is, before it opens...
const OPENS := 5.0               # ...and how long it takes to go quiet.
const CALM := 75.0               # Half as wide as the calm is.
const EDGE := 40.0               # How far past that it takes to be back in the weather.
const VENDER_AFTER := 9.0        # Seconds after it opens before he comes by.

const START := 85.0              # Go lower than this and the race is on.
const FINISH := Planet.CORE + 14.0
const HALF := 24.0               # Half as wide as the way through is, between the clouds.
const FALL := 7.0                # How fast the air takes down a ship with a speed of 100%.
const VENDER := 1.30             # How fast his is.
const BEST := 1.07               # How much quicker it is right in the middle of the air...
const WORST := 0.90              # ...and out by the sides.
const CLIPPED := 0.45            # How much of her speed is left when she's hit the side...
const CLIP_TIME := 0.9           # ...and for how long.

# The way out. It shuts from the bottom, and pushes the air up the shaft in front of it.
const STAYS := 240.0             # Seconds from the first thunder until it reaches the Horizon.
const HURRY := 60.0              # How many of them are left when his mum shouts.
const LEAVES := FINISH + 20.0    # Once you're this high it comes up after you.
const BEHIND := 14.0             # How far below you it starts...
const FARTHEST := 15.5           # ...and how far you can leave it behind, so you can always see it coming...
const CHASE := 0.98              # ...and how fast it comes, where 1 is what the air does for your ship. Any ship can outrun it, however full she is.
const TOWS := 0.95               # How much of her speed she keeps with Vender on the end of a line.
const REACH := Vector2(30.0, 14.0)   # How near you have to be to throw him one.
const ASTERN := Vector2(16.0, -9.0)  # Where he hangs once you have.
const TOUCH := 5.0               # How near it has to get to have you.
const SETTLES := 5.0             # How long the weather takes to come back once you're out.

## "far" until you're there, then "gathers", "open", "race", and "down" once you've won it. After that it's "shuts" while you load up,
## "climb" on the way out, and "out".
var stage: String = "far"
## How quiet it is in the middle of the shaft, from 0 to 1.
var hush: float = 0.0
var vender: Vector2 = Vector2.INF
## Whether the ship's in the shaft. You can only get in from the top.
var inside: bool = false
var clipped: float = 0.0
## How high it's shut behind you, or INF before it's moved.
var shut_to: float = INF
var _hurried: bool = false
## The storm's had Vender's propeller, and whether you've a line on him.
var crippled: bool = false
var towing: bool = false
var _t: float = 0.0


## Carries on from a voyage where it's open already, and maybe won.
func already_open(won: bool, ship: Vector2) -> void:
	stage = "down" if won else "open"
	hush = 1.0
	inside = absf(ship.x - centre(ship.y)) <= half(ship.y) + 1.0


## It starts to shut.
func shut() -> void:
	stage = "shuts"
	shut_to = INF
	_hurried = false
	_t = 0.0
	crippled = true
	if not towing:
		vender = Vector2(beside(FINISH), FINISH)


## Whether he's near enough to throw a line to.
func can_tow(ship: Vector2) -> bool:
	return stage == "shuts" and crippled and not towing and absf(ship.x - vender.x) < REACH.x and absf(ship.y - vender.y) < REACH.y


## You got out of it, on a voyage that's just been loaded.
func already_out() -> void:
	stage = "out"
	hush = 0.0
	inside = false


## Seconds left before it reaches the Horizon.
func left() -> float:
	return maxf(0.0, STAYS - _t)


## Where the middle of the way down is at a height. It's straight at the top and winds about further down.
static func centre(height: float) -> float:
	var down: float = maxf(0.0, START - height)
	var most: float = clampf(down / 40.0, 0.0, 1.0) * clampf((height - Planet.CORE) / 40.0, 0.0, 1.0)
	return AT_X + most * (27.0 * sin(down / 36.0) + 5.0 * sin(down / 19.0))


## Half as wide as it is at a height. It opens right out at the bottom, with room for a ship to lie there (horizon.gd).
static func half(height: float) -> float:
	return HALF + 190.0 * clampf((Planet.CORE + 35.0 - height) / 30.0, 0.0, 1.0)


## How fast the air's taking a ship down, for how fast she is.
func fall(ship: Vector2, pace: float) -> float:
	var off: float = absf(ship.x - centre(ship.y))
	return FALL * pace * lerpf(BEST, WORST, smoothstep(5.0, 18.0, off)) * (CLIPPED if clipped > 0.0 else 1.0) * (TOWS if towing else 1.0)


## Moves everything on. What's just happened: "gathers", "opens", "vender", "race", "won", "lost", "hurry", "reached", "climb", "caught",
## "out", or "". "pace" is how fast the ship is, and "tied" is whether she's alongside the Horizon.
func step(dt: float, ship: Vector2, pace: float = 1.0, tied: bool = false) -> String:
	_t += dt
	clipped = maxf(0.0, clipped - dt)
	if towing and stage in ["shuts", "climb"]:
		vender = vender.lerp(ship + ASTERN, 1.0 - exp(-3.0 * dt))
	var off: float = absf(ship.x - centre(ship.y))
	if ship.y >= START:
		inside = off < half(ship.y)
	match stage:
		"far":
			if absf(ship.x - AT_X) < NEAR and ship.y > LOWEST_WAIT:
				stage = "gathers"
				_t = 0.0
				return "gathers"
		"gathers":
			# Leave and it waits for you.
			if absf(ship.x - AT_X) > NEAR * 3.0:
				stage = "far"
			elif _t >= GATHERS:
				stage = "open"
				_t = 0.0
				return "opens"
		"open":
			hush = minf(1.0, hush + dt / OPENS)
			# He goes when you go, so there's no hurry until then.
			if ship.y < START and inside:
				stage = "race"
				vender = Vector2(beside(ship.y), ship.y)
				return "race"
			if vender == Vector2.INF:
				if _t > VENDER_AFTER:
					vender = Vector2(beside(START), START + 40.0)
					return "vender"
			else:
				vender.y = lerpf(vender.y, START + 6.0, 1.0 - exp(-0.8 * dt))
		"race":
			hush = 1.0
			vender.y -= FALL * VENDER * dt
			vender.x = beside(vender.y)
			if ship.y <= FINISH:
				stage = "down"
				return "won"
			if vender.y <= FINISH:
				return "lost"
		"down":
			if vender != Vector2.INF:
				vender.y = maxf(FINISH, vender.y - FALL * VENDER * dt)
				vender.x = beside(vender.y)
		"shuts":
			if ship.y > LEAVES:
				stage = "climb"
				shut_to = ship.y - BEHIND
				return "climb"
			if tied and left() <= 0.0:
				return "reached"
			if tied and not _hurried and left() < HURRY:
				_hurried = true
				return "hurry"
		"climb":
			shut_to = maxf(shut_to + FALL * pace * CHASE * dt, ship.y - FARTHEST)
			if ship.y >= START:
				stage = "out"
				_t = 0.0
				return "out"
			if ship.y - shut_to < TOUCH:
				return "caught"
		"out":
			# He lets go of the line and limps off.
			if towing:
				vender += Vector2(9.0, 1.5) * dt
			hush = maxf(0.0, hush - dt / SETTLES)
			inside = false
	return ""


## The line he takes down.
static func beside(height: float) -> float:
	return centre(height) + 13.0


## Keeps a ship between the clouds, or out of them if she's outside. Where she can be across, which is where she is if she's clear.
func keep(ship: Vector2) -> float:
	if hush < 0.5 or ship.y >= START:
		return ship.x
	var mid: float = centre(ship.y)
	var side: float = ship.x - mid
	var wide: float = half(ship.y)
	if inside:
		return mid + clampf(side, -wide, wide)
	return ship.x if absf(side) > wide + 14.0 else mid + (1.0 if side >= 0.0 else -1.0) * (wide + 14.0)


## How bad the storm's got while it gathers, from 0 to 1.
func fury() -> float:
	return clampf(_t / (GATHERS * 0.7), 0.0, 1.0) if stage == "gathers" else 1.0 - hush if stage == "open" else 0.0


## How quiet it is at a place across: 1 in the shaft, and 0 out in the weather.
func hush_at(x: float) -> float:
	return hush * (1.0 - smoothstep(CALM, CALM + EDGE, absf(x - AT_X)))


## Whether the way down is under you.
func over() -> bool:
	return stage in ["open", "race", "down", "shuts", "climb"] and hush > 0.6 and inside
