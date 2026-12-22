extends RefCounted
## Everything you would change to make the game feel different lives here.
## Distances are in world units, the same as pixels before version 8 (the player is about 56 tall). Times in seconds, angles in degrees.

# --- Places. Distances across and up use the same unit. 50 is the middle of the safe clouds. ---
const UNIT := 30.0              # Pixels in one unit.
# The ship's one building grid: pipe, the boiler, the store room and valves all line up on it. One cell is one 16 px
# cell of the art grid at the player's scale (the art's player is 48 px tall, and the game's is 56).
const GRID := 20.0
const STORM_TOP := 32.0
const STORM_DEPTH := 105.0      # How far below its top the storm is at full strength.
const START_HEIGHT := 51.0
const BEACON_FAR := 330.0       # The beacon is at its weakest this far away.

# --- Heat ---
const BALLOON_FULL := 50.0
const START_TANK := 12.0
const START_BALLOON := 23.0
const BURNER_SPEED := 6.5       # The fastest each burner can heat or drain its balloon.
const PIPE_SPEED := 12.0        # The burners, propeller and workshop share this.
const PROPELLER_USE := 0.28     # At full speed.
const COOL_LOW := 0.0025        # How fast the balloons cool down low, and how much faster up high.
const COOL_HIGH := 0.0045
const EASY_LOAD := 0.7          # A built ship weighing more than this much of what her balloons lift...
const LOAD_COOLING := 3.0       # ...cools this many times faster again for each whole lift's worth over it.
const LEAK := 1.3               # What a burst pipe loses from the tank.

# --- The tank. To try a different one, add it here and change START_TANK_KIND. ---
# The second one is the tank players can see on the next wreck, but can't get yet.
# The ship is already balanced for the weight of its first tank when that's at its starting heat.
const START_TANK_KIND := 0
const TANKS: Array[Dictionary] = [
	{"holds": 100.0, "size": Vector2(84, 116), "weight": 4.0, "gas_weight": 0.03},
	{"holds": 220.0, "size": Vector2(104, 146), "weight": 6.0, "gas_weight": 0.03},
	{"holds": 60.0, "size": Vector2(119, 65), "weight": 3.0, "gas_weight": 0.03},   # The First Gasp's little glass tank.
	{"holds": 80.0, "size": Vector2(94, 149), "weight": 4.0, "gas_weight": 0.03},   # The Second Wind's iron tank.
]

# --- What the wrecks give you ---
const BRASS_SPEED := 1.35       # How much faster the brass propeller is...
const BRASS_USE := 0.7          # ...and how much of the heat it needs.
const PLATES_HOLD := 2.2        # How much more of a beating the ship takes with iron plates on.
const ARRIVE := 95.0            # This close to the next place, it becomes the one you're at.
const LIGHT_NEAR := 16.0        # How close you have to get to the Deep Light, across and up and down.

# --- Saving ---
const SAVE_EVERY := 45.0        # Seconds between saves, while nothing's in your hands or on the hook.

# --- At the wheel ---
const LIFT_CHANGE := 3.2        # How fast W and S change each balloon.
const SPEED_CHANGE := 0.5       # How fast A and D change the speed. 1 is full speed in a second.
const FULL_SPEED := 8.5
const CLEAR_AIR := 0.35         # How much faster it goes well above the storm.
const PUSH := 0.62              # Bigger = it picks up speed and stops sooner.
const COAST := 0.22             # The same, when the propeller isn't turning.
const CRANK_SPEED := 5.0

# --- Height ---
const EMPTY_HEIGHT := -90.0     # Where the ship ends up with no heat in its balloons.
const HEIGHT_PER_LIFT := 3.06
const DRIFT := 0.27             # Bigger = it gets there sooner.
const TOP_SPEED := 8.0
const HEAVE := 1.25             # Smaller = it feels heavier.

# --- The scoop ---
const SCOOP_LENGTH := 430.0
const SCOOP_DROP_TIME := 1.3
const SCOOP_REEL_TIME := 2.6
const SCOOP_SLOWS := 0.35       # How much it slows the ship when it's all the way out...
const SCOOP_DULLS := 0.35       # ...and how much slower the ship answers the wheel.
const SCOOP_BOOST := 1.6        # With the boiler connected beside it.

