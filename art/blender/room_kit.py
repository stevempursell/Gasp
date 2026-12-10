# The rest of the room kit for the Second Wind's bays: sonar, map, tank, forge and storm battery, class D, each built
# in the middle bay and rendered as a guide for Gemini to paint. Builds on second_wind_rooms.py. Run inside Blender:
#   exec(open(r"F:/Dev/gasp-fable/art/blender/room_kit.py").read()); kit_guides()
import bpy, math, random
exec(open(r"F:/Dev/gasp-fable/art/blender/second_wind_rooms.py").read())



def kit_mats():
    m = dict(MATS_BASE)
    m.update({
        "screen": mat_plain("Screen", rgb("#3fd6b8"), glow=(0.25, 0.9, 0.75, 1.0), strength=6.0),
        "spark": mat_plain("Spark", rgb("#bfe6ff"), glow=(0.6, 0.85, 1.0, 1.0), strength=10.0),
        "glass": mat_plain("Glass", rgb("#9ab8c0"), rough=0.1),
        "brick": mat_boards("Brick", [rgb("#7a3d2a"), rgb("#6a3424"), rgb("#844632")], w=0.09, h=0.045, seam=0.12, grime=0.6),
        "coals": mat_plain("Coals", rgb("#ff7020"), glow=(1.0, 0.4, 0.1, 1.0), strength=12.0),
        "chart": mat_plain("Chart", rgb("#d9c69a"), rough=0.9),
        "ink": mat_plain("Ink", rgb("#6b4a2a"), rough=0.9),
        "leather": mat_plain("Leather", rgb("#5a3422"), rough=0.7),
        "tankred": mat_rusty("TankRed", rgb("#8a4a2c"), rust=rgb("#4a2a1a"), amount=0.62),
        "tankblue": mat_rusty("TankBlue", rgb("#5f7a86"), rust=rgb("#6b3a22"), amount=0.66),
    })
    return m


def room_sonar(c, m, i):
    zf = z_for(FLOOR, 0.0)
    x = bay_x(i, 0.5)
    # A bench along the back wall, the set on it with its round screen, dials and a hanging pair of earphones.
    box("Bench", c, m["crate_dark"], x - 0.46, x + 0.40, 0.20, 0.58, zf + 0.36, zf + 0.40)
    for lx in (x - 0.42, x + 0.36):
        box("BenchLeg", c, m["crate_dark"], lx - 0.02, lx + 0.02, 0.22, 0.26, zf, zf + 0.36)
    box("Set", c, m["iron"], x - 0.30, x + 0.10, 0.28, 0.56, zf + 0.40, zf + 0.68, bevel=0.015)
    cyl("ScreenRim", c, m["brass"], (x - 0.10, 0.265, zf + 0.54), 0.10, 0.02, axis="Y")
    cyl("Screen", c, m["screen"], (x - 0.10, 0.255, zf + 0.54), 0.085, 0.01, axis="Y")
    for k in range(3):
        cyl("Dial", c, m["brass"], (x + 0.20 + k * 0.07, 0.30, zf + 0.50), 0.025, 0.02, axis="Y")
    box("DialBox", c, m["iron_dark"], x + 0.15, x + 0.38, 0.32, 0.56, zf + 0.40, zf + 0.60, bevel=0.01)
    for k in range(3):
        cyl("Knob", c, m["brass"], (x + 0.20 + k * 0.07, 0.31, zf + 0.50), 0.022, 0.02, axis="Y")
    for side in (-1, 1):
        sphere("Earcup", c, m["leather"], (x + 0.44 + side * 0.05, 0.50, zf + 0.62), 0.03, (1, 0.6, 1))
    pipe("Headband", c, m["iron_dark"], [(x + 0.39, 0.50, zf + 0.62), (x + 0.44, 0.50, zf + 0.70), (x + 0.49, 0.50, zf + 0.62)], 0.006)
    # A brass horn on the wall and cables up through the deck.
    cyl("HornNeck", c, m["brass"], (x - 0.40, 0.55, zf + 0.78), 0.02, 0.12, axis="X")
    me = bpy.data.meshes.new("Horn")
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, segments=20, radius1=0.02, radius2=0.08, depth=0.14)
    bm.to_mesh(me); bm.free()
    h = obj("Horn", me, c, m["brass"])
    h.location = (x - 0.28, 0.55, zf + 0.78)
    h.rotation_euler = (0, math.radians(90), 0)
    for k, dx in enumerate((-0.2, -0.15, 0.25)):
        pipe("Cable%d" % k, c, m["iron_dark"], [(x + dx, 0.45, zf + 0.68), (x + dx + 0.03, 0.5, zf + 0.85), (x + dx + 0.03, 0.5, -0.05)], 0.008)
    box("Stool", c, m["crate_dark"], x - 0.18, x + 0.02, -0.15, 0.05, zf + 0.22, zf + 0.25)
    cyl("StoolLeg", c, m["crate_dark"], (x - 0.08, -0.05, zf + 0.11), 0.02, 0.22)
    lantern(c, m, bay_x(i, 0.86), z_for(BAY_TOP + 34.0, 0.58), "SonarLamp")


