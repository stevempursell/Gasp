extends Node2D
# A small preview of the PixelLab test art. Not the game.
# It puts the ship pieces together, walks the player along the deck over a sky gradient,
# and lets you zoom and tip the ship to see how the pixel art holds up.
#
# Keys: Up/Down or mouse wheel = zoom, Left/Right = tip the ship, R = reset,
#       C = camera follows the player, L = climbing on/off, F = smooth filtering on/off,
#       Space = pause the walk.
# Run with "-- --capture" to save screenshots and the contact sheet, then quit.

const BAYS := 4  # how many lamp bays in the lower deck (the drawn hull had 1)

var art_dir := ""
var ship := Node2D.new()
var cam := Camera2D.new()
var player := AnimatedSprite2D.new()
var balloons: Array[Sprite2D] = []
var help := Label.new()

var deck_y := 0.0
var deck_left := 0.0
var deck_right := 0.0
var hull_size := Vector2.ZERO

var zoom := 1.5
var tilt_deg := 0.0
var tilt_target := 0.0
var follow_player := false
var climbing := false
var smooth := false
var walking_paused := false
var walk_dir := 1.0
var idle_left := 0.0
var t := 0.0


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


# Lowest row with an opaque pixel (so things stand on their feet, not on empty canvas).
func _bottom(im: Image) -> int:
	return im.get_used_rect().end.y


# ---------- building ----------

func _make_sky() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 0.8, 1.0])
	g.colors = PackedColorArray([
		Color("23284f"), Color("4d5d97"), Color("b98a9a"), Color("eea36d")])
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


func _sprite(rel: String, pos: Vector2, z := 0) -> Sprite2D:
	# Places an image so that `pos` is the middle of its lowest opaque row.
	var im := _img(rel)
	var s := Sprite2D.new()
	if im == null:
		push_warning("missing art: " + rel)
		return s
	s.texture = ImageTexture.create_from_image(im)
	s.centered = false
	s.offset = Vector2(-im.get_width() / 2.0, -_bottom(im))
	s.position = pos.round()
	s.z_index = z
	ship.add_child(s)
	return s


