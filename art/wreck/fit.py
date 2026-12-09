"""Key the wreck, shrink it to 2 texels a world unit and give it the ship's chunky look."""
import sys, numpy as np
from PIL import Image
im = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(np.float32)
r, g, b = im[..., 0], im[..., 1], im[..., 2]
m = np.minimum(r, b) - g
alpha = 1.0 - np.clip((m - 8.0) / 45.0, 0.0, 1.0)
spill = np.clip(m, 0, None) * (alpha < 1.0)
rgba = np.dstack([np.clip(r - spill * 0.6, 0, 255), g, np.clip(b - spill * 0.8, 0, 255), alpha * 255]).astype(np.uint8)
ys, xs = np.where(alpha > 0.5)
x0, x1, y0, y1 = xs.min() - 4, xs.max() + 4, ys.min() - 4, ys.max() + 4
print("box", x0, y0, x1, y1)
piece = Image.fromarray(rgba[y0:y1, x0:x1], "RGBA")
k = 0.542
small = piece.resize((round(piece.width * k), round(piece.height * k)), Image.BOX)
a = np.asarray(small)[..., 3]
q = small.convert("RGB").quantize(72, method=Image.MEDIANCUT, dither=Image.NONE).convert("RGB")
out = np.dstack([np.asarray(q), np.where(a > 110, 255, 0).astype(np.uint8)])
Image.fromarray(out, "RGBA").save(sys.argv[2]); print("size", small.size)
