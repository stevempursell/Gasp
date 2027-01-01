"""Makes the diamonds that fall at the core from our own painting of the amber crystals.

Each diamond is the pointed end of one painted crystal, stood upright and mirrored, so it has the eight faces a rough diamond
has, then recoloured from amber to clear. Run it from the playable-ship folder:

    uv run --no-project --with pillow,numpy,scipy python ../../tools/art/diamond_art.py <output folder>
"""
import math
import sys
from PIL import Image
import numpy as np
from scipy import ndimage

SOURCE = Image.open("pictures/things/crystal.png").convert("RGBA")
# Each crystal: its point, the two shoulders under the point, and how wide the finished stone is.
TIPS = [((67, 1), (49, 39), (100, 23)), ((195, 8), (162, 34), (206, 47)), ((222, 97), (182, 113), (218, 127))]
# From the darkest line to the brightest face.
RAMP = [(0.0, (38, 44, 84)), (0.30, (84, 112, 178)), (0.52, (142, 186, 232)), (0.72, (202, 230, 250)), (0.88, (244, 251, 255)), (1.0, (255, 255, 255))]


def clear(im: Image.Image) -> Image.Image:
    a = np.asarray(im).astype(float)
    lum = (a[..., 0] * 0.3 + a[..., 1] * 0.55 + a[..., 2] * 0.15) / 255.0
    solid = a[..., 3] > 200
    lo, hi = np.percentile(lum[solid], [1, 99])
    k = np.clip((lum - lo) / (hi - lo), 0, 1)
    out = np.zeros_like(a)
    for c in range(3):
        out[..., c] = np.interp(k, [r[0] for r in RAMP], [r[1][c] for r in RAMP])
    out[..., 3] = a[..., 3]
    return Image.fromarray(out.astype("uint8"), "RGBA")


def alone(im: Image.Image) -> Image.Image:
    """Only the crystal in the middle, without any of its neighbours."""
    a = np.asarray(im).copy()
    marks, _ = ndimage.label(a[..., 3] > 90)
    a[marks != marks[60, im.width // 2]] = 0
    return Image.fromarray(a, "RGBA")


def heap(stones: list) -> Image.Image:
    """A handful of them, for the hold."""
    out = Image.new("RGBA", (210, 150))
    # Which one, its middle, how wide, and how far it leans. The ones at the back come first.
    for n, x, y, wide, lean in [(1, 78, 62, 54, 24), (0, 130, 58, 56, -18), (2, 104, 46, 46, 4), (0, 44, 102, 56, 68), (2, 166, 104, 50, -62), (1, 84, 104, 60, -14), (0, 128, 106, 62, 30)]:
        d = stones[n]
        k = wide / d.width
        d = d.resize((wide, round(d.height * k)), Image.LANCZOS).rotate(lean, expand=True, resample=Image.BICUBIC)
        out.alpha_composite(d, (max(0, round(x - d.width / 2)), max(0, round(y - d.height / 2))))
    return out


def stone(tip, left, right) -> Image.Image:
    """The pointed end, upright, and the same again upside down under it."""
    mid = ((left[0] + right[0]) / 2, (left[1] + right[1]) / 2)
    turn = math.degrees(math.atan2(mid[0] - tip[0], mid[1] - tip[1]))
    big = SOURCE.resize((SOURCE.width * 4, SOURCE.height * 4), Image.LANCZOS)
    c = (tip[0] * 4, tip[1] * 4)
    room = Image.new("RGBA", (1200, 1200))
    room.paste(big, (600 - c[0], 300 - c[1]))
    room = room.rotate(-turn, center=(600, 300), resample=Image.BICUBIC)
    wide = math.dist(left, right) * 4
    deep = math.dist(tip, mid) * 4
    half = room.crop((int(600 - wide * 0.62), 292, int(600 + wide * 0.62), int(300 + deep * 1.02)))
    half = alone(half)
    under = half.transpose(Image.FLIP_TOP_BOTTOM)
    # The underside is in shade.
    u = np.asarray(under).astype(float)
    u[..., :3] *= 0.86
    under = Image.fromarray(u.astype("uint8"), "RGBA")
    out = Image.new("RGBA", (half.width, half.height * 2))
    out.paste(half, (0, 0))
    out.paste(under, (0, half.height))
    # The edge round its middle, where the two halves meet, as dark as the painted lines.
    a = np.asarray(out).astype(float)
    for y in range(-5, 6):
        row = a[half.height + y]
        fade = 0.62 * (1.0 - abs(y) / 6.0)
        row[:, :3] = row[:, :3] * (1.0 - fade) + np.array([96.0, 52.0, 40.0]) * fade
    return Image.fromarray(a.astype("uint8"), "RGBA")


if __name__ == "__main__":
    folder = sys.argv[1]
    made = []
    for i, t in enumerate(TIPS):
        d = clear(stone(*t))
        box = d.getbbox()
        d = d.crop(box)
        d = d.resize((96, round(96 * d.height / d.width)), Image.LANCZOS)
        d.save(f"{folder}/diamond_{i + 1}.png")
        made.append(d)
        print(i + 1, d.size)
    sheet = Image.new("RGB", (1620, 480), (240, 232, 222))
    x = 20
    for d in made:
        e = d.resize((d.width * 3, d.height * 3), Image.NEAREST)
        sheet.paste(e, (x, 20), e)
        s = d.resize((24, round(24 * d.height / d.width)), Image.LANCZOS)
        sheet.paste(s, (x + 300, 40), s)
        x += 390
    pile = heap(made)
    pile.save(f"{folder}/diamond.png")
    print("heap", pile.size)
    e = pile.resize((420, 300), Image.NEAREST)
    sheet.paste(e, (1170, 40), e)
    s = pile.resize((34, 24), Image.LANCZOS)
    sheet.paste(s, (1560, 360), s)
    sheet.save(f"{folder}/diamond_sheet.png")