def room_map(c, m, i):
    zf = z_for(FLOOR, 0.0)
    x = bay_x(i, 0.5)
    # A big chart pinned to the back wall, a chart table with a spread chart and dividers, a globe, rolled charts.
    box("WallChart", c, m["chart"], x - 0.34, x + 0.30, 0.60, 0.615, zf + 0.42, zf + 0.82)
    box("ChartFrame", c, m["crate_dark"], x - 0.36, x + 0.32, 0.615, 0.62, zf + 0.40, zf + 0.84)
    for k in range(5):
        sphere("Island", c, m["ink"], (x - 0.25 + k * 0.12, 0.598, zf + 0.55 + (k % 2) * 0.13), 0.025, (1, 0.2, 0.7))
    box("Table", c, m["crate_dark"], x - 0.32, x + 0.30, -0.10, 0.40, zf + 0.34, zf + 0.39, bevel=0.008)
    for lx in (x - 0.28, x + 0.26):
        for ly in (-0.06, 0.36):
            box("TableLeg", c, m["crate_dark"], lx - 0.02, lx + 0.02, ly - 0.02, ly + 0.02, zf, zf + 0.34)
    box("Spread", c, m["chart"], x - 0.22, x + 0.14, -0.02, 0.30, zf + 0.39, zf + 0.395)
    sphere("Globe", c, m["tankblue"], (x + 0.22, 0.20, zf + 0.50), 0.07)
    cyl("GlobeStand", c, m["brass"], (x + 0.22, 0.20, zf + 0.41), 0.03, 0.04)
    cyl("Barrel", c, m["barrel"], (x + 0.44, 0.35, zf + 0.15), 0.08, 0.30)
    for k in range(4):
        r = cyl("Roll%d" % k, c, m["chart"], (x + 0.42 + (k % 2) * 0.04, 0.33 + (k // 2) * 0.04, zf + 0.36), 0.018, 0.22)
        r.rotation_euler = (math.radians(8 * (k - 1.5)), math.radians(6 * (k - 1.5)), 0)
    lantern(c, m, bay_x(i, 0.12), z_for(BAY_TOP + 34.0, 0.58), "MapLamp")


def room_tank(c, m, i):
    zf = z_for(FLOOR, 0.0)
    x = bay_x(i, 0.5)
    # Two riveted tanks on cradles, heat on the left and oxygen on the right, with gauges, valves and pipes up.
    for k, (dx, mat, r) in enumerate([(-0.22, "tankred", 0.17), (0.20, "tankblue", 0.15)]):
        cyl("Tank%d" % k, c, m[mat], (x + dx, 0.30, zf + 0.36), r, 0.56)
        sphere("TankTop%d" % k, c, m[mat], (x + dx, 0.30, zf + 0.64), r, (1, 1, 0.45))
        for b in (0.16, 0.36, 0.56):
            cyl("TankBand", c, m["iron_dark"], (x + dx, 0.30, zf + b), r + 0.008, 0.02)
        box("Cradle", c, m["iron_dark"], x + dx - r, x + dx + r, 0.12, 0.48, zf, zf + 0.06, bevel=0.01)
        pipe("TankPipe%d" % k, c, m["copper"], [(x + dx, 0.30, zf + 0.70), (x + dx, 0.30, -0.05)], 0.022)
        flange(c, m, (x + dx, 0.30, zf + 0.76))
        cyl("Gauge%d" % k, c, m["brass"], (x + dx, 0.12, zf + 0.44), 0.04, 0.02, axis="Y")
        cyl("GaugeFace%d" % k, c, m["paper"], (x + dx, 0.11, zf + 0.44), 0.032, 0.005, axis="Y")
        cyl("Valve%d" % k, c, m["red"], (x + dx + r * 0.6, 0.12, zf + 0.26), 0.04, 0.01, axis="Y", verts=10)
    pipe("Cross", c, m["copper"], [(x - 0.22, 0.20, zf + 0.20), (x - 0.02, 0.20, zf + 0.20), (x - 0.02, 0.20, zf + 0.12), (x + 0.20, 0.20, zf + 0.12)], 0.016)
    lantern(c, m, bay_x(i, 0.86), z_for(BAY_TOP + 34.0, 0.58), "TankLamp")


def room_forge(c, m, i):
    zf = z_for(FLOOR, 0.0)
    x = bay_x(i, 0.5)
    # A brick hearth with glowing coals and an iron hood up into the deck, an anvil on a stump, tools on the wall.
    box("Hearth", c, m["brick"], x - 0.46, x - 0.06, 0.18, 0.60, zf, zf + 0.30, bevel=0.01)
    box("Coals", c, m["coals"], x - 0.42, x - 0.10, 0.22, 0.52, zf + 0.30, zf + 0.33)
    me_hood = box("Hood", c, m["iron"], x - 0.44, x - 0.08, 0.24, 0.58, zf + 0.55, zf + 0.62, bevel=0.01)
    box("Flue", c, m["iron"], x - 0.32, x - 0.20, 0.36, 0.48, zf + 0.62, -0.05)
    li = bpy.data.lights.new("ForgeGlow", "POINT")
    li.energy = 20.0
    li.color = (1.0, 0.45, 0.15)
    lo = bpy.data.objects.new("ForgeGlow", li)
    c.objects.link(lo)
    lo.location = (x - 0.26, 0.10, zf + 0.42)
    cyl("Stump", c, m["barrel"], (x + 0.18, 0.05, zf + 0.12), 0.09, 0.24)
    box("Anvil", c, m["iron_dark"], x + 0.08, x + 0.30, 0.0, 0.10, zf + 0.24, zf + 0.32, bevel=0.01)
    box("AnvilHorn", c, m["iron_dark"], x + 0.30, x + 0.38, 0.02, 0.08, zf + 0.28, zf + 0.32, bevel=0.01)
    box("ToolRack", c, m["crate_dark"], x + 0.04, x + 0.44, 0.60, 0.62, zf + 0.60, zf + 0.63)
    for k in range(5):
        tx = x + 0.08 + k * 0.08
        box("Tool%d" % k, c, m["iron_dark"], tx - 0.008, tx + 0.008, 0.57, 0.59, zf + 0.42, zf + 0.60)
        box("ToolHead%d" % k, c, m["iron"], tx - 0.025, tx + 0.025, 0.565, 0.59, zf + 0.40, zf + 0.44)
    cyl("Quench", c, m["barrel"], (x + 0.40, -0.12, zf + 0.10), 0.07, 0.20)
    lantern(c, m, bay_x(i, 0.86), z_for(BAY_TOP + 30.0, 0.58), "ForgeLamp", energy=6.0)


def room_storm(c, m, i):
    zf = z_for(FLOOR, 0.0)
    x = bay_x(i, 0.5)
    # A rack of glass cells holding blue-white lightning, a big copper coil, insulators, a knife switch, cables up.
    box("Rack", c, m["crate_dark"], x - 0.46, x + 0.04, 0.20, 0.56, zf + 0.30, zf + 0.33)
    box("RackLow", c, m["crate_dark"], x - 0.46, x + 0.04, 0.20, 0.56, zf, zf + 0.03)
    for side in (x - 0.44, x + 0.02):
        box("RackPost", c, m["crate_dark"], side - 0.015, side + 0.015, 0.22, 0.26, zf, zf + 0.33)
    for k in range(4):
        cx = x - 0.38 + k * 0.12
        cyl("Cell%d" % k, c, m["glass"], (cx, 0.38, zf + 0.15), 0.045, 0.24)
        cyl("Spark%d" % k, c, m["spark"], (cx, 0.38, zf + 0.15), 0.02, 0.20)
        cyl("CellCap%d" % k, c, m["brass"], (cx, 0.38, zf + 0.28), 0.05, 0.03)
        pipe("CellWire%d" % k, c, m["copper"], [(cx, 0.38, zf + 0.30), (cx, 0.40, zf + 0.45), (x - 0.10, 0.45, zf + 0.70), (x - 0.10, 0.45, -0.05)], 0.006)
    li = bpy.data.lights.new("CellGlow", "POINT")
    li.energy = 10.0
    li.color = (0.6, 0.8, 1.0)
    lo = bpy.data.objects.new("CellGlow", li)
    c.objects.link(lo)
    lo.location = (x - 0.20, 0.10, zf + 0.20)
    # The coil: a stack of copper rings on an iron core.
    cyl("Core", c, m["iron_dark"], (x + 0.26, 0.32, zf + 0.30), 0.05, 0.56)
    for k in range(9):
        cyl("Turn%d" % k, c, m["copper"], (x + 0.26, 0.32, zf + 0.08 + k * 0.05), 0.11, 0.03)
    for k in range(3):
        cyl("Insulator%d" % k, c, m["paper"], (x + 0.12 + k * 0.1, 0.58, zf + 0.78), 0.02, 0.06)
    box("SwitchBase", c, m["crate_dark"], x + 0.36, x + 0.46, 0.58, 0.60, zf + 0.48, zf + 0.64)
    sw = box("Switch", c, m["copper"], -0.008, 0.008, 0.55, 0.57, 0, 0.14)
    sw.location = (x + 0.41, 0, zf + 0.52)
    sw.rotation_euler = (0, math.radians(30), 0)
    lantern(c, m, bay_x(i, 0.12), z_for(BAY_TOP + 34.0, 0.58), "StormLamp", energy=6.0)


KINDS = {"sonar": room_sonar, "map": room_map, "tank": room_tank, "forge": room_forge, "storm": room_storm}


def kit_build(bay=1):
    m = kit_mats()
    for kind, fn in KINDS.items():
        name = "Room_" + kind
        c = bpy.data.collections.get(name)
        if c:
            for o in list(c.objects):
                bpy.data.objects.remove(o, do_unlink=True)
        else:
            c = coll(name)
        fn(c, m, bay)


def kit_guides(tag="k1"):
    """Each kit room alone in the middle bay, at 2 pixels to the game unit, the frame left out."""
    sc = bpy.context.scene
    sc.render.resolution_percentage = 100
    for kind in KINDS:
        render("kit_%s_%s" % (kind, tag), ["HullFront", "HullInside", "Room_" + kind])
    for c in bpy.data.collections:
        c.hide_render = False


MATS_BASE = MATS_ROOMS
bpy.data.lights["Sun"].energy = 0.4
kit_build(1)
result = {"objects": len(bpy.data.objects)}
