"""Cuts Highstair's three street paintings out of their magenta. Usage: cut_highstair.py source_folder out_folder
Each is a street and what's round it, one unit to two pixels. Stacked up, the shaft and the hoist's rail run through all three."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

SRC, OUT = sys.argv[1], sys.argv[2]
WIDE = 3520
# Coloured glass that's nearly magenta itself: never cut inside these (left, top, right, bottom, as parts of the picture).
KEEP = {"low": [(0.635, 0.53, 0.82, 0.655)], "mid": [], "top": []}
# Loose cable ends beside the shaft that hang from nothing (left, top, right, bottom, in the cut picture's pixels).
LOOSE = {"low": [(1745, 0, 1814, 560)], "mid": [(1745, 0, 1816, 440), (1745, 2092, 1816, 2628)], "top": [(1757, 1872, 1816, 2628)]}
# The rail is the same rail all the way up, so its colour sets the others' by the lowest street's.
RAIL = {"low": (200, 300, 295, 1500), "mid": (200, 300, 295, 1500), "top": (200, 700, 295, 1450)}
rail = None
for name in ["low", "mid", "top"]:
    im = Image.open(f"{SRC}/{name}.png").convert("RGB")
    im = im.resize((WIDE, round(WIDE * im.height / im.width)), Image.LANCZOS)
    a = np.asarray(im).astype(float); H, W = a.shape[:2]
    back = np.median(a[int(H * .3):int(H * .4), int(W * .1):int(W * .13)].reshape(-1, 3), axis=0)
    much = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]
    full = min(back[0], back[2]) - back[1]
    q = np.clip((much / full - 0.10) / 0.72, 0, 1)          # how much of the magenta shows through here
    lab, n = nd.label(q > 0.05)
    strong = nd.maximum(q, lab, np.arange(n + 1)); big = nd.sum(q > 0.6, lab, np.arange(n + 1))
    cut = (strong > 0.9) & (big > 40); cut[0] = False
    q = np.where(cut[lab], q, 0)
    for x0, y0, x1, y1 in KEEP[name]:
        q[int(y0 * H):int(y1 * H), int(x0 * W):int(x1 * W)] = 0
    alpha = 1 - q
    rgb = np.where(alpha[..., None] > 0.02, (a - back * q[..., None]) / np.maximum(alpha[..., None], 0.02), 0).clip(0, 255)
    # What's left of the pink cast comes off: strongly by a cut edge, and lightly everywhere, since the shading picked some up.
    near = nd.gaussian_filter((q > 0.5).astype(float), 3) > 0.02
    pink = np.clip(np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1], 0, None)
    off = pink * np.where(near | (pink > 55), 0.95, 0.5)
    for x0, y0, x1, y1 in KEEP[name]:
        off[int(y0 * H):int(y1 * H), int(x0 * W):int(x1 * W)] = 0
    rgb[..., 0] -= off * 0.8; rgb[..., 2] -= off
    x0, y0, x1, y1 = RAIL[name]
    seen = np.median(rgb[y0:y1, x0:x1].reshape(-1, 3), axis=0)
    rail = seen if rail is None else rail
    rgb *= 1 + (rail / seen - 1) * 0.8
    for x0, y0, x1, y1 in LOOSE[name]:
        alpha[y0:y1, x0:x1] = 0
    out = np.dstack([rgb.clip(0, 255), alpha * 255]).round().astype(np.uint8)
    out[out[..., 3] < 6] = 0
    solid, m = nd.label(out[..., 3] > 0)                    # and any crumbs
    size = nd.sum(out[..., 3] > 0, solid, np.arange(m + 1)); size[0] = 1e9
    out[size[solid] < 60] = 0
    Image.fromarray(out).save(f"{OUT}/highstair_{name}.png", optimize=True)
    print(name, out.shape, "back", back)
