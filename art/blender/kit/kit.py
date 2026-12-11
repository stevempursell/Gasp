# The kit test (docs: "Fully modular ships" proposal, stage 1). A ship is a frame (her hull, deck and rigging, one
# authored piece) and rooms (modelled in one standard cell, each rendered alone, any room fits any cell).
# Everything is rendered straight from Blender at the game's 2 texels to the unit, with no paint-over pass.
# Blender never renders a finished picture. Each piece is shot three times: its flat painted colours ("_alb"),
# its light on plain white clay ("_lit"), and one flat colour per object ("_id"). assemble.py paints the
# picture from those, so nothing shiny, metallic or physically lit ever reaches the game.
#   python3 kit.py <out_dir>          needs "pip install bpy"; textures.py makes the textures first
# One Blender unit is 100 game units. The camera is orthographic and looks down 15 degrees, as the ship paintings do.
import bpy, bmesh, math, sys, random
from mathutils import Vector

OUT = sys.argv[-1]
TILT = math.radians(15)
CT, ST = math.cos(TILT), math.sin(TILT)
W, HC, D = 1.1, 1.0 / CT, 0.55          # a cell: 110 units wide, 100 tall on screen, and how deep the room goes
PX = 200.0                               # pixels to the Blender unit
# The frame used for the test: which cells she has, as (column, row), row 0 just under the deck.
CELLS = [(0, 0), (1, 0), (2, 0), (3, 0), (1, 1), (2, 1)]
FRAME_PX = (1640, 1420)                  # the frame picture's size
ORIGIN_PX = (360, 960)                   # where the deck's front edge at x = 0 lands in it


def reset(res, centre):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 64
    sc.cycles.use_denoising = False
    sc.cycles.filter_width = 0.01
    sc.cycles.max_bounces = 3
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.30, 0.34, 0.48, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    cam = bpy.data.cameras.new("C"); cam.type = "ORTHO"; cam.ortho_scale = max(res) / PX
    cam.clip_end = 100
    co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co); sc.camera = co
    d = Vector((0, CT, -ST))
    co.location = Vector(centre) - d * 20
    co.rotation_euler = (math.radians(90) - TILT, 0, 0)
    MATS.clear()
    random.seed(sum(res) * 31 + int(centre[0] * 1000))
    return sc


def rgb(h):
    h = h.lstrip("#"); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x ** 2.2 for x in c) + (1,)


MATS = {}


def mat(name, col, rough=0.8, metal=0.0, glow=0.0, tex=None, scale=1.6, rust=0.0, pull=0.4, blend=0.0):
    """A material is a flat painted colour. "tex" is a painted texture, box-mapped so no model needs unwrapping,
    pulled part of the way ("pull") toward the part's own colour so parts differ but keep the brushwork.
    "glow" marks a thing that gives light. Roughness, metal and rust are ignored: nothing here is shiny."""
    key = (name, col, tex, scale)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = rgb(col)
    m["glow"] = float(glow)
    if tex:
        co = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping")
        im = nt.nodes.new("ShaderNodeTexImage"); im.image = bpy.data.images.load("%s/%s.png" % (OUT, tex), check_existing=True)
        im.projection = "BOX"; im.projection_blend = blend
        mp.inputs["Scale"].default_value = (scale, scale, scale)
        mp.inputs["Location"].default_value = (random.random(), random.random(), random.random())
        mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MIX"
        mix.inputs[0].default_value = pull
        mix.inputs[7].default_value = rgb(col)
        nt.links.new(co.outputs["Object"], mp.inputs["Vector"]); nt.links.new(mp.outputs[0], im.inputs[0])
        nt.links.new(im.outputs[0], mix.inputs[6]); nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    MATS[key] = m
    return m


JIT = 0.012     # how far out of true a hand-built thing sits, in Blender units (about two pixels)


def add(o, m):
    o.data.materials.append(m); return o


def box(m, x0, x1, y0, y1, z0, z1, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
    o = bpy.context.object; o.scale = (x1 - x0, y1 - y0, z1 - z0)
    bpy.ops.object.transform_apply(scale=True)
    if JIT:         # nothing a crew nailed up is square: a slight lean, less on long things
        o.rotation_euler = (0, random.uniform(-1, 1) * JIT / max(0.05, x1 - x0, z1 - z0) * 2, 0)
    if bevel:
        mod = o.modifiers.new("b", "BEVEL"); mod.width = bevel; mod.segments = 2
    return add(o, m)


def cyl(m, at, r, depth, axis="Z", verts=24, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, vertices=verts, location=at)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=depth, vertices=verts, location=at)
    o = bpy.context.object
    if axis == "Y": o.rotation_euler = (math.radians(90), 0, 0)
    if axis == "X": o.rotation_euler = (0, math.radians(90), 0)
    bpy.ops.object.shade_smooth()
    return add(o, m)


