# Shape studies for Gran's own ship (Steve, 2027-01-01: "as a spaceship, it should be inherently less like a pirate
# ship or a balloon"). Iron, brass, round windows and engines; no keel, planks, masts, sails, rigging or gasbag, and
# no long cigar hull, which reads as an airship from the side.
#   blender -b --python shapes.py -- <out_dir> <hauler|tower|tug> [pixels per unit]
# One Blender unit is 100 game units: a person is 0.6 tall and a door 0.72. Orthographic, looking down 12 degrees.
import bpy, bmesh, math, sys, random
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
OUT, WHICH = a[0], a[1]
PX = float(a[2]) if len(a) > 2 else 150.0
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
TILT = math.radians(12)


def rgb(h):
    h = h.lstrip("#")
    return tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)


MATS = {}


def iron(name, c1, c2, seam="#1c1a20", rough=0.62, metal=0.35, plate=(1.15, 0.52), rust=0.5):
    """Riveted plate: uneven plates in two tones, dark seams, rust creeping out from them. UVs are in units."""
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; N = nt.nodes.new; L = nt.links.new
    b = nt.nodes["Principled BSDF"]
    uv = N("ShaderNodeTexCoord")
    br = N("ShaderNodeTexBrick"); br.offset = 0.37
    br.inputs["Color1"].default_value = rgb(c1); br.inputs["Color2"].default_value = rgb(c2)
    br.inputs["Mortar"].default_value = rgb(seam); br.inputs["Scale"].default_value = 1.0
    br.inputs["Mortar Size"].default_value = 0.007; br.inputs["Mortar Smooth"].default_value = 0.3
    br.inputs["Brick Width"].default_value = plate[0]; br.inputs["Row Height"].default_value = plate[1]
    L(uv.outputs["UV"], br.inputs["Vector"])
    n = N("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 2.6; n.inputs["Detail"].default_value = 9
    L(uv.outputs["Object"], n.inputs["Vector"])
    r = N("ShaderNodeValToRGB"); r.color_ramp.elements[0].position = 0.5; r.color_ramp.elements[1].position = 0.68
    r.color_ramp.elements[1].color = (rust, rust, rust, 1)
    L(n.outputs[0], r.inputs[0])
    mx = N("ShaderNodeMix"); mx.data_type = "RGBA"; mx.inputs[7].default_value = rgb("#7a4327")
    L(r.outputs[0], mx.inputs[0]); L(br.outputs["Color"], mx.inputs[6])
    n2 = N("ShaderNodeTexNoise"); n2.inputs["Scale"].default_value = 11; n2.inputs["Detail"].default_value = 6
    L(uv.outputs["Object"], n2.inputs["Vector"])
    r2 = N("ShaderNodeValToRGB"); r2.color_ramp.elements[0].color = (0.62, 0.62, 0.62, 1); r2.color_ramp.elements[1].color = (1.25, 1.25, 1.25, 1)
    L(n2.outputs[0], r2.inputs[0])
    mu = N("ShaderNodeMix"); mu.data_type = "RGBA"; mu.blend_type = "MULTIPLY"; mu.inputs[0].default_value = 1.0
    L(mx.outputs[2], mu.inputs[6]); L(r2.outputs[0], mu.inputs[7]); L(mu.outputs[2], b.inputs["Base Color"])
    bu = N("ShaderNodeBump"); bu.inputs["Strength"].default_value = 0.5; bu.inputs["Distance"].default_value = 0.02
    bu.invert = True; L(br.outputs["Fac"], bu.inputs["Height"]); L(bu.outputs[0], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    MATS[name] = m; return m


def plain(name, col, rough=0.45, metal=0.8, glow=0.0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = rgb(col); b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if glow:
        b.inputs["Emission Color"].default_value = rgb(col); b.inputs["Emission Strength"].default_value = glow
    MATS[name] = m; return m


SLATE = iron("slate", "#566270", "#465160")
CREAM = iron("cream", "#b9ad8f", "#a39877", rust=0.65)
GREEN = iron("green", "#5f7a6c", "#4f695f", rust=0.6)
RED = iron("red", "#8a4a38", "#783f31")
DARK = iron("dark", "#34363f", "#2b2d35", rust=0.35)
BRASS = plain("brass", "#b98a3c", 0.38, 0.9)
COPPER = plain("copper", "#a0623c", 0.42, 0.9)
STEEL = plain("steel", "#3c4049", 0.55, 0.7)
LIT = plain("lit", "#f2a24a", glow=1.15)
GLASS = plain("glass", "#a8713a", 0.12, 0.0, glow=0.55)
FIRE = plain("fire", "#ff8a3a", glow=5.0)
ROOM = plain("room", "#c98a4a", 0.9, 0, glow=0.55)
CLOTHS = [plain("c%d" % i, c, 0.9, 0) for i, c in enumerate(["#e9dfc8", "#a8483c", "#5b7f9a", "#d8b45a", "#e9dfc8"])]


def mesh(name, m, bm, at=(0, 0, 0), rot=None, smooth=True):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o)
    o.matrix_world = Matrix.Translation(at) @ (rot or Matrix())
    me.materials.append(m)
    for p in me.polygons: p.use_smooth = smooth
    return o


ROT = {"Z": Matrix(), "X": Matrix.Rotation(math.radians(90), 4, "Y"), "-X": Matrix.Rotation(math.radians(-90), 4, "Y"),
       "Y": Matrix.Rotation(math.radians(90), 4, "X"), "-Z": Matrix.Rotation(math.radians(180), 4, "X")}


def turn(m, pts, at, axis="Z", segs=72, sharp=True):
    """A turned shape: (distance along the axis, radius) points, spun round. Plates follow its length and girth."""
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UV")
    girth = max(p[1] for p in pts) * math.tau
    v = 0.0
    for (t0, r0), (t1, r1) in zip(pts, pts[1:]):
        d = math.hypot(t1 - t0, r1 - r0)
        ring = [[bm.verts.new((r * math.cos(i / segs * math.tau), r * math.sin(i / segs * math.tau), t)) for i in range(segs)] for t, r in ((t0, max(r0, 1e-4)), (t1, max(r1, 1e-4)))]
        for i in range(segs):
            j = (i + 1) % segs
            f = bm.faces.new((ring[0][i], ring[0][j], ring[1][j], ring[1][i]))
            for l, (k, w) in zip(f.loops, ((i, v), (i + 1, v), (i + 1, v + d), (i, v + d))): l[uv].uv = (k / segs * girth, w)
        v += d
    return mesh("turn", m, bm, at, ROT[axis] if isinstance(axis, str) else axis)


def dome(t, r, h, up=1, n=10):
    """Points for a domed end, from the rim to the middle."""
    return [(t + up * h * math.sin(i / n * math.pi / 2), r * math.cos(i / n * math.pi / 2)) for i in range(n + 1)]


def sphere(m, at, r, bands=True, squash=1.0):
    pts = [(-r * squash * math.cos(i / 24 * math.pi), r * math.sin(i / 24 * math.pi)) for i in range(25)]
    turn(m, pts, at)
    if bands:
        hoop(BRASS, at, r * 1.005, 0.03); hoop(BRASS, at, r * 1.005, 0.03, "X")
        rivets(at, r * 1.01, 30, "Z", 0.07); rivets(at, r * 1.01, 30, "Z", -0.07)


def hoop(m, at, r, thick, axis="Z", wide=None):
    w = wide or thick
    return turn(m, [(-w, r - 0.03), (-w, r + thick), (w, r + thick), (w, r - 0.03)], at, axis)


def rivets(at, r, n, axis="Z", t=0.0, size=0.016):
    bm = bmesh.new()
    for i in range(n):
        q = (i + 0.5) / n * math.tau
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=size, matrix=Matrix.Translation((r * math.cos(q), r * math.sin(q), t)))
    return mesh("rivets", BRASS, bm, at, ROT[axis])


def flange(at, r, axis="Z", m=None):
    """Where two lengths of hull are bolted together."""
    hoop(m or BRASS, at, r, 0.05, axis, 0.045); rivets(at, r + 0.055, int(r * 44), axis)


def tube(m, a_, b_, r, segs=14):
    a_, b_ = Vector(a_), Vector(b_); d = b_ - a_
    return turn(m, [(0, 0), (0, r), (d.length, r), (d.length, 0)], a_, d.to_track_quat("Z", "Y").to_matrix().to_4x4(), segs)


def pipe(m, pts, r):
    for p, q in zip(pts, pts[1:]): tube(m, p, q, r)
    for p in pts[1:-1]: turn(m, [(-r * math.cos(i / 8 * math.pi), r * math.sin(i / 8 * math.pi)) for i in range(9)], p, segs=14)


def box(m, x0, x1, y0, y1, z0, z1, bevel=0.03, rot=None, along=False):
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UV")
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = x1 - x0, y1 - y0, z1 - z0
    for v in bm.verts: v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    edges = [e for e in bm.edges if not along or abs(e.verts[0].co.x - e.verts[1].co.x) > 1e-4]       # along: round it about X only
    if bevel: bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=3 if bevel > 0.1 else 2, affect="EDGES", profile=0.5)
    bm.normal_update()
    for f in bm.faces:
        k = max(range(3), key=lambda i: abs(f.normal[i]))
        for l in f.loops:
            c = l.vert.co; l[uv].uv = (c.y, c.z) if k == 0 else ((c.x, c.z) if k == 1 else (c.x, c.y))
    return mesh("box", m, bm, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), rot, smooth=False)


