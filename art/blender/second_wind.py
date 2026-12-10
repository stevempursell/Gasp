# Builds the Second Wind's hull and hold row in Blender, in the game's own measurements, for rendering guides and
# masks that Gemini paints over. Run inside Blender:  exec(open(r"F:/Dev/gasp-fable/art/blender/second_wind.py").read())
#
# Units: 1 Blender unit is 100 game units. Game x is Blender X / 100. The camera looks down 15 degrees, as the
# painted ships do, so a point's game y is -(y sin 15 + z cos 15) * 100. The walking line (game y 0) is the deck at
# the ship's centre line; the hold floor at the centre line is game y 117.
import bpy, bmesh, math
from mathutils import Vector

A = math.radians(15.0)
SA, CA = math.sin(A), math.cos(A)
# The frame the game draws the painting into (Ship.PAINTED_AT), at 2 pixels to the game unit.
FRAME = (-358.4, -492.1, 735.7, 694.4)
RES = (1471, 1389)
# Below deck: three bays (Ship.ROOM_SLOTS), each 110 by 100 game units, from game x -102 to 228, y 22 to 122.
BAYS = [(-102.0, 8.0), (8.0, 118.0), (118.0, 228.0)]
BAY_TOP, BAY_BOT = 22.0, 122.0
FLOOR = 117.0
POST = 8.0          # the width of the posts between the bays, in game units


def z_for(gy, y):
    """The Blender z that puts a point at depth y on game height gy."""
    return (-gy / 100.0 - y * SA) / CA


def lerp_table(t, x):
    for i in range(len(t) - 1):
        (x0, y0), (x1, y1) = t[i], t[i + 1]
        if x0 <= x <= x1:
            k = (x - x0) / (x1 - x0)
            return y0 + (y1 - y0) * k
    return t[0][1] if x < t[0][0] else t[-1][1]


# Her outline as it's painted now, in game units: the near gunwale and the bottom, along her length.
TOP = [(-352, -6), (-320, 4), (-260, 12), (-180, 18), (-100, 21), (-40, 22), (100, 22), (150, 16), (200, 9),
       (250, -1), (290, -10), (325, -20), (356, -32)]
BOT = [(-352, 70), (-330, 92), (-290, 106), (-230, 114), (-160, 121), (-100, 125), (-40, 126), (150, 126),
       (200, 122), (240, 112), (270, 100), (300, 82), (325, 58), (345, 30), (356, 0)]
X0, X1 = -3.52, 3.56


def beam(x):
    """Half her width at x (Blender units)."""
    if x > 2.3:
        k = (x - 2.3) / (X1 - 2.3)
        return max(0.03, 0.85 * math.sqrt(max(0.0, 1.0 - k ** 2.2)))
    if x < -2.6:
        k = (-2.6 - x) / (-2.6 - X0)
        return 0.85 - 0.22 * k
    return 0.85


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for c in list(bpy.data.collections):
        bpy.data.collections.remove(c)
    for block in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras):
        for b in list(block):
            block.remove(b)


def coll(name):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(c)
    return c


def obj(name, mesh, c, mat=None):
    o = bpy.data.objects.new(name, mesh)
    c.objects.link(o)
    if mat:
        o.data.materials.append(mat)
    return o


