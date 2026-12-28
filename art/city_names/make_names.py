"""Letters each city's name out of what the city's made of, for the scene when you first tie up there (cutscene.gd).

Highstair climbs from icy iron to marble and gold. Cinder is nailed together from burnt ship's planks. Elsewhere is bits of
cloth on a line that's come loose. Run: uv run --no-project --with pillow,numpy,scipy python art/city_names/make_names.py
The letter shapes of Highstair and Elsewhere are Alegreya (SIL Open Font License 1.1). Cinder's are drawn here."""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
FONT = os.path.join(ROOT, "prototypes", "ship-builder", "source", "Alegreya-Variable.ttf")
OUT = os.path.join(ROOT, "prototypes", "playable-ship", "pictures", "city", "names")
INK = np.array([0x24, 0x15, 0x18]) / 255.0
S = int(os.environ.get("NAMES_SCALE", "2"))   # 1 is quick and rough, for a look.
rng = np.random.default_rng(4)


def font(px, weight=900):
    f = ImageFont.truetype(FONT, px)
    f.set_variation_by_axes([weight])
    return f


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0


def noise(shape, sx, sy, seed):
    fx, fy = max(1, int(sx / 3)), max(1, int(sy / 3))   # A broad blur doesn't need every pixel worked out.
    small = (shape[0] // fy + 2, shape[1] // fx + 2)
    n = nd.gaussian_filter(np.random.default_rng(seed).standard_normal(small), (sy / fy, sx / fx), mode="wrap")
    if fx > 1 or fy > 1:
        im = Image.fromarray(n.astype(np.float32), "F").resize((small[1] * fx, small[0] * fy), Image.BICUBIC)
        n = np.asarray(im)
    n = n[:shape[0], :shape[1]]
    return (n - n.min()) / (np.ptp(n) + 1e-9)


def ramp(v, stops):
    v = np.clip(v, 0, 1)[..., None]
    out = np.zeros(v.shape[:-1] + (3,)) + stops[0][1]
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        k = np.clip((v - a) / (b - a), 0, 1)
        out = np.where(v >= a, ca + (cb - ca) * k, out)
    return out


class Sheet:
    def __init__(self, w, h):
        self.c = np.zeros((h, w, 3))
        self.a = np.zeros((h, w))

    def part(self, box):
        """A window onto a patch of it. Painting there paints here."""
        s = Sheet.__new__(Sheet)
        s.c, s.a = self.c[box], self.a[box]
        return s

    def put(self, mask, colour):
        m = np.clip(mask, 0, 1)
        a = m + self.a * (1 - m)
        safe = np.maximum(a, 1e-6)[..., None]
        self.c[...] = (colour * m[..., None] + self.c * (self.a * (1 - m))[..., None]) / safe
        self.a[...] = a

    def disc(self, x, y, r, colour):
        g = int(r) + 2
        y0, x0 = max(0, int(y) - g), max(0, int(x) - g)
        box = np.s_[y0:max(y0, int(y) + g), x0:max(x0, int(x) + g)]
        p = self.part(box)
        if p.a.size:
            py, px = np.mgrid[0:p.a.shape[0], 0:p.a.shape[1]]
            p.put(np.clip(r - np.hypot(px + x0 - x, py + y0 - y) + 0.5, 0, 1), colour)

    def poly(self, pts, colour):
        x0, y0 = max(0, int(min(a for a, b in pts)) - 2), max(0, int(min(b for a, b in pts)) - 2)
        x1, y1 = int(max(a for a, b in pts)) + 3, int(max(b for a, b in pts)) + 3
        p = self.part(np.s_[y0:y1, x0:x1])
        if p.a.size:
            p.put(mask_of(p.a.shape[1], p.a.shape[0], lambda d: d.polygon([(a - x0, b - y0) for a, b in pts], fill=255)), colour)

    def add(self, light, colour):
        self.c[...] = np.clip(self.c + light[..., None] * colour, 0, 1)

    def ink_round(self, width, soft):
        """A dark line all the way round, and a soft shade beyond it, so it reads on any sky."""
        d = nd.distance_transform_edt(self.a < 0.5)
        line = np.clip(width - d + 1, 0, 1)
        shade = np.exp(-(np.maximum(d - width, 0) / soft) ** 2) * 0.55
        back = Sheet(self.a.shape[1], self.a.shape[0])
        back.put(shade, INK * 0.5)
        back.put(line, INK)
        back.put(self.a, self.c)
        self.c, self.a = back.c, back.a

    def save(self, name):
        self.c = np.clip(self.c, 0, 1)
        im = Image.fromarray((np.dstack([self.c, self.a]) * 255).round().astype(np.uint8), "RGBA")
        im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 3 else 0).getbbox())
        im = im.resize((im.width // S, im.height // S), Image.LANCZOS)
        os.makedirs(OUT, exist_ok=True)
        im.save(os.path.join(OUT, name + ".png"))
        print(name, im.size)


def spot_mask(box, draw):
    """Like mask_of(), for a patch: what's drawn is given in the whole picture's measure."""
    (y0, y1), (x0, x1) = (box[0].start, box[0].stop), (box[1].start, box[1].stop)
    class Moved:
        def __init__(self, d): self.d = d
        def text(self, p, *a, **k): self.d.text((p[0] - x0, p[1] - y0), *a, **k)
        def rectangle(self, r, **k): self.d.rectangle((r[0] - x0, r[1] - y0, r[2] - x0, r[3] - y0), **k)
        def rounded_rectangle(self, r, **k): self.d.rounded_rectangle((r[0] - x0, r[1] - y0, r[2] - x0, r[3] - y0), **k)
        def polygon(self, p, **k): self.d.polygon([(a - x0, b - y0) for a, b in p], **k)
    return mask_of(x1 - x0, y1 - y0, lambda d: draw(Moved(d)))


def mask_of(w, h, draw):
    im = Image.new("L", (w, h), 0)
    draw(ImageDraw.Draw(im))
    return np.asarray(im) / 255.0


def edges(mask, deep):
    """How lit each bit is by a light up and to the left: + on the near edges, - on the far ones."""
    b = nd.gaussian_filter(mask, deep)
    gy, gx = np.gradient(b)
    e = (gx * 0.6 + gy * 0.8) * deep * 2.2
    return np.clip(e, -1, 1) * (mask > 0.5)


# --- Highstair: every letter's a step higher than the last ---

def highstair():
    W, H = 2300 * S, 1000 * S
    whole = Sheet(W, H)
    YY, XX = np.mgrid[0:H, 0:W]
    f = font(330 * S)
    x = 110 * S
    base = 820 * S
    word = "HIGHSTAIR"
    boxes = []
    for i, ch in enumerate(word):
        y = base - i * 52 * S
        wide = f.getlength(ch)
        box = np.s_[int(y - 330 * S):int(y + 110 * S), int(x - 30 * S):int(x + wide + 30 * S)]
        sh, xx, yy = whole.part(box), XX[box], YY[box]
        size = sh.a.shape
        oy, ox = box[0].start, box[1].start
        m = spot_mask(box, lambda d: d.text((x, y), ch, font=f, fill=255, anchor="ls"))
        top = y - 215 * S
        v = np.clip((yy - top) / (215.0 * S), 0, 1)
        k = i / 8.0
        grain = noise(size, 26 * S, 5 * S, 10 + i)
        if k < 0.34:      # Low Street: riveted, rusty iron
            face = ramp(v * 0.8 + grain * 0.3, [(0, rgb("b5714f")), (0.45, rgb("8a4a3c")), (1.0, rgb("4b2a33"))])
        elif k < 0.7:     # Middle Street: cream plaster and warm timber
            face = ramp(v * 0.85 + grain * 0.2, [(0, rgb("fdebc0")), (0.55, rgb("ecc98c")), (1.0, rgb("b77d55"))])
        else:             # Sun Street: white marble
            vein = np.abs(noise(size, 16 * S, 22 * S, 30 + i) - 0.5)
            face = ramp(v * 0.8, [(0, rgb("fffdf4")), (0.6, rgb("f0e6dc")), (1.0, rgb("c7b3bd"))])
            face = face * (1 - 0.22 * np.exp(-(vein / 0.012) ** 2))[..., None]
        sh.put(m, face)
        e = edges(m, 4 * S)
        sh.add(np.maximum(e, 0) * 0.5, np.array([1, 0.95, 0.82]))
        sh.c[...] = np.where((e < 0)[..., None], sh.c * (1 + e * 0.6)[..., None], sh.c)
        inner = nd.distance_transform_edt(m > 0.5)
        if k < 0.34:
            pts = []
            for ry in range(int(top + 26 * S), int(y), 44 * S):
                for rx in range(int(x), int(x + wide), 11 * S):
                    if 13 * S < inner[ry - oy, rx - ox] < 24 * S and all(math.hypot(rx - a, ry - b) > 40 * S for a, b in pts):
                        pts.append((rx, ry))
            for rx, ry in pts:
                r = np.hypot(xx - rx, yy - ry)
                sh.put((r < 7 * S) * 1.0, INK)
                sh.put((r < 5.4 * S) * 1.0, rgb("a96a50"))
                sh.put((np.hypot(xx - rx + 1.6 * S, yy - ry + 1.8 * S) < 2.0 * S) * 1.0, rgb("f1c39a"))
        elif k < 0.7:
            # Lit windows wherever the letter's thick enough for one.
            pts = []
            for ry in range(int(top + 40 * S), int(y - 30 * S), 9 * S):
                for rx in range(int(x), int(x + wide), 4 * S):
                    if inner[ry - oy, rx - ox] > 21 * S and all(abs(rx - a) > 34 * S or abs(ry - b) > 56 * S for a, b in pts):
                        pts.append((rx, ry))
            for rx, ry in pts:
                def win(d, g, rx=rx, ry=ry):
                    d.rounded_rectangle((rx - (9 + g) * S, ry - (15 + g) * S, rx + (9 + g) * S, ry + (14 + g) * S), radius=(8 + g) * S, fill=255)
                sh.put(spot_mask(box, lambda d: win(d, 3.4)), INK)
                sh.put(spot_mask(box, lambda d: win(d, 0)), ramp((yy - ry + 15 * S) / (30.0 * S), [(0, rgb("fff0a8")), (1, rgb("f79a3c"))]))
                sh.put(((np.abs(xx - rx) < 1.3 * S) & (np.abs(yy - ry) < 14 * S) | (np.abs(yy - ry) < 1.3 * S) & (np.abs(xx - rx) < 9 * S)) * 1.0, INK)
        else:
            # A gold line just inside its edge.
            gold = np.clip(1 - np.abs(inner - 9 * S) / (3.2 * S), 0, 1) * (m > 0.5)
            sh.put(np.clip(gold * 1.7, 0, 1), ramp(v, [(0, rgb("ffe28a")), (0.5, rgb("e0a53a")), (1, rgb("a8692a"))]))
        boxes.append((x, y, wide, m, box))
        x += wide + 13 * S
    # A step under every letter, with the brass rail of the hoist running up beside them.
    step = Sheet(W, H)
    for i, (bx, by, wide, m, box) in enumerate(boxes):
        k = i / 8.0
        r = (bx - 10 * S, by + 11 * S, bx + wide + 10 * S, by + (30 if i else 30) * S)
        sm = mask_of(W, H, lambda d: d.rectangle(r, fill=255))
        c = rgb("6b3d3c") * (1 - k) + rgb("e3b45c") * k
        step.put(sm, c * (1.15 - 0.5 * np.clip((YY - r[1]) / (19.0 * S), 0, 1))[..., None])
        if i:
            step.put(mask_of(W, H, lambda d: d.rectangle((bx - 12 * S, by + 11 * S, bx - 2 * S, by + (30 + 52) * S), fill=255)), c * 0.72)
    whole.ink_round(9 * S, 1)
    step.ink_round(6 * S, 1)
    both = Sheet(W, H)
    both.put(step.a, step.c)
    both.put(whole.a, whole.c)
    # Snow on the low letters and ice under them, and green on the high ones.
    for i, (bx, by, wide, m, box) in enumerate(boxes):
        sh, xx, yy = both.part(box), XX[box], YY[box]
        oy, ox = box[0].start, box[1].start
        solid = m > 0.5
        if i < 4:
            much = [1.0, 0.9, 0.7, 0.45][i]
            bump = noise((1, solid.shape[1]), 9 * S, 0.1, 60 + i)[0]
            cap = np.zeros(solid.shape, bool)
            for deep in range(0, int(26 * S * much)):
                up = np.roll(solid, -deep, 0) & ~solid
                cap |= up & (deep < (10 + 16 * bump) * S * much)[None, :]
            lip = np.zeros(solid.shape, bool)
            first = solid & ~np.roll(solid, 1, 0)
            for deep in range(0, int(12 * S * much)):
                lip |= np.roll(first, deep, 0) & (deep < (3 + 10 * (1 - bump)) * S * much)[None, :]
            snow = nd.gaussian_filter((cap | lip).astype(float), 2.6 * S)
            snow = np.clip((snow - 0.42) * 6, 0, 1)
            line = nd.gaussian_filter(snow, 1.2 * S)
            sh.put(np.clip(nd.maximum_filter(snow, 5 * S) - 0, 0, 1) * (yy < by), rgb("3b4a72"))
            sh.put(snow * (yy < by), ramp(np.clip(edges(snow, 3 * S) * -1 + 0.2, 0, 1), [(0, rgb("ffffff")), (0.5, rgb("dbeafb")), (1, rgb("9dbde2"))]))
            r2 = np.random.default_rng(80 + i)
            for n in range(int(9 * much) + 1):
                ix = bx + r2.uniform(0, wide)
                il = r2.uniform(16, 50) * S * much
                iw = r2.uniform(4, 7.5) * S
                y0 = by + 36 * S
                both.poly([(ix - iw - 3 * S, y0 - 2 * S), (ix + iw + 3 * S, y0 - 2 * S), (ix, y0 + il + 6 * S)], rgb("3b4a72"))
                both.poly([(ix - iw, y0), (ix + iw, y0), (ix, y0 + il)], rgb("bfe0f8"))
                both.poly([(ix - iw * 0.6, y0), (ix, y0), (ix - iw * 0.1, y0 + il * 0.8)], rgb("ffffff"))
        if i >= 6:
            r2 = np.random.default_rng(90 + i)
            tops = np.argwhere(solid & ~np.roll(solid, 1, 0))
            tops = tops + np.array([oy, ox])
            tops = tops[tops[:, 0] < by - 170 * S]
            spot = tops[r2.integers(0, len(tops), 26 + 14 * (i - 6))]
            leaves = [(px + r2.normal(0, 5) * S, py + r2.uniform(-10, 9) * S, r2.uniform(6, 11) * S) for py, px in spot]
            for vine in range(2 + (i == 8)):
                py, px = tops[r2.integers(0, len(tops))]
                for q in range(int(r2.integers(5, 12))):
                    leaves.append((px + math.sin(q * 0.9 + vine) * 6 * S, py + q * 11 * S, r2.uniform(4.5, 7.5) * S))
            for px, py, pr in leaves:
                both.disc(px, py, pr * 0.8 + 3 * S, rgb("1c3328"))
            for px, py, pr in leaves:
                g = [rgb("33693b"), rgb("4b8a42"), rgb("76ad50")][int(r2.integers(0, 3))]
                for q in range(3):
                    a = r2.uniform(0, 6.3)
                    ca, sa, ln, wd = math.cos(a), math.sin(a), pr * 1.15, pr * 0.42
                    leaf = [(px + ca * u * ln - sa * v * wd, py + sa * u * ln + ca * v * wd) for u, v in ((-0.7, 0), (-0.2, 0.9), (0.4, 0.7), (1, 0), (0.4, -0.7), (-0.2, -0.9))]
                    both.poly(leaf, np.clip(g * r2.uniform(0.8, 1.25), 0, 1))
            for px, py, pr in leaves[::9]:
                both.disc(px, py, 4 * S, rgb("ffd2de"))
    both.ink_round(1, 26 * S)
    both.save("highstair")


# --- Cinder: ship's planks, burnt at the bottom and still going ---

def cinder():
    W, H = 1950 * S, 640 * S
    whole = Sheet(W, H)
    YY, XX = np.mgrid[0:H, 0:W].astype(float)
    char = noise((H // 8 + 1, W // 8 + 1), 9, 5, 700)
    T = 62
    L = {   # Each board: from, to, and how wide.
        "C": [((52, 50), (52, 330), T), ((20, 44), (222, 30), T - 4), ((22, 338), (226, 350), T)],
        "I": [((36, 14), (36, 368), T + 8)],
        "N": [((38, 26), (38, 366), T), ((222, 18), (222, 354), T), ((30, 44), (232, 330), T - 2)],
        "D": [((40, 12), (40, 370), T), ((16, 42), (176, 38), T - 6), ((14, 340), (178, 344), T - 4), ((160, 32), (232, 128), T - 8), ((226, 104), (226, 282), T), ((232, 256), (158, 350), T - 8)],
        "E": [((38, 18), (38, 364), T), ((14, 44), (214, 36), T - 4), ((22, 190), (182, 186), T - 8), ((14, 338), (222, 346), T)],
        "R": [((40, 14), (40, 372), T), ((14, 42), (190, 38), T - 6), ((206, 24), (206, 206), T - 2), ((18, 200), (214, 196), T - 8), ((120, 206), (232, 366), T)],
    }
    wides = {"C": 236, "I": 72, "N": 262, "D": 262, "E": 226, "R": 252}
    x0, n = 90.0, 0
    for li, ch in enumerate("CINDER"):
        dy = [96, 110, 92, 106, 98, 112][li]
        tilt = [-1.6, 1.8, 0.6, -0.8, 1.4, -1.8][li] * math.pi / 180
        cx, cy = x0 + wides[ch] / 2, dy + 190
        for a, b, t in L[ch]:
            n += 1
            r2 = np.random.default_rng(200 + n)
            def turn(p):
                px, py = x0 + p[0] - cx, dy + p[1] - cy
                return ((cx + px * math.cos(tilt) - py * math.sin(tilt)) * S, (cy + px * math.sin(tilt) + py * math.cos(tilt)) * S)
            (ax, ay), (bx, by) = turn(a), turn(b)
            g = int((t / 2 + 40) * S)
            box = np.s_[max(0, int(min(ay, by)) - g):int(max(ay, by)) + g, max(0, int(min(ax, bx)) - g):int(max(ax, bx)) + g]
            sh, xx, yy = whole.part(box), XX[box], YY[box]
            ln = math.hypot(bx - ax, by - ay)
            ux, uy = (bx - ax) / ln, (by - ay) / ln
            u = (xx - ax) * ux + (yy - ay) * uy
            w = -(xx - ax) * uy + (yy - ay) * ux
            half = t * S / 2
            # Ragged, split ends and slightly wavy sides.
            jag = np.interp(w, np.linspace(-half, half, 9), r2.uniform(-15, 9, 9) * S)
            jag2 = np.interp(w, np.linspace(-half, half, 9), r2.uniform(-15, 9, 9) * S)
            side = np.interp(u, np.linspace(0, ln, 10), r2.uniform(-3, 2, 10) * S)
            d = np.minimum(np.minimum(u + 12 * S + jag, ln + 12 * S + jag2 - u), half + side - np.abs(w))
            m = np.clip(d + 0.5, 0, 1)
            if m.max() <= 0:
                continue
            line = np.clip(d + 6 * S + 0.5, 0, 1)
            sh.put(line, INK * 0.8)
            # Grain along the board.
            g = noise((160, 2048), 60, 1.6, 300 + n)
            g2 = noise((160, 2048), 150, 0.8, 500 + n)
            gu = np.clip((u / S * 1.4 + 60).astype(int), 0, 2047)
            gw = np.clip(((w / half) * 0.5 + 0.5) * 150 + 4, 0, 159).astype(int)
            gr = g[gw, gu]
            crack = g2[gw, gu]
            tone = r2.uniform(-0.09, 0.09)
            lit = 0.5 - w / half * 0.20 * (1 if abs(ux) > abs(uy) else -1) * 1.0
            face = ramp(gr * 0.55 + lit * 0.5 + tone, [(0, rgb("3a2220")), (0.35, rgb("70462f")), (0.6, rgb("9a6643")), (1.0, rgb("d29a63"))])
            # Burnt from the bottom up, unevenly.
            burn = np.clip(((yy / S - dy) - 130 + (char[(yy // 8).astype(int), (xx // 8).astype(int)] - 0.5) * 210) / 170, 0, 1)
            face = face * (1 - burn * 0.86)[..., None] + rgb("1d1013") * (burn * 0.8)[..., None]
            face = np.where((crack < 0.30)[..., None], face * 0.55, face)
            face = np.where((np.abs(d - 4 * S) < 1.8 * S)[..., None], np.clip(face * 1.28, 0, 1), face)
            sh.put(m, face)
            ember = char[(yy // 8).astype(int), (xx // 8).astype(int)]
            hot = np.clip((0.31 + 0.06 * ember - crack) * 14, 0, 1) * np.clip(burn * 1.6 - 0.55, 0, 1) * m
            sh.put(hot, ramp(np.clip((0.33 - crack) * 9, 0, 1), [(0, rgb("a8240c")), (0.55, rgb("f2601a")), (1, rgb("ffc45a"))]))
            rim = np.clip(1 - np.abs(d - 2.5 * S) / (3.5 * S), 0, 1) * np.clip(burn * 1.7 - 0.75, 0, 1)
            sh.put(np.clip(rim, 0, 1), rgb("ff6a1c"))
            for end in (26 * S, ln - 26 * S):
                for q in (-0.42, 0.42):
                    nx, ny = ax + ux * end - uy * q * half, ay + uy * end + ux * q * half
                    r = np.hypot(xx - nx, yy - ny)
                    sh.put((r < 6 * S) * 1.0, INK * 0.7)
                    sh.put((r < 4.2 * S) * 1.0, rgb("8c8790"))
                    sh.put((np.hypot(xx - nx + 1.3 * S, yy - ny + 1.4 * S) < 1.6 * S) * 1.0, rgb("dcd8dc"))
        x0 += wides[ch] + 42
    sh, xx, yy = whole, XX, YY
    solid = sh.a > 0.5
    first = solid & ~np.roll(solid, 1, 0)
    bump = noise((1, W), 12 * S, 0.1, 71)[0]
    cap = np.zeros((H, W), bool)
    for deep in range(0, 13 * S):
        cap |= np.roll(first, -deep + 4 * S, 0) & (deep < (bump - 0.42) * 34 * S)[None, :]
    ash = np.clip((nd.gaussian_filter(cap.astype(float), 2 * S) - 0.4) * 6, 0, 1) * (yy < 330 * S)
    sh.put(nd.maximum_filter(ash, 4 * S), INK)
    sh.put(ash, rgb("cfc6c6"))
    sh.ink_round(5 * S, 1)
    glow = nd.gaussian_filter(((sh.a > 0.5) & (yy > 330 * S)).astype(float), 26 * S)
    out = Sheet(W, H)
    out.put(np.clip(glow * 1.0, 0, 0.75), rgb("e8501a"))
    dark = nd.gaussian_filter((sh.a > 0.5).astype(float), 14 * S) * np.clip(1.2 - yy / (420 * S), 0, 1)
    out.put(np.clip(dark * 0.8, 0, 0.6), INK * 0.6)
    out.put(sh.a, sh.c)
    out.save("cinder")


# --- Elsewhere: whatever was lying about, on a line nobody tied up ---

def elsewhere():
    W, H = 2350 * S, 760 * S
    line_y = lambda x: 150 + 46 * math.sin((x - 60) / 2230 * math.pi) + 12 * math.sin(x / 150.0)
    cloths = [("ead9b0", "a63f35", "E", 900, "stripe"), ("3f7f86", "f6e7c0", "l", 700, "patch"), ("d9a441", "3a2430", "S", 800, "none"),
              ("a8483d", "f8e2b4", "e", 900, "spots"), ("efe6d2", "35606e", "W", 700, "patch"), ("6c8a4e", "fbf0cc", "h", 900, "none"),
              ("5d4a78", "f3c66b", "E", 600, "stars"), ("e2b98c", "7c2f3a", "r", 900, "stripe"), ("4b6f9c", "f7ead0", "e", 800, "patch")]
    sh = Sheet(W, H)
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    pts = [(x * S, line_y(x) * S) for x in range(40, 2230, 6)]
    # The far end's come off whatever it was tied to, and blows about.
    end = pts[-1]
    pts += [(end[0] + q * 5 * S, end[1] - (math.sin(q / 5.0) * 26 + q * 1.4) * S) for q in range(1, 17)]
    for wd, c in ((13, INK), (7.5, rgb("a98556")), (2.6, rgb("dcbc84"))):
        sh.put(mask_of(W, H, lambda d: d.line(pts, fill=255, width=int(wd * S), joint="curve")), c)
    for q in range(5):
        a = 0.5 + q * 0.3
        ex, ey = pts[-1]
        for wd, c in ((8, INK), (4, rgb("dcbc84"))):
            sh.put(mask_of(W, H, lambda d: d.line([(ex, ey), (ex + math.cos(a - 1.2) * 30 * S, ey + math.sin(a - 1.2) * 30 * S)], fill=255, width=int(wd * S))), c)
    whole, XX, YY = sh, xx, yy
    x = 78
    for i, (cloth, ink, ch, weight, kind) in enumerate(cloths):
        r2 = np.random.default_rng(900 + i)
        w = 236 if ch != "l" else 190
        if ch == "W":
            w = 268
        if ch == "r":
            w = 200
        h = r2.uniform(300, 355)
        lx, ly, ry = x, line_y(x), line_y(x + w)
        slant = r2.uniform(-16, 20)
        # The cloth's shape: hung by its top corners, with a wavy foot blown a little to the right.
        top = [(lx + w * t, ly + (ry - ly) * t + 10 * math.sin(math.pi * t)) for t in np.linspace(0, 1, 12)]
        foot = [(lx + w * t + 22 + slant, ly + (ry - ly) * t + h + 13 * math.sin(t * 6.0 + i)) for t in np.linspace(1, 0, 14)]
        shape = [(a * S, b * S) for a, b in top + foot]
        box = np.s_[max(0, int((ly - 60) * S)):min(H, int((ly + h + 90) * S)), max(0, int((lx - 30) * S)):min(W, int((lx + w + 75) * S))]
        sh, xx, yy = whole.part(box), XX[box], YY[box]
        size = sh.a.shape
        oy, ox = box[0].start, box[1].start
        m = spot_mask(box, lambda d: d.polygon(shape, fill=255))
        d_in = nd.distance_transform_edt(m > 0.5)
        sh.put(np.clip(7 * S - nd.distance_transform_edt(m < 0.5) + 1, 0, 1), INK)
        u = (xx / S - lx - (yy / S - ly) / h * (22 + slant)) / w
        v = (yy / S - ly) / h
        fold = np.sin(u * 13 + i * 1.7 + v * 1.8) * 0.5 + 0.5
        weave = noise(size, 2.4, 14, 950 + i)
        c = rgb(cloth)
        face = np.zeros(size + (3,)) + c
        if kind == "stripe":
            face = np.where((np.floor(u * 7) % 2 == 0)[..., None], face, c * 0.4 + rgb("fff4d8") * 0.6 if i else c * 0.55 + rgb("d9a07a") * 0.45)
        if kind == "spots":
            sx, sy = (u * 6) % 1 - 0.5, (v * 8) % 1 - 0.5
            face = np.where((np.hypot(sx, sy) < 0.2)[..., None], c * 0.6 + rgb("f3c9a0") * 0.4, face)
        if kind == "stars":
            sx, sy = (u * 5 + np.floor(v * 7) * 0.5) % 1 - 0.5, (v * 7) % 1 - 0.5
            face = np.where((np.abs(sx) + np.abs(sy) < 0.13)[..., None], rgb("c9b4e0"), face)
        face = face * (0.74 + 0.30 * fold + 0.10 * (weave - 0.5) - 0.14 * v)[..., None]
        sh.put(m, np.clip(face, 0, 1))
        if kind == "patch":
            for q in range(2):
                pu, pv = [(0.16, 0.17), (0.82, 0.84)][q]
                px, py = lx + w * pu + (22 + slant) * pv, ly + h * pv
                a = r2.uniform(-0.4, 0.4)
                qx, qy = (xx / S - px) * math.cos(a) + (yy / S - py) * math.sin(a), -(xx / S - px) * math.sin(a) + (yy / S - py) * math.cos(a)
                near = 27 - np.maximum(np.abs(qx), np.abs(qy) * 1.15)
                sh.put(np.clip(near * S, 0, 1) * m, INK * 1.6)
                pc = [rgb("c98f5a"), rgb("b8c4a0"), rgb("cf7a5e")][(i + q) % 3]
                sh.put(np.clip((near - 2) * S, 0, 1) * m, pc * (0.8 + 0.25 * fold)[..., None])
                st = (np.abs(near) < 5.5) & (((qx + qy) % 11) < 2.2)
                sh.put(st * m, rgb("f3e4c0"))
        # A hem, stitched.
        sh.put((np.abs(d_in - 13 * S) < 1.5 * S) * ((((xx + yy) / S) % 15) < 9) * 0.8, c * 0.45)
        # The letter, sewn or painted on. Each is somebody else's.
        big = {"E": 330, "S": 330, "W": 262, "l": 330, "h": 330}.get(ch, 400)
        f = font(int(big * S), weight)
        tile = Image.new("L", (size[1], size[0]), 0)
        ImageDraw.Draw(tile).text(((lx + w / 2 + (22 + slant) * 0.52) * S - ox, (ly + (ry - ly) / 2 + h * 0.53) * S - oy), ch, font=f, fill=255, anchor="mm")
        bb = tile.getbbox()
        tile = tile.rotate(r2.uniform(-7, 7), resample=Image.BICUBIC, center=((bb[0] + bb[2]) / 2, (bb[1] + bb[3]) / 2),
                           translate=(0, int((ly + (ry - ly) / 2 + h * 0.53) * S - oy - (bb[1] + bb[3]) / 2)))
        lm = np.asarray(tile) / 255.0
        out_d = nd.distance_transform_edt(lm < 0.5)
        sh.put(np.clip(5 * S - out_d + 1, 0, 1) * m, INK * 1.1)
        sh.put(lm * m, rgb(ink) * (0.82 + 0.26 * fold)[..., None])
        # Pegs.
        for px in (lx + 16, lx + w - 16):
            py = line_y(px)
            for g, pc in ((4, INK), (0, rgb("d8a868"))):
                sh.put(spot_mask(box, lambda d: d.rounded_rectangle(((px - 6 - g) * S, (py - 20 - g) * S, (px + 6 + g) * S, (py + 24 + g) * S), radius=4 * S, fill=255)), pc)
        x += w + 5
    whole.ink_round(1, 22 * S)
    whole.save("elsewhere")


if __name__ == "__main__":
    import sys
    from concurrent.futures import ProcessPoolExecutor
    want = sys.argv[1:] or ["highstair", "cinder", "elsewhere"]
    with ProcessPoolExecutor() as pool:
        for job in [pool.submit(globals()[n]) for n in want]:
            job.result()
