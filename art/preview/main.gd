extends Node2D
# A small preview of the PixelLab test art (second pass). Not the game.
# The ship is one picture converted from the concept art. The balloons, the player and the things
# players use (wheel, tank, crate, cranks, winch, ladders) are separate pictures on top.
#
# Keys: Up/Down or mouse wheel = zoom, Left/Right = tip the ship, R = reset,
#       C = camera follows the player, L = climbing on/off, F = smooth filtering on/off,
#       D = dim the ship's background art on/off, Space = pause the walk.
# Run with "-- --capture" to save screenshots and the contact sheet, then quit.

# Where things are on ship.png (400 x 274), measured by eye from the picture.
const SHIP_SIZE := Vector2(400, 274)
const DECK_Y := 170.0           # the main deck, bow to the engine room's far wall
const DECK_X := Vector2(52, 362)
const WHEELHOUSE_Y := 98.0      # wheelhouse floor
const LOWER_Y := 232.0          # floor of the bedroom, hold and workshop
const LADDER_UP_X := 172.0      # deck to wheelhouse, by the engine room's left wall
const LADDER_DOWN_X := 172.0    # deck to the lower rooms, between bedroom and hold

var art_dir := ""
var ship := Node2D.new()
var ship_art := Sprite2D.new()
var cam := Camera2D.new()
var player := AnimatedSprite2D.new()
var balloons: Array[Sprite2D] = []
var help := Label.new()

var zoom := 2.0
var tilt_deg := 0.0
var tilt_target := 0.0
var follow_player := false
var climbing := false
var climb_dir := -1.0
var smooth := false
var dim := true
var walking_paused := false
var walk_dir := 1.0
var idle_left := 0.0
var t := 0.0
var anim_offsets := {}


func _ready() -> void:
	art_dir = ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	_make_sky()
	add_child(ship)
	_build_ship()
	add_child(cam)
	cam.make_current()
	_make_help()
	if "--capture" in OS.get_cmdline_user_args():
		_capture_all()


# ---------- loading ----------

func _img(rel: String) -> Image:
	var path := art_dir.path_join(rel)
	if not FileAccess.file_exists(path):
		return null
	return Image.load_from_file(path)


func _tex(rel: String) -> Texture2D:
	var im := _img(rel)
	return ImageTexture.create_from_image(im) if im else null


func _frames(folder: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var i := 0
	while true:
		var tx := _tex(folder.path_join("%d.png" % i))
		if tx == null:
			break
		out.append(tx)
		i += 1
	return out


func _bottom(im: Image) -> int:
	return im.get_used_rect().end.y


# ---------- building ----------

func _make_sky() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 0.8, 1.0])
	g.colors = PackedColorArray([Color("23284f"), Color("4d5d97"), Color("b98a9a"), Color("eea36d")])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	var rect := TextureRect.new()
	rect.texture = gt
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)


# Ship-picture coordinates to ship-node coordinates. The node's origin is the middle of the deck,
# so tipping turns around the deck.
func _p(x: float, y: float) -> Vector2:
	return Vector2(x - (DECK_X.x + DECK_X.y) / 2.0, y - DECK_Y)


# Places a picture so that `pos` (ship-picture coordinates) is the middle of its lowest opaque row.
func _sprite(rel: String, x: float, y: float, z := 1) -> Sprite2D:
	var im := _img(rel)
	var s := Sprite2D.new()
	if im == null:
		push_warning("missing art: " + rel)
		return s
	s.texture = ImageTexture.create_from_image(im)
	s.centered = false
	s.offset = Vector2(-im.get_width() / 2.0, -_bottom(im))
	s.position = _p(x, y).round()
	s.z_index = z
	ship.add_child(s)
	return s


func _ladder(x: float, top: float, bottom: float) -> void:
	var im := _img("deck/ladder.png")
	if im == null:
		return
	var tx := ImageTexture.create_from_image(im)
	var y := bottom
	while y > top:
		var h := minf(im.get_height(), y - top)
		var s := Sprite2D.new()
		s.texture = tx
		s.centered = false
		s.region_enabled = true
		s.region_rect = Rect2(0, im.get_height() - h, im.get_width(), h)
		s.position = (_p(x, y) - Vector2(im.get_width() / 2.0, h)).round()
		s.z_index = 1
		ship.add_child(s)
		y -= im.get_height() - 4


