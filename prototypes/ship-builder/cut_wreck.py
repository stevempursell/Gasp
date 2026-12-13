# Cuts the painted sheet of wreckage (source/wreck1.png) into pieces at the rooms' scale, for the game's wrecks.
#   uv run --no-project --with pillow --with numpy --with scipy python cut_wreck.py
import os
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = HERE + "/../playable-ship/pictures/parts/"
code = open(HERE + "/cut_parts.py", encoding="utf-8").read()
exec(code[code.index("def key("):code.index("def part(")])       # the same cutting as the ship's own parts

sheet = Image.open(HERE + "/source/wreck1.png").convert("RGB"); K = sheet.width / 1024


def crop(box):
    im = key(sheet.crop([round(v * K) for v in box])); return im.crop(im.getbbox())


def hole(box, name, w):
    """Only the dark hole and its splinters: the planks round it are the hull's own."""
    im = crop(box); a = np.array(im); solid = a[..., 3] > 0
    dark = solid & (a[..., :3].max(2) < 62)
    lab, n = ndimage.label(ndimage.binary_closing(dark, iterations=round(3 * K)))
    size = ndimage.sum(dark, lab, range(1, n + 1)); hole = ndimage.binary_fill_holes(lab == 1 + int(np.argmax(size)))
    keep = np.array(Image.fromarray((hole * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(7 * K))) > 24
    a[..., 3] = np.where(keep & solid, 255, 0); im = Image.fromarray(a, "RGBA"); im = im.crop(im.getbbox())
    shrink(im, w, round(im.height * w / im.width)).save(OUT + name + ".png")


hole((10, 20, 462, 325), "hole_wide", 170)
hole((480, 10, 730, 335), "hole_tall", 92)
hole((760, 30, 1010, 315), "hole_boards", 104)
for name, box, h in [("wreck_mast", (15, 345, 245, 995), 330), ("wreck_balloon", (260, 360, 695, 668), 190), ("wreck_rail", (700, 468, 1015, 570), 66),
        ("wreck_ropes", (285, 685, 490, 1012), 150), ("wreck_propeller", (525, 740, 762, 972), 130), ("wreck_cloth", (818, 700, 968, 998), 130)]:
    im = crop(box); shrink(im, round(im.width * h / im.height), h).save(OUT + name + ".png")
