extends Node2D
## The sky: a gas giant under huge, painted clouds. It's made of separate layers, and each one moves by a
## different amount as the ship flies, climbs, zooms and tips. Nothing here can hurt the ship. storm_view.gd
## draws the weather that can, in front of all of this.
##
## Each layer's picture is painted once, when the game starts. To use a painted picture instead, save it in this
## folder as the layer's name and ".png" (like "towers.png"). It needs a clear background, has to wrap around
## from left to right, and should be about the shape of its "size" below. Everything else keeps working.

const T := preload("res://tuning.gd")
const Planet := preload("res://planet.gd")
const CLOUDS := preload("res://sky/clouds.gdshader")
const BACKDROP := preload("res://sky/backdrop.gdshader")
const PUFF := preload("res://sky/paint_puff.gdshader")
const STREAKS := preload("res://sky/paint_streaks.gdshader")

## How high each kind of sky is at its clearest. It blends in between.
enum Zone { DEEP, STORM, SAFE, HIGH }
const ZONE_HEIGHTS: Array[float] = [-70.0, 19.0, 39.0, 92.0]

## Every layer, from the back to the front.
## depth: how much it moves, where 1 would be as close as the ship. rise: the same for climbing, if it's different.
## top: where its top edge is at the start, in pixels below the middle of the screen. size: how big it's drawn.
## art: which picture it uses. zones: how much it shows in each zone, from the deepest to the highest.
## opening: how much it thins out below the middle of the screen, so you can see the planet.
## shades: its own colours, instead of the zone's.
## warm_to: how far across the warm side reaches. mixed: how much single clouds differ from that. hazy: how faded.
const LAYERS: Array[Dictionary] = [
	{"name": "horizon", "art": "banks", "depth": 0.035, "top": 60.0, "size": Vector2(2300, 300), "zones": [0.0, 0.25, 0.55, 0.4],
		"warm_to": -260.0, "mixed": 700.0, "hazy": 0.5, "fades": 0.4, "start": 500.0},
	{"name": "far_towers", "art": "towers", "depth": 0.07, "top": -300.0, "size": Vector2(3500, 1000), "zones": [0.0, 0.5, 1.0, 0.85],
		"warm_to": -330.0, "mixed": 260.0, "hazy": 0.34, "fades": 0.42, "start": 2200.0, "opening": 0.95},
	{"name": "lightning", "depth": 0.08},
	{"name": "towers", "art": "towers", "depth": 0.13, "top": -370.0, "size": Vector2(4300, 1500), "zones": [0.0, 0.35, 1.0, 0.8],
		"warm_to": -60.0, "mixed": 340.0, "hazy": 0.06, "fades": 0.5, "start": 2880.0, "opening": 0.95},
	{"name": "storm_wall", "art": "towers", "depth": 0.16, "rise": 0.11, "top": 190.0, "size": Vector2(3700, 1500), "zones": [0.35, 1.0, 0.0, 0.0],
		"warm_to": -420.0, "mixed": 500.0, "hazy": 0.2, "fades": 0.75, "start": 900.0},
	{"name": "banks", "art": "banks", "depth": 0.24, "top": 250.0, "size": Vector2(3500, 640), "zones": [0.0, 0.6, 1.0, 1.0],
		"warm_to": 500.0, "mixed": 1500.0, "hazy": 0.0, "fades": 0.62, "start": 2350.0, "opening": 0.6},
	{"name": "storm_banks", "art": "banks", "depth": 0.3, "rise": 0.16, "top": 620.0, "size": Vector2(3900, 900), "zones": [0.6, 1.0, 0.0, 0.0],
		"warm_to": -300.0, "mixed": 900.0, "hazy": 0.1, "fades": 0.6, "start": 200.0},
	{"name": "deep_roof", "art": "towers", "depth": 0.2, "rise": 0.1, "top": -900.0, "size": Vector2(3700, 1150), "zones": [1.0, 0.0, 0.0, 0.0],
		"warm_to": 300.0, "mixed": 1500.0, "hazy": 0.1, "fades": 0.6, "start": 700.0, "hangs": true},
	{"name": "deep_banks", "art": "banks", "depth": 0.3, "rise": 0.12, "top": 720.0, "size": Vector2(3300, 800), "zones": [1.0, 0.0, 0.0, 0.0],
		"warm_to": -200.0, "mixed": 900.0, "hazy": 0.05, "fades": 0.6, "start": 2100.0},
	# The glowing clouds at the very bottom, which always have heat for the scoop. They're close to where
	# storm_view.gd draws that heat, so what you see is where it is.
	{"name": "ember_clouds", "art": "banks", "depth": 0.8, "top": (T.START_HEIGHT - T.FLOOR_TOP) * T.UNIT * 0.8 - 130.0, "size": Vector2(4300, 900), "zones": [1.0, 0.0, 0.0, 0.0],
		"warm_to": 9000.0, "mixed": 0.0, "hazy": 0.0, "fades": 0.95, "start": 800.0,
		"shades": [Color("3b1a22"), Color("7a3324"), Color("b95a2b"), Color("f0a955")]},
]

