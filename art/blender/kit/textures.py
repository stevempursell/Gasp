# Hand-painted-looking base-colour textures for the kit, made with PIL so they can be remade or replaced: planks,
# hull planks with odd faded boards, deck, patched canvas, painted iron, brick. Each is built the way a painter
# would block it in: a blotchy ground, boards of uneven width with wobbling seams, long brush strokes along the
# grain, a few faded or repainted boards, and a little wear. No uniform noise, no nail grids.
# A texture painted by hand, by Gemini or taken from a CC0 library replaces any of these by file name.
#   python3 textures.py <out_dir>
import sys, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1]
S = 1024


def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def blotch(rng, scale, amount):
    """Soft, uneven patches of light and dark, the way a wash dries: low-frequency noise."""
    n = max(2, S // scale)
    small = Image.fromarray((rng.random((n, n)) * 255).astype("uint8")).resize((S, S), Image.BICUBIC)
    return 1.0 + (np.array(small, float) / 255.0 - 0.5) * 2 * amount


def ground(rng, colour, amount=0.12):
    a = np.ones((S, S, 3)) * colour
    a *= blotch(rng, 180, amount)[..., None]
    # A little warm-cool drift, so no board is one flat colour.
    drift = blotch(rng, 260, 0.05)
    a[..., 0] *= drift; a[..., 2] /= drift
    return a


def strokes(d, rng, box, colour, n, along="x", width=(3, 9), length=(60, 260), alpha=(30, 90)):
    x0, y0, x1, y1 = box
    for _ in range(n):
        w = int(rng.integers(*width)); ln = int(rng.integers(*length))
        tone = float(rng.uniform(0.72, 1.3))
        col = tuple(int(min(255, c * tone)) for c in colour) + (int(rng.integers(*alpha)),)
        if along == "x":
            x = int(rng.integers(x0 - ln // 2, x1)); y = int(rng.integers(y0, max(y0 + 1, y1 - w)))
            wob = int(rng.integers(-3, 4))
            d.line([(x, y), (x + ln // 2, y + wob), (x + ln, y + int(rng.integers(-3, 4)))], fill=col, width=w, joint="curve")
        else:
            y = int(rng.integers(y0 - ln // 2, y1)); x = int(rng.integers(x0, max(x0 + 1, x1 - w)))
            wob = int(rng.integers(-3, 4))
            d.line([(x, y), (x + wob, y + ln // 2), (x + int(rng.integers(-3, 4)), y + ln)], fill=col, width=w, joint="curve")


def wobble_line(d, rng, x0, y0, x1, y1, colour, width, breaks=0.15):
    """A seam drawn by hand: it wanders, changes weight, and gives out here and there."""
    steps = max(4, int(math.hypot(x1 - x0, y1 - y0) / 40))
    px, py = x0, y0
    for k in range(1, steps + 1):
        t = k / steps
        nx = x0 + (x1 - x0) * t + (rng.uniform(-3, 3) if y0 != y1 else 0)
        ny = y0 + (y1 - y0) * t + (rng.uniform(-3, 3) if x0 != x1 else 0)
        if rng.random() > breaks:
            d.line([(px, py), (nx, ny)], fill=colour + (int(rng.integers(150, 255)),), width=max(1, int(width * rng.uniform(0.5, 1.5))))
        px, py = nx, ny


def boards(name, seed, base, odd=(), odd_share=0.0, rows=7, seam="2a1c1c", strokes_n=26, lengths=(260, 620), wear=True):
    rng = np.random.default_rng(seed)
    img = Image.fromarray(np.clip(ground(rng, hexc(base[0])), 0, 255).astype("uint8")).convert("RGBA")
    over = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(over)
    seamc = tuple(int(c) for c in hexc(seam))
    # Rows of uneven height.
    hs = rng.uniform(0.7, 1.3, rows); hs = np.round(hs / hs.sum() * S).astype(int); hs[-1] = S - hs[:-1].sum()
    y = 0
    cells = []
    for h in hs:
        x = -int(rng.integers(0, 200))
        while x < S:
            w = int(rng.integers(*lengths))
            src = odd if (len(odd) and rng.random() < odd_share) else base
            col = hexc(src[int(rng.integers(0, len(src)))]) * rng.uniform(0.9, 1.1)
            d.rectangle([x, y, x + w, y + h], fill=tuple(int(c) for c in np.clip(col, 0, 255)) + (int(rng.integers(150, 235)),))
            cells.append((x, y, x + w, y + h, col))
            x += w
        y += h
    img.alpha_composite(over)
    over = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(over)
    for x0, y0, x1, y1, col in cells:
        strokes(d, rng, (x0, y0, x1, y1), col, strokes_n // 3 + 2, "x", (4, max(6, (y1 - y0) // 4)), (80, 320), (35, 95))
        # A lit top edge and a shadowed bottom edge, brushed, not ruled.
        if rng.random() < 0.75:
            wobble_line(d, rng, x0, y0 + 5, x1, y0 + 5, tuple(int(min(255, c * 1.35)) for c in col), 5, 0.35)
    img.alpha_composite(over.filter(ImageFilter.GaussianBlur(1.2)))
    over = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(over)
    for x0, y0, x1, y1, col in cells:
        wobble_line(d, rng, x0, y1, x1, y1, seamc, 7, 0.08)
        wobble_line(d, rng, x0, y0, x0, y1, seamc, 5, 0.2)
        if wear and rng.random() < 0.3:     # a scratch or a split
            sx = rng.uniform(x0, x1); sy = rng.uniform(y0 + 8, y1 - 8)
            wobble_line(d, rng, sx, sy, sx + rng.uniform(40, 140), sy + rng.uniform(-6, 6), seamc, 3, 0.3)
        if wear and rng.random() < 0.35:    # one fat nail head, not a row of them
            nx = x0 + 22; ny = (y0 + y1) / 2 + rng.uniform(-8, 8)
            d.ellipse([nx - 7, ny - 7, nx + 7, ny + 7], fill=seamc + (230,))
    img.alpha_composite(over.filter(ImageFilter.GaussianBlur(0.8)))
    img.convert("RGB").filter(ImageFilter.GaussianBlur(1.0)).save("%s/%s.png" % (OUT, name))


WOOD = ("7c5238", "8a5c3c", "6b452f", "946640", "734d38")
boards("planks", 7, WOOD, odd=("6f6a55", "8c7350"), odd_share=0.1, rows=6)
boards("hull", 11, ("6a4632", "7a5038", "5c3d2e", "84583a", "6e4a3a"), odd=("5f7062", "6c6a72", "9a7a52", "4f6268", "8a4a3a"), odd_share=0.15, rows=10, lengths=(150, 420), strokes_n=14)
boards("deck", 13, ("94683f", "a0744a", "86603c", "8c6a48"), rows=9, lengths=(200, 420), seam="3a2620")
boards("brick", 17, ("8a4a36", "9a553a", "7a4030", "a06246"), odd=("6a5a52",), odd_share=0.12, rows=9, lengths=(120, 190), seam="3a2a2a", wear=False)

# Canvas: a blotchy cloth with a few big, crooked, stitched patches and wandering seams. No weave.
rng = np.random.default_rng(5)
img = Image.fromarray(np.clip(ground(rng, hexc("bfa57c"), 0.16), 0, 255).astype("uint8")).convert("RGBA")
over = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(over)
strokes(d, rng, (0, 0, S, S), tuple(hexc("bfa57c")), 60, "y", (10, 30), (120, 420), (20, 60))
img.alpha_composite(over.filter(ImageFilter.GaussianBlur(3)))
over = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(over)
thread = (74, 52, 44)
for k in range(5):
    w, h = int(rng.integers(150, 300)), int(rng.integers(130, 240))
    x, y = int(rng.integers(20, S - w - 20)), int(rng.integers(20, S - h - 20))
    quad = [(x + rng.uniform(-18, 18), y + rng.uniform(-18, 18)), (x + w + rng.uniform(-18, 18), y + rng.uniform(-18, 18)),
            (x + w + rng.uniform(-18, 18), y + h + rng.uniform(-18, 18)), (x + rng.uniform(-18, 18), y + h + rng.uniform(-18, 18))]
    col = hexc(("8f8f72", "a48f6c", "7f8078", "c9b48c", "96806a")[k]) * rng.uniform(0.92, 1.08)
    d.polygon(quad, fill=tuple(int(c) for c in col) + (235,))
    for a, b in zip(quad, quad[1:] + quad[:1]):     # big uneven stitches across the edge
        n = int(math.hypot(b[0] - a[0], b[1] - a[1]) / 34)
        for i in range(1, n):
            t = i / n + rng.uniform(-0.01, 0.01)
            cx, cy = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            ang = math.atan2(b[1] - a[1], b[0] - a[0]) + math.pi / 2 + rng.uniform(-0.4, 0.4)
            d.line([(cx - math.cos(ang) * 11, cy - math.sin(ang) * 11), (cx + math.cos(ang) * 11, cy + math.sin(ang) * 11)], fill=thread + (230,), width=5)
for x in (300, 720):
    wobble_line(d, rng, x, 0, x + 20, S, (120, 98, 76), 7, 0.1)
img.alpha_composite(over.filter(ImageFilter.GaussianBlur(1.0)))
img.convert("RGB").filter(ImageFilter.GaussianBlur(1.2)).save(OUT + "/canvas.png")

# Iron: painted blue-grey plate, rust brushed in from the edges and in runs, a few big rivets.
rng = np.random.default_rng(9)
img = Image.fromarray(np.clip(ground(rng, hexc("636470"), 0.14), 0, 255).astype("uint8")).convert("RGBA")
over = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(over)
strokes(d, rng, (0, 0, S, S), tuple(hexc("6a6c78")), 50, "x", (8, 24), (100, 360), (25, 70))
for _ in range(9):
    cx, cy = rng.uniform(0, S), rng.uniform(0, S)
    for k in range(14):
        r = rng.uniform(18, 60)
        ox, oy = rng.normal(0, 50), rng.normal(0, 30)
        col = hexc(("a8552a", "8c4426", "bf6d34")[k % 3])
        d.ellipse([cx + ox - r, cy + oy - r * 0.6, cx + ox + r, cy + oy + r * 0.6], fill=tuple(int(c) for c in col) + (int(rng.integers(50, 120)),))
    d.line([(cx, cy), (cx + rng.uniform(-8, 8), cy + rng.uniform(80, 200))], fill=(140, 72, 40, 110), width=int(rng.integers(8, 18)))
img.alpha_composite(over.filter(ImageFilter.GaussianBlur(4)))
over = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(over)
for gx in range(128, S, 256):
    for gy in range(128, S, 256):
        x, y = gx + rng.uniform(-10, 10), gy + rng.uniform(-10, 10)
        d.ellipse([x - 20, y - 20, x + 20, y + 20], fill=(44, 40, 46, 255)); d.ellipse([x - 13, y - 15, x + 5, y + 3], fill=(150, 148, 158, 255))
img.alpha_composite(over.filter(ImageFilter.GaussianBlur(1.0)))
img.convert("RGB").save(OUT + "/iron.png")
print("textures done")
