extends "res://yard.gd"
## What you see when you use a room on the ship you built. Every room has the same screen: what it is, what it adds to
## her, and a list of what you can do there. Most rooms work by themselves, so their list is empty. The map room's chart
## takes the place of its picture. It's chosen from and closed the same way as the shipwright's counter.

const Stats := preload("res://stats.gd")
const Chart := preload("res://chart.gd")
const View := preload("res://ship_view.gd")
const WIDE := 1000.0
const LEFT := 640.0
const LOW := 50.0
const MOST := 5

var room: String = ""            # Such as "map_d".
var now: Dictionary = {}         # Her numbers, all together.
var chart: Chart
var _first: int = 0


func _ready() -> void:
	super()
	chart = Chart.new()
	chart.visible = false
	add_child(chart)
	chart.custom_minimum_size = Vector2.ZERO
	chart.size = Vector2(LEFT, 230)


func choose() -> void:
	if rows.is_empty():
		closed.emit()
	else:
		super()


func _process(delta: float) -> void:
	super(delta)
	if chart != null and chart.visible:
		chart.look = int(String(rows[pick]["do"]).get_slice(":", 1)) if pick < rows.size() and String(rows[pick]["do"]).begins_with("aim:") else -1
		chart.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.07, 0.78))
	_rects.clear()
	var maps: bool = room.begins_with("map_")
	# Tall enough for her numbers, or for the list if that's longer.
	var board: Vector2 = Vector2(WIDE, maxf(500.0, (294.0 if maps else 268.0) + mini(rows.size(), MOST) * (LOW + 7.0) + 50.0))
	var s: float = minf(1.0, minf(size.x / (board.x + 40.0), size.y / (board.y + 40.0)))
	var origin: Vector2 = _fit(board)
	_words(title, Vector2(GAP, 8.0), 26, GOLD)
	var y: float = 52.0
	chart.visible = maps
	if maps:
		chart.position = origin + Vector2(GAP, y) * s
		chart.scale = Vector2.ONE * s
		y += 242.0
	else:
		var pic: Rect2 = Rect2(GAP, y, 220, 200)
		draw_rect(pic.grow(3.0), INK)
		draw_texture_rect(View.picture("rooms/" + room), pic, false)
		_words(line, Vector2(GAP + 240.0, y), 17, PAPER, LEFT - 240.0)
		y += 216.0
	# What you can do here.
	_first = clampi(_first, maxi(0, pick - MOST + 1), pick)
	for i: int in rows.size():
		if i < _first or i >= _first + MOST:
			_rects.append(Rect2())
			continue
		var r: Dictionary = rows[i]
		var box: Rect2 = Rect2(GAP, y, LEFT, LOW)
		_rects.append(Rect2(origin + box.position * s, box.size * s))
		if pick == i:
			draw_rect(box.grow(3.0), GOLD if int(_t * 2.0) % 2 == 0 else BRASS)
		draw_rect(box.grow(1.0), INK)
		var ready: bool = bool(r["ready"])
		draw_rect(box, Color("3a3346") if ready else Color("2a2632"))
		_words(String(r["title"]), box.position + Vector2(12, 3), 17, GOLD if ready else Color(GOLD, 0.45))
		_words(String(r["words"]), box.position + Vector2(12, 26), 14, Color(PAPER, 0.9 if ready else 0.5), LEFT - 24.0)
		y += LOW + 7.0
	if rows.size() > MOST:
		_words("%d of %d" % [pick + 1, rows.size()], Vector2(GAP + LEFT - 100.0, 18.0), 14, Color(PAPER, 0.7), 100.0, HORIZONTAL_ALIGNMENT_RIGHT)
	# Her numbers, with what this room gives beside them.
	var x: float = LEFT + GAP * 3.0
	draw_rect(Rect2(x - GAP, 52, 2, board.y - 120.0), Color(BRASS, 0.5))
	_words("Your ship", Vector2(x, 14), 18, GOLD)
	_words("this room", Vector2(x, 18), 13, Color(PAPER, 0.7), board.x - x - GAP, HORIZONTAL_ALIGNMENT_RIGHT)
	Stats.draw(self, _font, Vector2(x, 54), board.x - x - GAP, now, Stats.of(room), 29.0)
	var hint: String = "%s: close" % back_word if rows.is_empty() else "%s: choose     %s: close" % [ok_word, back_word]
	_words(note if note != "" else hint, Vector2(GAP, board.y - 32.0), 16, GOLD if note != "" else PAPER, board.x - GAP * 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