def port(x, z, face, r=0.13, washing=False):
    """A round window on the side that faces us. face(x, z) says how far out the hull's skin is there."""
    y = min(face(x + i * r, z + j * r) for i in (-0.8, 0, 0.8) for j in (-0.8, 0, 0.8))      # clear of the curve all round
    turn(BRASS, [(0.10, r), (0.10, r + 0.055), (-0.4, r + 0.065)], (x, y, z), "Y", 40)
    turn(BRASS, [(-0.12, r), (0.10, r)], (x, y, z), "Y", 40)
    rivets((x, y, z), r + 0.03, max(8, int(r * 70)), "Y", 0.105, 0.011)
    if washing:         # big enough to see in: a lit room with a line of washing across it
        turn(ROOM, [(0.02, 0), (0.02, r)], (x, y, z), "Y", 40)
        tube(STEEL, (x - r * 0.93, y - 0.05, z + r * 0.42), (x + r * 0.93, y - 0.05, z + r * 0.3), 0.008)
        w = r * 0.3
        for i in range(5):
            cx = x - r * 0.68 + i * r * 0.34; top = z + r * (0.39 - i * 0.022)
            h = r * (0.85, 0.5, 1.05, 0.45, 0.8)[i]
            box(CLOTHS[i], cx - w * 0.46, cx + w * 0.46, y - 0.065, y - 0.055, top - h, top, 0)
    else:
        turn(LIT, [(0.03, 0), (0.03, r)], (x, y, z), "Y", 40)


