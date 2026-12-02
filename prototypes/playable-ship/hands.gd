extends RefCounted
## Your hands. One button grabs the thing that's lit up, and pressing it again lets go.
## While you're holding something, the movement controls work it and the jump button confirms.
## Using the forge, a crate or the stores opens a menu in the middle of the screen (panel.gd), and so does the
## build button. Choose something to build, and its outline shows where it'll go.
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
const Pipes := preload("res://pipes.gd")
const MenuPanel := preload("res://panel.gd")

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
	## For a menu: which one it is.
	var menu: String = ""
	## For a valve on pipe you've laid: which piece it's on.
	var piece: Pipes.Piece = null

## What you can build, and what each one's called.
const BUILDS: Array[String] = ["pipe", "valve", "part", "boiler", "room"]
const BUILD_NAMES: Dictionary[String, String] = {"pipe": "Pipe", "valve": "Valve", "part": "New part", "boiler": "Boiler", "room": "Store room"}
## What each crate's menu is called.
const CRATE_TITLES: Array[String] = ["Crate of apples", "Crate of bottles", "Crate of fish", "Crate of books",
	"Pumpkin crate", "Crate of junk", "Crate with plans", "The boiler's crate"]
## The ship's parts that a new part replaces. Pipe replaces the rest.
const MACHINES: Array[int] = [Flight.Part.BURNER_LEFT, Flight.Part.BURNER_RIGHT, Flight.Part.PROPELLER, Flight.Part.SCOOP]
## The places on the ship's own pipes that can burst.
const SHIP_PIPES: Array[int] = [Flight.Part.PIPE_LEFT, Flight.Part.PIPE_RIGHT, Flight.Part.PIPE_SCOOP, Flight.Part.PIPE_WORKSHOP]

var flight: Flight
var ship: Ship
var player: Player
var winch: Winch
var crates: Array[Crate] = []
var sounds: Sounds
var fx: Fx
var hud: Hud
var panel: MenuPanel

## What you'd grab now, or null.
var target: Thing = null
## Everything you could grab from where you are now, best first.
var reachable: Array[Thing] = []
## The next best thing in reach, which the second grab button (Q, X or Square) uses. Null if there's only one.
var second: Thing = null
## What you're holding, or null. A menu is "menu". Building uses "place", "pipe", "fit_valve" and "mend".
var held: Thing = null
## The wheel: which way you're steering, with up and right positive. The game reads these.
var steering: Vector2 = Vector2.ZERO
## How many parts have been replaced.
var replaced: int = 0
var next_seen: bool = false
## Where the crate you're carrying would go: {"feet", "why"}.
var spot: Dictionary = {}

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
## After a menu closes or something's chosen from it, the same press doesn't do anything else too.
var _quiet: float = 0.0
## The valve you'd build into pipe you've laid: the piece it would go on, or null.
var valve_on: Pipes.Piece = null

## Something worth saying once per trip. The game decides whether to.
signal tip(key: String, text: String, seconds: float)
signal bumped(amount: float)
signal opened(crate: Crate)
signal built(what: String)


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
	# While you're carrying something or building, only the places it can go light up.
	if carrying() != null or is_building() or in_menu():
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
	if flight.boiler_built:
		out.append(_thing("boiler", flight.boiler_at, ship.boiler_door(), Vector2(44, 44)))
	var ledger: Rect2 = ship.stores_spot()
	var stand_y: float = ledger.end.y if flight.room_built else Ship.HOLD_FLOOR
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
	return score


## Whether a valve, or the boiler's door, is open.
func is_open(t: Thing) -> bool:
	match t.key:
		"valve":
			return flight.open_workshop
		"boiler":
			return flight.boiler_door_open
		"pipe_valve":
			return not t.piece.shut
	return false


func _find_target() -> void:
	reachable.clear()
	var scores: Dictionary[Thing, float] = {}
	if not player.hauling and not player.overboard and not player.stunned() and player.ladder < 0:
		for t: Thing in things():
			var score: float = _score(t)
			if score < INF:
				scores[t] = score
				reachable.append(t)
	reachable.sort_custom(func(a: Thing, b: Thing) -> bool: return scores[a] < scores[b])
	target = reachable[0] if reachable.size() > 0 else null
	second = reachable[1] if reachable.size() > 1 else null


# --- Grabbing and letting go ---

