extends RefCounted
## The air in the storm, on a coarse grid. Each cell holds how rich it is in each gas, from 0 to 1. A few simple
## rules move it about: vents breathe gas out, each gas sorts by weight (foul air and ember gas sink, sweet air
## stays where it's made), the wind in each band carries it along, it spreads into the cells round it and slowly
## thins away, and scooping drains the cell the scoop is in. The grid wraps across the storm like everything else.
##
## Sweet air is the oxygen you breathe. Foul air is green and heavy, and spoils your oxygen if you scoop it into the
## tank. Ember gas pools deepest of all and burns far hotter than a current when it's scooped into the heat tank.

const T := preload("res://tuning.gd")
const Planet := preload("res://planet.gd")

## Each cell is this many units across and high. The bottom row starts at BOTTOM.
const CELL_W := 10.0
const CELL_H := 6.0
const BOTTOM := -78.0
const COLS := 42
const ROWS := 19

const GASES: Array[String] = ["oxygen", "foul", "ember"]
## How each gas behaves: rows a second it sinks, the height it settles at and sinks no further, how fast it thins
## away, and how fast it spreads. Foul air settles in the low band; ember gas lies on the cloud tops at the bottom.
const RULES: Dictionary[String, Dictionary] = {
	"oxygen": {"sink": 0.0, "rest": 0.0, "fade": 0.02, "spread": 0.8},
	"foul": {"sink": 0.12, "rest": -44.0, "fade": 0.012, "spread": 0.7},
	"ember": {"sink": 0.15, "rest": -56.0, "fade": 0.01, "spread": 0.7},
}
## Full richness, in what a scoop gathers a second: breathing time for sweet air, heat for ember gas.
const OXYGEN_FULL := 18.0
const EMBER_FULL := 16.0
## How stale a second of scooping full foul air makes the oxygen tank (0 to 1).
const FOUL_STALE := 0.25
## How much a second of scooping drains the cell it's in, at full richness.
const DRAIN := 0.5
## The wind in each band, units a second: high, middle, low.
const WIND: Array[float] = [0.5, -0.8, 0.6]
## Vents for the foul air and the ember gas, low in the storm: across, height, how much they breathe out, drift.
## The sweet air comes from the pockets the storm already has.
const VENTS: Array[Array] = [
	["foul", 110.0, -34.0, 1.2, 0.3], ["foul", 320.0, -38.0, 1.2, -0.3],
	["ember", 40.0, -52.0, 1.0, 0.2], ["ember", 250.0, -53.0, 1.0, -0.2],
]

var cells: Dictionary[String, PackedFloat32Array] = {}
var vents: Array[Dictionary] = []
var _tick: float = 0.0
const STEP := 0.25


func _init() -> void:
	for g: String in GASES:
		var a: PackedFloat32Array = PackedFloat32Array()
		a.resize(COLS * ROWS)
		cells[g] = a
	for v: Array in VENTS:
		vents.append({"gas": v[0], "x": v[1], "h": v[2], "rate": v[3], "drift": v[4]})


## Runs the air for a while straight away, so it looks lived in from the start.
func settle(storm: RefCounted, seconds: float = 90.0) -> void:
	var t: float = 0.0
	while t < seconds:
		_rules(storm, STEP)
		t += STEP


func step(storm: RefCounted, dt: float) -> void:
	for v: Dictionary in vents:
		v["x"] = float(v["x"]) + float(v["drift"]) * dt
	_tick += dt
	while _tick >= STEP:
		_tick -= STEP
		_rules(storm, STEP)


