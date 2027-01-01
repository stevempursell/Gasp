extends RefCounted
## Your hands. One use key (E, or Y / Triangle) uses the one thing that's highlighted: whatever the mouse is over, if
## you can reach it, or else the nearest thing in front of you.
##
## Simple things act straight away. Tap a valve to open or shut it, or hold to turn it bit by bit. Tap a crate to pick
## it up or let go of it, or hold to unpack it. Tap the boiler's door to open or shut it. Tap the scoop to lower it all
## the way, or reel it all the way in. The wheel, the cranks and the winch are taken with a tap, and you work them with the movement controls until you press the use key
## again or walk away. The forge and the stores open a small panel beside them (panel.gd), and so does the build
## button.
##
## This decides what's highlighted and what it does. player.gd moves the body, winch.gd moves the hook,
## and flight.gd does the rest.

const T := preload("res://tuning.gd")
const World := preload("res://world.gd")
const Flight := preload("res://flight.gd")
const Ship := preload("res://ship.gd")
const Crate := preload("res://crate.gd")
const Modules := preload("res://modules.gd")
const Player := preload("res://player.gd")
const Winch := preload("res://winch.gd")
const City := preload("res://city.gd")
const StormView := preload("res://storm_view.gd")
const Sounds := preload("res://sounds.gd")
const Fx := preload("res://fx.gd")
const Hud := preload("res://hud.gd")
const Place := preload("res://place.gd")
const Pipes := preload("res://pipes.gd")
const MenuPanel := preload("res://panel.gd")
const Stores := preload("res://stores.gd")


## Something you can use.
class Thing:
	var key: String
	## Where you stand to reach it. Crates use their own shape instead.
	var stand: Vector2
	## What lights up.
	var at: Vector2
	var size: Vector2
	var turn: float = 0.0
	var crate: Crate = null
	## For a panel: which one it is.
	var menu: String = ""
	## For a valve on pipe you've laid: which piece it's on.
	var piece: Pipes.Piece = null

	func same(o: Thing) -> bool:
		return o != null and o.key == key and o.crate == crate and o.piece == piece

## What you can build, and what each one's called.
const BUILDS: Array[String] = ["pipe", "valve", "part", "boiler", "room", "bubble"]
const BUILD_NAMES: Dictionary[String, String] = {"pipe": "Pipe", "valve": "Valve", "part": "Repair part", "boiler": "Boiler", "room": "Store room", "bubble": "Breath Bubble", "sonar": "Sonar set", "chart": "Chart instruments"}
## Things that work straight away when you tap the use key, with no holding on.
const VALVES: Array[String] = ["valve", "pipe_valve"]
## The ship's parts that a new part replaces. Pipe replaces the rest.
const MACHINES: Array[int] = [Flight.Part.BURNER_LEFT, Flight.Part.BURNER_RIGHT, Flight.Part.PROPELLER, Flight.Part.SCOOP]
## The places on the ship's own pipes that can burst.
const SHIP_PIPES: Array[int] = [Flight.Part.PIPE_LEFT, Flight.Part.PIPE_RIGHT, Flight.Part.PIPE_SCOOP, Flight.Part.PIPE_WORKSHOP]

var flight: Flight
var ship: Ship
var player: Player
var winch: Winch
## Whether wrecks are boarded, and how far along that is. The game keeps these up to date.
var boarding: bool = false
var grappled: bool = false
var docked: bool = false
## The shipwright's board is out on the gangway, and the name of the ship it would build.
var refit_ready: bool = false
## The city: whether its pier is in reach of the line, whether you're tied up at it, and where its pier ends.
var city_close: bool = false
var vender_close: bool = false
var city_docked: bool = false
var city_at: Vector2 = Vector2.ZERO
## The stalls along the street you're tied up at (city.gd).
var city_stalls: Array[Dictionary] = []
## Whether a hoist can lift or lower her from here, and which way the wheel was last pushed for it.
var hoist_up: bool = false
var hoist_down: bool = false
var hoisting: bool = false
var _hoist_was: bool = true
var refit_name: String = ""
var crates: Array[Crate] = []
var sounds: Sounds
var fx: Fx
var hud: Hud
var panel: MenuPanel

## What's highlighted now, or null. The use key uses it.
var target: Thing = null
## Everything you could use from where you are now, best first.
var reachable: Array[Thing] = []
## Where the mouse is on the ship, or Vector2.INF while it isn't being used (such as with a controller).
var mouse_at: Vector2 = Vector2.INF
## The left mouse button is down, and it went down over what's highlighted. It works like the use key.
var mouse_down: bool = false
## The highlighted thing is the one under the mouse.
var by_mouse: bool = false
## What you're holding, or null. A panel is "menu". Building uses "place", "pipe", "fit_valve" and "mend".
var held: Thing = null
## The wheel: which way you're steering, with up and right positive. The game reads these.
var steering: Vector2 = Vector2.ZERO
## How many parts have been replaced.
var replaced: int = 0
var next_seen: bool = false
## Crates you put down, to tie down once they have landed, and how long each has been falling.
var _to_tie: Dictionary[Crate, float] = {}

## The use key is down on this thing, and how long it's been down. A short press is a tap, a long one a hold.
var pressing: Thing = null
var press_time: float = 0.0
## A valve you're turning by holding the use key: 1 opening, -1 shutting, 0 not turning.
var turning: int = 0

## What you're placing, and where it would go: {"feet", "why", "tip", "pipe"}.
var placing: String = ""
var place_spot: Dictionary = {}
## Laying pipe: where its end is, if you've started, and which way you're aiming.
var has_end: bool = false
var pipe_end: Vector2i = Vector2i.ZERO
var aim: Vector2i = Vector2i.ZERO
## Where you could start laying pipe, closest first: {"node", "at", "piece", "part"}.
var starts: Array[Dictionary] = []
## The broken part a new part would replace, or -1.
var mending: int = -1

var _wanted: float = 0.0
var _side_free: bool = false
var _ran_in: float = 0.0
var _away: float = 0.0
var _click_wait: float = 0.0
var _rope_wait: float = 0.0
var _lay_wait: float = 0.0
var _steam_wait: float = 0.0
## Whether the use key (or the mouse) was down last step, so a press is only counted once.
var _down_was: bool = false
## A tapped valve swinging all the way open or shut: which one, and where it's going.
var _swing: Thing = null
var _swing_to: float = 0.0
## After a panel closes or something's chosen from it, the same press doesn't do anything else too.
var _quiet: float = 0.0
## The valve you'd build into pipe you've laid: the piece it would go on, or null.
var valve_on: Pipes.Piece = null

## Something worth saying once per trip. The game decides whether to.
signal tip(key: String, text: String, seconds: float)
signal bumped(amount: float)
## At the winch: get a line on the wreck, or let it go again.
signal grapple
## The line went onto the city's pier.
signal grapple_city
## You've thrown Captain Vender a line (night.gd).
signal grapple_vender
## Up (1) or down (-1) at the wheel, tied up in a city with a hoist.
signal hoist(way: int)
## The use key went down at one of the city's stalls.
signal city_use(key: String)
## You've used the shipwright's board, to build the next ship round the wreck alongside.
signal refit
signal cast_off
signal opened(crate: Crate)
## Held on a crate that's kept whole: a patron's sealed crate, or ship plans.
signal sealed(crate: Crate)
## Used a room below deck: its slot.
signal room_used(slot: int)
## Trading from the bow with a raft you've stopped beside.
signal trade_asked
## What trading with the raft you're beside is called, or "" when you're beside none.
var raft_trade: String = ""
signal built(what: String)
## You fitted something a wreck gave you.
signal fitted(what: String)
## Something went into the stores, such as "+3 scrap", rising from where it happened.
signal gained(at: Vector2, words: Array[String])


func is_holding(key: String) -> bool:
	return held != null and held.key == key


func is_building() -> bool:
	return held != null and held.key in ["place", "pipe", "fit_valve", "mend"]


func in_menu() -> bool:
	return held != null and held.key == "menu"


# --- What you'd grab ---

func near(place: Vector2, reach: float = T.GRAB_REACH) -> bool:
	# You can still reach it over any cargo that's slid in front of it.
	for c: Crate in crates:
		var lift: float = place.y - c.position.y
		if not c.gone() and not c.carried and absf(c.position.x - place.x) < 90.0 and lift > 0.0 and lift < 110.0:
			reach = minf(maxf(reach, 110.0), reach + c.size.x)
	var above: float = place.y - player.feet().y
	if Ship.BUILT != null and absf(above) > 60.0:
		return false   # It's on another floor.
	return absf(player.position.x - place.x) < reach and above > -14.0 and above < 110.0


func _thing(key: String, stand: Vector2, middle: Vector2, size: Vector2) -> Thing:
	var t: Thing = Thing.new()
	t.key = key
	t.stand = stand
	t.at = middle
	t.size = size
	return t


