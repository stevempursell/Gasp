"""Stands the game's own people in front of a picture at the size it'll be in the game. LOOK at the sheet before the picture goes in.
A grown person is 60 units tall and a door is 66 to 78 (docs/agents/art.md, "The scale").

Usage: scale_sheet.py picture.png WIDTH_IN_UNITS FLOOR out.jpg [left right]
  FLOOR is how far down the picture people stand, from 0 to 1. left and right pick a stretch of it, in units from its left edge."""
import sys
from PIL import Image, ImageDraw

pic, wide, floor, out = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), sys.argv[4]
im = Image.open(pic).convert("RGBA")
x0, x1 = (float(sys.argv[5]), float(sys.argv[6])) if len(sys.argv) > 6 else (0.0, wide)
Z = min(4.0, 2000 / (x1 - x0))                       # sheet pixels to a unit
k = im.width / wide
foot = floor * im.height / k
top, low = foot - 300, foot + 50
cut = im.crop([round(v * k) for v in (x0, top, x1, low)]).resize((round((x1 - x0) * Z), round((low - top) * Z)), Image.LANCZOS)
sheet = Image.new("RGBA", cut.size, (95, 75, 105, 255)); sheet.alpha_composite(cut)
d = ImageDraw.Draw(sheet)
y = (foot - top) * Z
folk = "F:/Dev/gasp-modular/prototypes/playable-ship/pictures/city/person_%d.png"
for i, who in enumerate([0, 2, 12, 3, 1, 7, 8] * 9):
    p = Image.open(folk % who).convert("RGBA"); s = 0.178 * Z
    p = p.resize((round(p.width * s), round(p.height * s)), Image.LANCZOS)
    at = round((30 + i * 110) * Z)
    if at + p.width > sheet.width:
        break
    sheet.alpha_composite(p, (at, round(y) - p.height))
for up, colour in [(60, (255, 235, 90, 255)), (70, (120, 255, 160, 255))]:   # a person, and a door
    d.line([0, y - up * Z, sheet.width, y - up * Z], fill=colour, width=1)
sheet.convert("RGB").save(out)