# --- The storm. It repeats every STORM_WIDTH, far out of sight. ---
const STORM_WIDTH := 420.0
const FLOOR_TOP := -72.0        # The scoop always finds some heat below this. Rough patches stay above the very bottom.
const FLOOR_HEAT := 2.8
# Hot currents: across, height, half its length, half its thickness, heat each second, drift.
const CURRENTS: Array[Array] = [
	[70.0, 8.0, 34.0, 5.5, 2.0, 0.9], [215.0, 5.0, 30.0, 5.5, 2.0, 0.9], [350.0, 9.0, 34.0, 5.5, 2.0, 0.9],
	[35.0, -24.0, 38.0, 6.5, 3.8, 1.5], [175.0, -20.0, 36.0, 6.5, 3.8, 1.5], [305.0, -26.0, 38.0, 6.5, 3.8, 1.5],
	[95.0, -57.0, 40.0, 7.5, 5.8, -1.2], [235.0, -61.0, 42.0, 7.5, 5.8, -1.2], [375.0, -56.0, 38.0, 7.5, 5.8, -1.2],
]
# Oxygen pockets: across, height, how big, drift, and the breathing time the scoop gathers each second inside one.
# There is no good air anywhere else on this world. Richer ones lie deeper.
const POCKETS: Array[Array] = [
	[200.0, 16.0, 9.0, 0.5, 9.0], [360.0, 14.0, 9.0, 0.5, 9.0],
	[205.0, -13.0, 10.0, -0.8, 13.0], [15.0, -31.0, 10.0, -0.8, 13.0],
	[150.0, -47.0, 11.0, 0.6, 18.0], [295.0, -50.0, 11.0, 0.6, 18.0],
]
# Mixing: heat scooped into the oxygen tank makes the air stale. A little does nothing, and it clears by itself.
const STALE_PER_HEAT := 0.012   # How stale each unit of heat makes it, from 0 to 1.
const STALE_FREE := 0.3         # Below this you'd never notice.
const STALE_COST := 0.3         # Fully stale air is used up this much faster.
const STALE_CLEARS := 45.0      # Seconds for fully stale air to clear.
const AIR_TANK_LOW := 0.3
# Lightning: skirting a rough patch charges the ship up, and when it's full the patch strikes her.
const STRIKE_REACH := 2.1       # Charge builds inside this many times the patch's size, strongest at its edge.
const STRIKE_EVERY := 6.0       # Seconds right at the edge of a patch between strikes.
const STRIKE_FADES := 9.0       # Seconds for a full charge to leak away in clear air.
const STRIKE_HEAT := 7.0        # Heat a strike knocks out of the tank.
const STRIKE_BEATING := 0.55    # How much of the way to breaking something one strike takes you.
const STRIKE_GAIN := 9.0
const FAR_ROUGH := 0.8           # In the open sky, how much harder the weather hits at the far edge than by the city.
const FAR_EDGE := 1200.0         # How far across from the city the far edge is.
const FOUL_FILL := 4.0           # Foul air into its tank a second, with the scoop in the thickest of it on oxygen.
const FOUL_WEIGHT := 0.05
const FILTER_AIR := 4.0          # Seconds of good air the filter room makes from each measure of foul air.
const FILTER_HEAT := 0.2         # Heat it burns for each measure it scrubs.        # What each measure of foul air weighs, in crates: it's heavy, so a full tank weighs her down.
const EMBER_FILL := 4.0          # Ember gas into its tank a second, with the scoop in the richest of it.
const EMBER_BURN := 2.0          # Ember gas the burner gets through a second, cranked all the way up.
const EMBER_LIFT := 0.35         # How much more the balloon lifts with ember gas burning in it.
const EMBER_RAMP := 1.2          # Seconds for the ember flame to come up, or die down.
const WIDE_SCOOP := 1.5         # A wide-mouth scoop gathers this much more heat and air from the same pass.        # Heat a battery stores from a strike.
# The storm's three bands, by height: below each of these you're in the next one down.
const BANDS: Array[float] = [22.0, -8.0, -40.0]
const CURRENT_WAVE := 62.0      # How long each bend is, and how far it swings up and down.
const CURRENT_SWAY := 5.0
# Rough patches: across, height, how big, drift. There are more of them deeper down.
const PATCHES: Array[Array] = [
	[130.0, 10.0, 7.5, -0.6], [280.0, 4.0, 8.0, -0.6],
	[90.0, -12.0, 8.5, -1.5], [165.0, -32.0, 9.0, -1.5], [250.0, -10.0, 8.5, -1.5], [400.0, -30.0, 9.0, -1.5],
	[60.0, -50.0, 10.0, 0.9], [120.0, -22.0, 9.5, 0.9], [185.0, -56.0, 10.0, 0.9], [260.0, -38.0, 10.0, 0.9],
	[330.0, -60.0, 10.0, 0.9], [390.0, -44.0, 10.0, 0.9],
	[92.0, -35.0, 9.5, -1.7], [170.0, -43.0, 9.5, -1.7], [245.0, -34.0, 9.5, -1.7], [325.0, -42.0, 9.5, -1.7],
]
const SHOVE := 11.0
const TIP := 1.5
# The whole storm band knocks the ship about a little, more the deeper you are. It never breaks anything.
const BAND_TIP := 0.12
const BAND_SHOVE := 0.55
const WARN_FAR := 120.0         # Rough patches show at the edge of the screen from this far away.

