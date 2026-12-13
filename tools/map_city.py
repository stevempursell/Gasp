"""Works out from the city's painting where its windows, glowing pipes and engine flames are, for effects/city.gdshader.
Usage: map_city.py city.png out_folder. Writes two half-size maps:
  map_a: red is which window this is (0 for none, spread a little past its edge), green how much of its light falls here,
         blue how far along a pipe, going round every 255.
  map_b: red is pipe, green how far below the nozzle a flame pixel is, blue is the crystal."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from skimage.graph import MCP_Geometric

im = Image.open(sys.argv[1]).convert("RGBA"); out = sys.argv[2]
W, H = im.width // 2, im.height // 2
a = np.asarray(im.resize((W, H), Image.BOX)).astype(int)
r, g, b, al = (a[..., k] for k in range(4))
yy, xx = np.mgrid[0:H, 0:W]
def box(x0, y0, x1, y1): return (xx >= x0 // 2) & (xx < x1 // 2) & (yy >= y0 // 2) & (yy < y1 // 2)

# Windows: warm yellow panes. Closing joins the panes of one window over its bars.
warm = (r > 205) & (g > 150) & (b < 205) & (r - b > 55) & (g - b > 22) & (r - g < 85) & (al > 200)
warm &= ~box(1500, 980, 2110, 1520) & ~box(0, 1600, 4096, 2286) & ~box(1800, 0, 2360, 740) & (yy < 1180 // 2)
warm &= ~box(3270, 1180, 3400, 1330) & ~box(2820, 1230, 3300, 1500)
# Drones, antenna lights and a glint on a dome aren't windows.
for x, y in [(643, 153), (806, 272), (1096, 400), (3186, 349), (3668, 410), (3780, 603), (1350, 558), (1830, 60), (3800, 225)]:
    warm &= ~box(x - 60, y - 60, x + 60, y + 60)
joined = nd.binary_closing(warm, np.ones((7, 7)))
lab, n = nd.label(joined)
keep = np.zeros_like(lab); count = 0
for i, s in enumerate(nd.find_objects(lab)):
    h, w = s[0].stop - s[0].start, s[1].stop - s[1].start
    area = (lab[s] == i + 1).sum()
    if 8 <= h <= 60 and 4 <= w <= 34 and area > 0.45 * h * w and area > 50:
        count += 1
        keep[s][lab[s] == i + 1] = 1 + (count * 37) % 254
far, (iy, ix) = nd.distance_transform_edt(keep == 0, return_indices=True)
ids = np.where(far < 13, keep[iy, ix], 0)
light = np.where(keep > 0, 255, np.clip(150 * (1 - far / 13.0), 0, 150))
light[(keep > 0) & ~warm] = 200

# Pipes with something glowing in them, and the red ones that bring the heat up to the tanks.
teal = (g > 165) & (b > 130) & (g - r > 70) & ~box(1800, 0, 2340, 740) & ~box(3340, 1290, 3620, 1500) & ~box(1880, 740, 2100, 820) & (al > 200)
hot = (r > 105) & (r < 205) & (r - g > 55) & (r - b > 60) & (g < 110) & box(1620, 1280, 2070, 1510) & ~box(1728, 1240, 1866, 1440) & ~box(1880, 1240, 2014, 1440)
pipe = nd.binary_closing(teal, np.ones((5, 5))) | nd.binary_opening(hot, np.ones((3, 3)))
lab, n = nd.label(nd.binary_dilation(pipe, iterations=3))
along = np.zeros((H, W)); good = np.zeros((H, W), bool)
for i, s in enumerate(nd.find_objects(lab)):
    here = lab == i + 1
    if here.sum() < 260: continue
    ys, xs = np.nonzero(here)
    start = np.argmin(np.hypot(xs - 900, ys - 760 * (1 if ys.mean() > 560 else 0.9)))
    if box(1620, 1280, 2070, 1510)[ys[0], xs[0]]: start = np.argmin(xs + ys * 0.2)
    cost, _ = MCP_Geometric(np.where(here, 1.0, np.inf)).find_costs([(ys[start], xs[start])])
    along[here] = np.where(np.isfinite(cost[here]), cost[here], 0); good |= here
soft = np.clip(nd.gaussian_filter((pipe & good).astype(float), 1.0) * 255 * 1.15, 0, 255)

# Engine flames: how far below its own nozzle each one is, with room round it to sway and stretch into.
flame = (r > 225) & (g > 70) & (al > 120) & (r >= b) & box(700, 1725, 3560, 2110) & ~box(1640, 1725, 2560, 2286)
flame = nd.binary_opening(flame, np.ones((3, 3)))
lab, n = nd.label(nd.binary_dilation(flame, iterations=2))
depth = np.zeros((H, W))
for i, s in enumerate(nd.find_objects(lab)):
    if (lab[s] == i + 1).sum() < 900: continue
    x0, x1, top, foot = s[1].start - 12, s[1].stop + 12, s[0].start, min(H, s[0].stop + 34)
    area = (xx >= x0) & (xx < x1) & (yy >= top) & (yy < foot) & ((lab == i + 1) | (al < 90))
    depth[area] = np.clip(yy[area] - top + 1, 1, 255)

gem = ((b > 185) & (g > 130) & (b >= r) & (al > 200) & box(1930, 130, 2180, 670)).astype(float)
gem = np.clip(nd.gaussian_filter(gem, 1.2) * 255, 0, 255)
Image.fromarray(np.dstack([ids, light, along % 255]).astype(np.uint8)).save(f"{out}/map_a.png")
Image.fromarray(np.dstack([soft, depth, gem]).astype(np.uint8)).save(f"{out}/map_b.png")
print("windows", count, "flame px", (depth > 0).sum(), "pipe px", (soft > 60).sum())
