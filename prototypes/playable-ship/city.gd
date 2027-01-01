extends Node2D
## Ember Reach: a city held aloft by lift engines and by the Deep Flue, a shaft that runs down into the storm further
## than anyone has dived. You stop beside its pier, throw the line and haul yourself in, and then its promenade is a
## floor you can walk on, under one great Breath Bubble. Its stalls are services: missions, repairs and fuel today,
## with shuttered ones waiting for more.
##
## The node's own middle is the left end of the pier, at the height you walk at.

const Ship := preload("res://ship.gd")
const Shield := preload("res://effects/shield.gd")

const Cities := preload("res://cities.gd")
const World := preload("res://world.gd")
const Passers := preload("res://passers.gd")
const Lander := preload("res://lander.gd")

const NAME := "Ember Reach"
const FLUE := "the Deep Flue"
## Where it floats on the voyage (the left end of its pier).
const AT := Vector2(62.0, 52.0)
## How the painting sits round the pier's end, and how far along you can walk.
const PICTURE := Rect2(-12.9, -648.4, 1761.3, 983.0)
const QUAY_RIGHT := 2425.0
## Where the street stops and the landing pad starts. Nobody out for a walk goes on past it.
const STREET_END := 1960.0
## Painted on afterwards: the tops of the two tall buildings, the east end of the street, and the landing pad past that
## (tools/make_pad.py). Where each goes, in the painting's own pixels. They sit behind it.
const MORE: Dictionary[String, Rect2] = {"tops": Rect2(1240, -884, 1900, 1112), "east": Rect2(3480, 380, 1184, 1360),
	"pad": Rect2(4582, 1424, 1123, 358)}
## The skyline behind: its foot is hidden by the waterfront, and it thins into haze at its edges.
const SKYLINE := Rect2(-700.0, -2640.0, 4500.0, 2512.0)
## The line reaches the pier from this far off the bow, and this far above or below.
const REACH := Vector2(1100.0, 420.0)
const BUBBLE := Rect2(-480.0, -1240.0, 3260.0, 1900.0)
## The upper districts, behind the street, put away for now (Steve, 2026-12-09): where each copy of the painting stands, whether it is turned round, and how far back it looks.
const UPPER: Array[Dictionary] = []
## The pale far city behind is put away for now (Steve, 2026-12-09); the painting is kept.
const SHOW_SKYLINE := false

## Every stall along the promenade, left to right. "open" ones do something. The shut ones are room for services
## to come: each only needs its "open" set and something to do in main.gd's _on_city().
const SERVICES: Array[Dictionary] = [
	{"key": "jobs", "name": "Mission office", "x": 305.0, "open": true, "do": "Read the mission board", "painted": Rect2(242, -158.5, 124, 39), "sign": Vector2(304, -138), "px": 12, "wide": 107.0},
	{"key": "repair", "name": "Shipwright's yard", "x": 535.0, "open": true, "do": "Have her mended", "painted": Rect2(476, -163, 98, 30), "sign": Vector2(525, -146), "px": 9, "wide": 86.0},
	{"key": "fuel", "name": "Flue station", "x": 791.0, "open": true, "do": "Fill her tanks", "painted": Rect2(745, -205.8, 92, 35.6), "sign": Vector2(791, -188), "px": 11, "board": true},
	{"key": "chandler", "name": "Chandler", "x": 970.0, "open": false, "do": "Read the notice", "trade_do": "Sell goods",
		"shut": "The chandler's shutter is down, and a chalked note says they'll trade stores again once the supply runs start."},
	{"key": "charts", "name": "Chart room", "x": 1060.0, "open": false, "do": "Read the notice", "painted": Rect2(1025, -135.5, 70, 27), "sign": Vector2(1060, -120), "px": 7, "wide": 57.0,
		"shut": "The chart room is shut. A card on the shutter says the cartographer is away sounding the lower bands."},
	{"key": "outfitter", "name": "Outfitter", "x": 1150.0, "open": false, "do": "Read the notice",
		"shut": "The outfitter's shutter is down. Somebody has scratched 'back when there's iron' into the paint."},
	{"key": "kettle", "name": "The Kettle", "x": 1319.0, "open": false, "do": "Look in at the Kettle", "trade_do": "Sell Odile fish", "painted": Rect2(1256, -158, 88, 34), "sign": Vector2(1299, -140), "px": 11, "wide": 76.0, "says": "The Kettle",
		"shut": "The Kettle's table is out, but Odile says there's nothing on the menu until somebody brings her fish."},
	{"key": "lodgings", "name": "Lodgings", "x": 1696.0, "open": false, "do": "Knock", "painted": Rect2(1654, -157.5, 84, 33), "sign": Vector2(1695, -141), "px": 9, "wide": 72.0, "says": "Rooms to let",
		"shut": "A card in the window says rooms to let, ask within. You knock, and nobody comes yet."},
]

## The lift engines under the keel and the top of the Deep Flue, for their glow.
const ENGINES: Array[Vector2] = [Vector2(331.0, 104.0), Vector2(465.0, 117.0), Vector2(594.0, 126.0),
	Vector2(1196.0, 126.0), Vector2(1325.0, 117.0), Vector2(1440.0, 104.0)]
const FLUE_AT := Vector2(890.0, 160.0)