## Everything on the ship you could grab, wherever you are.
func things(everything: bool = false) -> Array[Thing]:
	# While you're carrying something or building, only the places it can go light up.
	if not everything and (carrying() != null or is_building() or in_menu()):
		return []
	# The order matters when two things are equally near, so it stays the same on every ship.
	var out: Array[Thing] = [_thing("wheel", Ship.HELM, Ship.HELM + Vector2(0, -Ship.HELM_RISE), Vector2(70, 92))]
	if Ship.HAS_CRANE:
		out.append(_thing("winch", Ship.WINCH, Ship.WINCH + Vector2(2, -28), Vector2(56, 60)))
	else:
		out.append(_thing("line", Ship.LINE_AT, Ship.LINE_AT + Vector2(4, -12), Vector2(44, 36)))
	out.append(_thing("crank_left", Ship.CRANK_LEFT, Ship.CRANK_LEFT + Vector2(0, -53), Vector2(54, 108)))
	if Ship.BAG_COUNT > 1:
		out.append(_thing("crank_right", Ship.CRANK_RIGHT, Ship.CRANK_RIGHT + Vector2(0, -53), Vector2(54, 108)))
	if Ship.HAS_BENCH:
		out.append(_thing("bench", Ship.WORKBENCH, Ship.BENCH.get_center(), Ship.BENCH.size))
		out.append(_thing("valve", Ship.VALVE_WORKSHOP, Ship.VALVE_WORKSHOP + Vector2(0, -34), Vector2(48, 66)))
	if Ship.HAS_REEL:
		out.append(_thing("scoop", Ship.SCOOP_HANDLE, Ship.SCOOP_HANDLE + Vector2(4, -28), Vector2(62, 60)))
	if Flight.AIR_HOLDS > 0.0 and Ship.SCOOP_VALVE.x < 80000.0:
		out.append(_thing("scoop_valve", Ship.SCOOP_VALVE, Ship.SCOOP_VALVE + Vector2(0, -36), Vector2(48, 70)))
	if city_docked:
		for s: Dictionary in city_stalls:
			var stand: Vector2 = city_at + Vector2(float(s["x"]), 0.0)
			out.append(_thing("city_" + String(s["key"]), stand, stand + Vector2(0, -45), Vector2(70, 100)))
	if raft_trade != "":
		var bow: Vector2 = Vector2(Ship.LINE_AT.x - 64.0, 0.0)
		out.append(_thing("trade", bow, bow + Vector2(0, -40), Vector2(60, 80)))
	if Flight.HAS_SAIL and Ship.BUILT != null:
		out.append(_thing("sail", Ship.SAIL, Ship.SAIL + Vector2(0, -60), Vector2(44, 120)))
	if refit_ready:
		out.append(_thing("refit", Ship.refit_at(), Ship.refit_at() + Vector2(0, -40), Vector2(50, 70)))
	if flight.boiler_built:
		out.append(_thing("boiler", flight.boiler_at, ship.boiler_door(), Vector2(44, 44)))
	# The rooms below deck, from inside them.
	if player.in_hold or Ship.BUILT != null:
		for i: int in mini(Ship.ROOM_SLOTS.size(), flight.rooms.size()):
			# The cargo hold is where the stores board hangs, so using it is checking the stores.
			if not flight.rooms[i].is_empty() and (Ship.BUILT != null or String(flight.rooms[i]["room"]) != "cargo"):
				var r: Rect2 = Ship.ROOM_SLOTS[i]
				var room: Thing = _thing("room", Vector2(r.get_center().x, Ship.HOLD_FLOOR if Ship.BUILT == null else r.end.y), r.get_center() + Vector2(0, 6), Vector2(64, 64))
				room.menu = str(i)
				out.append(room)
	# On the ship you built, the cargo hold is used like any other room, and that shows you the stores.
	if (Ship.HAS_HOLD or flight.room_built) and not (Ship.BUILT != null and Ship.BUILT.has_room("cargo")):
		var ledger: Rect2 = ship.stores_spot()
		var stand_y: float = ship.stores_floor()
		out.append(_thing("stores", Vector2(ledger.get_center().x, stand_y), ledger.get_center(), ledger.size))
	# Valves you've built into your own pipe.
	for p: Pipes.Piece in flight.pipes.pieces:
		if p.valve:
			var mid: Vector2 = (Pipes.at(p.a) + Pipes.at(p.b)) * 0.5
			var v: Thing = _thing("pipe_valve", Ship.stand_for(mid), mid, Vector2(46, 46))
			v.piece = p
			out.append(v)
	for c: Crate in crates:
		if not c.gone() and not c.hung and not c.over_edge and not c.carried:
			var t: Thing = _thing("crate", c.position, c.position, c.size + Vector2(6, 6))
			t.turn = c.rotation
			t.crate = c
			out.append(t)
	return out


## Lower is better, and INF is out of reach. What you're touching or facing comes first.
func _score(t: Thing) -> float:
	var across: float = t.at.x - player.position.x
	var gap: float = 0.0
	if t.crate != null:
		gap = player.distance_to(t.crate)
		if gap > T.REACH or Ship.in_hold(t.crate.position) != player.in_hold:
			return INF
		# On a ship with decks one over another, you can't reach through a floor.
		if Ship.in_wreck(player.position):
			var over: float = player.feet().y - t.crate.position.y
			if over > 85.0 or over < -20.0:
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
	if target != null and t.key == target.key and t.crate == target.crate and t.piece == target.piece:
		score -= 6.0
	# With a raft alongside, passing things across comes before the scoop, whose handle is a step further along the bow.
	if t.key == "trade":
		score -= 8.0
	return score


## Whether a valve, or the boiler's door, is open, even a little.
func is_open(t: Thing) -> bool:
	return amount_of(t) > 0.01


## How far open a valve or the boiler's door is, from 0 to 1.
func amount_of(t: Thing) -> float:
	match t.key:
		"valve":
			return flight.workshop_amount
		"boiler":
			return 1.0 if flight.boiler_door_open else 0.0
		"pipe_valve":
			return t.piece.amount
	return 0.0


func _set_amount(t: Thing, amount: float) -> void:
	var was: bool = is_open(t)
	amount = clampf(amount, 0.0, 1.0)
	match t.key:
		"valve":
			flight.workshop_amount = amount
		"boiler":
			flight.boiler_door_open = amount > 0.5
		"pipe_valve":
			t.piece.amount = amount
	if was != is_open(t):
		sounds.play("clunk", 0.5, 1.4)
		sounds.play("creak2", 0.3, 1.6)
		if is_open(t) and t.key == "pipe_valve" and flight.tank > 0.5 and flight.connected():
			sounds.play("whoosh", 0.35, 0.7)


## What the use key does to this, in a few words for the prompt above it: "Close valve", "Open crate".
func action_words(t: Thing) -> String:
	match t.key:
		"wheel":
			return "Take wheel"
		"winch":
			return "Use winch"
		"crank_left":
			return "Turn left burner"
		"crank_right":
			return "Turn right burner"
		"bench":
			return "Use forge"
		"scoop":
			return "Reel in scoop" if flight.scoop_going_out() else "Lower scoop"
		"sail":
			return "Take in the sail" if flight.sail_up else "Let out the sail"
		"line":
			return "Cast off" if grappled or docked else "Throw Vender a line" if vender_close else "Throw the line"
		"room":
			return String(Modules.USES.get(String(flight.rooms[int(t.menu)].get("room", "")), "Look round the room")) if Ship.BUILT != null and int(t.menu) < flight.rooms.size() else "Look round the room"
		var k when k.begins_with("city_"):
			for s: Dictionary in city_stalls:
				if "city_" + String(s["key"]) == k:
					return City.do_word(s, World.open)
			return "Look"
		"trade":
			return raft_trade
		"refit":
			return "Build the %s" % refit_name
		"scoop_valve":
			return "Send the scoop to the heat tank" if flight.scoop_to == 1 else "Send the scoop to the oxygen tank"
		"crank_left" when Ship.BAG_COUNT == 1:
			return "Turn the burner"
		"stores":
			return "Check stores"
		"valve", "pipe_valve":
			if pressing != null and pressing.same(t) and turning != 0:
				return "Opening valve" if turning > 0 else "Closing valve"
			return "Close valve" if is_open(t) else "Open valve"
		"boiler":
			return "Close boiler door" if is_open(t) else "Open boiler door"
		"crate":
			if pressing != null and pressing.same(t) and press_time > 0.08:
				if t.crate != null and t.crate.tag.begins_with("fixed-"):
					return "Cutting"
				return "Reading" if t.crate != null and t.crate.tag != "" and not (city_docked and Crate.is_packed(t.crate.tag)) else "Unpacking"
			if t.crate != null and t.crate.tag.begins_with("fixed-"):
				return "Bolted down"
			return "Pick up"
	return "Use"


## What holding the use key does instead, or "".
func hold_words(t: Thing) -> String:
	match t.key:
		"valve", "pipe_valve":
			return "Hold: turn bit by bit"
		"crate":
			if t.crate != null and t.crate.kind == Crate.Kind.SHIP_PLANS:
				return "Hold: read the plans"
			if t.crate != null and t.crate.tag.begins_with("fixed-"):
				return "Hold: cut it free"
			if t.crate != null and t.crate.tag.begins_with("room:"):
				if Crate.is_packed(t.crate.tag) and not city_docked:
					return "Only a shipyard can unpack it"
				return "Hold: unpack it" if Crate.is_packed(t.crate.tag) else "Hold: install it"
			if t.crate != null and t.crate.tag != "":
				return "Hold: read the label"
			return "Hold: unpack"
	return ""


