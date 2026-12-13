extends RefCounted
## Modules: the rooms below deck (and, later, the fittings on deck). Each comes in a class from D, patched and
## makeshift, to A, polished and ornate. A ship has fixed slots below deck and a best class she can take; a room
## fills a slot with its own picture, and a better one fits the same slot. Rooms are cut free from wrecks, which
## takes a cutting rank as good as the room's class. See docs/progression-proposal.md.
##
## All of it is data, so rooms, classes and their numbers can change without touching the game's code.

const CLASSES: Array[String] = ["d", "c", "b", "a"]

## The numbers with the same names as in stats.gd are what each class adds to the ship you build. "makes" is how much
## scrap goes into the forge and how many repair parts come out.
## Each room: what it's called, what you do there, what a better class gives, and how heavy each class is (on the
## same scale as the cargo). "scrap" is what each class gives back when it's swapped out or its ship broken up.
const ROOMS: Dictionary[String, Dictionary] = {
	"boiler": {"name": "Boiler room", "label": "BOILER", "does": "It keeps her warm from the heat tank, so her balloons cool slower and she answers quicker.", "better": "A better one keeps in more heat, and drives her faster.",
		"warm": [60.0, 70.0, 82.0, 95.0], "speed": [20.0, 24.0, 28.0, 34.0],
		"weight": [6.0, 7.0, 8.0, 9.0], "scrap": [2, 3, 5, 8]},
	"cargo": {"name": "Cargo hold", "label": "HOLD", "does": "Your cargo rides down here out of the wind, where nothing goes over the side.", "better": "A better one holds more.",
		"weight": [4.0, 5.0, 6.0, 7.0], "scrap": [2, 3, 5, 8], "space": [5.0, 7.0, 9.0, 12.0]},
	"map": {"name": "Map room", "label": "MAPS", "does": "You see wrecks from further off, and you can set the beacon on its chart.", "better": "A better one sees further.",
		"sight": [30.0, 45.0, 65.0, 90.0],
		"weight": [2.0, 2.5, 3.0, 3.5], "scrap": [1, 2, 4, 6]},
	"sonar": {"name": "Sonar room", "label": "SONAR", "does": "It hears sinking wrecks a long way off, and tells you how long they have.", "better": "A better one hears further.",
		"sight": [100.0, 120.0, 150.0, 190.0],
		"weight": [3.0, 3.5, 4.0, 4.5], "scrap": [1, 2, 4, 6]},
	# "heat", "air", "foul" and "ember" are how much more of each she holds with it. A class C one adds a foul air
	# tank, and a class B one an ember gas tank too. "glass" is where each small tank's sight glass is in the room's
	# picture, in its pixels, so the level can be drawn in it.
	"tank": {"name": "Tank room", "label": "TANKS", "does": "It holds extra heat and oxygen. A class C one has a tank for foul air as well, and a class B one another for ember gas.", "better": "A better one holds more, and more kinds of gas.",
		"weight": [7.0, 8.0, 9.0, 10.0], "scrap": [2, 4, 6, 9],
		"heat": [20.0, 30.0, 45.0, 60.0], "air": [60.0, 90.0, 120.0, 180.0], "foul": [0.0, 40.0, 40.0, 60.0], "ember": [0.0, 0.0, 40.0, 60.0],
		"glass": [{}, {"foul": Rect2(165, 105, 5, 51)}, {"foul": Rect2(133, 101, 7, 55), "ember": Rect2(170, 101, 7, 55)},
			{"foul": Rect2(133, 101, 7, 55), "ember": Rect2(170, 102, 7, 53)}]},
	"forge": {"name": "Forge", "label": "FORGE", "does": "You can make scrap into repair parts here, and its spare iron makes her harder to break.", "better": "A better one gets more parts out of your scrap.",
		"tough": [10.0, 15.0, 22.0, 30.0], "makes": [[1, 1], [2, 3], [1, 2], [1, 3]],
		"weight": [6.0, 7.0, 8.0, 9.0], "scrap": [2, 3, 5, 8]},
	"storm": {"name": "Storm battery", "label": "STORM", "does": "When lightning strikes her, it goes in here and comes out as heat.", "better": "A better one gets more heat from each strike.",
		"strike": [9.0, 14.0, 20.0, 28.0],
		"weight": [5.0, 6.0, 7.0, 8.0], "scrap": [2, 3, 5, 8]},
	# "rate" is how much foul air it scrubs a second, out of the foul air tank and into the oxygen tank as good air.
	"filter": {"name": "Filter room", "label": "FILTER", "does": "It scrubs the foul air from its tank into good air for your oxygen, burning a little heat to do it.", "better": "A better one scrubs faster.",
		"weight": [5.0, 6.0, 7.0, 8.0], "scrap": [2, 3, 5, 8], "rate": [0.5, 0.8, 1.2, 1.7]},
}