def door(x, z, face, platform=True):
    """An airlock: 0.72 tall, with a step outside it. z is the step."""
    y = face(x, z + 0.4) - 0.03
    box(BRASS, x - 0.27, x + 0.27, y - 0.05, y + 0.35, z, z + 0.84, 0.09)
    box(GREEN, x - 0.20, x + 0.20, y - 0.09, y + 0.3, z + 0.05, z + 0.77, 0.07)
    turn(LIT, [(0.0, 0), (0.0, 0.07)], (x, y - 0.1, z + 0.56), "Y", 24); hoop(BRASS, (x, y - 0.1, z + 0.56), 0.085, 0.02, "Y")
    hoop(BRASS, (x, y - 0.12, z + 0.3), 0.07, 0.014, "Y", 0.012); tube(BRASS, (x - 0.07, y - 0.12, z + 0.3), (x + 0.07, y - 0.12, z + 0.3), 0.01)
    if platform:
        box(STEEL, x - 0.5, x + 0.5, y - 0.42, y + 0.1, z - 0.06, z, 0.01)
        for k in (-0.48, 0, 0.48): tube(BRASS, (x + k, y - 0.4, z), (x + k, y - 0.4, z + 0.36), 0.013)
        tube(BRASS, (x - 0.5, y - 0.4, z + 0.36), (x + 0.5, y - 0.4, z + 0.36), 0.016)
        tube(STEEL, (x - 0.4, y - 0.36, z - 0.05), (x - 0.4, y + 0.1, z - 0.42), 0.02); tube(STEEL, (x + 0.4, y - 0.36, z - 0.05), (x + 0.4, y + 0.1, z - 0.42), 0.02)


