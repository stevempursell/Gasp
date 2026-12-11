"""Cuts the painted heat tanks out of their magenta and splits each in two: the whole tank (drawn first) and its
front (bands, frame, gauges and the glass's highlights, drawn over the heat liquid), so the liquid shows only
through the glass. Writes pictures/props/heat_tank_<ship>.png and heat_tank_<ship>_front.png, and prints the glass
box in picture pixels. Run from F:/Dev/gasp-fable:
  uv run --no-project --with pillow --with numpy --with scipy python art/heat_tanks/cut_tanks.py
"""
import numpy as np
from PIL import Image
from scipy import ndimage


def unpink(rgba):
    """Gemini's magenta bleeds into the outline: pink edge pixels next to the cut-out go, the rest turn outline-dark."""
    p = rgba.astype(int)
    r, g, b, al = p[..., 0], p[..., 1], p[..., 2], p[..., 3]
    pink = (al > 0) & (r > 100) & (b > 80) & (g < np.minimum(r, b) - 35)
    near = ndimage.binary_dilation(al == 0, iterations=2)
    p[..., 3] = np.where(pink & near, 0, p[..., 3])
    for c, v in zip(range(3), (46, 32, 44)):
        p[..., c] = np.where(pink & ~near, v, p[..., c])
    return p.astype("uint8")

OUT = "prototypes/playable-ship/pictures/props/"
# The glass body in each cut-out picture, by eye: x0, y0, x1, y1 of a capsule with round top and bottom.
GLASS = {"second_wind": (20, 30, 131, 206), "pneuma": (36, 50, 162, 238)}
# Only the Pneuma Horizon's: the Second Wind's tank is painted into her hull (second_wind_hull.py), and
# second_wind_raw.png was only its design.
for name, width in [("pneuma", 200)]:
    im = Image.open("art/heat_tanks/%s_raw.png" % name).convert("RGB")
    a = np.array(im).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    key = (r > 170) & (b > 170) & (g < 120)
    rgba = np.dstack([a, np.where(key, 0, 255)]).astype("uint8")
    pic = Image.fromarray(rgba, "RGBA")
    pic = pic.crop(pic.getbbox())
    h = round(pic.height * width / pic.width)
    pic = pic.resize((width, h), Image.LANCZOS)
    p = np.array(pic).astype(int)
    p[..., 3] = np.where(p[..., 3] > 128, 255, 0)
    p = unpink(p).astype(int)
    # Glass: inside the capsule, and dark and grey rather than brass, steel or a highlight.
    R, G, B = p[..., 0], p[..., 1], p[..., 2]
    mx, mn = np.maximum(np.maximum(R, G), B), np.minimum(np.minimum(R, G), B)
    x0, y0, x1, y1 = GLASS[name]
    yy, xx = np.mgrid[0:h, 0:width]
    rad = (x1 - x0) / 2.0
    cx = (x0 + x1) / 2.0
    cy = np.clip(yy, y0 + rad, y1 - rad)
    inside = (xx - cx) ** 2 + (yy - cy) ** 2 <= rad * rad
    glass = inside & (p[..., 3] > 0) & (mx < 130) & (mx - mn < 50) & (R - B < 22)
    glass = ndimage.binary_opening(glass, iterations=1) | (glass & ndimage.binary_erosion(inside, iterations=3))
    front = p.copy()
    front[..., 3] = np.where(glass, 0, front[..., 3])
    Image.fromarray(p.astype("uint8")).save(OUT + "heat_tank_%s.png" % name)
    Image.fromarray(front.astype("uint8")).save(OUT + "heat_tank_%s_front.png" % name)
    ys, xs = np.nonzero(glass)
    print(name, "size", (width, h), "glass box", (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    show = p.copy(); show[glass] = [255, 120, 0, 255]
    Image.fromarray(show.astype("uint8")).resize((width * 2, h * 2), Image.NEAREST).save("C:/Users/Steve/AppData/Local/Temp/claude/s/145429566498/glass_%s.png" % name)
