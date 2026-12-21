extends Node2D
## Draws a ship from her layout, out of painted pieces. Her hull isn't a picture: it's painted planks bent to a curve
## worked out round whatever rooms she has, with a painted rail, keel and ribs laid along it. So every layout gets a
## hull of its own. Everything is in the rooms' pixels: a cell is 220 x 200, and the deck's near edge is at y = 0.

const Design := preload("res://design.gd")
const CELL := Vector2(220, 200)
const DECK_UP := 84.0              # How far up the picture the deck's far edge is.
const STAND := 26.0                # How far up it things stand.
const STERN := 150.0               # How far she runs on past her rooms.
const BOW := 235.0
const STERN_RISE := 34.0
const BOW_RISE := 118.0
const DARK := Color("2f1c25")
const RUDDER_PIN := Vector2(0.953, 0.456)  # Where the rudder's hinge pin is, as a fraction of its picture.
const BRASS := Color("c9a04a")

var ship: Design
var ruin: int = 0                  # Over 0 and she's a wreck: which damage she has.
var whole: Vector2i = Design.NOWHERE # On a wreck, the one room that's still good,
var cut_out: bool = false           # whether it's been cut out of her,
var way_down: float = NAN           # and where the ladder down to it is.
var front_z: int = 0               # How far forward the near rope, hoses and balloons are drawn.
var left: float = 0.0              # Where her rooms end.
var right: float = 0.0
var deep: float = 0.0
var keel := PackedVector2Array()   # Her outline under the deck, stern to bow.
var _layers: Array[Node2D] = []
## Draws what stands on her deck inside her bulwark, like the bow gate and the boom's post, so her near rail passes
## in front of them. It's given a canvas laid out like the ship's own, not this view's.
var inboard: Callable
var inboard_layer: Node2D


## Pictures are kept once loaded: a drawn one that nobody holds on to goes blank.
static var _pictures: Dictionary[String, Texture2D] = {}


static func picture(n: String) -> Texture2D:
	if not _pictures.has(n):
		# Smaller copies of it are made here, so it stays clean when she's drawn small.
		var img: Image = (load("res://pictures/%s.png" % n) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_pictures[n] = ImageTexture.create_from_image(img)
	return _pictures[n]


static func part_picture(n: String) -> Texture2D:
	return picture("parts/" + n)


## The classes of her fittings on deck ({"balloon": "c", ...}, modules.gd), kept up to date by ship.gd. A ship you
## build shows them: a class C, B or A balloon, propeller or plating has its own picture, finer the better it is.
## Wrecks are drawn with class D ones.
static var fitted: Dictionary = {}


## The picture for a piece of her that comes in classes: "balloon_large" becomes "balloon_large_b" when her balloons
## are class B, if there's a picture for it.
func classed(n: String, kind: String) -> Texture2D:
	var cls: String = String(fitted.get(kind, "d"))
	if ruin == 0 and cls != "d" and cls != "" and ResourceLoader.exists("res://pictures/parts/%s_%s.png" % [n, cls]):
		return part_picture("%s_%s" % [n, cls])
	return part_picture(n)


## How far her bow runs on past her rooms.
func bow_length() -> float:
	return BOW + deep * 0.12


## How high the deck's edge is at x: level over her rooms, rising a little to the stern and more to the bow.
func sheer(x: float) -> float:
	if x < left:
		return -STERN_RISE * pow((left - x) / STERN, 2.0)
	if x > right:
		return -BOW_RISE * pow((x - right) / bow_length(), 1.7)
	return 0.0


## Works out her shape without drawing her, for the game's solid parts.
func measure() -> void:
	_shape()


## Works out her outline: the tightest shape that goes round all her rooms, with each straight run bellied out.
func _shape() -> void:
	left = ship.first() * CELL.x
	right = (ship.last() + 1) * CELL.x
	deep = 110.0
	var pts: Array[Vector2] = []
	for c: Vector2i in ship.rooms:
		if c.y < 0:
			continue
		deep = maxf(deep, (c.y + 1) * CELL.y)
		for k: Vector2i in [Vector2i(0, 1), Vector2i(1, 1)]:
			for a: int in 9:
				pts.append(Vector2(c + k) * CELL + Vector2(0, 6) + Vector2.from_angle(PI * a / 8.0) * 40.0)
	pts.append_array([Vector2(left + 40.0, 130.0), Vector2(right - 40.0, 130.0), Vector2(left - STERN * 0.86, 70.0)])
	var bow_tip := Vector2(right + bow_length(), -BOW_RISE)
	pts.append_array([Vector2(left - STERN, -STERN_RISE), bow_tip])
	pts.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x or (p.x == q.x and p.y < q.y))
	var chain: Array[Vector2] = []
	for p: Vector2 in pts:
		while chain.size() > 1 and (chain[-1] - chain[-2]).cross(p - chain[-2]) >= 0.0:
			chain.pop_back()
		chain.append(p)
	keel = PackedVector2Array()
	for i: int in chain.size() - 1:
		var a: Vector2 = chain[i]
		var b: Vector2 = chain[i + 1]
		var along: Vector2 = (b - a).normalized()
		var out: Vector2 = along.orthogonal()
		if out.y < 0.0:
			out = -out
		var long: float = a.distance_to(b)
		var mid: Vector2 = (a + b) * 0.5 + out * minf(long * 0.16, 90.0) * absf(along.x)
		var steps: int = maxi(1, int(long / 14.0))
		for s: int in steps:
			var f: float = float(s) / steps
			keel.append(a.lerp(mid, f).lerp(mid.lerp(b, f), f))
	keel.append(bow_tip)