## The colours in each zone, from the deepest to the highest. Clouds have a shadow, a middle, a light side and a
## bright edge. Storm clouds aren't orange, so hot currents always stand out.
const SHADES: Dictionary[String, Array] = {
	"cool": [
		[Color("15131f"), Color("29233a"), Color("42344a"), Color("6d4c55")],
		[Color("161f3a"), Color("243a5c"), Color("355878"), Color("5c88a4")],
		[Color("2b4670"), Color("3d6c90"), Color("5295b0"), Color("8dcbd8")],
		[Color("35568a"), Color("4c80ac"), Color("69abc8"), Color("a5dce6")]],
	"warm": [
		[Color("19131f"), Color("33222f"), Color("553138"), Color("86493f")],
		[Color("251f3d"), Color("40345a"), Color("5f4a70"), Color("8f7396")],
		[Color("6f597a"), Color("ad6f60"), Color("d98f5f"), Color("f6c489")],
		[Color("8b7296"), Color("c58a78"), Color("e8a878"), Color("fbd7a6")]],
}
const SKY: Dictionary[String, Array] = {
	"sky_top": [Color("13121f"), Color("1b2444"), Color("2f4d78"), Color("294a86")],
	"sky_low": [Color("2b2038"), Color("2c3358"), Color("6b94b8"), Color("7fb2d6")],
	"sky_dark": [Color("0d0c17"), Color("141a34"), Color("283f66"), Color("234278")],
	"sky_light": [Color("3d2f4b"), Color("3d4a76"), Color("6ea0bf"), Color("86bcdc")],
	"violet": [Color("5a3a55"), Color("6a5aa0"), Color("9d94d2"), Color("a6a2da")],
	"murk": [Color("3a212c"), Color("1d2342"), Color("506c94"), Color("6f9cc4")],
	"haze": [Color("2a1d2d"), Color("27305a"), Color("5c7fa6"), Color("82aed0")],
}
## How clear the planet is, and how strong the violet glow is.
const CLEAR: Array[float] = [0.0, 0.16, 1.0, 1.0]
const VIOLET: Array[float] = [0.35, 0.85, 0.85, 0.5]

## How big the planet's disc is, in pixels. You only ever see the top of it.
const PLANET := 1060.0
## Big enough to fill the screen when it's tipped, zoomed out or very wide.
const WIDE := 5200.0

class Layer:
	var info: Dictionary
	var holder: Node2D
	var rect: ColorRect
	var mat: ShaderMaterial

var layers: Array[Layer] = []
var ready_to_show: bool = false

var _backdrop: Layer
var _bolts: Node2D
var _drift: float = 0.0
var _t: float = 0.0
## Distant lightning: how bright it is, when the next one is, and which shape it has.
var _bolt: float = 0.0
var _bolt_wait: float = 3.0
var _bolt_seed: int = 4
var _calm: bool = false
var _violet: Color = Color.WHITE
var _bolt_show: float = 1.0
var _glow: GradientTexture2D = GradientTexture2D.new()
## The two moons from Tam's tale, high in the clear sky: the solid one stays put and the seeker comes back to her.
var _moons: Node2D
var _solid: Sprite2D
var _seeker: Sprite2D
## How near the moons are to lining up, from 0 to 1 (they're right across the planet from each other). The story
## moves it, not the clock, and it glides there.
var moons_near: float = 0.0
var _near_shown: float = -1.0


