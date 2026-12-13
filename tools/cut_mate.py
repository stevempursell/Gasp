"""Cuts the little robot's four moods out of its painted sheet. Usage: cut_mate.py sheet.png out_folder"""
import sys
from PIL import Image
sheet = Image.open(sys.argv[1]).convert("RGB"); out = sys.argv[2]
half = sheet.width // 2
cells = []
for k in range(4):
    im = sheet.crop((half * (k % 2), half * (k // 2), half * (k % 2 + 1), half * (k // 2 + 1))).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, _ = px[x, y]
            m = min(r, b) - g                       # how magenta it is
            if m > 120: px[x, y] = (0, 0, 0, 0)
            elif m > 40 and r > 90 and b > 90: px[x, y] = (min(r, g + 30), g, min(b, g + 30), 255 - int((m - 40) * 2.2))
    cells.append(im)
box = cells[0].getbbox()
for c in cells[1:]:
    b = c.getbbox(); box = (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
print("boxes", [c.getbbox() for c in cells])
for name, c in zip(["calm", "blink", "happy", "alarm"], cells):
    c = c.crop(box); w = 132
    c.resize((w, round(c.height * w / c.width)), Image.LANCZOS).save(f"{out}/{name}.png")
