"""Cuts the burner and scoop class sheets (art/classes/burners.png, scoops.png) off their magenta into single pieces,
and takes the burner that used to be painted into each balloon out of it, so the burner is a part of its own.
Run once from the repo's top: the balloons it changes are the ones cut_classes.py makes."""
import numpy as np
from PIL import Image

P = "prototypes/playable-ship/pictures/"


def keyed(src):
    a = np.asarray(Image.open(src).convert("RGBA")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    key = (r > 150) & (b > 150) & (g < 110) & (np.abs(r - b) < 90)
    spill = ~key & (r - g > 60) & (b - g > 60)
    a[key] = 0
    a[spill, 0] = g[spill] + (r[spill] - g[spill]) // 4
    a[spill, 2] = g[spill] + (b[spill] - g[spill]) // 4
    a[spill, 3] = 120
    return a.astype(np.uint8)


def pieces(src, n):
    """The n things in a row on a sheet, left to right, each trimmed to itself."""
    a = keyed(src)
    cols = (a[..., 3] > 200).sum(axis=0) > 3
    runs, start = [], None
    for x, on in enumerate(cols):
        if on and start is None:
            start = x
        if not on and start is not None:
            runs.append([start, x]); start = None
    if start is not None:
        runs.append([start, len(cols)])
    # Two chains and a cup are one burner: join runs with small gaps until there are n.
    while len(runs) > n:
        gaps = [runs[i + 1][0] - runs[i][1] for i in range(len(runs) - 1)]
        i = int(np.argmin(gaps))
        runs[i][1] = runs[i + 1][1]; del runs[i + 1]
    out = []
    for x0, x1 in runs:
        part = a[:, x0:x1]
        rows = np.where((part[..., 3] > 200).sum(axis=1) > 3)[0]
        out.append(Image.fromarray(part[rows[0]:rows[-1] + 1]))
    return out


# Burners: class D to A. In the game a burner is 112 high under the big balloon, which is what the painted-in one was.
for cls, im in zip("dcba", pieces("art/classes/burners.png", 4)):
    h = 112
    im = im.resize((round(im.width * h / im.height), h), Image.LANCZOS)
    im.save(P + "parts/burner%s.png" % ("" if cls == "d" else "_" + cls))
    print("burner", cls, im.size)

# Scoops: class C to A, each the size of the class D one so the game can swap them.
like = Image.open(P + "props/scoop.png").size
for cls, im in zip("cba", pieces("art/classes/scoops.png", 3)):
    im.resize(like, Image.LANCZOS).save(P + "props/scoop_%s.png" % cls)
    print("scoop", cls, im.size, "->", like)

# The old burner hung below each balloon at 0.5685 of the way along. Everything under the cloth there goes.
for size in ["small", "medium", "large"]:
    for cls in ["", "_c", "_b", "_a"]:
        f = P + "parts/balloon_%s%s.png" % (size, cls)
        a = np.asarray(Image.open(f).convert("RGBA")).copy()
        h, w = a.shape[:2]
        mid, half = int(w * 0.5685), int(w * 0.055)
        def bottom(x):
            ys = np.where(a[: h - 2, x, 3] > 128)[0]
            return ys[-1]
        # The cloth's lowest row either side of the burner, well clear of its chains.
        y0, y1 = bottom(mid - half - 4), bottom(mid + half + 4)
        for x in range(mid - half, mid + half + 1):
            edge = round(y0 + (y1 - y0) * (x - (mid - half)) / (2 * half)) + 1
            a[edge:, x, 3] = 0
        Image.fromarray(a).save(f)
        print(f, "cloth ends at", y0, y1, "of", h)
