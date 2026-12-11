# The better tank rooms for the Second Wind's bays: class C adds a small foul air tank, and classes B and A add an
# ember gas tank as well. Each small tank has a tall sight glass on its front, left dark so the game can draw the level
# in it. Built in the middle bay and rendered as guides for Gemini, like room_kit.py's rooms. Run with:
#   blender -b --python art/blender/tank_rooms.py
import bpy, math
exec(open(r"F:/Dev/gasp-fable/art/blender/room_kit.py").read())


def big_tank(c, m, name, mat, x, zf, r):
    cyl(name, c, m[mat], (x, 0.30, zf + 0.36), r, 0.56)
    sphere(name + "Top", c, m[mat], (x, 0.30, zf + 0.64), r, (1, 1, 0.45))
    for b in (0.16, 0.36, 0.56):
        cyl(name + "Band", c, m["iron_dark"], (x, 0.30, zf + b), r + 0.008, 0.02)
    box(name + "Cradle", c, m["iron_dark"], x - r, x + r, 0.12, 0.48, zf, zf + 0.06, bevel=0.01)
    pipe(name + "Pipe", c, m["copper"], [(x, 0.30, zf + 0.70), (x, 0.30, -0.05)], 0.022)
    flange(c, m, (x, 0.30, zf + 0.76))
    cyl(name + "Gauge", c, m["brass"], (x, 0.30 - r - 0.01, zf + 0.44), 0.035, 0.02, axis="Y")
    cyl(name + "Face", c, m["paper"], (x, 0.30 - r - 0.02, zf + 0.44), 0.028, 0.005, axis="Y")
    cyl(name + "Valve", c, m["red"], (x + r * 0.55, 0.30 - r - 0.01, zf + 0.24), 0.035, 0.01, axis="Y", verts=10)


def small_tank(c, m, name, mat, x, zf, round_top, glass):
    r = 0.075
    cyl(name, c, mat, (x, 0.32, zf + 0.25), r, 0.42)
    if round_top:
        sphere(name + "Top", c, mat, (x, 0.32, zf + 0.46), r, (1, 1, 0.6))
    else:
        cyl(name + "Lid", c, m["iron_dark"], (x, 0.32, zf + 0.47), r + 0.01, 0.03)
    cyl(name + "Foot", c, m["iron_dark"], (x, 0.32, zf + 0.03), r + 0.012, 0.06)
    # The sight glass: a brass frame with a dark empty glass down the front.
    box(name + "Frame", c, m["brass"], x - 0.026, x + 0.026, 0.32 - r - 0.012, 0.32 - r + 0.01, zf + 0.10, zf + 0.42)
    box(name + "Glass", c, glass, x - 0.016, x + 0.016, 0.32 - r - 0.02, 0.32 - r - 0.008, zf + 0.12, zf + 0.40)
    pipe(name + "Pipe", c, m["copper"], [(x, 0.32, zf + 0.50), (x, 0.32, -0.05)], 0.014)
    cyl(name + "Valve", c, m["red"] if not round_top else m["brass"], (x, 0.32, zf + 0.52), 0.03, 0.01, verts=10)


def tank_room(c, m, i, ember):
    zf = z_for(FLOOR, 0.0)
    x = bay_x(i, 0.5)
    green = mat_rusty("TankGreen", rgb("#66735a"), rust=rgb("#4a3a22"), amount=0.5)
    glass = mat_plain("SightGlass", rgb("#0a080b"), rough=0.15)
    # Heat and oxygen as before, a little slimmer and further left, then the small tanks on the right.
    if ember:
        big_tank(c, m, "Heat", "tankred", x - 0.31, zf, 0.105)
        big_tank(c, m, "Oxygen", "tankblue", x - 0.07, zf, 0.105)
        small_tank(c, m, "Foul", green, x + 0.13, zf, False, glass)
        small_tank(c, m, "Ember", m["copper"], x + 0.32, zf, True, glass)
    else:
        big_tank(c, m, "Heat", "tankred", x - 0.27, zf, 0.13)
        big_tank(c, m, "Oxygen", "tankblue", x + 0.03, zf, 0.13)
        small_tank(c, m, "Foul", green, x + 0.29, zf, False, glass)
    pipe("Cross", c, m["copper"], [(x - 0.27, 0.16, zf + 0.12), (x + 0.03, 0.16, zf + 0.12)], 0.014)
    lantern(c, m, bay_x(i, 0.86 if not ember else 0.62), z_for(BAY_TOP + 30.0, 0.58), "TankLamp", energy=5.0)


def room_tank3(c, m, i):
    tank_room(c, m, i, False)


def room_tank4(c, m, i):
    tank_room(c, m, i, True)


KINDS = {"tank3": room_tank3, "tank4": room_tank4}
for name in [c.name for c in bpy.data.collections if c.name.startswith("Room_") and c.name not in ("Room_boiler", "Room_cargo", "Room_empty")]:
    col = bpy.data.collections[name]
    for o in list(col.objects):
        bpy.data.objects.remove(o, do_unlink=True)
kit_build(1)
kit_guides("k1")
