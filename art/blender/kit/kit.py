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
FRAME_PX = (1640, 1620)                  # the frame picture's size
ORIGIN_PX = (360, 1080)                  # where the deck's front edge at x = 0 lands in it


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
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)     # its place stays its own, so a lean turns it on the spot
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


def cloth(m, a, b, c, d, sag=0.05, wave=0.012, ragged=0.0, nx=28, ny=12, thick=0.012):
    """A piece of hung canvas between four corners (a, b along the top, d, c along the bottom): it sags between
    them, ripples, and its bottom edge can be ragged."""
    a, b, c, d = (Vector(p) for p in (a, b, c, d))
    bm = bmesh.new(); grid = []
    ph = random.uniform(0, 6)
    for i in range(nx + 1):
        u = i / nx; col = []
        tear = ragged * (0.5 + 0.5 * math.sin(u * 19 + ph) * math.sin(u * 7 + ph * 2))
        for j in range(ny + 1):
            v = j / ny
            p = a.lerp(b, u).lerp(d.lerp(c, u), v * (1 - tear))
            hang = math.sin(math.pi * u) * sag * (1 - 0.35 * v)
            p = p + Vector((0, -wave * math.sin(u * 17 + v * 5 + ph) * (0.4 + v), -hang))
            col.append(bm.verts.new(p))
        grid.append(col)
    for i in range(nx):
        for j in range(ny):
            bm.faces.new([grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]])
    me = bpy.data.meshes.new("cloth"); bm.to_mesh(me)
    o = bpy.data.objects.new("cloth", me); bpy.context.scene.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = True
    md = o.modifiers.new("t", "SOLIDIFY"); md.thickness = thick
    return add(o, m)


