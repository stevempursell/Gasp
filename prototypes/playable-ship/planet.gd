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