def ball(m, at, r, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=at, segments=32, ring_count=16)
    o = bpy.context.object; o.scale = scale; bpy.ops.object.shade_smooth()
    return add(o, m)


def rod(m, a, b, r):
    """A round bar from a to b: ropes, rails, rungs."""
    a, b = Vector(a), Vector(b)
    if JIT:
        a = a + Vector((random.uniform(-1, 1), 0, random.uniform(-1, 1))) * JIT * 0.5
        b = b + Vector((random.uniform(-1, 1), 0, random.uniform(-1, 1))) * JIT * 0.5
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=(b - a).length, vertices=8, location=(a + b) / 2)
    o = bpy.context.object
    o.rotation_euler = (b - a).to_track_quat("Z", "Y").to_euler()
    return add(o, m)


def point(at, energy, col=(1.0, 0.72, 0.38), soft=0.05):
    l = bpy.data.lights.new("L", "POINT"); l.energy = energy; l.color = col; l.shadow_soft_size = soft
    o = bpy.data.objects.new("L", l); bpy.context.scene.collection.objects.link(o); o.location = at


def key(strength):
    """The key light: warm, from the front and upper left, the same for every piece, so they all match."""
    l = bpy.data.lights.new("K", "SUN"); l.energy = strength; l.color = (1.0, 0.86, 0.68); l.angle = math.radians(50)
    o = bpy.data.objects.new("K", l); bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = (math.radians(62), 0, math.radians(-22))


IRON = lambda: mat("iron", "5a5862", tex="iron", scale=2.2, pull=0.25)
DARK = lambda: mat("darkiron", "2c282e", 0.55, 0.8)
BRASS = lambda: mat("brass", "c9a04e", 0.3, 1.0)
COPPER = lambda: mat("copper", "b36a43", 0.35, 1.0)
WOODT = lambda n, c, s=1.6: mat(n, c, tex="planks", scale=s, pull=0.6)


def lantern(x, z, y=None):
    y = D - 0.035 if y is None else y
    box(DARK(), x - 0.03, x + 0.03, y - 0.05, y + 0.02, z - 0.07, z + 0.075, 0.006)
    box(mat("flame", "ffd98a", glow=10.0), x - 0.02, x + 0.02, y - 0.058, y - 0.02, z - 0.05, z + 0.05)
    rod(DARK(), (x, y, z + 0.075), (x, y + 0.03, z + 0.13), 0.006)
    point((x, y - 0.15, z), 20.0)


def rivets(x0, x1, y, z, n, r=0.012):
    for k in range(n):
        ball(DARK(), (x0 + (x1 - x0) * k / max(1, n - 1), y, z), r)


# --- Rooms. Each is built in the cell from (0, 0, 0) to (W, D, HC). ---

def shell():
    global JIT
    keep, JIT = JIT, 0.0        # the shell is shared by every cell and has to tile, so it stays true
    box(mat("back", "4a3230", tex="planks", scale=1.6, pull=0.82), 0, W, D, D + 0.04, 0, HC + 0.2)
    box(mat("floor", "8a623f", tex="deck", scale=2.4), 0, W, 0, D, 0, 0.055)
    for x in (0.36, 0.74):
        box(WOODT("rib", "36231e"), x - 0.035, x + 0.035, D - 0.04, D, 0.055, HC + 0.2)
    box(WOODT("wallbeam", "36231e"), 0, W, D - 0.05, D, HC * 0.62, HC * 0.62 + 0.055)
    # The frame every cell shares: half a post each side, a sill and a beam. Two neighbours make one whole post,
    # so a room's edges are always hidden and any room fits any cell.
    fr = WOODT("frame", "5a3a2b", 2.2)
    box(fr, 0, 0.04, -0.03, 0.05, 0, HC, 0.004); box(fr, W - 0.04, W, -0.03, 0.05, 0, HC, 0.004)
    box(fr, 0, W, -0.03, 0.05, HC - 0.085, HC, 0.004); box(fr, 0, W, -0.03, 0.05, 0, 0.05, 0.004)
    for x0, sx in ((0.04, 1), (W - 0.04, -1)):     # corner braces
        o = box(fr, -0.012, 0.012, -0.02, 0.03, -0.11, 0.11)
        o.rotation_euler = (0, math.radians(45) * sx, 0); o.location = (x0 + 0.07 * sx, 0.005, HC - 0.155)
    ir = mat("bracket", "6a6670", 0.5, 0.9, tex="iron", scale=6.0)
    for x0 in (0, W - 0.08):
        for z0 in (0, HC - 0.085):
            box(ir, x0, x0 + 0.08, -0.037, -0.03, z0, z0 + 0.085)
            ball(DARK(), (x0 + 0.04, -0.04, z0 + 0.043), 0.013)
    JIT = keep
    key(1.5)


