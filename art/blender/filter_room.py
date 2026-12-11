# The filter room for the Second Wind's bays, class D: foul air comes down from its tank into a tall glass column,
# is drawn by a hand-wheeled fan through a stack of charcoal drums, and goes out clean to a small receiver and up to
# the oxygen tank. Built in the middle bay and rendered as a guide for Gemini, like room_kit.py's rooms. Run with:
#   blender -b --python art/blender/filter_room.py
import bpy, math
exec(open(r"F:/Dev/gasp-fable/art/blender/room_kit.py").read())


def room_filter(c, m, i):
    zf = z_for(FLOOR, 0.0)
    x = bay_x(i, 0.5)
    murk = mat_plain("Murk", rgb("#6f8f4a"), rough=0.2, glow=(0.45, 0.75, 0.25, 1.0), strength=2.5)
    charcoal = mat_plain("Charcoal", rgb("#2a2624"), rough=0.95)
    # The foul air column: a tall glass cylinder with green haze inside, brass caps, its feed pipe from the deck.
    cx = x - 0.34
    cyl("Column", c, m["glass"], (cx, 0.36, zf + 0.34), 0.085, 0.58)
    cyl("Haze", c, murk, (cx, 0.36, zf + 0.30), 0.065, 0.46)
    cyl("ColumnBase", c, m["brass"], (cx, 0.36, zf + 0.04), 0.10, 0.08)
    cyl("ColumnCap", c, m["brass"], (cx, 0.36, zf + 0.65), 0.10, 0.06)
    pipe("Feed", c, m["copper"], [(cx, 0.36, zf + 0.68), (cx, 0.36, -0.05)], 0.022)
    flange(c, m, (cx, 0.36, zf + 0.74))
    li = bpy.data.lights.new("MurkGlow", "POINT")
    li.energy = 6.0
    li.color = (0.55, 0.9, 0.35)
    lo = bpy.data.objects.new("MurkGlow", li)
    c.objects.link(lo)
    lo.location = (cx + 0.05, 0.12, zf + 0.30)
    # From the column's foot to the fan.
    pipe("ToFan", c, m["copper"], [(cx + 0.06, 0.30, zf + 0.10), (x - 0.14, 0.30, zf + 0.10)], 0.02)
    # The fan: a riveted drum housing with a big hand wheel on the front.
    fx = x - 0.08
    cyl("FanHousing", c, m["iron"], (fx, 0.30, zf + 0.16), 0.12, 0.14, axis="Y")
    cyl("FanHub", c, m["brass"], (fx, 0.21, zf + 0.16), 0.03, 0.04, axis="Y")
    cyl("Wheel", c, m["red"], (fx, 0.18, zf + 0.16), 0.10, 0.012, axis="Y", verts=16)
    for k in range(4):
        a = k * math.pi / 4
        sp = box("Spoke%d" % k, c, m["red"], -0.004, 0.004, -0.004, 0.004, -0.09, 0.09)
        sp.location = (fx, 0.175, zf + 0.16)
        sp.rotation_euler = (0, a, 0)
    box("Handle", c, m["crate_dark"], fx + 0.07, fx + 0.09, 0.13, 0.17, zf + 0.22, zf + 0.27)
    box("FanStand", c, m["iron_dark"], fx - 0.10, fx + 0.10, 0.20, 0.40, zf, zf + 0.04, bevel=0.01)
    # The filter stack: three iron drums packed with charcoal, with brass bands and clamps, one lid open.
    sx = x + 0.17
    for k in range(3):
        z = zf + 0.04 + k * 0.17
        cyl("Drum%d" % k, c, m["iron_dark"], (sx, 0.36, z + 0.075), 0.13, 0.15)
        cyl("DrumBand%d" % k, c, m["brass"], (sx, 0.36, z + 0.075), 0.135, 0.02)
        box("Clamp%d" % k, c, m["brass"], sx - 0.16, sx - 0.13, 0.30, 0.34, z + 0.05, z + 0.10)
    cyl("Charcoal", c, charcoal, (sx, 0.36, zf + 0.56), 0.115, 0.012)
    lid = cyl("Lid", c, m["iron_dark"], (0, 0, 0), 0.13, 0.015)
    lid.location = (sx + 0.10, 0.30, zf + 0.66)
    lid.rotation_euler = (0, math.radians(-60), 0)
    pipe("FanToStack", c, m["copper"], [(fx + 0.12, 0.30, zf + 0.16), (sx - 0.13, 0.30, zf + 0.16)], 0.02)
    # Out clean: a little pale receiver with a gauge, and the pipe up to the oxygen tank.
    rx = x + 0.42
    cyl("Receiver", c, m["tankblue"], (rx, 0.28, zf + 0.20), 0.06, 0.30)
    sphere("ReceiverTop", c, m["tankblue"], (rx, 0.28, zf + 0.35), 0.06, (1, 1, 0.5))
    cyl("Gauge", c, m["brass"], (rx, 0.21, zf + 0.24), 0.035, 0.02, axis="Y")
    cyl("GaugeFace", c, m["paper"], (rx, 0.20, zf + 0.24), 0.028, 0.005, axis="Y")
    pipe("StackOut", c, m["copper"], [(sx, 0.36, zf + 0.58), (sx, 0.36, zf + 0.62), (rx, 0.28, zf + 0.62), (rx, 0.28, zf + 0.38)], 0.016)
    pipe("Up", c, m["copper"], [(rx, 0.32, zf + 0.62), (rx, 0.32, -0.05)], 0.018)
    lantern(c, m, bay_x(i, 0.86), z_for(BAY_TOP + 30.0, 0.58), "FilterLamp", energy=5.0)


KINDS = {"filter": room_filter}
for name in [c.name for c in bpy.data.collections if c.name.startswith("Room_") and c.name not in ("Room_boiler", "Room_cargo", "Room_empty")]:
    col = bpy.data.collections[name]
    for o in list(col.objects):
        bpy.data.objects.remove(o, do_unlink=True)
kit_build(1)
kit_guides("k1")
