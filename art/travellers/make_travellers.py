"""The ferry's passengers: people from the city's streets in other clothes and with other hair. Usage: make_travellers.py pictures_folder [sheet.png]
Skin is left alone. Everything below the chin gets its colours turned round the wheel, and the hair gets a colour of its own."""
import sys
import numpy as np
from scipy import ndimage as nd
from PIL import Image
P = sys.argv[1]
# which walk, where the head ends, turn of the clothes' hue, their strength and lightness, the hair's hue, strength and lightness
WHO = [
    (0, .23, .58, 1.10, 1.05, .07, .75, .60),
    (4, .24, .42, .90, 1.05, .10, .25, 1.05),
    (9, .24, .78, 1.05, .95, .05, .85, .70),
    (12, .27, .47, .95, 1.10, .12, .75, 1.55),
    (17, .27, .50, .90, .72, .05, .70, .42),
    (7, .25, .30, 1.60, 1.00, .06, 1.6, 1.15),
    (13, .37, .52, 1.25, 1.05, .11, .85, 1.50),
    (1, .23, .28, .85, .95, .08, .30, .55),
]
def hsv(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]; v = a.max(-1); d = v - a.min(-1); s = np.where(v > 0, d / np.maximum(v, 1e-6), 0); q = np.maximum(d, 1e-6)
    h = np.where(v == r, ((g - b) / q) % 6, np.where(v == g, (b - r) / q + 2, (r - g) / q + 4)) / 6
    return np.where(d > 0, h, 0), s, v
def rgb(h, s, v):
    k = lambda n: (n + h * 6) % 6
    f = lambda n: v - v * s * np.clip(np.minimum(k(n), 4 - k(n)), 0, 1)
    return np.stack([f(5), f(3), f(1)], -1)
done = []
for i, (n, chin, turn, cs, cv, hh, hs, hv) in enumerate(WHO):
    im = Image.open(f"{P}/city/person_{n}_walk.png").convert("RGBA"); a = np.asarray(im).astype(float) / 255; h, s, v = hsv(a[..., :3])
    y = np.linspace(0, 1, a.shape[0])[:, None] * np.ones(a.shape[1]); head = y < chin
    skin = (h > .03) & (h < .10) & (s > .28) & (s < .62) & (v > .62)
    # Hands and bare arms are small patches. A big patch of the same colour is a pale shirt or a robe.
    lab, k = nd.label(skin & ~head & (a[..., 3] > .5)); size = nd.sum(np.ones_like(lab), lab, np.arange(k + 1)); size[0] = 0
    skin &= head | ((size > 25) & (size < {4: 420, 17: 420, 13: 330}.get(n, 1500)))[lab]
    line = v < .20
    cloth = ~head & ~skin & ~line; hair = head & ~skin & ~line & (v < (.95 if n == 17 else .62)) & (s > .08)
    if n == 7: cloth &= ~((h > .03) & (h < .11) & (s > .34))             # the crate and the boots stay brown
    if n == 13: cloth &= ~((s > .7) & (v > .6))                          # the toy windmill keeps its colours
    h2 = np.where(cloth, (h + turn) % 1, np.where(hair, hh, h)); s2 = np.where(cloth, s * cs, np.where(hair, np.clip(hs * .7, 0, 1), s)); v2 = np.where(cloth, v * cv, np.where(hair, v * hv, v))
    out = np.dstack([rgb(h2, s2.clip(0, 1), v2.clip(0, 1)), a[..., 3]]); o = Image.fromarray((out * 255).round().clip(0, 255).astype(np.uint8)); o.save(f"{P}/city/traveller_{i}_walk.png"); done.append(o)
if len(sys.argv) > 2:
    sh = Image.new("RGBA", (1740, 760), (104, 120, 168, 255))
    for i, o in enumerate(done): sh.alpha_composite(o.crop((0, 0, o.width // 2, o.height)), ((i % 4) * 430 + 10, (i // 4) * 375 + 10))
    sh.save(sys.argv[2])
