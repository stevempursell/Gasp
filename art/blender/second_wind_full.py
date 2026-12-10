# The whole Second Wind in Blender, in the game's measurements: her hull and hold (second_wind_rooms.py) plus her
# deck fittings, placed where her painting has them: the wheelhouse and wheel, the iron tank and its hose up to the
# burner, the balloon with its net and tail fins, the rigging, the forge bench under its awning, rails, the rope on
# the bow, the propeller and rudder. Things the game draws itself (valve wheels, sonar set, signal lamp, lightning
# rod, crates, ladder) are left out. Run inside Blender:
#   exec(open(r"F:/Dev/gasp-fable/art/blender/second_wind_full.py").read()); full_render("f1")
import bpy, math
exec(open(r"F:/Dev/gasp-fable/art/blender/second_wind_rooms.py").read())


def gh(h):
    """A height above the deck in game units, as Blender z at her centre line."""
    return h / 100.0 / CA


def post(c, mat, x, y, z0, z1, w=0.035):
    return box("Post", c, mat, x - w / 2, x + w / 2, y - w / 2, y + w / 2, z0, z1, bevel=0.004)


def ring(name, c, mat, centre, r, r_pipe, plane="XZ", n=40, scale=(1.0, 1.0)):
    pts = []
    for k in range(n + 1):
        a = 2 * math.pi * k / n
        u, v = math.cos(a) * r * scale[0], math.sin(a) * r * scale[1]
        if plane == "XZ":
            pts.append((centre[0] + u, centre[1], centre[2] + v))
        elif plane == "XY":
            pts.append((centre[0] + u, centre[1] + v, centre[2]))
        else:
            pts.append((centre[0], centre[1] + u, centre[2] + v))
    return pipe(name, c, mat, pts, r_pipe)


def wheelhouse(c, m):
    # Posts at the corners and the middle, a curved plank roof, waist-high rails, the wheel on its stand.
    x0, x1 = -3.30, -1.72
    y0, y1 = -0.62, 0.58
    top = gh(150)
    for x in (-3.27, -2.83, -2.43, -1.81):
        for y in (y0, y1):
            post(c, m["post"], x, y, 0.0, top, 0.05)
    for y in (y0, y1):
        box("RoofBeam", c, m["post"], x0, x1, y - 0.03, y + 0.03, top - 0.06, top, bevel=0.004)
        box("Rail", c, m["post"], x0, x1, y - 0.02, y + 0.02, gh(40) - 0.03, gh(40), bevel=0.003)
        for k in range(9):
            post(c, m["post"], x0 + 0.05 + k * (x1 - x0 - 0.1) / 8, y, 0.0, gh(40), 0.022)
    for k in range(9):
        a = math.radians(-50 + k * 12.5)
        y = math.sin(a) * 0.75
        z = top + 0.04 + math.cos(a) * 0.22 - 0.1
        box("RoofPlank", c, m["deck"], x0 - 0.07, x1 + 0.07, y - 0.075, y + 0.075, z - 0.02, z + 0.02)
    # The wheel, facing the camera, on its post.
    wx, wz, wy = -2.07, gh(67), -0.15
    box("WheelStand", c, m["post"], wx - 0.05, wx + 0.05, wy + 0.02, wy + 0.14, 0.0, wz, bevel=0.01)
    ring("WheelRim", c, m["post"], (wx, wy, wz), 0.32, 0.025)
    for k in range(8):
        a = math.radians(22.5 * k)
        s = box("Spoke", c, m["post"], -0.014, 0.014, -0.014, 0.014, -0.42, 0.42)
        s.location = (wx, wy, wz)
        s.rotation_euler = (0, a, 0)
    cyl("Hub", c, m["brass"], (wx, wy - 0.02, wz), 0.06, 0.05, axis="Y")