def tube(m, points, r):
    """One bent timber, rope or hose through many points: a single mesh, so its grain runs along it unbroken."""
    cu = bpy.data.curves.new("tube", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 3
    sp = cu.splines.new("POLY"); sp.points.add(len(points) - 1)
    for q, p in zip(sp.points, points):
        q.co = (p[0], p[1], p[2], 1)
    o = bpy.data.objects.new("tube", cu); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    o = bpy.data.objects.new("tube", me); bpy.context.scene.collection.objects.link(o)
    me.materials.clear()
    return add(o, m)


def one(*objects):
    """These are one thing to the line pass, so no line is drawn where they meet."""
    for o in objects:
        o["one"] = objects[0].name
    return objects[0]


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
BRASS = lambda: mat("brass", "c9a846", 0.3, 1.0)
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
# She wraps close round her rooms: both ends lift, and the belly only drops where the lower deck is.
KEEL = [(-1.45, 0.30), (-1.4, -0.25), (-1.15, -0.72), (-0.6, -1.12), (0.1, -1.48), (0.65, -1.85), (1.15, -2.12), (2.2, -2.2), (3.25, -2.12), (3.85, -1.86), (4.5, -1.42), (5.15, -0.82), (5.75, -0.05), (6.15, 0.62)]
DECK = 2.0           # how far back the deck goes, so you look down onto it
BACK = 0.55          # how far back everything that stands on it is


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
    hull.data.materials.append(mat("hullwood", "5c4535", tex="hull", scale=0.3, pull=0.34))
    # Her wale along the sheer, the keel strip, and iron patch plates.
    wale = WOODT("wale", "4a2f24", 2.0)
    timber = mat("timber", "543828", tex="deck", scale=0.8, pull=0.72)     # long bent timbers: grain, no board ends
    tube(timber, [(x, -0.05, z - 0.03) for x, z in sheer], 0.05)
    # Heavy strakes run the length of her, following her lines, with the stem, keel and sternpost round the outside.
    def skin(x, v):
        zt, zb = curve_z(sheer, x), min(curve_z(keel, x), curve_z(sheer, x))
        end = math.sin(math.pi * min(1.0, max(0.0, (x + 1.45) / 7.6))) ** 0.5
        return (x, -0.03 - 0.32 * end * math.sin(math.pi * min(1.0, v * 1.15)) ** 0.8, zt + (zb - zt) * v)
    def at_height(x, z):
        """The point on her skin at this height."""
        zt, zb = curve_z(sheer, x), min(curve_z(keel, x), curve_z(sheer, x))
        return skin(x, max(0.0, min(1.0, (zt - z) / max(0.01, zt - zb))))
    strakes = []
    for drop, bend, r in ((0.5, 0.8, 0.036), (1.42, 0.55, 0.034)):
        pts = []
        for k in range(77):
            x = -1.43 + 7.5 * k / 76
            z = -drop + curve_z(sheer, x) * bend
            if z > curve_z(keel, x) + 0.02 and z < curve_z(sheer, x) - 0.03:
                pts.append(at_height(x, z))
        tube(timber, pts, r); strakes.append((drop, bend))
    tube(mat("post", "45302a", tex="deck", scale=0.8, pull=0.75), [(x, -0.07, z) for x, z in spline(KEEL, 8)], 0.06)
    # A few ribs where she isn't cut away: short timbers over the planking, pegged to the strakes.
    for x in (-0.75, 5.0):
        tube(timber, [(p[0], p[1] - 0.012, p[2]) for p in [skin(x, 0.04 + 0.93 * k / 14) for k in range(15)]], 0.034)
        for drop, bend in strakes:
            p = at_height(x, -drop + curve_z(sheer, x) * bend); ball(DARK(), (p[0], p[1] - 0.05, p[2]), 0.02)
    plate = mat("plate", "57535a", tex="iron", scale=1.1, pull=0.35)
    for x, z, w, h, turn in ((-0.9, -0.78, 0.5, 0.36, 7), (4.6, -0.85, 0.46, 0.34, -5)):
        o = box(plate, x, x + w, -0.37, -0.34, z, z + h, 0.004); o.rotation_euler = (0, math.radians(turn), 0)
        for px in (0.12, 0.88):
            for pz in (0.15, 0.85):
                q = Vector(((px - 0.5) * w, -0.02, (pz - 0.5) * h)); q.rotate(o.rotation_euler)
                ball(DARK(), Vector((x + w / 2, -0.355, z + h / 2)) + q, 0.016)
    # The deck: planks running back from the front edge, and the far rail.
    deck = mat("deck", "94683f", tex="deck", scale=1.5, pull=0.2)
    box(deck, -1.3, 5.6, 0.0, DECK, -0.04, 0.0)
    tube(timber, [(x, DECK + 0.03, z + 0.05) for x, z in sheer], 0.037)
    tube(timber, [(x, DECK + 0.03, z + 0.3) for x, z in sheer], 0.026)
    for x in (-1.2, -0.5, 0.2, 0.9, 1.6, 2.3, 3.0, 3.7, 4.4, 5.1, 5.6):
        rod(timber, (x, DECK + 0.03, curve_z(sheer, x)), (x, DECK + 0.03, curve_z(sheer, x) + 0.3), 0.022)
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
    before = set(bpy.context.scene.objects)
    # The wheelhouse at the stern: a small open house with a curved plank roof, braced posts and a low back wall.
    for x in (-1.2, -0.18):
        for y in (0.0, 0.95):
            rod(wale, (x, y, 0.0), (x, y, 1.0), 0.045)
            k = 1 if x < -0.5 else -1
            rod(wale, (x, y, 0.74), (x + k * 0.22, y, 0.98), 0.028)
    for k in range(5):
        box(WOODT("wall", "5d3d2b", 2.2), -1.2, -0.18, 0.95, 0.99, 0.02 + k * 0.1, 0.11 + k * 0.1, 0.004)
        if k < 4:
            box(WOODT("wall", "5d3d2b", 2.2), -1.24, -1.2, 0.0, 0.95, 0.02 + k * 0.1, 0.11 + k * 0.1, 0.004)
    roofz = lambda u: 1.0 + 0.17 * math.sin(math.pi * min(1, max(0, u))) ** 0.8
    for k in range(9):
        u0, u1 = k / 9, (k + 1) / 9
        x0, x1 = -1.36 + 1.34 * u0, -1.36 + 1.34 * u1
        o = box(WOODT("roof", "7a5034", 2.2), x0, x1 + 0.012, -0.14, 1.1, roofz(u0 + 0.05) - 0.02, roofz(u0 + 0.05) + 0.025, 0.004)
        o.rotation_euler = (0, -math.atan2(roofz(u1) - roofz(u0), x1 - x0), 0)
    tube(wale, [(-1.38 + 1.38 * k / 20, -0.14, roofz(k / 20) - 0.03) for k in range(21)], 0.035)
    cyl(wale, (-0.62, 0.42, 0.25), 0.045, 0.5)
    whl = (-0.62, 0.34, 0.55)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.2, minor_radius=0.022, location=whl, rotation=(math.radians(90), 0, 0))
    add(bpy.context.object, WOODT("wheel", "7c5238", 3.0))
    for k in range(8):
        a = k * math.pi / 4
        rod(WOODT("wheel", "7c5238", 3.0), whl, (whl[0] + math.cos(a) * 0.27, whl[1], whl[2] + math.sin(a) * 0.27), 0.013)
    ball(BRASS(), whl, 0.04)
    # The heat tank amidships: a tall glass one with brass bands and a capped dome, part full of orange heat, as the
    # painted ships have it. In the game the glass would be left empty for the liquid to be drawn in.
    tx = 1.2
    glass = mat("glass", "6a6178"); shine = mat("shine", "b5b0bd")
    body = cyl(glass, (tx, 0.45, 0.6), 0.27, 1.0, verts=48); dome = ball(glass, (tx, 0.45, 1.1), 0.27, (1, 1, 0.75))
    low = cyl(mat("heatlow", "c9501f"), (tx, 0.44, 0.24), 0.272, 0.26, verts=48)
    mid = cyl(mat("heatmid", "e8842c"), (tx, 0.44, 0.44), 0.273, 0.16, verts=48)
    top = cyl(mat("heattop", "ffcf6a"), (tx, 0.44, 0.527), 0.274, 0.02, verts=48)
    s1 = box(shine, tx + 0.075, tx + 0.115, 0.15, 0.2, 0.58, 1.0); s1.rotation_euler = (0, 0, 0)
    s2 = ball(shine, (tx + 0.09, 0.2, 1.16), 0.04, (1, 0.5, 1.2))
    one(body, dome, low, mid, top, s1, s2)
    for z in (0.11, 0.66, 1.06):
        cyl(BRASS(), (tx, 0.45, z), 0.29, 0.055, verts=48)
    cyl(BRASS(), (tx, 0.45, 1.31), 0.1, 0.05); cyl(COPPER(), (tx, 0.45, 1.36), 0.055, 0.08)
    cyl(BRASS(), (tx + 0.36, 0.3, 0.62), 0.06, 0.03, "Y"); cyl(mat("paper", "e6d6ae"), (tx + 0.36, 0.283, 0.62), 0.045, 0.006, "Y")
    rod(BRASS(), (tx + 0.36, 0.32, 0.56), (tx + 0.28, 0.4, 0.4), 0.014)
    for sx in (-1, 1):
        rod(DARK(), (tx + sx * 0.2, 0.3, 0.0), (tx + sx * 0.2, 0.3, 0.1), 0.02)
    point((tx, 0.0, 0.4), 6.0, (1.0, 0.6, 0.25), 0.2)
    # The forge bench under an awning, toward the bow, and crates lashed on deck.
    for x in (2.95, 3.95):
        for y in (0.12, 0.78):
            rod(wale, (x, y, 0.0), (x, y, 0.78), 0.022)
    canvas = mat("awning", "b9a27c", tex="canvas", scale=0.9, pull=0.2)
    # A worn sheet slung over the posts: the top sags toward you and the front edge hangs down, torn.
    cloth(canvas, (2.82, 0.85, 0.86), (4.08, 0.85, 0.82), (4.1, 0.05, 0.74), (2.8, 0.05, 0.79), 0.07, 0.015)
    cloth(canvas, (2.8, 0.045, 0.79), (4.1, 0.045, 0.74), (4.06, 0.0, 0.58), (2.84, 0.0, 0.62), 0.06, 0.02, 0.45)
    box(WOODT("bench", "6a4a30", 2.5), 3.1, 3.8, 0.3, 0.6, 0.22, 0.27, 0.006)
    for x in (3.14, 3.76):
        box(WOODT("bench", "6a4a30", 2.5), x - 0.03, x + 0.03, 0.32, 0.58, 0.0, 0.22)
    box(DARK(), 3.3, 3.62, 0.38, 0.52, 0.27, 0.36, 0.015)
    crate(4.5, 4.8, 0.3, 0.6, 0.0, 0.28); crate(4.85, 5.1, 0.35, 0.6, 0.0, 0.22)
    # The hatch and the ladder's head, over column 1.
    box(DARK(), W + 0.82, W + 1.04, 0.05, 0.3, -0.035, 0.004)
    # The balloon: patched canvas in a rope net, tail fins, the burner hanging under it.
    bc = (2.65, 0.45, 3.32)
    BX, BY, BZ = 2.95, 1.5, 1.46         # her balloon, half its length, depth and height
    HOOPS = [-0.8, -0.5, -0.17, 0.2, 0.52, 0.82]      # where the net's hoops are, from her stern (-1) to her bow (1)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, location=(0, 0, 0), segments=160, ring_count=120, rotation=(0, math.radians(90), 0))
    env = bpy.context.object; bpy.ops.object.transform_apply(rotation=True); bpy.ops.object.shade_smooth()
    add(env, mat("canvas", "b9a27c", tex="canvas", scale=0.27, pull=0.15, blend=0.08))

    def cloth_r(t, a):
        """How far the cloth stands out at t along her and a round her. It bellies between hoops, is pinched at
        them, and creases run out from each pinch and sag underneath."""
        ends = [-1.0] + HOOPS + [1.0]
        for p, q in zip(ends, ends[1:]):
            if p <= t <= q:
                u = (t - p) / (q - p); break
        belly = 0.045 * math.sin(math.pi * u) ** 0.7
        pinch = math.exp(-min(u, 1 - u) * 5)
        crease = 0.016 * pinch * math.sin(a * 13 + 4 * math.sin(t * 5)) + 0.011 * math.sin(a * 5 + t * 16 + 2 * math.sin(a * 3))
        return 1.0 + belly + crease - 0.03

    def on_balloon(t, a, out=0.0):
        """A point on her skin: t from -1 to 1 along her, a from -90 (under) to 90 degrees (top) on your side."""
        rr = math.sqrt(max(0.0, 1 - t * t)) * (1.0 + out)
        return Vector((bc[0] + t * BX, bc[1] - math.cos(a) * BY * rr, bc[2] + math.sin(a) * BZ * rr))

    for v in env.data.vertices:
        t = max(-1.0, min(1.0, v.co.x)); a = math.atan2(v.co.z, -v.co.y)
        r = cloth_r(t, a) if abs(t) < 0.985 else 1.0
        v.co = Vector((bc[0] + t * BX, bc[1] + v.co.y * BY * r, bc[2] + v.co.z * BZ * r))
    env.data.update()

    def line(points, r=0.02):
        return tube(rope, points, r)

    for h in HOOPS:             # hoops, each a little out of true
        lean = random.uniform(-0.03, 0.03)
        line([on_balloon(h + lean * math.sin(a), a, 0.012) for a in [math.radians(-95 + 190 * k / 22) for k in range(23)]], 0.023)
    belt = math.radians(-24)    # one rope right along her, and the lacing that hangs off it in crosses
    line([on_balloon(-0.99 + 1.98 * k / 48, belt + 0.03 * math.sin(k * 1.3), 0.03) for k in range(49)], 0.026)
    under, over = math.radians(-82), math.radians(58)
    for i, (p, q) in enumerate(zip(HOOPS, HOOPS[1:])):
        for s, e in ((p, q), (q, p)):
            line([on_balloon(s + (e - s) * k / 12, belt + (under - belt) * k / 12, 0.02) for k in range(13)], 0.017)
        if i in (1, 3):         # and above it, only where she's been mended
            for s, e in ((p, q), (q, p)):
                line([on_balloon(s + (e - s) * k / 14, belt + (over - belt) * k / 14, 0.02) for k in range(15)], 0.017)
    for h in HOOPS:
        ball(rope, on_balloon(h, belt, 0.04), 0.042, (1, 0.7, 1))
    for x in (0.75, 1.65, 3.65, 4.55):  # stays down to the deck
        r = math.sqrt(max(0.02, 1 - ((x - bc[0]) / BX) ** 2))
        rod(rope, (x, 0.2, bc[2] - BZ * r * 0.9), ((x - 0.35) * 0.85 + 0.35, 0.06, 0.0), 0.014)
    fin = mat("fin", "a8926c", tex="canvas", scale=1.0, pull=0.25)
    tail = bc[0] - BX
    for sz in (1, -1):          # tail fins: cloth stretched on a spar, torn along the back edge
        z0, z1 = bc[2] + sz * 0.1, bc[2] + sz * 0.78
        cloth(fin, (tail + 0.34, 0.43, z0 + sz * 0.1), (tail + 0.1, 0.43, z1 - sz * 0.16), (tail - 0.66, 0.43, z1 + sz * 0.02), (tail - 0.5, 0.43, z0), 0.03 * sz, 0.02, 0.16, 20, 20)
        rod(wale, (tail + 0.42, 0.40, z0 + sz * 0.04), (tail - 0.7, 0.40, z1 + sz * 0.06), 0.024)
        rod(wale, (tail + 0.36, 0.40, z0 + sz * 0.06), (tail - 0.55, 0.40, z0 - sz * 0.02), 0.02)
    bx = 2.75
    cyl(BRASS(), (bx, 0.45, 1.62), 0.1, 0.16, r2=0.13); cyl(mat("burn", "ff9a3c", glow=12.0), (bx, 0.45, 1.71), 0.09, 0.02)
    for sx in (-0.1, 0.1):
        rod(DARK(), (bx + sx, 0.45, 1.7), (bx + sx, 0.45, 1.93), 0.012)
    # The hose: a ribbed one that sags between the tank's cap and the burner.
    hose = spline([(tx, 1.38), (tx + 0.1, 1.6), (tx + 0.42, 1.66), (tx + 0.85, 1.44), (bx - 0.32, 1.3), (bx - 0.05, 1.38), (bx, 1.56)], 11)
    tube(COPPER(), [(p[0], 0.45, p[1]) for p in hose], 0.045)
    rib = mat("hoserib", "8a4c30")
    one(*[ball(rib, (p[0], 0.45, p[1]), 0.052, (0.5, 1, 1)) for p in hose[1:-1:2]])
    point((bx, 0.1, 1.8), 8.0, (1.0, 0.6, 0.3), 0.2)
    for o in [o for o in bpy.context.scene.objects if o not in before]:
        o.location.y += BACK
    # Her propeller and rudder at the stern.
    hub = (-1.5, -0.12, -0.5)
    cyl(DARK(), (hub[0] + 0.14, hub[1], hub[2]), 0.07, 0.36, "X"); ball(BRASS(), (hub[0] - 0.08, hub[1], hub[2]), 0.075)
    for k in range(3):                              # turned a little toward you, as in her painting
        a = k * 2.094 + 0.4
        o = ball(mat("blade", "8a8690", 0.4, 0.9), (0, 0, 0), 1.0, (0.035, 0.1, 0.24))
        o.rotation_euler = (a, 0, math.radians(-40))
        o.location = (hub[0] - 0.06 + math.cos(a) * 0.0 - math.sin(math.radians(40)) * math.sin(a) * -0.0, hub[1], hub[2])
        o.location = Vector(o.location) + o.rotation_euler.to_matrix() @ Vector((0, 0, 0.27))
    cloth(fin, (-1.12, -0.1, -0.86), (-0.6, -0.1, -1.18), (-0.85, -0.1, -1.95), (-1.32, -0.1, -1.8), 0.02, 0.02, 0.2)
    rod(wale, (-1.2, -0.12, -0.8), (-0.5, -0.12, -1.24), 0.03); rod(wale, (-0.95, -0.12, -0.95), (-1.05, -0.12, -1.92), 0.022)
    key(1.9)