## How far through the hold you are, from 0 to 1, for a fill under the prompt. -1 while there's nothing to show.
## Turning a valve, it's how far open the valve is.
func press_fill() -> float:
	if pressing == null:
		return -1.0
	if turning != 0:
		return amount_of(pressing)
	if pressing.key == "crate":
		return clampf((press_time - 0.08) / (T.UNPACK_TIME - 0.08), 0.0, 1.0) if press_time > 0.08 else -1.0
	if pressing.key in VALVES:
		return clampf((press_time - 0.08) / (T.HOLD_TIME - 0.08), 0.0, 1.0) if press_time > 0.08 else -1.0
	return -1.0


## Whether the point is on this thing, or close to its edge.
func _under(t: Thing, p: Vector2) -> bool:
	var at: Vector2 = t.crate.position if t.crate != null else t.at
	var turn: float = t.crate.rotation if t.crate != null else t.turn
	var local: Vector2 = (p - at).rotated(-turn)
	return Rect2(-t.size * 0.5, t.size).grow(T.MOUSE_SLACK).has_point(local)


func _find_target() -> void:
	reachable.clear()
	by_mouse = false
	var scores: Dictionary[Thing, float] = {}
	if not player.hauling and not player.overboard and not player.stunned() and player.ladder < 0:
		for t: Thing in things():
			var score: float = _score(t)
			if score < INF:
				scores[t] = score
				reachable.append(t)
	reachable.sort_custom(func(a: Thing, b: Thing) -> bool: return scores[a] < scores[b])
	target = reachable[0] if reachable.size() > 0 else null
	# Whatever the mouse is over comes first, if you can reach it.
	if mouse_at != Vector2.INF:
		for t: Thing in reachable:
			if _under(t, mouse_at):
				target = t
				by_mouse = true
				break


# --- Using things ---

# --- Mending: stand by a break and hold the mend key while the bar fills. No menu. ---

## A break off the ship that you can reach from the deck, such as a raft's keel by the bow, and where you stand to
## reach it. INF when there's none. Mending it takes a repair part and says so through mended_outside.
var outside_mend: Vector2 = Vector2.INF
var outside_stand: Vector2 = Vector2.INF
signal mended_outside
## The stuck doors on a deep wreck you're tied to, by number, and where the middle of each is. Forcing one open
## needs nothing but time, and says so through door_forced.
var stuck_doors: Dictionary[int, Vector2] = {}
signal door_forced(i: int)


## How far through a mend you are, from 0 to 1, or -1 when you're not mending.
var mend_fill: float = -1.0
var _mend_time: float = 0.0
var _mend_id: String = ""
var _mend_told: bool = false


## The break you'd mend from where you stand, or {} if there's none in reach:
## {"id", "at", "needs" ("part" or "pipe"), "count", "ready", and "part" or "piece"}.
func mend_spot() -> Dictionary:
	if held != null or player == null or player.overboard or player.hauling:
		return {}
	var found: Array[Dictionary] = []
	for p: int in MACHINES + SHIP_PIPES:
		if flight.broken(p) and near(ship.part_stand(p), 110.0):
			var pipe: bool = flight.is_pipe(p)
			found.append({"id": "part%d" % p, "part": p, "at": ship.part_point(p), "needs": "part",
				"count": 1, "gap": absf(ship.part_stand(p).x - player.position.x)})
	for piece: Pipes.Piece in flight.pipes.pieces:
		if piece.broken:
			var mid: Vector2 = (Pipes.at(piece.a) + Pipes.at(piece.b)) * 0.5
			var gap: float = absf(mid.x - player.position.x)
			if gap < 110.0 and mid.y > player.feet().y - 300.0 and mid.y < player.feet().y + 190.0:
				found.append({"id": "piece%d" % piece.get_instance_id(), "piece": piece, "at": mid, "needs": "pipe", "count": 1, "gap": gap})
	if outside_mend != Vector2.INF and near(outside_stand, 110.0):
		found.append({"id": "outside", "outside": true, "at": outside_mend, "needs": "part", "count": 1, "gap": absf(outside_stand.x - player.position.x)})
	for i: int in stuck_doors:
		var d: Vector2 = stuck_doors[i]
		if absf(d.x - player.position.x) < 46.0 and absf(d.y + 40.0 - player.feet().y) < 24.0:
			found.append({"id": "door%d" % i, "door": i, "at": d, "needs": "", "count": 0, "gap": absf(d.x - player.position.x)})
	# The nearest one you have the spare for. Something you can't mend yet never stands in the way of something you can.
	var best: Dictionary = {}
	for s: Dictionary in found:
		s["ready"] = s["needs"] == "" or flight.stores.has(s["needs"], s["count"])
		if best.is_empty() or (s["ready"] and not best["ready"]) or (s["ready"] == best["ready"] and float(s["gap"]) < float(best["gap"])):
			best = s
	return best


func _step_mend(dt: float, down: bool) -> void:
	var spot: Dictionary = mend_spot() if down else {}
	if spot.is_empty():
		mend_fill = -1.0
		_mend_time = 0.0
		_mend_id = ""
		_mend_told = false
		return
	if spot["id"] != _mend_id:
		_mend_id = spot["id"]
		_mend_time = 0.0
		_mend_told = false
	if not spot["ready"]:
		mend_fill = -1.0
		if not _mend_told:
			_mend_told = true
			if spot["needs"] == "part":
				hud.no("That needs a repair part")
			else:
				hud.no("That needs a piece of pipe")
		return
	if absf((spot["at"] as Vector2).x - player.position.x) > 4.0:
		player.facing = signf((spot["at"] as Vector2).x - player.position.x)
	var takes: float = T.FORCE_TIME if spot.has("door") else T.MEND_TIME
	_mend_time += dt
	mend_fill = clampf(_mend_time / takes, 0.0, 1.0)
	_click()
	if _mend_time >= takes:
		if spot.has("door"):
			var i: int = int(spot["door"])
			stuck_doors.erase(i)
			sounds.play("thump", 0.6, 0.75)
			door_forced.emit(i)
		elif spot.has("piece"):
			_mend_piece(spot["piece"])
		elif spot.has("outside"):
			flight.stores.take("part")
			sounds.play("clang", 0.5, 1.1)
			fx.sparkle(spot["at"])
			mended_outside.emit()
		else:
			_fit(spot["part"])
		mend_fill = -1.0
		_mend_time = 0.0
		_mend_id = ""


## How long the use key has been held by a break with something else lit up, or -1. A tap uses what's lit.
var _mend_hold: float = -1.0


func step(dt: float, locked: bool) -> void:
	_click_wait = maxf(0.0, _click_wait - dt)
	_rope_wait = maxf(0.0, _rope_wait - dt)
	_steam_wait = maxf(0.0, _steam_wait - dt)
	_wanted = maxf(0.0, _wanted - dt)
	steering = Vector2.ZERO
	_quiet = maxf(0.0, _quiet - dt)
	_step_swing(dt)
	_step_tying(dt)
	# So the press that confirms something never makes you jump too.
	player.no_jump = held != null or _quiet > 0.0 or pressing != null
	var down: bool = Input.is_action_pressed("grab") or mouse_down
	var pressed: bool = down and not _down_was and _quiet <= 0.0
	_down_was = down
	# Holding the use key by something broken mends it. If something else is lit up too, a tap uses that and a hold
	# mends, unless it's a crate, which has a hold of its own (unpacking).
	var free: bool = not locked and _quiet <= 0.0 and not in_menu() and not inventory_open()
	var mend_by_use: bool = false
	var tap_lit: bool = false
	if free and held == null and pressing == null and (down or _mend_hold >= 0.0):
		var spot: Dictionary = mend_spot()
		var own_hold: bool = target != null and target.crate != null
		if spot.is_empty() or own_hold and _mend_id == "":
			if _mend_hold >= 0.0 and not down:
				tap_lit = true
			_mend_hold = -1.0
		elif not down:
			tap_lit = _mend_hold >= 0.0 and _mend_id == ""
			_mend_hold = -1.0
		elif target == null or _mend_id != "":
			mend_by_use = true
		elif pressed:
			_mend_hold = 0.0
		elif _mend_hold >= 0.0:
			_mend_hold += dt
			mend_by_use = _mend_hold > T.HOLD_TIME
	elif not down:
		_mend_hold = -1.0
	_step_mend(dt, free and (Input.is_action_pressed("mend") or mend_by_use))
	var build: bool = Input.is_action_just_pressed("build") and _quiet <= 0.0
	var inventory: bool = Input.is_action_just_pressed("inventory") and _quiet <= 0.0
	if locked:
		target = null
		_end_press()
		if in_menu() or inventory_open():
			panel.close()
		if is_building():
			let_go()
		return
	if inventory and not inventory_open():
		_toggle_inventory()
		return
	if inventory_open():
		_step_inventory()
		return
	if in_menu():
		_step_menu(dt)
		return
	if build:
		_end_press()
		_toggle_build()
		_find_target()
		return
	if held != null:
		target = null
		_use(dt, pressed)
		if held == null:
			_find_target()
		return
	if pressing != null:
		_step_press(dt, down)
		return
	_find_target()
	if mend_by_use or _mend_hold >= 0.0:
		# Mending, or waiting to see whether it's a tap or a hold.
		_wanted = 0.0
		return
	if tap_lit and target != null:
		_begin(target, false)
		return
	if pressed:
		# Press a little early on the way to something, and you'll use it when you get there.
		_wanted = T.GRAB_EARLY
		if target == null:
			_say_why_not()
	if _wanted > 0.0 and target != null:
		_wanted = 0.0
		_begin(target, down)


