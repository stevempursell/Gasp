"""Fits a 2K repaint onto the old cutout's frame at 1.4x its size, keys the magenta, and says how well they line up.
Usage: fit_sharp.py old_cutout.png repaint.png out.png"""
import sys
from PIL import Image, ImageChops
import numpy as np

old = Image.open(sys.argv[1]).convert("RGBA")
new = Image.open(sys.argv[2]).convert("RGB")
W, H = round(old.size[0] * 1.4), round(old.size[1] * 1.4)
new = new.resize((W, H), Image.LANCZOS)
a = np.asarray(new).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
mag = (r > 150) & (b > 150) & (g < 110) & (abs(r - b) < 90)
spill = (~mag) & (r - g > 60) & (b - g > 60)
out = np.dstack([r, g, b, np.where(mag, 0, 255)]).astype(np.uint8)
out[spill] = np.dstack([g + (r - g) // 4, g, g + (b - g) // 4, np.full_like(g, 130)])[spill].astype(np.uint8)
Image.fromarray(out, "RGBA").save(sys.argv[3])
oa = np.asarray(old.resize((W, H), Image.LANCZOS))[..., 3] > 128
na = out[..., 3] > 128
print(sys.argv[3], (W, H), "overlap %.3f" % ((oa & na).sum() / (oa | na).sum()))
# How far the new one is shifted from the old: compare the bounding boxes.
def box(m):
    ys, xs = np.where(m); return xs.min(), ys.min(), xs.max(), ys.max()
print("old box", box(oa), "new box", box(na))