func _build_ship() -> void:
	# The hull is put together from three pieces: bow, a lamp bay repeated, and stern.
	var bow := _img("ship/hull_bow.png")
	var bay := _img("ship/hull_bay.png")
	var stern := _img("ship/hull_stern.png")
	var w := bow.get_width() + bay.get_width() * BAYS + stern.get_width()
	var hull_im := Image.create(w, bow.get_height(), false, Image.FORMAT_RGBA8)
	var x0 := 0
	for piece in [bow] + Array(range(BAYS).map(func(_i): return bay)) + [stern]:
		hull_im.blit_rect(piece, Rect2i(Vector2i.ZERO, piece.get_size()), Vector2i(x0, 0))
		x0 += piece.get_width()
	hull_size = Vector2(hull_im.get_size())
	# Find the flat deck: the top opaque row in the middle, and how far it stays flat.
	var mid := int(hull_size.x / 2)
	deck_y = _top_at(hull_im, mid)
	deck_left = mid
	while deck_left > 0 and absf(_top_at(hull_im, int(deck_left) - 1) - deck_y) <= 2:
		deck_left -= 1
	deck_right = mid
	while deck_right < hull_size.x - 1 and absf(_top_at(hull_im, int(deck_right) + 1) - deck_y) <= 2:
		deck_right += 1

	# Ship origin is the middle of the deck, so tipping turns around the deck.
	var o := Vector2(-hull_size.x / 2, -deck_y)
	var hull := Sprite2D.new()
	hull.texture = ImageTexture.create_from_image(hull_im)
	hull.centered = false
	hull.position = o
	hull.z_index = 2
	ship.add_child(hull)

	var dl := o.x + deck_left
	var dr := o.x + deck_right
	var deck := 1.0  # one pixel down so feet sit on the planks, not above them

	# Spar and ropes for the balloons (drawn with plain lines, not PixelLab art).
	var spar_y := -150.0
	_line([Vector2(dl - 10, spar_y), Vector2(dr + 10, spar_y)], 3.0, Color("6b4428"), -2)
	for x in [dl + 160.0, dr - 40.0]:
		_line([Vector2(x, spar_y), Vector2(x, deck)], 4.0, Color("5a3a22"), -2)

	# Balloons: separate images, so the game can swell and sag them.
	var bx := [dl + (dr - dl) * 0.27, dl + (dr - dl) * 0.73]
	var names := ["ship/balloon_a.png", "ship/balloon_b.png"]
	for i in 2:
		var rel: String = names[i] if FileAccess.file_exists(art_dir.path_join(names[i])) else names[0]
		var b := _sprite(rel, Vector2(bx[i], spar_y - 18), -3)
		balloons.append(b)
		_line([Vector2(bx[i] - 10, spar_y - 22), Vector2(bx[i] - 6, spar_y)], 1.0, Color("3a2a1c"), -2)
		_line([Vector2(bx[i] + 10, spar_y - 22), Vector2(bx[i] + 6, spar_y)], 1.0, Color("3a2a1c"), -2)

	# Deck pieces.
	var ws := _sprite("ship/workshop.png", Vector2(dl + 74, deck), 0)
	var ws_right := ws.position.x + ws.texture.get_width() / 2.0
	var rail := _img("deck/railing.png")
	if rail:
		var rt := ImageTexture.create_from_image(rail)
		var x := ws_right
		while x < dr - 4:
			var r := Sprite2D.new()
			r.texture = rt
			r.centered = false
			r.region_enabled = true
			r.region_rect = Rect2(0, 0, minf(rail.get_width(), dr - 4 - x), rail.get_height())
			r.position = Vector2(x, deck - _bottom(rail)).round()
			r.z_index = -1
			ship.add_child(r)
			x += rail.get_width()
	_sprite("deck/tank.png", Vector2(ws_right + 40, deck), 1)
	_sprite("deck/wheel.png", Vector2(ws_right + 110, deck), 1)
	_sprite("deck/crate.png", Vector2(dr - 70, deck), 1)
	_sprite("deck/crate.png", Vector2(dr - 40, deck), 1)
	_sprite("deck/crate.png", Vector2(dr - 55, deck - 27), 1)

	# Player.
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim in [["walk", "player/walk_east", 10.0], ["idle", "player/idle_east", 5.0],
			["climb", "player/climb_north", 8.0]]:
		var fr := _frames(anim[1])
		if fr.is_empty():
			continue
		sf.add_animation(anim[0])
		sf.set_animation_speed(anim[0], anim[2])
		for f in fr:
			sf.add_frame(anim[0], f)
	if not sf.has_animation("idle"):
		sf.add_animation("idle")
		sf.add_frame("idle", _tex("player/rotations/east.png"))
	player.sprite_frames = sf
	var east := _img("player/rotations/east.png")
	player.centered = false
	player.offset = Vector2(-east.get_width() / 2.0, -_bottom(east))
	player.position = Vector2(dl + (dr - dl) * 0.3, deck).round()
	player.z_index = 3
	player.play("walk")
	ship.add_child(player)
	deck_left = dl
	deck_right = dr


func _top_at(im: Image, x: int) -> float:
	for y in im.get_height():
		if im.get_pixel(x, y).a > 0.5:
			return y
	return im.get_height()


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
				zoom = 1.5
				tilt_target = 0.0
			KEY_C:
				follow_player = not follow_player
			KEY_L:
				climbing = not climbing
			KEY_F:
				smooth = not smooth
				_apply_filter()
			KEY_SPACE:
				walking_paused = not walking_paused
	zoom = clampf(zoom, 0.4, 8.0)


func _apply_filter() -> void:
	var f := CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_NEAREST
	ship.texture_filter = f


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

	# Gentle sway and bob, plus the tip.
	ship.rotation_degrees = tilt_deg + sin(t * 0.7) * 0.6
	ship.position = Vector2(0, sin(t * 0.9) * 3.0)

	# Balloons breathe a little: the game would swell and sag them with heat.
	for i in balloons.size():
		var s := 1.0 + 0.025 * sin(t * 1.3 + i * 1.7)
		balloons[i].scale = Vector2(s, 1.0 + (s - 1.0) * 1.4)

	_walk(delta)

	cam.zoom = Vector2(zoom, zoom)
	cam.position = player.global_position + Vector2(0, -24) if follow_player else ship.to_global(Vector2(0, -60))
	cam.rotation = 0.0
	help.text = "Up/Down or wheel: zoom (%.2fx)   Left/Right: tip (%.0f°)   R: reset   C: follow player (%s)\nL: climbing (%s)   F: smooth filter (%s)   Space: pause walk" % [
		zoom, tilt_deg, "on" if follow_player else "off", "on" if climbing else "off", "on" if smooth else "off"]


