extends RigidBody2D
## A crate of everyday things. It holds its place, trembles, breaks loose and slides.

const T := preload("res://tuning.gd")
const Stores := preload("res://stores.gd")
const Art := preload("res://art.gd")
const World := preload("res://world.gd")
const Ship := preload("res://ship.gd")

signal thumped(crate: RigidBody2D, strength: float)
signal broke_loose(crate: RigidBody2D)

## The everyday cargo comes first. The rest is salvage from the wreck, which the ship isn't balanced for.
## PARCEL is a patron's sealed crate and SHIP_PLANS the plans for a bigger ship: both are kept whole, never unpacked.
## MODULE is a room off a wreck (modules.gd). Bolted to the wreck it's the room itself. Cut free it's packed in a crate,
## and only a shipyard can unpack it.
enum Kind { APPLES, BOTTLES, FISH, PUMPKIN, JUNK, PLANS, BOILER, TANK, PROPELLER, PLATES, FINDS, PARCEL, SHIP_PLANS, MODULE, ORE, CRYSTAL }

const NAMES: Array[String] = ["apples", "bottles", "fish", "pumpkin", "junk", "plans", "boiler", "tank", "propeller", "plates", "finds", "parcel", "ship_plans", "module", "ore", "crystal"]
const SIZES: Array[Vector2] = [
	Vector2(50, 46), Vector2(40, 42), Vector2(58, 40), Vector2(52, 52), Vector2(54, 46), Vector2(46, 40),
	Vector2(84, 90), Vector2(88, 94), Vector2(70, 70), Vector2(76, 60), Vector2(64, 52), Vector2(56, 48), Vector2(80, 46), Vector2(88, 80),
	Vector2(56, 53), Vector2(50, 56),
]
## What's in each crate from the wreck.
const INSIDE: Dictionary[Kind, Dictionary] = {
	Kind.JUNK: {"scrap": T.JUNK_SCRAP}, Kind.PLANS: {"plans": 1, "scrap": T.PLANS_SCRAP}, Kind.BOILER: {"boiler": 1},
	Kind.TANK: {"tank": 1}, Kind.PROPELLER: {"propeller": 1}, Kind.PLATES: {"plates": 1},
	# A strongbox. What it holds depends on the wreck, so the game adds it when the box is opened.
	Kind.FINDS: {},
	# Kept whole: what's inside isn't yours to open.
	Kind.PARCEL: {}, Kind.SHIP_PLANS: {}, Kind.MODULE: {},
	# Off the islands: a lump of iron ore the yard takes as scrap, and amber crystals the chandler buys.
	Kind.ORE: {"scrap": 6}, Kind.CRYSTAL: {"crystal": 2},
}
## How much of the hold each takes up while it's still shut, counted in crates. The big ones take two.
const SPACE: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0, 0.5, 2.0, 2.0, 1.0, 1.0, 1.0, 1.0, 1.0, 2.0, 1.0, 1.0]
## The things off an island are drawn as themselves, not in a crate.
const LUMPS: Dictionary[Kind, String] = {Kind.ORE: "res://pictures/things/ore.png", Kind.CRYSTAL: "res://pictures/things/crystal.png"}
static var _lumps: Dictionary = {}
## Everything solid, the player and the boiler, but not the grating over the hold's hatch.
const MASK := 1 | 2 | 4 | 8 | 16
## Seconds of trembling before each one gives way. Different, so they go one after another.
const HOLDS_FOR: Array[float] = [9.0, 11.0, 14.0, 12.0, 13.0, 12.5, 15.0, 15.0, 15.0, 15.0, 15.0, 14.0, 14.0, 15.0, 15.0, 15.0]
const WOOD: Array[Color] = [
	Color("a8713f"), Color("7d8a6b"),
	Color("6d8794"), Color("8f6a3c"), Color("5c7a72"), Color("5b6f8f"), Color("6e6258"), Color("6e6258"), Color("7a6a4a"), Color("5a606e"), Color("4a5f86"), Color("8a5a3a"), Color("6a7f9a"), Color("7a6a5a"),
	Color("5a5a62"), Color("c89a6a"),
]

var kind: Kind = Kind.APPLES
## What a kept-whole crate is for: "job:<key>" for a patron's crate, "ship:<mark>" for ship plans, else "".
var tag: String = "":
	set(to):
		tag = to
		_pack()
