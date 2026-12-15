"""Cuts the two moons out of art/sky/moons.png (painted on magenta) into the game's sky pictures."""
import numpy as np
import scipy.ndimage as nd
from PIL import Image

IN = "art/sky/moons.png"
OUT = "prototypes/playable-ship/pictures/sky/"


def cut(im):
    """Takes the flat magenta away, and keeps the soft glow round each moon as see-through light."""
    f = np.asarray(im.convert("RGB")).astype(float)
    m = np.clip((np.minimum(f[..., 0], f[..., 2]) - f[..., 1]) / 255, 0, 1)
    al = np.clip(1 - m * 1.15, 0, 1)
    # Only the moon itself, without the edge of the other one's glow.
    lab, n = nd.label(al > 0.05)
    big = 1 + np.argmax(nd.sum(al > 0.05, lab, range(1, n + 1)))
    al = al * (lab == big)
    rgb = np.where(al[..., None] > 0.02, (f - np.array([255, 0, 255]) * (1 - al[..., None])) / np.maximum(al[..., None], 0.02), 0).clip(0, 255)
    return Image.fromarray(np.dstack([rgb, al * 255]).astype(np.uint8))


im = Image.open(IN)
w, h = im.size
for name, box in [("moon-solid", (0, 0, w * 0.56, h * 0.75)), ("moon-seeker", (w * 0.54, h * 0.4, w, h))]:
    one = cut(im.crop(tuple(int(v) for v in box)))
    one = one.crop(one.getbbox())
    one.save(OUT + name + ".png")
    print(name, one.size)
