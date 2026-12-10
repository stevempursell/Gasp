"""Builds preview.png: every room piece on a dark background with labels (clean row, then damaged row, per room),
the empty slot, and a strip of three different rooms side by side with the player for scale, next to a crop of the
Second Wind at the same scale. Pieces shown at 2x. Run after cut_rooms.py."""
import os
from PIL import Image, ImageDraw, ImageFont
from layout import *

HERE = os.path.dirname(os.path.abspath(__file__))
PIC = os.path.join(HERE, "../../prototypes/playable-ship/pictures")
K = 2
BG = (24, 22, 26)
try: font = ImageFont.truetype("arial.ttf", 18); small = ImageFont.truetype("arial.ttf", 14)
except OSError: font = small = ImageFont.load_default()

def piece(name):
    p = os.path.join(PIC, "rooms", name + ".png")
    if not os.path.exists(p): return None
    im = Image.open(p).convert("RGBA")
    return im.resize((im.width * K, im.height * K), Image.NEAREST)

cw, ch = PW * K + 12, PH * K + 30
cols = 8
W = 150 + cols * cw
grid_h = len(ROOMS) * ch + 40
strip_rooms = ["boiler_c", "cargo_b", "sonar_d"]
strip_h = PH * K + 80
H = 40 + grid_h + strip_h + 40
out = Image.new("RGBA", (W, H), BG + (255,))
d = ImageDraw.Draw(out)
d.text((10, 10), "Room pieces at 2x. Left four: clean D C B A. Right four: damaged D C B A.", font=font, fill=(220, 210, 190))
y = 40
for r in ROOMS:
    d.text((10, y + PH * K // 2), r, font=font, fill=(230, 220, 200))
    for i, (cls, suf) in enumerate([(c, "") for c in CLASSES] + [(c, "_damaged") for c in CLASSES]):
        x = 150 + i * cw
        im = piece(f"{r}_{cls}{suf}")
        if im is None:
            d.rectangle((x, y, x + PW * K - 1, y + PH * K - 1), outline=(90, 40, 40)); d.text((x + 8, y + 8), "missing", font=small, fill=(200, 80, 80))
        else: out.alpha_composite(im, (x, y))
        d.text((x, y + PH * K + 4), f"{cls.upper()}{' damaged' if suf else ''}", font=small, fill=(170, 160, 150))
    y += ch
# strip: empty, three rooms, empty, side by side as in a ship, with the player standing in the middle room
y += 20
d.text((10, y), "A strip as in a ship: empty, boiler C, cargo B, sonar D, empty, with the player (62 units = 124 px at 1x) for scale.", font=font, fill=(220, 210, 190))
y += 30
x = 10
names = ["empty"] + strip_rooms + ["empty"]
for n in names:
    im = piece(n)
    if im is not None: out.alpha_composite(im, (x, y))
    x += PW * K
pl = Image.open(os.path.join(PIC, "player/idle-1.png")).convert("RGBA")
ph = 124 * K; pw = round(pl.width * ph / pl.height)
pl = pl.resize((pw, ph), Image.NEAREST)
floor_y = y + FLOOR * K
out.alpha_composite(pl, (10 + 2 * PW * K + PW * K // 2 - pw // 2, floor_y - ph))
# doorway marker check: the player beside a doorway
out.alpha_composite(pl, (10 + 1 * PW * K - pw // 2 + 30, floor_y - ph))
# the Second Wind's below-deck boiler space at the same 2x, for style and scale
sw = Image.open(os.path.join(PIC, "second_wind.png")).convert("RGBA").crop((500, 1040, 980, 1240))
sw = sw.resize((sw.width * K, sw.height * K), Image.NEAREST)
sx = x + 20
if sx + sw.width <= W:
    out.alpha_composite(sw, (sx, y)); d.text((sx, y + sw.height + 4), "Second Wind below deck, same scale", font=small, fill=(170, 160, 150))
out.convert("RGB").save(os.path.join(HERE, "preview.png"))
print("preview.png", out.size)