def bell(at, r, long, axis):
    """A rocket bell: throat, flare, cooling hoops, fire inside. It opens along the axis."""
    k = [(0, 0.34), (0.10, 0.30), (0.2, 0.36), (0.4, 0.58), (0.65, 0.8), (1.0, 1.0)]
    out = [(t * long, q * r) for t, q in k]; inn = [(t * long, q * r * 0.93) for t, q in k]
    turn(COPPER, out, at, axis); turn(DARK, [(long, r), (long, r * 0.93)] + inn[::-1], at, axis)
    turn(FIRE, [(long * 0.32, 0), (long * 0.32, r * 0.47)], at, axis)
    R = ROT[axis]
    for t, q in k[3:]: hoop(BRASS, Vector(at) + (R @ Vector((0, 0, t * long - 0.02))), q * r, 0.022, axis, 0.02)
    turn(DARK, [(-0.28, 0), (-0.28, r * 0.5), (0.02, r * 0.5), (0.02, 0)], at, axis)
    rivets(at, r * 0.5, 16, axis, -0.06, 0.014)


def dish(at, r, aim):
    M = Vector(aim).to_track_quat("Z", "Y").to_matrix().to_4x4()
    turn(CREAM, [(r * 0.42 * (i / 8) ** 2, r * i / 8) for i in range(9)], at, M); turn(BRASS, [(r * 0.42 - 0.015, r), (r * 0.42 + 0.02, r + 0.02), (r * 0.42 + 0.02, r - 0.01)], at, M)
    d = Vector(aim).normalized(); tube(BRASS, at, Vector(at) + d * r * 0.75, 0.012); sphere(BRASS, Vector(at) + d * r * 0.78, 0.035, False)


def lamp(at, r=0.05):
    sphere(LIT, at, r, False); hoop(BRASS, at, r, 0.015)


def leg(top, foot, r=0.06, pad=0.24):
    top, foot = Vector(top), Vector(foot); mid = top.lerp(foot, 0.55)
    tube(STEEL, top, mid, r * 1.5); tube(BRASS, mid, foot, r * 0.9); hoop(BRASS, mid, r * 1.5, 0.02, (foot - top).to_track_quat("Z", "Y").to_matrix().to_4x4(), 0.04)
    turn(STEEL, [(0.07, 0), (0.07, pad * 0.5), (0, pad), (-0.05, pad), (-0.05, 0)], foot)


def jets(at, face_y):
    """Little steering jets, four in a cross."""
    x, y, z = at; box(STEEL, x - 0.08, x + 0.08, y - 0.05, y + 0.1, z - 0.08, z + 0.08, 0.015)
    for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        M = Vector((dx, -0.15, dz)).to_track_quat("Z", "Y").to_matrix().to_4x4()
        turn(COPPER, [(0.06, 0.02), (0.17, 0.05), (0.17, 0.035), (0.08, 0.01)], (x, y - 0.02, z), M, 16)


def barrel(cz, r):          # how far out a drum lying along X is, at a height
    return lambda x, z: -math.sqrt(max(0.0, r * r - (z - cz) ** 2))


def upright(r):             # and one standing up, at a distance along
    return lambda x, z: -math.sqrt(max(0.0, r * r - x * x))


