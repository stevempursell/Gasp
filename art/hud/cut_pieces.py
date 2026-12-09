"""Cut the painted HUD sheet into see-through pieces, shrunk to twice their size on screen."""
import sys, numpy as np
from PIL import Image
from scipy import ndimage
im = np.asarray(Image.open("pieces-v1.png").convert("RGB")).astype(np.float32)
out = sys.argv[1]
r, g, b = im[..., 0], im[..., 1], im[..., 2]
alpha = 1.0 - np.clip((np.minimum(r, b) - g - 8.0) / 45.0, 0.0, 1.0)
rgba = np.dstack([im, alpha * 255.0]).astype(np.uint8)
edge = (alpha < 1.0) & (alpha > 0)
rgba[..., 0][edge] = np.minimum(rgba[..., 0][edge], rgba[..., 1][edge] + 40)
rgba[..., 2][edge] = np.minimum(rgba[..., 2][edge], rgba[..., 1][edge] + 20)
solid = ndimage.binary_closing(alpha > 0.5, iterations=3)
lab, n = ndimage.label(solid)
found = []
for i, sl in enumerate(ndimage.find_objects(lab)):
    h = sl[0].stop - sl[0].start; w = sl[1].stop - sl[1].start
    if h * w > 3000: found.append((0 if sl[0].start < 350 else 1 if sl[0].start < 700 else 2, sl[1].start, sl, i + 1))
found.sort(key=lambda f: (f[0], f[1]))
NAMES = [["flame", "gear", "tin", "canister", "spanner", "hull", "flag", "left", "right"], ["bar", "slot", "handle", "tag"], ["dial", "scope", "tube", "key"]]
TALL = {"flame": 52, "gear": 48, "tin": 52, "canister": 56, "spanner": 44, "hull": 30, "flag": 44, "left": 32, "right": 32,
        "bar": 52, "slot": 52, "handle": 56, "tag": 96, "dial": 168, "scope": 232, "tube": 240, "key": 56}
rows = [[f for f in found if f[0] == k] for k in range(3)]
for k, row in enumerate(rows):
    assert len(row) == len(NAMES[k]), (k, len(row))
    for name, (_, _, sl, idx) in zip(NAMES[k], row):
        y0, y1, x0, x1 = max(0, sl[0].start - 3), sl[0].stop + 3, max(0, sl[1].start - 3), sl[1].stop + 3
        piece = rgba[y0:y1, x0:x1].copy()
        piece[..., 3][~ndimage.binary_dilation(lab[y0:y1, x0:x1] == idx, iterations=3)] = 0
        p = Image.fromarray(piece)
        h = TALL[name]; w = max(1, round(p.width * h / p.height))
        p.resize((w, h), Image.LANCZOS).save(f"{out}/{name}.png"); print(name, p.size, "->", (w, h))
