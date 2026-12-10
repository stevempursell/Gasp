"""Cuts a painted prop off its magenta background, trims it, and saves it at four times its size in the game.
Usage: cut_prop.py in.png out.png game_width [--no-wood-below FRACTION]"""
import sys
from PIL import Image

src, out, wide = sys.argv[1], sys.argv[2], float(sys.argv[3])
wood_below = float(sys.argv[5]) if len(sys.argv) > 5 and sys.argv[4] == "--no-wood-below" else None
im = Image.open(src).convert("RGBA")
px = im.load()
W, H = im.size
for y in range(H):
    for x in range(W):
        r, g, b, a = px[x, y]
        if r > 150 and b > 150 and g < 110 and abs(r - b) < 90:
            px[x, y] = (0, 0, 0, 0)
        elif r - g > 60 and b - g > 60:
            # Magenta spilled into an edge pixel: take the pink out and thin it.
            px[x, y] = (g + (r - g) // 4, g, g + (b - g) // 4, 120)
box = im.getbbox()
im = im.crop(box)
if wood_below is not None:
    px = im.load()
    W, H = im.size
    for y in range(int(H * wood_below), H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a and (abs(r - g) > 9 or abs(g - b) > 9 or y > H * 0.815):
                px[x, y] = (0, 0, 0, 0)
    im = im.crop(im.getbbox())
w = int(round(wide * 4))
h = int(round(im.size[1] * w / im.size[0]))
im = im.resize((w, h), Image.LANCZOS)
im.save(out)
print(out, im.size, "game size %.1f x %.1f" % (w / 4, h / 4))