def hauler():
    """A house at one end, engines at the other, and a girder with the fuel on it between them."""
    R = 1.12; f = barrel(0, R)
    turn(SLATE, [(1.7, R), (4.1, R)], (0, 0, 0), "X"); turn(DARK, [(1.7, 0), (1.7, R)], (0, 0, 0), "X")
    turn(CREAM, [(0.62, 0), (0.62, 0.86), (1.55, 0.86), (1.7, R)], (0, 0, 0), "X")
    turn(SLATE, [(4.1, R), (4.45, 0.98), (4.62, 0.74)], (0, 0, 0), "X")
    turn(GLASS, dome(4.62, 0.72, 0.52), (0, 0, 0), "X")                    # the bridge: a ribbed glass nose
    for q in range(0, 180, 30):
        c, s = math.cos(math.radians(q)), math.sin(math.radians(q))
        P = [Vector((t, r * c, r * s)) for t, r in dome(4.62, 0.735, 0.53)]; pipe(BRASS, P + [Vector((t, -r * c, -r * s)) for t, r in dome(4.62, 0.735, 0.53)][::-1][1:], 0.018)
    hoop(BRASS, (4.84, 0, 0), 0.655, 0.02, "X"); flange((4.62, 0, 0), 0.74, "X")
    for x in (1.7, 2.9, 4.1): flange((x, 0, 0), R, "X")
    flange((0.66, 0, 0), 0.86, "X")
    for x in (2.0, 2.6): port(x, 0.5, f)
    for x in (3.2, 3.8): port(x, 0.5, f)
    port(3.5, -0.36, f, 0.36, True); port(1.13, 0.12, barrel(0, 0.86), 0.2)
    door(2.3, -0.72, f)
    jets((4.3, -0.72, 0.72), 0); jets((0.95, -0.66, -0.55), 0)
    for x0 in range(5):                                                     # the girder
        xa, xb = 0.62 - x0 * 0.72, 0.62 - (x0 + 1) * 0.72
        for y in (-0.34, 0.34):
            for z in (-0.34, 0.34): tube(STEEL, (xa, y, z), (xb, y, z), 0.045)
            tube(STEEL, (xa, y, -0.34), (xb, y, 0.34), 0.028); tube(STEEL, (xb, y, -0.34), (xb, y, 0.34), 0.035)
        for z in (-0.34, 0.34): tube(STEEL, (xb, -0.34, z), (xb, 0.34, z), 0.035)
    for i, x in enumerate((-0.08, -1.3, -2.52)):                            # the tanks, one of them from some other ship
        for z, m in ((0.86, (SLATE, RED, SLATE)[i]), (-0.86, (GREEN, SLATE, SLATE)[i])):
            sphere(m, (x, -0.05, z), 0.56)
            for dx in (-0.3, 0.3): tube(STEEL, (x + dx, -0.2, z * 0.4), (x + dx * 0.9, -0.1, z * 0.62), 0.04)
    pipe(COPPER, [(0.5, -0.46, 0.1), (-1.9, -0.46, 0.1), (-2.2, -0.46, -0.1), (-3.1, -0.46, -0.1)], 0.05)
    turn(DARK, [(2.98, 0), (2.98, 0.8), (3.2, 1.0), (4.0, 1.0), (4.15, 0.85), (4.15, 0)], (0, 0, 0), "-X")     # the engine room
    for x in (-3.2, -4.0): flange((x, 0, 0), 1.0, "X")
    port(-3.6, 0.3, barrel(0, 1.0), 0.12)
    for k in range(6): box(STEEL, -3.95 + k * 0.13, -3.9 + k * 0.13, -1.06, -0.6, -0.55, -0.1, 0.01)
    bell((-4.25, 0, 0.0), 0.72, 1.15, "-X"); bell((-4.2, -0.25, 0.72), 0.34, 0.62, "-X"); bell((-4.2, -0.25, -0.72), 0.34, 0.62, "-X")
    dish((1.25, -0.1, 1.5), 0.42, (0.5, -0.55, 0.75)); tube(STEEL, (1.25, -0.1, 0.8), (1.25, -0.1, 1.5), 0.035)
    tube(BRASS, (3.1, 0, 1.1), (3.1, 0, 1.75), 0.018); lamp((3.1, 0, 1.78)); lamp((-3.6, -0.3, 1.08)); lamp((2.3, -1.2, 0.3), 0.04)
    for x, t in ((3.6, 0.35), (1.9, -0.25)): leg((x, -0.55, -0.95), (x + t, -0.85, -1.62))
    for x, t in ((-3.3, 0.25), (-3.9, -0.25)): leg((x, -0.5, -0.85), (x + t, -0.8, -1.62))
    return (0.05, 0.05), (11.6, 4.7), (2.95, -1.55)


