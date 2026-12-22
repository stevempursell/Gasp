"""Cuts Cinder's painting out of its magenta, and puts right by hand what the painting got wrong.
Usage: cut_cinder.py painting.png things_folder out.png      (things_folder has the game's own fire_ice.png)
Places are given in a picture 1400 across. Comes out at about 2.4 pixels to a unit."""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

SRC, THINGS, OUT = sys.argv[1:4]
WIDE = 3520
im = Image.open(SRC).convert("RGB")
s = im.width / 1400
box = lambda *v: tuple(round(k * s) for k in v)

# Fire ice is cloudy lumps that burn blue, never crystals: the game's own goes in the tubs and the bowl.
ice = Image.open(f"{THINGS}/fire_ice.png").convert("RGBA")
for x0, y0, x1, y1 in [(1014, 612, 1063, 636), (970, 648, 1041, 688), (1039, 650, 1109, 684)]:
    b = box(x0, y0, x1, y1)
    a = np.asarray(im.crop(b)).astype(int)
    blue = (a[..., 2] - a[..., 0] > 45) & (a[..., 2] > 95)
    lab, n = nd.label(nd.binary_closing(blue, iterations=5))
    size = nd.sum(blue, lab, np.arange(n + 1)); size[0] = 0
    lump = nd.binary_fill_holes(lab == size.argmax())
    ys, xs = np.nonzero(lump)
    rim = np.array([np.nonzero(lump[:, c])[0].max() if lump[:, c].any() else -1 for c in range(lump.shape[1])])
    left, right = xs.min(), xs.max()
    a[nd.binary_dilation(lump, iterations=7) & (np.arange(a.shape[0])[:, None] <= rim[None, :] + 2)] = (38, 29, 30)
    tub = Image.fromarray(a.astype(np.uint8))
    w = right - left + 10
    pile = ice.resize((w, round(w * ice.height / ice.width)), Image.LANCZOS)
    on = Image.new("RGBA", tub.size); foot = int(rim.max()) + round(pile.height * .12)
    lift = max(0, pile.height - foot)
    big = Image.new("RGBA", (tub.width, tub.height + lift)); big.alpha_composite(pile, (left - 5, foot + lift - pile.height))
    m = np.asarray(big).copy()
    rows = np.arange(m.shape[0])[:, None] - lift
    m[..., 3] = np.where((rows <= rim[None, :] + 1) & (rim[None, :] >= 0), m[..., 3], 0)
    im.paste(tub, b[:2])
    big = Image.fromarray(m); im.paste(big, (b[0], b[1] - lift), big)

d = ImageDraw.Draw(im)
back = np.median(np.asarray(im.crop(box(20, 200, 90, 380))).reshape(-1, 3), axis=0).astype(float)
d.rectangle(box(144, 803, 155.5, 900), fill=tuple(int(k) for k in back))          # a rope that hung from nothing
d.rectangle(box(57, 753, 72, 772), fill=tuple(int(k) for k in back))              # and a smear under the pier

# The furnace has no board of its own, so it gets a smaller copy of the smithy's.
board = im.crop(box(365.6, 495.4, 487.4, 539.2))
board = board.resize((round(board.width * .82), round(board.height * .82)), Image.LANCZOS)
at = box(675 - 50, 537 - 18); shade = Image.new("L", im.size)
ImageDraw.Draw(shade).rectangle((at[0] + 4, at[1] + 8, at[0] + board.width + 8, at[1] + board.height + 12), fill=120)
im.paste((14, 10, 12), (0, 0), shade.filter(ImageFilter.GaussianBlur(6)))
im.paste(board, at)

# Somebody's home in the tower.
a = np.asarray(im).astype(float)
yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
for x, y, rx, ry in [(616, 330, 8, 12), (682, 333, 13, 13), (745, 330, 8, 12), (616, 215, 6, 11), (744, 215, 6, 11)]:
    r = np.hypot((xx - x * s) / (rx * s), (yy - y * s) / (ry * s))
    k = np.clip((1.0 - r) / 0.12, 0, 1)[..., None] * (a.max(axis=2, keepdims=True) < 120)
    a = a * (1 - k) + k * (np.array([255, 176, 76]) * (1.08 - 0.35 * np.clip(r, 0, 1))[..., None]).clip(0, 255)

# The street was painted a little from above. Most of the bare planks in front are folded away, so it's nearly edge on.
y0, y1 = round(716 * s), round(731 * s)
keep = np.linspace(y0, y1, round((y1 - y0) * .3)).round().astype(int)
a = np.concatenate([a[:y0], a[keep], a[y1 + 1:round(925 * s)]])

# Out of the magenta.
im = Image.fromarray(a.round().astype(np.uint8))
im = im.resize((WIDE, round(WIDE * im.height / im.width)), Image.LANCZOS)
a = np.asarray(im).astype(float); H, W = a.shape[:2]
much = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]
q = np.clip((much / (min(back[0], back[2]) - back[1]) - 0.10) / 0.72, 0, 1)
lab, n = nd.label(q > 0.05)
strong = nd.maximum(q, lab, np.arange(n + 1)); big = nd.sum(q > 0.6, lab, np.arange(n + 1))
cut = (strong > 0.9) & (big > 40); cut[0] = False
q = np.where(cut[lab], q, 0)
alpha = 1 - q
rgb = np.where(alpha[..., None] > 0.02, (a - back * q[..., None]) / np.maximum(alpha[..., None], 0.02), 0).clip(0, 255)
near = nd.gaussian_filter((q > 0.5).astype(float), 3) > 0.02
pink = np.clip(np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1], 0, None)
flame = (rgb[..., 2] > rgb[..., 0] + 25)                    # the blue flames on the ice stay as they are
off = pink * np.where(flame, 0, np.where(near | (pink > 55), 0.95, 0.4))
rgb[..., 0] -= off * 0.8; rgb[..., 2] -= off
out = np.dstack([rgb.clip(0, 255), alpha * 255]).round().astype(np.uint8)
out[out[..., 3] < 6] = 0
solid, m = nd.label(out[..., 3] > 0)
size = nd.sum(out[..., 3] > 0, solid, np.arange(m + 1)); size[0] = 1e9
out[size[solid] < 60] = 0
out = Image.fromarray(out).convert("RGBa").resize((2400, round(2400 * H / W)), Image.LANCZOS).convert("RGBA")
out.save(OUT, optimize=True)
print(out.size, "back", back)