func keel_y(x: float) -> float:
	for i: int in keel.size() - 1:
		if keel[i + 1].x >= x and keel[i + 1].x > keel[i].x:
			return lerpf(keel[i].y, keel[i + 1].y, clampf((x - keel[i].x) / (keel[i + 1].x - keel[i].x), 0.0, 1.0))
	return keel[-1].y


# --- Putting her together ---

func _layer(draws: Callable) -> void:
	var n := Node2D.new()
	n.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	n.draw.connect(draws.bind(n))
	_add(n)


func _add(n: Node2D) -> void:
	add_child(n)
	_layers.append(n)


## A painted strip of timber laid along a curve.
func _strip(pts: PackedVector2Array, wide: float, tint := Color.WHITE) -> void:
	var l := Line2D.new()
	l.points = pts
	l.width = wide
	l.texture = part_picture("rail")
	l.texture_mode = Line2D.LINE_TEXTURE_TILE
	l.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.default_color = tint
	_add(l)


func rebuild() -> void:
	for n: Node2D in _layers:
		n.queue_free()
	_layers.clear()
	if ship == null or ship.rooms.is_empty():
		return
	_shape()
	_layer(_draw_back)
	# Inside her bulwark, so her side hides whatever reaches below her deck's edge.
	inboard_layer = null
	if inboard.is_valid() and ruin == 0:
		inboard_layer = Node2D.new()
		inboard_layer.scale = Vector2.ONE / scale
		inboard_layer.position = -position / scale
		inboard_layer.draw.connect(func() -> void: inboard.call(inboard_layer))
		_add(inboard_layer)
	_hull()
	_layer(_draw_rooms)
	_rails()
	_layer(_draw_front if ruin == 0 else _draw_wreckage)
	if ruin > 0:
		modulate = Color(0.80, 0.81, 0.90)
	_layers[-1].z_index = front_z


## Where each propeller comes out of her stern, top one first.
func propellers_at() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in ship.propellers:
		var y: float = clampf(deep * 0.42, 70.0, 190.0)
		if ship.propellers > 1:
			y = lerpf(60.0, deep * 0.82, float(i) / (ship.propellers - 1))
		var x: float = left - STERN
		for p: Vector2 in keel:
			if p.y >= y:
				x = p.x
				break
		out.append(Vector2(x, y))
	return out


