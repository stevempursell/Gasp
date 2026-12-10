# The Second Wind's rooms as finished 3D interiors: real boards, rust and burlap, caged lanterns, outlines, and real
# lamplight. Builds on second_wind.py (her hull and hold row) and renders each room alone in its bay, at 4 pixels to
# the game unit, for the game's room pictures. Run inside Blender:
#   exec(open(r"F:/Dev/gasp-fable/art/blender/second_wind_rooms.py").read())
import bpy, math, random
exec(open(r"F:/Dev/gasp-fable/art/blender/second_wind.py").read())

random.seed(7)


def node(nt, kind, **kw):
    n = nt.nodes.new(kind)
    for k, v in kw.items():
        setattr(n, k, v)
    return n


def math_node(nt, op, a, b=None, value=None):
    n = nt.nodes.new("ShaderNodeMath")
    n.operation = op
    for i, x in enumerate((a, b)):
        if x is None:
            continue
        if isinstance(x, (int, float)):
            n.inputs[i].default_value = x
        else:
            nt.links.new(x, n.inputs[i])
    return n.outputs[0]


def mat_boards(name, colours, w=0.42, h=0.075, axes="XZ", seam=0.06, grime=0.55, rough=0.8):
    """Boards with staggered ends, each its own colour from the list, grain, dark seams and grime in the corners."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tc = node(nt, "ShaderNodeTexCoord")
    sep = node(nt, "ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    u = sep.outputs[axes[0]]
    v = sep.outputs[axes[1]]
    row = math_node(nt, "FLOOR", math_node(nt, "DIVIDE", v, h))
    shift = math_node(nt, "MULTIPLY", math_node(nt, "FRACT", math_node(nt, "MULTIPLY", row, 0.618)), w)
    us = math_node(nt, "DIVIDE", math_node(nt, "ADD", u, shift), w)
    col = math_node(nt, "FLOOR", us)
    fu = math_node(nt, "FRACT", us)
    fv = math_node(nt, "FRACT", math_node(nt, "DIVIDE", v, h))
    # Seams: dark where either fraction is near an edge.
    edge_v = math_node(nt, "LESS_THAN", math_node(nt, "MINIMUM", fv, math_node(nt, "SUBTRACT", 1.0, fv)), seam)
    edge_u = math_node(nt, "LESS_THAN", math_node(nt, "MINIMUM", fu, math_node(nt, "SUBTRACT", 1.0, fu)), seam * h / w)
    seams = math_node(nt, "MAXIMUM", edge_v, edge_u)
    comb = node(nt, "ShaderNodeCombineXYZ")
    nt.links.new(row, comb.inputs[0]); nt.links.new(col, comb.inputs[1])
    wn = node(nt, "ShaderNodeTexWhiteNoise")
    wn.noise_dimensions = "3D"
    nt.links.new(comb.outputs[0], wn.inputs["Vector"])
    ramp = node(nt, "ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    els = ramp.color_ramp.elements
    for i, c in enumerate(colours):
        pos = i / len(colours)
        e = els[i] if i < 2 else els.new(pos)
        e.position = pos
        e.color = c
    nt.links.new(wn.outputs["Value"], ramp.inputs["Fac"])
    # Grain along the boards.
    gc = node(nt, "ShaderNodeCombineXYZ")
    nt.links.new(math_node(nt, "MULTIPLY", u, 3.0), gc.inputs[0])
    nt.links.new(math_node(nt, "MULTIPLY", v, 60.0), gc.inputs[1])
    nt.links.new(row, gc.inputs[2])
    grain = node(nt, "ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = 2.5
    grain.inputs["Detail"].default_value = 6.0
    nt.links.new(gc.outputs[0], grain.inputs["Vector"])
    gmix = node(nt, "ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY")
    gmix.inputs[0].default_value = 0.35
    nt.links.new(ramp.outputs["Color"], gmix.inputs[6])
    nt.links.new(grain.outputs["Color"], gmix.inputs[7])
    smix = node(nt, "ShaderNodeMix", data_type="RGBA", blend_type="MIX")
    nt.links.new(seams, smix.inputs[0])
    nt.links.new(gmix.outputs[2], smix.inputs[6])
    smix.inputs[7].default_value = (0.03, 0.018, 0.01, 1.0)
    # Grime where light can't reach.
    ao = node(nt, "ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.25
    amix = node(nt, "ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY")
    amix.inputs[0].default_value = grime
    nt.links.new(smix.outputs[2], amix.inputs[6])
    nt.links.new(ao.outputs["AO"], amix.inputs[7])
    nt.links.new(amix.outputs[2], bsdf.inputs["Base Color"])
    bump = node(nt, "ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.5
    nt.links.new(math_node(nt, "SUBTRACT", 1.0, seams), bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = rough
    return m


def mat_rusty(name, base, rust=(0.32, 0.12, 0.04, 1.0), amount=0.45, metal=0.7):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    nz = node(nt, "ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 5.0
    nz.inputs["Detail"].default_value = 4.0
    nz.inputs["Roughness"].default_value = 0.55
    ramp = node(nt, "ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = amount
    ramp.color_ramp.elements[1].position = amount + 0.12
    nt.links.new(nz.outputs["Fac"], ramp.inputs["Fac"])
    mix = node(nt, "ShaderNodeMix", data_type="RGBA", blend_type="MIX")
    nt.links.new(ramp.outputs["Color"], mix.inputs[0])
    mix.inputs[6].default_value = base
    mix.inputs[7].default_value = rust
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    mr = node(nt, "ShaderNodeMath", operation="MULTIPLY_ADD")
    nt.links.new(ramp.outputs["Color"], mr.inputs[0])
    mr.inputs[1].default_value = -metal
    mr.inputs[2].default_value = metal
    nt.links.new(mr.outputs[0], bsdf.inputs["Metallic"])
    bsdf.inputs["Roughness"].default_value = 0.55
    bump = node(nt, "ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.3
    nt.links.new(nz.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def mat_burlap(name, colour):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    wv = node(nt, "ShaderNodeTexWave")
    wv.inputs["Scale"].default_value = 160.0
    nz = node(nt, "ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 30.0
    mix = node(nt, "ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY")
    mix.inputs[0].default_value = 0.4
    mix.inputs[6].default_value = colour
    nt.links.new(nz.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    bump = node(nt, "ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.4
    nt.links.new(wv.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 1.0
    return m


def lantern(c, mats, x, z, name, y=0.58, energy=10.0):
    """A caged oil lantern on a bracket from the back wall."""
    box(name + "Bracket", c, mats["iron_dark"], x - 0.008, x + 0.008, y, 0.62, z + 0.10, z + 0.115)
    box(name + "Arm", c, mats["iron_dark"], x - 0.006, x + 0.006, y - 0.004, y + 0.004, z + 0.06, z + 0.115)
    cyl(name + "Top", c, mats["brass"], (x, y, z + 0.055), 0.026, 0.016)
    sphere(name + "Knob", c, mats["brass"], (x, y, z + 0.068), 0.01)
    cyl(name + "Glass", c, mats["lampglow"], (x, y, z), 0.022, 0.08)
    cyl(name + "Base", c, mats["brass"], (x, y, z - 0.048), 0.028, 0.016)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        cyl(name + "Bar%d" % k, c, mats["iron_dark"], (x + math.cos(a) * 0.025, y + math.sin(a) * 0.025, z), 0.003, 0.09)
    li = bpy.data.lights.new(name, "POINT")
    li.energy = energy * 1.6
    li.color = (1.0, 0.68, 0.36)
    li.shadow_soft_size = 0.03
    lo = bpy.data.objects.new(name, li)
    c.objects.link(lo)
    lo.location = (x, y - 0.12, z)


def flange(c, mats, at, axis="Z"):
    cyl("Flange", c, mats["copper_dark"], at, 0.03, 0.012, axis=axis)


def crate(c, mats, name, x0, x1, y0, y1, z0, z1):
    box(name, c, mats["crate"], x0, x1, y0, y1, z0, z1, bevel=0.006)
    # A frame round the face and a cross brace, standing proud of it.
    t = 0.018
    f = y0 - 0.006
    for (a, b, cc, d) in [(x0, x1, z1 - t, z1), (x0, x1, z0, z0 + t), (x0, x0 + t, z0, z1), (x1 - t, x1, z0, z1)]:
        box(name + "Edge", c, mats["crate_dark"], a, b, f, y0 + 0.01, cc, d)
    brace = box(name + "Brace", c, mats["crate_dark"], -0.012, 0.012, f, y0 + 0.01, 0, 1)
    dx, dz = (x1 - x0) - 2 * t, (z1 - z0) - 2 * t
    brace.scale = (1, 1, math.hypot(dx, dz) * 0.98)
    brace.location = (x0 + t, 0, z0 + t)
    brace.rotation_euler = (0, math.atan2(dx, dz), 0)


def detail_boiler(c, mats, i):
    zf = z_for(FLOOR, 0.0)
    cx = bay_x(i, 0.46)
    box("BoilerPlinth", c, mats["iron_dark"], cx - 0.27, cx + 0.27, -0.06, 0.46, zf, zf + 0.06, bevel=0.012)
    cyl("BoilerBody", c, mats["rusty"], (cx, 0.2, zf + 0.30), 0.23, 0.42)
    sphere("BoilerDome", c, mats["rusty"], (cx, 0.2, zf + 0.51), 0.23, (1, 1, 0.55))
    for k in range(4):
        zz = zf + 0.12 + k * 0.12
        cyl("Band", c, mats["iron_dark"], (cx, 0.2, zz), 0.238, 0.022)
        for r in range(9):
            a = math.radians(200 + r * 17)
            sphere("Rivet", c, mats["iron_dark"], (cx + math.cos(a) * 0.24, 0.2 + math.sin(a) * 0.24, zz), 0.009)
    # A patch plate bolted over a split, and the fire door with its grate glowing.
    p = box("Patch", c, mats["iron"], cx + 0.05, cx + 0.17, -0.03, -0.02, zf + 0.36, zf + 0.46, bevel=0.004)
    p.rotation_euler = (0, math.radians(8), 0)
    cyl("Firedoor", c, mats["iron_dark"], (cx, -0.035, zf + 0.25), 0.09, 0.025, axis="Y", verts=8)
    for k in range(-2, 3):
        box("Grate", c, mats["fire"], cx + k * 0.028 - 0.008, cx + k * 0.028 + 0.008, -0.055, -0.045, zf + 0.19, zf + 0.31)
    li = bpy.data.lights.new("FireLight", "POINT")
    li.energy = 22.0
    li.color = (1.0, 0.42, 0.12)
    li.shadow_soft_size = 0.05
    lo = bpy.data.objects.new("FireLight", li)
    c.objects.link(lo)
    lo.location = (cx, -0.25, zf + 0.22)
    # Pipes up into the deck, with flanges and a valve wheel; a gauge on the right-hand one.
    pipe("PipeUp", c, mats["copper"], [(cx, 0.2, zf + 0.58), (cx, 0.2, -0.05)], 0.032)
    flange(c, mats, (cx, 0.2, zf + 0.68))
    pipe("PipeL", c, mats["copper"], [(cx - 0.22, 0.12, zf + 0.40), (cx - 0.33, 0.12, zf + 0.40), (cx - 0.33, 0.12, -0.05)], 0.02)
    pipe("PipeR", c, mats["copper"], [(cx + 0.22, 0.12, zf + 0.40), (cx + 0.35, 0.12, zf + 0.40), (cx + 0.35, 0.12, -0.05)], 0.02)
    flange(c, mats, (cx - 0.33, 0.12, zf + 0.62))
    flange(c, mats, (cx + 0.35, 0.12, zf + 0.62))
    cyl("Valve", c, mats["red"], (cx - 0.33, 0.07, zf + 0.55), 0.05, 0.012, axis="Y", verts=12)
    cyl("Gauge", c, mats["brass"], (cx + 0.35, 0.06, zf + 0.74), 0.045, 0.025, axis="Y")
    cyl("GaugeFace", c, mats["paper"], (cx + 0.35, 0.045, zf + 0.74), 0.036, 0.005, axis="Y")
    # Coal: a scuttle and a heap.
    cyl("Scuttle", c, mats["iron_dark"], (cx - 0.42, -0.15, zf + 0.06), 0.07, 0.12)
    for k in range(14):
        sphere("Coal", c, mats["coal"], (cx - 0.42 + random.uniform(-0.05, 0.05), -0.15 + random.uniform(-0.05, 0.05),
                                         zf + 0.12 + random.uniform(0, 0.03)), random.uniform(0.014, 0.024))
    for k in range(10):
        sphere("Coal", c, mats["coal"], (cx + 0.30 + random.uniform(-0.06, 0.08), -0.2 + random.uniform(-0.08, 0.08),
                                         zf + 0.01), random.uniform(0.014, 0.022))
    lantern(c, mats, bay_x(i, 0.12), z_for(BAY_TOP + 34.0, 0.58), "BoilerLamp")


def detail_cargo(c, mats, i):
    zf = z_for(FLOOR, 0.0)
    x = bay_x(i, 0.5)
    crate(c, mats, "CrateA", x + 0.06, x + 0.42, 0.05, 0.45, zf, zf + 0.32)
    crate(c, mats, "CrateB", x + 0.12, x + 0.36, 0.10, 0.40, zf + 0.32, zf + 0.52)
    crate(c, mats, "CrateC", x - 0.46, x - 0.18, 0.12, 0.45, zf, zf + 0.25)
    cyl("Barrel", c, mats["barrel"], (x - 0.07, 0.30, zf + 0.21), 0.12, 0.42)
    for k in (0.06, 0.36):
        cyl("Hoop", c, mats["iron_dark"], (x - 0.07, 0.30, zf + k), 0.124, 0.025)
    for k, (dx, dy, dz, s) in enumerate([(-0.13, -0.14, 0.08, 1.0), (-0.32, 0.18, 0.33, 0.85), (0.02, -0.18, 0.07, 0.85)]):
        sk = sphere("Sack%d" % k, c, mats["sack"], (x + dx, dy, zf + dz), 0.11 * s, (1.15, 0.85, 0.72))
        sphere("SackNeck%d" % k, c, mats["sack"], (x + dx + 0.06 * s, dy, zf + dz + 0.07 * s), 0.035 * s, (1, 1, 1.4))
    # A coil of rope on the low crate, a shelf of jars.
    cyl("Rope", c, mats["rope"], (x - 0.32, 0.28, zf + 0.27), 0.08, 0.04)
    box("Shelf", c, mats["crate_dark"], x - 0.10, x + 0.46, 0.52, 0.62, zf + 0.70, zf + 0.725)
    for k, col in enumerate(["jar", "jar2", "jar", "jar3"]):
        cyl("Jar%d" % k, c, mats[col], (x + 0.0 + k * 0.12, 0.57, zf + 0.775), 0.035, 0.095)
        cyl("Lid%d" % k, c, mats["brass"], (x + 0.0 + k * 0.12, 0.57, zf + 0.83), 0.037, 0.015)
    lantern(c, mats, bay_x(i, 0.86), z_for(BAY_TOP + 34.0, 0.58), "CargoLamp")


def detail_empty(c, mats, i):
    zf = z_for(FLOOR, 0.0)
    cyl("Rope", c, mats["rope"], (bay_x(i, 0.75), 0.25, zf + 0.02), 0.10, 0.04)
    p = box("LooseBoard", c, mats["crate"], bay_x(i, 0.12), bay_x(i, 0.5), 0.40, 0.46, zf, zf + 0.02)
    lantern(c, mats, bay_x(i, 0.28), z_for(BAY_TOP + 34.0, 0.58), "EmptyLamp", energy=8.0)


def finish():
    # Swap the plain interior for worn boards, and fill the rooms with the detailed ones.
    browns = [rgb("#5c3f2a"), rgb("#4e3524"), rgb("#634630"), rgb("#47392c"), rgb("#55402e"), rgb("#3f3a30")]
    mats = {
        "inner": mat_boards("WallBoards", browns, w=1.3, h=0.075, seam=0.07),
        "floor": mat_boards("FloorBoards", [rgb("#5d4331"), rgb("#4e3828"), rgb("#644a35"), rgb("#53402f")], w=0.6, h=0.06, axes="XY"),
        "rib": mat_boards("RibWood", [rgb("#3d2a1c"), rgb("#36251a")], w=2.0, h=0.5, seam=0.0),
        "iron": mat_plain("Iron2", rgb("#5d5b5c"), metal=0.6, rough=0.45),
        "iron_dark": mat_plain("IronDark2", rgb("#2e2c2c"), metal=0.5, rough=0.6),
        "rusty": mat_rusty("RustyIron", rgb("#5a5654"), rust=rgb("#6b3a22"), amount=0.58),
        "copper": mat_rusty("Copper2", rgb("#b8693a"), rust=rgb("#4f7d6a"), amount=0.62, metal=0.9),
        "copper_dark": mat_plain("CopperDark", rgb("#7a4424"), metal=0.9, rough=0.4),
        "brass": mat_plain("Brass2", rgb("#c19a4a"), metal=0.9, rough=0.3),
        "red": mat_plain("ValveRed", rgb("#a3322a"), metal=0.3, rough=0.5),
        "paper": mat_plain("Paper", rgb("#e8dcc0"), rough=0.9),
        "coal": mat_plain("Coal", rgb("#1d1b1c"), rough=0.4),
        "fire": mat_plain("Fire2", rgb("#ff9a30"), glow=(1.0, 0.5, 0.12, 1.0), strength=14.0),
        "lampglow": mat_plain("LampGlow2", rgb("#ffd08a"), glow=(1.0, 0.72, 0.35, 1.0), strength=9.0),
        "crate": mat_boards("CrateBoards", [rgb("#a37b4b"), rgb("#957044"), rgb("#ac8556")], w=2.0, h=0.06, axes="XZ", seam=0.08, grime=0.3),
        "crate_dark": mat_boards("CrateFrame", [rgb("#7c5a35"), rgb("#6f5030")], w=2.0, h=0.5, seam=0.0, grime=0.3),
        "barrel": mat_boards("BarrelStaves", [rgb("#8d6038"), rgb("#7a5230"), rgb("#966a40")], w=0.05, h=2.0, axes="XZ", seam=0.002, grime=0.3),
        "sack": mat_burlap("Burlap", rgb("#a8906a")),
        "rope": mat_burlap("RopeFibre", rgb("#b59a68")),
        "jar": mat_plain("Jar", rgb("#6f8a6a"), rough=0.15),
        "jar2": mat_plain("Jar2", rgb("#8a5a3a"), rough=0.15),
        "jar3": mat_plain("Jar3", rgb("#c8b07a"), rough=0.15),
    }
    for o in bpy.data.objects:
        if o.name.startswith(("BackWall", "Bulkhead")):
            o.data.materials[0] = mats["inner"]
        elif o.name.startswith("HoldFloor"):
            o.data.materials[0] = mats["floor"]
        elif o.name.startswith(("Rib", "WallBeam")):
            o.data.materials[0] = mats["rib"]
    # The frame in front is painted; it goes into its own collection, left out of the room renders.
    frame = coll("Frame")
    for o in list(bpy.data.collections["HullFront"].objects):
        if o.name.startswith(("Post", "Knee", "Cap", "Sill")):
            bpy.data.collections["HullFront"].objects.unlink(o)
            frame.objects.link(o)
    for name in ("Room_boiler", "Room_cargo", "Room_empty"):
        old = bpy.data.collections[name]
        for o in list(old.objects):
            bpy.data.objects.remove(o, do_unlink=True)
    detail_boiler(bpy.data.collections["Room_boiler"], mats, 0)
    detail_cargo(bpy.data.collections["Room_cargo"], mats, 1)
    detail_empty(bpy.data.collections["Room_empty"], mats, 2)
    # Outlines, a warm dark brown, about one game pixel wide.
    sc = bpy.context.scene
    sc.render.use_freestyle = False   # Freestyle gave a pale glaze, not lines; outlines come from the paint pass
    sc.render.line_thickness_mode = "ABSOLUTE"
    sc.render.line_thickness = 1.6
    vl = sc.view_layers[0]
    fs = vl.freestyle_settings
    fs.crease_angle = math.radians(140)
    ls = fs.linesets[0] if fs.linesets else fs.linesets.new("Lines")
    ls.select_silhouette = True
    ls.select_border = True
    ls.select_crease = True
    ls.select_external_contour = True
    ls.linestyle.color = (0.06, 0.035, 0.02)
    ls.linestyle.alpha = 0.85
    # Light from inside only: the sun stays out of the hold, the sky dimmer.
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.25
    sc.render.resolution_percentage = 200
    return mats


def render_rooms(tag="r1"):
    """Each room alone in its bay, with the hull round it for shade but no frame in front."""
    out = {}
    for name in ("boiler", "cargo", "empty"):
        render("room_%s_%s" % (name, tag), ["HullFront", "HullInside", "Room_" + name])
        out[name] = OUT + "room_%s_%s.png" % (name, tag)
    render("rooms_all_" + tag, ["HullFront", "HullInside", "Room_boiler", "Room_cargo", "Room_empty"])
    for c in bpy.data.collections:
        c.hide_render = False
    return out


MATS_ROOMS = finish()
result = {"objects": len(bpy.data.objects)}