# --- Damage and repairs ---
const BREAKS_AT := 0.85         # How much of a beating it takes to break something.
const CALMS_DOWN := 0.3         # How fast that wears off outside rough patches.
const SAFE_TIME := 13.0         # After something breaks or gets replaced, nothing else can break for this long.
const MOST_BROKEN := 2          # They stay broken until players replace them.
# How much heat gets through each broken part, or how much a broken scoop gathers.
const BROKEN_PIPE := 0.35
const BROKEN_BURNER := 0.35
const BROKEN_SCOOP := 0.25
const BROKEN_BOILER_PIPE := 0.35   # How much the boiler still helps.
const BOILER_SPRAY := 0.05      # How much of the heat going to the balloons its broken pipe sprays out.
const BROKEN_PROPELLER := 0.35  # How fast it goes...
const PROPELLER_WASTE := 3.0    # ...and how many times more heat it uses.
# With a broken pipe and a broken part at the end of it, the weaker one matters most. The other only makes it
# this much worse. If both counted in full, a badly damaged ship could never recover.
const BOTH_BROKEN := 0.95
const WORKSHOP_SPEED := 2.2
const MOST_QUEUED := 4

# --- The forge, in the workshop. It smelts scrap with heat. ---
# What each thing takes: scrap, then heat. Then how many it makes.
const FORGE: Array[Array] = [[1, 3.2, 6], [1, 3.0, 1]]   # Pipe (a cell of it each), then a repair part, which mends anything of the ship's own.
const START_SCRAP := 8

# --- Building. What each thing needs from the stores. ---
const BUILD_NEEDS: Dictionary[String, Dictionary] = {
	"pipe": {"pipe": 1}, "valve": {"pipe": 3}, "part": {"part": 1}, "boiler": {"boiler": 1}, "room": {"part": 2},
	"bubble": {"part": 2, "pipe": 4},
	"sonar": {"part": 1, "pipe": 2},
	"chart": {"part": 1, "scrap": 2},
}
const LAY_REPEAT := 0.07        # Hold confirm, and another cell of pipe goes down this often.
const LAY_HOLD := 0.28          # How long you hold confirm before pipe starts going down by itself.
const ROOM_SIZE := Vector2(110, 100)
const ROOM_WEIGHT := 3.0        # On the same scale as the cargo.
const BOOST_FROM := 300.0       # A boiler built this far right is close enough to the scoop to help it.

# --- The boiler ---
const BOILER_WEIGHT := 9.0
const WARM_LIFT := 0.12         # Once it's connected, heat lifts this much more...
const WARM_COOLING := 0.4       # ...the balloons only lose this much of what they did...
const WARM_SPEED := 0.25        # ...and the ship is this much faster and quicker to answer.
const WARM_UP := 5.0            # Seconds to warm up.
const BOILER_COOLS := 14.0      # Seconds to go cold once a valve's shut or the tank's empty, so a quick dive costs little.
const BOILER_USE := 0.3         # Heat it burns each second while its valves are open. It only warms the ship while it gets it.

# --- The winch ---
const HAUL_SPEED := 2.2         # The ship has to be slower than this to hook something on a wreck.
const HOIST_TIME := 1.3         # How long the ship takes to feel the boiler's whole weight.
const HOOK_SPEED := 460.0       # The empty hook, then the hook with a crate, then with the boiler.
const CRATE_SPEED := 250.0
const TROLLEY_SPEED := 230.0
const HOOK_PUSH := 1400.0       # How quickly the empty hook gets going...
const LOAD_PUSH := 650.0        # ...and how quickly a load does. Bigger = loads swing more.
const HOOK_SETTLE := 2.4        # Bigger = loads stop swinging sooner.
const EMPTY_SWING := 0.3         # How much the empty hook swings, compared with a load.
const HOOK_REACH := 60.0        # How close the hook has to be to something.
const ROPE_STIFFNESS := 20.0
const ROPE_STRENGTH := 9000.0