## The propeller and rudder, then her deck and every roof, each with its far rail and what stands on it.
func _draw_back(n: Node2D) -> void:
	var prop: Texture2D = classed("propeller", "propeller")
	var at: Array[Vector2] = propellers_at()
	if ruin > 0:
		prop = part_picture("wreck_propeller")
	if ruin > 0:
		n.draw_texture(part_picture("rudder"), at[-1] + Vector2(-34.0, 26.0))
	else:
		_draw_rudder(n, minf(at[-1].y + 125.0, deep * 0.8))
	for p: Vector2 in at:
		n.draw_texture(prop, p + Vector2(-84.0, -prop.get_height() * 0.5))
	if ruin > 0:
		_draw_fallen(n)
	_draw_top(n, ship.first(), ship.last(), 0, left - 118.0, right + 128.0)
	for line: int in range(-1, Design.HIGHEST - 1, -1):
		var from: int = Design.NOWHERE.x
		for col: int in range(ship.first(), ship.last() + 2):
			var here: bool = col <= ship.last() and ship.top(col) == line
			if here and from == Design.NOWHERE.x:
				from = col
			if not here and from != Design.NOWHERE.x:
				_draw_top(n, from, col - 1, line, from * CELL.x - 14.0, col * CELL.x + 14.0)
				from = Design.NOWHERE.x


## The rudder, hung by its pin on her stern post below the propellers, raked to follow the line of her stern.
func _draw_rudder(n: Node2D, y: float) -> void:
	var tex: Texture2D = part_picture("rudder_hung")
	var i: int = 1
	while i < keel.size() - 2 and keel[i].y < y:
		i += 1
	var along: Vector2 = (keel[i + 1] - keel[i - 1]).normalized()
	var out: Vector2 = -along.orthogonal()
	n.draw_set_transform(keel[i] + out * 7.0, Vector2.DOWN.angle_to(along), Vector2.ONE)
	n.draw_texture(tex, -tex.get_size() * RUDDER_PIN)
	n.draw_set_transform(Vector2.ZERO)


func _draw_top(n: Node2D, from: int, to: int, line: int, a: float, b: float) -> void:
	var y: float = line * CELL.y - DECK_UP
	var wide: float = b - a
	if line == 0:
		_draw_main_deck(n)
	else:
		_draw_roof(n, a, y, wide)
	for col: int in range(from, to + 1):
		if ship.top(col) == line and ship.parts.has(col):
			draw_part(n, ship.parts[col], col, line)


## How much of her deck's depth shows at x: all of it over her rooms, narrowing to nothing at the bow and stern.
func deck_depth(x: float) -> float:
	if x < left:
		return 1.0 - pow(clampf((left - x) / STERN, 0.0, 1.0), 3.0)
	if x > right:
		return 1.0 - pow(clampf((x - right) / bow_length(), 0.0, 1.0), 3.0)
	return 1.0


## Her main deck and its far rail, laid in thin slices so they rise with her sheer and close in to meet at her stem
## and stern post, the way her near side does.
func _draw_main_deck(n: Node2D) -> void:
	var rail: Texture2D = classed("far_rail", "plating")
	var deck: Texture2D = part_picture("deck")
	var x: float = left - STERN + 8.0
	var end: float = right + bow_length() - 10.0
	while x < end:
		# Finer slices where she curves steeply, so the rail's top stays one unbroken line.
		var slice: float = 4.0 if deck_depth(x) > 0.97 else 1.0
		var w: float = minf(slice, end - x) + 0.6
		var mid: float = x + slice * 0.5
		var t: float = deck_depth(mid)
		var far: float = sheer(mid) - DECK_UP * t
		var u: float = x - left + 118.0
		n.draw_texture_rect_region(rail, Rect2(x, far - 60.0 * t, w, 78.0 * maxf(t, 0.5)), Rect2(u, 0, slice, 78))
		n.draw_texture_rect_region(deck, Rect2(x, far, w, DECK_UP * t), Rect2(u, 0, slice, DECK_UP), Color(0.93, 0.88, 0.86))
		x += slice


func _draw_roof(n: Node2D, a: float, y: float, wide: float) -> void:
	n.draw_texture_rect_region(classed("far_rail", "plating"), Rect2(a, y - 60.0, wide, 78), Rect2(0, 0, wide, 78))
	n.draw_texture_rect_region(part_picture("deck"), Rect2(a, y, wide, DECK_UP), Rect2(0, 0, wide, DECK_UP), Color(0.93, 0.88, 0.86))
	n.draw_rect(Rect2(a, y, 4, DECK_UP), DARK)
	n.draw_rect(Rect2(a + wide - 4.0, y, 4, DECK_UP), DARK)