## The use key went down on something. Simple things happen now. Valves and crates wait to see if it's a tap or a hold.
func _begin(t: Thing, down: bool) -> void:
	if t.key.begins_with("city_"):
		city_use.emit(t.key.substr(5))
		return
	match t.key:
		"room":
			room_used.emit(int(t.menu))
			_reach_for(t)
		"trade":
			trade_asked.emit()
		"bench", "stores":
			_open_menu(t)
		"scoop":
			_use_scoop()
			_reach_for(t)
		"line":
			_throw_line()
			_reach_for(t)
		"refit":
			refit.emit()
		"sail":
			flight.sail_up = not flight.sail_up
			sounds.play("unrope" if flight.sail_up else "rope", 0.7, 0.8)
			_reach_for(t)
		"scoop_valve":
			flight.scoop_to = 1 - flight.scoop_to
			sounds.play("clunk", 0.6, 1.1)
			tip.emit("scoop_valve", "The scoop now feeds the oxygen tank, so fly it through a pale pocket. A little heat in with the air does no harm." if flight.scoop_to == 1 else "The scoop now feeds the heat tank again.", 6.0)
			_reach_for(t)
		"boiler":
			_set_amount(t, 0.0 if is_open(t) else 1.0)
			_reach_for(t)
			fx.dust(t.at, 4, 0.5, Color("ffd98a"))
		"valve", "pipe_valve", "crate":
			pressing = t
			press_time = 0.0
			turning = 0
			_side_free = false
			_reach_for(t)
			if not down:
				# It was let go of on the way there, so it's a tap.
				_step_press(0.0, false)
		_:
			_grab(t)


## Stretches towards something and faces it, without hanging on.
func _reach_for(t: Thing) -> void:
	if t.crate == null:
		player.hold_at = t.at
		if absf(t.at.x - player.position.x) > 4.0:
			player.facing = signf(t.at.x - player.position.x)


## While the use key's down on a valve or a crate. Let go soon, and it's a tap. Keep holding, and it's a hold.
func _step_press(dt: float, down: bool) -> void:
	var t: Thing = pressing
	if t.crate != null and (t.crate.gone() or t.crate.hung or t.crate.over_edge or player.distance_to(t.crate) > T.REACH + 30.0) \
			or t.crate == null and not near(t.stand, 110.0) or player.overboard or player.hauling:
		_end_press()
		return
	press_time += dt
	var move: Vector2 = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("climb_up", "climb_down"))
	if t.crate == null and absf(move.x) > 0.6 and absf(move.y) < 0.5 and press_time > 0.15:
		# Walking off stops turning it.
		_end_press()
		return
	if not down:
		if (press_time < T.HOLD_TIME or t.crate != null) and turning == 0:
			_tap(t)
		_end_press()
		return
	if t.crate != null:
		# Holding on a crate unpacks it once the bar's full. Let go sooner, and it's picked up instead.
		if press_time >= T.UNPACK_TIME:
			_end_press()
			if t.crate.tag != "":
				sealed.emit(t.crate)
			elif not _room_for(t.crate):
				# It'd all go in your stores, and then she'd be too full to cast off.
				sounds.play("click", 0.5, 0.8)
				hud.no("There's no room aboard for what's in there. Leave it, or make some room with %s first." % hud.word_for("inventory"))
			else:
				_open(t.crate)
		return
	if press_time < T.HOLD_TIME:
		return
	# Holding a valve turns it bit by bit, the other way from how it is now.
	if turning == 0:
		turning = -1 if amount_of(t) > 0.5 else 1
		if _swing != null and _swing.same(t):
			_swing = null
		sounds.play("creak2", 0.35, 1.1)
	var was: float = amount_of(t)
	_set_amount(t, was + float(turning) * T.TURN_SPEED * dt)
	if amount_of(t) != was:
		_click()
		_puff(t)


func _end_press() -> void:
	if pressing != null and held == null:
		player.hold_at = Vector2.INF
	pressing = null
	press_time = 0.0
	turning = 0


## A quick press: a valve swings all the way open or shut, and a crate's picked up.
func _tap(t: Thing) -> void:
	if t.crate != null:
		if t.crate.tag.begins_with("fixed-"):
			# Bolted into the wreck: it has to be cut free first.
			tip.emit("bolted", "That's bolted in. Hold %s on it to cut it free." % hud.word_for("grab"), 5.0)
			sounds.play("knock", 0.4, 0.8)
			return
		_carry(t.crate)
		return
	_swing = t
	_swing_to = 0.0 if is_open(t) else 1.0
	sounds.play("creak2", 0.3, 1.3)


## Turns a tapped valve the rest of the way, so you can see its wheel spin.
func _step_swing(dt: float) -> void:
	if _swing == null:
		return
	var now: float = amount_of(_swing)
	var next: float = move_toward(now, _swing_to, T.SWING_SPEED * dt)
	_set_amount(_swing, next)
	_puff(_swing)
	if absf(next - _swing_to) < 0.001:
		_swing = null


## A puff of steam from a valve while it turns, if there's heat in the pipe.
func _puff(t: Thing) -> void:
	if _steam_wait > 0.0 or flight.tank < 0.5:
		return
	_steam_wait = 0.07
	var at: Vector2 = t.at + Vector2(0, -8) if t.key == "valve" else t.at
	fx.steam(at)


func _say_why_not() -> void:
	for p: int in Flight.Part.size():
		if flight.broken(p) and near(ship.part_stand(p)):
			hud.no("Hold %s to mend it" % hud.word_for("grab"))
			return


## Takes hold of something you work with the movement controls: the wheel, a crank, the scoop or the winch.
func _grab(t: Thing) -> void:
	held = t
	target = null
	_side_free = false
	_ran_in = signf(Input.get_axis("move_left", "move_right"))
	_away = 0.0
	player.busy = true
	player.hold_at = t.at
	player.anchor_x = clampf(player.position.x, t.stand.x - 26.0, t.stand.x + 26.0)
	if absf(t.at.x - player.position.x) > 4.0:
		player.facing = signf(t.at.x - player.position.x)
	sounds.play("clunk", 0.45, 1.25)


## Picks up a crate to carry it. A crate that's tied down is untied first.
func _carry(c: Crate) -> void:
	if c.tied:
		c.untie()
		player.untied.emit(c)
	var t: Thing = _thing("crate", c.position, c.position, c.size + Vector2(6, 6))
	t.crate = c
	held = t
	target = null
	_side_free = false
	player.busy = false
	player.take_crate(c)


func let_go() -> void:
	if held == null:
		return
	if held.key == "wheel" and absf(flight.set_speed) > 0.1:
		tip.emit("keeps_going", "She'll keep going while you're away from the wheel.", 4.0)
	if held.key == "menu":
		var m: Thing = held
		held = null
		if panel.is_open():
			panel.close()
		held = m
	elif held.crate != null:
		player.let_go()
	elif not is_building():
		sounds.play("clunk", 0.3, 0.9)
	held = null
	placing = ""
	place_spot = {}
	has_end = false
	starts.clear()
	mending = -1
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

## The use key does what the thing you're at is for (cast off, hook a crate, lay a piece, put a crate down), or
## lets go of it if there's nothing to do. Jump steps off it.
func _use(dt: float, confirm: bool = false) -> void:
	var move: Vector2 = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("climb_up", "climb_down"))
	var leave: bool = Input.is_action_just_pressed("jump") and _quiet <= 0.0
	if absf(move.x) < 0.3 or signf(move.x) != _ran_in:
		_side_free = true
	if held.crate != null:
		_use_crate(confirm or leave)
		return
	if player.overboard or player.hauling:
		let_go()
		return
	# Building, there's nothing to step off, so jump does the same as the use key.
	var build_go: bool = confirm or leave
	match held.key:
		"fit_valve":
			_use_valve(build_go)
			return
		"place":
			_use_place(build_go)
			return
		"pipe":
			_use_pipe(dt, move, build_go)
			return
		"mend":
			_use_mend(build_go)
			return
	if not near(held.stand, 110.0):
		let_go()
		return
	match held.key:
		"wheel":
			steering = Vector2(move.x, -move.y)
			# Each push is one street, so holding it down doesn't carry on past the next one.
			var push: bool = absf(move.y) > 0.5
			if docked and push and not _hoist_was and (hoist_up if move.y < 0.0 else hoist_down):
				hoist.emit(1 if move.y < 0.0 else -1)
			_hoist_was = push
			if hoist_up or hoist_down or hoisting:
				# Up and down work the hoist here, not her burners.
				steering.y = 0.0
			if confirm and docked:
				# Tied up, the use key at the wheel casts off.
				cast_off.emit()
			elif confirm or leave:
				let_go()
		"crank_left", "crank_right":
			if confirm or leave:
				let_go()
			elif absf(move.y) > 0.15:
				_crank(dt, 0 if held.key == "crank_left" else 1, -move.y)
			elif _walked_off(dt, move):
				let_go()
		"winch":
			if leave:
				let_go()
			else:
				_use_winch(confirm)
		_:
			if confirm or leave:
				let_go()


func _click() -> void:
	if _click_wait <= 0.0:
		_click_wait = 0.11
		sounds.play("click", 0.3)


