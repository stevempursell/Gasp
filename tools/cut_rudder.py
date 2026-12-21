"""Cuts the rudder off its magenta ground and trims it: art/bow/rudder.png -> pictures/parts/rudder_hung.png.
Prints where its hinge pin is, as a fraction of the trimmed picture, for ship_view.gd's RUDDER_PIN."""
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
img = img.resize((int(round(w * 210.0 / h)), 210), Image.LANCZOS)
img.save(out)
# The pin is the rightmost upright run of opaque pixels; take its middle height.
cut = alpha[y0:y1, x0:x1]
cols = cut.sum(axis=0)
pin_x = max(i for i in range(w) if cols[i] > h * 0.4)
rows = np.where(cut[:, pin_x])[0]
print("size", img.size, "pin", round(pin_x / w, 3), round((rows.min() + rows.max()) / 2 / h, 3))
