"""Cuts a 2 x 2 Gemini sheet into finished 220 x 200 pieces.

  cut_rooms.py frame            frame/frame.png -> pictures/rooms/empty.png (the shared slot frame, openings forced exact)
  cut_rooms.py ROOM             ROOM/clean.png and ROOM/damaged.png (whichever exist) -> pictures/rooms/ROOM_<d|c|b|a>[_damaged].png

Steps per box: find the painted box in its quarter of the sheet (magenta hard key, 1 px erosion, biggest
connected component), crop it, shrink it to the piece size (Lanczos to 110 x 100, a gamma lift of the shadows and a touch more contrast, then 2x pixel blocks), map it to the
master palette, then lay the slot frame from empty.png over the edges (side walls with doorways, ceiling beam
with hatch, floor beam), so every piece has its openings in exactly the same place.
"""
import sys, os
import numpy as np
from PIL import Image, ImageEnhance
from scipy import ndimage
from layout import *
from palette_map import map_rgba

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../prototypes/playable-ship/pictures/rooms")
PIX = 2   # each art pixel is PIX x PIX screen pixels in the finished piece

def boxes_in(sheet):
    a = np.asarray(sheet.convert("RGB")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    paint = ~((r - g > 60) & (b - g > 60))
    paint = ndimage.binary_erosion(paint, iterations=1)
    H, W = paint.shape
    found = []
    for qy in range(2):
        for qx in range(2):
            q = paint[qy * H // 2:(qy + 1) * H // 2, qx * W // 2:(qx + 1) * W // 2]
            lab, n = ndimage.label(q)
            sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
            sl = ndimage.find_objects(lab)[int(np.argmax(sizes))]
            y0, y1 = sl[0].start + qy * H // 2, sl[0].stop + qy * H // 2
            x0, x1 = sl[1].start + qx * W // 2, sl[1].stop + qx * W // 2
            x0, y0, x1, y1 = x0 + 1, y0 + 1, x1 - 1, y1 - 1   # step in past the eroded edge
            lum = a[y0:y1, x0:x1].mean(2)
            while lum[-1].mean() < 22 and lum.shape[0] > 100: lum = lum[:-1]; y1 -= 1   # trim black bands Gemini
            while lum[0].mean() < 22 and lum.shape[0] > 100: lum = lum[1:]; y0 += 1     # sometimes adds round a box
            while lum[:, -1].mean() < 22 and lum.shape[1] > 100: lum = lum[:, :-1]; x1 -= 1
            while lum[:, 0].mean() < 22 and lum.shape[1] > 100: lum = lum[:, 1:]; x0 += 1
            found.append((x0, y0, x1, y1))
    return found

def shrink(crop):
    small = crop.convert("RGB").resize((PW // PIX, PH // PIX), Image.LANCZOS)
    # Gemini's interiors come out murkier than the ships; lift them a little so they sit with the hull art
    a = np.asarray(small).astype(float) / 255.0
    # lift the shadows and keep the lamps: gamma 0.88, or stronger for a very dark box so it still reads
    lum = float((a @ [0.299, 0.587, 0.114]).mean())
    g = min(0.88, max(0.6, np.log(0.24) / np.log(max(lum, 1e-3))))
    small = Image.fromarray((255 * a ** g).round().astype(np.uint8))
    small = ImageEnhance.Contrast(small).enhance(1.1)
    small = ImageEnhance.Color(small).enhance(1.06)
    rgba = np.asarray(small.convert("RGBA")).copy()
    rgba = map_rgba(rgba)
    return np.asarray(Image.fromarray(rgba).resize((PW, PH), Image.NEAREST)).copy()

def frame_mask():
    m = np.zeros((PH, PW), bool)
    m[:, :WALL] = m[:, PW - WALL:] = True
    m[:CEIL, :] = m[FLOOR:, :] = True
    return m

def force_openings(p):
    """Paint the openings as the same dark void in every piece: near-black, a touch lighter at the top edge."""
    for x0, y0, x1, y1 in openings().values():
        p[y0:y1, x0:x1, :3] = (20, 16, 18)
        p[y0:y1, x0:x1, 3] = 255
        if y0 > 0: p[y0:y0 + 2, x0:x1, :3] = (10, 8, 8)
    return p

# Some sheets came back with a thick dark border painted round each box: step in past it.
INSET = {"storm": 0.06}

def cut(sheet_path, inset=0.0):
    sheet = Image.open(sheet_path)
    pieces = []
    for (x0, y0, x1, y1) in boxes_in(sheet):
        dx, dy = round((x1 - x0) * inset), round((y1 - y0) * inset)
        pieces.append(shrink(sheet.crop((x0 + dx, y0 + dy, x1 - dx, y1 - dy))))
        print("  box", (x0, y0, x1 - x0, y1 - y0))
    return pieces

def main():
    os.makedirs(OUT, exist_ok=True)
    what = sys.argv[1]
    if what == "frame":
        p = cut(os.path.join(HERE, "frame/frame.png"))[int(sys.argv[2]) if len(sys.argv) > 2 else 0]
        p = force_openings(p)
        Image.fromarray(p).save(os.path.join(OUT, "empty.png")); print("empty.png")
        return
    fr = np.asarray(Image.open(os.path.join(OUT, "empty.png")).convert("RGBA"))
    m = frame_mask()
    for kind, suffix in (("clean", ""), ("damaged", "_damaged")):
        src = os.path.join(HERE, what, kind + ".png")
        if not os.path.exists(src): continue
        print(what, kind)
        for cls, p in zip(CLASSES, cut(src, INSET.get(what, 0.0))):
            p[m] = fr[m]
            p[..., 3] = 255
            Image.fromarray(p).save(os.path.join(OUT, f"{what}_{cls}{suffix}.png"))

if __name__ == "__main__":
    main()