var size: Vector2 = Vector2(50, 50)
var loose: bool = false
var tied: bool = false
var lost: bool = false
var over_edge: bool = false
var held: bool = false
## On the winch's hook.
var hung: bool = false
## Where it started, which the ship's already balanced for. Salvage isn't, so it's all extra weight.
var trim_x: float = 0.0
## What's inside. It goes into the stores when the crate's opened, and then the crate's gone.
var contents: Dictionary[String, int] = {}
## Money in a cache's strongbox, paid out when it's opened. Money isn't one of the stores, so it's kept apart.
var crowns: int = 0
var unpacked: bool = false
## Being carried. It isn't solid then, and goes wherever the player's hands are.
var carried: bool = false
## You're using it: carrying it, or its menu's open. It has teal corners then.
var in_use: bool = false
## Metal corners on a crate you're using. Off keeps the screen clear.
static var frames: bool = false
## How big crates are on this ship, so they match her painting. 1 is their size on the Pneuma Horizon.
static var SCALE := 1.0


static func size_of(what: int) -> Vector2:
	return SIZES[what] * SCALE
## How big the crate is that a cut room's packed in.
const PACKED := Vector2(66, 62)


## The same, when it may be a packed room.
static func size_for(what: int, t: String) -> Vector2:
	return (PACKED if what == Kind.MODULE and is_packed(t) else SIZES[what]) * SCALE


## Whether a tag is a room that's been cut free, so it's packed in a crate.
static func is_packed(t: String) -> bool:
	const Modules := preload("res://modules.gd")
	var m: Array = Modules.from_tag(t)
	return not m.is_empty() and not t.begins_with("fixed-") and not Modules.is_fitting(m[0])


## A cut room goes into its crate: smaller than the room, and as heavy. It keeps its feet where they were.
func _pack() -> void:
	if kind != Kind.MODULE or not is_packed(tag):
		return
	const Modules := preload("res://modules.gd")
	var m: Array = Modules.from_tag(tag)
	mass = T.EMPTY_CRATE + Modules.weight_of(m[0], m[1])
	var to: Vector2 = PACKED * SCALE
	position.y += (size.y - to.y) * 0.5
	size = to
	if _box != null:
		_box.size = to
	queue_redraw()


## How close it is to giving way, from 0 to 1.
var strain: float = 0.0
var supported: bool = false
## Counts down after the player bumps it. A bump from the player never sets a crate off.
var bumped: float = 0.0
var on_deck: bool = false
var floor_y: float = 0.0
var rings: PackedVector2Array = PackedVector2Array()
var tie_flash: float = 0.0
var lean_abs: float = 0.0
var art_time: float = 0.0

var _still: float = 0.0
var _box: RectangleShape2D = null
## How it was moving just before the latest knock.
var before_hit: Vector2 = Vector2.ZERO

var _last_v: Vector2 = Vector2.ZERO
var _gravity: Vector2 = Vector2.DOWN
var _thump_wait: float = 0.3
var _mat: PhysicsMaterial = PhysicsMaterial.new()


func setup(new_kind: Kind, feet: Vector2) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	kind = new_kind
	size = size_of(kind)
	position = feet - Vector2(0, size.y * 0.5)
	if is_salvage():
		fill(INSIDE[kind])
	else:
		contents.assign(Stores.goods_in(kind))
		mass = T.CARGO_CRATE_WEIGHTS[kind]
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 10
	trim_x = feet.x
	collision_layer = 4
	collision_mask = MASK
	_mat.friction = T.GRIP_HOLDING
	_mat.bounce = T.CRATE_BOUNCE
	physics_material_override = _mat
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = size
	_box = rect
	shape.shape = rect
	add_child(shape)
	z_index = 4


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	supported = false
	on_deck = false
	for i: int in state.get_contact_count():
		var body: CollisionObject2D = state.get_contact_collider_object(i) as CollisionObject2D
		if body != null and body.collision_layer == 8:
			bumped = 0.4
		if state.get_contact_local_normal(i).y < -0.7:
			supported = true
			if state.get_contact_collider_object(i) is StaticBody2D:
				on_deck = true
				floor_y = state.get_contact_local_position(i).y


