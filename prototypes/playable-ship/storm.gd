extends RefCounted
## The weather you steer through: hot currents to scoop up, and rough patches to avoid.
##
## Every piece of weather has a place and drifts steadily, so players can always see it coming.
## Nothing here is random. The storm repeats far out of sight, so it never runs out.

const T := preload("res://tuning.gd")
const Planet := preload("res://planet.gd")

class Current:
	var x: float
	var h: float
	var half: float
	var thick: float
	var heat: float
	var usual: float      # Its heat in the sky round the city.
	var drift: float
	var phase: float

class Patch:
	var x: float
	var h: float
	var r: float
	var usual: float      # Its size in the sky round the city.
	var drift: float
	var home: float
	var phase: float

## A pocket of good air. "kind" is there for the other air types to come.
class Pocket:
	var x: float
	var h: float
	var home: float
	var r: float
	var drift: float
	var air: float
	var usual: float      # How rich it is in the sky round the city.
	var phase: float
	var kind: String = "oxygen"

## A stream of fire ice falling through the dark under the fire.
class Stream:
	var x: float
	var half: float
	var drift: float
	var rich: float
	var phase: float

var streams: Array[Stream] = []
var pockets: Array[Pocket] = []
## The air on a coarse grid (air_grid.gd), in the open sky. Without it, the pockets are the only air.
var grid: RefCounted = null
var currents: Array[Current] = []
var patches: Array[Patch] = []
var time: float = 0.0


func _init() -> void:
	for i: int in T.CURRENTS.size():
		var row: Array = T.CURRENTS[i]
		var c: Current = Current.new()
		c.x = row[0]
		c.h = row[1]
		c.half = row[2]
		c.thick = row[3]
		c.heat = row[4]
		c.usual = c.heat
		c.drift = row[5]
		c.phase = float(i) * 1.9
		currents.append(c)
	for i: int in T.POCKETS.size():
		var row: Array = T.POCKETS[i]
		var k: Pocket = Pocket.new()
		k.x = row[0]
		k.home = row[1]
		k.h = k.home
		k.r = row[2]
		k.drift = row[3]
		k.air = row[4]
		k.usual = k.air
		k.phase = float(i) * 1.3
		pockets.append(k)
	for i: int in T.PATCHES.size():
		var row: Array = T.PATCHES[i]
		var p: Patch = Patch.new()
		p.x = row[0]
		p.home = row[1]
		p.h = p.home
		p.r = row[2]
		p.usual = p.r
		p.drift = row[3]
		p.phase = float(i) * 2.3
		patches.append(p)

	for i: int in Planet.STREAMS.size():
		var row: Array = Planet.STREAMS[i]
		var s: Stream = Stream.new()
		s.x = row[0]
		s.half = row[1]
		s.drift = row[2]
		s.rich = row[3]
		s.phase = float(i) * 1.7
		streams.append(s)


func step(dt: float) -> void:
	time += dt
	for s: Stream in streams:
		s.x += s.drift * dt
	for c: Current in currents:
		c.x += c.drift * dt
	for k: Pocket in pockets:
		k.x += k.drift * dt
		k.h = k.home + sin(time * 0.22 + k.phase) * 2.0
	for p: Patch in patches:
		p.x += p.drift * dt
		p.h = p.home + sin(time * 0.3 + p.phase) * 2.5
	if grid != null:
		grid.step(self, dt)


## In the open sky, each stretch has weather of its own (planet.gd's SKIES). The storm repeats, so what each piece of it is
## like depends on where the one nearest the ship is.
var stretches: bool = false

## How quiet the storm's gone round the ship on the night it opens (night.gd), from 0 to 1.
var hush: float = 0.0

