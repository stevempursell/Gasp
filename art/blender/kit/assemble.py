# Finishes the kit's renders and assembles ships from them.
#   python3 assemble.py <out_dir> <game pictures dir>
# Finish: an outline where two objects meet (from the flat-colour picture), then every pixel snapped to a palette
# taken from the game's approved art (the Second Wind and the class D rooms), so the kit sits in her colours.
# Assemble: the frame's picture, then each cell's room on top at its place on the grid. Nothing is aligned by eye.
import sys, glob
import numpy as np
from PIL import Image

OUT, PICS = sys.argv[1], sys.argv[2]
DARK = (35, 26, 38)
ORIGIN_PX = (360, 960)
CELLS = [(0, 0), (1, 0), (2, 0), (3, 0), (1, 1), (2, 1)]


def palette():
    ref = [Image.open(p).convert("RGB") for p in sorted(glob.glob(PICS + "/rooms/*_d.png"))]
    ship = Image.open(PICS + "/second_wind.png").convert("RGB")
    a = np.array(ship).reshape(-1, 3)
    a = a[~((a[:, 0] > 200) & (a[:, 1] < 80) & (a[:, 2] > 200))]          # not her magenta background
    px = np.concatenate([np.array(r).reshape(-1, 3) for r in ref] + [a[::7]])
    strip = Image.fromarray(px[: (len(px) // 256) * 256].reshape(-1, 256, 3))
    return strip.quantize(72, method=Image.Quantize.MEDIANCUT)


PAL = palette()


def finish(tag):
    a = np.array(Image.open("%s/%s.png" % (OUT, tag)).convert("RGBA")).astype(int)
    d = np.array(Image.open("%s/%s_id.png" % (OUT, tag)).convert("RGBA")).astype(int)
    e = np.zeros(a.shape[:2], bool)
    e[:, :-1] |= np.abs(d[:, 1:] - d[:, :-1]).sum(2) > 24
    e[:-1] |= np.abs(d[1:] - d[:-1]).sum(2) > 24
    e &= a[..., 3] > 128
    for c in range(3):
        a[..., c] = np.where(e, (a[..., c] * 0.35 + DARK[c] * 0.65).astype(int), a[..., c])
    im = Image.fromarray(a.astype("uint8"), "RGBA")
    q = im.convert("RGB").quantize(palette=PAL, dither=Image.Dither.NONE).convert("RGBA")
    q.putalpha(im.getchannel("A").point(lambda v: 255 if v > 128 else 0))
    return q


def ship(rooms, ladders=((1, 0), (1, 1))):
    """rooms: {(column, row): kind}. Ladders go over the rooms in those cells."""
    s = finish("frame_a")
    for (c, r), kind in rooms.items():
        s.alpha_composite(finish("room_" + kind), (ORIGIN_PX[0] + c * 220, ORIGIN_PX[1] + r * 200))
    lad = finish("piece_ladder")
    for c, r in ladders:
        s.alpha_composite(lad, (ORIGIN_PX[0] + c * 220, ORIGIN_PX[1] + r * 200))
    return s


def on_sky(im):
    sky = None
    for p in sorted(glob.glob(PICS + "/sky/*.png")):
        try:
            layer = Image.open(p).convert("RGBA")
        except Exception:
            continue
        layer = layer.resize(im.size, Image.NEAREST) if sky is None else layer
        if sky is None:
            sky = layer
    if sky is None:
        sky = Image.new("RGBA", im.size, (214, 150, 110, 255))
    sky = sky.copy(); sky.alpha_composite(im)
    return sky.convert("RGB")


A = dict(zip(CELLS, ["tank", "boiler", "cargo", "forge", "cargo", "empty"]))
B = dict(zip(CELLS, ["forge", "cargo", "tank", "empty", "boiler", "tank"]))
on_sky(ship(A)).save(OUT + "/kit_ship_a.png")
on_sky(ship(B)).save(OUT + "/kit_ship_b.png")
ship({}, ladders=()).save(OUT + "/kit_frame_only.png")
rooms = Image.new("RGBA", (220 * 5, 200), (0, 0, 0, 0))
for i, k in enumerate(["boiler", "cargo", "tank", "forge", "empty"]):
    rooms.alpha_composite(finish("room_" + k), (i * 220, 0))
rooms.convert("RGB").resize((2200, 400), Image.NEAREST).save(OUT + "/kit_rooms.png")
print("assembled")