## Streets with a painting of their own (tools/cut_highstair.py and cut_cinder.py), by pier. Highstair's are each one length of
## the city, so stacked up, the shaft and the hoist's rail run through them all. "rect" is where the painting goes, if it's not STREET.
## "quay" is how far along you can walk. Its stalls stand where they're painted: how far along, and the board over each. "plaque" is
## a blank board for the street's own name. A pale board has dark "ink". "lights" are where, how wide, and the colour. "embers" rise from there, and "weld" is
## where the mender's arm throws sparks.
## All of that is in the painting's own measure, and "size" is how big the painting is in the game: the art scale is a person of
## 60 and a door of 66 to 78 (docs/agents/art.md). "door" is how tall a front door is painted, and the check "cities" holds it to that.
const PERSON := 60.0
const DOOR: Array[float] = [66.0, 78.0]
## Highstair's streets are 30 apart in cities.gd, and this is what makes them meet.
const HIGH := 900.0 / 1320.0
const STREET := Rect2(-12.9, -872.0, 1768.0, 1320.0)
const STREETS: Dictionary[String, Dictionary] = {
	"high_low": {"picture": "highstair_low", "size": HIGH, "door": 103.0, "quay": 1715.0,
		"stalls": {"kettle": {"x": 1263.0, "sign": Vector2(1262, -287), "px": 23, "wide": 190.0}, "fuel": {"x": 849.0, "sign": Vector2(841, -351), "px": 22, "wide": 165.0}},
		"lights": [[Vector2(812, -85), 105.0, Color(1.0, 0.45, 0.16, 0.5)], [Vector2(900, -85), 105.0, Color(1.0, 0.45, 0.16, 0.5)],
			[Vector2(452, -90), 170.0, Color(1.0, 0.5, 0.18, 0.6)], [Vector2(1253, -124), 60.0, Color(1.0, 0.8, 0.4, 0.4)], [Vector2(1398, -118), 60.0, Color(1.0, 0.8, 0.4, 0.4)],
			[Vector2(992, 418), 110.0, Color(1.0, 0.85, 0.5, 0.45)],
			[Vector2(236, 190), 120.0, Color(1.0, 0.55, 0.25, 0.34)], [Vector2(412, 212), 120.0, Color(1.0, 0.55, 0.25, 0.34)], [Vector2(585, 216), 120.0, Color(1.0, 0.55, 0.25, 0.34)],
			[Vector2(1398, 216), 120.0, Color(1.0, 0.55, 0.25, 0.34)], [Vector2(1572, 208), 120.0, Color(1.0, 0.55, 0.25, 0.34)]],
		"embers": Rect2(425, -100, 56, 20)},
	"high_mid": {"picture": "highstair_mid", "size": HIGH, "door": 112.0, "quay": 1715.0, "plaque": {"sign": Vector2(228, -146), "px": 8, "wide": 54.0},
		"stalls": {"repair": {"x": 490.0, "sign": Vector2(492, -280), "px": 26, "wide": 225.0}, "fuel": {"x": 855.0, "sign": Vector2(843, -351), "px": 20, "wide": 165.0}},
		"lights": [[Vector2(812, -85), 105.0, Color(1.0, 0.45, 0.16, 0.5)], [Vector2(900, -85), 105.0, Color(1.0, 0.45, 0.16, 0.5)],
			[Vector2(413, -195), 90.0, Color(1.0, 0.8, 0.45, 0.4)], [Vector2(560, -195), 90.0, Color(1.0, 0.8, 0.45, 0.4)], [Vector2(1546, -75), 80.0, Color(1.0, 0.75, 0.4, 0.3)]],
		"weld": Vector2(470, -118)},
	"high_top": {"picture": "highstair_top", "size": HIGH, "door": 109.0, "quay": 1700.0,
		"stalls": {"kettle": {"x": 1265.0, "sign": Vector2(1265, -287), "px": 23, "wide": 190.0}},
		"lights": []},
	# Everything in it is a piece of a ship that came down cold.
	"cinder": {"picture": "cinder", "size": 0.57, "door": 125.0, "rect": Rect2(-12.9, -901.0, 1760.0, 1149.0), "quay": 1625.0, "rod": Vector2(841.0, -872.0),
		"stalls": {"repair": {"x": 556.0, "sign": Vector2(523, -250), "px": 20, "wide": 145.0}, "fuel": {"x": 836.0, "sign": Vector2(836, -226), "px": 17, "wide": 118.0},
			"kettle": {"x": 1125.0, "sign": Vector2(1164, -331), "px": 21, "wide": 158.0}},
		"lights": [[Vector2(836, -142), 190.0, Color(1.0, 0.5, 0.18, 0.55)], [Vector2(836, 0), 130.0, Color(1.0, 0.42, 0.15, 0.25)], [Vector2(447, -112), 110.0, Color(1.0, 0.5, 0.18, 0.5)],
			[Vector2(154, -216), 60.0, Color(1.0, 0.7, 0.35, 0.45)], [Vector2(574, -402), 50.0, Color(1.0, 0.7, 0.35, 0.45)], [Vector2(653, -468), 50.0, Color(1.0, 0.7, 0.35, 0.45)],
			[Vector2(1132, -483), 50.0, Color(1.0, 0.7, 0.35, 0.45)], [Vector2(1286, -436), 50.0, Color(1.0, 0.7, 0.35, 0.45)], [Vector2(1562, -320), 110.0, Color(1.0, 0.75, 0.4, 0.3)],
			[Vector2(364, 180), 170.0, Color(1.0, 0.3, 0.1, 0.4)], [Vector2(760, 180), 170.0, Color(1.0, 0.3, 0.1, 0.4)],
			[Vector2(1144, 180), 170.0, Color(1.0, 0.3, 0.1, 0.4)], [Vector2(1527, 180), 170.0, Color(1.0, 0.3, 0.1, 0.4)]],
		"embers": Rect2(795, -130, 82, 25)},
	# Put together out of scrap (art/elsewhere/make_elsewhere.py), and in the game's own measure already. "cut" is where the ropes hang
	# that it cut to get away: the post each is still tied to, how long it is, and where it is in its swing.
	"elsewhere": {"picture": "elsewhere", "size": 1.0, "door": 72.0, "rect": Rect2(-48.0, -770.0, 1542.0, 980.0), "quay": 1238.0,
		"stalls": {"jobs": {"x": 204.0, "sign": Vector2(204, -119), "px": 10, "wide": 62.0}, "kettle": {"x": 394.0, "sign": Vector2(394, -129), "px": 19, "wide": 150.0, "ink": Color("5a3524")},
			"fuel": {"x": 1113.0, "sign": Vector2(1113, -127), "px": 12, "wide": 72.0}},
		"lights": [[Vector2(1098, -56), 66.0, Color(1.0, 0.45, 0.16, 0.5)], [Vector2(1163, -56), 66.0, Color(1.0, 0.45, 0.16, 0.5)], [Vector2(38, -62), 34.0, Color(1.0, 0.65, 0.3, 0.5)],
			[Vector2(1018, -62), 34.0, Color(1.0, 0.65, 0.3, 0.5)], [Vector2(591, -82), 50.0, Color(1.0, 0.6, 0.25, 0.4)], [Vector2(192, 32), 50.0, Color(1.0, 0.65, 0.3, 0.45)],
			[Vector2(621, -330), 60.0, Color(1.0, 0.8, 0.4, 0.3)]],
		"cut": [[Vector2(14, -14), 150.0, 0.0], [Vector2(806, 8), 104.0, 1.7], [Vector2(1200, 10), 126.0, 3.1]]},
}

## Which pier this is, and the city it belongs to (cities.gd). Ember Reach's street, unless it's told otherwise.
var pier: String = "ember"
var town: Dictionary = Cities.CITIES[0]


func home() -> bool:
	return pier == "ember"


## Whether this street has a painting of its own, or borrows Ember Reach's.
func painted() -> bool:
	return STREETS.has(pier)


var _street: Dictionary = {}


## This street's row of STREETS, brought to the size it is in the game.
func street() -> Dictionary:
	if _street.is_empty() and painted():
		_street = (STREETS[pier] as Dictionary).duplicate(true)
		var k: float = _street["size"]
		var rect: Rect2 = _street.get("rect", STREET)
		_street["rect"] = Rect2(rect.position * k, rect.size * k)
		_street["quay"] = float(_street["quay"]) * k
		_street["door"] = float(_street["door"]) * k
		var boards: Array = (_street["stalls"] as Dictionary).values()
		if _street.has("plaque"):
			boards.append(_street["plaque"])
		for b: Dictionary in boards:
			b["sign"] = (b["sign"] as Vector2) * k
			b["wide"] = float(b["wide"]) * k
			b["px"] = maxi(6, roundi(float(b["px"]) * k))
			if b.has("x"):
				b["x"] = float(b["x"]) * k
		for l: Array in _street["lights"]:
			l[0] = (l[0] as Vector2) * k
			l[1] = float(l[1]) * k
		if _street.has("rod"):
			_street["rod"] = (_street["rod"] as Vector2) * k
		if _street.has("weld"):
			_street["weld"] = (_street["weld"] as Vector2) * k
		if _street.has("embers"):
			var from: Rect2 = _street["embers"]
			_street["embers"] = Rect2(from.position * k, from.size * k)
	return _street


## How far along it you can walk.
func quay() -> float:
	return street()["quay"] if painted() else QUAY_RIGHT