func _ready() -> void:
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.28), Color(1, 1, 1, 0)])
	_glow.gradient = fade
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 256
	_glow.height = 256
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_backdrop = _layer({"depth": 0.02, "top": -WIDE * 0.5, "size": Vector2(WIDE, WIDE)}, BACKDROP)
	_moons = Node2D.new()
	add_child(_moons)
	_seeker = Sprite2D.new()
	_solid = Sprite2D.new()
	for pair: Array in [[_seeker, "moon-seeker", 0.17], [_solid, "moon-solid", 0.21]]:
		var s: Sprite2D = pair[0]
		var path: String = "res://pictures/sky/%s.png" % pair[1]
		if ResourceLoader.exists(path):
			s.texture = load(path)
		s.scale = Vector2.ONE * float(pair[2])
		_moons.add_child(s)
	for info: Dictionary in LAYERS:
		if info["name"] == "lightning":
			var l: Layer = Layer.new()
			l.info = info
			l.holder = Node2D.new()
			add_child(l.holder)
			_bolts = Node2D.new()
			var add: CanvasItemMaterial = CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			_bolts.material = add
			_bolts.draw.connect(_draw_bolts)
			l.holder.add_child(_bolts)
			layers.append(l)
		else:
			layers.append(_layer(info, CLOUDS))
	_paint()


func _layer(info: Dictionary, shader: Shader) -> Layer:
	var l: Layer = Layer.new()
	l.info = info
	l.holder = Node2D.new()
	add_child(l.holder)
	l.rect = ColorRect.new()
	l.rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.rect.size = Vector2(WIDE, info["size"].y)
	l.rect.position = Vector2(-WIDE * 0.5, 0)
	l.mat = ShaderMaterial.new()
	l.mat.shader = shader
	l.rect.material = l.mat
	l.holder.add_child(l.rect)
	if shader == CLOUDS:
		l.rect.visible = false
		l.mat.set_shader_parameter("size", info["size"])
		l.mat.set_shader_parameter("warm_to", float(info["warm_to"]) + WIDE * 0.5)
		l.mat.set_shader_parameter("mixed", info["mixed"])
		l.mat.set_shader_parameter("hazy", info["hazy"])
		l.mat.set_shader_parameter("fades_at", info["fades"])
		l.mat.set_shader_parameter("hangs", 1.0 if info.get("hangs", false) else 0.0)
	return l


## Blends between zones for this height.
static func _mix(values: Array, height: float) -> Variant:
	for i: int in ZONE_HEIGHTS.size() - 1:
		if height < ZONE_HEIGHTS[i + 1]:
			var k: float = clampf(inverse_lerp(ZONE_HEIGHTS[i], ZONE_HEIGHTS[i + 1], height), 0.0, 1.0)
			return lerp(values[i], values[i + 1], smoothstep(0.0, 1.0, k))
	return values[-1]


## The colour this stretch of sky takes, and how strongly.
var tint: Color = Color.WHITE
var tint_deep: float = 0.0
var tint_glow: float = 1.0

func _cast(c: Color) -> Color:
	if tint_deep <= 0.0:
		return c
	var l: float = c.get_luminance() * tint_glow
	var bright: float = maxf(tint.get_luminance(), 0.1)
	return c.lerp(Color(tint.r * l / bright, tint.g * l / bright, tint.b * l / bright, c.a), tint_deep)


## Under the fire everything goes to a cold, dark blue. k is how far down into it you are.
static func _dim(c: Color, k: float) -> Color:
	var l: float = c.get_luminance()
	return c.lerp(Color(l * 0.34 + 0.012, l * 0.48 + 0.022, l * 0.78 + 0.05, c.a), k)