def tower():
    """She stands on her engines, with the fuel round her middle and a house on top."""
    R = 1.18; f = upright(R)
    turn(SLATE, [(2.25, 0.9), (2.45, R), (3.55, R)], (0, 0, 0)); turn(CREAM, [(3.55, R), (4.45, R)], (0, 0, 0)); turn(SLATE, [(4.45, R), (5.3, R), (5.55, 0.98), (5.68, 0.7)], (0, 0, 0))
    for z in (2.45, 3.5, 4.45, 5.3): flange((0, 0, z), R)
    flange((0, 0, 5.68), 0.72)
    turn(GLASS, dome(5.7, 0.68, 0.6), (0, 0, 0))
    for q in range(0, 180, 30):
        c, s = math.cos(math.radians(q)), math.sin(math.radians(q)); D = dome(5.7, 0.695, 0.61)
        pipe(BRASS, [Vector((r * c, r * s, t)) for t, r in D] + [Vector((-r * c, -r * s, t)) for t, r in D][::-1][1:], 0.018)
    hoop(BRASS, (0, 0, 5.98), 0.6, 0.02); lamp((0, 0, 6.36))
    door(-0.25, 2.62, f)
    port(0.55, 3.05, f, 0.15); port(-0.82, 3.1, f, 0.1)
    port(0.12, 3.97, f, 0.34, True); port(-0.66, 3.97, f); port(0.82, 3.97, f, 0.11)
    for x in (-0.72, -0.25, 0.25, 0.72): port(x, 4.9, f)
    turn(DARK, [(0.95, 0), (0.95, 0.7), (2.25, 0.7), (2.25, 0.9)], (0, 0, 0))            # the core, and tanks round it
    for i in range(6):
        q = math.radians(i * 60 + 30); x, y = 1.02 * math.cos(q), 1.02 * math.sin(q); m = (SLATE, GREEN, SLATE, SLATE, RED, SLATE)[i]
        turn(m, dome(1.25, 0.47, 0.34, -1)[::-1] + [(1.25, 0.47), (1.95, 0.47)] + dome(1.95, 0.47, 0.34)[1:], (x, y, 0))
        for z in (1.25, 1.95): hoop(BRASS, (x, y, z), 0.47, 0.025); rivets((x, y, z + 0.06), 0.475, 24)
        pipe(COPPER, [(x * 0.9, y * 0.9, 0.95), (x * 0.75, y * 0.75, 0.72)], 0.05)
    turn(DARK, [(0.35, 0), (0.35, 0.95), (0.55, 1.1), (0.85, 1.1), (0.98, 0.9), (0.98, 0)], (0, 0, 0)); flange((0, 0, 0.7), 1.1)
    bell((0, 0, 0.22), 0.55, 0.85, "-Z")
    for x, y in ((-0.72, -0.35), (0.72, -0.35), (-0.6, 0.5), (0.6, 0.5)): bell((x, y, 0.25), 0.33, 0.55, "-Z")
    for sx, sy in ((-1, -0.45), (1, -0.45), (-0.9, 0.6), (0.9, 0.6)):
        leg((sx * 1.02, sy, 0.75), (sx * 2.05, sy * 1.7, -0.95), 0.075, 0.32); tube(STEEL, (sx * 1.1, sy, 2.3), (sx * 1.55, sy * 1.35, -0.1), 0.045)
    jets((1.0, -0.72, 5.1), 0); jets((-1.0, -0.72, 2.9), 0)
    dish((1.28, -0.1, 5.75), 0.4, (0.7, -0.5, 0.55)); tube(STEEL, (1.0, 0, 5.2), (1.28, -0.1, 5.75), 0.035)
    for z in [0.1 * k for k in range(-9, 27)]: tube(BRASS, (-0.72, -1.52, z), (-0.5, -1.52, z), 0.012, 8)     # the way down
    for x in (-0.73, -0.49): tube(BRASS, (x, -1.52, -0.95), (x, -1.52, 2.62), 0.016, 8)
    return (0, 2.7), (5.6, 8.0), (-1.25, -0.98)