func step(dt: float, gravity: Vector2) -> void:
	_gravity = gravity
	_thump_wait = maxf(0.0, _thump_wait - dt)
	bumped = maxf(0.0, bumped - dt)
	lean_abs = absf(rad_to_deg(atan2(gravity.x, gravity.y)))
	if tied or carried or gone():
		strain = 0.0
		_last_v = Vector2.ZERO
		before_hit = Vector2.ZERO
		return
	if hung:
		# The rope holds it up, so knocks and slopes don't count.
		strain = 0.0
		before_hit = _last_v
		if (linear_velocity - _last_v).length() > 90.0 and _thump_wait <= 0.0:
			_thump_wait = 0.2
			thumped.emit(self, 0.2)
		_last_v = linear_velocity
		return
	var speed: float = linear_velocity.length()
	var extra: float = lean_abs - T.SLIP_ANGLE
	if never_slides():
		extra = -1.0
	if not loose:
		if extra > 0.0:
			strain += dt * (1.0 + extra * T.SLIP_HURRY) / HOLDS_FOR[kind]
		else:
			strain = maxf(0.0, strain - dt)
		if strain >= 1.0 or (absf(linear_velocity.x) > T.KNOCK_LOOSE and bumped <= 0.0):
			break_free()
	else:
		_still = _still + dt if speed < T.REGRIP_SPEED else 0.0
		if _still > T.REGRIP_TIME and extra < -1.0 and not held:
			loose = false
			strain = 0.0
			_mat.friction = T.GRIP_HOLDING
		elif supported:
			linear_velocity.x *= exp(-T.SLIDE_DRAG * dt)
	# A sudden change in speed that gravity can't explain is a knock.
	var knock: float = (linear_velocity - _last_v - gravity * T.GRAVITY * dt).length()
	before_hit = _last_v
	_last_v = linear_velocity
	if knock > 70.0 and _thump_wait <= 0.0:
		_thump_wait = 0.11
		thumped.emit(self, clampf(knock * sqrt(mass) / 650.0, 0.08, 1.0))


func is_salvage() -> bool:
	return kind >= Kind.JUNK


## Salvage weighs what's inside it, plus the crate.
func fill(things: Dictionary) -> void:
	contents.assign(things)
	mass = T.EMPTY_CRATE + Stores.weight_of(things)


## What the crate's called, with what's inside it, for the prompt and the inventory screen: "Crate of apples (6)".
func describe() -> String:
	if kind == Kind.BOILER:
		return "Boiler crate"
	if kind == Kind.FINDS:
		return "Strongbox"
	if kind == Kind.PARCEL:
		return "Sealed crate"
	if kind == Kind.SHIP_PLANS:
		return "Ship plans"
	if kind == Kind.ORE:
		return "Lump of iron ore (%d scrap)" % contents.get("scrap", 0)
	if kind == Kind.CRYSTAL:
		return "Amber crystals (%d)" % contents.get("crystal", 0)
	if kind == Kind.MODULE:
		var m: Array = preload("res://modules.gd").from_tag(tag)
		if m.is_empty():
			return "A room"
		return ("Crated %s" % preload("res://modules.gd").named(m[0], m[1])) if is_packed(tag) else preload("res://modules.gd").words(m[0], m[1])
	if kind > Kind.BOILER:
		return "%s crate" % World.UPGRADES[NAMES[kind]]["name"]
	if not is_salvage():
		return "Crate of %s (%d)" % [NAMES[kind], contents.get(NAMES[kind], 0)]
	return "Crate of %s (%s)" % [NAMES[kind], ", ".join(inside_words())]


## What's inside, such as ["4 scrap"] or ["plans", "2 scrap"].
func inside_words() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for k: String in Stores.KINDS:
		var n: int = contents.get(k, 0)
		if n == 1 and (k in ["plans", "boiler", "pumpkin"] or World.UPGRADES.has(k)):
			out.append(STORE_WORDS[k])
		elif n > 0:
			out.append("%d %s" % [n, STORE_WORDS[k]])
	return out


## What each thing in the stores is called in a list, such as "+4 scrap" or "6 apples".
const STORE_WORDS: Dictionary[String, String] = {
	"scrap": "scrap", "pipe": "pipe", "part": "repair parts", "boiler": "the boiler", "plans": "plans",
	"drawing": "ship drawings", "sample": "air samples", "instrument": "instruments",
	"apples": "apples", "fish": "fish", "pumpkin": "pumpkin", "bottles": "bottles", "crystal": "crystals", "fire_ice": "fire ice", "diamond": "diamonds",
	"tank": "the bigger tank", "propeller": "the brass propeller", "plates": "the hull plates"}


## A small picture of something in the stores. The everyday cargo uses the picture on its crate.
static func lump(what: int) -> Texture2D:
	if not _lumps.has(what):
		_lumps[what] = load(LUMPS[what]) if ResourceLoader.exists(LUMPS[what]) else null
	return _lumps[what]


static func draw_thing(ci: CanvasItem, what: String, at: Vector2, s: float) -> void:
	if what == "fire_ice":
		ci.draw_texture_rect(preload("res://pictures/things/fire_ice.png"), Rect2(at - Vector2(17, 13) * s, Vector2(34, 24) * s), false)
		return
	if what == "diamond":
		ci.draw_texture_rect(preload("res://pictures/things/diamond.png"), Rect2(at - Vector2(18, 13) * s, Vector2(36, 25.7) * s), false)
		return
	if what == "crystal":
		var pic: Texture2D = lump(Kind.CRYSTAL)
		if pic != null:
			ci.draw_texture_rect(pic, Rect2(at - Vector2(14, 16) * s, Vector2(28, 32) * s), false)
		return
	var i: int = Stores.GOODS.find(what)
	if i >= 0:
		draw_symbol(ci, i, at, 15.0 * s)
	else:
		Art.draw_thing(ci, what, at, s)