func _build_ship() -> void:
	# Balloons first, behind everything: each side's lift tips the ship, so they're separate pictures.
	var bx := [118.0, 300.0]
	var neck_y := 12.0
	for i in 2:
		var rope_to: Vector2 = [_p(96, DECK_Y - 2), _p(300, 34)][i]
		for dx in [-14.0, 14.0]:
			_line([_p(bx[i] + dx * 0.4, neck_y - 2), rope_to + Vector2(dx, 0)], 1.0, Color("2a1d18"), -3)
		balloons.append(_sprite(["ship/balloon_a.png", "ship/balloon_b.png"][i], bx[i], neck_y, -4))

	# The ship itself: background art, slightly dimmed so the things players use stand out.
	ship_art.texture = _tex("ship/ship.png")
	ship_art.centered = false
	ship_art.position = _p(0, 0)
	ship_art.z_index = 0
	ship.add_child(ship_art)
	_apply_dim()

	# Ladders players climb: deck to wheelhouse, and deck down to the lower rooms.
	_ladder(LADDER_UP_X, WHEELHOUSE_Y, DECK_Y)
	_ladder(LADDER_DOWN_X, DECK_Y, LOWER_Y)

	# Things players use.
	_sprite("deck/wheel.png", 236, WHEELHOUSE_Y + 1)
	_sprite("deck/crank.png", 66, DECK_Y + 1)
	_sprite("deck/tank.png", 104, DECK_Y + 1)
	_sprite("deck/winch.png", 142, DECK_Y + 1)
	_sprite("deck/crank.png", 352, DECK_Y + 1)
	_sprite("deck/crate.png", 314, DECK_Y + 1)
	_sprite("deck/crate.png", 341, DECK_Y + 1)
	_sprite("deck/crate.png", 327, DECK_Y - 21)

	# Player.
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim in [["walk", "player/walk_east", 10.0], ["idle", "player/idle_east", 5.0],
			["climb", "player/climb_east", 9.0]]:
		var fr := _frames(anim[1])
		if fr.is_empty():
			continue
		sf.add_animation(anim[0])
		sf.set_animation_speed(anim[0], anim[2])
		for f in fr:
			sf.add_frame(anim[0], f)
	player.sprite_frames = sf
	player.centered = false
	player.position = _p(200, DECK_Y + 1).round()
	player.z_index = 3
	ship.add_child(player)
	_play("walk")


func _line(pts: Array, w: float, c: Color, z: int) -> void:
	var l := Line2D.new()
	l.points = PackedVector2Array(pts)
	l.width = w
	l.default_color = c
	l.z_index = z
	l.antialiased = false
	ship.add_child(l)


func _make_help() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	help.position = Vector2(12, 10)
	help.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	help.add_theme_constant_override("outline_size", 4)
	layer.add_child(help)


# ---------- running ----------

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom *= 1.15
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom /= 1.15
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_R:
				zoom = 2.0
				tilt_target = 0.0
			KEY_C:
				follow_player = not follow_player
			KEY_L:
				_set_climbing(not climbing)
			KEY_F:
				smooth = not smooth
				_apply_filter()
			KEY_D:
				dim = not dim
				_apply_dim()
			KEY_SPACE:
				walking_paused = not walking_paused
	zoom = clampf(zoom, 0.4, 8.0)


func _apply_filter() -> void:
	ship.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_NEAREST


func _apply_dim() -> void:
	ship_art.modulate = Color(0.82, 0.8, 0.84) if dim else Color.WHITE


func _set_climbing(on: bool) -> void:
	climbing = on
	if on:
		# Stand at the ladder up to the wheelhouse. The climb frames hold the ladder 10 px right of centre.
		player.position = _p(LADDER_UP_X - 10, DECK_Y + 1).round()
		player.flip_h = false
		climb_dir = -1.0
	else:
		player.position.y = _p(0, DECK_Y + 1).y


