"""Cuts the things for under the fire off their sheets. art/below/weight.png -> the sinking weight's drum
(pictures/parts/sinker.png) and the weight (pictures/props/sinker_bob.png). art/below/fire_ice.png -> a heap of fire ice
(pictures/things/fire_ice.png) and three single lumps (fire_ice_1.png to _3).
Usage: cut_below.py weight.png fire_ice.png pictures_folder"""
import sys
from PIL import Image, ImageDraw, ImageOps
import numpy as np

src, ice, out = sys.argv[1], sys.argv[2], sys.argv[3]
sheet = np.array(Image.open(src).convert("RGBA")).astype(float)


def cut(box, name, tall):
    x0, y0, x1, y1 = box
    a = sheet[y0:y1, x0:x1].copy()
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = np.clip((np.minimum(r, b) - g - 60.0) / 80.0, 0.0, 1.0)
    a[..., 3] = 255.0 * (1.0 - m)
    spill = np.clip(np.minimum(r, b) - g, 0, None) * (m > 0.0)
    a[..., 0] -= spill * 0.7
    a[..., 2] -= spill * 0.7
    a = np.clip(a, 0, 255)
    ys, xs = np.where(a[..., 3] > 60)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = a.shape[:2]
    img = Image.fromarray(a.astype(np.uint8)).resize((int(round(w * tall / h)), tall), Image.LANCZOS)
    img.save("%s/%s.png" % (out, name))
    print(name, img.size)


cut((20, 60, 990, 980), "parts/sinker", 128)
cut((1060, 80, 2040, 980), "props/sinker_bob", 150)      # From the ring down: the game draws the chain.


def cut_white(box, name, tall):
    """The fire ice came on white: everything pale that joins on to the edge goes, and what's inside the outline stays."""
    im = Image.open(ice).convert("RGB").crop(box)
    a = np.array(im).astype(int)
    pale = Image.fromarray(((a.min(axis=2) > 225) * 255).astype(np.uint8))
    pale = ImageOps.expand(pale, 1, 255)
    ImageDraw.floodfill(pale, (0, 0), 128)
    keep = np.array(pale)[1:-1, 1:-1] != 128
    out_ = np.dstack([a, keep * 255]).astype(np.uint8)
    ys, xs = np.where(keep)
    img = Image.fromarray(out_[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    img = img.convert("RGBa").resize((int(round(img.width * tall / img.height)), tall), Image.LANCZOS).convert("RGBA")
    img.save("%s/%s.png" % (out, name))
    print(name, img.size)


cut_white((0, 500, 980, 1220), "things/fire_ice", 150)
cut_white((1030, 340, 1560, 1200), "things/fire_ice_1", 96)
cut_white((1630, 400, 2150, 1200), "things/fire_ice_2", 96)
cut_white((2230, 440, 2752, 1220), "things/fire_ice_3", 96)
