extends CanvasLayer
## The game's own splash, shown for a moment after the studio's boot splash and then faded into the title screen.
## Any key, button or click skips it. It swallows that press, so nothing on the menu behind it fires by accident.

const HOLD := 1.4
const FADE := 0.7
const QUICK := 0.2

var _card: Control
var _leaving: bool = false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_card = Control.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)
	var back: ColorRect = ColorRect.new()
	back.color = Color(0.16, 0.24, 0.38, 1)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(back)
	var art: TextureRect = TextureRect.new()
	art.texture = load("res://pictures/brand/splash.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(art)
	get_tree().create_timer(HOLD, true).timeout.connect(func() -> void: _leave(FADE))


func _input(event: InputEvent) -> void:
	if _leaving: return
	var pressed: bool = (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton) \
			and event.is_pressed()
	if pressed:
		get_viewport().set_input_as_handled()
		_leave(QUICK)


func _leave(secs: float) -> void:
	if _leaving: return
	_leaving = true
	var tween: Tween = create_tween()
	tween.tween_property(_card, "modulate:a", 0.0, secs)
	tween.tween_callback(queue_free)
