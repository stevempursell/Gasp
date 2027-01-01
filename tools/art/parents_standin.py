"""Stand-ins for Artimus and Gesta until they've been painted: two of the city's people in other clothes and with other hair.

Makes each one standing, their four steps, a portrait and a face for the cog. Run it from the playable-ship folder:

    uv run --no-project --with pillow,numpy,scipy python ../../tools/art/parents_standin.py <output folder>
"""
import sys
import numpy as np
from scipy import ndimage as nd
from PIL import Image

OUT = sys.argv[1]
# Which of the people, where the head ends, the turn of the clothes' hue with its strength and lightness, and the hair's hue, strength
# and lightness.
WHO = {
    "artimus": (1, .23, .50, .75, 1.00, .07, .45, .78),
    "gesta": (9, .24, .90, .95, .88, .06, .55, .80),
}


def hsv(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    v = a.max(-1)
    d = v - a.min(-1)
    s = np.where(v > 0, d / np.maximum(v, 1e-6), 0)
    q = np.maximum(d, 1e-6)
    h = np.where(v == r, ((g - b) / q) % 6, np.where(v == g, (b - r) / q + 2, (r - g) / q + 4)) / 6
    return np.where(d > 0, h, 0), s, v


def rgb(h, s, v):
    def f(n):
        k = (n + h * 6) % 6
        return v - v * s * np.clip(np.minimum(k, 4 - k), 0, 1)
    return np.stack([f(5), f(3), f(1)], -1)


def dress(im, row):
    """The same way the ferry's passengers were done (art/travellers/make_travellers.py). Skin is left alone."""
    _, chin, turn, cs, cv, hh, hs, hv = row
    a = np.asarray(im.convert("RGBA")).astype(float) / 255
    h, s, v = hsv(a[..., :3])
    y = np.linspace(0, 1, a.shape[0])[:, None] * np.ones(a.shape[1])
    head = y < chin
    skin = (h > .03) & (h < .10) & (s > .28) & (s < .62) & (v > .62)
    lab, k = nd.label(skin & ~head & (a[..., 3] > .5))
    size = nd.sum(np.ones_like(lab), lab, np.arange(k + 1))
    size[0] = 0
    skin &= head | ((size > 25) & (size < 1500))[lab]
    line = v < .20
    cloth = ~head & ~skin & ~line
    hair = head & ~skin & ~line & (v < .62) & (s > .08)
    h2 = np.where(cloth, (h + turn) % 1, np.where(hair, hh, h))
    s2 = np.where(cloth, s * cs, np.where(hair, hs, s))
    v2 = np.where(cloth, v * cv, np.where(hair, v * hv, v))
    out = np.dstack([rgb(h2, s2.clip(0, 1), v2.clip(0, 1)), a[..., 3]])
    return Image.fromarray((out * 255).round().clip(0, 255).astype(np.uint8))


sheet = Image.new("RGBA", (1700, 900), (104, 100, 108, 255))
for i, (name, row) in enumerate(WHO.items()):
    stand = dress(Image.open(f"pictures/city/person_{row[0]}.png"), row)
    steps = dress(Image.open(f"pictures/city/person_{row[0]}_walk.png"), row)
    stand.save(f"{OUT}/{name}_stand.png")
    steps.save(f"{OUT}/{name}_walk.png")
    half = stand.crop((0, 0, stand.width, int(stand.height * .46)))
    half = half.crop(half.getbbox())
    half.resize((half.width * 5, half.height * 5), Image.NEAREST).save(f"{OUT}/{name}.png")
    top = stand.crop((0, 0, stand.width, int(stand.height * .27)))
    mid = (top.getbbox()[0] + top.getbbox()[2]) // 2
    face = stand.crop((mid - 46, -2, mid + 46, 90)).resize((192, 192), Image.LANCZOS)
    face.save(f"{OUT}/{name}_face.png")
    sheet.alpha_composite(stand, (20 + i * 850, 20))
    sheet.alpha_composite(steps, (160 + i * 850, 20))
    p = Image.open(f"{OUT}/{name}.png")
    sheet.alpha_composite(p.resize((p.width * 480 // p.height, 480)), (20 + i * 850, 400))
    sheet.alpha_composite(face, (560 + i * 850, 420))
sheet.convert("RGB").save(f"{OUT}/sheet.png")