func _crank(dt: float, side: int, up: float) -> void:
	flight.crank(side, up * T.CRANK_SPEED * dt)
	_click()
	if up > 0.0 and flight.tank < 0.05:
		tip.emit("crank_empty", "The tank's empty, so turn the other side down instead.", 5.0)


## A tap lowers the scoop all the way, or reels it all the way in. You fly the ship to the heat, not the scoop.
func _use_scoop() -> void:
	if flight.scoop_going_out():
		flight.reel_scoop()
		sounds.play("creak2", 0.5, 0.8)
	else:
		flight.lower_scoop()
		sounds.play("unrope", 0.7, 0.6)
	sounds.play("clunk", 0.4, 1.1)


# --- The forge: it smelts scrap with heat ---

func _forge(what: int) -> void:
	var scrap: int = T.FORGE[what][0]
	if flight.queue.size() >= T.MOST_QUEUED:
		hud.no("Plenty on the go already")
		return
	if not flight.stores.take("scrap", scrap):
		hud.no("Not enough scrap")
		return
	flight.add_to_queue(what)
	sounds.play("clunk", 0.6, 1.5)
	if not flight.open_workshop:
		hud.no("Its valve's shut")
	elif flight.tank < 0.5:
		hud.no("No heat in the tank")


# --- Panels: the forge and the stores each open a small one beside them, and so does the build button ---

## Opens the panel for something you've used. You stay by it while the panel's open, and the game keeps going.
## Walk away, or press the use key or Esc, and it closes.
func _open_menu(t: Thing) -> void:
	var kind: String = "forge" if t.key == "bench" else t.key
	let_go()
	_end_press()
	held = _thing("menu", t.stand, t.at, t.size)
	held.menu = kind
	held.turn = t.turn
	target = null
	_side_free = false
	_ran_in = signf(Input.get_axis("move_left", "move_right"))
	_away = 0.0
	player.busy = true
	if kind != "build":
		player.hold_at = t.at
		if absf(t.at.x - player.position.x) > 4.0:
			player.facing = signf(t.at.x - player.position.x)
	panel.open(kind, _menu_title(), _menu_rows())
	sounds.play("click", 0.5, 1.0)
	sounds.play("clunk", 0.3, 1.3)


## While a panel's open. It reads its own buttons. Walking left or right (a new push) closes it so you can go, and so
## does being knocked away from it.
func _step_menu(dt: float) -> void:
	target = null
	var move: float = Input.get_axis("move_left", "move_right")
	if absf(move) < 0.3 or signf(move) != _ran_in:
		_side_free = true
	_away = _away + dt if _side_free and absf(move) > 0.6 else 0.0
	var far: bool = held.menu != "build" and not near(held.stand, 110.0)
	if _away > 0.08 or far or player.overboard or player.hauling or player.stunned():
		panel.close()


func _menu_title() -> String:
	match held.menu:
		"forge":
			return "The forge"
		"build":
			return "Build"
		"stores":
			return "The stores"
	return ""


## The rows of whichever panel is open. Each one says what it needs, and whether you can do it yet.
func _menu_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	match held.menu:
		"forge":
			for what: int in [Flight.Make.PIPE, Flight.Make.PART]:
				var row: Dictionary = {"key": "pipe" if what == Flight.Make.PIPE else "part",
					"name": "Make pipe" if what == Flight.Make.PIPE else "Make a repair part",
					"picture": "pipe" if what == Flight.Make.PIPE else "part",
					"needs": {"scrap": T.FORGE[what][0]}, "heat": 1 if what == Flight.Make.PIPE else 3, "ready": true,
					"note": "Makes %d" % int(T.FORGE[what][2]) if int(T.FORGE[what][2]) > 1 else ""}
				if flight.queue.size() >= T.MOST_QUEUED:
					row["ready"] = false
					row["note"] = "The forge is full"
				elif not flight.stores.has("scrap", T.FORGE[what][0]):
					row["ready"] = false
					row["note"] = "Need more scrap"
				rows.append(row)
			rows.append({"key": "wall", "name": "Blueprints", "picture": "plans", "ready": true,
				"note": ""})
		"build":
			for what: String in unlocked():
				var ready: bool = can_build(what)
				rows.append({"key": what, "name": BUILD_NAMES[what], "picture": {"room": "plans", "bubble": "part", "sonar": "part", "chart": "plans"}.get(what, what),
					"needs": T.BUILD_NEEDS[what], "ready": ready, "note": "" if ready else "Need more"})
	rows.append({"key": "close", "name": "Close"})
	return rows


# --- The inventory screen: what you're carrying, the stores and the hold. It opens from anywhere ---

## Things in the stores you can use from the inventory screen, and the word on their button. Food makes you well fed,
## and a bottle of lamp oil goes in the tank.
const USABLE: Dictionary[String, String] = {"apples": "Eat", "fish": "Eat", "pumpkin": "Eat", "bottles": "Pour in", "fire_ice": "Burn",
	"tank": "Fit", "propeller": "Fit", "plates": "Fit"}
## What each thing in the stores is called on the inventory screen.
const ITEM_NAMES: Dictionary[String, String] = {
	"scrap": "Scrap", "pipe": "Pipe", "part": "Repair parts", "boiler": "Boiler", "plans": "Store room plans",
	"drawing": "Ship drawings", "sample": "Air samples", "instrument": "Instruments",
	"apples": "Apples", "fish": "Fish", "pumpkin": "Pumpkin", "bottles": "Bottles",
	"tank": "Bigger tank", "propeller": "Brass propeller", "plates": "Hull plates", "crystal": "Amber crystals", "fire_ice": "Fire ice", "diamond": "Diamonds"}


## How full the hold is, in words ("3 crates of 4 crates"), in the open sky. "" on the fixed route, where the
## stores have no limit.
var hold_line: String = ""
## How many more crates' worth would fit aboard. No end of it on the fixed route.
var hold_left: float = INF
## The inventory's showing what you could throw over the side, instead of what you could use.
var _throwing: bool = false


func _inventory_title() -> String:
	if _throwing:
		return "Throw over the side  ·  Hold %s" % hold_line
	return "Inventory" if hold_line == "" else "Inventory  ·  Hold %s" % hold_line


func inventory_open() -> bool:
	return panel != null and panel.kind == "inventory"


## Opens the inventory screen, or closes it if it's open. Anything else you're holding is let go of, except a crate
## you're carrying, which you keep. You stand still while it's open, and the game keeps going.
func _toggle_inventory() -> void:
	if inventory_open():
		panel.close()
		return
	if player.hauling or player.overboard:
		return
	_end_press()
	if in_menu():
		panel.close()
	if held != null and held.crate == null:
		let_go()
	target = null
	player.still = true
	_throwing = false
	_fill_inventory()
	panel.open("inventory", _inventory_title(), _inventory_rows())
	sounds.play("click", 0.5, 1.1)


## Straight to what you could throw over the side, for when she's too full to cast off. Nothing happens if there's nothing to throw.
func open_throwing() -> void:
	if inventory_open() or not flight.stores.space() > 0.0:
		return
	_toggle_inventory()
	if inventory_open():
		_throwing = true
		panel.open("inventory", _inventory_title(), _inventory_rows())
		panel.pick = 0


## Whether there's room aboard for what's in a crate. What's in one that's already on your ship is taking up room as it is.
func _room_for(c: Crate) -> bool:
	if not docked or c.position.x <= Ship.DECK_RIGHT + 150.0:
		return true
	var needs: float = 0.0
	for k: String in c.contents:
		needs += Stores.bulk_each(k) * float(c.contents[k])
	return needs <= hold_left + 0.01


## A row for each thing in the stores. The ones you can use can be chosen, and the rest are only shown.
func _inventory_rows() -> Array[Dictionary]:
	if _throwing:
		return _throw_rows()
	var rows: Array[Dictionary] = []
	for k: String in Stores.KINDS:
		var n: int = flight.stores.count[k]
		if n <= 0:
			continue
		var usable: bool = k in USABLE
		rows.append({"key": "use:" + k if usable else "", "name": ITEM_NAMES[k], "picture": k, "count": n,
			"button": USABLE.get(k, ""), "skip": not usable})
	if rows.is_empty():
		rows.append({"key": "", "name": "Nothing yet", "skip": true})
	elif hold_line != "":
		rows.append({"key": "throwing", "name": "Throw things over the side"})
	if flight.foul_holds() > 0.0 and flight.foul >= 1.0:
		rows.append({"key": "vent_foul", "name": "Vent the foul air over the side (%d%% full)" % int(round(100.0 * flight.foul / flight.foul_holds()))})
	rows.append({"key": "close", "name": "Close"})
	return rows


## A row for each thing in the stores that takes up room, each throwing a crate's worth over the side.
func _throw_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for k: String in Stores.KINDS:
		var n: int = flight.stores.count[k]
		if n <= 0 or Stores.bulk_each(k) <= 0.0:
			continue
		rows.append({"key": "throw:" + k, "name": ITEM_NAMES.get(k, k.capitalize()), "picture": k, "count": n,
			"button": "Throw out %d" % mini(n, Stores.crate_of(k))})
	if rows.is_empty():
		rows.append({"key": "", "name": "Nothing in the stores takes up room", "skip": true})
	rows.append({"key": "back", "name": "Done"})
	return rows


