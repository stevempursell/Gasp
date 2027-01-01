"""A stand-in for Grandma Nora until she's been painted: one of the city's people in the clothes from Nora's portrait.

    uv run --no-project --with pillow,numpy,scipy python ../../tools/art/nora_standin.py <output folder>
"""
import sys
import numpy as np
from PIL import Image
OUT = sys.argv[1]


def hsv(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    v = a.max(-1)
    d = v - a.min(-1)
    q = np.maximum(d, 1e-6)
    h = np.where(v == r, ((g - b) / q) % 6, np.where(v == g, (b - r) / q + 2, (r - g) / q + 4)) / 6
    return np.where(d > 0, h, 0), np.where(v > 0, d / np.maximum(v, 1e-6), 0), v


def rgb(h, s, v):
    def f(n):
        k = (n + h * 6) % 6
        return v - v * s * np.clip(np.minimum(k, 4 - k), 0, 1)
    return np.stack([f(5), f(3), f(1)], -1)


def dress(im):
    a = np.asarray(im.convert("RGBA")).astype(float) / 255
    h, s, v = hsv(a[..., :3])
    y = np.linspace(0, 1, a.shape[0])[:, None] * np.ones(a.shape[1])
    line = v < .20
    skin = (h > .03) & (h < .10) & (s > .25) & (s < .60) & (v > .72)
    body = (y > .25) & (y < .945) & ~line & ~skin
    shawl = body & (s > .62) & (y < .52)
    cloth = body & ~shawl
    h2 = np.where(shawl, .075, np.where(cloth, .60, h))
    s2 = np.where(shawl, s * .55, np.where(cloth, .62, s))
    v2 = np.where(shawl, v * .88, np.where(cloth, v * .88, v))
    out = np.dstack([rgb(h2, s2.clip(0, 1), v2.clip(0, 1)), a[..., 3]])
    return Image.fromarray((out * 255).round().clip(0, 255).astype(np.uint8))


# Bess's basket comes and goes in her steps, so Nora is made from the two without it.
steps = dress(Image.open("pictures/city/person_4_walk.png"))
wide = steps.width // 4
bare = [steps.crop((wide * i, 0, wide * (i + 1), steps.height)) for i in (1, 3)]
out = Image.new("RGBA", steps.size)
for i in range(4):
    out.paste(bare[i % 2], (wide * i, 0))
out.save(f"{OUT}/nora_walk.png")
bare[0].crop(bare[0].getbbox()).save(f"{OUT}/nora_stand.png")