func street_end() -> float:
	return quay() if painted() else STREET_END


## What a ship can't fly through, from the pier's end.
func solid() -> Rect2:
	if painted():
		var r: Rect2 = street()["rect"]
		return Rect2(-30.0, r.position.y, r.end.x + 30.0, r.size.y)
	return Rect2(-30.0, -1500.0, quay() + 60.0, 1900.0)


func called() -> String:
	return town["name"]


func place() -> Vector2:
	return AT if home() else World.pier_at(pier)


## Its stalls, laid out like SERVICES. Ember Reach's are those. The others' each stand where one of those does.
var _stalls: Array[Dictionary] = []


func stalls() -> Array[Dictionary]:
	if home():
		return SERVICES
	if _stalls.is_empty():
		for s: Dictionary in Cities.pier(pier)["stalls"]:
			var row: Dictionary = service(s["spot"]).duplicate()
			row.erase("trade_do")
			if painted():
				# Its board is painted on, so it's only lettered.
				for was: String in ["painted", "board"]:
					row.erase(was)
				row.merge(street()["stalls"][s["spot"]], true)
			row.merge({"key": s["key"], "name": s["name"], "says": s["name"], "do": s["do"], "does": s["does"], "open": true}, true)
			_stalls.append(row)
	return _stalls


func stall(key: String) -> Dictionary:
	for s: Dictionary in stalls():
		if s["key"] == key:
			return s
	return {}


## The steady view: fewer sparks, held still, and no flicker on the welding.
var steady: bool = false
## Something crackled at this spot in the city.
signal crackled(at: Vector2)

var docked: bool = false
## How close the ship's bow is, for the line drawn to it while you haul in.
var grappled: bool = false
var _picture: Texture2D
var _more: Dictionary[String, Texture2D] = {}
var _skyline: Texture2D
var _upper: Texture2D
var _shaft: Texture2D
var _people: Array[Texture2D] = []
## Each person's four walking frames in a row, or null for somebody with none painted.
var _walks: Array[Texture2D] = []
var _folk: Array[Dictionary] = []
var _body: StaticBody2D
var _shape: CollisionShape2D

## Places in the painting, in its own pixels, for the light and sparks that are drawn over it.
const PAGE := 4096.0
const TANKS_AT: Array[Vector2] = [Vector2(1797, 1350), Vector2(1947, 1350)]
const LAMP_AT := Vector2(3331, 1240)
## Masthead lights: where, what colour, and how often they blink.
const MASTS: Array[Array] = [[Vector2(644, 153), Color(1.0, 0.35, 0.25), 2.6], [Vector2(806, 273), Color(1.0, 0.35, 0.25), 3.4],
	[Vector2(1733, 42), Color(1.0, 0.35, 0.25), 2.2], [Vector2(3420, 46), Color(0.4, 0.6, 1.0), 3.0], [Vector2(3963, 110), Color(0.4, 0.6, 1.0), 2.4],
	[Vector2(3932, 229), Color(0.4, 0.6, 1.0), 3.7], [Vector2(3808, 228), Color(1.0, 0.35, 0.25), 2.9]]
## Where electricity jumps: along the wires over the flue tanks, between mast tips, off the crystal onto its rings, and
## out of the two cracked pipes. "often" is about how many seconds there are between one and the next.
const CRACKLES: Array[Dictionary] = [
	{"way": [Vector2(1850, 1100), Vector2(1855, 1130), Vector2(1843, 1160), Vector2(1817, 1171)], "often": 2.4},
	{"way": [Vector2(1867, 1103), Vector2(1875, 1140), Vector2(1900, 1172), Vector2(1930, 1175)], "often": 2.1},
	{"way": [Vector2(1875, 1017), Vector2(1900, 1043), Vector2(1937, 1053), Vector2(1977, 1043), Vector2(1995, 1017)], "often": 3.1},
	{"way": [Vector2(2027, 1017), Vector2(2030, 1080), Vector2(2025, 1147), Vector2(1993, 1182), Vector2(1967, 1182)], "often": 3.8},
	{"way": [Vector2(644, 153), Vector2(806, 273)], "often": 6.5},
	{"way": [Vector2(3808, 228), Vector2(3932, 229)], "often": 5.5},
	{"way": [Vector2(2000, 330), Vector2(1868, 250)], "often": 2.8},
	{"way": [Vector2(2110, 420), Vector2(2295, 385)], "often": 3.3},
	{"way": [Vector2(2030, 560), Vector2(1905, 500)], "often": 3.9},
	{"way": [Vector2(2425, 1115), Vector2(2452, 1150), Vector2(2436, 1180)], "often": 3.0, "spark": true},
	{"way": [Vector2(2600, 1157), Vector2(2632, 1176), Vector2(2690, 1172)], "often": 3.4, "spark": true},
]
const WELD_AT := Vector2(1277, 1418)


## A place in the painting, where it is in the city.
static func on_page(p: Vector2) -> Vector2:
	return PICTURE.position + p * (PICTURE.size.x / PAGE)
var _bubble: Node2D
## The painting itself, on its own so its shader touches nothing else, with the Flue's shaft behind it.
var _town: Node2D
## The pad's fire, and Gran's ship once she's here. Only Ember Reach has one.
var lander: Lander = null
var _behind: Node2D
var _alive: ShaderMaterial
var _radial: GradientTexture2D
## How full the Flue station's own tanks are. They drop when she's filled, and the Flue fills them again.
var tanks: float = 0.82
var _tanks_to: float = 0.82
## Sparks that have flown off something: {"at", "v", "age", "life", "hot"}.
var _sparks: Array[Dictionary] = []
## Each crackling place: how long until it next goes, and how much longer this one lasts.
var _arcs: Array[Dictionary] = []
var _weld: float = 2.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _glow: Node2D
var _t: float = 0.0
var _font: Font


## Whether a stall does something now. The chandler and the Kettle trade once the sky is open.
static func is_open(s: Dictionary, sky_open: bool) -> bool:
	return bool(s["open"]) or (sky_open and s.has("trade_do"))


## What using a stall is called, for the prompt.
static func do_word(s: Dictionary, sky_open: bool) -> String:
	return String(s["trade_do"]) if sky_open and s.has("trade_do") else String(s["do"])


## Where the people with something to say stand (docs/story/characters.md): the painted person, and how far along the pier.
const STANDS: Dictionary[String, Array] = {"marlow": [0, 361.0], "greta": [12, 591.0], "elias": [2, 847.0], "pell": [14, 1018.0],
	"sen": [6, 1104.0], "odile": [3, 1375.0]}
## Painted, but not out in this street. 4 and 11 look like Bess and Tam, who live on their raft, so they're not out in any. The others live in
## the other cities (passers.gd).
const ELSEWHERE: Array[int] = [4, 11, 9, 15, 16, 17]
## Where Greta waits at the bottom of your gangway, until you've made your first flight.
const GANGWAY := 190.0
var greta_waits: bool = false


## How far along the pier somebody is, or INF if they're not out.
func where(who: String) -> float:
	if not home():
		return INF
	# Marlow stands outside the office, where his gran waits for them. He moves along for the homecoming.
	if who == "marlow" and staged:
		return 510.0
	return GANGWAY if who == "greta" and greta_waits else float(STANDS[who][1]) if STANDS.has(who) and int(STANDS[who][0]) < _people.size() else INF