## How much more of a gas ("heat", "air", "foul" or "ember") a set of rooms holds: the best tank room's.
static func tank_room_holds(rooms: Array, gas: String) -> float:
	var best: float = 0.0
	for r: Variant in rooms:
		var d: Dictionary = r
		if not d.is_empty() and String(d["room"]) == "tank":
			best = maxf(best, float(ROOMS["tank"][gas][maxi(0, class_index(String(d["class"])))]))
	return best


## How much foul air a set of rooms scrubs a second: the best filter room's rate.
static func filter_rate(rooms: Array) -> float:
	var best: float = 0.0
	for r: Variant in rooms:
		var d: Dictionary = r
		if not d.is_empty() and String(d["room"]) == "filter":
			best = maxf(best, float(ROOMS["filter"]["rate"][maxi(0, class_index(String(d["class"])))]))
	return best

## The fittings on deck, which every ship from the Second Wind on has one of each of: better ones are cut from wrecks
## like rooms, and swapped in place. "effect" is what each class does to her, as a multiple of a class D one: the
## balloon's lift, how fast the burner heats the balloon, and how much of a beating the plating takes.
const FITTINGS: Dictionary[String, Dictionary] = {
	"balloon": {"name": "Balloon", "does": "It holds her up.", "better": "A better one lifts more, so she carries more.",
		"weight": [0.0, 0.0, 0.0, 0.0], "scrap": [2, 3, 5, 8], "effect": [1.0, 1.06, 1.12, 1.2]},
	"burner": {"name": "Burner", "does": "It heats her balloon.", "better": "A better one heats it faster, so she climbs sooner.",
		"weight": [0.0, 0.5, 0.5, 1.0], "scrap": [1, 2, 4, 6], "effect": [1.0, 1.2, 1.45, 1.75]},
	"plating": {"name": "Hull plating", "does": "It keeps the weather off her.", "better": "Better plating takes more of a beating before anything breaks.",
		"weight": [0.0, 1.0, 2.0, 3.0], "scrap": [2, 4, 6, 9], "effect": [1.0, 1.25, 1.55, 1.9]},
	"scoop": {"name": "Scoop", "does": "It gathers heat and air.", "better": "A better one is finer made.",
		"weight": [0.0, 0.0, 0.0, 0.0], "scrap": [1, 2, 4, 6], "effect": [1.0, 1.0, 1.0, 1.0]},
	"propeller": {"name": "Propeller", "does": "It drives her along.", "better": "A better one is finer made.",
		"weight": [0.0, 0.0, 0.0, 0.0], "scrap": [1, 2, 4, 6], "effect": [1.0, 1.0, 1.0, 1.0]},
}
## Which fittings change how she flies; the rest only change her look. Steve left this to development
## (docs/progression-proposal.md, "are fittings mostly cosmetic?"): the balloon, burner and plating keep the weight
## trade-off alive, so they count. Empty this list to make every fitting look only.
const FITTINGS_THAT_COUNT: Array[String] = ["balloon", "burner", "plating"]
## The order they're listed in.
const FITTING_ORDER: Array[String] = ["balloon", "burner", "scoop", "propeller", "plating"]