def room_empty():
    lantern(0.9, 0.72)
    box(WOODT("loose", "8a623f"), 0.3, 0.78, 0.2, 0.3, 0.055, 0.075)
    ball(mat("sack", "b59a72", 0.95), (0.86, 0.3, 0.11), 0.075, (1.3, 0.9, 0.7))
    o = rod(mat("rope", "a08a5c", 0.9), (0.18, 0.28, 0.07), (0.3, 0.28, 0.07), 0.05)


def room_boiler():
    x = 0.52
    box(mat("plinth", "5d5857", 0.9), x - 0.3, x + 0.3, 0.1, 0.5, 0.055, 0.11, 0.012)
    cyl(IRON(), (x, 0.3, 0.37), 0.25, 0.5); ball(IRON(), (x, 0.3, 0.6), 0.25, (1, 1, 0.62))
    for z in (0.15, 0.37, 0.59):
        cyl(DARK(), (x, 0.3, z), 0.258, 0.04)
        for k in range(9):
            a = math.pi * (1.1 + 0.8 * k / 8)
            ball(mat("rivet", "7a7680", 0.4, 0.9), (x + math.cos(a) * 0.262, 0.3 + math.sin(a) * 0.262, z), 0.014)
    box(DARK(), x - 0.1, x + 0.1, 0.035, 0.06, 0.2, 0.4, 0.02)
    box(mat("fire", "ffb347", glow=16.0), x - 0.07, x + 0.07, 0.03, 0.04, 0.22, 0.38)
    for k in range(4):
        box(DARK(), x - 0.058 + k * 0.035, x - 0.044 + k * 0.035, 0.022, 0.032, 0.21, 0.39)
    point((x, -0.12, 0.3), 3.0, (1.0, 0.5, 0.2))
    cyl(COPPER(), (x, 0.3, 0.9), 0.04, 0.4); cyl(BRASS(), (x, 0.3, 0.76), 0.06, 0.03)
    cyl(COPPER(), (0.15, 0.42, 0.65), 0.025, 0.85); cyl(COPPER(), (0.21, 0.42, 0.42), 0.025, 0.14, "X")
    ball(mat("valve", "b3342a", 0.4), (0.15, 0.38, 0.66), 0.055)
    cyl(COPPER(), (0.93, 0.42, 0.72), 0.025, 0.7); cyl(COPPER(), (0.85, 0.42, 0.42), 0.025, 0.18, "X")
    cyl(BRASS(), (0.93, 0.37, 0.8), 0.065, 0.035, "Y"); cyl(mat("paper", "e6d6ae"), (0.93, 0.35, 0.8), 0.05, 0.006, "Y")
    cyl(DARK(), (0.13, 0.15, 0.11), 0.065, 0.11, r2=0.08)
    for k in range(5):
        ball(mat("coal", "1c1a1e", 0.9), (0.10 + 0.03 * (k % 3), 0.14 + 0.02 * (k % 2), 0.17 + 0.012 * (k % 2)), 0.026)
    lantern(0.07, 0.78)


def crate(x0, x1, y0, y1, z0, z1):
    c = mat("crate", "b08552", tex="planks", scale=3.2, pull=0.55); dk = mat("cratedark", "6a4a30", tex="planks", scale=3.2)
    box(c, x0, x1, y0, y1, z0, z1)
    t = 0.028
    for a, b in ((z0, z0 + t), (z1 - t, z1)):
        box(dk, x0 - 0.005, x1 + 0.005, y0 - 0.01, y0, a, b)
    for a, b in ((x0, x0 + t), (x1 - t, x1)):
        box(dk, a, b, y0 - 0.01, y0, z0, z1)
    w, h = x1 - x0, z1 - z0
    o = box(dk, -t / 2, t / 2, -0.005, 0.005, -0.5, 0.5)
    o.scale = (1, 1, math.hypot(w, h) - 0.04); o.rotation_euler = (0, math.atan2(w, h), 0)
    o.location = ((x0 + x1) / 2, y0 - 0.007, (z0 + z1) / 2)