func step(dt: float, locked: bool) -> void:
	_click_wait = maxf(0.0, _click_wait - dt)
	_rope_wait = maxf(0.0, _rope_wait - dt)
	_wanted = maxf(0.0, _wanted - dt)
	steering = Vector2.ZERO
	_quiet = maxf(0.0, _quiet - dt)
	# So the press that confirms something never makes you jump too.
	player.no_jump = held != null or _quiet > 0.0
	var pressed: bool = Input.is_action_just_pressed("grab") and _quiet <= 0.0
	var pressed_second: bool = Input.is_action_just_pressed("grab_2") and _quiet <= 0.0
	var build: bool = Input.is_action_just_pressed("build") and _quiet <= 0.0
	if locked:
		target = null
		second = null
		if in_menu():
			panel.close()
		if is_building():
			let_go()
		return
	if in_menu():
		# The menu reads its own controls. It closes if you're knocked away, or the crate gets away from you.
		target = null
		second = null
		var c: Crate = held.crate
		if player.overboard or player.hauling or player.stunned() or c != null and (c.gone() or c.hung or c.over_edge or player.distance_to(c) > T.REACH + 40.0):
			panel.close()
		return
	if build:
		_toggle_build()
		_find_target()
		return
	if held != null:
		target = null
		second = null
		if pressed or pressed_second:
			_release()
			_find_target()
			return
		_use(dt)
		return
	_find_target()
	if pressed_second and second != null:
		# The second thing in reach has its own button.
		_wanted = 0.0
		_grab(second)
		return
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
			hud.say("To fix it, press %s and choose %s." % [hud.word_for("build"), "pipe" if flight.is_pipe(p) else "a new part"], 3.5)
			return


func _grab(t: Thing) -> void:
	if t.key in ["bench", "stores"] or t.crate != null:
		_open_menu(t)
		return
	held = t
	target = null
	_side_free = false
	_ran_in = signf(Input.get_axis("move_left", "move_right"))
	_away = 0.0
	player.busy = t.crate == null
	if t.crate != null:
		player.take_crate(t.crate)
	else:
		player.hold_at = t.at
		player.anchor_x = clampf(player.position.x, t.stand.x - 26.0, t.stand.x + 26.0)
		if absf(t.at.x - player.position.x) > 4.0:
			player.facing = signf(t.at.x - player.position.x)
		sounds.play("clunk", 0.45, 1.25)


func let_go() -> void:
	if held == null:
		return
	if held.key == "wheel" and absf(flight.set_speed) > 0.1:
		tip.emit("keeps_going", "The ship keeps its speed while you're away.", 4.0)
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

func _use(dt: float) -> void:
	var move: Vector2 = Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("climb_up", "climb_down"))
	var confirm: bool = Input.is_action_just_pressed("jump") and _quiet <= 0.0
	if absf(move.x) < 0.3 or signf(move.x) != _ran_in:
		_side_free = true
	if held.crate != null:
		_use_crate(confirm)
		return
	if player.overboard or player.hauling:
		let_go()
		return
	match held.key:
		"fit_valve":
			_use_valve(confirm)
			return
		"place":
			_use_place(confirm)
			return
		"pipe":
			_use_pipe(dt, move, confirm)
			return
		"mend":
			_use_mend(confirm)
			return
	if not near(held.stand, 110.0):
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
		"valve", "pipe_valve", "boiler":
			# Up opens it, and down shuts it. Heat only goes through while it's open.
			var open_now: bool = is_open(held)
			if absf(move.y) > 0.5 and open_now != (move.y < 0.0):
				match held.key:
					"valve":
						flight.open_workshop = move.y < 0.0
					"boiler":
						flight.boiler_door_open = move.y < 0.0
					_:
						held.piece.shut = move.y > 0.0
				sounds.play("clunk", 0.5, 1.4)
				sounds.play("creak2", 0.3, 1.6)
				if held.key == "pipe_valve" and not held.piece.shut and flight.tank > 0.5 and flight.connected():
					sounds.play("whoosh", 0.35, 0.7)
			elif _walked_off(dt, move):
				let_go()
		"scoop":
			_use_scoop(dt, move)
		"winch":
			_use_winch(confirm)


func _click() -> void:
	if _click_wait <= 0.0:
		_click_wait = 0.11
		sounds.play("click", 0.3)


func _crank(dt: float, side: int, up: float) -> void:
	flight.crank(side, up * T.CRANK_SPEED * dt)
	_click()
	if up > 0.0 and flight.tank < 0.05:
		tip.emit("crank_empty", "The tank's empty. Try turning the other side down.", 5.0)


