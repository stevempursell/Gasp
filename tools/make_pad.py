# Ember Reach's landing pad, Gran's ship cut off its magenta, and the painted flame under both (Steve, 2027-01-01:
# "Maybe a landing pad to the right of town?"). The pad is put together from the city's own paintings: the deck and hull at the
# street's east end, one of its lift engines, and the posts off the pier. Nothing here is drawn.
#   uv run --no-project --with pillow,numpy,scipy python tools/make_pad.py
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

CITY = "prototypes/playable-ship/pictures/city/"
east = Image.open(CITY + "east.png").convert("RGBA")
city = Image.open(CITY + "city.png").convert("RGBA")

# --- The pad. Everything is in the city painting's own pixels. ---
TOP, FOOT = 1128, 1352                    # the deck's top and the hull's foot, in east.png
UP, DOWN = 84, 50                         # room over the deck for the posts, and under the hull for the engines
cap = east.crop((908, TOP, 1169, FOOT))   # the rounded end, with the last seam
bits = [cap.transpose(Image.Transpose.FLIP_LEFT_RIGHT), east.crop((345, TOP, 634, FOOT)), east.crop((634, TOP, 908, FOOT)), cap]
LAP = 50                                  # how far the plate that joins it to the street reaches back over it
wide = sum(b.width for b in bits)
pad = Image.new("RGBA", (LAP + wide, UP + FOOT - TOP + DOWN))


def piece(src, shape):
    """What's inside an outline, cut out of a painting."""
    m = Image.new("L", src.size); ImageDraw.Draw(m).polygon(shape, fill=255)
    out = src.copy(); out.putalpha(Image.fromarray(np.minimum(np.array(m), np.array(src.getchannel("A")))))
    return out.crop(m.getbbox())


q = lambda x, y: (720 + x / 4, 1610 + y / 4)
engine = piece(city, [q(*p) for p in ((66, 112), (614, 158), (616, 362), (588, 430), (578, 478), (505, 508), (462, 528), (218, 528), (172, 506), (118, 430), (90, 350), (74, 250))])
NOZZLES = (LAP + 300, LAP + wide - 300)
for x in NOZZLES:                         # behind the hull, so only the rings show under it
    pad.alpha_composite(engine, (x - engine.width // 2, UP + FOOT - TOP - 56))
post = city.crop((62, 1432, 116, 1512))   # the top of a mooring post, down to the deck
for x in (LAP + 36, LAP + wide - 36):
    pad.alpha_composite(post, (x - post.width // 2, UP - post.height + 2))
x = LAP
for b in bits:
    pad.alpha_composite(b, (x, UP)); x += b.width
plate = east.crop((654, 1151, 654 + LAP * 2, 1193))             # a riveted plate across the join
line = plate.getpixel((LAP, 1))
ImageDraw.Draw(plate).rectangle((0, 0, plate.width - 1, plate.height - 1), outline=line, width=3)
pad.alpha_composite(plate, (0, UP + 1151 - TOP))
pad.save(CITY + "pad.png")
print("pad", pad.size, "deck at", UP, "nozzles", NOZZLES, "foot of the nozzles", UP + FOOT - TOP - 56 + engine.height)

# --- One flame: the left half of the painted one and its mirror, as the other half has another flame behind it. ---
half = city.crop((750, 1742, 806, 2022))
a = np.array(half).astype(int)
a[(a[..., 0] < 170), 3] = 0               # only the fire, none of the engine's outline
half = Image.fromarray(a.astype("uint8"))
flame = Image.new("RGBA", (half.width * 2, half.height))
flame.paste(half, (0, 0)); flame.paste(half.transpose(Image.Transpose.FLIP_LEFT_RIGHT), (half.width, 0))
flame.save(CITY + "flame.png")
print("flame", flame.size)

# --- Her ship. ---
s = np.array(Image.open("art/nora_ship/ship.jpg").convert("RGB")).astype(float)
pink = np.minimum(s[..., 0], s[..., 2]) - s[..., 1]                # how magenta it is: about 248 in the plain background
back = pink > 120
lab, n = ndimage.label(back)
size = ndimage.sum(back, lab, range(1, n + 1))
back = np.isin(lab, [i + 1 for i, v in enumerate(size) if v >= 6])
near = ndimage.binary_dilation(back, iterations=3)
alpha = np.where(back, 0.0, np.where(near, 1.0 - np.clip((pink - 24.0) / 150.0, 0.0, 1.0), 1.0))
rgb = s.copy()
# Take the background's colour back out of the edges, and its reflection out of the glass dome.
edge = near & (alpha > 0.02)
for c, v in enumerate((253.0, 3.0, 251.0)):
    rgb[..., c] = np.where(edge, (s[..., c] - v * (1 - alpha)) / np.maximum(alpha, 0.02), rgb[..., c])
rgb = np.clip(rgb, 0, 255)
left = np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]
dome = np.zeros(left.shape, bool); dome[100:226, 290:575] = True
rgb[..., 1] = np.where(near & (left > 0), rgb[..., 1] + left * 0.8, rgb[..., 1])
rgb[..., 1] = np.where(near, np.minimum(rgb[..., 1], np.maximum(rgb[..., 0], rgb[..., 2]) * 0.96), rgb[..., 1])
lilac = dome & (rgb[..., 0] > rgb[..., 1] + 8) & (rgb[..., 2] > rgb[..., 1] - 14)
rgb[..., 1] = np.where(lilac, rgb[..., 0] * 0.6 + rgb[..., 2] * 0.4, rgb[..., 1])
# And out of the one gap behind her ladder. The washing's meant to be pink.
yy, xx = np.mgrid[0:left.shape[0], 0:left.shape[1]]
speck = ~dome & ~near & (left > 16) & (np.hypot(xx - 432, yy - 506) > 64)
for c in range(3):
    rgb[..., c] = np.where(ndimage.binary_dilation(speck), np.minimum(rgb[..., 1], 46.0) + (8 if c == 2 else 0), rgb[..., c])
rgb = np.clip(rgb, 0, 255)
alpha = np.where(alpha < 0.08, 0.0, alpha)
out = Image.fromarray(np.dstack([rgb, alpha * 255]).astype("uint8"), "RGBA")
box = out.getbbox(); out = out.crop(box)
out.save("prototypes/playable-ship/pictures/nora_ship.png")
print("ship", out.size, "cut from", box)

# --- The lower half of her ladder, which slides down when she's landed: the painted rails and rungs, without what's behind them. ---
src = Image.open("art/nora_ship/ship.jpg").convert("RGBA").crop((550, 858, 594, 954))
m = Image.new("L", src.size); d = ImageDraw.Draw(m)
d.rectangle((0, 0, 8, 95), fill=255); d.rectangle((35, 0, 43, 92), fill=255)
for y in range(0, 90, 20):
    d.rectangle((6, y - 1 if y else 0, 37, y + 5), fill=255)
src.putalpha(m)
ladder = Image.new("RGBA", (44, 176))
ladder.paste(src.crop((0, 0, 44, 80)), (0, 0)); ladder.paste(src, (0, 80))
ladder.save("prototypes/playable-ship/pictures/nora_ladder.png")
print("ladder", ladder.size, "sits at", (550 - box[0], 778 - box[1]))
