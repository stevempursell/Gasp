"""Draws the two layout templates on flat magenta, four boxes in a 2 x 2 grid:
template.png       room sheets: each box is a room's interior (the back wall, floor line at the bottom edge)
template_frame.png the empty-slot sheet: each box is a whole slot, with side walls, doorways, ceiling hatch, floor beam
"""
from PIL import Image, ImageDraw
from layout import *

im = Image.new("RGB", (SW, SH), (255, 0, 255)); d = ImageDraw.Draw(im)
bx, bw, bh = boxes(IW / IH)
for x, y in bx:
    # a flat blockout of the back wall, square to the viewer: horizontal planks edge to edge, upright ribs, floor line
    for i, py in enumerate(range(y, y + bh, 44)):
        d.rectangle((x, py, x + bw - 1, min(py + 43, y + bh - 1)), fill=(84, 70, 60) if i % 2 else (76, 63, 54))
        d.line((x, py, x + bw - 1, py), fill=(46, 38, 33), width=3)
    for rx in (0.0, 0.5, 1.0):
        cx = x + round(rx * (bw - 44))
        d.rectangle((cx, y, cx + 43, y + bh - 1), fill=(64, 54, 48)); d.line((cx, y, cx, y + bh), fill=(40, 34, 30), width=3)
    d.rectangle((x, y + bh - 14, x + bw - 1, y + bh - 1), fill=(40, 34, 30))     # floor line
im.save("template.png"); print("template.png boxes", bx, bw, bh)

im = Image.new("RGB", (SW, SH), (255, 0, 255)); d = ImageDraw.Draw(im)
bx, bw, bh = boxes(PW / PH)
s = bw / PW
for x, y in bx:
    R = lambda x0, y0, x1, y1, c: d.rectangle((x + round(x0 * s), y + round(y0 * s), x + round(x1 * s) - 1, y + round(y1 * s) - 1), fill=c)
    R(0, 0, PW, PH, (72, 66, 62))
    for i, py in enumerate(range(0, PH, 10)):                # flat plank blockout of the bare back wall
        R(0, py, PW, py + 10, (84, 70, 60) if i % 2 else (76, 63, 54)); R(0, py, PW, py + 1, (46, 38, 33))
    for rx in (60, 150):                                      # two upright ribs
        R(rx, 0, rx + 10, PH, (64, 54, 48))
    R(0, 0, WALL, PH, (130, 120, 110)); R(PW - WALL, 0, PW, PH, (130, 120, 110))
    R(0, 0, PW, CEIL, (130, 120, 110)); R(0, FLOOR, PW, PH, (130, 120, 110))
    for o in openings().values(): R(*o, (12, 12, 12))
im.save("template_frame.png"); print("template_frame.png boxes", bx, bw, bh)