func _rules(storm: RefCounted, dt: float) -> void:
	# Vents breathe out. A pocket of sweet air keeps its own cell as rich as it is.
	for k: Variant in storm.pockets:
		var rich: float = clampf(k.air / OXYGEN_FULL, 0.0, 1.0)
		_feed("oxygen", k.x, k.h, rich, 2.0, dt)
		for off: Vector2 in [Vector2(-CELL_W, 0), Vector2(CELL_W, 0), Vector2(0, CELL_H), Vector2(0, -CELL_H)]:
			_feed("oxygen", k.x + off.x, k.h + off.y, rich * 0.6, 1.0, dt)
	for v: Dictionary in vents:
		_feed(String(v["gas"]), float(v["x"]), float(v["h"]), 1.0, float(v["rate"]), dt)
	for g: String in GASES:
		var a: PackedFloat32Array = cells[g]
		var r: Dictionary = RULES[g]
		var out: PackedFloat32Array = a.duplicate()
		var spread: float = float(r["spread"]) * dt * 0.25
		var sink: float = float(r["sink"]) * dt
		var rest: float = float(r["rest"])
		var keep: float = exp(-float(r["fade"]) * dt)
		for row: int in ROWS:
			var wind: float = WIND[_band(row)] * dt / CELL_W
			for col: int in COLS:
				var i: int = row * COLS + col
				var here: float = a[i]
				if here <= 0.0001:
					continue
				var moved: float = 0.0
				# Spreading into the cells round it.
				for n: int in _round(col, row):
					var share: float = here * spread
					out[n] += share
					moved += share
				# Carried along by the wind.
				var along: float = here * absf(wind)
				out[row * COLS + posmod(col + (1 if wind > 0.0 else -1), COLS)] += along
				moved += along
				# Sorting by weight: heavy gas sinks a row at a time.
				if sink > 0.0 and row > 0 and BOTTOM + float(row) * CELL_H > rest:
					var down: float = here * minf(sink, 0.9)
					out[i - COLS] += down
					moved += down
				out[i] -= moved
		for i: int in out.size():
			out[i] = clampf(out[i] * keep, 0.0, 1.0)
		cells[g] = out


## Pushes a cell towards being "rich", at a rate.
func _feed(gas: String, x: float, h: float, rich: float, rate: float, dt: float) -> void:
	var i: int = _index(x, h)
	if i < 0:
		return
	var a: PackedFloat32Array = cells[gas]
	a[i] = minf(1.0, a[i] + maxf(0.0, rich - a[i]) * minf(1.0, rate * dt))
	cells[gas] = a


func _band(row: int) -> int:
	var h: float = BOTTOM + (float(row) + 0.5) * CELL_H
	return clampi(Planet.band_at(h) - 1, 0, WIND.size() - 1)


func _round(col: int, row: int) -> Array[int]:
	var out: Array[int] = [row * COLS + posmod(col - 1, COLS), row * COLS + posmod(col + 1, COLS)]
	if row > 0:
		out.append((row - 1) * COLS + col)
	if row < ROWS - 1:
		out.append((row + 1) * COLS + col)
	return out


func _index(x: float, h: float) -> int:
	var row: int = int(floor((h - BOTTOM) / CELL_H))
	if row < 0 or row >= ROWS:
		return -1
	var col: int = posmod(int(floor(fposmod(x, T.STORM_WIDTH) / CELL_W)), COLS)
	return row * COLS + col


## How rich the air is in one gas here, from 0 to 1, smoothed between cells.
func rich(gas: String, x: float, h: float) -> float:
	var fx: float = fposmod(x, T.STORM_WIDTH) / CELL_W - 0.5
	var fy: float = (h - BOTTOM) / CELL_H - 0.5
	if fy < -0.5 or fy > float(ROWS) - 0.5:
		return 0.0
	var c0: int = int(floor(fx))
	var r0: int = clampi(int(floor(fy)), 0, ROWS - 1)
	var r1: int = clampi(r0 + 1, 0, ROWS - 1)
	var tx: float = fx - floor(fx)
	var ty: float = clampf(fy - float(r0), 0.0, 1.0)
	var a: PackedFloat32Array = cells[gas]
	var top: float = lerpf(a[r1 * COLS + posmod(c0, COLS)], a[r1 * COLS + posmod(c0 + 1, COLS)], tx)
	var low: float = lerpf(a[r0 * COLS + posmod(c0, COLS)], a[r0 * COLS + posmod(c0 + 1, COLS)], tx)
	return lerpf(low, top, ty)


## Scooping takes gas out of the cell it's in.
func drain(gas: String, x: float, h: float, amount: float) -> void:
	var i: int = _index(x, h)
	if i < 0:
		return
	var a: PackedFloat32Array = cells[gas]
	a[i] = maxf(0.0, a[i] - amount)
	cells[gas] = a


## A picture of the grid for the storm view: red is sweet air, green foul air, blue ember gas. The bottom row is at
## the bottom of the picture.
func image() -> Image:
	var img: Image = Image.create(COLS, ROWS, false, Image.FORMAT_RGBA8)
	var o: PackedFloat32Array = cells["oxygen"]
	var f: PackedFloat32Array = cells["foul"]
	var e: PackedFloat32Array = cells["ember"]
	for row: int in ROWS:
		for col: int in COLS:
			var i: int = row * COLS + col
			img.set_pixel(col, ROWS - 1 - row, Color(o[i], f[i], e[i], 1.0))
	return img