## Lost overboard, or opened. Either way, it isn't a crate on the ship any more.
## The boiler's crate is too heavy to slide, so it can never be lost. You need what's inside it.
func never_slides() -> bool:
	return kind >= Kind.BOILER


func gone() -> bool:
	return lost or unpacked


## Picked up. It isn't solid until it's put down again.
func pick_up() -> void:
	carried = true
	held = false
	tied = false
	rings = PackedVector2Array()
	loose = false
	strain = 0.0
	collision_layer = 0
	collision_mask = 0
	set_deferred("freeze", true)


## Put down with its bottom edge here. It holds its place there.
func put_down(feet: Vector2) -> void:
	carried = false
	position = feet - Vector2(0, size.y * 0.5)
	rotation = 0.0
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	loose = false
	strain = 0.0
	_last_v = Vector2.ZERO
	_mat.friction = T.GRIP_HOLDING
	collision_layer = 4
	collision_mask = MASK
	set_deferred("freeze", false)
	reset_physics_interpolation()


## Let go of with its middle here, in the ship's frame. It isn't placed anywhere: it falls, and lands wherever it lands.
## It starts a little higher if it would begin inside something solid, so it never pops out sideways.
func drop(middle: Vector2, push: Vector2 = Vector2.ZERO) -> void:
	carried = false
	position = clear_spot(middle)
	rotation = 0.0
	linear_velocity = push
	angular_velocity = 0.0
	loose = false
	strain = 0.0
	_last_v = push
	_still = 0.0
	_mat.friction = T.GRIP_HOLDING
	collision_layer = 4
	collision_mask = MASK
	set_deferred("freeze", false)
	reset_physics_interpolation()


## The nearest place to "want" (its middle, in the ship's frame) where this crate isn't inside anything solid: a
## little higher, or a little to the side. If there's nowhere, it's "want", and the physics sorts it out.
func clear_spot(want: Vector2) -> Vector2:
	var parent: Node2D = get_parent() as Node2D
	if parent == null or not is_inside_tree():
		return want
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = size - Vector2(2, 2)
	var q: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	q.shape = rect
	# Crates can start beside the player: the player just gets nudged.
	q.collision_mask = MASK & ~8
	q.exclude = [get_rid()]
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	for side: float in [0.0, -8.0, 8.0, -16.0, 16.0, -28.0, 28.0]:
		for lift: float in [0.0, 6.0, 12.0, 24.0, 40.0, 60.0, 80.0]:
			var p: Vector2 = want + Vector2(side, -lift)
			q.transform = parent.global_transform * Transform2D(0.0, p)
			if space.intersect_shape(q, 1).is_empty():
				return p
	return want


## Opened. What was inside is in the stores now, and the crate's gone.
func unpack() -> void:
	unpacked = true
	carried = false
	held = false
	visible = false
	collision_layer = 0
	collision_mask = 0
	set_deferred("freeze", true)


func set_hung(on: bool) -> void:
	hung = on
	angular_damp = 4.0 if on else 0.0
	loose = true
	_still = 0.0
	_mat.friction = T.GRIP_SLIDING if on else T.GRIP_HOLDING
	if not on:
		# It settles where you put it, instead of sliding straight off.
		loose = false
		strain = 0.0


## Where the hook goes.
func top() -> Vector2:
	return position + Vector2(0, -size.y * 0.5).rotated(rotation)


func break_free() -> void:
	if loose or never_slides():
		return
	loose = true
	_still = 0.0
	strain = 1.0
	_mat.friction = T.GRIP_SLIDING
	broke_loose.emit(self)


## Ropes it to the rings in your ship's deck. There are none anywhere else, so off her it just stands where it is.
func tie() -> void:
	if not Ship.on_her(position):
		return
	tied = true
	held = false
	loose = false
	strain = 0.0
	linear_velocity = Vector2.ZERO
	angular_velocity = 0.0
	tie_flash = 0.5
	place_rings()
	set_deferred("freeze", true)


