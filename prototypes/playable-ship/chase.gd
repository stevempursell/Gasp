extends RefCounted
## The race for the kite from Elsewhere. It's made from the last page of your parents' notebook, and Captain Vender wants it too.
##
## The kite waits in the wind that blows east until you're up there with it, and then it's off. At the edge of the map it's caught by the
## other wind and comes back, so it's never lost. If Vender reaches it first he only gets a bit of its tail, and it's away again. If you drop out
## of the race it waits for you further on. You catch it by keeping close to it for a moment, and the first time a gust always takes it off again.

const Planet := preload("res://planet.gd")
const EDGE_EAST := 1100.0
const EDGE_WEST := -900.0
const STARTS := 75.0             # It's off once you're this near, up in the wind.
const LOST := 420.0              # Further off than this and it waits for you.
const NEAR := Vector2(17.0, 12.0)    # How close you have to keep, across and up...
const HOLD := 1.5                # ...and for how many seconds.
const SLIPS := 0.7               # How long you've had hold of it when that first gust comes.
const VENDER_BACK := 95.0       # How far behind the kite Vender starts.

var at: Vector2 = Vector2.ZERO
var way: float = 1.0
var running: bool = false
var held: float = 0.0            ## Seconds you've been close enough.
var slipped: bool = false        ## Whether that first gust has been.
var tail: int = 5                ## Bows left on its tail. Vender's had the rest.
var vender: Vector2 = Vector2.INF
var _dropped: float = 0.0        # Seconds until Vender's got going again.
var _spurt: float = 0.0
var _t: float = 0.0


## It waits this far along, as near as it can to there.
func wait_at(x: float) -> void:
	running = false
	held = 0.0
	vender = Vector2.INF
	at = Vector2(clampf(x, EDGE_WEST + 150.0, EDGE_EAST - 250.0), Planet.wind_height(1.0))
	way = 1.0


## Moves everything on. What's just happened: "off", "turned", "gust" (it's slipped away from you), "tail" (Vender's got
## some), "lost", "caught", or "".
func step(dt: float, ship: Vector2) -> String:
	_t += dt
	var middle: float = Planet.wind_height(way)
	if not running:
		at.y = middle + 3.0 * sin(_t * 1.1)
		if absf(ship.x - at.x) < STARTS and absf(Planet.wind(ship.y)) > 0.0:
			running = true
			vender = Vector2(at.x - VENDER_BACK, middle - 6.0)
			return "off"
		if absf(ship.x - at.x) > LOST:
			wait_at(ship.x + 130.0)
		return ""
	# It goes in gusts, so there's always a slow bit when you can catch up.
	var ahead: float = (at.x - ship.x) * way
	var pace: float = 17.0 + 4.0 * sin(_t * 0.55)
	if ahead > 120.0:
		pace = 9.0
	_spurt = maxf(0.0, _spurt - dt)
	if _spurt > 0.0:
		pace = 30.0
	at.x += pace * way * dt
	at.y = move_toward(at.y, middle + 5.0 * sin(_t * 0.7), 7.0 * dt)
	# Vender's always a little quicker than it is, and he never looks where he's going.
	_dropped = maxf(0.0, _dropped - dt)
	var behind: float = (at.x - vender.x) * way
	vender.x += (8.0 if _dropped > 0.0 else 18.6 if behind < 160.0 else 25.0) * way * dt
	vender.y = move_toward(vender.y, at.y - 5.0, 6.0 * dt)
	if (at.x > EDGE_EAST if way > 0.0 else at.x < EDGE_WEST):
		way = -way
		held = 0.0
		# He goes sailing on past while it's blown back over his head.
		vender.x = at.x - way * VENDER_BACK
		return "turned"
	var off: Vector2 = (ship - at).abs()
	held = held + dt if off.x < NEAR.x and off.y < NEAR.y else maxf(0.0, held - dt * 0.5)
	if held >= SLIPS and not slipped:
		slipped = true
		held = 0.0
		_spurt = 3.5
		return "gust"
	if held >= HOLD:
		return "caught"
	if behind < 6.0 and _dropped <= 0.0:
		_dropped = 16.0
		_spurt = 3.5
		tail = maxi(1, tail - 1)
		return "tail"
	if absf(ship.x - at.x) > LOST:
		wait_at(ship.x + 130.0)
		return "lost"
	return ""