func look_from(x: float) -> void:
	if not stretches:
		return
	for c: Current in currents:
		c.heat = c.usual * float(Planet.sky("heat", x + gap(x, c.x)))
	for k: Pocket in pockets:
		k.air = k.usual * float(Planet.sky("air", x + gap(x, k.x)))
	for p: Patch in patches:
		p.r = p.usual * float(Planet.sky("rough", x + gap(x, p.x))) * maxf(0.001, 1.0 - hush)


## One thing about the sky here, or 1 where every stretch is the same.
func sky(what: String, x: float) -> float:
	return (float(Planet.sky(what, x)) if stretches else 1.0) * (1.0 - hush if what in ["strike", "rain", "foul"] else 1.0)


## How far it is from one place across to another, the short way around.
static func gap(from: float, to: float) -> float:
	return wrapf(to - from, -T.STORM_WIDTH * 0.5, T.STORM_WIDTH * 0.5)


## How high the middle of a current is. "along" is how far you are from its centre.
func current_height(c: Current, along: float) -> float:
	return c.h + sin(along * TAU / T.CURRENT_WAVE + c.phase + time * 0.2) * T.CURRENT_SWAY


func current_thickness(c: Current, along: float) -> float:
	var k: float = along / c.half
	return c.thick * sqrt(maxf(0.0, 1.0 - k * k))


## How much good air a scoop would gather here each second, in seconds of breathing. Thickest in a pocket's middle.
func air_at(x: float, h: float) -> float:
	if Planet.core(h) > 0.0:
		return Planet.core(h) * CORE_AIR
	if grid != null:
		return grid.rich("oxygen", x, h) * grid.OXYGEN_FULL
	var best: float = 0.0
	for k: Pocket in pockets:
		var off: float = Vector2(gap(k.x, x), h - k.h).length() / k.r
		best = maxf(best, k.air * clampf((1.0 - off) * 2.5, 0.0, 1.0))
	return best


## How foul the air is here, from 0 to 1.
func foul_at(x: float, h: float) -> float:
	return minf(1.0, grid.rich("foul", x, h) * sky("foul", x)) if grid != null else 0.0


## How far a stream has bent to one side, at a height.
func stream_bend(s: Stream, h: float) -> float:
	return sin(h * 0.09 + time * 0.25 + s.phase) * Planet.STREAM_BEND


## How thick the fire ice is falling here, from 0 to 1.
func ice_at(x: float, h: float) -> float:
	if h > Planet.STREAM_TOP:
		return 0.0
	var best: float = 0.0
	for s: Stream in streams:
		var off: float = absf(gap(s.x + stream_bend(s, h), x)) / s.half
		best = maxf(best, s.rich * clampf((1.0 - off) * 1.8, 0.0, 1.0))
	# None of it gets down as far as the core.
	return best * clampf((Planet.STREAM_TOP - h) / 6.0, 0.0, 1.0) * (1.0 - hush) * (1.0 - Planet.core(h))


## How thick the diamonds are falling at a height, from 0 to 1.
func gems_at(h: float) -> float:
	return Planet.core(h)


## The core's warm, and the air's good, so there's always enough of both to get out again on.
const CORE_HEAT := 4.0
const CORE_AIR := 8.0

## How much heat a scoop would gather here each second.
func heat_at(x: float, h: float) -> float:
	var best: float = T.FLOOR_HEAT * clampf((T.FLOOR_TOP - h) / 5.0, 0.0, 1.0) * clampf((h - Planet.FIRE_ENDS) / 3.0, 0.0, 1.0)
	best = maxf(best, CORE_HEAT * Planet.core(h))
	if grid != null:
		# Ember gas burns far hotter than any current.
		best += grid.rich("ember", x, h) * grid.EMBER_FULL
	for c: Current in currents:
		var along: float = gap(c.x, x)
		if absf(along) >= c.half:
			continue
		var off: float = absf(h - current_height(c, along)) / maxf(0.01, current_thickness(c, along))
		best = maxf(best, c.heat * clampf((1.0 - off) * 2.5, 0.0, 1.0))
	return best
