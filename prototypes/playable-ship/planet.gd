extends RefCounted
## What this planet is like on the way down: its bands, the fire, and the dark under it. A second planet would be
## another set of these. The weather above the fire is still in tuning.gd (CURRENTS, POCKETS, PATCHES).
##
## The fire is where a ship with no heat comes to rest, and the scoop always finds some there, so nobody's ever stuck.
## Only a ship with a sinking weight (design.gd) can go on down through it. Haul the weight up and she floats back.

## The bands, from the top. "below" is the height each starts at, and "say" is what you're told the first time.
const BANDS: Array[Dictionary] = [
	{"below": 22.0},
	{"below": -8.0, "say": "You're down in the second band. The currents run hotter here and the pockets hold more air, but the rough patches crowd closer."},
	{"below": -40.0, "say": "This is the third band, where the currents run white. Nothing above fills a tank this fast, and nothing above hits this hard."},
	{"below": -118.0, "say": "We're through the fire and it's gone quiet. That's fire ice coming down over there: frozen gas that burns. The scoop will catch it, but it'll stave her in if we sit under it for long."},
]
## Where the fire ends. Under this there's no heat to scoop and no air. It has to be lower than any ship's scoop can hang
## when she's resting in the fire, or she could be stranded there.
const FIRE_ENDS := -118.0
## The deepest a sinking weight takes her.
const GROUND := -175.0
## How far down the core is. Nothing gets there but on the night the storm opens (night.gd).
const CORE := -300.0
## You can start letting the weight out once she's this near to where she comes to rest with no heat.
const SINK_NEAR := 10.0
## Below this, the wrecks under the fire start to be put there.
const RESTING_FROM := -80.0
const SINK_TIME := 7.0           # Seconds to let all the chain out...
const HAUL_TIME := 6.0           # ...and to wind it all back in.

## The streams of falling fire ice, which is frozen methane: across, half their width, drift, and how thick they come down. They repeat with
## the storm, every STORM_WIDTH.
const STREAMS: Array[Array] = [
	[55.0, 9.0, 0.35, 0.8], [165.0, 7.0, -0.3, 0.6], [270.0, 12.0, 0.25, 1.0], [370.0, 8.0, -0.4, 0.7],
]
const STREAM_TOP := -120.0
const STREAM_BEND := 3.0         # How far each one wanders from side to side.
const STREAM_FILL := 0.14        # Lumps a second into the scoop, in the thick of the thickest.
const ICE_HEAT := 6.0            # The heat one lump gives, burned in the tank. It's the only heat down here.
## Diamonds come down all through the core, and nowhere else. This many a second go in the scoop.
const GEM_FILL := 0.7
const STREAM_HURT := 0.075       # How fast they wear the hull down, on the same scale as a rough patch.

## The wrecks that lie down there: how many near you at once, how high they lie, and how far off a new one can be.
const RESTING_MAX := 2
const RESTING_AT: Array[float] = [-160.0, -138.0]
const RESTING_OFF: Array[float] = [70.0, 170.0]
const RESTING_APART := 60.0      # They never lie nearer each other than this.
const RESTING_CLEAR := 15.0      # And there has to be this much more than that, or she waits for a better spot.
const RESTING_FAR := 380.0       # Further off than this, one you haven't touched is forgotten.
## A wreck you saw go down is lying there under where she sank, with everything still aboard. This many are kept.
const SUNK_KEPT := 3
const RESTING_FOUND: Array[String] = [
	"She came down through the fire, and it's burned her paint off. Nobody's touched her since.",
	"She's lying quite still, with fire ice piled up along her rails, still burning blue.",
	"Whatever sinks up there ends up down here. This one's been here a long time.",
]


## How near a height is to the light of the core, from 0 to 1.
static func core(height: float) -> float:
	return smoothstep(0.0, 1.0, clampf((CORE + 90.0 - height) / 70.0, 0.0, 1.0))


# --- The fast winds, high over the weather ---

## Two rivers of wind, one over the other: "from" and "to" are the heights each runs between, and "way" is 1 for east and -1 for west.
## They push any ship a little. With a sail let out they carry her.
## Both are clear over the top of every town, with room for a ship's hull, so nothing's ever in the way (the check "kite" measures it).
const WINDS: Array[Dictionary] = [
	{"key": "east", "from": 112.0, "to": 127.0, "way": 1.0},
	{"key": "west", "from": 132.0, "to": 147.0, "way": -1.0},
]
const WIND_EDGE := 4.0           # How far in from its edge a wind reaches its full strength.
const WIND_BARE := 1.5           # What it adds to a ship with no sail out, in units a second...
const WIND_SAIL := 13.0          # ...and to one with her sail right out.


## How hard the wind blows at a height, and which way: 1 is full strength to the east, -1 to the west.
static func wind(height: float) -> float:
	for w: Dictionary in WINDS:
		if height > float(w["from"]) and height < float(w["to"]):
			return float(w["way"]) * minf(1.0, minf(height - float(w["from"]), float(w["to"]) - height) / WIND_EDGE)
	return 0.0


