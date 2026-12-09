extends Node2D
## A shield round the ship. Call raise(), hit(world_point) and drop(). It frees itself when it's gone.
## The look is ported from Sprite Fusion's MIT-licensed "shield" effect; see shield.gdshader.

const SHADER := preload("res://effects/shield.gdshader")

## How big the ball is, in world units, and how big one chunky pixel is.
var size: Vector2 = Vector2(1500, 1000)
var pixel: float = 4.0

var _t: float = 0.0
var _gone: float = 100000.0
var _hits: Array[Vector3] = []
var _mat: ShaderMaterial = ShaderMaterial.new()
static var _white: ImageTexture = null


func _ready() -> void:
	if _white == null:
		var im: Image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(im)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat.shader = SHADER
	_mat.set_shader_parameter("pixels", (size / pixel).floor())
	material = _mat
	for i: int in 6:
		_hits.append(Vector3.ZERO)


func raise() -> void:
	_t = 0.0
	_gone = 100000.0


func drop() -> void:
	_gone = minf(_gone, _t)


func is_up() -> bool:
	return _t < _gone


## Something struck it here (in this node's own space). A bright ring spreads from the spot.
func hit(at: Vector2) -> void:
	var u: float = clampf(at.x / (size.x * 0.5), -1.0, 1.0)
	var v: float = clampf(-at.y / (size.y * 0.5), -1.0, 1.0)
	var lat: float = asin(v)
	var lon: float = asin(clampf(u / maxf(0.05, cos(lat)), -1.0, 1.0))
	_hits.pop_front()
	_hits.append(Vector3(lon, lat, maxf(_t, 0.001)))


func _process(dt: float) -> void:
	_t += dt
	_mat.set_shader_parameter("t", _t)
	_mat.set_shader_parameter("gone", _gone)
	_mat.set_shader_parameter("hits", _hits)
	if _t > _gone + 1.2:
		queue_free()
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_white, Rect2(-size * 0.5, size), false)