def room_cargo():
    crate(0.12, 0.44, 0.12, 0.38, 0.055, 0.32); crate(0.6, 0.95, 0.14, 0.42, 0.055, 0.38)
    crate(0.66, 0.92, 0.16, 0.4, 0.38, 0.6)
    cyl(mat("barrel", "8c5a38", tex="planks", scale=3.0, pull=0.6), (0.52, 0.34, 0.26), 0.105, 0.4)
    for z in (0.12, 0.4):
        cyl(DARK(), (0.52, 0.34, z), 0.11, 0.03)
    sk = mat("sack", "b59a72", 0.95)
    ball(sk, (0.28, 0.24, 0.39), 0.095, (1.25, 0.9, 0.72)); ball(sk, (0.46, 0.1, 0.12), 0.09, (1.25, 0.9, 0.72))
    ball(sk, (0.62, 0.08, 0.11), 0.078, (1.1, 0.9, 0.78))
    box(WOODT("shelf", "4f3324"), 0.18, 0.64, D - 0.11, D, 0.8, 0.825)
    for k, c in enumerate(("4e7a78", "8a5a3a", "6f8f4a", "b9aa94")):
        cyl(mat("jar%d" % k, c, 0.2), (0.25 + k * 0.105, D - 0.055, 0.862), 0.034, 0.075)
    lantern(0.95, 0.76)


def room_tank():
    for x, col in ((0.3, "9a4634"), (0.64, "5f8ea0")):
        t = mat("tank" + col, col, tex="iron", scale=2.6, pull=0.7)
        cyl(t, (x, 0.3, 0.42), 0.15, 0.6); ball(t, (x, 0.3, 0.72), 0.15, (1, 1, 0.6))
        for z in (0.16, 0.44, 0.7):
            cyl(BRASS(), (x, 0.3, z), 0.157, 0.028)
        box(WOODT("pallet", "6a4a30"), x - 0.17, x + 0.17, 0.13, 0.47, 0.055, 0.12, 0.008)
        cyl(BRASS(), (x, 0.14, 0.56), 0.05, 0.025, "Y"); cyl(mat("paper", "e6d6ae"), (x, 0.126, 0.56), 0.038, 0.006, "Y")
        cyl(mat("wheel", "b3342a", 0.4), (x + 0.07, 0.15, 0.3), 0.04, 0.012, "Y", 12)
        cyl(COPPER(), (x, 0.3, 0.95), 0.025, 0.3)
    cyl(COPPER(), (0.47, 0.24, 0.24), 0.02, 0.1, "X")
    box(BRASS(), 0.885, 0.975, 0.2, 0.3, 0.055, 0.78, 0.008)          # a sight glass, left dark for the game to fill
    box(mat("glassdark", "1d181c", 0.2), 0.905, 0.955, 0.19, 0.202, 0.12, 0.72)
    box(mat("level", "ffb347", glow=5.0), 0.91, 0.95, 0.184, 0.195, 0.12, 0.44)
    lantern(0.09, 0.8)


