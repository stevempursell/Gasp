# Cuts the painted sheets in source/ into the builder's pieces, at the rooms' scale (a cell is 220 x 200).
#   uv run --no-project --with pillow --with numpy --with scipy python cut_parts.py
import os
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE + "/pictures/parts/"


def key(im, specks=True):
    a = np.array(im.convert("RGB")).astype(int)
    over = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]
    clear = over > 92
    if specks:                                     # bits too small to be a part
        lab, n = ndimage.label(~clear)
        size = ndimage.sum(~clear, lab, range(n + 1))
        clear |= size[lab] < 900
    near = np.array(Image.fromarray((clear * 255).astype("uint8")).filter(ImageFilter.MaxFilter(7))) > 0
    spill = near & (over > 8)                      # pink that bled into an edge
    for k in (0, 2):
        a[..., k] = np.where(spill, np.minimum(a[..., k], a[..., 1] + 14), a[..., k])
    return Image.fromarray(np.dstack([a, np.where(clear, 0, 255)]).clip(0, 255).astype("uint8"), "RGBA")


def shrink(im, w, h):
    """Resize without dark or pink edges: colours are weighted by how solid they are."""
    a = np.array(im).astype(float); al = a[..., 3:] / 255
    pre = [Image.fromarray(c.astype("float32")).resize((w, h), Image.BOX) for c in np.moveaxis(np.concatenate([a[..., :3] * al, al], 2), 2, 0)]
    r, g, b, t = [np.array(c) for c in pre]
    s = np.maximum(t, 1e-4)
    return Image.fromarray(np.dstack([r / s, g / s, b / s, np.where(t > .5, 255, 0)]).clip(0, 255).astype("uint8"), "RGBA")


def part(sheet, box, name, w=None, h=None):
    k = 2048 / 1932                                # the boxes were read off a smaller view
    im = key(sheet.crop([round(v * k) for v in box])); im = im.crop(im.getbbox())
    s = w / im.width if w else h / im.height
    shrink(im, round(im.width * s), round(im.height * s)).save(OUT + name + ".png")


def wrap(im, n):
    """Blends the right end into the left, so the strip repeats with no seam."""
    a = np.array(im).astype(float); w = a.shape[1] - n; t = np.linspace(0, 1, n)[None, :, None]
    out = a[:, :w].copy(); out[:, :n] = a[:, w:] * (1 - t) + a[:, :n] * t
    return Image.fromarray(out.clip(0, 255).astype("uint8"), im.mode)


one = Image.open(HERE + "/source/parts1.png"); two = Image.open(HERE + "/source/parts2.png")
part(one, (40, 30, 745, 755), "wheelhouse", w=270)
part(one, (800, 40, 1140, 785), "tank", h=262)
# Her glass came out bright purple. The game's tanks are nearly black inside, so the heat shows up in them.
g = np.array(Image.open(OUT + "tank.png")).astype(float)
purple = (np.minimum(g[..., 0], g[..., 2]) - g[..., 1] > 18)[..., None]
g[..., :3] = np.where(purple, g[..., :3] * (.62, .74, .60), g[..., :3])
Image.fromarray(g.clip(0, 255).astype("uint8"), "RGBA").save(OUT + "tank.png")
part(one, (1185, 60, 1890, 610), "bench", w=250)
for n, box, w, h in [("propeller", (60, 20, 600, 620), None, 180), ("rudder", (715, 30, 1215, 620), None, 190),
        ("crates", (1310, 140, 1910, 505), 150, None), ("coil", (70, 740, 580, 1190), 96, None),
        ("telescope", (690, 670, 1240, 1265), None, 124), ("winch", (1325, 750, 1890, 1185), 128, None),
        ("funnel", (190, 1290, 455, 1925), None, 190), ("lantern", (820, 1290, 1115, 1925), None, 200),
        ("plate", (1405, 1405, 1810, 1810), 92, None)]:
    part(two, box, n, w, h)
b = key(Image.open(HERE + "/source/balloon.png")); b = b.crop(b.getbbox())
for n, w in (("small", 520), ("medium", 900), ("large", 1320)):
    shrink(b, w, round(b.height * w / b.width)).save(OUT + "balloon_%s.png" % n)

s = Image.open(HERE + "/source/strips.png").convert("RGB"); k = 2048 / 1932
# The hull's planks, with the painted pool of light taken back out so the pattern can repeat.
p = s.crop((0, round(29 * k), 2048, round(836 * k))).resize((1229, 512), Image.BOX)
a = np.array(p).astype(float); lum = Image.fromarray(a.mean(2).astype("float32"))
wide = np.array(lum.resize((12, 5), Image.BOX).resize(lum.size, Image.BICUBIC))
a = a * np.clip(wide.mean() / wide, .6, 1.5)[..., None]
grey = a.mean(2, keepdims=True); a = grey + (a - grey) * 1.12
wrap(Image.fromarray((a * 1.08).clip(0, 255).astype("uint8")), 60).save(OUT + "planks.png")
d = s.crop((0, round(914 * k), round(1878 * k), round(1121 * k))).resize((758, 84), Image.BOX); d.save(OUT + "deck.png")
wrap(s.crop((0, round(1163 * k), 2048, round(1285 * k))).resize((576, 36), Image.BOX), 40).save(OUT + "beam.png")
# The rail was painted as a curve. Each column is slid up to make it straight; the hull bends it again.
r = np.array(key(s)); x0, x1 = 0, 2048; top, bot = round(1300 * k), round(1470 * k); cols = []
for x in range(x0, x1):
    solid = np.nonzero(r[top:bot, x, 3])[0]
    cols.append(np.array(Image.fromarray(r[top + solid[0]:top + solid[-1] + 1, x:x + 1, :3]).resize((1, 72), Image.BOX))[:, 0])
wrap(Image.fromarray(np.stack(cols, 1)).resize((682, 24), Image.BOX), 40).save(OUT + "rail.png")
f = key(s.crop((round(168 * k), round(1502 * k), round(168 * k) + round(1755 * k), round(1668 * k)))); shrink(f, 820, 78).save(OUT + "far_rail.png")
f = key(s.crop((round(191 * k), round(1724 * k), round(191 * k) + round(1520 * k), round(1870 * k)))); shrink(f, 9 * 76, 66).save(OUT + "fence.png")
h = Image.open(HERE + "/../../art/blender/kit/painted/hull_take2.png").convert("RGB")
h.crop([round(v * k) for v in (927, 1277, 958, 1308)]).resize((30, 30), Image.BOX).save(OUT + "bolt.png")

names = sorted(os.listdir(OUT)); sheet = Image.new("RGBA", (1800, 1500), (70, 130, 140, 255)); x = y = row = 0
for n in names:
    if n.endswith(".png") and n != "balloon_large.png":
        im = Image.open(OUT + n).convert("RGBA")
        if x + im.width > 1800: x, y, row = 0, y + row + 8, 0
        sheet.alpha_composite(im, (x, y)); x += im.width + 8; row = max(row, im.height)
import tempfile; sheet.save(os.environ.get("SHEET", tempfile.gettempdir() + "/builder_parts.png"))