static func service(key: String) -> Dictionary:
	for s: Dictionary in SERVICES:
		if s["key"] == key:
			return s
	return {}


func _ready() -> void:
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_font = ThemeDB.fallback_font
	if painted():
		_picture = load("res://pictures/city/%s.png" % STREETS[pier]["picture"])
	elif ResourceLoader.exists("res://pictures/city/city.png"):
		_picture = load("res://pictures/city/city.png")
	for key: String in MORE:
		_more[key] = load("res://pictures/city/%s.png" % key)
	if ResourceLoader.exists("res://pictures/city/skyline.png"):
		_skyline = load("res://pictures/city/skyline.png")
	if ResourceLoader.exists("res://pictures/city/shaft.png"):
		_shaft = load("res://pictures/city/shaft.png")
	if ResourceLoader.exists("res://pictures/city/upper.png"):
		_upper = load("res://pictures/city/upper.png")
	for i: int in 18:
		var path: String = "res://pictures/city/person_%d.png" % i
		if ResourceLoader.exists(path):
			_people.append(load(path))
			var walk: String = "res://pictures/city/person_%d_walk.png" % i
			_walks.append(load(walk) if ResourceLoader.exists(walk) else null)
	_body = StaticBody2D.new()
	_body.collision_layer = Ship.L_WALL
	_body.collision_mask = 0
	var mat: PhysicsMaterial = PhysicsMaterial.new()
	mat.friction = 1.0
	_body.physics_material_override = mat
	_shape = CollisionShape2D.new()
	_shape.shape = RectangleShape2D.new()
	_shape.disabled = true
	_body.add_child(_shape)
	add_child(_body)
	# The shaft goes behind the town, and the town behind its signs and people.
	_behind = Node2D.new()
	_behind.show_behind_parent = true
	_behind.draw.connect(_draw_behind)
	add_child(_behind)
	_town = Node2D.new()
	_town.show_behind_parent = true
	_town.draw.connect(_draw_town)
	if not painted() and ResourceLoader.exists("res://pictures/city/map_a.png"):
		_alive = ShaderMaterial.new()
		_alive.shader = load("res://effects/city.gdshader")
		var map_a: Texture2D = load("res://pictures/city/map_a.png")
		_alive.set_shader_parameter("map_a", map_a)
		_alive.set_shader_parameter("map_a_soft", map_a)
		_alive.set_shader_parameter("map_b", load("res://pictures/city/map_b.png"))
		_town.material = _alive
	add_child(_town)
	if home():
		lander = Lander.new()
		lander.show_behind_parent = true
		add_child(lander)
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0.0)])
	_radial = GradientTexture2D.new()
	_radial.gradient = grad
	_radial.fill = GradientTexture2D.FILL_RADIAL
	_radial.fill_from = Vector2(0.5, 0.5)
	_radial.fill_to = Vector2(1.0, 0.5)
	_radial.width = 128
	_radial.height = 128
	_rng.seed = 11
	for c: Dictionary in CRACKLES:
		_arcs.append({"wait": _rng.randf_range(0.3, float(c["often"])), "left": 0.0, "shape": PackedVector2Array(), "redo": 0.0})
	# The glow of the engines and the Flue is added light, over the painting.
	_glow = Node2D.new()
	var add: CanvasItemMaterial = CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	_bubble = Shield.new()
	var air: Rect2 = BUBBLE
	if painted():
		var r: Rect2 = street()["rect"]
		air = Rect2(BUBBLE.position.x, r.position.y - 260.0, quay() - BUBBLE.position.x + 420.0, r.size.y + 520.0)
	_bubble.size = air.size
	# Fine and faint, so up close it is a shimmer over the street and not a pattern across it.
	_bubble.pixel = 2.0
	_bubble.modulate = Color(1, 1, 1, 0.14)
	_bubble.position = air.get_center()
	add_child(_bubble)
	if painted():
		modulate = town["tint"]
	else:
		# A borrowed painting's wash is only for the buildings. The people keep their own colours.
		var wash: Color = town["tint"]
		_behind.modulate = wash
		if _alive != null:
			_alive.set_shader_parameter("wash", Vector3(wash.r, wash.g, wash.b))
	_people_out()
	visible = false


## Who is out on the promenade: some stand at their stalls, and the rest stroll up and down it.
func _people_out() -> void:
	_folk.clear()
	if _people.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	# The ones with something to say keep to their own places.
	var kept: Array[int] = ELSEWHERE.duplicate()
	for who: String in STANDS:
		var at: float = where(who)
		if at == INF:
			continue
		kept.append(int(STANDS[who][0]))
		_folk.append({"who": int(STANDS[who][0]), "stands": who, "x": at, "home": at, "roam": 0.0, "v": 0.0, "wait": 0.0, "face": -1.0})
	# The other cities have their own, so nobody with a name at home turns up in one of them.
	var out: Array[int] = []
	for i: int in _people.size():
		if i in Passers.OUT[pier] if Passers.OUT.has(pier) else i not in kept:
			out.append(i)
	if not home():
		rng.seed = hash(pier)
	for i: int in out:
		var x: float = rng.randf_range(236.0, street_end() - 60.0)
		_folk.append({"who": i, "x": x, "home": x, "roam": rng.randf_range(260.0, 700.0), "v": 0.0, "wait": rng.randf_range(0.0, 5.0), "face": 1.0})


## Whoever's out for a walk nearest to somewhere along the street, or {} if there's nobody that close.
func passer(x: float, near: float) -> Dictionary:
	var best: Dictionary = {}
	for f: Dictionary in _folk:
		var far: float = absf(float(f["x"]) - x)
		if not f.has("stands") and far < near:
			near = far
			best = f
	return best


## Somebody out in this street, by their number, or {}.
func person(who: int) -> Dictionary:
	for f: Dictionary in _folk:
		if int(f["who"]) == who and not f.has("stands"):
			return f
	return {}


## They stop where they are and look at you.
func stop_passer(f: Dictionary, seconds: float, x: float) -> void:
	f["v"] = 0.0
	f["wait"] = seconds
	f["face"] = 1.0 if x >= float(f["x"]) else -1.0


## How tall somebody in the street is.
func height_of(f: Dictionary) -> float:
	return float(_people[int(f["who"])].get_height()) * 0.178