## Throws a crate's worth of something over the side, to make room in the hold.
func _throw_out(k: String) -> void:
	var n: int = mini(flight.stores.count[k], Stores.crate_of(k))
	if n <= 0 or not flight.stores.take(k, n):
		return
	sounds.play("whoosh", 0.6, 0.9)
	hud.say("%d %s over the side." % [n, String(ITEM_NAMES.get(k, k)).to_lower()], 3.5, "done")


## What you're carrying, and what's in the hold, for the screen's other two columns.
func _fill_inventory() -> void:
	var c: Crate = carrying()
	var hold: Array[String] = []
	for k: Crate in crates:
		if k.gone() or k.carried or k.hung or k.over_edge or k.tag.begins_with("fixed-"):
			continue
		# Everything aboard is in the hold, crates lashed on deck too, but not what's still on a wreck or the quay.
		if Ship.aboard(k.position) and k.position.x < Ship.DECK_RIGHT + 30.0:
			hold.append(k.describe())
	panel.info = {"hands": c.describe() if c != null else "Nothing", "hold": hold}


func _step_inventory() -> void:
	target = null
	_fill_inventory()
	panel.title = _inventory_title()
	panel.refresh(_inventory_rows())
	if player.overboard or player.hauling:
		panel.close()


## Uses something from the stores. Food makes you well fed for a while, and lamp oil and fire ice go in the tank.
func _use_item(k: String) -> void:
	if not flight.stores.has(k):
		return
	if World.UPGRADES.has(k):
		flight.stores.take(k)
		flight.fit_upgrade(k)
		ship.refresh_built()
		hud.say(World.UPGRADES[k]["fitted"], 6.0)
		sounds.play("boom", 0.7)
		sounds.play("clang", 0.7, 1.1)
		sounds.play("bell", 0.6)
		bumped.emit(0.5)
		fitted.emit(k)
		return
	if T.FOOD.has(k):
		if player.well_fed > T.FOOD[k] * 0.5:
			hud.no("You're still well fed")
			sounds.play("click", 0.4, 0.9)
			return
		flight.stores.take(k)
		player.well_fed = T.FOOD[k]
		hud.say("You ate the %s." % _one_of(k), 3.0, "done")
		sounds.play("clink", 0.6, 0.8)
	elif k == "bottles":
		if flight.pour_oil() <= 0.0:
			hud.no("The heat tank's full")
			sounds.play("click", 0.4, 0.9)
			return
		flight.stores.take(k)
		hud.say("The lamp oil went in the tank.", 2.5, "done")
		sounds.play("whoosh", 0.7, 0.8)
	elif k == "fire_ice":
		if flight.burn_ice() <= 0.0:
			hud.no("The heat tank's full")
			sounds.play("click", 0.4, 0.9)
			return
		flight.stores.take(k)
		hud.say("It went up in blue flame, and the tank's a bit fuller.", 2.5, "done")
		sounds.play("whoosh", 0.8, 1.3)


## What you'd call one of them.
static func _one_of(k: String) -> String:
	return {"apples": "apple", "fish": "fish", "pumpkin": "pumpkin"}.get(k, k)


## Keeps the open panel up to date, such as how much scrap there is.
func refresh_panel() -> void:
	if in_menu() and panel.is_open() and panel.kind == held.menu:
		panel.title = _menu_title()
		panel.refresh(_menu_rows())


func _on_chosen(kind: String, key: String) -> void:
	_quiet = 0.25
	if kind == "inventory":
		if key.begins_with("use:"):
			_use_item(key.trim_prefix("use:"))
		elif key.begins_with("throw:"):
			_throw_out(key.trim_prefix("throw:"))
		elif key == "vent_foul":
			flight.foul = 0.0
			sounds.play("whoosh", 0.7, 0.6)
			hud.say("The foul air's gone over the side.", 4.0, "done")
			panel.open("inventory", _inventory_title(), _inventory_rows())
		elif key == "throwing" or key == "back":
			_throwing = key == "throwing"
			panel.open("inventory", _inventory_title(), _inventory_rows())
			panel.pick = 0
		return
	if not in_menu():
		return
	match kind:
		"forge":
			if key == "wall":
				panel.close()
				hud.show_wall()
				return
			_forge(Flight.Make.PIPE if key == "pipe" else Flight.Make.PART)
			refresh_panel()
		"build":
			_start_building(key)


func _on_closed(kind: String) -> void:
	_quiet = 0.25
	if kind == "inventory":
		player.still = false
		sounds.play("click", 0.3, 0.8)
		return
	if in_menu():
		sounds.play("click", 0.3, 0.8)
		held = null
		player.busy = false
		player.hold_at = Vector2.INF


## Hooks this up to the menu. Call unhook() before throwing it away.
func hook(new_panel: MenuPanel) -> void:
	panel = new_panel
	panel.chosen.connect(_on_chosen)
	panel.closed.connect(_on_closed)


func unhook() -> void:
	if panel.is_open():
		panel.close()
	panel.chosen.disconnect(_on_chosen)
	panel.closed.disconnect(_on_closed)


# --- Building: choose from a list of what you've unlocked, then an outline puts it where you want it ---

## What's on the build list now. The boiler's there from the start, and the store room once you've got its plans.
## Valves are there once you've laid some pipe.
func unlocked() -> Array[String]:
	var out: Array[String] = []
	if not Pipes.PREBUILT:
		out.append("pipe")
		if not flight.pipes.pieces.is_empty():
			out.append("valve")
	if not flight.boiler_built:
		out.append("boiler")
	if flight.stores.has("plans") and not flight.room_built:
		out.append("room")
	if flight.boiler_built and not flight.bubble_built and flight.known.has("bubble"):
		out.append("bubble")
	# The rest come from blueprints you've worked out at the forge.
	if flight.known.has("sonar") and not flight.sonar_built:
		out.append("sonar")
	if flight.known.has("chart") and not flight.chart_built:
		out.append("chart")
	return out


## Whether the stores have everything this needs.
func can_build(what: String) -> bool:
	var needs: Dictionary = T.BUILD_NEEDS[what]
	for k: String in needs:
		if not flight.stores.has(k, needs[k]):
			return false
	return true


func _toggle_build() -> void:
	if is_building():
		let_go()
		sounds.play("clunk", 0.3, 0.8)
		return
	if player.hauling or player.overboard or player.ladder >= 0:
		return
	if carrying() != null:
		hud.no("Put the crate down first")
		return
	var t: Thing = _thing("build", player.position, player.position, Vector2.ZERO)
	_open_menu(t)


## Closes the build list and starts building what you chose: its outline follows you until you confirm.
func _start_building(what: String) -> void:
	if not can_build(what):
		hud.no(_still_needs(what))
		return
	if what == "bubble":
		# The Breath Bubble machine has its own place in the cabin, so there's nothing to line up.
		var needs: Dictionary = T.BUILD_NEEDS[what]
		for k: String in needs:
			flight.stores.take(k, needs[k])
		flight.bubble_built = true
		let_go()
		sounds.play("boom", 0.8)
		sounds.play("clang", 0.5, 0.9)
		fx.dust(Ship.BUBBLE_MACHINE, 14, 1.1)
		built.emit("bubble")
		return
	if what == "chart":
		# The instruments go on the map table by the wheel.
		var chart_needs: Dictionary = T.BUILD_NEEDS[what]
		for k: String in chart_needs:
			flight.stores.take(k, chart_needs[k])
		flight.chart_built = true
		let_go()
		sounds.play("clink", 0.6)
		sounds.play("click", 0.5, 0.8)
		built.emit("chart")
		return
	if what == "sonar":
		# The Sonar set goes beside the ladder on the upper deck.
		var needs: Dictionary = T.BUILD_NEEDS[what]
		for k: String in needs:
			flight.stores.take(k, needs[k])
		flight.sonar_built = true
		let_go()
		sounds.play("clang", 0.6, 1.1)
		fx.dust(Ship.SONAR, 10, 0.9)
		built.emit("sonar")
		return
	panel.close()
	sounds.play("clunk", 0.5, 1.3)
	var key: String = {"pipe": "pipe", "part": "mend", "valve": "fit_valve"}.get(what, "place")
	held = _thing(key, player.position, player.position, Vector2.ZERO)
	player.busy = false
	placing = what
	aim = Vector2i.ZERO
	_lay_wait = 0.0
	_quiet = 0.25


func _still_needs(what: String) -> String:
	match what:
		"pipe":
			return "No pipe left. The forge can make some"
		"part":
			return "No repair parts left. The forge can make one"
		"valve":
			return "A valve takes %d pipe" % int(T.BUILD_NEEDS["valve"]["pipe"])
		"boiler":
			return "The boiler's still on the wreck"
	if what == "bubble":
		return "That takes %d repair parts and %d pipe" % [int(T.BUILD_NEEDS[what]["part"]), int(T.BUILD_NEEDS[what]["pipe"])]
	return "That takes %d repair parts" % int(T.BUILD_NEEDS[what]["part"])


