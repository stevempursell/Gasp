"""Cut the new ship out: key the magenta, and clear the clouds under the hull with a hand-made outline."""
import sys
import numpy as np
from PIL import Image, ImageDraw
src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGB")
a = np.asarray(im).astype(np.float32)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
m = np.minimum(r, b) - g
alpha = 1.0 - np.clip((m - 8.0) / 45.0, 0.0, 1.0)
# Below this line, only what's inside the hull's outline is kept (points are in the 2576-wide preview's pixels).
K = im.width / 2576.0
hull = [(520,1030),(520,1230),(625,1230),(640,1200),(770,1260),(775,1300),(880,1320),(890,1375),(1000,1345),(1040,1300),
        (1180,1300),(1500,1310),(1560,1300),(1600,1345),(1640,1340),(1760,1290),(1990,1265),(2075,1225),(2140,1215),
        (2150,1100),(2190,1030)]
mask = Image.new("L", im.size, 0)
d = ImageDraw.Draw(mask)
d.rectangle([0, 0, im.width, int(1030 * K)], fill=255)
d.polygon([(x * K, y * K) for x, y in hull], fill=255)
alpha *= np.asarray(mask).astype(np.float32) / 255.0
spill = np.clip(m, 0, None) * (alpha < 1.0)
rgba = np.dstack([np.clip(r - spill * 0.6, 0, 255), g, np.clip(b - spill * 0.8, 0, 255), alpha * 255]).astype(np.uint8)
Image.fromarray(rgba, "RGBA").save(out)
Image.fromarray(rgba, "RGBA").resize((im.width // 2, im.height // 2)).save(out.replace(".png", "-half.png"))