static func draw_part(n: Node2D, kind: String, col: int, line: int, tint := Color.WHITE) -> void:
	var tex: Texture2D = part_picture(kind)
	var foot := Vector2((col + 0.5) * CELL.x, line * CELL.y - STAND)
	if tint == Color.WHITE:
		n.draw_set_transform(foot + Vector2(4, -3), 0.0, Vector2(1.0, 0.16))
		n.draw_circle(Vector2.ZERO, minf(tex.get_width() * 0.5, 98.0), Color(0.16, 0.08, 0.13, 0.42))
		n.draw_set_transform(Vector2.ZERO)
	n.draw_texture(tex, foot - Vector2(tex.get_width() * 0.5, tex.get_height()), tint)


## Planks laid parallel to the deck's edge, in light at the top and in shade under the turn of the hull.
func _hull() -> void:
	const COLS := 121
	var shades: Array[Color] = [Color(1.0, 0.97, 0.93), Color(1.0, 0.96, 0.92), Color(0.95, 0.91, 0.89), Color(0.89, 0.85, 0.85),
		Color(0.81, 0.76, 0.79), Color(0.71, 0.64, 0.70), Color(0.58, 0.50, 0.59)]
	var rows: int = shades.size()
	var xs: Array[float] = []
	for i: int in COLS:
		xs.append(lerpf(keel[0].x, keel[-1].x, i / float(COLS - 1)))
	var at := PackedVector2Array()
	var uv := PackedVector2Array()
	var tint := PackedColorArray()
	var ix := PackedInt32Array()
	for x: float in xs:
		var a: float = sheer(x)
		var b: float = maxf(a, keel_y(x))
		for r: int in rows:
			var f: float = r / float(rows - 1)
			var y: float = lerpf(a, b, f)
			at.append(Vector2(x, y))
			# Every plank runs parallel to the deck's edge, so they meet the keel and stop, as on a real hull.
			uv.append(Vector2((x + 300.0) / 1169.0, (y - a + 20.0) / 512.0))
			tint.append(shades[r])
	for i: int in COLS - 1:
		for r: int in rows - 1:
			var k: int = i * rows + r
			ix.append_array([k, k + 1, k + rows, k + 1, k + rows + 1, k + rows])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = tint
	arrays[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance2D.new()
	mi.mesh = mesh
	mi.texture = classed("planks", "plating")
	mi.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_add(mi)
	_layer(_draw_plates)
	# Two timbers along her side, parallel to the deck's edge like the planks, each running out where it meets the keel.
	var middle: float = keel_y((left + right) * 0.5)
	for f: float in [0.36, 0.7]:
		var pts := PackedVector2Array()
		for i: int in range(0, COLS, 2):
			var y: float = sheer(xs[i]) + middle * f
			var b: float = keel_y(xs[i]) - 6.0
			if y < b:
				pts.append(Vector2(xs[i], y))
			elif not pts.is_empty() and pts[-1].y < keel_y(pts[-1].x) - 7.0:
				pts.append(Vector2(xs[i], b))
		if pts.size() > 1:
			_strip(pts, 15.0, Color(0.84, 0.76, 0.76))


## Iron patches, wherever there's bare planking big enough. The same layout always gets the same ones.
func _draw_plates(n: Node2D) -> void:
	if ruin > 0:
		_draw_holes(n)
		return
	var tex: Texture2D = classed("plate", "plating")
	var spots: Array[Vector3] = [Vector3(left - 66.0, 92.0, -0.05), Vector3(right + 74.0, 84.0, 0.07)]
	for y: int in range(1, Design.DEEPEST + 1):
		for col: int in range(ship.first(), ship.last() + 1):
			if not ship.rooms.has(Vector2i(col, y)) and posmod(col * 7 + y * 5, 3) == 0:
				spots.append(Vector3((col + 0.5) * CELL.x, (y + 0.45) * CELL.y, 0.04 * (posmod(col, 3) - 1)))
	for s: Vector3 in spots:
		if minf(keel_y(s.x - 52.0), keel_y(s.x + 52.0)) > s.y + 56.0:
			n.draw_set_transform(Vector2(s.x, s.y), s.z, Vector2.ONE)
			n.draw_texture(tex, -tex.get_size() * 0.5)
	n.draw_set_transform(Vector2.ZERO)



## The rooms, in one frame of timber: each beam and post is drawn once, however many rooms share it.
func _draw_rooms(n: Node2D) -> void:
	var posts: Dictionary[Vector2i, bool] = {}
	var beams: Dictionary[Vector2i, bool] = {}
	var bolts: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in ship.rooms:
		var seen := Rect2(10, 20, 200, 174)
		var into := Rect2(Vector2(c) * CELL + seen.position, seen.size)
		if c == whole and cut_out:
			n.draw_texture_rect_region(picture("rooms/empty"), into, seen)
		elif c == whole:
			# Brighter than the rest of her, so you can see from outside that it's worth going down for.
			n.draw_texture_rect_region(picture("rooms/" + ship.rooms[c]), into, seen, Color(1.3, 1.26, 1.1))
		else:
			n.draw_texture_rect_region(picture("rooms/" + ship.rooms[c] + ("_damaged" if ruin > 0 else "")), into, seen)
		posts[c] = true
		posts[c + Vector2i.RIGHT] = true
		beams[c] = true
		beams[c + Vector2i.DOWN] = true
		for k: Vector2i in [c, c + Vector2i.RIGHT, c + Vector2i.DOWN, c + Vector2i.ONE]:
			bolts[k] = true
	var wood: Texture2D = part_picture("beam")
	for k: Vector2i in posts:
		n.draw_set_transform(Vector2(k) * CELL + Vector2(13, 0), PI * 0.5, Vector2.ONE)
		n.draw_texture_rect_region(wood, Rect2(0, 0, CELL.y, 26), Rect2(posmod(k.x * 97 + k.y * 61, 300), 0, CELL.y, 36))
	n.draw_set_transform(Vector2.ZERO)
	for k: Vector2i in beams:
		var r := Rect2(Vector2(k) * CELL + Vector2(-13, -9), Vector2(CELL.x + 26.0, 38))
		n.draw_texture_rect_region(wood, r, Rect2(posmod(k.x * 131 + k.y * 83, 280), 0, r.size.x, 36))
	for k: Vector2i in bolts:
		n.draw_texture_rect(part_picture("bolt"), Rect2(Vector2(k) * CELL + Vector2(-17, -7), Vector2(34, 34)), false)
	if not is_nan(way_down):
		n.draw_texture(part_picture("ladder"), Vector2(way_down - part_picture("ladder").get_width() * 0.5, -12))
	if ruin > 0:
		return
	for c: Vector2i in ship.ladders():
		n.draw_texture(part_picture("ladder"), Vector2(c) * CELL + Vector2(158, -12))


## The keel, the deck's edge and the edge of every roof.
func _rails() -> void:
	_strip(keel, 26.0, Color(0.86, 0.78, 0.76))
	var pts := PackedVector2Array()
	for i: int in 81:
		var x: float = lerpf(left - STERN - 4.0, right + bow_length() + 8.0, i / 80.0)
		pts.append(Vector2(x, sheer(x) - 5.0))
	_strip(pts, 26.0)
	for col: int in range(ship.first(), ship.last() + 1):
		var y: float = ship.top(col) * CELL.y - 6.0
		if y < -10.0:
			_strip(PackedVector2Array([Vector2(col * CELL.x - 18.0, y), Vector2((col + 1) * CELL.x + 18.0, y)]), 24.0)


# --- What's different about a wreck ---

## Holes stove in her planking, wherever there's enough of it, and a few of the iron patches that held.
func _draw_holes(n: Node2D) -> void:
	var kinds: Array[String] = ["hole_wide", "hole_tall", "hole_boards", "plate"]
	var spots: Array[Vector2] = [Vector2(left - 62.0, 84.0), Vector2(right + 88.0, 76.0)]
	for y: int in range(1, Design.DEEPEST + 1):
		for col: int in range(ship.first() - 1, ship.last() + 2):
			if not ship.rooms.has(Vector2i(col, y)):
				spots.append(Vector2((col + 0.5) * CELL.x, (y + 0.42) * CELL.y))
	for i: int in spots.size():
		var tex: Texture2D = part_picture(kinds[(ruin + i * 3) % kinds.size()])
		var s: Vector2 = spots[i]
		# A wide one won't fit in her ends, so try a narrower.
		for other: String in ["hole_tall", "hole_boards", "plate"]:
			if _fits(s, tex.get_size()):
				break
			tex = part_picture(other)
		if _fits(s, tex.get_size()):
			n.draw_texture(tex, s - tex.get_size() * 0.5)


func _fits(mid: Vector2, wide: Vector2) -> bool:
	for side: float in [-0.5, 0.5]:
		var x: float = mid.x + wide.x * side
		if x < keel[0].x or x > keel[-1].x or keel_y(x) < mid.y + wide.y * 0.5 + 10.0 or sheer(x) > mid.y - wide.y * 0.5 - 12.0:
			return false
	return true


## Her mast, snapped, or her balloon in a heap, on her open deck. They stand behind whatever's been left there.
func _draw_fallen(n: Node2D) -> void:
	var open: Array[int] = []
	for col: int in range(ship.first(), ship.last() + 1):
		if ship.top(col) == 0:
			open.append(col)
	if open.is_empty():
		return
	var a: int = ruin % open.size()
	var mast: Texture2D = part_picture("wreck_mast")
	var bag: Texture2D = part_picture("wreck_balloon")
	if ruin % 3 != 0:
		n.draw_texture(mast, Vector2((open[a] + 0.5) * CELL.x - 40.0, -STAND - 16.0 - mast.get_height()))
	if ruin % 3 != 1:
		var b: int = open[(a + maxi(1, open.size() / 2)) % open.size()]
		n.draw_texture(bag, Vector2((b + 0.5) * CELL.x - bag.get_width() * 0.5, -STAND - 8.0 - bag.get_height()))


## In front: broken rail here and there, and what hangs over her side.
func _draw_wreckage(n: Node2D) -> void:
	if not is_nan(way_down):
		# The ladder's head stands up through her deck, so you can see there's a way below.
		var ladder: Texture2D = part_picture("ladder")
		n.draw_texture_rect_region(ladder, Rect2(way_down - ladder.get_width() * 0.5, -STAND - 62.0, ladder.get_width(), 80.0), Rect2(0, 0, ladder.get_width(), 80.0), Color(1.2, 1.18, 1.08))
	var rail: Texture2D = part_picture("wreck_rail")
	for col: int in range(ship.first(), ship.last() + 1):
		if (ruin + col * 5) % 3 != 0:
			n.draw_texture(rail, Vector2((col + 0.5) * CELL.x - rail.get_width() * 0.5, ship.top(col) * CELL.y - 4.0 - rail.get_height()))
	var hung: Array[String] = ["wreck_ropes", "wreck_cloth"]
	for i: int in 3:
		var x: float = lerpf(left - 70.0, right + 60.0, fposmod(ruin * 0.37 + i * 0.41, 1.0))
		n.draw_texture(part_picture(hung[(ruin + i) % 2]), Vector2(x - 40.0, sheer(x) + 2.0))


## The near rope, along open deck and every roof, then the balloons.
func _draw_front(n: Node2D) -> void:
	# A brass collar where each propeller's shaft goes in through her stern.
	for p: Vector2 in propellers_at():
		n.draw_set_transform(p + Vector2(3.0, 0.0), 0.0, Vector2(0.5, 1.0))
		n.draw_circle(Vector2.ZERO, 15.0, DARK)
		n.draw_circle(Vector2.ZERO, 12.0, BRASS)
		n.draw_circle(Vector2.ZERO, 6.0, BRASS.darkened(0.45))
	n.draw_set_transform(Vector2.ZERO)
	var rope: Texture2D = classed("fence", "plating")
	for col: int in range(ship.first(), ship.last() + 1):
		n.draw_texture_rect_region(rope, Rect2(col * CELL.x, ship.top(col) * CELL.y - 72.0, CELL.x, 66), Rect2(0, 0, 228, 66))
	if ship.top(ship.first()) == 0:
		n.draw_texture_rect_region(rope, Rect2(left - 110.0, -76, 110, 66), Rect2(0, 0, 114, 66))
	if ship.top(ship.last()) == 0:
		# Right up to the bow gate's post.
		n.draw_texture_rect_region(rope, Rect2(right, -78, 118, 66), Rect2(0, 0, 118, 66))
	for b: Dictionary in ship.balloons:
		_draw_balloon(n, b)


## Where a balloon hangs: clear of whatever stands highest under it.
func balloon_rect(size: String, at: float) -> Rect2:
	var tex: Texture2D = part_picture("balloon_" + size)
	var half: float = tex.get_width() / CELL.x * 0.5
	var line: int = 0
	for col: int in range(ship.first(), ship.last() + 1):
		if col + 1 > at - half and col < at + half:
			line = mini(line, ship.top(col))
	var under: float = line * CELL.y - 345.0
	return Rect2(at * CELL.x - tex.get_width() * 0.54, under - tex.get_height(), tex.get_width(), tex.get_height())


func _draw_balloon(n: Node2D, b: Dictionary) -> void:
	var r: Rect2 = balloon_rect(b["size"], b["at"])
	var mid: float = r.position.x + r.size.x * 0.54
	for f: Vector2 in [Vector2(0.26, 0.80), Vector2(0.40, 0.89), Vector2(0.69, 0.89), Vector2(0.82, 0.80)]:
		var from: Vector2 = r.position + r.size * f
		var x: float = clampf(mid + (from.x - mid) * 0.86, left - 90.0, right + 70.0)
		var col: int = clampi(floori(x / CELL.x), ship.first(), ship.last())
		var to := Vector2(x, ship.top(col) * CELL.y - 10.0)
		n.draw_line(from, to, Color("3a2226"), 7.0, true)
		n.draw_line(from, to, Color("8a6444"), 3.5, true)
	_draw_hose(n, Vector2(r.position.x + r.size.x * 0.5685, r.end.y - 3.0))
	n.draw_texture(classed("balloon_" + String(b["size"]), "balloon"), r.position)
	# Her burner hangs under it on its chains, a part of its own: a better one is a different painting.
	var burner: Texture2D = classed("burner", "burner")
	var across: Vector2 = burner.get_size() * r.size.x / part_picture("balloon_large").get_width()
	n.draw_texture_rect(burner, Rect2(r.position.x + r.size.x * 0.5685 - across.x * 0.5, r.end.y - across.y, across.x, across.y), false)


## A copper hose to a burner from the nearest heat tank.
func _draw_hose(n: Node2D, burner: Vector2) -> void:
	var pts: PackedVector2Array = _hose(burner)
	if pts.is_empty():
		return
	var lit := PackedVector2Array()
	for p: Vector2 in pts:
		lit.append(p + Vector2(-2, -3))
	n.draw_polyline(pts, Color("3a1c20"), 21.0, true)
	n.draw_polyline(pts, Color("8f4a2c"), 15.0, true)
	n.draw_polyline(lit, Color("c9733f"), 6.0, true)
	for i: int in range(1, 32):
		var across: Vector2 = (pts[i + 1] - pts[i - 1]).normalized().orthogonal() * 8.0
		n.draw_line(pts[i] - across, pts[i] + across, Color("5f2c22"), 3.0)


## Where the first balloon's hose runs.
func hose_curve() -> PackedVector2Array:
	if ship.balloons.is_empty():
		return PackedVector2Array()
	var r: Rect2 = balloon_rect(ship.balloons[0]["size"], ship.balloons[0]["at"])
	return _hose(Vector2(r.position.x + r.size.x * 0.5685, r.end.y - 3.0))


func _hose(burner: Vector2) -> PackedVector2Array:
	var best: int = Design.NOWHERE.x
	for col: int in ship.parts:
		if ship.parts[col] == "tank" and (best == Design.NOWHERE.x or absf((col + 0.5) * CELL.x - burner.x) < absf((best + 0.5) * CELL.x - burner.x)):
			best = col
	var pts := PackedVector2Array()
	if best == Design.NOWHERE.x:
		return pts
	var from := Vector2((best + 0.5) * CELL.x, ship.top(best) * CELL.y - STAND - 258.0)
	for i: int in 33:
		pts.append(from.bezier_interpolate(from + Vector2(0, -80), burner + Vector2((from.x - burner.x) * 0.35, 120), burner, i / 32.0))
	return pts


## Everything she covers, for fitting her on the screen.
func bounds() -> Rect2:
	var r := Rect2(left - STERN - 100.0, -160.0, right - left + STERN + bow_length() + 130.0, deep + 260.0)
	for col: int in range(ship.first(), ship.last() + 1):
		r = r.expand(Vector2(col * CELL.x, ship.top(col) * CELL.y - 300.0))
	for b: Dictionary in ship.balloons:
		r = r.merge(balloon_rect(b["size"], b["at"]))
	return r
