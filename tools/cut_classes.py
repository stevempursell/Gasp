"""Cuts the class C, B and A fittings (art/classes) off their magenta and sizes each to the class D piece it stands in
for, so the game can swap one for the other without moving anything. Balloons are painted once, at the big size, and
scaled to all three sizes."""
import numpy as np
from PIL import Image

P = "prototypes/playable-ship/pictures/parts/"


def cut(src):
    a = np.asarray(Image.open(src).convert("RGBA")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    key = (r > 150) & (b > 150) & (g < 110) & (np.abs(r - b) < 90)
    spill = ~key & (r - g > 60) & (b - g > 60)
    a[key] = 0
    a[spill, 0] = g[spill] + (r[spill] - g[spill]) // 4
    a[spill, 2] = g[spill] + (b[spill] - g[spill]) // 4
    a[spill, 3] = 120
    im = Image.fromarray(a.astype(np.uint8))
    # A few stray pixels in the margin aren't the object: trim to the rows and columns with a real run of it.
    solid = a[..., 3] > 200
    rows = np.where(solid.sum(axis=1) > 6)[0]
    cols = np.where(solid.sum(axis=0) > 6)[0]
    box = (cols[0], rows[0], cols[-1] + 1, rows[-1] + 1)
    im = im.crop(box)
    c = np.asarray(im).copy()
    c[..., 3] = np.where(c[..., 3] > 0, c[..., 3], 0)
    return Image.fromarray(c)


def fit(im, like):
    w, h = Image.open(like).size
    return im.resize((w, h), Image.LANCZOS)


for cls in "cba":
    b = cut("art/classes/balloon_%s.png" % cls)
    print("balloon", cls, b.size, "ratio %.2f" % (b.size[0] / b.size[1]))
    for size in ["small", "medium", "large"]:
        fit(b, P + "balloon_%s.png" % size).save(P + "balloon_%s_%s.png" % (size, cls))
    for kind in ["propeller", "plate"]:
        im = cut("art/classes/%s_%s.png" % (kind, cls))
        print(kind, cls, im.size)
        fit(im, P + kind + ".png").save(P + "%s_%s.png" % (kind, cls))
