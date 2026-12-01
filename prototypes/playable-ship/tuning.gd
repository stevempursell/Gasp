extends RefCounted
## Everything you would change to make the game feel different lives here.
## Distances are in pixels (the player is about 56 tall), times in seconds, angles in degrees.

# --- Places. Heights have no real unit: 50 is the middle of the safe clouds. ---
const STORM_TOP := 32.0
const STORM_DEPTH := 80.0       # How far below its top the storm is at full strength.
const START_HEIGHT := 51.0
const WRECK_HEIGHT := 80.0
const WRECK_REACH := 8.0        # How close you need to be to use the winch.
const SEE_NEXT_HEIGHT := 92.0   # Higher than the ship can go until the boiler's fixed.
const NEXT_WRECK_HEIGHT := 104.0

# --- Heat ---
const TANK_FULL := 135.0
const BALLOON_FULL := 30.0
const START_TANK := 0.0
const START_BALLOON := 23.0
const SCOOP_SPEED := 15.0        # How fast the scoop gathers deep in the storm, with a level ship.
const SHALLOW_FILL := 0.45      # How full the tank can get at the top of the storm.
const SCOOP_RISING := 0.15      # How much of that it still catches while the ship climbs.
const SCOOP_STOPS_AT := 20.0    # Degrees. The more the ship tips towards this, the less the scoop catches.
const DRAIN_SPEED := 7.0        # Dive: from each open balloon to the tank.
const PIPE_SPEED := 8.0         # Rise: all the open pipes share this.
const WORKSHOP_SPEED := 2.6
const COOL_LOW := 0.0025        # How fast the balloons cool down low, and how much faster up high.
const COOL_HIGH := 0.008
const CLIMB_COST := 0.10        # Heat used to climb, and how much more it takes deeper in the storm.
const DEEP_CLIMB_COST := 0.0125

# --- Height ---
const EMPTY_HEIGHT := -62.0     # Where the ship ends up with no heat in its balloons.
const HEIGHT_PER_LIFT := 2.46
const DRIFT := 0.11             # Bigger = it gets there sooner.
const TOP_SPEED := 6.5
const HEAVE := 1.1              # Smaller = it feels heavier.

# --- The boiler ---
const BOILER_WEIGHT := 11.5
const REPAIR_COST: Array[float] = [10.0, 18.0, 15.0]   # Workshop roof, middle, by the scoop.
const FIXED_LIFT := 1.45         # Each bit of heat lifts more once the boiler's fixed...
const FIXED_LOSS := 0.4         # ...and the balloons lose less.
const FIXED_CLIMB := 0.85      # Climbing costs a little less too.
const SCOOP_BOOST := 2.6        # Once it's fixed beside the scoop.
const HAUL_IN_TIME := 4.0
const TROLLEY_SPEED := 190.0

# --- How the ship tips ---
const MAX_LEAN := 26.0          # It never leans further than this.
const BALLOON_X := 262.0
const LEAN_WEIGHT := 9400.0     # Bigger = the same weight tips the ship less.
const CARGO_WEIGHT := 0.4       # How much cargo and the player count, compared with the boiler.
const LEAN_SPEED := 1.35        # Bigger = it answers sooner and feels lighter.
const LEAN_SETTLE := 0.42       # Smaller = it rocks past its resting place more.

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
const RUN_SPEED := 335.0
const UPHILL_COST := 0.95       # How much a slope slows you going up (and helps you going down).
const DRAG_SPEED := 190.0       # Top speed while holding a crate.
const PUSH_SPEED := 70.0       # Walking into a crate. Slow, so running past one doesn't send it overboard.
const PUSH_DELAY := 0.22        # How long you lean on a crate before it starts to move.
const LEG_PUSH := 2500.0        # How hard you can push. 
const AIR_PUSH := 1300.0
const JUMP_SPEED := 500.0
const CLIMB_SPEED := 215.0
const COYOTE := 0.1             # You can still jump just after leaving an edge.
const JUMP_BUFFER := 0.12       # A jump pressed just before landing still counts.
const BONK_SPEED := 230.0
const BONK_TIME := 0.28

# --- Hands and ropes ---
const REACH := 34.0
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

# --- Camera and timing ---
const ZOOM := 0.87
const LOOK_AHEAD := 0.06
const SHAKE := 1.0
