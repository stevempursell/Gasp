extends Node2D
## The Pneuma Horizon, where Ansel's parents have lived for twelve years, at the core. She isn't a wreck, but you tie up to her and walk
## about on her the same way (wreck_deck.gd). The plank comes down at her stern, into the cabin they live in. Past that is her open deck,
## and a ladder down to two decks of rooms, every one of them as good as rooms get. Any of those can be cut out and taken.

const View := preload("res://ship_view.gd")
const Planet := preload("res://planet.gd")
const City := preload("res://city.gd")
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


# --- Ansel's mum and dad ---

## Their pictures are stand-ins until they've been painted (tools/art/parents_standin.py).
const FOLK: Dictionary[String, Array] = {
	"artimus": [preload("res://pictures/people/artimus_stand.png"), preload("res://pictures/people/artimus_walk.png")],
	"gesta": [preload("res://pictures/people/gesta_stand.png"), preload("res://pictures/people/gesta_walk.png")],
	"nora": [preload("res://pictures/people/nora_stand.png"), preload("res://pictures/people/nora_walk.png")],
}
## Where they are when you come aboard: he's by the stern window, where he can see your bow, and she's at the forge.
const FIRST: Dictionary[String, float] = {"artimus": CABIN + 52.0, "gesta": CABIN + 282.0}
## Where she comes to when he shouts.
const COMES_TO := CABIN + 100.0
## And where you'll find them once you've met: she's back at the forge, and he's out on deck by the ladder.
const AFTER: Dictionary[String, float] = {"artimus": 660.0, "gesta": CABIN + 282.0}
const WALKS := 70.0              # How fast they go, in pixels a second.

static var folk_at: Dictionary[String, float] = FIRST.duplicate()
static var folk_to: Dictionary[String, float] = FIRST.duplicate()
static var folk_face: Dictionary[String, float] = {"artimus": -1.0, "gesta": 1.0}


## Once it starts to shut they come over to your ship, and from then on "folk_at" is measured along her and not the Horizon.
static var aboard: bool = false


## They set off for your ship: his dad goes to see P4, and his mum stands by the wheel. "off" is how far along the Horizon is from her.
static func come_aboard(off: float, dad: float, mum: float) -> void:
	aboard = true
	for who: String in folk_at:
		folk_at[who] += off
	folk_to = {"artimus": dad, "gesta": mum}


## They're on your ship already.
static func stand_aboard(dad: float, mum: float) -> void:
	aboard = true
	folk_at = {"artimus": dad, "gesta": mum}
	folk_to = folk_at.duplicate()


## Home at Ember Reach, for good. From here on "folk_at" is measured along the pier: his mum by the yard, his dad outside the Kettle, and
## his gran not far from him.
const AT_HOME: Dictionary[String, float] = {"gesta": 684.0, "artimus": 1290.0, "nora": 1206.0}


static func go_home() -> void:
	aboard = false
	folk_at = AT_HOME.duplicate()
	folk_to = AT_HOME.duplicate()
	folk_face = {"gesta": -1.0, "artimus": 1.0, "nora": 1.0}


static func all_there() -> bool:
	return folk_at.keys().all(func(who: String) -> bool: return absf(folk_to[who] - folk_at[who]) < 2.0)


## Puts them where they belong, for a voyage that's just been loaded or has just got here.
static func settle(met: bool) -> void:
	aboard = false
	folk_at = (AFTER if met else FIRST).duplicate()
	folk_to = folk_at.duplicate()
	folk_face = {"artimus": -1.0, "gesta": 1.0}


## Walks them to where they're going. Anybody standing still turns to face you ("you" is INF when you're not aboard).
static func walk(dt: float, you: float) -> void:
	for who: String in folk_at:
		var gap: float = folk_to[who] - folk_at[who]
		if absf(gap) > 1.0:
			folk_face[who] = signf(gap)
			folk_at[who] = move_toward(folk_at[who], folk_to[who], WALKS * dt)
		elif you != INF and absf(you - folk_at[who]) > 6.0:
			folk_face[who] = signf(you - folk_at[who])


var place: Dictionary = {}
var _folk: Node2D = Node2D.new()
var _t: float = 0.0


func _process(dt: float) -> void:
	_t += dt
	_folk.queue_redraw()


## They're drawn over her rooms, afresh every frame.
func _draw_folk() -> void:
	if not aboard:
		draw_folk(_folk, FLOOR + 1.0, _t)


static func draw_folk(onto: Node2D, floor_at: float, t: float) -> void:
	for who: String in folk_at:
		var at: Vector2 = Vector2(folk_at[who], floor_at)
		var stand: Texture2D = FOLK[who][0]
		var tall: float = float(stand.get_height()) * 0.178
		if absf(folk_to[who] - folk_at[who]) > 1.0:
			City.draw_steps(onto, FOLK[who][1], tall, at, folk_face[who], folk_at[who])
			continue
		var wide: float = float(stand.get_width()) * 0.178
		onto.draw_set_transform(at + Vector2(0.0, sin(t * 1.6 + float(who.length())) * 0.6), 0.0, Vector2(folk_face[who], 1.0))
		onto.draw_texture_rect(stand, Rect2(-wide * 0.5, -tall, wide, tall), false)
		onto.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
	v.add_child(v._folk)
	v._folk.draw.connect(v._draw_folk)
	return v
