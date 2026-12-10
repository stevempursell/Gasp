"""Cuts the two props: plans-v1.png -> pictures/props/plans_crate.png, coin-v1.png -> pictures/hud/coin.png.
Hard magenta key, magenta holes inside the object filled with dark iron, 1 px erosion, magenta fringe pulled to the
neighbouring colour, then scaled: the crate body to crate.png's 160 px width (the plan rolls add height above it),
the coin to 44 x 44 like the other small HUD icons (Lanczos, as the HUD pieces were cut)."""
import numpy as np
from PIL import Image
from scipy import ndimage
PIC = "../../../prototypes/playable-ship/pictures/"

def key(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mag = (r - g > 60) & (b - g > 60)
    lab, n = ndimage.label(~mag)
    sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    obj = lab == 1 + int(np.argmax(sizes))
    solid = ndimage.binary_fill_holes(obj)
    holes = solid & ~obj
    a[holes] = (62, 58, 60)                                   # rivet holes Gemini left magenta: dark iron
    a[solid & ((a[..., 0] - a[..., 1]) > 35) & ((a[..., 2] - a[..., 1]) > 35)] = (62, 58, 60)   # and magenta-tinted rivets
    solid = ndimage.binary_erosion(solid, iterations=1)
    # pull a 2 px rim of magenta-tinted colour back towards neutral
    rim = solid & ~ndimage.binary_erosion(solid, iterations=2)
    tint = rim & (a[..., 0] - a[..., 1] > 25) & (a[..., 2] - a[..., 1] > 25)
    a[tint, 0] = np.minimum(a[tint, 0], a[tint, 1] + 20); a[tint, 2] = np.minimum(a[tint, 2], a[tint, 1] + 10)
    a[~solid] = (40, 30, 26)                                  # no magenta left under the clear pixels to bleed in when scaled
    rgba = np.dstack([a, solid * 255]).astype(np.uint8)
    return Image.fromarray(rgba)

def tidy(img):
    """After scaling: drop near-clear specks and pull any magenta tint out of soft edge pixels."""
    a = np.asarray(img).astype(int).copy()
    a[a[..., 3] < 40] = 0
    t = (a[..., 3] > 0) & (a[..., 0] - a[..., 1] > 30) & (a[..., 2] - a[..., 1] > 30)
    a[t, 0] = np.minimum(a[t, 0], a[t, 1] + 20); a[t, 2] = np.minimum(a[t, 2], a[t, 1] + 10)
    return Image.fromarray(a.astype(np.uint8))

im = key("plans-v1.png")
x0, y0, x1, y1 = im.getbbox()
print("plans bbox", (x0, y0, x1, y1))
body_w = x1 - x0                     # the crate body is the widest part
s = 160 / body_w
p = im.crop((x0, y0, x1, y1)).resize((160, round((y1 - y0) * s)), Image.LANCZOS)
p = tidy(p); p.save(PIC + "props/plans_crate.png"); print("plans_crate", p.size)

im = key("coin-v1.png")
c = im.crop(im.getbbox()).resize((44, 44), Image.LANCZOS)
c = tidy(c); c.save(PIC + "hud/coin.png"); print("coin", c.size)
