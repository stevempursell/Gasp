"""Cuts the bow boom off its magenta ground and trims it: art/bow/boom.png -> pictures/props/bow_boom.png.
Prints where the pulley's lowest point is, as a fraction of the trimmed picture, for ship.gd's BOOM_PULLEY."""
import sys
from PIL import Image
import numpy as np

src, out = sys.argv[1], sys.argv[2]
a = np.array(Image.open(src).convert("RGBA")).astype(float)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
# How magenta each pixel is: strong red and blue over green.
m = np.clip((np.minimum(r, b) - g - 60.0) / 80.0, 0.0, 1.0)
a[..., 3] = 255.0 * (1.0 - m)
# Take the pink out of the edges that are left.
spill = np.clip(np.minimum(r, b) - g, 0, None) * (m > 0.0)
a[..., 0] -= spill * 0.7
a[..., 2] -= spill * 0.7
a = np.clip(a, 0, 255)
alpha = a[..., 3] > 40
ys, xs = np.where(alpha)
x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
a = a[y0:y1, x0:x1]
h, w = a.shape[:2]
img = Image.fromarray(a.astype(np.uint8))
scale = 260.0 / w
img = img.resize((260, int(round(h * scale))), Image.LANCZOS)
img.save(out)
# The pulley hangs off the right: its lowest opaque pixel in the right quarter.
right = alpha[y0:y1, x0:x1][:, int(w * 0.68):]
py = np.where(right.any(axis=1))[0].max()
px = int(w * 0.68) + np.where(right[py])[0].mean()
print("size", img.size, "pulley", round(px / w, 3), round(py / h, 3))