## The rings are in the floor either side of it, and never past the end of the deck or through the wall of a room.
func place_rings() -> void:
	var half: float = 0.0
	for c: Vector2 in corners():
		half = maxf(half, absf((c - position).x))
	var bottom: float = position.y + size.y * 0.5
	var ends: Vector2 = Vector2(Ship.DECK_LEFT, Ship.DECK_RIGHT)
	if bottom > 50.0:
		ends = preload("res://marks/built.gd").span_at(Vector2(position.x, bottom)) if Ship.BUILT != null else Vector2(Ship.HOLD.position.x, Ship.HOLD.end.x)
	rings = PackedVector2Array([Vector2(maxf(position.x - half - 17.0, ends.x + 6.0), bottom), Vector2(minf(position.x + half + 17.0, ends.y - 6.0), bottom)])


func untie() -> void:
	tied = false
	rings = PackedVector2Array()
	_mat.friction = T.GRIP_HOLDING
	loose = false
	strain = 0.0
	_still = 0.0
	set_deferred("freeze", false)


func corners() -> PackedVector2Array:
	var h: Vector2 = size * 0.5
	var out: PackedVector2Array = PackedVector2Array()
	for c: Vector2 in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]:
		out.append(position + c.rotated(rotation))
	return out


## Closest point on the crate to somewhere else.
func closest(p: Vector2) -> Vector2:
	var l: Vector2 = (p - position).rotated(-rotation)
	l = l.clamp(-size * 0.5, size * 0.5)
	return position + l.rotated(rotation)


func trembling() -> bool:
	return not loose and not tied and not gone() and not carried and strain > 0.02


func _process(dt: float) -> void:
	art_time += dt
	tie_flash = maxf(0.0, tie_flash - dt)
	queue_redraw()


func _draw() -> void:
	var shake: Vector2 = Vector2.ZERO
	var rock: float = 0.0
	if trembling():
		var a: float = 0.3 + 0.7 * strain
		shake = Vector2(sin(art_time * 61.0 + float(kind)), 0.0) * a * 1.8
		rock = sin(art_time * 47.0 + float(kind) * 2.0) * a * 0.035
	draw_box(self, kind, contents.get("scrap", 0), shake, rock, false, in_use and frames, tag)
	if tied and rings.size() == 2:
		_draw_ropes()


static var _crate_picture: Texture2D = null


## True once the painted crate is there to use.
static func painted() -> bool:
	if _crate_picture == null and ResourceLoader.exists("res://pictures/props/crate.png") and ResourceLoader.exists("res://pictures/ship.png"):
		_crate_picture = load("res://pictures/props/crate.png")
	return _crate_picture != null