def tug():
    """Short and stout, with an engine on each corner that turns to face whichever way she needs pushing."""
    f = lambda x, z: -0.95
    box(SLATE, -2.0, 1.55, -0.95, 0.95, -0.85, 0.85, 0.32); box(CREAM, -0.55, 0.62, -0.97, 0.97, -0.87, 0.87, 0.32, along=True)
    for x in (-0.55, 0.62): box(BRASS, x - 0.045, x + 0.045, -1.01, 1.01, -0.91, 0.91, 0.33, along=True)
    box(GREEN, 0.35, 1.75, -0.8, 0.8, 0.7, 1.6, 0.22)                                         # the cab
    for i in range(3): box(GLASS, 0.56 + i * 0.37, 0.84 + i * 0.37, -0.83, -0.7, 1.02, 1.4, 0.05); box(BRASS, 0.53 + i * 0.37, 0.87 + i * 0.37, -0.815, -0.72, 0.99, 1.43, 0.05)
    box(GLASS, 1.66, 1.78, -0.6, 0.6, 1.02, 1.4, 0.04)
    turn(DARK, [(1.45, 0.72), (1.78, 0.72), (1.95, 0.6), (1.95, 0.45), (1.8, 0.45), (1.8, 0)], (0, 0, -0.05), "X"); flange((1.62, 0, -0.05), 0.72, "X"); hoop(BRASS, (1.93, 0, -0.05), 0.58, 0.04, "X")
    door(0.04, -0.72, lambda x, z: -0.97, True)
    port(1.08, 0.2, f, 0.15); port(1.08, -0.35, f, 0.11); port(-1.05, 0.22, f, 0.33, True); port(-1.62, 0.3, f, 0.11); port(0.04, 0.5, lambda x, z: -0.97, 0.1)
    for i, (x, m) in enumerate(((-1.5, RED), (-0.62, SLATE))): sphere(m, (x, 0.05, 1.2), 0.47)
    for x in (-1.95, -1.05, -0.2): tube(STEEL, (x, -0.35, 0.75), (x, -0.3, 1.12), 0.04)
    pipe(COPPER, [(-1.5, -0.45, 1.05), (-1.5, -0.62, 0.95), (-2.2, -0.62, 0.95), (-2.2, -0.62, 0.3)], 0.045)
    for x, y in ((-2.55, -0.75), (2.45, -0.75), (-2.45, 0.8), (2.35, 0.8)):                  # an engine on each corner
        s = 1 if x > 0 else -1
        tube(STEEL, (s * 1.4, y * 0.6, 0.3), (x, y, 0.3), 0.13); tube(BRASS, (x - s * 0.52, y, 0.3), (x - s * 0.40, y, 0.3), 0.2)
        turn(DARK, [(-0.35, 0), (-0.35, 0.3), (-0.2, 0.42), (0.35, 0.42)] + dome(0.35, 0.42, 0.3)[1:], (x, y, 0.35)); flange((x, y, 0.15), 0.42); hoop(BRASS, (x, y, 0.66), 0.42, 0.03)
        bell((x, y, -0.15), 0.44, 0.72, "-Z")
    for x, t in ((-1.5, -0.25), (1.1, 0.25)): leg((x, -0.6, -0.75), (x + t, -0.9, -1.55)); leg((x, 0.6, -0.75), (x + t, 0.9, -1.55))
    dish((-0.1, 0.1, 1.75), 0.34, (-0.5, -0.5, 0.75)); tube(STEEL, (-0.1, 0.1, 0.85), (-0.1, 0.1, 1.75), 0.03)
    tube(BRASS, (1.5, 0, 1.55), (1.5, 0, 2.05), 0.016); lamp((1.5, 0, 2.08)); lamp((0.04, -1.12, 0.26), 0.035); jets((1.38, -0.96, -0.55), 0)
    return (0, 0.25), (6.6, 4.4), (0.62, -1.5)


mid, size, foot = {"hauler": hauler, "tower": tower, "tug": tug}[WHICH]()

w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.5, 0.68, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.55
for kind, rot, e, col, ang in (("SUN", (48, 0, -38), 3.6, (1, 0.9, 0.74), 2), ("SUN", (70, 0, 60), 0.7, (0.6, 0.72, 1), 20)):
    l = bpy.data.lights.new("L", kind); l.energy = e; l.color = col; l.angle = math.radians(ang)
    o = bpy.data.objects.new("L", l); o.rotation_euler = [math.radians(v) for v in rot]; sc.collection.objects.link(o)
cam = bpy.data.cameras.new("C"); cam.type = "ORTHO"; cam.ortho_scale = max(size); cam.clip_end = 200
c = bpy.data.objects.new("C", cam); sc.collection.objects.link(c); sc.camera = c
d = Vector((0, math.cos(TILT), -math.sin(TILT))); c.location = Vector((mid[0], 0, mid[1])) - d * 30; c.rotation_euler = (math.radians(90) - TILT, 0, 0)
sc.render.resolution_x, sc.render.resolution_y = int(size[0] * PX), int(size[1] * PX)
sc.render.engine = "CYCLES"; sc.cycles.samples = 48; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4
sc.render.film_transparent = True; sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"
sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA"
sc.render.filepath = "%s/%s.png" % (OUT, WHICH)
bpy.ops.render.render(write_still=True)
# Where a person's feet go, in the picture: in front of her, at the height she lands.
px = (foot[0] - mid[0] + size[0] / 2) * PX; py = (size[1] / 2 - (foot[1] - mid[1]) * math.cos(TILT)) * PX
open("%s/%s.txt" % (OUT, WHICH), "w").write("%d %d %f" % (px, py, PX))
