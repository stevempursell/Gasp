"""Cuts the painted townsfolk off their magenta and sizes them for the street. Usage: cut_folk.py painted.png out.png HEIGHT"""
import sys
import numpy as np
from PIL import Image

src, out, tall = sys.argv[1], sys.argv[2], int(sys.argv[3])
a = np.asarray(Image.open(src).convert("RGB")).astype(float)
# How magenta each pixel is, so the soft edge comes off with the background's colour taken back out of it.
pink = np.clip((np.minimum(a[..., 0], a[..., 2]) - a[..., 1]) / 255.0, 0, 1)
alpha = np.clip(1.0 - (pink - 0.22) / 0.4, 0, 1)
rgb = a.copy()
spill = np.clip(np.minimum(a[..., 0], a[..., 2]) - a[..., 1], 0, 255)
edge = (pink > 0.12) & (alpha > 0)
rgb[edge, 0] -= spill[edge] * 0.85
rgb[edge, 2] -= spill[edge] * 0.85
rgba = np.dstack([np.clip(rgb, 0, 255) * (alpha[..., None]), alpha * 255.0])
ys, xs = np.where(alpha > 0.5)
box = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
im = [Image.fromarray(box[..., i].astype(np.float32)) for i in range(4)]
wide = round(box.shape[1] * tall / box.shape[0])
small = np.dstack([np.asarray(c.resize((wide, tall), Image.BOX)) for c in im])
al = small[..., 3:4] / 255.0
col = np.where(al > 0.01, small[..., :3] / np.maximum(al, 0.01), 0)
hard = np.where(al > 0.5, 255, 0)
Image.fromarray(np.dstack([np.clip(col, 0, 255), hard]).astype(np.uint8), "RGBA").save(out)
print(out, (wide, tall))