## Teal metal corners while you're using it.
static func _draw_corners(ci: CanvasItem, h: Vector2, teal: bool) -> void:
	if teal:
		var arm: float = minf(11.0, minf(h.x, h.y) * 0.6)
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var p: Vector2 = Vector2(sx * h.x, sy * h.y)
				var corner: PackedVector2Array = PackedVector2Array([p - Vector2(sx * arm, 0), p, p - Vector2(0, sy * arm)])
				ci.draw_polyline(corner, Color("2a1d22"), 7.0)
				ci.draw_polyline(corner, Color("e6b85c"), 3.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A crate with its middle at "at". The ones on the wreck use this too. "count" is how many pieces of pipe are
## left in a salvage crate.
static func draw_box(ci: CanvasItem, what: int, count: int, at: Vector2, turn: float, open: bool = false, teal: bool = false, tag: String = "") -> void:
	var full: Vector2 = PACKED if what == Kind.MODULE and is_packed(tag) else SIZES[what]
	var h: Vector2 = full * 0.5
	ci.draw_set_transform(at, turn, Vector2.ONE * SCALE)
	if what == Kind.MODULE:
		_draw_module(ci, h, tag, Transform2D(turn, Vector2.ONE * SCALE, 0.0, at))
		_draw_corners(ci, h, teal)
		return
	if LUMPS.has(what):
		var pic: Texture2D = lump(what)
		if pic != null:
			ci.draw_texture_rect(pic, Rect2(-h, full), false)
		_draw_corners(ci, h, teal)
		return
	var wood: Color = WOOD[what]
	var dark: Color = Color("2a1d22")
	if open:
		# The lid's off, leaning against it.
		ci.draw_line(Vector2(h.x - 2.0, -h.y + 4.0), Vector2(h.x + 10.0, -h.y - 18.0), dark, 9.0)
		ci.draw_line(Vector2(h.x - 2.0, -h.y + 4.0), Vector2(h.x + 10.0, -h.y - 18.0), wood.lightened(0.15), 5.0)
	if painted():
		# A painted crate, tinted a little by what it holds, with its mark on the front plank.
		ci.draw_texture_rect(_crate_picture, Rect2(-h - Vector2.ONE, full + Vector2.ONE * 2.0), false, wood.lerp(Color.WHITE, 0.62))
		match what:
			Kind.JUNK:
				Art.draw_scrap(ci, Vector2.ZERO, 0.8)
			Kind.PLANS, Kind.FINDS, Kind.SHIP_PLANS:
				Art.draw_plans(ci, Vector2.ZERO, 0.7)
			Kind.PARCEL:
				_draw_seal(ci, Vector2.ZERO, 1.0)
			Kind.BOILER, Kind.TANK, Kind.PROPELLER, Kind.PLATES:
				Art.draw_thing(ci, NAMES[what], Vector2.ZERO, minf(h.x, h.y) * 0.5 / 17.0)
			_:
				draw_symbol(ci, what, Vector2.ZERO, minf(h.x, h.y) * 0.42)
		_draw_corners(ci, h, teal)
		return
	ci.draw_rect(Rect2(-h - Vector2.ONE * 1.5, full + Vector2.ONE * 3.0), dark)
	ci.draw_rect(Rect2(-h, full), wood.darkened(0.45))
	var big: float = minf(h.x, h.y) * 0.62
	match what:
		Kind.JUNK:
			for k: int in mini(count, 4):
				Art.draw_scrap(ci, Vector2(-11.0 + 22.0 * float(k % 2), 8.0 - 14.0 * float(k >> 1)), 0.8)
		Kind.PLANS, Kind.FINDS, Kind.SHIP_PLANS:
			Art.draw_plans(ci, Vector2.ZERO, 0.95)
		Kind.PARCEL:
			_draw_seal(ci, Vector2.ZERO, 1.2)
		Kind.BOILER:
			Art.draw_boiler(ci, at + Vector2(0, h.y - 4.0).rotated(turn), turn, false, 0.0, 0.0, 0.92)
			ci.draw_set_transform(at, turn, Vector2.ONE * SCALE)
		Kind.TANK, Kind.PROPELLER, Kind.PLATES:
			Art.draw_thing(ci, NAMES[what], Vector2.ZERO, big / 17.0)
		_:
			draw_symbol(ci, what, Vector2.ZERO, big)
	# Slats in front, with gaps so you can see what's inside.
	var slat: float = full.y * 0.2
	for i: int in 3:
		var y: float = -h.y + (full.y - slat) * float(i) * 0.5
		if i == 1 or i == 0 and open:
			continue
		ci.draw_rect(Rect2(-h.x, y, full.x, slat), wood)
		ci.draw_line(Vector2(-h.x, y + 1.0), Vector2(h.x, y + 1.0), wood.lightened(0.3), 2.0)
		ci.draw_line(Vector2(-h.x, y + slat), Vector2(h.x, y + slat), dark, 1.5)
	for sx: float in [-1.0, 1.0]:
		var x: float = -h.x if sx < 0.0 else h.x - 9.0
		ci.draw_rect(Rect2(x, -h.y, 9.0, full.y), wood.lightened(0.08))
		ci.draw_line(Vector2(x + (9.0 if sx < 0.0 else 0.0), -h.y), Vector2(x + (9.0 if sx < 0.0 else 0.0), h.y), dark, 1.5)
		for sy: float in [-1.0, 1.0]:
			ci.draw_circle(Vector2(sx * (h.x - 4.5), sy * (h.y - 5.0)), 1.7, dark)
	# Teal metal corners while you're using it.
	if not teal:
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var arm: float = minf(11.0, minf(h.x, h.y) * 0.6)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var p: Vector2 = Vector2(sx * h.x, sy * h.y)
			var corner: PackedVector2Array = PackedVector2Array([p - Vector2(sx * arm, 0), p, p - Vector2(0, sy * arm)])
			ci.draw_polyline(corner, dark, 7.0)
			ci.draw_polyline(corner, Color("e6b85c"), 3.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_ropes() -> void:
	var pts: PackedVector2Array = corners()
	pts.append_array(rings)
	var hull: PackedVector2Array = Geometry2D.convex_hull(pts)
	var strain: float = clampf(lean_abs / 18.0, 0.0, 1.0)
	var hum: Vector2 = Vector2(sin(art_time * 70.0), cos(art_time * 63.0)) * strain * 0.9
	var grow: float = 1.0 + tie_flash * 0.5
	for i: int in hull.size() - 1:
		var a: Vector2 = hull[i]
		var b: Vector2 = hull[i + 1]
		if absf(a.y - floor_y) < 3.0 and absf(b.y - floor_y) < 3.0:
			continue
		var la: Vector2 = (a - position).rotated(-rotation) + hum
		var lb: Vector2 = (b - position).rotated(-rotation) - hum
		draw_line(la, lb, Color("3a2a1c"), 7.0 * grow)
		draw_line(la, lb, Color("f0d9a0"), 4.0 * grow)
		var n: int = int(la.distance_to(lb) / 8.0)
		for k: int in n:
			var m: Vector2 = la.lerp(lb, (float(k) + 0.5) / float(n))
			var d: Vector2 = (lb - la).normalized()
			draw_line(m - d * 2.0 + d.orthogonal() * 2.0, m + d * 2.0 - d.orthogonal() * 2.0, Color("a3814d"), 1.5)
	for r: Vector2 in rings:
		var l: Vector2 = (r - position).rotated(-rotation)
		draw_arc(l, 5.0, 0.0, TAU, 14, Color("2a1d22"), 5.0)
		draw_arc(l, 5.0, 0.0, TAU, 14, Color("c9d1d6"), 2.5)


static func draw_hen_head(ci: CanvasItem, p: Vector2, s: float, scared: bool) -> void:
	ci.draw_circle(p + Vector2(0, 7) * s, 11.0 * s, Color("f7efe2"))
	ci.draw_circle(p + Vector2(1, -3) * s, 7.5 * s, Color("fffaf0"))
	for i: int in 3:
		ci.draw_circle(p + Vector2(-4.0 + float(i) * 4.0, -10.5 + absf(float(i) - 1.0)) * s, 2.8 * s, Color("d8433b"))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(7, -5) * s, p + Vector2(14, -2) * s, p + Vector2(7, 0) * s]), Color("f2a33a"))
	var eye: float = 3.4 if scared else 1.8
	ci.draw_circle(p + Vector2(3.5, -4.5) * s, eye * s, Color("ffffff") if scared else Color("241a20"))
	if scared:
		ci.draw_circle(p + Vector2(4.0, -4.5) * s, 1.3 * s, Color("241a20"))