func _process(dt: float) -> void:
	_t += dt
	rod_flash = maxf(0.0, rod_flash - dt * 1.6)
	if not visible:
		return
	# The bubble shows from the wheel as a faint dome, but its chunky pixels would be blocks over the street up close,
	# so it fades out as the camera comes in to walking distance.
	var zoom: float = get_viewport().get_canvas_transform().get_scale().x
	_bubble.modulate.a = 0.14 * clampf((1.2 - zoom) / 0.6, 0.0, 1.0)
	for f: Dictionary in _folk:
		if f.has("stands"):
			f["x"] = where(f["stands"])
			continue
		if int(f["who"]) == int(waiting.get("who", -1)) and not staged:
			f["home"] = float(waiting["x"])
			var way: float = float(waiting["x"]) - float(f["x"])
			f["v"] = signf(way) * 44.0 if absf(way) > 3.0 else 0.0
			f["wait"] = 0.5
			if float(f["v"]) != 0.0:
				f["face"] = signf(way)
				f["x"] = float(f["x"]) + float(f["v"]) * dt
			continue
		f["wait"] = float(f["wait"]) - dt
		if float(f["wait"]) <= 0.0:
			if float(f["v"]) != 0.0:
				# Stops for a while, to talk or look at something.
				f["v"] = 0.0
				f["wait"] = 1.5 + fmod(absf(float(f["x"])) * 0.37 + _t, 4.0)
			else:
				var to: float = float(f["home"]) + float(f["roam"]) * sin(_t * 0.31 + float(f["home"]))
				to = clampf(to, 215.0, street_end() - 30.0)
				# Strollers stop beside a stall's counter, not on the spot where its customer stands.
				for sv: Dictionary in stalls():
					if absf(to - float(sv["x"])) < 46.0:
						# The last door's so near the end of the street that there's no room past it.
						var past: bool = to >= float(sv["x"]) and float(sv["x"]) + 84.0 <= street_end() - 30.0
						to = float(sv["x"]) + (84.0 if past else -52.0)
				f["v"] = signf(to - float(f["x"])) * (26.0 if int(f["who"]) != 5 else 44.0)
				f["face"] = signf(float(f["v"])) if float(f["v"]) != 0.0 else float(f["face"])
				f["wait"] = absf(to - float(f["x"])) / maxf(1.0, absf(float(f["v"])))
		f["x"] = float(f["x"]) + float(f["v"]) * dt
	_step_lights(dt)
	queue_redraw()
	_glow.queue_redraw()


## She's been filled from the station's tanks: "much" is how much of them it took, from 0 to 1.
func draw_off(much: float) -> void:
	_tanks_to = maxf(0.2, _tanks_to - much)


func _step_lights(dt: float) -> void:
	# Down quickly while she fills, and slowly back up as the Flue tops them up again.
	var draining: bool = tanks > _tanks_to + 0.004
	if draining:
		tanks = move_toward(tanks, _tanks_to, 0.22 * dt)
	else:
		_tanks_to = move_toward(_tanks_to, 0.82, 0.02 * dt)
		tanks = _tanks_to
	if _alive != null:
		_alive.set_shader_parameter("now", fmod(_t, 4000.0))
		_alive.set_shader_parameter("level", tanks)
		_alive.set_shader_parameter("drawing", 1.0 if draining else 0.0)
	if painted():
		_step_street(dt)
		return
	for i: int in CRACKLES.size():
		var arc: Dictionary = _arcs[i]
		if float(arc["left"]) > 0.0:
			arc["left"] = float(arc["left"]) - dt
			arc["redo"] = float(arc["redo"]) - dt
			if float(arc["redo"]) <= 0.0:
				arc["redo"] = 1.0 if steady else 0.045
				arc["shape"] = _bolt(CRACKLES[i]["way"])
		else:
			arc["wait"] = float(arc["wait"]) - dt
			if float(arc["wait"]) <= 0.0:
				# Often it goes twice, close together.
				arc["wait"] = 0.12 if not steady and _rng.randf() < 0.35 else float(CRACKLES[i]["often"]) * _rng.randf_range(0.5, 1.6) * (3.0 if steady else 1.0)
				arc["left"] = _rng.randf_range(0.10, 0.30)
				arc["redo"] = 0.0
				crackled.emit(on_page(CRACKLES[i]["way"][1]))
				if CRACKLES[i].get("spark", false):
					_throw_sparks(on_page(CRACKLES[i]["way"][1]), 5, false)
	# The shipwright's two arms weld for a bit, then rest.
	_weld -= dt
	if _weld < -2.6:
		_weld = _rng.randf_range(2.5, 6.0)
	if _weld < 0.0 and _rng.randf() < dt * 26.0:
		_throw_sparks(on_page(WELD_AT), 2, true)
	# Embers off the Deep Flue.
	if _rng.randf() < dt * 7.0:
		_sparks.append({"at": on_page(Vector2(_rng.randf_range(1850.0, 2360.0), _rng.randf_range(1900.0, 2250.0))), "v": Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-46.0, -18.0)), "age": 0.0, "life": _rng.randf_range(1.2, 2.6), "hot": true, "float": true})
	_step_sparks(dt)


## The sparks a painted street throws: its mender's, and embers off its furnace.
func _step_street(dt: float) -> void:
	var here: Dictionary = street()
	if here.has("weld"):
		_weld -= dt
		if _weld < -2.6:
			_weld = _rng.randf_range(2.5, 6.0)
		if _weld < 0.0 and _rng.randf() < dt * 26.0:
			_throw_sparks(here["weld"], 2, true)
	for at: Vector2 in spits:
		if _rng.randf() < dt * (3.0 if steady else 9.0):
			_throw_sparks(at, 3, true)
	if here.has("embers") and not cold and _rng.randf() < dt * (1.5 if steady else 4.0):
		var from: Rect2 = here["embers"]
		_sparks.append({"at": from.position + from.size * Vector2(_rng.randf(), _rng.randf()), "v": Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-46.0, -18.0)),
			"age": 0.0, "life": _rng.randf_range(0.8, 1.8), "hot": true, "float": true})
	_step_sparks(dt)


func _step_sparks(dt: float) -> void:
	for s: Dictionary in _sparks:
		s["age"] = float(s["age"]) + dt
		if not s.has("float"):
			s["v"] = (s["v"] as Vector2) + Vector2(0, 260.0 * dt)
		s["at"] = (s["at"] as Vector2) + (s["v"] as Vector2) * dt
		if (s["at"] as Vector2).y > -1.0 and (s["v"] as Vector2).y > 0.0 and not s.has("float"):
			# They skip once on the street.
			s["v"] = Vector2((s["v"] as Vector2).x * 0.6, -absf((s["v"] as Vector2).y) * 0.35)
			s["at"] = Vector2((s["at"] as Vector2).x, -1.0)
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return float(s["age"]) < float(s["life"]))


func _throw_sparks(at: Vector2, n: int, hot: bool) -> void:
	for i: int in n:
		_sparks.append({"at": at, "v": Vector2(_rng.randf_range(-70.0, 70.0), _rng.randf_range(-95.0, -15.0)), "age": 0.0, "life": _rng.randf_range(0.35, 0.9), "hot": hot})


