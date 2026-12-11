# Stand-in "painted upstream" textures for the kit test, made with numpy: planks, hull planks with odd boards,
# canvas with stitched patches, and iron plate with rivets and rust. A hand-painted, Gemini-painted or CC0 texture
# with the same name replaces any of them with no other change.
#   python3 textures.py <out_dir>
import sys
import numpy as np
from PIL import Image, ImageFilter, ImageDraw

OUT = sys.argv[1]
S = 512


def save(a, name, blur=0.6):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(blur)).save("%s/%s.png" % (OUT, name))


def planks(name, colours, rows, seed, odd=0.0, odd_colours=()):
    rng = np.random.default_rng(seed)
    img = np.zeros((S, S, 3))
    ph = S // rows
    for r in range(rows):
        y0 = r * ph
        x = int(rng.integers(0, 160)) - 160
        while x < S:
            w = int(rng.integers(140, 300))
            src = odd_colours if (len(odd_colours) and rng.random() < odd) else colours
            col = np.array(src[rng.integers(0, len(src))]) * rng.uniform(0.88, 1.12)
            xs, xe = max(0, x), min(S, x + w)
            if xe > xs:
                img[y0:y0 + ph, xs:xe] = col
                for _ in range(16):   # brush streaks along the grain
                    sy = y0 + int(rng.integers(3, ph - 3)); sx = int(rng.integers(xs, xe)); ln = int(rng.integers(30, 150))
                    img[sy:sy + int(rng.integers(1, 4)), sx:min(xe, sx + ln)] *= rng.uniform(0.8, 1.22)
                img[y0:y0 + 4, xs:xe] *= 1.25            # a lit top edge
                img[y0 + ph - 6:y0 + ph, xs:xe] *= 0.4   # a dark seam
                img[y0:y0 + ph, xs:min(xe, xs + 5)] *= 0.45
                for nx in (xs + 14, xe - 16):
                    if 0 <= nx < S - 6:
                        for ny in (y0 + 12, y0 + ph - 20):
                            img[ny:ny + 7, nx:nx + 7] = (0.10, 0.08, 0.09)
            x += w
    save(img, name)


def hexc(h):
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]


WOOD = [hexc(h) for h in ("7c5238", "8a5c3c", "6b452f", "94663f", "734d38")]
HULL = [hexc(h) for h in ("6a4632", "7a5038", "5c3d2e", "84583a", "6e4a3a")]
ODD = [hexc(h) for h in ("5f6f5a", "6c6a72", "8c6f4a", "4f5f66")]   # the green, grey and pale boards in her patchwork
planks("planks", WOOD, 8, 7)
planks("hull", HULL, 6, 11, odd=0.22, odd_colours=ODD)

# Canvas: a warm weave with big stitched patches and seams.
rng = np.random.default_rng(5)
base = np.array(hexc("b9a27c"))
img = np.ones((S, S, 3)) * base
img *= (1 + 0.02 * rng.standard_normal((S, S, 1)))
yy, xx = np.mgrid[0:S, 0:S]
img *= (1 + 0.012 * np.sin(xx / 3.0)[..., None]) * (1 + 0.012 * np.sin(yy / 3.0)[..., None])
im = Image.fromarray((np.clip(img, 0, 1) * 255).astype("uint8"))
d = ImageDraw.Draw(im)
for k in range(7):
    w, h = int(rng.integers(70, 150)), int(rng.integers(60, 120))
    x, y = int(rng.integers(0, S - w)), int(rng.integers(0, S - h))
    col = [hexc(c) for c in ("8f8c6c", "a08a66", "7f7f78", "c4ac86")][k % 4]
    d.rectangle([x, y, x + w, y + h], fill=tuple(int(c * 255) for c in col))
    for sx in range(x, x + w, 14):   # stitches round the patch
        d.line([sx, y - 4, sx + 6, y + 4], fill=(70, 50, 40), width=3); d.line([sx, y + h - 4, sx + 6, y + h + 4], fill=(70, 50, 40), width=3)
    for sy in range(y, y + h, 14):
        d.line([x - 4, sy, x + 4, sy + 6], fill=(70, 50, 40), width=3); d.line([x + w - 4, sy, x + w + 4, sy + 6], fill=(70, 50, 40), width=3)
for x in (128, 384):
    d.line([x, 0, x, S], fill=(120, 100, 78), width=5)
im.filter(ImageFilter.GaussianBlur(0.8)).save(OUT + "/canvas.png")

# Iron: dark plate, rivets on a grid, rust blooms and runs under them.
rng = np.random.default_rng(9)
img = np.ones((S, S, 3)) * np.array(hexc("5a5560")) * (1 + 0.06 * rng.standard_normal((S, S, 1)))
rust = np.array(hexc("a8552a"))
for _ in range(26):
    cx, cy, r = rng.integers(0, S), rng.integers(0, S), rng.integers(14, 46)
    m = np.clip(1 - np.hypot(xx - cx, (yy - cy) * 0.6) / r, 0, 1)[..., None] * 0.8
    run = (np.abs(xx - cx) < r * 0.3) & (yy > cy) & (yy < cy + r * 3)
    img = img * (1 - m) + rust * m
    img[run] = img[run] * 0.6 + rust * 0.4
for gx in range(32, S, 64):
    for gy in range(32, S, 64):
        m = np.hypot(xx - gx, yy - gy)
        img[m < 8] = np.array(hexc("2c282e")); img[np.hypot(xx - gx + 2, yy - gy + 2) < 4] = np.array(hexc("8a8690"))
save(img, "iron", 0.8)
print("textures done")
