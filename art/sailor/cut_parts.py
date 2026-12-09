import sys, numpy as np
from PIL import Image
from scipy import ndimage
src, outdir = sys.argv[1], sys.argv[2]
im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
r, g, b = im[..., 0], im[..., 1], im[..., 2]
m = np.minimum(r, b) - g              # how magenta
alpha = 1.0 - np.clip((m - 8.0) / 45.0, 0.0, 1.0)
solid = alpha > 0.5
solid = ndimage.binary_opening(solid, iterations=2)
lab, n = ndimage.label(solid)
boxes = ndimage.find_objects(lab)
out = []
for i, sl in enumerate(boxes):
    h = sl[0].stop - sl[0].start; w = sl[1].stop - sl[1].start
    if h * w < 4000: continue
    out.append((sl[1].start, sl[0].start, w, h, i + 1))
out.sort()
rgba = np.dstack([im, alpha * 255.0]).astype(np.uint8)
# take the magenta spill out of soft edges
edge = (alpha < 1.0)
rgba[..., 0][edge] = np.minimum(rgba[..., 0][edge], rgba[..., 1][edge] + 40)
rgba[..., 2][edge] = np.minimum(rgba[..., 2][edge], rgba[..., 1][edge] + 20)
for k, (x, y, w, h, idx) in enumerate(out):
    pad = 3
    y0, y1, x0, x1 = max(0, y - pad), y + h + pad, max(0, x - pad), x + w + pad
    piece = rgba[y0:y1, x0:x1].copy()
    keep = ndimage.binary_dilation(lab[y0:y1, x0:x1] == idx, iterations=3)
    piece[..., 3][~keep] = 0
    Image.fromarray(piece).save(f"{outdir}/part-{k}.png")
    print(k, x, y, w, h)
