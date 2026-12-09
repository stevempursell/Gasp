"""Cut the prop sheet into see-through pieces. Top props by shape; bottom ones by hand boxes (clouds bled in there)."""
import sys, numpy as np
from PIL import Image
from scipy import ndimage
im = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(np.float32)
out = sys.argv[2]
r, g, b = im[..., 0], im[..., 1], im[..., 2]
m = np.minimum(r, b) - g
alpha = 1.0 - np.clip((m - 8.0) / 45.0, 0.0, 1.0)
rgba = np.dstack([im, alpha * 255.0]).astype(np.uint8)
edge = alpha < 1.0
rgba[..., 0][edge] = np.minimum(rgba[..., 0][edge], rgba[..., 1][edge] + 40)
rgba[..., 2][edge] = np.minimum(rgba[..., 2][edge], rgba[..., 1][edge] + 20)
H, W = alpha.shape
yy, xx = np.mgrid[0:H, 0:W]
solid = (alpha > 0.5) & ~((yy > 1090) | ((yy > 960) & (xx < 1330)))
solid = ndimage.binary_opening(solid, iterations=2)
lab, n = ndimage.label(solid)
found = []
for i, sl in enumerate(ndimage.find_objects(lab)):
    h = sl[0].stop - sl[0].start; w = sl[1].stop - sl[1].start
    if h * w > 6000: found.append((sl[1].start, sl[0].start, w, h, i + 1))
found.sort()
for k, (x, y, w, h, idx) in enumerate(found):
    y0, y1, x0, x1 = max(0, y - 3), y + h + 3, max(0, x - 3), x + w + 3
    piece = rgba[y0:y1, x0:x1].copy()
    piece[..., 3][~ndimage.binary_dilation(lab[y0:y1, x0:x1] == idx, iterations=3)] = 0
    Image.fromarray(piece).save(f"{out}/top-{k}.png"); print("top", k, x, y, w, h)
BOXES = {"crate": (137, 968, 567, 1404), "crate-wide": (715, 1022, 1300, 1402), "pipe": (1444, 1223, 2191, 1404), "elbow": (2300, 1022, 2643, 1404)}
for name, (x0, y0, x1, y1) in BOXES.items():
    piece = rgba[y0:y1, x0:x1].copy()
    # Inside the box, drop what is plainly cloud: bluish or pale pink, nothing a brown prop has.
    pr, pg, pb = [piece[..., c].astype(np.float32) for c in range(3)]
    cloud = (pb > pr * 0.95) & (pb > 90)
    piece[..., 3][cloud] = 0
    Image.fromarray(piece).save(f"{out}/{name}.png"); print(name, x1 - x0, y1 - y0)
