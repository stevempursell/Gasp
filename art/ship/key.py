"""Key the magenta out of a painted picture. Usage: key.py IN OUT"""
import sys
import numpy as np
from PIL import Image
im = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(np.float32)
r, g, b = im[..., 0], im[..., 1], im[..., 2]
m = np.minimum(r, b) - g                       # how magenta a pixel is
alpha = 1.0 - np.clip((m - 8.0) / 45.0, 0.0, 1.0)
# Take the magenta cast out of the edge pixels that stay.
spill = np.clip(m, 0.0, None) * (alpha < 1.0)
r2 = np.clip(r - spill * 0.6, 0, 255); b2 = np.clip(b - spill * 0.8, 0, 255)
out = np.dstack([r2, g, b2, alpha * 255.0]).astype(np.uint8)
Image.fromarray(out, "RGBA").save(sys.argv[2])
print("kept", float((alpha > 0.5).mean()))
