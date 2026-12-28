extends RefCounted
## P4.RR.0T showing you how things work: he flies to the thing itself, shines his lamp on it and says which button in a few
## words. Each one goes for good once you've done it. Steve gave the go-ahead for these on 2026-12-28. Everything he says to teach
## you is in this file, so it's easy to change. main.gd says it (_step_guide) and "Hints" in the settings turns it off.
##
## The same goes for asking him: press the "next" button when nobody's talking, and he says what to do now or what's wrong.

const Ship := preload("res://ship.gd")
const Jobs := preload("res://jobs.gd")
const Flight := preload("res://flight.gd")

## What he says about a thing the first time you're near it on your ship. "" for the button.
const THINGS: Dictionary[String, String] = {
	"sail": "This is the new sail! Press %s to let it out.",
	"map": "These are our charts. Press %s to see where everything is.",
	"sonar": "This one listens for wrecks. Press %s to try it.",
	"forge": "This is the forge. Press %s and we can make things.",
}
## He only points something new out from this near.
const NEAR := 420.0


## What he'd show you now: {"key", "text", "at"}, or {} for nothing. "at" is Vector2.INF when he stays by you.
static func hint(game: Node2D) -> Dictionary:
	var f: Flight = game.flight
	var use: String = game.hud.word_for("grab")
	if Jobs.first_flight(f):
		return _first_flight(game, f, use)
	var told: Dictionary = game._told
	if game.docked and not game.at_city:
		if not told.has("guide_across") and not game._wreck_crates.is_empty():
			return _one("across", "I'll stay here. Go across, and hold %s on a crate to open it." % use, Ship.LINE_AT)
		return {}
	if game.docked:
		return {}
	if not told.has("guide_ask") and game.at_wheel:
		return _one("ask", "If you're ever stuck, press %s and ask me." % game.hud.word_for("next"), Vector2.INF)
	if Flight.AIR_HOLDS > 0.0 and Ship.SCOOP_VALVE.x < 80000.0:
		if f.scoop_to == 0 and f.air_tank < f.air_holds() * 0.45 and not told.has("guide_air"):
			return _one("air", "Oxygen's under half. Press %s on this lever, then fly us through a pale cloud." % use, Ship.SCOOP_VALVE + Vector2(0, -36))
		if f.scoop_to == 1 and f.air_tank > f.air_holds() * 0.9 and not told.has("guide_heat"):
			return _one("heat", "That's plenty of oxygen. Pull the lever back to heat with %s." % use, Ship.SCOOP_VALVE + Vector2(0, -36))
	if game.at_wheel:
		return {}
	for t: Variant in game.hands.things(true):
		var kind: String = kind_of(game, t)
		if THINGS.has(kind) and not told.has("guide_" + kind) and (t.at as Vector2).distance_to(game.player.position) < NEAR:
			return _one(kind, THINGS[kind] % use, t.at)
	return {}


## What a thing aboard is, as far as THINGS goes: a room is whichever room it is.
static func kind_of(game: Node2D, t: Variant) -> String:
	if t.key != "room":
		return t.key
	var i: int = int(t.menu)
	return String(game.flight.rooms[i].get("room", "")) if i < game.flight.rooms.size() else ""


## Greta's test flight, one button at a time.
static func _first_flight(game: Node2D, f: Flight, use: String) -> Dictionary:
	if Jobs.state(f, "test_flight") != Jobs.TAKEN:
		return {}
	var keys: bool = game.hud.device == game.hud.Device.KEYS
	var up: String = game.hud.word_for("up")
	var down: String = game.hud.word_for("down")
	var sides: String = String(game.hud.word_for("left_right")).replace(" ", " and ")
	var full: bool = Jobs.missing(f, "test_flight") == ""
	var wheel: Vector2 = Ship.HELM + Vector2(0, -Ship.HELM_RISE)
	if game.at_home():
		if full:
			return {}
		if game.player.position.x > Ship.DECK_RIGHT - 10.0:
			return _one("walk", ("Over here! It's %s to walk." % sides) if keys else "Over here! Walk with the left stick.", Vector2.INF)
		if not game.at_wheel:
			return _one("wheel", "This is the wheel. Press %s to take it." % use, wheel)
		return _one("cast_off", "Press %s again and we're off." % use, wheel)
	if game.grappled:
		return {}
	if full and game.hands.city_close:
		if game.at_wheel:
			if not game.hands.slow_enough():
				return _one("stop", ("Slow her down with %s." % sides) if keys else "Slow her down with the left stick.", Vector2.INF)
			return _one("let_go", "That's close enough. Press %s to let go of the wheel." % use, wheel)
		return _one("line", "The line's here. Press %s to throw it." % use, Ship.LINE_AT)
	if not game.at_wheel:
		return _one("wheel_again", "Press %s to take the wheel again." % use, wheel)
	if full:
		if f.in_storm() > 0.02:
			return _one("climb", ("Hold %s and she'll climb." % up) if keys else "Push the stick up and she'll climb.", Vector2.INF)
		return {}
	if f.in_storm() <= 0.02:
		return _one("sink", ("Hold %s to take her down. The heat's in the storm." % down) if keys else "Pull the stick down and she'll sink. The heat's in the storm.", Vector2.INF)
	if f.flow_scoop < 0.05:
		return _one("steer", ("Steer with %s. Get her bow into the glow!" % sides) if keys else "Steer with the stick. Get her bow into the glow!", Vector2.INF)
	return {}


static func _one(key: String, text: String, at: Vector2) -> Dictionary:
	return {"key": key, "text": text, "at": at}


## What he says when you ask: {"text", "at"}. If something's wrong he says that first, and otherwise it's what to do next.
static func answer(game: Node2D) -> Dictionary:
	var f: Flight = game.flight
	var use: String = game.hud.word_for("grab")
	var broken: Vector2 = game.nearest_broken()
	if broken != Vector2.INF:
		return {"text": "Something's broken. Hold %s by my lamp to mend it." % game.hud.word_for("mend"), "at": broken}
	if game.docked and not game.at_city and game.hold_used() > game.hold_space() + 0.01:
		return {"text": "We're too full to go. Press %s on the line and I'll show you what we could throw out." % use, "at": Ship.LINE_AT}
	if not game.docked and not game.grappled:
		if Flight.AIR_HOLDS > 0.0 and f.air_tank <= 0.0 and Ship.SCOOP_VALVE.x < 80000.0:
			return {"text": "We're out of oxygen! " + ("Fly us through a pale cloud." if f.scoop_to == 1 else "Press %s on this lever, then fly us through a pale cloud." % use),
				"at": Vector2.INF if f.scoop_to == 1 else Ship.SCOOP_VALVE + Vector2(0, -36)}
		if f.tank < 1.0 and f.flow_scoop < 0.05:
			return {"text": "We're out of heat, so she's sinking. That's all right, there's more down there. Steer for the glow.", "at": Vector2.INF}
	var text: String = game.objective()
	if text == "":
		text = "Nothing's wrong. Go where you like!"
	var at: Vector2 = Vector2.INF
	if game.player.position.x < Ship.DECK_RIGHT and not game.at_wheel and text.contains("wheel"):
		at = Ship.HELM + Vector2(0, -Ship.HELM_RISE)
	return {"text": text, "at": at}