def tank(c, m):
    # The iron tank amidships, banded and riveted, with its glowing window and a domed top.
    x, r = -0.04, 0.48
    h = gh(125)
    cyl("Tank", c, m["iron"], (x, 0.0, h / 2), r, h, verts=40)
    sphere("TankDome", c, m["iron"], (x, 0.0, h), r, (1, 1, 0.42))
    for k in range(5):
        cyl("TankBand", c, m["iron_dark"], (x, 0.0, 0.05 + k * h / 4.4), r + 0.012, 0.035, verts=40)
    box("WindowFrame", c, m["iron_dark"], -0.30, 0.21, -r - 0.03, -r + 0.06, gh(30), gh(88), bevel=0.01)
    box("TankWindow", c, m["fire"], -0.26, 0.17, -r - 0.04, -r + 0.06, gh(34), gh(84))
    cyl("TankNeck", c, m["iron_dark"], (0.02, 0.0, h + 0.22), 0.09, 0.1)
    pipe("SidePipe", c, m["copper"], [(x - r - 0.04, -0.1, 0.02), (x - r - 0.04, -0.1, gh(85)), (x - r + 0.05, -0.1, gh(85))], 0.035)
    # The hose: out of the neck, up and over to the burner hung under the balloon.
    pipe("Hose", c, m["copper"], [(0.02, 0.0, h + 0.25), (0.06, 0.0, gh(172)), (0.22, 0.0, gh(181)), (0.45, 0.0, gh(168)),
                                  (0.66, 0.0, gh(165)), (0.82, 0.0, gh(178)), (0.85, 0.0, gh(186))], 0.055)
    cyl("Burner", c, m["brass"], (0.85, 0.0, gh(196)), 0.085, 0.13)
    cyl("BurnerFlame", c, m["fire"], (0.85, -0.02, gh(200)), 0.06, 0.05)
    for dx in (-0.05, 0.05):
        pipe("Chain", c, m["iron_dark"], [(0.85 + dx, 0.0, gh(203)), (0.85 + dx * 1.6, 0.0, gh(240))], 0.012)


def balloon(c, m):
    cx, cz = 0.30, gh(345)
    a, b, h = 2.66, 1.25, gh(144)
    sphere("Balloon", c, m["canvas"], (cx, 0.0, cz), 1.0, (a, b, h))
    # The net: hoops round her and lines along her, just proud of the canvas.
    for k in range(-4, 5):
        t = k * 0.21
        s = math.sqrt(max(0.0, 1 - t * t))
        ring("NetHoop", c, m["rope"], (cx + t * a, 0.0, cz), 1.0, 0.014, plane="YZ", scale=(b * s * 1.01, h * s * 1.01))
    for lat in (-0.6, -0.3, 0.0, 0.3, 0.6):
        pts = []
        for k in range(41):
            u = -1 + k / 20.0
            s = math.sqrt(max(0.0, 1 - u * u))
            pts.append((cx + u * a * 1.01, -b * s * math.cos(lat) * 1.01, cz + h * s * math.sin(lat) * 1.01))
        pipe("NetLine", c, m["rope"], pts, 0.014)
    # Tail fins on two booms.
    for z0, z1, tip in ((0.05, 1.0, 1.25), (-1.0, -0.05, -1.2)):
        box("Fin", c, m["canvas"], -3.45, -2.0, -0.01, 0.01, cz + z0, cz + z1)
        pipe("FinBoom", c, m["post"], [(-2.0, 0.0, cz + (z0 + z1) / 2), (-3.48, 0.0, cz + tip)], 0.02)
    # Rigging from the balloon's belly to the deck.
    for (bx, dx) in ((-0.62, -0.58), (-0.18, -0.54), (1.12, 0.89), (1.87, 0.93)):
        pipe("Stay", c, m["rope"], [(bx, -0.45, gh(212)), (dx, -0.62, 0.03)], 0.013)


def forge(c, m):
    # The bench and anvil under a canvas awning on four poles.
    box("Bench", c, m["post"], 0.67, 1.62, -0.25, 0.25, gh(40), gh(46), bevel=0.01)
    for x in (0.72, 1.57):
        for y in (-0.2, 0.2):
            post(c, m["post"], x, y, 0.0, gh(40), 0.045)
    box("Anvil", c, m["iron_dark"], 1.04, 1.40, -0.08, 0.08, gh(46), gh(62), bevel=0.012)
    box("AnvilHorn", c, m["iron_dark"], 1.40, 1.50, -0.05, 0.05, gh(55), gh(62), bevel=0.01)
    box("Toolbox", c, m["iron_dark"], 1.30, 1.55, -0.30, -0.15, 0.0, gh(18), bevel=0.01)
    for x in (0.52, 1.98):
        for y in (-0.45, 0.45):
            post(c, m["post"], x, y, 0.0, gh(120), 0.04)
    aw = box("Awning", c, m["canvas"], 0.45, 2.05, -0.55, 0.55, gh(122), gh(125))
    for p in aw.data.vertices:
        if p.co.y > 0:
            p.co.z += 0.22