## x and height are where the ship is. look is where the camera's looking, in pixels from the ship. zoom is the
## camera's zoom, shown is how tipped the ship looks, and lean is how tipped it really is. calm is the steady view.
## 1 on the title screen, which poses the planet for it.
var title: float = 0.0
## A scene can move Hesper too: how far she's gone to her new place, where that is from the middle of the screen, and how big she is there.
var posed: float = 0.0
var posed_at: Vector2 = Vector2.ZERO
var posed_size: float = 600.0


func show_at(dt: float, x: float, height: float, look: Vector2, zoom: float, shown: float, lean: float, flash: float, calm: bool) -> void:
	_drift += dt * 11.0
	_t += dt
	_calm = calm
	var middle: Vector2 = get_viewport_rect().size * 0.5
	var lift: float = (height - T.START_HEIGHT) * T.UNIT
	var zoomed: float = zoom / T.ZOOM_HOME
	var storm: float = clampf((T.STORM_TOP + 6.0 - height) / 30.0, 0.0, 1.0)
	for l: Layer in [_backdrop] + layers:
		var depth: float = l.info["depth"]
		l.holder.position = middle
		l.holder.rotation = shown - lean
		# Closer layers grow and shrink more when you zoom.
		l.holder.scale = Vector2.ONE * pow(zoomed, 0.12 + depth * 0.9)
	var across: float = x * T.UNIT + look.x
	_backdrop.rect.position.y = -WIDE * 0.5
	var b: ShaderMaterial = _backdrop.mat
	var dim: float = Planet.under(height) * (1.0 - Planet.core(height))
	for key: String in SKY:
		if key != "haze":
			b.set_shader_parameter(key, _dim(_cast(_mix(SKY[key], height)), dim))
	var clear: float = _mix(CLEAR, height)
	b.set_shader_parameter("violet_amount", _mix(VIOLET, height))
	b.set_shader_parameter("flash", flash * 0.5 + _bolt * 0.18)
	b.set_shader_parameter("clear", clear)
	b.set_shader_parameter("scroll", Vector2(across * 0.02 + _drift * 0.5 + lean * 90.0, -lift * 0.02 + look.y * 0.02))
	# The planet's so big that it hardly moves. It drops away a little as you climb, and turns as you fly.
	var drop: float = 95.0 + maxf(lift, -1500.0) * 0.045 - look.y * 0.03 - lean * 20.0
	# On the title screen the planet fills the sky up and to the right, as in the painting the screen is based on.
	b.set_shader_parameter("radius", lerpf(lerpf(PLANET, 860.0, title), posed_size, posed))
	b.set_shader_parameter("planet", Vector2(20.0 - look.x * 0.02 - lean * 60.0, drop + PLANET).lerp(Vector2(330.0, -560.0), title).lerp(posed_at, posed))
	b.set_shader_parameter("turned", x * 0.0011 + _t * 0.0016)
	_show_moons(dt, middle, look, lift, shown - lean, clear, zoomed)
	var haze: Color = _dim(_cast(_mix(SKY["haze"], height)), dim)
	for l: Layer in layers:
		if l.rect == null:
			continue
		var depth: float = l.info["depth"]
		var show: float = _mix(l.info["zones"], height)
		if l.info["name"] in ["towers", "far_towers", "horizon"]:
			show *= 1.0 - posed   # The scene has its own, and they'd hide her.
		if l.info.has("shades"):
			show *= 1.0 - dim   # The fire's behind you.
		l.rect.visible = ready_to_show and show > 0.004
		if not l.rect.visible:
			continue
		var rise: float = l.info.get("rise", depth)
		l.rect.position.y = float(l.info["top"]) + lift * rise - look.y * depth * 0.6
		l.mat.set_shader_parameter("scroll", float(l.info["start"]) + across * depth + _drift * depth * 4.0 + lean * 420.0 * depth)
		l.mat.set_shader_parameter("show", show)
		l.mat.set_shader_parameter("top", l.rect.position.y)
		l.mat.set_shader_parameter("opening", float(l.info.get("opening", 0.0)) * clear)
		l.mat.set_shader_parameter("haze", haze)
		l.mat.set_shader_parameter("daylight", clear)
		l.mat.set_shader_parameter("flash", flash * 0.5 + _bolt * 0.10)
		for side: String in SHADES:
			if l.info.has("shades"):
				l.mat.set_shader_parameter(side, PackedColorArray(l.info["shades"]))
				continue
			var shades: PackedColorArray = PackedColorArray()
			for k: int in 4:
				shades.append(_dim(_cast(_mix(SHADES[side].map(func(row: Array) -> Color: return row[k]), height)), dim))
			l.mat.set_shader_parameter(side, shades)
	_violet = _mix(SKY["violet"], height)
	_bolt_show = lerpf(0.7, 1.0, storm) * (1.0 if height > -45.0 else 0.4)
	_step_bolts(dt)