def ids(sc):
    """Repaint every object one flat colour, for a second picture the outlines are drawn from."""
    sc.cycles.samples = 1
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    for i, o in enumerate([o for o in sc.objects if o.type == "MESH"]):
        m = bpy.data.materials.new("id"); m.use_nodes = True
        nt = m.node_tree; nt.nodes.clear()
        e = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
        name = o.get("one", o.name)         # things joined with one() share an id, so no line is drawn between them
        random.seed(sum((k + 1) * ord(ch) for k, ch in enumerate(name)) * 7919 + 13)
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


def glow(sc):
    """Only the things that give light, in their own colour on black, for the glow assemble.py paints round them."""
    sc.cycles.samples = 8
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    black = bpy.data.materials.new("black"); black.use_nodes = True
    nt = black.node_tree; nt.nodes.clear()
    e = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
    e.inputs[0].default_value = (0, 0, 0, 1); nt.links.new(e.outputs[0], out.inputs[0])
    for o in [o for o in sc.objects if o.type == "MESH"]:
        if not (o.data.materials and o.data.materials[0].get("glow", 0.0)):
            o.data.materials.clear(); o.data.materials.append(black)


def shoot(sc, tag):
    albedo(sc); sc.render.filepath = "%s/%s_alb.png" % (OUT, tag); bpy.ops.render.render(write_still=True)
    was = {o.name: o.data.materials[0] for o in sc.objects if o.type == "MESH" and o.data.materials}
    glow(sc); sc.render.filepath = "%s/%s_glo.png" % (OUT, tag); bpy.ops.render.render(write_still=True)
    for n, m in was.items():
        bpy.data.objects[n].data.materials.clear(); bpy.data.objects[n].data.materials.append(m)
    clay(sc); sc.render.filepath = "%s/%s_lit.png" % (OUT, tag); bpy.ops.render.render(write_still=True)
    ids(sc); sc.render.filepath = "%s/%s_id.png" % (OUT, tag); bpy.ops.render.render(write_still=True)


for kind, fn in ROOMS.items():
    sc = reset((220, 200), (W / 2, 0, HC / 2)); shell(); fn(); shoot(sc, "room_" + kind)
sc = reset((220, 200), (W / 2, 0, HC / 2)); piece_ladder(); shoot(sc, "piece_ladder")
# The frame's camera sits so the deck's front edge at x = 0 lands on ORIGIN_PX, a whole pixel, and the cells line up.
cx = (FRAME_PX[0] / 2 - ORIGIN_PX[0]) / PX
cz = (ORIGIN_PX[1] - FRAME_PX[1] / 2) / PX / CT
sc = reset(FRAME_PX, (cx, 0, cz)); build_frame(); shoot(sc, "frame_a")