def rails(c, m):
    # A rope rail on posts: along her far side from the wheelhouse to the bow, and along her near side by the wheelhouse.
    for y, xa, xb in ((0.72, -1.68, 2.22), (-0.80, -2.33, -0.83)):
        n = int((xb - xa) / 0.4) + 1
        xs = [xa + k * (xb - xa) / (n - 1) for k in range(n)]
        for x in xs:
            post(c, m["post"], x, y, 0.0, gh(40), 0.03)
        pts = []
        for k in range(len(xs) - 1):
            pts.append((xs[k], y, gh(38)))
            pts.append(((xs[k] + xs[k + 1]) / 2, y, gh(31)))
        pts.append((xs[-1], y, gh(38)))
        pipe("RopeRail", c, m["rope"], pts, 0.012)


def ends(c, m):
    # The propeller at her stern, turned three quarters to us, and the rudder fin under it; a coil of rope on the bow.
    zc = z_for(70, 0.0)
    cyl("Shaft", c, m["iron_dark"], (-3.40, 0.0, zc), 0.035, 0.3, axis="X")
    cyl("PropHub", c, m["iron"], (-3.55, 0.0, zc), 0.07, 0.1, axis="X")
    for k in range(3):
        b = box("Blade", c, m["iron"], -0.02, 0.02, -0.07, 0.07, 0.04, 0.46, bevel=0.012)
        b.location = (-3.56, 0.0, zc)
        b.rotation_euler = (math.radians(120 * k + 15), 0, math.radians(-50))
    box("Rudder", c, m["canvas"], -3.08, -2.48, -0.01, 0.01, z_for(198, 0.0), z_for(108, 0.0))
    pipe("RudderPost", c, m["post"], [(-2.48, 0.0, z_for(100, 0.0)), (-2.48, 0.0, z_for(200, 0.0))], 0.02)
    for k in range(3):
        ring("Coil", c, m["rope"], (2.69, 0.0, 0.03 + k * 0.035), 0.12 - k * 0.015, 0.02, plane="XY")


def full():
    mats = {
        "post": mat_boards("DeckPosts", [rgb("#6a4a30"), rgb("#5d4029")], w=2.0, h=0.5, seam=0.0, grime=0.35),
        "deck": mat_boards("RoofBoards", [rgb("#7a5838"), rgb("#6b4c30"), rgb("#845f3c")], w=1.2, h=0.07, axes="XY", seam=0.06),
        "iron": mat_rusty("TankIron", rgb("#5e5c5e"), rust=rgb("#6b3a22"), amount=0.66),
        "iron_dark": mat_plain("IronDark4", rgb("#333131"), metal=0.5, rough=0.6),
        "copper": mat_plain("Copper4", rgb("#b56a3a"), metal=0.9, rough=0.35),
        "brass": mat_plain("Brass4", rgb("#c19a4a"), metal=0.9, rough=0.3),
        "fire": mat_plain("Fire4", rgb("#ff9a30"), glow=(1.0, 0.55, 0.15, 1.0), strength=10.0),
        "canvas": mat_burlap("Canvas", rgb("#c2a782")),
        "rope": mat_burlap("Rope4", rgb("#8f6e48")),
    }
    deck = coll("Deck")
    wheelhouse(deck, mats)
    tank(deck, mats)
    forge(deck, mats)
    rails(deck, mats)
    ends(deck, mats)
    sky = coll("Balloon")
    balloon(sky, mats)
    sc = bpy.context.scene
    bpy.data.lights["Sun"].energy = 3.2
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.6


def full_render(tag="f1"):
    sc = bpy.context.scene
    sc.render.resolution_percentage = 100
    render("full_" + tag, ["HullFront", "HullInside", "Frame", "Room_boiler", "Room_cargo", "Room_empty", "Deck", "Balloon"])
    for c in bpy.data.collections:
        c.hide_render = False


full()
result = {"objects": len(bpy.data.objects)}