# --- Materials. Plain colours near the painting's, with plank seams so Gemini can see the boards. ---
def mat_planks(name, c1, c2, mortar, width=0.55, height=0.085, rough=0.85, flip=False, flat=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    comb = nt.nodes.new("ShaderNodeCombineXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    if flat:   # boards lying along x on a floor or deck
        nt.links.new(sep.outputs["X"], comb.inputs[0]); nt.links.new(sep.outputs["Y"], comb.inputs[1])
    elif flip:   # vertical boards
        nt.links.new(sep.outputs["Z"], comb.inputs[0]); nt.links.new(sep.outputs["X"], comb.inputs[1])
    else:
        nt.links.new(sep.outputs["X"], comb.inputs[0]); nt.links.new(sep.outputs["Z"], comb.inputs[1])
    nt.links.new(sep.outputs["Y"], comb.inputs[2])
    br = nt.nodes.new("ShaderNodeTexBrick")
    br.offset = 0.5
    br.inputs["Color1"].default_value = c1
    br.inputs["Color2"].default_value = c2
    br.inputs["Mortar"].default_value = mortar
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Mortar Size"].default_value = 0.006
    br.inputs["Bias"].default_value = 0.0
    br.inputs["Brick Width"].default_value = width
    br.inputs["Row Height"].default_value = height
    nt.links.new(comb.outputs[0], br.inputs["Vector"])
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 9.0
    nt.links.new(comb.outputs[0], nz.inputs["Vector"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 0.25
    nt.links.new(br.outputs["Color"], mix.inputs[6])
    nt.links.new(nz.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.6
    nt.links.new(br.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = rough
    return m


def mat_plain(name, color, metal=0.0, rough=0.6, glow=None, strength=6.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = color
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if glow:
        b.inputs["Emission Color"].default_value = glow
        b.inputs["Emission Strength"].default_value = strength
    return m


def rgb(h, a=1.0):
    h = h.lstrip("#")
    return tuple((int(h[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4)) + (a,)


def box(name, c, mat, x0, x1, y0, y1, z0, z1, bevel=0.0):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((x0 if v.co.x < 0 else x1, y0 if v.co.y < 0 else y1, z0 if v.co.z < 0 else z1))
    bm.to_mesh(me)
    bm.free()
    o = obj(name, me, c, mat)
    if bevel > 0:
        md = o.modifiers.new("bevel", "BEVEL")
        md.width = bevel
        md.segments = 2
    return o


def cyl(name, c, mat, at, r, depth, axis="Z", verts=24):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r, radius2=r, depth=depth)
    bm.to_mesh(me)
    bm.free()
    o = obj(name, me, c, mat)
    o.location = at
    if axis == "X":
        o.rotation_euler = (0, math.radians(90), 0)
    elif axis == "Y":
        o.rotation_euler = (math.radians(90), 0, 0)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def sphere(name, c, mat, at, r, scale=(1, 1, 1)):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=r)
    bm.to_mesh(me)
    bm.free()
    o = obj(name, me, c, mat)
    o.location = at
    o.scale = scale
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def pipe(name, c, mat, points, r=0.018):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 4
    sp = cu.splines.new("POLY")
    sp.points.add(len(points) - 1)
    for i, p in enumerate(points):
        sp.points[i].co = (p[0], p[1], p[2], 1.0)
    o = bpy.data.objects.new(name, cu)
    c.objects.link(o)
    o.data.materials.append(mat)
    return o


def gx(v):
    return v / 100.0


# --- The hull: a lofted shell, open at the top, with her near side cut away along the hold row. ---
def build_hull(c, wood):
    me = bpy.data.meshes.new("hull")
    bm = bmesh.new()
    n_side = 28
    # Her near side is left open along the hold row, between the end posts, from under the cap to the keel strip.
    cx0, cx1 = gx(BAYS[0][0]) + 0.01, gx(BAYS[-1][1]) - 0.01
    cz0, cz1 = z_for(BAY_BOT - 3.0, -0.70), z_for(BAY_TOP + 8.0, -0.85)
    stations = []
    x = X0
    while x <= X1 + 1e-6:
        stations.append(x)
        x += 0.04
    rows = []
    for x in stations:
        b = beam(x)
        gt = lerp_table(TOP, x * 100.0)
        gb = lerp_table(BOT, x * 100.0) - 4.0
        zt = z_for(gt, -b)
        zb = z_for(gb, 0.0)
        p = 4.0 if -2.6 < x < 2.0 else 2.6
        ring = []
        for k in range(-n_side, n_side + 1):
            t = 1.0 - abs(k) / n_side      # 0 at a gunwale, 1 at the keel
            side = -1.0 if k < 0 else 1.0
            y = side * b * (1.0 - t ** p) ** (1.0 / p)
            z = zt + (zb - zt) * t
            ring.append(bm.verts.new((x, y, z)))
        rows.append(ring)
    for i in range(len(rows) - 1):
        for k in range(len(rows[i]) - 1):
            q = (rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k + 1])
            c3 = sum((v.co for v in q), Vector()) / 4.0
            if c3.y < -0.2 and cx0 < c3.x < cx1 and cz0 < c3.z < cz1:
                continue
            bm.faces.new(q)
    bm.faces.new(rows[0])     # the transom
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    o = obj("Hull", me, c, wood)
    for p in o.data.polygons:
        p.use_smooth = True
    so = o.modifiers.new("thick", "SOLIDIFY")
    so.thickness = 0.035
    so.offset = -1
    return o


def build_deck(c, wood):
    me = bpy.data.meshes.new("deck")
    bm = bmesh.new()
    xs = [X0 + 0.04 * i for i in range(int((X1 - X0) / 0.04) + 1)]
    near = [bm.verts.new((x, -beam(x) + 0.03, 0.0)) for x in xs]
    far = [bm.verts.new((x, beam(x) - 0.03, 0.0)) for x in xs]
    for i in range(len(xs) - 1):
        bm.faces.new((near[i], near[i + 1], far[i + 1], far[i]))
    bm.to_mesh(me)
    bm.free()
    o = obj("Deck", me, c, wood)
    so = o.modifiers.new("thick", "SOLIDIFY")
    so.thickness = 0.08
    so.offset = -1
    return o


def build_hold(c_front, c_in, mats):
    # The floor of the hold, and a bulkhead closing each end of the row.
    zf = z_for(FLOOR, 0.0)
    x0, x1 = gx(BAYS[0][0]), gx(BAYS[-1][1])
    box("HoldFloor", c_in, mats["floor"], x0, x1, -0.72, 0.72, zf - 0.05, zf)
    for i, x in enumerate((x0, x1)):
        box("Bulkhead%d" % i, c_in, mats["inner"], x - 0.03, x + 0.03, -0.80, 0.85, zf - 0.05, -0.02)
    # A flat planked wall at the back of the hold, with ribs, the same in every bay, so a room's picture fits any bay.
    box("BackWall", c_in, mats["inner"], x0, x1, 0.62, 0.68, zf - 0.02, -0.06)
    for (a, b) in BAYS:
        for f in (0.25, 0.75):
            rx = gx(a + (b - a) * f)
            box("Rib", c_in, mats["rib"], rx - 0.022, rx + 0.022, 0.56, 0.62, zf, -0.08, bevel=0.004)
        box("WallBeam", c_in, mats["rib"], gx(a), gx(b), 0.54, 0.62, -0.20, -0.08, bevel=0.004)
    # In front: a stout post at each end and between the bays, with knee braces up into the gunwale.
    for px in [BAYS[0][0]] + [b for (a, b) in BAYS]:
        cx = gx(px)
        ztop = z_for(BAY_TOP + 4.0, -0.84)
        zbot = z_for(BAY_BOT + 6.0, -0.70)
        box("Post", c_front, mats["post"], cx - gx(POST / 2), cx + gx(POST / 2), -0.88, -0.74, zbot, ztop, bevel=0.006)
        for side in (-1, 1):
            if (px == BAYS[0][0] and side < 0) or (px == BAYS[-1][1] and side > 0):
                continue
            k = box("Knee", c_front, mats["post"], 0, gx(17), -0.86, -0.77, 0, gx(4), bevel=0.004)
            k.location = (cx + side * gx(POST / 2), 0, z_for(BAY_TOP + 24.0, -0.84))
            k.rotation_euler = (0, math.radians(-40 if side > 0 else 220), 0)
            if side < 0:
                k.location.x -= 0.0
    # The gunwale cap along the top of the opening and the keel strip along its foot, in front of the rooms.
    box("Cap", c_front, mats["beam"], gx(BAYS[0][0] - 6), gx(BAYS[-1][1] + 6), -0.90, -0.76,
        z_for(BAY_TOP + 9.0, -0.85), z_for(BAY_TOP - 1.0, -0.85), bevel=0.005)
    box("Sill", c_front, mats["beam"], gx(BAYS[0][0] - 6), gx(BAYS[-1][1] + 6), -0.80, -0.62,
        z_for(BAY_BOT + 8.0, -0.70), z_for(BAY_BOT - 3.0, -0.70), bevel=0.005)


def bay_x(i, f):
    a, b = BAYS[i]
    return gx(a + (b - a) * f)


def lamp(c, mats, x, z, name):
    cyl(name + "Cap", c, mats["iron"], (x, 0.55, z + 0.05), 0.022, 0.02)
    sphere(name + "Glass", c, mats["lampglow"], (x, 0.55, z), 0.03, (1, 1, 1.35))
    li = bpy.data.lights.new(name, "POINT")
    li.energy = 14.0
    li.color = (1.0, 0.72, 0.42)
    li.shadow_soft_size = 0.05
    lo = bpy.data.objects.new(name, li)
    c.objects.link(lo)
    lo.location = (x, 0.35, z)


def room_boiler(c, mats, i):
    zf = z_for(FLOOR, 0.0)
    cx = bay_x(i, 0.48)
    box("BoilerPlinth", c, mats["iron_dark"], cx - 0.26, cx + 0.26, -0.05, 0.45, zf, zf + 0.06, bevel=0.01)
    cyl("BoilerBody", c, mats["iron"], (cx, 0.2, zf + 0.30), 0.23, 0.42)
    sphere("BoilerDome", c, mats["iron"], (cx, 0.2, zf + 0.51), 0.23, (1, 1, 0.55))
    for k in range(5):
        cyl("Band", c, mats["iron_dark"], (cx, 0.2, zf + 0.13 + k * 0.085), 0.236, 0.018)
    cyl("Firedoor", c, mats["iron_dark"], (cx, -0.03, zf + 0.26), 0.085, 0.02, axis="Y")
    for k in range(-2, 3):
        box("Grate", c, mats["fire"], cx + k * 0.03 - 0.009, cx + k * 0.03 + 0.009, -0.06, -0.04, zf + 0.20, zf + 0.32)
    li = bpy.data.lights.new("FireLight", "POINT")
    li.energy = 18.0
    li.color = (1.0, 0.45, 0.15)
    lo = bpy.data.objects.new("FireLight", li)
    c.objects.link(lo)
    lo.location = (cx, -0.25, zf + 0.26)
    top = zf + 0.62
    pipe("PipeUp", c, mats["copper"], [(cx, 0.2, top - 0.05), (cx, 0.2, -0.05)], 0.03)
    pipe("PipeL", c, mats["copper"], [(cx - 0.2, 0.15, zf + 0.42), (cx - 0.32, 0.15, zf + 0.42), (cx - 0.32, 0.15, -0.05)], 0.02)
    pipe("PipeR", c, mats["copper"], [(cx + 0.2, 0.15, zf + 0.42), (cx + 0.34, 0.15, zf + 0.42), (cx + 0.34, 0.15, -0.05)], 0.02)
    cyl("Gauge", c, mats["brass"], (cx + 0.34, 0.08, zf + 0.62), 0.04, 0.02, axis="Y")
    box("Coal", c, mats["iron_dark"], cx - 0.46, cx - 0.30, -0.25, -0.05, zf, zf + 0.09, bevel=0.02)
    lamp(c, mats, bay_x(i, 0.15), z_for(BAY_TOP + 30.0, 0.55), "BoilerLamp")


def room_cargo(c, mats, i):
    zf = z_for(FLOOR, 0.0)
    x = bay_x(i, 0.5)
    box("CrateA", c, mats["crate"], x + 0.04, x + 0.40, 0.05, 0.45, zf, zf + 0.30, bevel=0.01)
    box("CrateB", c, mats["crate"], x + 0.10, x + 0.34, 0.12, 0.40, zf + 0.30, zf + 0.50, bevel=0.01)
    box("CrateC", c, mats["crate"], x - 0.46, x - 0.18, 0.10, 0.45, zf, zf + 0.24, bevel=0.01)
    cyl("Barrel", c, mats["barrel"], (x - 0.05, 0.30, zf + 0.20), 0.12, 0.40)
    for k, (dx, dz, s) in enumerate([(-0.12, 0.08, 1.0), (-0.30, 0.30, 0.8), (0.02, 0.07, 0.85)]):
        sphere("Sack%d" % k, c, mats["sack"], (x + dx, -0.12, zf + dz), 0.11 * s, (1.1, 0.8, 0.75))
    # A shelf on the far wall with jars, clear of where the stores board hangs on the left.
    box("Shelf", c, mats["crate"], x - 0.10, x + 0.46, 0.55, 0.72, zf + 0.70, zf + 0.73)
    for k in range(4):
        cyl("Jar%d" % k, c, mats["jar"], (x + 0.0 + k * 0.12, 0.64, zf + 0.78), 0.035, 0.09)
    lamp(c, mats, bay_x(i, 0.82), z_for(BAY_TOP + 30.0, 0.55), "CargoLamp")


def room_empty(c, mats, i):
    zf = z_for(FLOOR, 0.0)
    lamp(c, mats, bay_x(i, 0.3), z_for(BAY_TOP + 30.0, 0.55), "EmptyLamp")
    cyl("Rope", c, mats["sack"], (bay_x(i, 0.75), 0.3, zf + 0.025), 0.10, 0.05)


def build():
    clear()
    sc = bpy.context.scene
    mats = {
        "outer": mat_planks("Planks", rgb("#7a5434"), rgb("#5e4029"), rgb("#2a1a10")),
        "deck": mat_planks("DeckPlanks", rgb("#8a6440"), rgb("#74522f"), rgb("#2a1a10"), width=0.9, height=0.06, flat=True),
        "inner": mat_planks("InnerPlanks", rgb("#4a3424"), rgb("#3c2a1d"), rgb("#1a100a")),
        "floor": mat_planks("FloorPlanks", rgb("#5e4330"), rgb("#4d3626"), rgb("#1a100a"), width=0.7, height=0.07, flat=True),
        "rib": mat_plain("Rib", rgb("#3a281b"), rough=0.8),
        "beam": mat_planks("Beams", rgb("#5e4029"), rgb("#523823"), rgb("#24160d"), width=1.6, height=0.05),
        "post": mat_planks("Posts", rgb("#5a3d27"), rgb("#4f3522"), rgb("#24160d"), width=2.0, height=0.04, flip=True),
        "iron": mat_plain("Iron", rgb("#5b5a5c"), metal=0.6, rough=0.45),
        "iron_dark": mat_plain("IronDark", rgb("#3a3838"), metal=0.5, rough=0.6),
        "copper": mat_plain("Copper", rgb("#b56a3a"), metal=0.9, rough=0.35),
        "brass": mat_plain("Brass", rgb("#c19a4a"), metal=0.9, rough=0.3),
        "fire": mat_plain("Fire", rgb("#ff9a30"), glow=(1.0, 0.55, 0.15, 1.0), strength=12.0),
        "lampglow": mat_plain("LampGlow", rgb("#ffd08a"), glow=(1.0, 0.75, 0.4, 1.0), strength=10.0),
        "crate": mat_planks("Crate", rgb("#a07a4c"), rgb("#8d6a40"), rgb("#3a2814"), width=2.0, height=0.06, flip=True),
        "barrel": mat_planks("Barrel", rgb("#7d5634"), rgb("#6d4a2c"), rgb("#2a1a10"), width=2.0, height=0.05, flip=True),
        "sack": mat_plain("Sack", rgb("#b39a6e"), rough=0.95),
        "jar": mat_plain("Jar", rgb("#6f8a6a"), rough=0.2),
    }
    front = coll("HullFront")
    inner = coll("HullInside")
    build_hull(front, mats["outer"])
    build_deck(inner, mats["deck"])
    build_hold(front, inner, mats)
    rooms = {"boiler": coll("Room_boiler"), "cargo": coll("Room_cargo"), "empty": coll("Room_empty")}
    room_boiler(rooms["boiler"], mats, 0)
    room_cargo(rooms["cargo"], mats, 1)
    room_empty(rooms["empty"], mats, 2)
    # Light: daylight from high on the left and in front, and a cool sky.
    lt = coll("Lights")
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 3.2
    sun.color = (1.0, 0.93, 0.82)
    so = bpy.data.objects.new("Sun", sun)
    lt.objects.link(so)
    so.rotation_euler = (math.radians(55), math.radians(-25), math.radians(-30))
    w = sc.world or bpy.data.worlds.new("World")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.5, 0.62, 1.0)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    # The camera: orthographic, 15 degrees down, framing exactly Ship.PAINTED_AT.
    cam = bpy.data.cameras.new("Camera")
    cam.type = "ORTHO"
    cam.ortho_scale = FRAME[2] / 100.0
    co = bpy.data.objects.new("Camera", cam)
    sc.collection.objects.link(co)
    cx = (FRAME[0] + FRAME[2] / 2) / 100.0
    cv = -(FRAME[1] + FRAME[3] / 2) / 100.0
    centre = Vector((cx, 0.0, cv / CA))
    d = Vector((0.0, CA, -SA))
    co.location = centre - d * 10.0
    co.rotation_euler = (math.radians(75), 0, 0)
    sc.camera = co
    sc.render.resolution_x, sc.render.resolution_y = RES
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = True
    sc.render.engine = "BLENDER_EEVEE"
    sc.view_settings.view_transform = "Standard"
    return {"objects": len(bpy.data.objects)}


result = build()


# --- Renders: the guide for painting, and the mask of what stands in front of the rooms. ---
OUT = "F:/Dev/gasp-fable/art/blender/renders/"


def render(name, show):
    sc = bpy.context.scene
    for c in bpy.data.collections:
        c.hide_render = c.name not in show and c.name != "Lights"
    sc.render.filepath = OUT + name + ".png"
    bpy.ops.render.render(write_still=True)


def passes(tag="v3"):
    rooms = ["Room_boiler", "Room_cargo", "Room_empty"]
    render("guide_" + tag, ["HullFront", "HullInside"] + rooms)
    render("front_" + tag, ["HullFront"])
    for c in bpy.data.collections:
        c.hide_render = False