## The moons sit high up and hardly move as you fly, like the planet. You only see them where the sky's clear.
func _show_moons(dt: float, middle: Vector2, look: Vector2, lift: float, turn: float, clear: float, zoomed: float) -> void:
	_near_shown = moons_near if _near_shown < 0.0 else move_toward(_near_shown, moons_near, dt * 0.08)
	_moons.visible = ready_to_show and clear > 0.05 and title < 0.5
	if not _moons.visible:
		return
	_moons.position = middle
	_moons.rotation = turn
	_moons.scale = Vector2.ONE * pow(zoomed, 0.1)
	var at: Vector2 = Vector2(-middle.x * 0.42, -middle.y * 0.62 + clampf(lift, -1500.0, 1500.0) * 0.03) - look * 0.02
	# They start out near each other and drift apart, until on the night one's going down as the other comes up across from it.
	var k: float = smoothstep(0.0, 1.0, _near_shown)
	var low: float = middle.y * 0.04 + clampf(lift, -1500.0, 3300.0) * 0.03 - look.y * 0.02
	_solid.position = at.lerp(Vector2(-middle.x * 0.80 - look.x * 0.02, low), k)
	_seeker.position = (at + Vector2(middle.x * 0.36, middle.y * 0.14)).lerp(Vector2(middle.x * 0.80 - look.x * 0.02, low), k)
	var a: float = clampf((clear - 0.05) / 0.4, 0.0, 1.0)
	_solid.modulate = Color(1, 1, 1, a * 0.92)
	_seeker.modulate = Color(1, 1, 1, a * 0.92)


# --- Distant lightning. It's thin, soft and violet, and always behind the clouds. Weather that can hurt the
# ship is close, dark and solid, with bright yellow lightning. ---

func _step_bolts(dt: float) -> void:
	_bolt = maxf(0.0, _bolt - dt * (0.8 if _calm else 1.3))
	_bolt_wait -= dt
	if _bolt_wait <= 0.0:
		_bolt_wait = randf_range(7.0, 13.0)
		_bolt_seed += 1
		_bolt = 1.0
	_bolts.queue_redraw()


func _draw_bolts() -> void:
	# It swells up and fades away, with no flicker. In the steady view, there's only a soft glow.
	var a: float = sin(clampf(_bolt, 0.0, 1.0) * PI) * _bolt_show
	if a < 0.02:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = _bolt_seed * 977
	var from: Vector2 = Vector2(rng.randf_range(-330.0, 60.0), rng.randf_range(-310.0, -220.0))
	_bolts.draw_texture_rect(_glow, Rect2(from + Vector2(-330, -210), Vector2(700, 600)), false, Color(_violet, 0.34 * a))
	if _calm:
		return
	_draw_bolt(rng, from, Vector2(rng.randf_range(-0.3, 0.5), 1.0).normalized(), 11, a, 1.5)


