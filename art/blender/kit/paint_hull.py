# Makes the layout picture that Gemini paints a hull from, and cuts the painting back into a hull with open slots.
#   python3 paint_hull.py layout <out_dir> <game pictures dir>      writes <out_dir>/layout.png (2048 square, magenta behind)
#   python3 paint_hull.py cut <painting> <painting with the tank> <ladder painting, or -> <out_dir> <game pictures dir>
#       writes <out_dir>/hull_painted.png (slots cut out) and two ships with our painted rooms in them
# The hull's own beams and posts frame the rooms, so a room is only ever seen through its slot and any room fits any.
import sys, glob
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ORIGIN = (360, 1080)                     # as in kit.py and assemble.py
CELLS = [(0, 0), (1, 0), (2, 0), (3, 0), (1, 1), (2, 1)]
LADDER = (44, 204)                       # a ladder stands on one deck and comes up through the next
SIDE = 1640                              # the frame picture padded to a square
TOP, FOOT, POST = 34, 190, 12            # a slot's opening inside its 220 x 200 cell: below the beam, above the floor
ROOMS_D = ["tank_d", "boiler_d", "cargo_d", "forge_d", "filter_d", "map_d"]
ROOMS_A = ["forge_a", "storm_a", "boiler_a", "sonar_a", "tank_a", "cargo_a"]


def slots():
    for c, r in CELLS:
        x, y = ORIGIN[0] + c * 220, ORIGIN[1] + r * 200
        yield (x + POST, y + TOP, x + 220 - POST, y + FOOT)


def put_rooms(im, pics, rooms, under=None):
    for (x0, y0, x1, y1), k in zip(slots(), rooms):
        room = Image.open("%s/rooms/%s.png" % (pics, k)).convert("RGBA").crop((POST, TOP, 220 - POST, FOOT))
        im.paste(room, (x0, y0))


def layout(out, pics):
    frame = Image.open(out + "/kit_frame_only.png").convert("RGBA")
    im = Image.new("RGBA", (SIDE, SIDE), (255, 0, 255, 255)); im.alpha_composite(frame)
    d = ImageDraw.Draw(im); wood, dark, iron = (92, 62, 48), (42, 26, 30), (92, 88, 98)
    ox, oy = ORIGIN
    for c, r in CELLS:
        x, y = ox + c * 220, oy + r * 200
        d.rectangle((x - 12, y, x + 231, y + 212), fill=wood)
    put_rooms(im, pics, ROOMS_D)
    for x0, y0, x1, y1 in slots():
        d.rectangle((x0 - 2, y0 - 2, x1 + 1, y1 + 1), outline=dark, width=2)
    for c, r in CELLS:
        for cc in (c, c + 1):
            x, y = ox + cc * 220, oy + r * 200
            for yy in (y + 4, y + 190):
                d.rectangle((x - 15, yy, x + 15, yy + 24), fill=iron, outline=dark, width=2)
    im.convert("RGB").resize((2048, 2048), Image.LANCZOS).save(out + "/layout.png")


def unpink(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    clear = (r - g > 38) & (b - g > 38)
    near = np.array(Image.fromarray((clear * 255).astype("uint8")).filter(ImageFilter.MaxFilter(3))) > 0
    return clear | (near & (r - g > 22) & (b - g > 22))          # the background and its pink fringe


def half(path, w, h):
    """Down to half size: doubled again later, so her pixels are the rooms' size of pixel (2 x 2)."""
    return np.array(Image.open(path).convert("RGB").resize((w, h), Image.LANCZOS)).astype(int)


def cut(src, tank, ladder, out, pics):
    n = SIDE // 2
    a = half(src, n, n)
    # The glass heat tank comes from another take, where the glass is dark. Both takes sit on the same layout.
    x0, y0, x1, y1 = [round(v * n / 2048) for v in (672, 950, 852, 1302)]
    a[y0:y1, x0:x1] = half(tank, n, n)[y0:y1, x0:x1]
    # She ends where the layout did, give or take a pixel; only the burner's chains and glow may reach past it.
    frame = Image.open(out + "/kit_frame_only.png").convert("RGBA").getchannel("A")
    inside = Image.new("L", (SIDE, SIDE), 0); inside.paste(frame, (0, 0))
    d = ImageDraw.Draw(inside)
    for c, r in CELLS:
        d.rectangle((ORIGIN[0] + c * 220 - 14, ORIGIN[1] + r * 200, ORIGIN[0] + c * 220 + 234, ORIGIN[1] + r * 200 + 214), fill=255)
    d.rectangle((870, 620, 950, 760), fill=255)
    inside = np.array(inside.resize((n, n), Image.BOX).filter(ImageFilter.MaxFilter(3))) > 100
    a = np.dstack([a, np.where(unpink(a) | ~inside, 0, 255)]).astype("uint8")
    im = Image.fromarray(a, "RGBA").resize((SIDE, SIDE), Image.NEAREST)
    hull = im.copy()
    for s in slots():
        hull.paste((0, 0, 0, 0), s)
    hull.save(out + "/hull_painted.png")
    lad = None
    if ladder != "-":
        # Built from one painted rail and one painted rung, because Gemini won't keep a ladder this thin.
        src = Image.open(ladder).convert("RGB"); h = LADDER[1] // 2
        rail = src.crop((28, 30, 150, 1020)).resize((4, h), Image.LANCZOS)
        rung = src.crop((205, 75, 820, 155)).resize((LADDER[0] // 2 - 8, 4), Image.LANCZOS)
        lad = Image.new("RGBA", (LADDER[0] // 2, h), (0, 0, 0, 0))
        for y in range(6, h - 4, 10):
            lad.paste(rung, (4, y))
        lad.paste(rail, (0, 0)); lad.paste(rail.transpose(Image.FLIP_LEFT_RIGHT), (LADDER[0] // 2 - 4, 0))
        lad = lad.resize(LADDER, Image.NEAREST)
        lad.save(out + "/ladder_painted.png")
    sky = Image.open(sorted(glob.glob(pics + "/sky/*.png"))[0]).convert("RGBA").resize((SIDE, SIDE), Image.NEAREST)
    for tag, rooms, at in (("d", ROOMS_D, ((1, 0), (1, 1))), ("a", ROOMS_A, ((2, 0), (2, 1)))):
        ship = im.copy(); put_rooms(ship, pics, rooms)
        for c, r in at:
            if lad:
                ship.alpha_composite(lad, (ORIGIN[0] + c * 220 + 160, ORIGIN[1] + r * 200 + FOOT - LADDER[1]))
        ship.save("%s/ship_%s_clear.png" % (out, tag))
        s = sky.copy(); s.alpha_composite(ship); s.convert("RGB").save("%s/ship_%s.png" % (out, tag))


if sys.argv[1] == "layout":
    layout(*sys.argv[2:4])
else:
    cut(*sys.argv[2:7])