## Where the boiler or the store room would go: in front of you, on the floor you're on, lined up with the pipe.
func _find_place() -> Dictionary:
	var size: Vector2 = Ship.BOILER_SIZE if placing == "boiler" else T.ROOM_SIZE
	var floor_y: float = Place.floor_of(player.feet().y)
	var want: float = player.position.x + player.facing * (Player.RADIUS + size.x * 0.5 + 10.0)
	# It snaps to the ship's building grid: its left edge is always on one of the grid's lines, like everything built.
	var x: float = Place.snap(want - size.x * 0.5) + size.x * 0.5
	var feet: Vector2 = Vector2(x, floor_y)
	var berth: bool = placing == "boiler" and Pipes.PREBUILT
	var far: bool = false
	if berth:
		# Built-in pipe: the boiler goes on whichever berth is nearest.
		feet = Ship.BOILER_BERTHS[0]
		for b: Vector2 in Ship.BOILER_BERTHS:
			if b.distance_to(player.feet()) < feet.distance_to(player.feet()):
				feet = b
		x = feet.x
		far = feet.distance_to(player.feet()) > 190.0
	var r: Rect2 = Place.box(feet, size)
	var out: Dictionary = {"feet": feet, "why": "", "tip": 0.0, "pipe": -1}
	var weight: float = T.BOILER_WEIGHT if placing == "boiler" else T.ROOM_WEIGHT * T.CARGO_WEIGHT
	out["tip"] = clampf(weight * x / 2600.0, -1.0, 1.0)
	var why: String = Place.why_not(r, Place.crate_boxes(crates) + ship.built_boxes(false))
	if far:
		why = "The boiler bolts down on one of her two bed plates, where the pipe's already run: down in the hold by the tank, or up at the bow by the scoop."
	if why == Place.OK and not berth:
		for p: Pipes.Piece in flight.pipes.pieces:
			if r.grow(-2.0).has_point(Pipes.at(p.a)) or r.grow(-2.0).has_point(Pipes.at(p.b)):
				why = "There's pipe in the way."
	if why == Place.OK and placing == "room" and flight.boiler_built and not flight.connected():
		# It mustn't cut off every way pipe could reach the boiler.
		flight.pipes.built.append(r)
		if flight.pipes.shortest(flight.pipes.tank, flight.pipes.boiler).is_empty():
			why = "It would block the boiler's pipe."
		flight.pipes.built.pop_back()
	if why == Place.OK and placing == "boiler":
		var path: Array[Vector2i] = flight.pipes.shortest(flight.pipes.tank, Pipes.places_in(r))
		if path.is_empty():
			why = "Pipe couldn't reach it there."
		else:
			out["pipe"] = 0 if berth else path.size() - 1
	out["why"] = why
	return out


func _use_place(confirm: bool) -> void:
	place_spot = _find_place()
	if not confirm:
		return
	if place_spot["why"] != Place.OK:
		hud.no(place_spot["why"])
		return
	if not can_build(placing):
		hud.no(_still_needs(placing))
		let_go()
		return
	var needs: Dictionary = T.BUILD_NEEDS[placing]
	for k: String in needs:
		flight.stores.take(k, needs[k])
	var feet: Vector2 = place_spot["feet"]
	var what: String = placing
	if what == "boiler":
		flight.boiler_built = true
		flight.boiler_at = feet
		flight.boiler_x = feet.x
		flight.boiler_share = 1.0
		flight.near_scoop = feet.x >= T.BOOST_FROM
		flight.pipes.boiler = Pipes.places_in(ship.boiler_box())
	else:
		flight.room_built = true
		flight.room_at = feet
		flight.pipes.built.append(ship.room_box())
	ship.refresh_built()
	sounds.play("boom", 0.8)
	sounds.play("clang", 0.5, 0.9)
	fx.dust(feet, 14, 1.1)
	bumped.emit(0.4)
	let_go()
	built.emit(what)


## A valve: walk to a piece of pipe you've laid, and confirm to build a valve into it. Then grab the valve to open
## or shut it. The boiler only draws heat while every valve on its way from the tank is open.
## Whether you could reach a valve here from the floor below it. Valves only go where you can reach them.
static func valve_reachable(mid: Vector2) -> bool:
	return absf(Ship.stand_for(mid).y - mid.y) <= T.VALVE_REACH


func _use_valve(confirm: bool) -> void:
	valve_on = null
	var best: float = INF
	for p: Pipes.Piece in flight.pipes.pieces:
		if p.valve:
			continue
		var mid: Vector2 = (Pipes.at(p.a) + Pipes.at(p.b)) * 0.5
		if not near(Ship.stand_for(mid), 110.0) or not valve_reachable(mid):
			continue
		var gap: float = absf(mid.x - player.position.x) + absf(mid.y - player.position.y) * 0.3
		if gap < best:
			best = gap
			valve_on = p
	if not confirm:
		return
	if valve_on == null:
		hud.no("That has to go in a pipe you've laid")
		return
	if not can_build("valve"):
		hud.no(_still_needs("valve"))
		let_go()
		return
	flight.stores.take("pipe", T.BUILD_NEEDS["valve"]["pipe"])
	valve_on.valve = true
	valve_on.shut = false
	var mid: Vector2 = (Pipes.at(valve_on.a) + Pipes.at(valve_on.b)) * 0.5
	sounds.play("clang", 0.5, 1.2)
	sounds.play("clunk", 0.5, 1.5)
	fx.dust(mid, 6, 0.7, Color("ffd98a"))
	valve_on = null
	let_go()
	built.emit("valve")


## A new part: walk to something that's broken, and confirm to fit it.
func _use_mend(confirm: bool) -> void:
	mending = -1
	var best: float = INF
	for p: int in MACHINES:
		if flight.broken(p) and near(ship.part_stand(p), 110.0):
			var gap: float = absf(ship.part_stand(p).x - player.position.x)
			if gap < best:
				best = gap
				mending = p
	if not confirm:
		return
	if mending < 0:
		hud.no("Nothing here to mend")
		return
	_fit(mending)
	let_go()


func _fit(part: int) -> void:
	# One repair part mends anything of the ship's own, a machine or a pipe.
	flight.stores.take("part")
	flight.fit_new(part)
	replaced += 1
	sounds.play("clang", 0.5, 1.3)
	fx.sparkle(ship.part_point(part))
	hud.say("That's as good as new.", 2.5, "done")


# --- Laying pipe: start from the tank, the boiler or the end of a pipe, then lay a piece at a time ---

## Where you could start laying pipe from here. Burst pipe and broken pieces are here too, to lay a new piece
## over them.
func _find_starts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var net: Pipes = flight.pipes
	# Only the edges of the tank and the boiler: places inside them have nowhere for pipe to go.
	var spots: Array[Vector2i] = []
	for n: Vector2i in net.tank + net.boiler:
		if Pipes.WAYS.any(func(w: Vector2i) -> bool: return net.open(n + w)):
			spots.append(n)
	for p: Pipes.Piece in net.pieces:
		for n: Vector2i in [p.a, p.b]:
			if not net.is_end(n) and net.pieces_at(n).size() == 1 and not spots.has(n):
				spots.append(n)
	for n: Vector2i in spots:
		out.append({"node": n, "at": Pipes.at(n)})
	for p: Pipes.Piece in net.pieces:
		if p.broken:
			out.append({"piece": p, "at": (Pipes.at(p.a) + Pipes.at(p.b)) * 0.5})
	for part: int in SHIP_PIPES:
		if flight.broken(part):
			out.append({"part": part, "at": ship.part_point(part)})
	var feet: Vector2 = player.feet()
	var close: Array[Dictionary] = []
	for s: Dictionary in out:
		var at: Vector2 = s["at"]
		if absf(at.x - player.position.x) < 110.0 and at.y > feet.y - 300.0 and at.y < feet.y + 190.0:
			close.append(s)
	# Mending comes first, because it's more urgent and the boiler's pipe may be right beside it.
	var far: Callable = func(s: Dictionary) -> float:
		return (s["at"] as Vector2).distance_to(player.position) - (300.0 if not s.has("node") else 0.0)
	close.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return far.call(a) < far.call(b))
	return close


## The piece you'd lay next, or take up: {"next", "why", "take"}.
func pipe_next() -> Dictionary:
	if not has_end or aim == Vector2i.ZERO:
		return {}
	var net: Pipes = flight.pipes
	var next: Vector2i = pipe_end + aim
	var there: Pipes.Piece = net.piece_between(pipe_end, next)
	if there != null:
		# You can only take up the last piece of an open end.
		if net.pieces_at(pipe_end).size() == 1:
			return {"next": next, "why": "", "take": true}
		return {"next": next, "why": "There's pipe there already.", "take": false}
	var why: String = net.why_not(pipe_end, next)
	if why == "" and not flight.stores.has("pipe"):
		why = "There's no more pipe in the stores."
	return {"next": next, "why": why, "take": false}