func _walk(delta: float) -> void:
	if climbing and player.sprite_frames.has_animation("climb"):
		if player.animation != "climb":
			_play("climb")
		player.flip_h = false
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
	player.position.x += walk_dir * 32.0 * delta
	var lo := deck_left + 24.0
	var hi := deck_right - 95.0
	if (walk_dir > 0.0 and player.position.x >= hi) or (walk_dir < 0.0 and player.position.x <= lo):
		player.position.x = clampf(player.position.x, lo, hi)
		idle_left = 1.5


# ---------- screenshots and contact sheet ----------

func _snap(name: String) -> void:
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.save_png(ProjectSettings.globalize_path("res://captures/%s.png" % name))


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
	_set_view(1.5, 0, false)
	await _snap("01-normal")
	_set_view(4.0, 0, true)
	await _snap("02-zoomed-in")
	_set_view(0.75, 0, false)
	await _snap("03-zoomed-out")
	_set_view(1.5, 12, false)
	await _snap("04-tipped")
	_set_view(4.0, 12, true)
	await _snap("05-tipped-zoomed-in")
	_set_view(4.0, 12, true, true)
	await _snap("06-tipped-zoomed-in-smooth")
	_set_view(2.3, 7, false)
	await _snap("07-odd-zoom-tipped")
	climbing = true
	_set_view(4.0, 0, true)
	await _snap("08-climbing")
	climbing = false
	await _contact_sheet()
	get_tree().quit()


func _contact_sheet() -> void:
	var groups := [
		["Player: facing (south, east, north, west)", ["player/rotations/south.png", "player/rotations/east.png",
			"player/rotations/north.png", "player/rotations/west.png"]],
		["Player: walk (east; west is the same flipped)", _list("player/walk_east")],
		["Player: idle (east)", _list("player/idle_east")],
		["Player: climb (back view; draws its own ladder)", _list("player/climb_north")],
		["Ship: hull as drawn (lower deck, hold at right)", ["ship/hull.png"]],
		["Ship: hull cut into bow, lamp bay (repeat it), stern", ["ship/hull_bow.png", "ship/hull_bay.png", "ship/hull_stern.png"]],
		["Ship: workshop room, balloons", ["ship/workshop.png", "ship/balloon_a.png", "ship/balloon_b.png"]],
		["Deck pieces: railing, tank, wheel, crate", ["deck/railing.png", "deck/tank.png", "deck/wheel.png", "deck/crate.png"]],
		["Not used: first climb try (arms barely move)", _list("player/rejected/climb_north_first_try")],
		["Not used: workshop tries (drawn at an angle; see-through back wall)", ["ship/rejected/workshop_angled.png", "ship/rejected/workshop_see_through.png"]],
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
	var sc := 2.0
	for g in groups:
		var files: Array = (g[1] as Array).filter(func(f): return FileAccess.file_exists(art_dir.path_join(f)))
		if files.is_empty():
			continue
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
			sv.add_child(tr)
			var cap := Label.new()
			cap.text = "%s  %dx%d" % [f.get_file(), tx.get_width(), tx.get_height()]
			cap.position = Vector2(x, y + tx.get_height() * sc + 2)
			cap.add_theme_font_size_override("font_size", 11)
			cap.add_theme_color_override("font_color", Color("b8bdd0"))
			sv.add_child(cap)
			x += maxf(tx.get_width() * sc, 110.0) + 16
			row_h = maxf(row_h, tx.get_height() * sc + 20)
		width = maxf(width, x)
		y += row_h + 14
	sv.size = Vector2i(int(width), int(y))
	bg.size = Vector2(sv.size)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := sv.get_texture().get_image()
	im.save_png(art_dir.path_join("contact-sheet.png"))


func _list(folder: String) -> Array:
	var out := []
	var i := 0
	while FileAccess.file_exists(art_dir.path_join(folder).path_join("%d.png" % i)):
		out.append(folder.path_join("%d.png" % i))
		i += 1
	return out


# Frames of different animations come on different canvas sizes (climb is 84 px),
# so each keeps its own offset to stand on the same spot.
var anim_offsets := {}

func _play(anim: String) -> void:
	if not anim_offsets.has(anim):
		var f: Texture2D = player.sprite_frames.get_frame_texture(anim, 0)
		var im := f.get_image()
		anim_offsets[anim] = Vector2(-im.get_width() / 2.0, -_bottom(im))
	player.offset = anim_offsets[anim]
	player.play(anim)