func _process(delta: float) -> void:
	t += delta
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_EQUAL):
		zoom = clampf(zoom * (1.0 + 1.2 * delta), 0.4, 8.0)
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_MINUS):
		zoom = clampf(zoom / (1.0 + 1.2 * delta), 0.4, 8.0)
	if Input.is_key_pressed(KEY_LEFT):
		tilt_target = clampf(tilt_target - 25.0 * delta, -25.0, 25.0)
	if Input.is_key_pressed(KEY_RIGHT):
		tilt_target = clampf(tilt_target + 25.0 * delta, -25.0, 25.0)
	tilt_deg = lerpf(tilt_deg, tilt_target, 1.0 - exp(-6.0 * delta))

	ship.rotation_degrees = tilt_deg + sin(t * 0.7) * 0.6
	ship.position = Vector2(0, sin(t * 0.9) * 3.0)

	# Balloons breathe a little: the game would swell and sag them with heat.
	for i in balloons.size():
		var s := 1.0 + 0.025 * sin(t * 1.3 + i * 1.7)
		balloons[i].scale = Vector2(s, 1.0 + (s - 1.0) * 1.4)

	_walk(delta)

	cam.zoom = Vector2(zoom, zoom)
	cam.position = player.global_position + Vector2(0, -20) if follow_player else ship.to_global(_p(205, 82))
	help.text = "Up/Down or wheel: zoom (%.2fx)   Left/Right: tip (%.0f°)   R: reset   C: follow player (%s)\nL: climbing (%s)   F: smooth filter (%s)   D: dim background (%s)   Space: pause walk" % [
		zoom, tilt_deg, _on(follow_player), _on(climbing), _on(smooth), _on(dim)]


func _on(b: bool) -> String:
	return "on" if b else "off"


func _walk(delta: float) -> void:
	if climbing:
		if player.animation != "climb":
			_play("climb")
		if walking_paused:
			player.pause()
			return
		if not player.is_playing():
			player.play()
		player.position.y += climb_dir * 14.0 * delta
		var top := _p(0, WHEELHOUSE_Y + 1).y
		var bottom := _p(0, DECK_Y + 1).y
		if player.position.y <= top:
			player.position.y = top
			climb_dir = 1.0
		elif player.position.y >= bottom:
			player.position.y = bottom
			climb_dir = -1.0
		return
	if walking_paused:
		if player.animation != "idle":
			_play("idle")
		return
	if idle_left > 0.0:
		idle_left -= delta
		if player.animation != "idle":
			_play("idle")
		if idle_left <= 0.0:
			walk_dir = -walk_dir
		return
	if player.animation != "walk":
		_play("walk")
	player.flip_h = walk_dir < 0.0
	player.position.x += walk_dir * 24.0 * delta
	var lo := _p(DECK_X.x + 30, 0).x
	var hi := _p(296, 0).x  # stop short of the crates
	if (walk_dir > 0.0 and player.position.x >= hi) or (walk_dir < 0.0 and player.position.x <= lo):
		player.position.x = clampf(player.position.x, lo, hi)
		idle_left = 1.5


# Frames of different animations come on different canvas sizes (climb is 64 px, the rest 48),
# so each keeps its own offset to stand on the same spot.
func _play(anim: String) -> void:
	if not anim_offsets.has(anim):
		var im := player.sprite_frames.get_frame_texture(anim, 0).get_image()
		anim_offsets[anim] = Vector2(-im.get_width() / 2.0, -_bottom(im))
	player.offset = anim_offsets[anim]
	player.play(anim)


# ---------- screenshots and contact sheet ----------

func _snap(name: String) -> void:
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://captures/%s.png" % name))


func _set_view(z: float, tilt: float, follow: bool, sm := false) -> void:
	zoom = z
	tilt_target = tilt
	tilt_deg = tilt
	follow_player = follow
	smooth = sm
	_apply_filter()