func _draw_bolt(rng: RandomNumberGenerator, from: Vector2, way: Vector2, steps: int, a: float, wide: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array([from])
	for i: int in steps:
		var at: Vector2 = pts[i] + way.rotated(rng.randf_range(-0.85, 0.85)) * rng.randf_range(7.0, 18.0)
		pts.append(at)
		if i > 1 and steps > 5 and rng.randf() < 0.28:
			_draw_bolt(rng, at, way.rotated(rng.randf_range(0.5, 1.1) * (1.0 if rng.randf() < 0.5 else -1.0)), steps / 2, a * 0.7, wide * 0.6)
	_bolts.draw_polyline(pts, Color(_violet, 0.16 * a), wide * 4.0, true)
	_bolts.draw_polyline(pts, Color(_violet.lightened(0.3), 0.5 * a), wide, true)


# --- Painting the pictures ---

## One lump of cloud, ready to paint.
class Puff:
	var at: Vector2
	var r: float
	var tone: float
	var own: float
	var cloud: float
	var order: float


func _paint() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var streaks: Texture2D = _painted("streaks")
	if streaks == null:
		streaks = await _paint_picture(Vector2i(1024, 1024), func(view: SubViewport) -> void:
			var rect: ColorRect = ColorRect.new()
			rect.size = Vector2(1024, 1024)
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = STREAKS
			rect.material = mat
			view.add_child(rect))
	_backdrop.mat.set_shader_parameter("streaks", streaks)
	var pictures: Dictionary[String, Texture2D] = {
		"towers": await _paint_clouds(Vector2i(4096, 1430), _towers(Vector2(4096, 1430))),
		"banks": await _paint_clouds(Vector2i(4096, 860), _banks(Vector2(4096, 860))),
	}
	for l: Layer in layers:
		if l.rect != null:
			var own: Texture2D = _painted(l.info["name"])
			l.mat.set_shader_parameter("painted", 1.0 if own != null else 0.0)
			l.mat.set_shader_parameter("art", own if own != null else pictures[l.info["art"]])
	ready_to_show = true


## A painted picture that replaces one of ours, if there is one.
func _painted(layer_name: String) -> Texture2D:
	var path: String = "res://sky/%s.png" % layer_name
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _paint_picture(size: Vector2i, fill: Callable) -> Texture2D:
	var view: SubViewport = SubViewport.new()
	view.size = size
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	fill.call(view)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	view.queue_free()
	if OS.get_cmdline_user_args().has("--save-sky"):
		# The same pictures, to look at or paint over. Cloud pictures are red and blue, not their final colours.
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures"))
		image.save_png("res://captures/sky-picture-%dx%d.png" % [size.x, size.y])
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _paint_clouds(size: Vector2i, puffs: Array[Puff]) -> Texture2D:
	puffs.sort_custom(func(a: Puff, b: Puff) -> bool: return a.order < b.order)
	return await _paint_picture(size, func(view: SubViewport) -> void:
		var brush: Node2D = Node2D.new()
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = PUFF
		brush.material = mat
		var white: Image = Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
		white.fill(Color.WHITE)
		var blank: ImageTexture = ImageTexture.create_from_image(white)
		brush.draw.connect(func() -> void:
			for p: Puff in puffs:
				# Anything over one side is painted on the other side too, so it wraps around.
				for shift: float in [-float(size.x), 0.0, float(size.x)]:
					if p.at.x + shift + p.r > 0.0 and p.at.x + shift - p.r < float(size.x):
						brush.draw_texture_rect(blank, Rect2(p.at + Vector2(shift - p.r, -p.r), Vector2(p.r, p.r) * 2.0), false, Color(p.tone, p.own, p.cloud, 1.0)))
		view.add_child(brush))


func _puff(out: Array[Puff], rng: RandomNumberGenerator, at: Vector2, r: float, tone: float, cloud: float, order: float) -> void:
	var p: Puff = Puff.new()
	p.at = at
	p.r = r
	p.tone = clampf(tone, 0.05, 0.95)
	p.own = rng.randf()
	p.cloud = cloud
	p.order = order
	out.append(p)


## A lump with smaller lumps bubbling out around its top, like a cauliflower.
func _lobe(out: Array[Puff], rng: RandomNumberGenerator, at: Vector2, r: float, tone: float, cloud: float) -> void:
	_puff(out, rng, at, r, tone, cloud, at.y)
	var count: int = rng.randi_range(2, 5)
	for k: int in count:
		var a: float = lerpf(-3.0, -0.2, (float(k) + rng.randf_range(0.1, 0.9)) / float(count))
		var small: float = r * rng.randf_range(0.28, 0.58)
		var p: Vector2 = at + Vector2(cos(a), sin(a)) * r * rng.randf_range(0.45, 0.85)
		var light: float = tone - 0.07 * cos(a) + rng.randf_range(-0.03, 0.04)
		_puff(out, rng, p, small, light, cloud, at.y + rng.randf_range(-0.5, 0.3) * r)
		if rng.randf() < 0.6:
			var b: float = rng.randf_range(-2.9, -0.4)
			_puff(out, rng, p + Vector2(cos(b), sin(b)) * small * 0.8, small * rng.randf_range(0.4, 0.6), light + 0.02, cloud, at.y - 0.3 * r)


## One great heap of cloud, with its foot at "foot". It's lighter on the top and on its left side, and it bulges
## out into several round heads on the way up.
func _heap(out: Array[Puff], rng: RandomNumberGenerator, foot: Vector2, wide: float, tall: float, cloud: float, light: float = 0.0) -> void:
	var rows: int = int(tall / 92.0)
	var sway: float = rng.randf_range(-0.2, 0.2)
	var bulge: float = rng.randf_range(0.0, TAU)
	for row: int in rows:
		# 0 is the top of the heap, and 1 is its foot.
		var t: float = float(row) / float(maxi(1, rows - 1))
		var heads: float = absf(sin(t * 6.5 + bulge))
		var half: float = wide * 0.5 * (0.30 + 0.70 * pow(t, 0.9)) * (0.78 + 0.34 * heads)
		var r: float = (0.20 + 0.06 * t) * minf(wide, tall) * rng.randf_range(0.8, 1.1) + 24.0
		var count: int = maxi(1, int(half * 2.0 / (r * 0.8)))
		var shift: float = sway * tall * (1.0 - t) + 0.14 * wide * sin(t * 8.0 + bulge * 1.7)
		for k: int in count:
			var q: float = (float(k) + rng.randf_range(0.15, 0.85)) / float(count) * 2.0 - 1.0
			var at: Vector2 = foot + Vector2(q * half + shift, -tall * (1.0 - t) + q * q * tall * 0.09 + rng.randf_range(-40.0, 40.0))
			var tone: float = 0.68 - 0.30 * t - 0.20 * q + light + rng.randf_range(-0.08, 0.08)
			_lobe(out, rng, at, r * rng.randf_range(0.6, 1.25), tone, cloud)

func _towers(size: Vector2) -> Array[Puff]:
	var out: Array[Puff] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41
	# Two great groups, with open sky between them. Each is a few heaps, from the back to the front.
	for group: Array in [[0.10, 1.0], [0.50, 0.95]]:
		var x: float = size.x * float(group[0])
		var big: float = group[1]
		for heap: Array in [[250.0, 760.0, 1130.0, -0.12], [-300.0, 900.0, 1020.0, -0.04], [60.0, 1000.0, 740.0, 0.02], [470.0, 700.0, 500.0, 0.0], [-560.0, 700.0, 520.0, 0.05]]:
			_heap(out, rng, Vector2(x + float(heap[0]) * big, size.y * 0.93), float(heap[1]) * big, float(heap[2]) * big, rng.randf(), heap[3])
	return out


func _banks(size: Vector2) -> Array[Puff]:
	var out: Array[Puff] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	var x: float = 0.0
	while x < size.x - 200.0:
		var wide: float = rng.randf_range(460.0, 900.0)
		_heap(out, rng, Vector2(x + wide * 0.5, size.y * 0.9), wide, wide * rng.randf_range(0.36, 0.7), rng.randf(), 0.04)
		# Mostly close together, with a gap now and then to see the planet through.
		x += wide * (rng.randf_range(0.6, 0.9) if rng.randf() < 0.65 else rng.randf_range(1.2, 1.5))
	return out
