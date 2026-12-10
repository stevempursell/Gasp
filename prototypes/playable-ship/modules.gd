extends RefCounted
## Modules: the rooms below deck (and, later, the fittings on deck). Each comes in a class from D, patched and
## makeshift, to A, polished and ornate. A ship has fixed slots below deck and a best class she can take; a room
## fills a slot with its own picture, and a better one fits the same slot. Rooms are cut free from wrecks, which
## takes a cutting rank as good as the room's class. See docs/progression-proposal.md.
##
## All of it is data, so rooms, classes and their numbers can change without touching the game's code.

const CLASSES: Array[String] = ["d", "c", "b", "a"]

## Each room: what it's called, what you do there, what a better class gives, and how heavy each class is (on the
## same scale as the cargo). "scrap" is what each class gives back when it's swapped out or its ship broken up.
const ROOMS: Dictionary[String, Dictionary] = {
	"boiler": {"name": "Boiler room", "does": "It keeps her warm from the heat tank.", "better": "A better one burns less heat.",
		"weight": [6.0, 7.0, 8.0, 9.0], "scrap": [2, 3, 5, 8]},
	"cargo": {"name": "Cargo hold", "does": "Your cargo rides down here out of the wind, where nothing goes over the side.", "better": "A better one holds more.",
		"weight": [4.0, 5.0, 6.0, 7.0], "scrap": [2, 3, 5, 8], "space": [5.0, 7.0, 9.0, 12.0]},
	"map": {"name": "Map room", "does": "Its chart shows wrecks further out, and marks the modules you've seen.", "better": "A better one sees further.",
		"weight": [2.0, 2.5, 3.0, 3.5], "scrap": [1, 2, 4, 6]},
	"sonar": {"name": "Sonar room", "does": "It pings for wrecks and pockets of gas.", "better": "A better one hears further, and finds rarer wrecks.",
		"weight": [3.0, 3.5, 4.0, 4.5], "scrap": [1, 2, 4, 6]},
	"tank": {"name": "Tank room", "does": "It holds extra heat and oxygen.", "better": "A better one holds more of both.",
		"weight": [7.0, 8.0, 9.0, 10.0], "scrap": [2, 4, 6, 9]},
	"forge": {"name": "Forge", "does": "It turns scrap into repair parts.", "better": "A better one is quicker, and knows more.",
		"weight": [6.0, 7.0, 8.0, 9.0], "scrap": [2, 3, 5, 8]},
	"storm": {"name": "Storm battery", "does": "It stores lightning from the rod on deck as heat.", "better": "A better one holds more.",
		"weight": [5.0, 6.0, 7.0, 8.0], "scrap": [2, 3, 5, 8]},
}


static func class_index(cls: String) -> int:
	return CLASSES.find(cls)


static func class_word(cls: String) -> String:
	return cls.to_upper()


## "Cargo hold, class D".
static func words(room: String, cls: String) -> String:
	return "%s, class %s" % [ROOMS[room]["name"], class_word(cls)]


## "class D cargo hold", to go in the middle of a sentence.
static func named(room: String, cls: String) -> String:
	return "class %s %s" % [class_word(cls), String(ROOMS[room]["name"]).to_lower()]


static func picture(room: String, cls: String, damaged: bool = false) -> String:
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
	return float(ROOMS[room]["weight"][maxi(0, class_index(cls))])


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
	return int(ROOMS[room]["scrap"][maxi(0, class_index(cls))])