func _use_pipe(dt: float, move: Vector2, confirm: bool) -> void:
	_lay_wait = maxf(0.0, _lay_wait - dt)
	var net: Pipes = flight.pipes
	if not has_end:
		starts = _find_starts()
		if not confirm:
			return
		if starts.is_empty():
			hud.no("Pipe starts from the tank, the boiler or another pipe")
			return
		var s: Dictionary = starts[0]
		if s.has("node"):
			has_end = true
			pipe_end = s["node"]
			aim = _first_aim()
			player.busy = true
			# The press that started it doesn't lay a piece too.
			_lay_wait = 0.4
			sounds.play("clunk", 0.5, 1.2)
			starts.clear()
		elif not s.has("piece"):
			hud.no("That's her own pipe. Hold %s to mend it" % hud.word_for("grab"))
		elif not flight.stores.has("pipe", 1):
			hud.no(_still_needs("pipe"))
		else:
			_mend_piece(s["piece"])
		return
	# Aim with the movement controls, and confirm to lay a piece. Hold confirm to keep going.
	if absf(move.x) > 0.5 and absf(move.x) >= absf(move.y):
		aim = Vector2i(int(signf(move.x)), 0)
	elif absf(move.y) > 0.5:
		aim = Vector2i(0, int(signf(move.y)))
	var end_at: Vector2 = Pipes.at(pipe_end)
	player.hold_at = end_at
	var floor_y: float = Place.floor_of(player.feet().y)
	player.follow_x = clampf(end_at.x, -500.0, -254.0) if floor_y == Ship.UPPER_Y else clampf(end_at.x, -490.0, 490.0)
	var go: bool = confirm or (Input.is_action_pressed("grab") or Input.is_action_pressed("jump")) and _lay_wait <= 0.0
	if not go:
		return
	# A tap lays one piece. Keep holding, and after a moment they go down one after another.
	_lay_wait = T.LAY_HOLD if confirm else T.LAY_REPEAT
	var next: Dictionary = pipe_next()
	if next.is_empty():
		return
	if next["take"]:
		var p: Pipes.Piece = net.piece_between(pipe_end, next["next"])
		net.take_up(p)
		if not p.broken:
			flight.stores.add("pipe")
		if p.valve:
			flight.stores.add("pipe", T.BUILD_NEEDS["valve"]["pipe"])
		pipe_end = next["next"]
		sounds.play("clunk", 0.5, 0.8)
		_check_broken_pipe()
		return
	if next["why"] != "":
		if confirm:
			hud.no(next["why"])
		return
	var was_joined: bool = flight.connected()
	net.lay(pipe_end, next["next"])
	flight.stores.take("pipe")
	pipe_end = next["next"]
	sounds.play("clang", 0.35, 0.9 + 0.04 * float(net.pieces.size() % 12))
	sounds.play("clunk", 0.6, 1.1)
	fx.dust(Pipes.at(pipe_end), 5, 0.7, Color("ffd98a"))
	bumped.emit(0.06)
	if flight.connected() and not was_joined:
		let_go()
	elif net.is_end(pipe_end) or net.pieces_at(pipe_end).size() > 1:
		# It's joined something, so there's nowhere further to go from here.
		let_go()


## Which way to aim first: carry on the way the pipe goes, or towards the boiler if you're starting fresh.
func _first_aim() -> Vector2i:
	var net: Pipes = flight.pipes
	var here: Array[Pipes.Piece] = net.pieces_at(pipe_end)
	if here.size() == 1:
		return pipe_end - here[0].other(pipe_end)
	if flight.boiler_built and net.tank.has(pipe_end):
		var path: Array[Vector2i] = net.shortest([pipe_end] as Array[Vector2i], net.boiler)
		if path.size() > 1:
			return path[1] - path[0]
	for w: Vector2i in Pipes.WAYS:
		if net.why_not(pipe_end, pipe_end + w) == "":
			return w
	return Vector2i.RIGHT


## Lays a new piece over a broken one.
func _mend_piece(p: Pipes.Piece) -> void:
	flight.stores.take("pipe")
	p.broken = false
	replaced += 1
	_check_broken_pipe()
	sounds.play("clang", 0.5, 1.3)
	fx.sparkle((Pipes.at(p.a) + Pipes.at(p.b)) * 0.5)
	hud.say("That's as good as new.", 2.5, "done")
	let_go()


## Once none of the boiler's pipe is broken, it's fixed.
func _check_broken_pipe() -> void:
	if flight.broken(Flight.Part.PIPE_BOILER) and flight.broken_pipe() == null:
		flight.fit_new(Flight.Part.PIPE_BOILER)


# --- Crates: carry them, let go of them anywhere, tie them down, or open them ---

## The crate you're carrying, or null.
func carrying() -> Crate:
	return player.held if player.held != null and player.held.carried else null


## The use key lets go of a crate you're carrying. It always works: the crate drops where you are.
## The back button: puts down what you're carrying (tied, where it lands), or stops what you're doing. True if it did.
func back() -> bool:
	if held == null or held.key == "menu":
		return false
	var c: Crate = carrying()
	if c != null and held.crate == c:
		_drop(c, true)
	else:
		let_go()
	return true


## Lets go of a crate. It falls from your hands and lands wherever it lands. With "tie_it", it's tied down once it's
## landed and stopped, if that's on your own ship.
func _drop(c: Crate, tie_it: bool = false) -> void:
	c.drop(player.drop_point(c), Vector2(player.linear_velocity.x * 0.3, 0.0))
	player.hands_free()
	sounds.play("knock", 0.25, 1.2)
	let_go()
	if tie_it and Ship.on_her(c.position):
		_to_tie[c] = 0.0
		player.tie_started.emit()


## Ties down the crates you put down, once each has landed and stopped. One that never settles, such as
## one that's gone over the side, isn't tied.
func _step_tying(dt: float) -> void:
	for c: Crate in _to_tie.keys():
		_to_tie[c] += dt
		if c.gone() or c.carried or c.hung or c.over_edge or _to_tie[c] > 4.0:
			_to_tie.erase(c)
		elif c.supported and c.linear_velocity.length() < 20.0 and _to_tie[c] > 0.15:
			_to_tie.erase(c)
			c.tie()
			if c.tied:
				player.tied_down.emit(c)


## Carrying a crate: the use key or jump puts it down, and on your own ship it's tied down where it lands.
func _use_crate(confirm: bool) -> void:
	var c: Crate = held.crate
	# The body lets go by itself if the crate gets away from you.
	if player.held != c:
		let_go()
		return
	if confirm:
		_drop(c, true)


## Opens a crate. Everything inside goes into the stores, and the empty crate's gone. What went in rises from it.
func _open(c: Crate) -> void:
	var words: Array[String] = []
	for k: String in Stores.KINDS:
		if c.contents.get(k, 0) > 0:
			words.append("+%d %s" % [c.contents[k], Crate.STORE_WORDS[k]])
	if c.crowns > 0:
		flight.money += c.crowns
		words.push_front("+%s" % preload("res://open_sky.gd").money(c.crowns))
	if words.is_empty():
		words.append("+%s" % Crate.NAMES[c.kind])
	flight.stores.unpack(c.contents, c.mass)
	sounds.play("knock", 0.6, 0.8)
	sounds.play("clink", 0.4, 0.6)
	fx.splinters(c.position, 10, Crate.WOOD[c.kind].lightened(0.2))
	gained.emit(c.position + Vector2(0, -c.size.y * 0.5), words)
	if player.held == c:
		player.hands_free()
	c.unpack()
	if held != null and held.crate == c:
		let_go()
	opened.emit(c)


# --- The winch ---

## The boiler's crate has to be in the winch's reach, and the ship has to be slow.
func wreck_in_reach() -> bool:
	return boiler_close() and slow_enough()


## Near enough to get a line on the wreck, with something still on it.
func wreck_close() -> bool:
	return World.is_wreck() and not (World.detour < 0 and World.consumed.has(World.index)) and (not winch.salvage_left.is_empty() or World.place().get("horizon", false)) and Flight.WINCH_REACH.has_point(StormView.boiler_spot(flight))


func boiler_close() -> bool:
	return Flight.WINCH_REACH.has_point(StormView.boiler_spot(flight))


func slow_enough() -> bool:
	return Vector2(flight.speed, flight.climb_speed).length() < T.HAUL_SPEED


## With no crane, you throw a grappling line from the bow and haul the wreck in by hand.
func _throw_line() -> void:
	if grappled or docked:
		# The line that tied her up lets her go again.
		cast_off.emit()
	elif vender_close:
		if slow_enough():
			grapple_vender.emit()
		else:
			hud.no("Too fast for the line")
	elif city_close and not wreck_close():
		if slow_enough():
			grapple_city.emit()
		else:
			hud.no("Too fast for the line")
	elif not wreck_close():
		hud.no("Nothing near enough")
	elif not slow_enough():
		hud.no("Too fast for the line")
	else:
		grapple.emit()


func _use_winch(confirm: bool) -> void:
	player.hold_at = Ship.WINCH + Vector2(0, -30)
	if winch.moving:
		_click()
	if not confirm:
		return
	if boarding and winch.crate == null and winch.can_hook == null:
		if not grappled and not docked and wreck_close():
			if slow_enough():
				grapple.emit()
			else:
				hud.no("Too fast for the line")
		else:
			# Nothing for the winch to do, so the use key steps away from it.
			let_go()
		return
	if winch.crate != null:
		if winch.is_resting():
			winch.let_go()
			sounds.play("unrope", 0.5, 1.2)
		else:
			hud.no("Lower the crate onto something first")
	elif winch.can_hook == null:
		if boiler_close() and winch.salvage_left.has(World.key_crate()):
			hud.no("Nothing under the hook")
		else:
			let_go()
	elif winch.can_hook.on_wreck and not slow_enough():
		hud.no("Too fast for the hook")
	else:
		var heavy: bool = winch.can_hook.on_wreck and winch.can_hook.salvage == World.key_crate()
		winch.hook_it()
		sounds.play("clang", 0.5, 0.7 if heavy else 1.1)
		bumped.emit(0.3 if heavy else 0.08)
		if heavy:
			tip.emit("heavy", "That's the boiler, and it's heavy. Put it down on deck before you open it.", 5.0)