## The height of the middle of the wind that blows a way.
static func wind_height(way: float) -> float:
	var w: Dictionary = WINDS[0 if way > 0.0 else 1]
	return (float(w["from"]) + float(w["to"])) * 0.5


## Which band a height is in: 0 above them all, then 1, 2 and so on down.
static func band_at(height: float) -> int:
	var n: int = 0
	for b: Dictionary in BANDS:
		if height < float(b["below"]):
			n += 1
	return n


## How far into the dark under the fire a height is, from 0 to 1.
static func under(height: float) -> float:
	return clampf((FIRE_ENDS + 6.0 - height) / 18.0, 0.0, 1.0)


# --- The stretches of sky, from west to east ---

## Each has weather of its own. "to" is how far east it runs. The rest is measured against the sky round the city, where
## everything is 1: "rough" is how big the rough patches are, "strike" how fast lightning builds, "heat" how hot the
## currents run, "air" how rich the pockets are, "foul" how thick the foul air lies, "cold" how fast balloons lose heat,
## "rain" how hard it rains, and "snow" how hard it snows. "tint" is the colour the sky takes, "deep" how strongly and "glow" how bright.
## "name" goes on the chart once you've been, and "say" is what you're told the first time.
const SKIES: Array[Dictionary] = [
	{"key": "pale", "name": "The Pale", "to": -660.0, "rough": 0.75, "strike": 0.5, "heat": 0.8, "air": 1.1, "foul": 0.3, "cold": 1.4, "rain": 0.0, "snow": 1.0,
		"tint": Color(0.80, 0.92, 1.0), "deep": 0.72, "glow": 1.55,
		"say": "It's gone white and very quiet. Josie calls this the Pale. It's cold enough out here that the balloons won't hold their heat for long."},
	{"key": "sours", "name": "The Sours", "to": -390.0, "rough": 0.85, "strike": 0.8, "heat": 1.0, "air": 0.8, "foul": 2.2, "cold": 1.0, "rain": 0.7, "snow": 0.0,
		"tint": Color(0.62, 0.86, 0.52), "deep": 0.5, "glow": 1.05,
		"say": "You can smell this one. It's the Sours, where the foul air lies thick, and that's bad to breathe but the chemists back home pay for it."},
	{"key": "home", "name": "", "to": 390.0, "rough": 1.0, "strike": 1.0, "heat": 1.0, "air": 1.0, "foul": 1.0, "cold": 1.0, "rain": 1.0, "snow": 0.0,
		"tint": Color.WHITE, "deep": 0.0, "glow": 1.0, "say": ""},
	{"key": "rattles", "name": "The Rattles", "to": 700.0, "rough": 1.2, "strike": 1.6, "heat": 1.25, "air": 1.0, "foul": 0.8, "cold": 1.0, "rain": 1.6, "snow": 0.0,
		"tint": Color(0.66, 0.58, 1.0), "deep": 0.45, "glow": 1.0,
		"say": "This is the Rattles, and it never stops thundering. The currents run hotter than they do at home, but the lightning's quicker too."},
	{"key": "calm", "name": "The Long Calm", "to": 960.0, "rough": 0.45, "strike": 0.4, "heat": 0.75, "air": 1.1, "foul": 0.5, "cold": 0.9, "rain": 0.15, "snow": 0.0,
		"tint": Color(1.0, 0.84, 0.56), "deep": 0.55, "glow": 1.2,
		"say": "It's settled right down, so this must be the Long Calm. There's not much here to hurt us, and not much to scoop either."},
	{"key": "furnace", "name": "The Furnace", "to": INF, "rough": 1.15, "strike": 1.0, "heat": 1.5, "air": 1.2, "foul": 1.0, "cold": 0.85, "rain": 0.3, "snow": 0.0,
		"tint": Color(0.92, 0.33, 0.42), "deep": 0.55, "glow": 0.8,
		"say": "Feel that? It's the Furnace. The currents run hotter out here than anywhere, and the rough air's worse to match."},
]
## How far across it takes one to turn into the next.
const SKY_BLEND := 90.0


## Which stretch of sky this is, by its place in SKIES.
static func sky_index(x: float) -> int:
	for i: int in SKIES.size():
		if x < float(SKIES[i]["to"]):
			return i
	return SKIES.size() - 1


## One thing about the sky here ("heat", "tint"), changing smoothly from one stretch to the next.
static func sky(what: String, x: float) -> Variant:
	var i: int = sky_index(x)
	var here: Variant = SKIES[i][what]
	var half: float = SKY_BLEND * 0.5
	if i > 0:
		var past: float = x - float(SKIES[i - 1]["to"])
		if past < half:
			return lerp(SKIES[i - 1][what], here, smoothstep(0.0, 1.0, 0.5 + past / SKY_BLEND))
	if i < SKIES.size() - 1:
		var left: float = float(SKIES[i]["to"]) - x
		if left < half:
			return lerp(here, SKIES[i + 1][what], smoothstep(0.0, 1.0, 0.5 - left / SKY_BLEND))
	return here