# --- The wreck. The boiler comes in a crate. The junk is scrap for the forge, and one crate has the plans for a
# store room. Only the boiler is needed. What each one is, then where it is on the wreck.
const JUNK_SCRAP := 4
const PLANS_SCRAP := 2
const EMPTY_CRATE := 1.2
# How heavy each thing in the stores is, on the same scale as the cargo. The boiler is BOILER_WEIGHT / CARGO_WEIGHT.
const SCRAP_WEIGHT := 1.2
const PIPE_WEIGHT := 1.6 / 3.0  # One cell of pipe.
const PART_WEIGHT := 4.8
# The everyday cargo, in the same order as the crates (apples, bottles, fish, pumpkin): how heavy each crate
# is, and how many things come out of it when it's unpacked. Each thing weighs its share of the crate.
const CARGO_CRATE_WEIGHTS: Array[float] = [1.9, 1.2, 2.2, 2.4]
const CARGO_COUNTS: Array[int] = [6, 4, 4, 1]
# Using things from the stores. Food makes you well fed for this many seconds. While you are, you run and climb
# FED_SPEED times as fast, heavy crates slow you down only FED_CARRY as much as usual, and sliding crates can't knock
# you over. A bottle of lamp oil pours LAMP_OIL of a full tank's heat into the tank.
const FOOD: Dictionary[String, float] = {"apples": 90.0, "fish": 90.0, "pumpkin": 180.0}
const FED_SPEED := 1.25
const FED_CARRY := 0.25
const LAMP_OIL := 0.25
# Crates: how fast you carry the lightest and the heaviest, and how long you hold to open or tie one.
const CARRY_LIGHT := 235.0
const CARRY_HEAVY := 85.0
const OPEN_TIME := 0.6

# --- How the ship tips ---
const MAX_LEAN := 26.0          # Weight and lift alone never tip it further than this.
const GUST_LEAN := 31.0         # Rough weather never tips it further than this.
const BALLOON_X := 262.0
const LEAN_WEIGHT := 8200.0     # Bigger = the same weight tips the ship less.
const CARGO_WEIGHT := 0.4       # How much cargo and the player count, compared with the boiler.
const HOOK_WEIGHT := 1.6        # A crate on the hook counts for this much more, so swinging it rocks the ship.
const LEAN_SPEED := 1.35        # Bigger = it answers sooner and feels lighter.
const LEAN_SETTLE := 0.42       # Smaller = it rocks past its resting place more.

# --- Choosing what's next ---
const CHOOSE_TIME := 3.5        # How long you fly that way before it counts as your choice.

# --- Crates ---
const GRAVITY := 1400.0
const GRIP_HOLDING := 0.9       # Friction before a crate breaks loose.
const GRIP_SLIDING := 0.155      # Friction once it's going.
const SLIP_ANGLE := 10.0         # Lean past this and loose crates start to tremble.
const SLIP_HURRY := 0.18        # How much faster they give way for each extra degree.
const KNOCK_LOOSE := 85.0       # A shove this fast sets a crate off early. Keep it faster than a push.
const SLIDE_DRAG := 0.35        # Keeps sliding crates slow enough to chase.
const REGRIP_SPEED := 14.0
const REGRIP_TIME := 0.3
const CRATE_BOUNCE := 0.12

# --- Player ---
const PLAYER_WEIGHT := 1.6
const RUN_SPEED := 365.0
const UPHILL_COST := 0.95       # How much a slope slows you going up (and helps you going down).
const DRAG_SPEED := 190.0       # Top speed while holding a crate.
const PUSH_SPEED := 70.0       # Walking into a crate. Slow, so running past one doesn't send it overboard.
const PUSH_DELAY := 0.22        # How long you lean on a crate before it starts to move.
const LEG_PUSH := 2900.0        # How hard you can push. 
const AIR_PUSH := 1300.0
const JUMP_SPEED := 500.0
const CLIMB_SPEED := 215.0
const LADDER_CATCH := 22.0      # How close to a ladder you have to be for up or down to climb it.
const VALVE_REACH := 100.0      # How far above or below the floor you stand on a valve can be, so you can always reach it.
const COYOTE := 0.1             # You can still jump just after leaving an edge.
const JUMP_BUFFER := 0.12       # A jump pressed just before landing still counts.
const BONK_SPEED := 230.0
const BONK_TIME := 0.28

