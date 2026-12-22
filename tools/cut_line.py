"""Cuts the grappling line on its post off its magenta ground: art/bow/line_coil.png -> pictures/props/line_coil.png.
Its foot plate is the bottom of the trimmed picture, so it stands on the deck."""
import sys
from PIL import Image
import numpy as np

src, out = sys.argv[1], sys.argv[2]
a = np.array(Image.open(src).convert("RGBA")).astype(float)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
m = np.clip((np.minimum(r, b) - g - 60.0) / 80.0, 0.0, 1.0)
a[..., 3] = 255.0 * (1.0 - m)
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
img = img.resize((int(round(w * 132.0 / h)), 132), Image.LANCZOS)
img.save(out)
print("size", img.size)