func _capture_all() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 800))
	await get_tree().create_timer(1.0).timeout
	_set_view(2.0, 0, false)
	await _snap("01-normal")
	_set_view(4.0, 0, true)
	await _snap("02-zoomed-in")
	_set_view(1.0, 0, false)
	await _snap("03-zoomed-out")
	_set_view(2.0, 12, false)
	await _snap("04-tipped")
	_set_view(4.0, 12, true)
	await _snap("05-tipped-zoomed-in")
	_set_view(4.0, 12, true, true)
	await _snap("06-tipped-zoomed-in-smooth")
	_set_view(2.6, 7, false)
	await _snap("07-odd-zoom-tipped")
	_set_climbing(true)
	player.position.y = _p(0, 140).y
	_set_view(4.0, 0, true)
	await _snap("08-climbing")
	_set_climbing(false)
	dim = false
	_apply_dim()
	_set_view(2.0, 0, false)
	await _snap("09-background-not-dimmed")
	await _contact_sheet()
	get_tree().quit()


func _contact_sheet() -> void:
	var groups := [
		["Concept art crop we gave PixelLab (name sign blanked; minimap, drone and figure painted out)", ["references/vessel-ship-crop.png"], 0.5],
		["Ship: converted to pixel art, then the sky cut away (400x274)", ["ship/ship.png"], 2.0],
		["Balloons: separate, so each side's lift can tip the ship", ["ship/balloon_a.png", "ship/balloon_b.png"], 2.0],
		["Things players use: wheel, tank, crate, crank, winch, ladder", ["deck/wheel.png", "deck/tank.png", "deck/crate.png", "deck/crank.png", "deck/winch.png", "deck/ladder.png"], 3.0],
		["Player: concept figure converted (style guide), then facing east and west", ["player/work/concept_figure_pixel.png", "player/rotations/east.png", "player/rotations/west.png"], 3.0],
		["Player: walk (east; west is the same flipped)", _list("player/walk_east"), 3.0],
		["Player: idle (east)", _list("player/idle_east"), 3.0],
		["Player: climb (side view, with its own short ladder recoloured to wood)", _list("player/climb_east"), 3.0],
		["Not used: background remover cut away most of the ship; pot-shaped tank; crate too big and angled", ["ship/work/bg_remover_failed.png", "deck/work/unused_pot_tank.png", "deck/work/unused_crate_big_angled.png"], 1.0],
	]
	var sv := SubViewport.new()
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(sv)
	var bg := ColorRect.new()
	bg.color = Color("2a2f45")
	sv.add_child(bg)
	var y := 16.0
	var width := 0.0
	for g in groups:
		var files: Array = (g[1] as Array).filter(func(f): return FileAccess.file_exists(art_dir.path_join(f)))
		if files.is_empty():
			continue
		var sc: float = g[2]
		var lab := Label.new()
		lab.text = g[0]
		lab.position = Vector2(16, y)
		lab.add_theme_color_override("font_color", Color("f2e6cf"))
		sv.add_child(lab)
		y += 28
		var x := 16.0
		var row_h := 0.0
		for f in files:
			var tx := _tex(f)
			var tr := Sprite2D.new()
			tr.texture = tx
			tr.centered = false
			tr.scale = Vector2(sc, sc)
			tr.position = Vector2(x, y)
			if sc < 1.0:
				tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			sv.add_child(tr)
			var cap := Label.new()
			cap.text = "%s  %dx%d" % [f.get_file(), tx.get_width(), tx.get_height()]
			cap.position = Vector2(x, y + tx.get_height() * sc + 2)
			cap.add_theme_font_size_override("font_size", 11)
			cap.add_theme_color_override("font_color", Color("b8bdd0"))
			sv.add_child(cap)
			x += maxf(tx.get_width() * sc, 120.0) + 16
			row_h = maxf(row_h, tx.get_height() * sc + 20)
		width = maxf(width, x)
		y += row_h + 14
	sv.size = Vector2i(int(width), int(y))
	bg.size = Vector2(sv.size)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png(art_dir.path_join("contact-sheet.png"))


func _list(folder: String) -> Array:
	var out := []
	var i := 0
	while FileAccess.file_exists(art_dir.path_join(folder).path_join("%d.png" % i)):
		out.append(folder.path_join("%d.png" % i))
		i += 1
	return out