## A simple picture of what is in each crate.
## A room cut from a wreck: its own picture in a timber frame, with the cut ends of its beams showing. Bolted into
## the wreck it has iron straps across it.
static var _module_pictures: Dictionary = {}


static func _draw_module(ci: CanvasItem, h: Vector2, tag: String, at: Transform2D) -> void:
	const Modules := preload("res://modules.gd")
	var m: Array = Modules.from_tag(tag)
	if is_packed(tag) and painted():
		_draw_packed(ci, h, String(m[0]), String(m[1]), at)
		return
	var path: String = Modules.EMPTY_PICTURE if m.is_empty() else Modules.picture(m[0], m[1])
	if not _module_pictures.has(path):
		_module_pictures[path] = load(path) if ResourceLoader.exists(path) else null
	var pic: Texture2D = _module_pictures[path]
	if not m.is_empty() and Modules.is_fitting(m[0]):
		_draw_fitting(ci, h, pic, String(m[1]), tag.begins_with("fixed-"))
		return
	var dark: Color = Color("2a1d22")
	ci.draw_rect(Rect2(-h - Vector2(3, 3), h * 2.0 + Vector2(6, 6)), dark)
	if pic != null:
		ci.draw_texture_rect(pic, Rect2(-h, h * 2.0), false)
	else:
		ci.draw_rect(Rect2(-h, h * 2.0), Color("5a4638"))
	ci.draw_rect(Rect2(-h, h * 2.0), Color("8a6a48"), false, 3.0)
	if tag.begins_with("fixed-"):
		for x: float in [-h.x * 0.5, h.x * 0.5]:
			ci.draw_rect(Rect2(Vector2(x - 4.0, -h.y), Vector2(8.0, h.y * 2.0)), Color("4a4a52"))
			ci.draw_circle(Vector2(x, -h.y + 6.0), 2.5, Color("9a9aa2"))
			ci.draw_circle(Vector2(x, h.y - 6.0), 2.5, Color("9a9aa2"))


