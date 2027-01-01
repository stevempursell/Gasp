extends Node2D
## The Pneuma Horizon, where Ansel's parents have lived for twelve years, at the core. She isn't a wreck, but you tie up to her and walk
## about on her the same way (wreck_deck.gd). The plank comes down at her stern, into the cabin they live in. Past that is her open deck,
## and a ladder down to two decks of rooms, every one of them as good as rooms get. Any of those can be cut out and taken.

const View := preload("res://ship_view.gd")
const Planet := preload("res://planet.gd")
const PICTURE := preload("res://pictures/pneuma_horizon.png")   # Made by tools/art/horizon_art.py.

const NAME := "the Pneuma Horizon"
## How far along from the bottom of the shaft she lies, and how high.
const ALONG := 120.0
const HEIGHT := Planet.CORE + 12.0

## Everything from here is in pixels from her middle, the way wrecks are measured (wrecks.gd).
const CORNER := Vector2(-290.0, -739.0)   # Where the painting's top left goes, so her deck's level with yours.
const LAMP := Vector2(341.0, -609.0)      # The lamp on her mast.
const FLOOR := -14.0
const ROOM := Vector2(110.0, 100.0)
const CABIN := -200.0                     # Their cabin, from here...
const CABIN_ROOMS: Array[String] = ["map_a", "cargo_a", "forge_a", "cargo_a"]
const DECK_END := 905.0                   # ...and the far end of the open deck.
const BELOW := 195.0                      # Where the rooms below start.
const ROOMS: Array[Array] = [
	["map", "tank", "forge", "boiler", "cargo", "storm", "sonar"],
	["cargo", "cargo", "tank", "boiler", "cargo", "cargo", "tank"],
]


## Whether a place is her.
static func here(p: Dictionary) -> bool:
	return p.get("horizon", false)


## The floor of a deck of rooms: 0 is the first one down.
static func floor_of(row: int) -> float:
	return FLOOR + 13.0 + ROOM.y * (row + 1)


## The ladder down to each deck. They're at opposite ends, so you walk the length of her.
static func ladder_x(row: int) -> float:
	return BELOW + ROOM.x * (5.65 if row == 0 else 0.35)


## Her rooms as salvage: what each is, how far along it stands, and last of all, the floor it stands on.
static func salvage() -> Array:
	var out: Array = []
	for row: int in ROOMS.size():
		for col: int in ROOMS[row].size():
			out.append(["module", BELOW + ROOM.x * (col + 0.5), String(ROOMS[row][col]), "a", "", floor_of(row)])
	return out


## How many of her rooms have been cut out.
static func taken(p: Dictionary) -> int:
	return (p["salvage"] as Array).filter(func(r: Array) -> bool: return String(r[4]) == "cut").size()


var place: Dictionary = {}


func _draw() -> void:
	draw_texture(PICTURE, CORNER)
	for i: int in CABIN_ROOMS.size():
		_room(Vector2(CABIN + ROOM.x * i, FLOOR - ROOM.y + 6.0), CABIN_ROOMS[i])
	for r: Array in place["salvage"]:
		_room(Vector2(float(r[1]) - ROOM.x * 0.5, float(r[5]) - ROOM.y), "empty" if String(r[4]) == "cut" else "%s_%s" % [r[2], r[3]])
	var ladder: Texture2D = View.part_picture("ladder")
	for row: int in ROOMS.size():
		var top: float = FLOOR - 34.0 if row == 0 else floor_of(row - 1) - 4.0
		draw_texture_rect(ladder, Rect2(ladder_x(row) - 11.0, top, 22.0, floor_of(row) - top), false)


func _room(at: Vector2, what: String) -> void:
	draw_texture_rect(View.picture("rooms/" + what), Rect2(at, ROOM), false)


## A view of her, to stand at her middle.
static func view(p: Dictionary) -> Node2D:
	var v: Node2D = new()
	v.place = p
	v.show_behind_parent = true
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return v
