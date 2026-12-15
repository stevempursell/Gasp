"""Cuts the shut door and the forced door out of art/wreck/doors.png (Gemini, 2026-12-15) for the deep wrecks.

Run from the repo root: uv run --no-project --with pillow --with numpy python tools/cut_doors.py
"""
from PIL import Image
import numpy as np

im = Image.open("art/wreck/doors.png").convert("RGBA")
a = np.array(im).astype(int)
# The picture was painted on flat green, which comes out clear.
green = (a[:, :, 1] > 180) & (a[:, :, 0] < 120) & (a[:, :, 2] < 120)
a[green, 3] = 0
im = Image.fromarray(a.astype("uint8"))
sx, sy = im.width / 1621, im.height / 656


def crop(box):
    return im.crop(tuple(int(v * s) for v, s in zip(box, (sx, sy, sx, sy))))


for name, box in [("door_shut", (200, 85, 510, 612)), ("door_forced", (1180, 85, 1612, 612))]:
    part = crop(box)
    part = part.resize((part.width * 190 // part.height, 190), Image.LANCZOS)
    part.save("prototypes/playable-ship/pictures/parts/%s.png" % name)
    print(name, part.size)