def room_forge():
    brick = mat("brick", "8a4a36", tex="brick", scale=2.6, pull=0.2)
    box(brick, 0.1, 0.5, 0.18, D, 0.055, 0.62, 0.01); box(brick, 0.2, 0.4, 0.28, D, 0.62, HC, 0.01)
    box(mat("hearth", "f08a30", glow=4.0), 0.18, 0.42, 0.17, 0.19, 0.2, 0.44)
    box(DARK(), 0.15, 0.45, 0.15, 0.18, 0.44, 0.5, 0.01); box(DARK(), 0.15, 0.45, 0.15, 0.18, 0.14, 0.2, 0.01)
    point((0.3, 0.0, 0.34), 4.0, (1.0, 0.5, 0.2))
    # The anvil on its block, a hammer, a quench bucket and tongs on the wall.
    box(WOODT("block", "6a4a30", 3.0), 0.62, 0.86, 0.14, 0.36, 0.055, 0.24, 0.008)
    box(DARK(), 0.66, 0.82, 0.18, 0.32, 0.24, 0.32); box(DARK(), 0.58, 0.92, 0.16, 0.34, 0.32, 0.4, 0.012)
    cyl(DARK(), (0.95, 0.25, 0.37), 0.03, 0.1, "X", 12, r2=0.004)
    rod(WOODT("handle", "8a623f"), (0.62, 0.22, 0.415), (0.8, 0.26, 0.415), 0.012); box(DARK(), 0.6, 0.66, 0.19, 0.25, 0.4, 0.45)
    cyl(mat("bucketw", "7c5238", tex="planks", scale=3.0), (0.98, 0.2, 0.12), 0.07, 0.13)
    for k in range(3):
        rod(DARK(), (0.62 + k * 0.1, D - 0.02, 0.86), (0.64 + k * 0.1, D - 0.02, 0.62), 0.01)
    box(WOODT("rack", "4f3324"), 0.56, 0.9, D - 0.03, D, 0.86, 0.89)
    lantern(1.0, 0.78)


def piece_ladder():
    """A ladder up through the ceiling, drawn over whatever room is in the cell."""
    wd = WOODT("ladder", "8a623f", 3.0)
    for x in (0.86, 1.0):
        rod(wd, (x, 0.1, 0.055), (x, 0.1, HC + 0.05), 0.014)
    for k in range(9):
        rod(wd, (0.86, 0.1, 0.14 + k * 0.105), (1.0, 0.1, 0.14 + k * 0.105), 0.011)
    key(1.5)


ROOMS = {"empty": room_empty, "boiler": room_boiler, "cargo": room_cargo, "tank": room_tank, "forge": room_forge}


# --- The frame: her hull, deck and rigging, as one picture with the cells left for rooms. ---

def spline(pts, n=10):
    """A smooth curve through points (Catmull-Rom)."""
    out = []
    P = [pts[0]] + list(pts) + [pts[-1]]
    for i in range(1, len(P) - 2):
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * ((2 * P[i][a]) + (-P[i - 1][a] + P[i + 1][a]) * t + (2 * P[i - 1][a] - 5 * P[i][a] + 4 * P[i + 1][a] - P[i + 2][a]) * t * t
                                    + (-P[i - 1][a] + 3 * P[i][a] - 3 * P[i + 1][a] + P[i + 2][a]) * t ** 3) for a in (0, 1)))
    out.append(tuple(pts[-1]))
    return out


SHEER = [(-1.45, 0.30), (-0.8, 0.12), (0.0, 0.03), (2.2, 0.0), (4.4, 0.05), (5.3, 0.22), (6.15, 0.62)]
KEEL = [(-1.45, 0.30), (-1.35, -0.45), (-0.7, -1.25), (0.5, -2.0), (1.1, -2.24), (3.3, -2.24), (4.1, -2.0), (5.0, -1.3), (5.75, -0.4), (6.15, 0.62)]


def curve_z(pts, x):
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        if x0 <= x <= x1 and x1 > x0:
            return z0 + (z1 - z0) * (x - x0) / (x1 - x0)
    return pts[-1][1]