# --- Hands and ropes ---
const GRAB_REACH := 78.0        # How far to either side you can reach the ship's controls. You lunge the last bit.
const HANG_ON := 7000.0         # How hard you hang on to whatever you've grabbed.
const REACH := 34.0             # How close you need to be to a crate.
const GRAB_EARLY := 0.25        # Press grab this early, and you'll still grab what you're running to.
const CLIMB_CARRY := 99.0       # Any crate you can carry goes up and down ladders over your head, now there is no hook to lift the heavy ones.
const FORCE_TIME := 2.5          # Hold the mend key at a stuck door on a deep wreck this long to force it open.
const MEND_TIME := 1.6		   # Hold the mend key by a break this long to fix it.
const UNPACK_TIME := 0.6        # Hold the use key on a crate this long to unpack it into the stores.
# --- One use key (version 6) ---
const HOLD_TIME := 0.3          # Hold the use key this long and it counts as a hold, not a tap: a valve turns bit by bit, a crate's picked up.
const TURN_SPEED := 0.45        # How much of a full turn a valve makes each second while you hold the use key.
const SWING_SPEED := 2.6        # How quickly a tapped valve turns all the way open or shut.
const LABEL_REACH := 620.0      # Hold Alt, and everything usable this close to you is labelled.
const MOUSE_SLACK := 8.0        # The mouse picks something if it's this close to its edge.
const ARM_STIFFNESS := 24.0
const ARM_STRENGTH := 4300.0
const ARM_SLIPS_AT := 120.0
const TIE_TIME := 0.75
const UNTIE_TIME := 0.35
const TIE_BRAKE := 4.5          # How much leaning on a crate slows it while you tie it.

# --- Safety line ---
const LINE_LENGTH := 420.0
const HAUL_TIME := 1.25
const LOST_DEPTH := 980.0

# --- Camera ---
# The new art is drawn at the scale of the source picture (its player is 49 x 107 texels) and goes in the world at
# Art.TEXELS_PER_UNIT texels to each world unit, so the player is still about 56 units tall. At ZOOM_HOME, one texel
# is one screen pixel, so the art shows 1:1. The other zooms are whole steps down from it (2:1 and 4:1), so pixel art
# stays crisp there too. The wheel would see much less weather if it kept its old ratio to home, so it's set to see
# most of what it did before (0.5 here against 0.36 then: about 72% as far).
const ZOOM_HOME := 2.0          # Walking around in calm air.
const ZOOM_WATCH := 1.0         # Walking around in the storm, or with the scoop out.
const ZOOM_WHEEL := 0.4         # At the wheel, so you can see the weather coming.
const ZOOM_SPEED := 2.6
# At the wheel, players can zoom a little. These multiply ZOOM_WHEEL. Zoomed out, they see a bit more weather,
# but not much more. Zoomed in, rough patches that leave the screen still show at its edge.
const ZOOM_OUT := 0.86
const ZOOM_IN := 1.4
const ZOOM_STEP := 0.09         # One click of the scroll wheel.
const ZOOM_HOLD := 0.7          # How far it goes each second while the D-pad is held.
const ZOOM_QUICK := 9.0         # How quickly it gets there.
const LOOK_AHEAD := 0.06
const SHAKE := 1.0

# --- Air ---
const AIR_SECONDS := 75.0       # How long the storm mask lasts outside the cabin.
const HELMET_AIR := 2.4        # How many times longer the diving helmet lasts than the mask.
const AIR_REFILL := 4.0         # Seconds indoors to fill it again.
const AIR_LOW := 0.3            # Below this the sailor gasps and the warning shows.
const AIR_WAKE := 0.5
# The Breath Bubble: how big it is at its best, where its middle is, how hard the storm squeezes it, and the heat it burns.
const BUBBLE_SIZE := Vector2(1640, 1120)
const BUBBLE_AT := Vector2(-40, -140)
const BUBBLE_STORM := 0.5
const BUBBLE_ROUGH := 0.15
const BUBBLE_HEAT := 0.03           # How much air you come to with after blacking out.


# --- The little robot ---
const MATE_STATIC := 60.0           # Seconds at least between one lightning warning from him and the next.