static func is_fitting(kind: String) -> bool:
	return FITTINGS.has(kind)


## A room's or a fitting's row.
## What using a room on the ship you built is called, for the prompt. The others work by themselves.
const USES: Dictionary[String, String] = {"map": "Read the charts", "sonar": "Listen to the sonar", "forge": "Work the forge", "cargo": "Look in the hold"}


static func info(kind: String) -> Dictionary:
	return ROOMS[kind] if ROOMS.has(kind) else FITTINGS.get(kind, {"name": kind, "weight": [0.0, 0.0, 0.0, 0.0], "scrap": [0, 0, 0, 0]})


## What a fitting of this class does to her, as a multiple of a class D one. 1 for one that's only looks.
static func effect(kind: String, cls: String) -> float:
	if not FITTINGS_THAT_COUNT.has(kind) or not FITTINGS.has(kind) or class_index(cls) < 0:
		return 1.0
	return float(FITTINGS[kind]["effect"][class_index(cls)])


static func class_index(cls: String) -> int:
	return CLASSES.find(cls)


static func class_word(cls: String) -> String:
	return cls.to_upper()


## "Cargo hold, class D".
static func words(room: String, cls: String) -> String:
	return "%s, class %s" % [info(room)["name"], class_word(cls)]


## "class D cargo hold", to go in the middle of a sentence.
static func named(room: String, cls: String) -> String:
	return "class %s %s" % [class_word(cls), String(info(room)["name"]).to_lower()]


static func picture(room: String, cls: String, damaged: bool = false) -> String:
	if is_fitting(room):
		# A fitting comes off a wreck packed on a pallet. Every class shows the same; its tag says which.
		return "res://pictures/fittings/%s.png" % room
	return "res://pictures/rooms/%s_%s%s.png" % [room, cls, "_damaged" if damaged else ""]


const EMPTY_PICTURE := "res://pictures/rooms/empty.png"


## A module's tag on its crate: "room:cargo:d". Bolted into a wreck, it's "fixed-room:cargo:d" until it's cut free.
static func tag(room: String, cls: String, fixed: bool = false) -> String:
	return "%sroom:%s:%s" % ["fixed-" if fixed else "", room, cls]


## [room, class] from a tag, or [] if it isn't a module's.
static func from_tag(t: String) -> Array:
	var bare: String = t.trim_prefix("fixed-")
	if not bare.begins_with("room:"):
		return []
	return [bare.get_slice(":", 1), bare.get_slice(":", 2)]


static func weight_of(room: String, cls: String) -> float:
	return float(info(room)["weight"][maxi(0, class_index(cls))])


## What a set of rooms weighs, on the cargo's scale.
static func weight_all(rooms: Array) -> float:
	var w: float = 0.0
	for r: Variant in rooms:
		var d: Dictionary = r
		if not d.is_empty():
			w += weight_of(String(d["room"]), String(d["class"]))
	return w


## The extra hold space a set of rooms gives, in crates: only cargo holds give any.
static func space_all(rooms: Array) -> float:
	var s: float = 0.0
	for r: Variant in rooms:
		var d: Dictionary = r
		if not d.is_empty() and ROOMS.has(String(d["room"])) and ROOMS[String(d["room"])].has("space"):
			s += float(ROOMS[String(d["room"])]["space"][maxi(0, class_index(String(d["class"])))])
	return s


static func scrap_of(room: String, cls: String) -> int:
	return int(info(room)["scrap"][maxi(0, class_index(cls))])


## What her fittings weigh beyond class D ones, on the cargo's scale.
static func fittings_weight(fittings: Dictionary) -> float:
	var w: float = 0.0
	for k: String in fittings:
		w += weight_of(k, String(fittings[k]))
	return w
