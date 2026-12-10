"""Checks every room piece: 220 x 200, fully opaque, the doorways and hatch dark and in place, and the slot frame
(side walls, ceiling beam, floor beam) identical to empty.png, so pieces line up in any order. Prints one line per
problem and a summary; exit code 1 if anything is wrong."""
import os, sys
import numpy as np
from PIL import Image
from layout import *
from cut_rooms import frame_mask, OUT

empty = np.asarray(Image.open(os.path.join(OUT, "empty.png")).convert("RGBA")).astype(int)
m = frame_mask()
bad = 0; n = 0
names = ["empty"] + [f"{r}_{c}{s}" for r in ROOMS for c in CLASSES for s in ("", "_damaged")]
for name in names:
    p = os.path.join(OUT, name + ".png")
    if not os.path.exists(p): print("MISSING", name); bad += 1; continue
    a = np.asarray(Image.open(p).convert("RGBA")).astype(int); n += 1
    if a.shape[:2] != (PH, PW): print(name, "size", a.shape); bad += 1; continue
    if (a[..., 3] != 255).any(): print(name, "has see-through pixels"); bad += 1
    for k, (x0, y0, x1, y1) in openings().items():
        lum = a[y0:y1, x0:x1, :3].mean()
        if lum > 30: print(name, k, "not dark, mean", round(lum)); bad += 1
        # the opening must end where it should: the pixels just past it are frame, lighter than the void
        if k != "hatch" and a[y0 - 3:y0, x0:x1, :3].mean() < lum + 8: print(name, k, "top edge not visible"); bad += 1
    if name != "empty" and (a[m] != empty[m]).any(): print(name, "frame differs from empty.png"); bad += 1
print(f"{n} pieces checked, {bad} problems")
sys.exit(1 if bad else 0)