func _use_scoop(dt: float, move: Vector2) -> void:
	if move.y > 0.5 and flight.scoop_out < 1.0 and not flight.scoop_dropping:
		flight.lower_scoop()
		sounds.play("unrope", 0.7, 0.6)
	elif move.y < -0.15 and flight.scoop_out > 0.0:
		flight.reel_scoop(dt)
		_click()
	elif _walked_off(dt, move):
		let_go()


# --- The forge: it smelts scrap with heat ---

func _forge(what: int) -> void:
	var scrap: int = T.FORGE[what][0]
	if flight.queue.size() >= T.MOST_QUEUED:
		hud.say("The forge has plenty to make already.", 2.5)
		return
	if not flight.stores.take("scrap", scrap):
		hud.say("There isn't enough scrap. Junk from wrecks will give you more.", 3.5)
		return
	flight.add_to_queue(what)
	sounds.play("clunk", 0.6, 1.5)
	if not flight.open_workshop:
		hud.say("The forge's valve is shut. Open it, by the tank, to start.", 3.5)
	elif flight.tank < 0.5:
		hud.say("The tank's empty. The forge will start when there's heat.", 3.5)


# --- Menus: the forge, building, crates and the stores each open one in the middle of the screen ---

## Opens the menu for something you've used. You hang on to it while the menu's open, and the game keeps going.
func _open_menu(t: Thing) -> void:
	var kind: String = "crate" if t.crate != null else ("forge" if t.key == "bench" else t.key)
	let_go()
	held = _thing("menu", t.stand, t.at, t.size)
	held.menu = kind
	held.crate = t.crate
	held.turn = t.turn
	target = null
	player.busy = true
	if t.crate == null:
		player.hold_at = t.at
		if absf(t.at.x - player.position.x) > 4.0:
			player.facing = signf(t.at.x - player.position.x)
	panel.open(kind, _menu_title(), _menu_rows())
	sounds.play("click", 0.5, 1.0)
	sounds.play("clunk", 0.3, 1.3)


func _menu_title() -> String:
	match held.menu:
		"forge":
			return "The forge"
		"build":
			return "Build"
		"stores":
			return "The stores"
		"crate":
			return CRATE_TITLES[held.crate.kind]
	return ""