## A cut room in its crate, with what's inside lettered on the board across its front, and its class on a brass tag.
static func _draw_packed(ci: CanvasItem, h: Vector2, room: String, cls: String, at: Transform2D) -> void:
	const Modules := preload("res://modules.gd")
	ci.draw_texture_rect(_crate_picture, Rect2(-h - Vector2.ONE, h * 2.0 + Vector2.ONE * 2.0), false)
	var font: Font = ThemeDB.fallback_font
	var word: String = String(Modules.ROOMS[room]["label"])
	# The board's a little right of the middle in the painting.
	var w: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var k: float = minf(32.0 / w, 0.44)
	ci.draw_set_transform_matrix(at * Transform2D(0.0, Vector2(k, k), 0.0, Vector2(h.x * 0.12, h.y * 0.08)))
	ci.draw_string(font, Vector2(-w * 0.5, 9.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("1d1218"))
	ci.draw_set_transform_matrix(at)
	_draw_class(ci, Vector2(h.x - 12.0, -h.y + 10.0), cls)


## A fitting off a wreck's deck: packed on its pallet, standing on the floor, with a brass tag saying its class. Still
## bolted to the wreck, it has iron straps over it.
static func _draw_fitting(ci: CanvasItem, h: Vector2, pic: Texture2D, cls: String, fixed: bool) -> void:
	if pic != null:
		var size: Vector2 = pic.get_size()
		var k: float = minf(h.x * 2.0 / size.x, h.y * 2.0 / size.y)
		var drawn: Vector2 = size * k
		ci.draw_texture_rect(pic, Rect2(Vector2(-drawn.x * 0.5, h.y - drawn.y), drawn), false)
	else:
		ci.draw_rect(Rect2(-h, h * 2.0), Color("5a4638"))
	if fixed:
		for x: float in [-h.x * 0.45, h.x * 0.45]:
			ci.draw_rect(Rect2(Vector2(x - 3.0, -h.y * 0.6), Vector2(6.0, h.y * 1.6)), Color("4a4a52"))
			ci.draw_circle(Vector2(x, h.y - 5.0), 2.5, Color("9a9aa2"))
	# The class tag, hung at its top corner.
	_draw_class(ci, Vector2(h.x - 12.0, -h.y + 10.0), cls)


static func _draw_class(ci: CanvasItem, at: Vector2, cls: String) -> void:
	ci.draw_circle(at, 9.0, Color("2a1d22"))
	ci.draw_circle(at, 7.5, Color("c9973e"))
	ci.draw_circle(at + Vector2(-1.5, -1.5), 3.5, Color("e6c27a", 0.5))
	var font: Font = ThemeDB.fallback_font
	var letter: String = cls.to_upper()
	var w: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	ci.draw_string(font, at + Vector2(-w * 0.5, 4.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("2a1d22"))


## A patron's wax seal over twine, on a sealed crate.
static func _draw_seal(ci: CanvasItem, p: Vector2, s: float) -> void:
	ci.draw_line(p + Vector2(-26, -2) * s, p + Vector2(26, 2) * s, Color("2a1d22"), 4.0 * s)
	ci.draw_line(p + Vector2(-26, -2) * s, p + Vector2(26, 2) * s, Color("d9c08a"), 2.0 * s)
	ci.draw_circle(p, 9.0 * s, Color("2a1d22"))
	ci.draw_circle(p, 7.5 * s, Color("b0302a"))
	ci.draw_circle(p + Vector2(-2, -2) * s, 3.0 * s, Color("d9534a"))


static func draw_symbol(ci: CanvasItem, k: int, p: Vector2, s: float) -> void:
	match k:
		Kind.APPLES:
			ci.draw_circle(p + Vector2(-0.5, 0.15) * s, 0.5 * s, Color("c63d35"))
			ci.draw_circle(p + Vector2(0.5, 0.15) * s, 0.5 * s, Color("dd5a3d"))
			ci.draw_line(p + Vector2(0.5, -0.3) * s, p + Vector2(0.75, -0.75) * s, Color("6fae58"), 0.22 * s)
			ci.draw_line(p + Vector2(-0.5, -0.3) * s, p + Vector2(-0.3, -0.75) * s, Color("6fae58"), 0.22 * s)
		Kind.BOTTLES:
			for x: float in [-0.5, 0.5]:
				ci.draw_rect(Rect2(p + Vector2(x - 0.32, -0.25) * s, Vector2(0.64, 1.1) * s), Color("58c4b4"))
				ci.draw_rect(Rect2(p + Vector2(x - 0.13, -0.85) * s, Vector2(0.26, 0.65) * s), Color("8fe3d3"))
		Kind.FISH:
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-0.9, 0.0) * s, p + Vector2(-0.3, -0.55) * s, p + Vector2(0.5, -0.45) * s,
				p + Vector2(1.05, 0.0) * s, p + Vector2(0.5, 0.45) * s, p + Vector2(-0.3, 0.55) * s]), Color("a9d5e8"))
			ci.draw_colored_polygon(PackedVector2Array([
				p + Vector2(-0.75, 0.0) * s, p + Vector2(-1.5, -0.6) * s, p + Vector2(-1.5, 0.6) * s]), Color("7fb4cf"))
			ci.draw_circle(p + Vector2(0.6, -0.1) * s, 0.12 * s, Color("241a20"))
		Kind.PUMPKIN:
			for x: float in [-0.45, 0.45, 0.0]:
				ci.draw_circle(p + Vector2(x, 0.12) * s, 0.62 * s, Color("e8842f") if x != 0.0 else Color("f5a04a"))
			ci.draw_line(p + Vector2(0, -0.45) * s, p + Vector2(0.15, -0.95) * s, Color("5f8f4a"), 0.24 * s)