def build_frame():
    sheer = spline(SHEER, 8)
    keel = sorted(spline(KEEL, 8))
    # The hull's near side: a skin between the sheer and the keel that bellies toward you, so the light rolls over it.
    bm = bmesh.new()
    nx, nz = 90, 16
    grid = []
    for i in range(nx + 1):
        x = -1.45 + (6.15 + 1.45) * i / nx
        zt, zb = curve_z(sheer, x), min(curve_z(keel, x), curve_z(sheer, x))
        col = []
        for j in range(nz + 1):
            v = j / nz
            end = math.sin(math.pi * i / nx) ** 0.5
            col.append(bm.verts.new((x, -0.03 - 0.32 * end * math.sin(math.pi * min(1.0, v * 1.15)) ** 0.8, zt + (zb - zt) * v)))
        grid.append(col)
    for i in range(nx):
        for j in range(nz):
            bm.faces.new([grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("hull"); bm.to_mesh(me)
    for p in me.polygons:
        p.use_smooth = True
    hull = bpy.data.objects.new("hull", me); bpy.context.scene.collection.objects.link(hull)
    hull.data.materials.append(mat("hullwood", "6b4a36", tex="hull", scale=0.3, pull=0.12))
    # Her wale along the sheer, the keel strip, and iron patch plates.
    wale = WOODT("wale", "4a2f24", 2.0)
    for (x0, z0), (x1, z1) in zip(sheer, sheer[1:]):
        rod(wale, (x0, -0.05, z0 - 0.03), (x1, -0.05, z1 - 0.03), 0.045)
    plate = mat("plate", "6a6670", tex="iron", scale=1.6, pull=0.2)
    for x, z, w, h in ((-0.75, -0.55, 0.5, 0.36), (4.75, -0.6, 0.55, 0.4), (3.6, -1.75, 0.5, 0.3)):
        o = box(plate, x, x + w, -0.33, -0.3, z, z + h, 0.004)
    # The deck: planks running back from the front edge, and the far rail.
    deck = mat("deck", "94683f", tex="deck", scale=1.5, pull=0.2)
    box(deck, -1.3, 5.6, 0.0, 0.95, -0.04, 0.0)
    for i in range(0, len(sheer) - 1):
        (x0, z0), (x1, z1) = sheer[i], sheer[i + 1]
        rod(wale, (x0, 0.98, z0 + 0.05), (x1, 0.98, z1 + 0.05), 0.035)
    rope = mat("rope", "a08a5c", 0.9)
    posts = [-1.2, -0.6, 0.0, 0.7, 2.9, 3.6, 4.3, 5.0]
    for i, x in enumerate(posts):
        rod(wale, (x, 0.02, 0.0), (x, 0.02, 0.3), 0.022); ball(BRASS(), (x, 0.02, 0.31), 0.028)
        if i and x - posts[i - 1] < 1.0:
            a, b = posts[i - 1], x
            for k in range(6):
                t0, t1 = k / 6, (k + 1) / 6
                sag = lambda t: 0.27 - 0.07 * math.sin(math.pi * t)
                rod(rope, (a + (b - a) * t0, 0.02, sag(t0)), (a + (b - a) * t1, 0.02, sag(t1)), 0.012)
    # The wheelhouse at the stern: posts, a plank roof, and her wheel.
    for x in (-1.15, -0.25):
        for y in (0.15, 0.8):
            rod(wale, (x, y, 0.0), (x, y, 0.95), 0.035)
    roof = box(WOODT("roof", "6b452f", 2.2), -1.3, -0.1, 0.05, 0.9, 0.95, 1.0, 0.01); roof.rotation_euler = (0, math.radians(-3), 0)
    cyl(wale, (-0.62, 0.42, 0.25), 0.045, 0.5)
    whl = (-0.62, 0.34, 0.55)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.2, minor_radius=0.022, location=whl, rotation=(math.radians(90), 0, 0))
    add(bpy.context.object, WOODT("wheel", "7c5238", 3.0))
    for k in range(8):
        a = k * math.pi / 4
        rod(WOODT("wheel", "7c5238", 3.0), whl, (whl[0] + math.cos(a) * 0.27, whl[1], whl[2] + math.sin(a) * 0.27), 0.013)
    ball(BRASS(), whl, 0.04)
    # The heat tank amidships: glass with the orange liquid, brass bands.
    tx = 1.95
    cyl(mat("heat", "e8842c", glow=0.5), (tx, 0.45, 0.36), 0.25, 0.55)
    cyl(mat("glass", "3a3444", 0.1, 0.3), (tx, 0.45, 0.78), 0.27, 0.3); ball(mat("glass", "3a3444", 0.1, 0.3), (tx, 0.45, 0.93), 0.27, (1, 1, 0.55))
    for z in (0.1, 0.62, 0.92):
        cyl(BRASS(), (tx, 0.45, z), 0.285, 0.05)
    for sx in (-1, 1):
        rod(DARK(), (tx + sx * 0.2, 0.3, 0.0), (tx + sx * 0.2, 0.3, 0.1), 0.02)
    point((tx, 0.0, 0.4), 6.0, (1.0, 0.6, 0.25), 0.2)
    # The forge bench under an awning, toward the bow, and crates lashed on deck.
    for x in (2.95, 3.95):
        for y in (0.12, 0.78):
            rod(wale, (x, y, 0.0), (x, y, 0.78), 0.022)
    aw = box(mat("awning", "b9a27c", tex="canvas", scale=0.9, pull=0.2), 2.85, 4.05, 0.05, 0.85, 0.78, 0.8); aw.rotation_euler = (0, math.radians(4), 0)
    box(WOODT("bench", "6a4a30", 2.5), 3.1, 3.8, 0.3, 0.6, 0.22, 0.27, 0.006)
    for x in (3.14, 3.76):
        box(WOODT("bench", "6a4a30", 2.5), x - 0.03, x + 0.03, 0.32, 0.58, 0.0, 0.22)
    box(DARK(), 3.3, 3.62, 0.38, 0.52, 0.27, 0.36, 0.015)
    crate(4.5, 4.8, 0.3, 0.6, 0.0, 0.28); crate(4.85, 5.1, 0.35, 0.6, 0.0, 0.22)
    # The hatch and the ladder's head, over column 1.
    box(DARK(), W + 0.82, W + 1.04, 0.05, 0.3, -0.035, 0.004)
    # The balloon: patched canvas in a rope net, tail fins, the burner hanging under it.
    bc = (2.65, 0.45, 3.05)
    env = ball(mat("canvas", "b9a27c", tex="canvas", scale=0.27, pull=0.15, blend=0.08), bc, 1.0, (2.75, 1.2, 1.18))
    bpy.ops.object.transform_apply(scale=True)
    lump = bpy.data.textures.new("lump", "CLOUDS"); lump.noise_scale = 0.8
    env.modifiers.new("s", "SUBSURF").levels = 1
    dm = env.modifiers.new("d", "DISPLACE"); dm.texture = lump; dm.strength = 0.07; dm.texture_coords = "GLOBAL"
    for k in range(-3, 4):      # hoops of the net round her
        x = bc[0] + k * 0.72 + random.uniform(-0.09, 0.09)
        r = 1.2 * math.sqrt(max(0.02, 1 - ((x - bc[0]) / 2.75) ** 2))
        bpy.ops.mesh.primitive_torus_add(major_radius=r + 0.012, minor_radius=0.02, location=(x, bc[1], bc[2]), rotation=(0, math.radians(90), random.uniform(-0.07, 0.07)))
        o = bpy.context.object; o.scale = (1.18 / 1.2, 1, 1); add(o, rope)
    for a in (-0.5, 0.0, 0.5):  # lines along her
        pts = []
        for i in range(25):
            t = -1 + 2 * i / 24
            rr = math.sqrt(max(0.0, 1 - t * t)) * 1.02
            pts.append((bc[0] + t * 2.75 * 1.005, bc[1] - math.cos(a) * 1.2 * rr, bc[2] + math.sin(a) * 1.18 * rr))
        for p, q in zip(pts, pts[1:]):
            rod(rope, p, q, 0.018)
    for x in (0.75, 1.65, 3.65, 4.55):  # stays down to the deck
        r = math.sqrt(max(0.02, 1 - ((x - bc[0]) / 2.75) ** 2))
        rod(rope, (x, 0.2, bc[2] - 1.18 * r * 0.9), ((x - 0.35) * 0.85 + 0.35, 0.06, 0.0), 0.014)
    fin = mat("fin", "a8926c", tex="canvas", scale=1.0, pull=0.25)
    tail = bc[0] - 2.75
    for sz in (1, -1):                           # tail fins at her stern end, above and below
        box(fin, tail - 0.5, tail + 0.3, 0.43, 0.47, bc[2] + sz * 0.12, bc[2] + sz * 0.62)
        rod(wale, (tail + 0.3, 0.45, bc[2] + sz * 0.62), (tail - 0.52, 0.45, bc[2] + sz * 0.62), 0.02)
    rod(wale, (tail + 0.1, 0.45, bc[2]), (tail - 0.6, 0.45, bc[2]), 0.025)
    bx = 2.75
    cyl(BRASS(), (bx, 0.45, 1.62), 0.1, 0.16, r2=0.13); cyl(mat("burn", "ff9a3c", glow=12.0), (bx, 0.45, 1.71), 0.09, 0.02)
    for sx in (-0.1, 0.1):
        rod(DARK(), (bx + sx, 0.45, 1.7), (bx + sx, 0.45, 1.93), 0.012)
    hose = spline([(tx, 1.05), (tx + 0.15, 1.3), (bx - 0.25, 1.3), (bx, 1.54)], 6)
    for p, q in zip(hose, hose[1:]):
        rod(COPPER(), (p[0], 0.45, p[1]), (q[0], 0.45, q[1]), 0.045)
    point((bx, 0.1, 1.8), 8.0, (1.0, 0.6, 0.3), 0.2)
    # Her propeller and rudder at the stern.
    hub = (-1.3, 0.1, -0.62)
    cyl(DARK(), (hub[0] + 0.1, hub[1], hub[2]), 0.07, 0.3, "X"); ball(BRASS(), (hub[0] - 0.08, hub[1], hub[2]), 0.075)
    for k in range(3):                              # turned a little toward you, as in her painting
        a = k * 2.094 + 0.4
        o = ball(mat("blade", "8a8690", 0.4, 0.9), (0, 0, 0), 1.0, (0.035, 0.1, 0.26))
        o.rotation_euler = (a, 0, math.radians(-40))
        o.location = (hub[0] - 0.06 + math.cos(a) * 0.0 - math.sin(math.radians(40)) * math.sin(a) * -0.0, hub[1], hub[2])
        o.location = Vector(o.location) + o.rotation_euler.to_matrix() @ Vector((0, 0, 0.27))
    box(fin, -1.5, -1.12, 0.12, 0.15, -1.3, -0.82)
    rod(wale, (-1.12, 0.13, -0.7), (-1.12, 0.13, -1.34), 0.022)
    key(1.9)


def ids(sc):
    """Repaint every object one flat colour, for a second picture the outlines are drawn from."""
    sc.cycles.samples = 1
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    for i, o in enumerate([o for o in sc.objects if o.type == "MESH"]):
        m = bpy.data.materials.new("id"); m.use_nodes = True
        nt = m.node_tree; nt.nodes.clear()
        e = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
        random.seed(i * 7919 + 13)
        e.inputs[0].default_value = (random.random(), random.random(), random.random(), 1)
        nt.links.new(e.outputs[0], out.inputs[0])
        o.data.materials.clear(); o.data.materials.append(m)


def albedo(sc):
    """Every material becomes its own flat colour, giving no light and taking none: the painter's local colour."""
    sc.cycles.samples = 24
    sc.cycles.filter_width = 1.3        # averages the texture under each pixel, so brushwork does not turn to grit
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    for m in bpy.data.materials:
        nt = m.node_tree; b = nt.nodes.get("Principled BSDF")
        if not b:
            continue
        e = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes["Material Output"]
        src = b.inputs["Base Color"]
        if src.is_linked:
            nt.links.new(src.links[0].from_socket, e.inputs[0])
        else:
            e.inputs[0].default_value = src.default_value
        nt.links.new(e.outputs[0], out.inputs[0])


def clay(sc):
    """Everything white and matt, lit as the piece is lit: only where the light and the shadow fall."""
    sc.cycles.samples = 96
    sc.cycles.filter_width = 0.01
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.45
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.42, 0.46, 1)
    white = bpy.data.materials.new("clay"); white.use_nodes = True
    white.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1)
    white.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1.0
    lamp = bpy.data.materials.new("lamp"); lamp.use_nodes = True
    lamp.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1, 1, 1, 1)
    lamp.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 2.0
    for o in [o for o in sc.objects if o.type == "MESH"]:
        glow = o.data.materials and o.data.materials[0].get("glow", 0.0)
        o.data.materials.clear(); o.data.materials.append(lamp if glow else white)


def shoot(sc, tag):
    albedo(sc); sc.render.filepath = "%s/%s_alb.png" % (OUT, tag); bpy.ops.render.render(write_still=True)
    clay(sc); sc.render.filepath = "%s/%s_lit.png" % (OUT, tag); bpy.ops.render.render(write_still=True)
    ids(sc); sc.render.filepath = "%s/%s_id.png" % (OUT, tag); bpy.ops.render.render(write_still=True)


for kind, fn in ROOMS.items():
    sc = reset((220, 200), (W / 2, 0, HC / 2)); shell(); fn(); shoot(sc, "room_" + kind)
sc = reset((220, 200), (W / 2, 0, HC / 2)); piece_ladder(); shoot(sc, "piece_ladder")
# The frame's camera sits so the deck's front edge at x = 0 lands on ORIGIN_PX, a whole pixel, and the cells line up.
cx = (FRAME_PX[0] / 2 - ORIGIN_PX[0]) / PX
cz = (ORIGIN_PX[1] - FRAME_PX[1] / 2) / PX / CT
sc = reset(FRAME_PX, (cx, 0, cz)); build_frame(); shoot(sc, "frame_a")
