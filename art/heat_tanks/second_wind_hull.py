"""Puts the repainted glass heat tank (sw_hull_out.png, Gemini's repaint of sw_hull_in.png) into the Second Wind's
hull picture in place of her iron stove, and writes the tank's front (everything but the glass) as
pictures/props/heat_tank_second_wind_front.png, which ship.gd draws over the heat liquid.
Run from F:/Dev/gasp-fable (once: it changes second_wind.png):
  uv run --no-project --with pillow --with numpy --with scipy python art/heat_tanks/second_wind_hull.py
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

HULL = "prototypes/playable-ship/pictures/second_wind.png"
X = lambda x: int(round((x + 358.4) * 2))
Y = lambda y: int(round((y + 492.1) * 2))
CROP = (X(-95), Y(-225), X(85), Y(15))
PASTE = (80, 120, 300, 448)          # the part of the crop that changed, in crop pixels
GLASS = (96, 146, 274, 420)          # the glass capsule, in crop pixels
hull = Image.open(HULL).convert("RGBA")
new = Image.open("art/heat_tanks/sw_hull_out.png").convert("RGB").resize((CROP[2] - CROP[0], CROP[3] - CROP[1]), Image.LANCZOS)
a = np.array(new).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
key = (r > 170) & (b > 170) & (g < 120)
rgba = unpink(np.dstack([a, np.where(key, 0, 255)]).astype("uint8"))
old = np.array(hull.crop(CROP))
x0, y0, x1, y1 = PASTE
old[y0:y1, x0:x1] = rgba[y0:y1, x0:x1]
hull.paste(Image.fromarray(old), CROP[:2])
hull.save(HULL)
# The glass: inside the capsule, dark and grey.
p = old.astype(int)
h, w = p.shape[:2]
R, G, B = p[..., 0], p[..., 1], p[..., 2]
mx, mn = np.maximum(np.maximum(R, G), B), np.minimum(np.minimum(R, G), B)
gx0, gy0, gx1, gy1 = GLASS
yy, xx = np.mgrid[0:h, 0:w]
rad = (gx1 - gx0) / 2.0
cy = np.clip(yy, gy0 + rad * 0.8, gy1 - rad * 0.5)
inside = ((xx - (gx0 + gx1) / 2.0) / rad) ** 2 + ((yy - cy) / (rad * 0.8)) ** 2 <= 1.0
glass = inside & (p[..., 3] > 0) & (mx < 130) & (mx - mn < 50) & (R - B < 22)
glass = ndimage.binary_opening(glass, iterations=1) | (glass & ndimage.binary_erosion(inside, iterations=3))
front = p.copy()
front[..., 3] = np.where(glass, 0, front[..., 3])
# Only the tank itself is front; everything outside the pasted box is left to the hull picture.
front[..., 3][:y0, :] = 0; front[..., 3][y1:, :] = 0; front[..., 3][:, :x0] = 0; front[..., 3][:, x1:] = 0
Image.fromarray(front.astype("uint8")).crop((x0, y0, x1, y1)).save("prototypes/playable-ship/pictures/props/heat_tank_second_wind_front.png")
ys, xs = np.nonzero(glass)
u = lambda px, o: px / 2.0 + o
print("front at", (u(CROP[0] + x0, -358.4), u(CROP[1] + y0, -492.1), (x1 - x0) / 2.0, (y1 - y0) / 2.0))
print("glass", (u(CROP[0] + xs.min(), -358.4), u(CROP[1] + ys.min(), -492.1), (xs.max() + 1 - xs.min()) / 2.0, (ys.max() + 1 - ys.min()) / 2.0))
show = p.copy(); show[glass] = [255, 120, 0, 255]
bg = Image.new("RGBA", (w, h), (60, 80, 110, 255)); bg.alpha_composite(Image.fromarray(show.astype("uint8")))
bg.save("C:/Users/Steve/AppData/Local/Temp/claude/s/145429566498/sw_glass.png")