## A jagged line that follows this way through the painting, never the same twice.
func _bolt(way: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in way.size() - 1:
		var a: Vector2 = on_page(way[i])
		var b: Vector2 = on_page(way[i + 1])
		var n: int = maxi(3, int(a.distance_to(b) / 6.0))
		var off: Vector2 = (b - a).normalized().orthogonal()
		for k: int in n:
			var q: float = float(k) / float(n)
			out.append(a.lerp(b, q) + (Vector2.ZERO if k == 0 else off * _rng.randf_range(-3.6, 3.6)))
	out.append(on_page(way[-1]))
	return out


## Alongside: the pier and the promenade become one floor, level with the ship's deck.
func set_docked(on: bool) -> void:
	docked = on
	if on:
		var left: float = Ship.DECK_RIGHT - 4.0 - position.x
		var floor_rect: Rect2 = Rect2(left, 0.0, quay() - left, 16.0)
		(_shape.shape as RectangleShape2D).size = floor_rect.size
		_body.position = floor_rect.get_center()
	_shape.set_deferred("disabled", not on)
	queue_redraw()


## The town's great lightning rod (Cinder's Needle): how tall it stands above its foot, and how long ago it was last struck, 1 to 0.
const ROD_TALL := 250.0
var rod_flash: float = 0.0
var _rod: Texture2D = preload("res://pictures/props/rod.png")


## The top of it, from this pier's end, or INF if the town hasn't one.
func rod_tip() -> Vector2:
	if not painted() or not street().has("rod"):
		return Vector2.INF
	return (street()["rod"] as Vector2) + Vector2(0.0, -ROD_TALL * 0.965)


func _draw_town() -> void:
	# The rod stands on the tower's tip, so it goes in behind the painting.
	if painted() and street().has("rod"):
		var foot: Vector2 = street()["rod"]
		var wide: float = ROD_TALL * float(_rod.get_width()) / float(_rod.get_height())
		_town.draw_texture_rect(_rod, Rect2(foot + Vector2(-wide * 0.5, -ROD_TALL), Vector2(wide, ROD_TALL)), false)
	if _picture != null:
		_town.draw_texture_rect(_picture, street()["rect"] if painted() else PICTURE, false)
	if cold and painted():
		_draw_cold()


## Low Street's furnace has gone out, and the heat pump's tanks with it, so they're dark.
var cold: bool = false:
	set(on):
		if on != cold:
			cold = on
			if _town != null:
				_town.queue_redraw()
## Cinder's short of air, so its lamps and fires burn low.
var faint: bool = false
## In the painting's own measure, like STREETS: the furnace's mouth, and the glass of the two tanks.
const COLD_FIRE := Vector2(451.0, -90.0)
const COLD_TANKS: Array[Rect2] = [Rect2(774, -146, 72, 108), Rect2(863, -146, 72, 108)]
## Whoever's waiting to talk to you, by their number, and where. They stop walking about, and there's a diamond over their head.
var waiting: Dictionary = {}
## A scene's told everybody where to stand, so nobody goes off to wait for you.
var staged: bool = false
## Where the big rail's joints are spitting sparks, from this pier's end.
var spits: Array[Vector2] = []
var _diamond: Texture2D = preload("res://pictures/hud/diamond.png")


func _draw_cold() -> void:
	var k: float = STREETS[pier]["size"]
	var dark: Color = Color(0.10, 0.085, 0.10)
	var mid: Vector2 = COLD_FIRE * k
	for i: int in 24:
		var a: Vector2 = Vector2.from_angle(TAU * float(i) / 24.0) * k
		var b: Vector2 = Vector2.from_angle(TAU * float(i + 1) / 24.0) * k
		_town.draw_colored_polygon(PackedVector2Array([mid, mid + a * 52.0, mid + b * 52.0]), Color(dark, 0.94))
		_town.draw_polygon(PackedVector2Array([mid + a * 52.0, mid + a * 105.0, mid + b * 105.0, mid + b * 52.0]),
			PackedColorArray([Color(dark, 0.7), Color(dark, 0.0), Color(dark, 0.0), Color(dark, 0.7)]))
	for r: Rect2 in COLD_TANKS:
		_town.draw_rect(Rect2(r.position * k, r.size * k), Color(dark, 0.84))


## The Flue carries on down out of sight: the same painted length of shaft, again and again, darker each time.
func _draw_behind() -> void:
	if _picture == null or _shaft == null or painted():
		return
	for n: int in int(town["flue"]):
		var shade: float = pow(0.8, float(n))
		_behind.draw_texture_rect(_shaft, Rect2(FLUE_AT.x - 98.5, 250.0 + float(n) * 633.0, 197.0, 634.0), false, Color(shade, shade, shade))
	for key: String in MORE:
		_behind.draw_texture_rect(_more[key], Rect2(on_page(MORE[key].position), MORE[key].size * PICTURE.size.x / PAGE), false)


func _draw() -> void:
	# The rest of the city climbs away behind the waterfront, far taller and wider than it, pale with distance.
	if _skyline != null:
		if SHOW_SKYLINE:
			draw_texture_rect(_skyline, SKYLINE, false)
	if _upper != null:
		for u: Dictionary in UPPER:
			var at: Rect2 = u["at"]
			if u["flip"]:
				draw_set_transform(Vector2(at.position.x * 2.0 + at.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect(_upper, at, false, u["shade"])
			draw_set_transform(Vector2.ZERO)
	if town.get("wanders", false):
		_draw_cut_ropes()
	_draw_signs()
	_draw_people()
	if grappled and not docked:
		_draw_gangway()


## Each stall's name, lettered onto the board the painting hangs over it. A stall with no painted board gets one drawn.
## Boards painted blank on the town that aren't a stall's: lettered the same way.
const PLAQUES: Array[Dictionary] = [{"key": "plaque", "painted": Rect2(126, -145, 56, 36), "says": "Ember Reach", "sign": Vector2(154.0, -127.0), "px": 7, "wide": 44.0}]
var _plank: Texture2D


func _draw_signs() -> void:
	var signs: Array[Dictionary] = []
	signs.append_array(stalls())
	if not painted():
		signs.append_array(PLAQUES)
	elif STREETS[pier].has("plaque"):
		signs.append((street()["plaque"] as Dictionary).merged({"key": "plaque", "says": ""}))
	for s: Dictionary in signs:
		if not s.has("sign"):
			continue
		# A sign with its lettering painted on (art/city_signs/make_signs.py) is drawn as that picture.
		var pic: Texture2D = _painted_sign(String(s.get("key", ""))) if home() else null
		if pic != null and s.has("painted"):
			draw_texture_rect(pic, s["painted"], false)
			continue
		var name: String = String(s.get("says", s["name"] if s.get("open", false) else "Opening soon"))
		if not home() and s.get("key", "") == "plaque":
			name = Cities.pier(pier)["name"]
		var px: int = int(s["px"])
		var at: Vector2 = s["sign"]
		var w: float = float(s.get("wide", _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 16.0))
		if s.get("board", false):
			var box: Rect2 = Rect2(at.x - w * 0.5, at.y - float(px) * 0.9, w, float(px) * 1.8)
			if ResourceLoader.exists("res://pictures/hud/button.png"):
				if _plank == null:
					_plank = load("res://pictures/hud/button.png")
				draw_texture_rect(_plank, box.grow_individual(5.0, 3.0, 5.0, 3.0), false)
			else:
				draw_rect(box.grow(2.0), Color("2a1d22"))
				draw_rect(box, Color("7a5234"))
		var base: Vector2 = Vector2(at.x - w * 0.5, at.y + float(px) * 0.36)
		# Lettered at four times the size and drawn a quarter as big, so it's sharp with the camera in close.
		const SHARP := 4.0
		draw_set_transform(base, 0.0, Vector2.ONE / SHARP)
		draw_string(_font, Vector2(0, SHARP * 0.6), name, HORIZONTAL_ALIGNMENT_CENTER, w * SHARP, int(px * SHARP), Color("f4e8d2") if s.has("ink") else Color("2a1d22"))
		draw_string(_font, Vector2.ZERO, name, HORIZONTAL_ALIGNMENT_CENTER, w * SHARP, int(px * SHARP), s.get("ink", Color("f2dfb0")))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _sign_pics: Dictionary[String, Texture2D] = {}


func _painted_sign(key: String) -> Texture2D:
	if not _sign_pics.has(key):
		var path: String = "res://pictures/city/signs/%s.png" % key
		_sign_pics[key] = load(path) if key != "" and ResourceLoader.exists(path) else null
	return _sign_pics[key]


## The ropes that used to hold the town where it was. They were cut, and they trail from the end of the pier: which post, how long, and its own time.
func _draw_cut_ropes() -> void:
	for rope: Array in street()["cut"]:
		var post: Vector2 = rope[0]
		var long: float = rope[1]
		# Twice round the post, then over the edge, and blown back by the way it's going.
		var line: PackedVector2Array = PackedVector2Array([post, post + Vector2(-7.0, 9.0), Vector2(post.x - 9.0, 3.0)])
		for i: int in range(1, 13):
			var q: float = float(i) / 12.0
			var blown: float = (0.30 + 0.10 * sin(_t * 0.9 + float(rope[2]))) * q * q + 0.05 * q * sin(_t * 2.2 + float(rope[2]) - q * 4.0)
			line.append(Vector2(post.x - 9.0 - long * blown, 3.0 + long * q * (1.0 - 0.12 * q)))
		var ends: Array[PackedVector2Array] = []
		var tip: Vector2 = line[-1]
		var way: Vector2 = (tip - line[-3]).normalized()
		for i: int in 4:
			ends.append(PackedVector2Array([tip, tip + way.rotated(-0.7 + 0.45 * float(i) + 0.12 * sin(_t * 3.0 + float(i))) * (8.0 + float(i % 2) * 3.0)]))
		for coat: Array in [[Color("2a1d22"), 6.0], [Color("8f6f49"), 3.6], [Color("c9a873"), 1.3]]:
			for y: float in [0.0, 3.6]:
				draw_line(post + Vector2(-6.0, y), post + Vector2(6.0, y + 1.0), coat[0], float(coat[1]) * 0.8)
			draw_polyline(line, coat[0], coat[1])
			for e: PackedVector2Array in ends:
				draw_polyline(e, coat[0], float(coat[1]) * 0.45)


func _draw_people() -> void:
	for f: Dictionary in _folk:
		var tex: Texture2D = _people[int(f["who"])]
		var k: float = 0.178
		var size: Vector2 = Vector2(tex.get_width(), tex.get_height()) * k
		var walking: bool = float(f["v"]) != 0.0
		var strip: Texture2D = _walks[int(f["who"])] if int(f["who"]) < _walks.size() else null
		if walking and strip != null:
			# Painted steps: four frames, with a small dip on each footfall.
			# The frame comes from where they are, so feet never slide: one full stride every 44 units.
			var beat: float = absf(float(f["x"])) / 11.0
			var frame: int = int(beat) % 4
			if float(f["face"]) < 0.0:
				frame = 3 - frame
			var cell: float = float(strip.get_width()) / 4.0
			var wide: float = cell * k
			draw_set_transform(Vector2(float(f["x"]), -absf(sin(beat * PI)) * 0.8), 0.0, Vector2(float(f["face"]), 1.0))
			draw_texture_rect_region(strip, Rect2(-wide * 0.5, -size.y, wide, size.y), Rect2(cell * float(frame), 0.0, cell, float(strip.get_height())))
			continue
		# Somebody standing just breathes, and anyone with no steps painted rocks from foot to foot.
		var step: float = sin(_t * 9.0 + float(f["home"])) if walking else 0.0
		var bob: float = -absf(step) * 2.2 if walking else sin(_t * 1.6 + float(f["home"])) * 0.6
		var at: Vector2 = Vector2(float(f["x"]), bob)
		draw_set_transform(at, step * 0.045, Vector2(float(f["face"]), 1.0))
		draw_texture_rect(tex, Rect2(-size.x * 0.5, -size.y, size.x, size.y), false)
		if int(f["who"]) == int(waiting.get("who", -1)) and not waiting.get("busy", false) and not staged:
			draw_set_transform(Vector2(float(f["x"]), -size.y - 14.0 + sin(_t * 2.6) * 2.5), 0.0, Vector2.ONE)
			draw_texture_rect(_diamond, Rect2(-9.0, -9.0, 18.0, 18.0), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One step of somebody's walk, drawn on something else, for the scenes. "at" is where their feet are.
func draw_walker(onto: Node2D, who: int, at: Vector2, face: float, along: float) -> void:
	if who >= _walks.size() or _walks[who] == null:
		return
	draw_steps(onto, _walks[who], float(_people[who].get_height()) * 0.178, at, face, along)


## The same with any strip of four steps. "along" is where they are, so the steps go forwards whichever way they face.
static func draw_steps(onto: Node2D, strip: Texture2D, tall: float, at: Vector2, face: float, along: float) -> void:
	var beat: float = fposmod(along * face / 11.0, 4.0)
	var cell: float = float(strip.get_width()) / 4.0
	onto.draw_set_transform(at + Vector2(0.0, -absf(sin(beat * PI)) * 0.8), 0.0, Vector2(face, 1.0))
	onto.draw_texture_rect_region(strip, Rect2(-cell * 0.089, -tall, cell * 0.178, tall), Rect2(cell * float(int(beat) % 4), 0.0, cell, float(strip.get_height())))
	onto.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The line you hauled in on. Once she's in, her bow gate folds down onto the pier.
func _draw_gangway() -> void:
	var a: Vector2 = Vector2(Ship.DECK_RIGHT + 20.0 - position.x, -position.y)
	var b: Vector2 = Vector2(34.0, 0.0)
	if not docked:
		var rope: PackedVector2Array = PackedVector2Array()
		var sag: Vector2 = (a + b) * 0.5 + Vector2(0, 40.0)
		for i: int in 13:
			var q: float = float(i) / 12.0
			rope.append(a.lerp(sag, q).lerp(sag.lerp(b, q), q))
		draw_polyline(rope, Color("2a1d22"), 5.0)
		draw_polyline(rope, Color("b89a6a"), 2.5)
		return
	draw_line(a + Vector2(0, 5), b + Vector2(0, 5), Color("2a1d22"), 12.0)
	draw_line(a + Vector2(0, 4), b + Vector2(0, 4), Color("8a6a4a"), 8.0)
	draw_line(a + Vector2(0, 1.5), b + Vector2(0, 1.5), Color("b08a5e"), 2.5)
	var n: int = int(absf(b.x - a.x) / 26.0)
	for i: int in n + 1:
		var x: float = lerpf(a.x, b.x, float(i) / float(maxi(n, 1)))
		draw_line(Vector2(x, 0), Vector2(x, 9), Color("2a1d22", 0.7), 1.5)
	for post: Vector2 in [a + Vector2(6, 0), b - Vector2(6, 0)]:
		draw_line(post + Vector2(0, 4), post + Vector2(0, -34), Color("2a1d22"), 6.0)
		draw_line(post + Vector2(0, 4), post + Vector2(0, -33), Color("7a5a40"), 3.0)
	var rail: PackedVector2Array = PackedVector2Array()
	for i: int in 11:
		var q2: float = float(i) / 10.0
		rail.append(Vector2(lerpf(a.x + 6.0, b.x - 6.0, q2), -47.0 + 12.0 * sin(q2 * PI) + sin(_t * 1.3 + q2 * 4.0) * 1.2))
	draw_polyline(rail, Color("2a1d22"), 4.0)
	draw_polyline(rail, Color("b89a6a"), 2.0)


func _light(at: Vector2, r: float, colour: Color) -> void:
	_glow.draw_texture_rect(_radial, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, colour)


## A painted street's lamps and fires, each wavering a little on its own.
func _draw_street_lights() -> void:
	var here: Dictionary = street()
	var lights: Array = here["lights"]
	# The first three are the tanks and the furnace.
	for i: int in range(3 if cold else 0, lights.size()):
		var waver: float = 1.0 if steady else 0.9 + 0.07 * sin(_t * 2.3 + float(i) * 2.0) + 0.05 * sin(_t * 7.1 + float(i))
		var colour: Color = lights[i][2]
		_light(lights[i][0], lights[i][1], Color(colour, colour.a * waver * (0.28 if faint else 1.0)))
	for i: int in spits.size():
		# Bright enough to spot from the ship, and each to its own beat.
		var spit: float = 0.6 if steady else 0.35 + 0.65 * absf(sin(_t * 31.0 + float(i) * 2.0) * sin(_t * 5.3 + float(i)))
		_light(spits[i], 120.0, Color(1.0, 0.6, 0.25, 0.6 * spit))
		_light(spits[i], 46.0, Color(0.65, 0.85, 1.0, 0.95 * spit))
		_light(spits[i], 14.0, Color(1.0, 1.0, 1.0, spit))
	if here.has("weld") and _weld < 0.0:
		var burn: float = 0.6 if steady else 0.45 + 0.55 * absf(sin(_t * 37.0) * sin(_t * 23.0))
		_light(here["weld"], 46.0, Color(0.6, 0.8, 1.0, 0.75 * burn))
		_light(here["weld"], 8.0, Color(1.0, 1.0, 1.0, burn))
	_draw_sparks()


## The light everything throws: the tanks' heat on the wall, the masts, the lamp post, and every arc and spark.
func _draw_lights() -> void:
	for i: int in TANKS_AT.size():
		var waver: float = 0.9 + 0.07 * sin(_t * 2.3 + float(i) * 2.0) + 0.05 * sin(_t * 7.1 + float(i))
		var at: Vector2 = on_page(TANKS_AT[i]) + Vector2(0, 32.0 * (1.0 - tanks))
		_light(at, 46.0 + 78.0 * tanks, Color(1.0, 0.45, 0.16, 0.62 * waver * (0.3 + 0.7 * tanks)))
		# On the street in front of them.
		_light(Vector2(at.x, 2.0), 60.0, Color(1.0, 0.42, 0.15, 0.22 * waver * tanks))
	for m: Array in MASTS:
		var beat: float = fmod(_t / float(m[2]) + float((m[0] as Vector2).x) * 0.013, 1.0)
		_light(on_page(m[0]), 20.0, Color(m[1] as Color, 1.0 * pow(maxf(0.0, 1.0 - beat * 2.2), 1.5)))
	var buzz: float = 0.55 if not steady and fmod(_t, 9.0) > 8.6 and fmod(_t, 0.11) < 0.06 else 1.0
	_light(on_page(LAMP_AT), 66.0, Color(1.0, 0.75, 0.4, 0.5 * buzz))
	_light(on_page(Vector2(2060, 410)), 190.0, Color(0.35, 0.55, 1.0, 0.16 + 0.10 * sin(_t * 1.15)))
	for i: int in _arcs.size():
		if float(_arcs[i]["left"]) <= 0.0 or (_arcs[i]["shape"] as PackedVector2Array).size() < 2:
			continue
		var shape: PackedVector2Array = _arcs[i]["shape"]
		_glow.draw_polyline(shape, Color(0.25, 0.5, 1.0, 0.30), 5.0)
		_glow.draw_polyline(shape, Color(0.5, 0.8, 1.0, 0.75), 1.9)
		_glow.draw_polyline(shape, Color(1.0, 1.0, 1.0, 0.9), 0.7)
		_light(shape[shape.size() / 2], 34.0, Color(0.45, 0.7, 1.0, 0.5))
		_light(shape[0], 9.0, Color(0.8, 0.92, 1.0, 0.9))
		_light(shape[-1], 9.0, Color(0.8, 0.92, 1.0, 0.9))
	if _weld < 0.0:
		var burn: float = 0.6 if steady else 0.45 + 0.55 * absf(sin(_t * 37.0) * sin(_t * 23.0))
		_light(on_page(WELD_AT), 46.0, Color(0.6, 0.8, 1.0, 0.75 * burn))
		_light(on_page(WELD_AT), 8.0, Color(1.0, 1.0, 1.0, burn))
	_draw_sparks()


func _draw_sparks() -> void:
	for s: Dictionary in _sparks:
		var left: float = 1.0 - float(s["age"]) / float(s["life"])
		var colour: Color = Color(1.0, 0.42 + 0.45 * left, 0.15 + 0.35 * left * left, left) if s["hot"] else Color(0.6, 0.9, 1.0, left)
		var tail: Vector2 = (s["v"] as Vector2) * 0.028
		_glow.draw_line((s["at"] as Vector2) - tail, s["at"], colour, 1.3)
		_light(s["at"], 4.0, Color(colour, left * 0.6))


## The engines flicker, and the Flue breathes: a slow pulse of red light from far below.
func _draw_glow() -> void:
	if painted():
		_draw_street_lights()
		# A strike on the rod: its tip flares, and the light runs down the tower to the fire.
		if rod_flash > 0.0 and rod_tip() != Vector2.INF:
			var tip: Vector2 = rod_tip()
			_light(tip, 150.0 * rod_flash + 30.0, Color(0.8, 0.9, 1.0, 0.9 * rod_flash))
			for i: int in 5:
				_light(tip.lerp(Vector2(tip.x, -80.0), float(i + 1) / 5.0), 70.0, Color(0.7, 0.85, 1.0, 0.35 * rod_flash))
		return
	_draw_lights()
	for i: int in ENGINES.size():
		var flick: float = 0.75 + 0.25 * sin(_t * 17.0 + float(i) * 2.1) * sin(_t * 7.3 + float(i))
		_light(ENGINES[i] + Vector2(0, 62.0), 130.0, Color(1.0, 0.55, 0.25, 0.34 * flick))
	if lander != null:
		lander.steady = steady
		for i: int in Lander.LIFTS.size():
			_light(Lander.LIFTS[i] + Vector2(0, 62.0), 130.0, Color(1.0, 0.55, 0.25, 0.28 + (0.0 if steady else 0.05 * sin(_t * 15.0 + float(i) * 3.0))))
		if lander.here and lander.fire > 0.01:
			var mouth: Vector2 = lander.spot(Lander.ROCKETS[4][0])
			_light(mouth + Vector2(0, 60.0), 300.0, Color(1.0, 0.6, 0.3, 0.5 * lander.fire))
			# What it throws on the pad as she gets close.
			_light(Vector2(mouth.x, 0.0), 340.0, Color(1.0, 0.62, 0.32, 0.7 * lander.fire * clampf(1.0 - lander.up / 420.0, 0.0, 1.0)))
	if int(town["flue"]) == 0:
		return
	var breath: float = 0.5 + 0.5 * sin(_t * 0.7)
	for r: int in 9:
		var q2: float = float(r) / 8.0
		_light(FLUE_AT + Vector2(0, 60.0 + 900.0 * q2), 230.0 + 320.0 * q2, Color(1.0, 0.25, 0.08, (0.05 + 0.10 * breath) * (0.4 + 0.6 * q2)))
