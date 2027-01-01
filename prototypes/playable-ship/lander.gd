extends Node2D
## The landing pad at the east end of Ember Reach, and Gran's own ship on it. She stands on her own rockets, so she comes straight down.
## The pad itself is one of the city's paintings (city.gd's MORE). This is its lift engines' fire, and her.
## Everything's measured from the left end of the pier, like the city, and it's put together by tools/make_pad.py.

const SHIP := preload("res://pictures/nora_ship.png")
const LADDER := preload("res://pictures/nora_ladder.png")
const FLAME := preload("res://pictures/city/flame.png")
## Her airlock door is 112 of her picture's pixels tall, which makes it 67 here (docs/agents/art.md: a door is 66 to 78).
const SIZE := 0.6
## Where her feet go.
const AT := Vector2(2203.0, 2.0)
## The pad's lift engines: the mouth of each.
const LIFTS: Array[Vector2] = [Vector2(2102.0, 116.0), Vector2(2305.0, 116.0)]
## Her five rockets: the middle of each mouth in her picture, how wide it is, and how long its fire is. The two at the back go first.
const ROCKETS: Array[Array] = [[Vector2(261, 972), 40.0, 0.5], [Vector2(391, 972), 40.0, 0.5], [Vector2(215, 988), 66.0, 0.75], [Vector2(435, 988), 66.0, 0.75], [Vector2(326, 1004), 108.0, 1.0]]
## Above this row of her picture she's all ship, and below it she's legs, which give when she lands.
const HIPS := 879.0
const LADDER_AT := Vector2(444, 722)
const LADDER_DROP := 150.0

## Whether she's here at all. She isn't until they've all come home.
var here: bool = false
## How far off the pad she is, how hard her rockets are burning (0 to 1), how far her legs have given, and how far down her ladder is (0 to 1).
var up: float = 0.0
var fire: float = 0.0
var give: float = 0.0
var ladder: float = 1.0
## The steady view: the fire keeps still.
var steady: bool = false
var _t: float = 0.0


## Down, with her rockets out and her ladder down.
func rest() -> void:
	up = 0.0
	fire = 0.0
	give = 0.0
	ladder = 1.0


func _process(dt: float) -> void:
	_t += dt
	if is_visible_in_tree():
		queue_redraw()


## A place in her picture, where it is now.
func spot(p: Vector2) -> Vector2:
	return AT + Vector2((p.x - SHIP.get_width() * 0.5) * SIZE, (p.y - SHIP.get_height()) * SIZE - up + (give if p.y < HIPS else 0.0))


## One painted flame, hanging from "from". It's drawn in strips, so it can sway and stretch the way the city's do.
func _flame(from: Vector2, wide: float, tall: float, seed: float, shade: Color = Color.WHITE) -> void:
	const STRIPS := 20
	var full: Vector2 = FLAME.get_size()
	var still: float = 0.0 if steady else 1.0
	tall *= 1.0 + still * 0.10 * sin(_t * 13.0 + seed * 2.3) * sin(_t * 5.1 + seed)
	for i: int in STRIPS:
		var k: float = float(i) / float(STRIPS)
		var sway: float = still * k * wide * 0.07 * (sin(k * 9.0 - _t * 16.0 + seed) + 0.7 * sin(k * 17.0 - _t * 27.0 + seed * 3.0))
		draw_texture_rect_region(FLAME, Rect2(from.x - wide * 0.5 + sway, from.y + tall * k, wide, tall / float(STRIPS) + 0.4),
			Rect2(0.0, full.y * k, full.x, full.y / float(STRIPS)), shade)


func _draw() -> void:
	for i: int in LIFTS.size():
		_flame(LIFTS[i] + Vector2(0.0, -1.0), 46.0, 118.0, float(i) * 4.0 + 1.0)
	if not here:
		return
	if fire > 0.01:
		for i: int in ROCKETS.size():
			var mouth: Vector2 = spot(ROCKETS[i][0])
			# It's as long as it likes up there, and it stops at the pad.
			var tall: float = minf(330.0 * float(ROCKETS[i][2]) * fire, AT.y - mouth.y + 6.0)
			_flame(mouth + Vector2(0.0, -5.0), float(ROCKETS[i][1]) * SIZE * 1.12, tall + 5.0, float(i) * 3.0, Color.WHITE if i > 1 else Color(0.86, 0.8, 0.84))
	var w: float = SHIP.get_width()
	var h: float = SHIP.get_height()
	var legs: Vector2 = spot(Vector2(0.0, HIPS))
	draw_texture_rect_region(SHIP, Rect2(legs + Vector2(0.0, give), Vector2(w, h - HIPS) * SIZE - Vector2(0.0, give)), Rect2(0.0, HIPS, w, h - HIPS))
	draw_texture_rect_region(SHIP, Rect2(spot(Vector2.ZERO), Vector2(w, HIPS) * SIZE), Rect2(0.0, 0.0, w, HIPS))
	draw_texture_rect(LADDER, Rect2(spot(LADDER_AT) + Vector2(0.0, LADDER_DROP * SIZE * ladder), LADDER.get_size() * SIZE), false)