## The rows of whichever menu is open. Each one says what it needs, and whether you can do it yet.
func _menu_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	match held.menu:
		"forge":
			for what: int in [Flight.Make.PIPE, Flight.Make.PART]:
				var row: Dictionary = {"key": "pipe" if what == Flight.Make.PIPE else "part",
					"name": "Make pipe" if what == Flight.Make.PIPE else "Make a new part",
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
		"build":
			for what: String in unlocked():
				var ready: bool = can_build(what)
				rows.append({"key": what, "name": BUILD_NAMES[what], "picture": what if what != "room" else "plans",
					"needs": T.BUILD_NEEDS[what], "ready": ready, "note": "" if ready else "Need more"})
		"crate":
			var c: Crate = held.crate
			if c.tied:
				rows.append({"key": "untie", "name": "Untie it"})
			else:
				rows.append({"key": "carry", "name": "Carry it", "note": "It's heavy" if c.mass > 3.0 else ""})
				rows.append({"key": "tie", "name": "Tie it down here"})
			var inside: Dictionary = {}
			for k: String in c.contents:
				if c.contents[k] > 0:
					inside[k] = c.contents[k]
			rows.append({"key": "open", "name": "Open it", "needs": inside,
				"note": "Into the stores" if not inside.is_empty() else "Food and supplies, into the stores"})
	rows.append({"key": "close", "name": "Close"})
	return rows


## Keeps the open menu up to date, such as how much scrap there is.
func refresh_panel() -> void:
	if in_menu() and panel.is_open() and panel.kind == held.menu:
		panel.title = _menu_title()
		panel.refresh(_menu_rows())


func _on_chosen(kind: String, key: String) -> void:
	_quiet = 0.25
	if not in_menu():
		return
	match kind:
		"forge":
			_forge(Flight.Make.PIPE if key == "pipe" else Flight.Make.PART)
			refresh_panel()
		"build":
			_start_building(key)
		"crate":
			_crate_choice(key)


func _on_closed(_kind: String) -> void:
	_quiet = 0.25
	if in_menu():
		sounds.play("click", 0.3, 0.8)
		var m: Thing = held
		held = null
		player.busy = false
		player.hold_at = Vector2.INF
		if m.crate != null and player.held == m.crate:
			player.hands_free()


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
	var out: Array[String] = ["pipe"]
	if not flight.pipes.pieces.is_empty():
		out.append("valve")
	out.append("part")
	if not flight.boiler_built:
		out.append("boiler")
	if flight.stores.has("plans") and not flight.room_built:
		out.append("room")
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
		hud.say("Put the crate down first.", 2.5)
		return
	var t: Thing = _thing("build", player.position, player.position, Vector2.ZERO)
	_open_menu(t)


## Closes the build list and starts building what you chose: its outline follows you until you confirm.
func _start_building(what: String) -> void:
	if not can_build(what):
		hud.say(_still_needs(what), 3.5)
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


func _crate_choice(key: String) -> void:
	var c: Crate = held.crate
	panel.close()
	match key:
		"carry":
			var t: Thing = _thing("crate", c.position, c.position, c.size + Vector2(6, 6))
			t.crate = c
			held = t
			player.busy = false
			player.take_crate(c)
		"open":
			_open(c)
		"tie":
			_tie_here(c)
		"untie":
			c.untie()
			player.untied.emit(c)


## Ties a crate down where it is, as long as it's on a floor and isn't in the way of anything.
func _tie_here(c: Crate) -> void:
	if c.loose and c.linear_velocity.length() > 30.0:
		hud.say("Wait for it to stop sliding.", 2.5)
		return
	var bottom: float = 0.0
	for p: Vector2 in c.corners():
		bottom = maxf(bottom, p.y)
	var s: Dictionary = Place.near_spot(Vector2(c.position.x, Place.floor_of(bottom - 4.0)), c.size, Place.crate_boxes(crates, c) + ship.built_boxes())
	if s["why"] != Place.OK:
		hud.say(s["why"], 2.5)
		return
	c.put_down(s["feet"])
	c.tie()
	player.tie_started.emit()
	player.tied_down.emit(c)


func _still_needs(what: String) -> String:
	match what:
		"pipe":
			return "There's no pipe in the stores. The forge can make some from scrap."
		"part":
			return "There's no new part in the stores. The forge can make one from scrap."
		"valve":
			return "A valve takes a piece of pipe. The forge can make some from scrap."
		"boiler":
			return "The boiler's on the wreck. Bring its crate aboard and open it."
	return "It needs %d new parts. The forge can make them from scrap." % int(T.BUILD_NEEDS[what]["part"])


## Where the boiler or the store room would go: in front of you, on the floor you're on, lined up with the pipe.
func _find_place() -> Dictionary:
	var size: Vector2 = Ship.BOILER_SIZE if placing == "boiler" else T.ROOM_SIZE
	var floor_y: float = Place.floor_of(player.feet().y)
	var want: float = player.position.x + player.facing * (Player.RADIUS + size.x * 0.5 + 10.0)
	# The boiler moves half a piece of pipe at a time, so pipe always lines up with it.
	var step: float = Pipes.STEP * 0.5 if placing == "boiler" else 10.0
	var x: float = Pipes.ORIGIN.x + roundf((want - Pipes.ORIGIN.x) / step) * step
	var feet: Vector2 = Vector2(x, floor_y)
	var r: Rect2 = Place.box(feet, size)
	var out: Dictionary = {"feet": feet, "why": "", "tip": 0.0, "pipe": -1}
	var weight: float = T.BOILER_WEIGHT if placing == "boiler" else T.ROOM_WEIGHT * T.CARGO_WEIGHT
	out["tip"] = clampf(weight * x / 2600.0, -1.0, 1.0)
	if floor_y == Ship.HOLD_FLOOR:
		out["why"] = "It needs to go on the deck or the cabin roof."
		return out
	var why: String = Place.why_not(r, Place.crate_boxes(crates) + ship.built_boxes(false))
	if why == Place.OK:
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
			out["pipe"] = path.size() - 1
	out["why"] = why
	return out


func _use_place(confirm: bool) -> void:
	place_spot = _find_place()
	if not confirm:
		return
	if place_spot["why"] != Place.OK:
		hud.say(place_spot["why"], 2.5)
		return
	if not can_build(placing):
		hud.say(_still_needs(placing), 3.5)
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
		hud.say("Walk to some pipe you've laid that you can reach, then build the valve into it.", 3.0)
		return
	if not can_build("valve"):
		hud.say(_still_needs("valve"), 3.0)
		let_go()
		return
	flight.stores.take("pipe")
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
		hud.say("Walk to something that's broken, then fit the new part.", 3.0)
		return
	_fit(mending)
	let_go()


func _fit(part: int) -> void:
	flight.stores.take("pipe" if flight.is_pipe(part) else "part")
	flight.fit_new(part)
	replaced += 1
	sounds.play("clang", 0.5, 1.3)
	fx.splinters(ship.part_point(part), 8, Color("ffe9a0"))
	hud.say("That's as good as new.", 2.5)


# --- Laying pipe: start from the tank, the boiler or the end of a pipe, then lay a piece at a time ---

## Where you could start laying pipe from here. Burst pipe and broken pieces are here too, to lay a new piece
## over them.
func _find_starts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var net: Pipes = flight.pipes
	var spots: Array[Vector2i] = net.tank.duplicate()
	spots.append_array(net.boiler)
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
			hud.say("Start from the tank, the boiler or the end of a pipe.", 3.0)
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
		elif not flight.stores.has("pipe"):
			hud.say(_still_needs("pipe"), 3.0)
		elif s.has("piece"):
			_mend_piece(s["piece"])
		else:
			_fit(s["part"])
			let_go()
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
	var go: bool = confirm or Input.is_action_pressed("jump") and _lay_wait <= 0.0
	if not go:
		return
	_lay_wait = T.LAY_REPEAT if confirm else T.LAY_REPEAT * 0.7
	var next: Dictionary = pipe_next()
	if next.is_empty():
		return
	if next["take"]:
		var p: Pipes.Piece = net.piece_between(pipe_end, next["next"])
		net.take_up(p)
		if not p.broken:
			flight.stores.add("pipe")
		if p.valve:
			flight.stores.add("pipe")
		pipe_end = next["next"]
		sounds.play("clunk", 0.5, 0.8)
		_check_broken_pipe()
		return
	if next["why"] != "":
		if confirm:
			hud.say(next["why"], 2.5)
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
	fx.splinters((Pipes.at(p.a) + Pipes.at(p.b)) * 0.5, 8, Color("ffe9a0"))
	hud.say("That's as good as new.", 2.5)
	let_go()


## Once none of the boiler's pipe is broken, it's fixed.
func _check_broken_pipe() -> void:
	if flight.broken(Flight.Part.PIPE_BOILER) and flight.broken_pipe() == null:
		flight.fit_new(Flight.Part.PIPE_BOILER)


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


## Carrying a crate: confirm or grab puts it down where its outline fits. To tie it down or open it, put it down
## and use it again.
func _use_crate(confirm: bool) -> void:
	var c: Crate = held.crate
	# The body lets go by itself if the crate gets away from you.
	if player.held != c:
		let_go()
		return
	spot = crate_spot(c)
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


# --- The winch ---

## The boiler's crate has to be in the winch's reach, and the ship has to be slow.
func wreck_in_reach() -> bool:
	return boiler_close() and slow_enough()


func boiler_close() -> bool:
	return Flight.WINCH_REACH.has_point(StormView.boiler_spot(flight))


func slow_enough() -> bool:
	return Vector2(flight.speed, flight.climb_speed).length() < T.HAUL_SPEED


func _use_winch(confirm: bool) -> void:
	player.hold_at = Ship.WINCH + Vector2(0, -30)
	if winch.moving:
		_click()
	if not confirm:
		return
	if winch.crate != null:
		if winch.is_resting():
			winch.let_go()
			sounds.play("unrope", 0.5, 1.2)
		else:
			hud.say("Lower it onto something first.", 2.5)
	elif winch.can_hook == null:
		if boiler_close() and winch.salvage_left.has(T.BOILER_CRATE):
			hud.say("Move the hook down to a crate.", 3.0)
	elif winch.can_hook.on_wreck and not slow_enough():
		hud.say("You're going too fast to hook anything on the wreck.", 3.5)
	else:
		var heavy: bool = winch.can_hook.on_wreck and winch.can_hook.salvage == T.BOILER_CRATE
		winch.hook_it()
		sounds.play("clang", 0.5, 0.7 if heavy else 1.1)
		bumped.emit(0.3 if heavy else 0.08)
		if heavy:
			tip.emit("heavy", "The boiler's crate! It's heavy. Put it on deck, then open it.", 5.0)
