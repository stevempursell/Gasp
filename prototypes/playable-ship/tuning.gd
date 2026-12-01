extends RefCounted
## Everything you would change to make the game feel different lives here.
## Distances are in pixels (the player is about 56 tall), times in seconds, angles in degrees.

# --- How the ship tips ---
const MAX_LEAN := 26.0          # It never leans further than this.
const LEAN_WEIGHT := 7000.0     # Bigger = the same weight tips the ship less.
const CARGO_PULL := 0.45         # How much crates and the player tip it, compared with the iron ball.
const LEAN_SPEED := 1.35        # Bigger = it answers sooner and feels lighter.
const LEAN_SETTLE := 0.42       # Smaller = it rocks past its resting place more.
const BALLAST_WEIGHT := 12.0    # The big iron ball under the deck.
const BALLAST_REACH := 350.0    # How far the ball rolls from the middle.
const BALLAST_OUT_TIME := 1.5
const BALLAST_STAYS := 9.0       # Then the machine pulls it home. This is how long you hold on.
const BALLAST_HOME_TIME := 1.8
const SLAM_HOP := 75.0          # How high everything loose hops when the ball hits its stop.

# --- Crates ---
const GRAVITY := 1400.0
const GRIP_HOLDING := 0.9       # Friction before a crate breaks loose.
const GRIP_SLIDING := 0.155      # Friction once it's going.
const SLIP_ANGLE := 9.5         # Lean past this and loose crates start to tremble.
const SLIP_HURRY := 0.28        # How much faster they give way for each extra degree.
const KNOCK_LOOSE := 85.0       # A shove this fast sets a crate off early. Keep it faster than a push.
const SLIDE_DRAG := 0.35        # Keeps sliding crates slow enough to chase.
const REGRIP_SPEED := 14.0
const REGRIP_TIME := 0.3
const CRATE_BOUNCE := 0.12
const OVERBOARD_DRAG := 1.9     # Falling crates slow down, so you can dive after one.

# --- Player ---
const PLAYER_WEIGHT := 1.6
const RUN_SPEED := 335.0
const UPHILL_COST := 0.95       # How much a slope slows you going up (and helps you going down).
const DRAG_SPEED := 190.0       # Top speed while holding a crate.
const PUSH_SPEED := 70.0       # Walking into a crate. Slow, so running past one doesn't send it overboard.
const PUSH_DELAY := 0.22        # How long you lean on a crate before it starts to move.
const LEG_PUSH := 2500.0        # How hard you can push. Too low and the iron always wins.
const AIR_PUSH := 1300.0
const JUMP_SPEED := 500.0
const CLIMB_SPEED := 215.0
const COYOTE := 0.1             # You can still jump just after leaving an edge.
const JUMP_BUFFER := 0.12       # A jump pressed just before landing still counts.
const BONK_SPEED := 230.0
const BONK_TIME := 0.28

# --- Hands and ropes ---
const ROPES := 3
const REACH := 34.0
const REACH_IN_AIR := 66.0
const ARM_STIFFNESS := 24.0
const ARM_STRENGTH := 4300.0
const ARM_LIFT := 1900.0        # You can dangle a small crate. Bigger ones pull you over.
const ARM_SLIPS_AT := 120.0
const TIE_TIME := 0.75
const UNTIE_TIME := 0.35
const TIE_BRAKE := 4.5          # How much leaning on a crate slows it while you tie it.

# --- Safety line ---
const DIVE_RANGE := 360.0       # Hold grab after jumping off and you dive at a crate this close.
const DIVE_SPEED := 480.0
const LINE_LENGTH := 640.0
const HAUL_TIME := 1.25
const LOST_DEPTH := 980.0

# --- Camera and timing ---
const ZOOM := 1.04
const LOOK_AHEAD := 0.14
const SHAKE := 1.0
const EDGE_SLOWMO := 0.45       # Game speed as a crate goes over. 1 turns this off.
const EDGE_SLOWMO_TIME := 0.4
const CALM_TIME := 1.6          # Everything still for this long ends a scramble.
