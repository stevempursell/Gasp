"""Cuts a ship's front layer out of its painting: the near rail, the hull's outside and the near rigging ropes,
which must be drawn over whatever stands on deck.
Usage: front_layer.py ship painting.png gemini_front_fitted.png out.png   (ship: first_gasp | second_wind)"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ship, paint_path, guide_path, out_path = sys.argv[1:5]
paint = Image.open(paint_path).convert("RGBA")
guide = Image.open(guide_path).convert("RGBA").resize(paint.size)
W, H = paint.size
# Regions are given in the coordinates of the 1932-wide preview of the 2K repaint, then mapped to the painting.
MAP = {"first_gasp": (0.5096, 0.0, 0.4933, -8.0), "second_wind": (0.731, 8.0, 0.726, -16.0)}[ship]
def m(p): return (p[0] * MAP[0] + MAP[1], p[1] * MAP[2] + MAP[3])
region = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(region)
if ship == "second_wind":
    d.rectangle([0, m((0, 1305))[1], m((330, 0))[0], H], fill=255)
    d.rectangle([m((330, 0))[0], m((0, 1324))[1], W, H], fill=255)
    ropes = [((650, 790), (825, 1440)), ((1460, 780), (1215, 1425))]
else:
    rim = [(60, 1290), (110, 1350), (450, 1415), (800, 1438), (1250, 1424), (1600, 1370), (1850, 1295)]
    d.polygon([m(p) for p in rim] + [(W, H), (0, H)], fill=255)
    # The coiled line hangs on the outside of the bow, so the hull there stays behind it.
    d.rectangle([m((1640, 0))[0], 0, W, H], fill=0)
    ropes = [((670, 780), (840, 1420)), ((1470, 770), (1225, 1410))]
for a, b in ropes:
    d.line([m(a), m(b)], fill=255, width=9)
# The balloon goes in front too, so the burner's flame rises up behind its lower edge and reads as inside it.
bag = Image.new("L", (W, H), 0)
ImageDraw.Draw(bag).rectangle([0, 0, W, m((0, {"first_gasp": 798, "second_wind": 832}[ship]))[1]], fill=255)
keep = np.asarray(guide)[..., 3] > 40
keep = np.asarray(Image.fromarray((keep * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) > 0
a = np.asarray(paint).copy()
# A separate clean balloon can be given, when the painting has things hung behind the balloon's edge.
clean = np.asarray(Image.open(sys.argv[5]).convert("RGBA")) if len(sys.argv) > 5 else a
bagm = np.asarray(bag) > 0
a[bagm] = clean[bagm]
a[..., 3] = np.where((keep & (np.asarray(region) > 0)) | (np.asarray(bag) > 0), a[..., 3], 0)
Image.fromarray(a).save(out_path)
print(out_path, (a[..., 3] > 0).sum(), "pixels kept")
