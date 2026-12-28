"""Puts Elsewhere together out of scrap: pieces of our own paintings, mostly ones that never got used, cut out and lashed into one town.
Usage: make_elsewhere.py art_folder pictures_folder out.png [letters]
Everything's placed in game units (a person is 60, a door 66 to 78), y = 0 is the street, and it comes out at K pixels to a unit.
"letters" paints the stalls' names on, for showing; in the game they're lettered by city.gd."""
import math, sys, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
from scipy import ndimage as nd
Image.MAX_IMAGE_PIXELS = None

ART, PICS, OUT = sys.argv[1:4]
LETTERS = "letters" in sys.argv
K = 2.4
X0, Y0, X1, Y1 = 10, -770, 1552, 210
W, H = round((X1 - X0) * K), round((Y1 - Y0) * K)
page = Image.new("RGBA", (W, H))
random.seed(4)
px = lambda x, y: ((x - X0) * K, (y - Y0) * K)

_open = {}
def picture(name):
    if name not in _open:
        _open[name] = Image.open(name).convert("RGBA")
    return _open[name]

def unmagenta(im):
    a = np.asarray(im).astype(float)
    back = np.array([250., 0., 250.])
    q = np.clip((np.minimum(a[..., 0], a[..., 2]) - a[..., 1]) / 250 * 1.25 - 0.12, 0, 1)
    lab, n = nd.label(q > 0.05)
    if n:
        strong = nd.maximum(q, lab, np.arange(n + 1)); strong[0] = 0
        q = np.where((strong > 0.85)[lab], q, 0)
    al = 1 - q
    rgb = np.where(al[..., None] > 0.03, (a[..., :3] - back * q[..., None]) / np.maximum(al[..., None], 0.03), 0).clip(0, 255)
    near = nd.gaussian_filter((q > 0.4).astype(float), 3) > 0.02
    pink = np.clip(np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1], 0, None) * near
    rgb[..., 0] -= pink * 0.8; rgb[..., 2] -= pink * 0.95
    return Image.fromarray(np.dstack([rgb.clip(0, 255), al * a[..., 3]]).round().astype(np.uint8))

def cut(name, shape, key=True, base=1900):
    """A piece of a painting inside a shape. Places are in a picture 1900 across."""
    im = picture(name); k = im.width / base
    pts = [(x * k, y * k) for x, y in shape]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    b = (max(0, int(min(xs))), max(0, int(min(ys))), min(im.width, math.ceil(max(xs))), min(im.height, math.ceil(max(ys))))
    c = im.crop(b)
    if key: c = unmagenta(c)
    m = Image.new("L", c.size); ImageDraw.Draw(m).polygon([(x - b[0], y - b[1]) for x, y in pts], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(0.8))
    c.putalpha(ImageChops.multiply(c.getchannel("A"), m))
    c.info["k"] = k
    return c

def box(x0, y0, x1, y1): return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]

def tone(im, mul=(1, 1, 1), sat=1.0):
    a = np.asarray(im).astype(float); g = a[..., :3].mean(axis=2, keepdims=True)
    a[..., :3] = ((g + (a[..., :3] - g) * sat) * np.array(mul)).clip(0, 255)
    o = Image.fromarray(a.round().astype(np.uint8)); o.info.update(im.info); return o

def put(im, x, y, scale=None, wide=None, turn=0.0, flip=False, shadow=0, on=None):
    """Stands a piece with the middle of its foot at x, y. "scale" is units to one of its painting's 1900ths."""
    on = on or page
    s = scale * K / im.info["k"] if scale else wide * K / im.width
    im = im.convert("RGBa").resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS).convert("RGBA")
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    pad = 60; big = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2)); big.paste(im, (pad, pad))
    if turn: big = big.convert("RGBa").rotate(turn, Image.BICUBIC, center=(big.width / 2, pad + im.height)).convert("RGBA")
    at = px(x, y); at = (round(at[0] - big.width / 2), round(at[1] - pad - im.height))
    if shadow:
        sh = Image.new("RGBA", big.size, (18, 12, 20, 0)); sh.putalpha(big.getchannel("A").filter(ImageFilter.GaussianBlur(7)).point(lambda v: v * shadow // 255))
        under = Image.new("RGBA", on.size); under.paste(sh, (at[0] + 8, at[1] + 6))
        under.putalpha(ImageChops.multiply(under.getchannel("A"), on.getchannel("A"))); on.alpha_composite(under)
    lay = Image.new("RGBA", on.size); lay.paste(big, at); on.alpha_composite(lay)

def hang(a, b, sag, n=40):
    return [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t + sag * 4 * t * (1 - t)) for t in (i / n for i in range(n + 1))]

def along(line, t):
    d = [0]
    for p, q in zip(line, line[1:]): d.append(d[-1] + math.dist(p, q))
    want = d[-1] * t
    for i in range(len(line) - 1):
        if d[i + 1] >= want:
            f = (want - d[i]) / max(1e-6, d[i + 1] - d[i])
            return (line[i][0] + (line[i + 1][0] - line[i][0]) * f, line[i][1] + (line[i + 1][1] - line[i][1]) * f)
    return line[-1]

def rope(line, thick=2.4, colour=(143, 111, 73)):
    far = [px(*p) for p in line]; ox, oy = int(min(p[0] for p in far)) - 20, int(min(p[1] for p in far)) - 20
    w, h = int(max(p[0] for p in far)) + 20 - ox, int(max(p[1] for p in far)) + 20 - oy
    here = lambda x, y: tuple((v - o) * 2 for v, o in zip(px(x, y), (ox, oy)))
    lay = Image.new("RGBA", (w * 2, h * 2)); d = ImageDraw.Draw(lay)
    q = [here(*p) for p in line]; t = thick * K * 2
    d.line(q, fill=(38, 26, 28, 255), width=round(t * 1.7), joint="curve")
    d.line(q, fill=colour + (255,), width=round(t), joint="curve")
    long = sum(math.dist(a, b) for a, b in zip(line, line[1:])); n = max(2, int(long / (thick * 1.5)))
    lit = tuple(min(255, int(c * 1.42)) for c in colour) + (255,); dim = tuple(int(c * .6) for c in colour) + (255,)
    for i in range(n):
        a, b = along(line, i / n), along(line, min(1, (i + .55) / n))
        ang = math.atan2(b[1] - a[1], b[0] - a[0]); nx, ny = -math.sin(ang) * thick * .36, math.cos(ang) * thick * .36
        d.line(here(a[0] - nx, a[1] - ny) + here(b[0] + nx, b[1] + ny), fill=lit if i % 2 else dim, width=round(t * .24))
    lay = lay.resize((w, h), Image.LANCZOS); on = Image.new("RGBA", (W, H)); on.paste(lay, (ox, oy)); page.alpha_composite(on)

# --- What it's made from ---
C, P = ART + "/city/", PICS + "/"
A, CC, UP, OLD, CIN = C + "city-a.png", C + "city-c.png", C + "upper-a.png", P + "ship-structure.png", ART + "/cinder/cinder.png"

# The tall house is painted from its corner. A bridge ran across its side wall, so that's made good first.
def mend_house():
    im = picture(A).copy(); at = lambda x, y: (round(3742 + x * 1.14), round(153 + y * 1.14))
    x0, y0 = at(140, 500); x1, y1 = at(204, 778); w = at(221, 0)[0] - x1
    for n in range(1, math.ceil((x1 - x0) / w) + 1):                                               # the clean strip by the corner, carried back along the wall, with its beams running downhill
        drop = round(w * .68) * n; strip = im.crop((x1, y0 - drop, x1 + w, y1 - drop))
        l = x1 - w * n; c = max(0, x0 - l); im.paste(strip.crop((c, 0, w, strip.height)), (l + c, y0))
    a, b = at(122, 412), at(141, 496); post = im.crop(a + b); y = b[1]
    while y < y1:
        post = post.transpose(Image.FLIP_TOP_BOTTOM); im.paste(post.crop((0, 0, post.width, min(post.height, y1 - y))), (a[0], y)); y += post.height
    d = ImageDraw.Draw(im); d.polygon([at(148, 505), at(206, 493), at(206, 506), at(148, 519)], fill=(116, 80, 60, 255)); d.line([at(148, 505), at(206, 493), at(206, 506), at(148, 519), at(148, 505)], fill=(28, 19, 21, 255), width=5, joint="curve")
    v = np.asarray(im).astype(float); l, r = at(122, 0)[0], at(230, 0)[0]; top, foot = at(0, 405)[1], at(0, 890)[1]
    v[top:foot, l:r, :3] *= np.linspace(.80, .97, r - l)[None, :, None]
    _open["house"] = Image.fromarray(v.clip(0, 255).astype(np.uint8))
mend_house()
Q = lambda x, y: ((3742 + x * 1.14) / 2.8968, (153 + y * 1.14) / 2.8968)
house = cut("house", [(1333, 0), Q(104, 0), Q(140, 145), Q(180, 146), Q(131, 196), Q(102, 402), Q(121, 412), (Q(121, 0)[0], 424), (1590, 424), (1590, 292), (1601, 288), (1601, 246), (1588, 244), (1588, 180), (1599, 174), (1599, 64), (1522, 64), (1522, 0)])
cafe = cut(CC, [(1350, 382), (1597, 382), (1602, 440), (1600, 447), (1600, 670), (1350, 670), (1350, 447), (1345, 440)], key=False)
d = ImageDraw.Draw(cafe); k = cafe.info["k"]; o = (1345 * k, 382 * k)
plain = np.median(np.asarray(cafe.crop([round(v) for v in (1385 * k - o[0], 526 * k - o[1], 1420 * k - o[0], 544 * k - o[1])]))[..., :3].reshape(-1, 3), axis=0)
for b in (box(1428, 524, 1512, 548), box(1461, 509, 1487, 526)):      # the board loses its old name
    d.rectangle((b[0][0] * k - o[0], b[0][1] * k - o[1], b[2][0] * k - o[0], b[2][1] * k - o[1]), fill=tuple(int(v) for v in plain) + (255,))
T = lambda x, y: (1060 + x / 1.97, 230 + y / 1.97)
tower = cut(UP, [T(*p) for p in [(476, 662), (474, 628), (484, 622), (486, 590), (497, 545), (520, 497), (548, 466), (575, 447), (612, 444), (617, 450), (672, 452), (680, 445), (715, 445), (727, 455),
    (755, 475), (785, 510), (802, 555), (808, 600), (809, 624), (816, 627), (816, 662), (804, 664), (804, 765), (872, 765), (872, 776), (862, 780), (862, 820), (868, 824), (868, 834), (855, 840), (828, 870),
    (815, 900), (812, 945), (806, 948), (806, 1090), (480, 1090), (480, 948), (474, 945), (474, 900), (462, 870), (440, 845), (412, 836), (410, 826), (418, 820), (418, 778), (410, 774), (410, 764), (484, 764), (484, 664)]], key=False)
k = tower.info["k"]; o = T(410, 444); planks = picture(P + "parts/planks.png")
for x0, x1 in ((417, 482), (807, 863)):                                 # the ends of its balcony are boarded in
    a, b = T(x0, 779), T(x1, 820); r = [round((a[0] - o[0]) * k), round((a[1] - o[1]) * k), round((b[0] - o[0]) * k), round((b[1] - o[1]) * k)]
    tower.paste(planks.crop((x0, 40, x0 + r[2] - r[0], 40 + r[3] - r[1])).convert("RGB"), r[:2]); ImageDraw.Draw(tower).rectangle(r, outline=(30, 20, 22, 255), width=5)
door = cut(UP, box(763, 984, 810, 1060), key=False)
# The greenhouse with its whole side showing. A pipe hid the far end, so the last panes are the ones next to them again.
def mend_glass():
    im = picture(UP).copy(); at = lambda x, y: (round(880 + x * .865), round(1966 + y * .865))
    a, b = at(868, 428), at(966, 822); im.paste(im.crop(a + b), at(965, 428)); _open["glass"] = im
mend_glass()
G = lambda x, y: ((880 + x * .865) / 2.8968, (1966 + y * .865) / 2.8968)
glass = cut("glass", [G(*p) for p in [(158, 402), (464, 109), (1064, 109), (1064, 821), (158, 821)]], key=False)
cabin = cut(UP, [T(*p) for p in [(1005, 862), (1078, 858), (1078, 845), (1130, 845), (1130, 858), (1168, 858), (1175, 880), (1195, 885), (1193, 897), (1185, 900), (1180, 950), (1165, 1000), (1012, 1000), (997, 950), (1003, 900), (995, 890), (997, 883), (1003, 880)]], key=False)
pump = cut(CC, box(769, 499, 976, 669), key=False)
_k = pump.info["k"]; _post = picture(CC).crop([round(v * _k) for v in (1017.5, 499, 1028.5, 669)]); pump.paste(_post, (pump.width - _post.width, 0))
def side_of(wide, high, lit):
    """The side of the pump room, going away from us: upright boards in the shade, and a window."""
    w, h = round(wide * K * 2), round(high * K * 2); im = Image.new("RGBA", (w, h), (30, 20, 22, 255)); n = 7; x = 0
    for i in range(n):
        bw = round(w * (1.25 - i * .083) / n); b = planks.crop((40 + i * 37, 30 + i * 3, 40 + i * 37 + h, 30 + i * 3 + 60)).rotate(90, expand=True).resize((bw, h), Image.LANCZOS)
        im.paste(tone(b, (.60 - i * .022, .55 - i * .02, .58 - i * .02)), (x, 0)); ImageDraw.Draw(im).line((x, 0, x, h), fill=(30, 20, 22, 255), width=4); x += bw
    band = round(18 * K * 2); tiles = pump.crop((round(20 * _k), 0, round(100 * _k), round(18.5 * _k))).resize((w, band), Image.LANCZOS); im.paste(tone(tiles, (.66, .62, .66)), (0, 0))
    win = lit.resize((round(w * .30), round(h * .36)), Image.LANCZOS); im.paste(tone(win, (.92, .86, .84)), (round(w * .36), round(h * .30)))
    d = ImageDraw.Draw(im); d.line((0, band, w, band), fill=(30, 20, 22, 255), width=5); d.rectangle((0, 0, w - 1, h - 1), outline=(30, 20, 22, 255), width=6)
    im.info["k"] = 1; return im
board = cut(A, [(382, 505), (439, 505), (441, 497), (492, 497), (493, 505), (550, 505), (550, 602), (513, 602), (513, 638), (517, 645), (501, 645), (504, 638), (504, 602), (429, 602), (429, 638), (432, 645), (416, 645), (420, 638), (420, 602), (382, 602)], key=False)
washing = cut(A, box(1192, 158, 1333, 214))
awning = cut(CIN, [(1155, 663), (1426, 667), (1482, 758), (1476, 778), (1440, 774), (1412, 764), (1396, 766), (1380, 779), (1350, 768), (1312, 764), (1303, 774), (1240, 767), (1124, 764), (1127, 752)])
hut = cut(OLD, [(231, 510), (252, 510), (252, 580), (624, 580), (655, 580), (655, 533), (697, 533), (697, 580), (727, 580), (727, 806), (231, 806)], key=False)
hull = cut(OLD, box(225, 806, 1642, 1045), key=False)
lamp = cut(OLD, box(944, 658, 975, 806), key=False)
galleon = cut(P + "flagship.png", [(0, 640), (330, 640), (345, 792), (1900, 792), (1900, 1062), (0, 1062)], key=False)
boat = cut(P + "raft.png", [(0, 130), (600, 130), (600, 850), (840, 880), (840, 1040), (780, 1150), (0, 1150)], key=False)
lantern = cut(CIN, [(717, 442), (727, 442), (733, 455), (735, 487), (709, 487), (711, 455)])
def part(n):
    im = picture(P + n).copy(); im.info["k"] = 1; return im

# --- Sails, quilted out of whatever cloth there was, with the painted cloth's own grain ---
grain = picture(CIN).crop([round(v * 4800 / 1900) for v in (1320, 215, 1440, 335)]).convert("L")
g = np.asarray(grain).astype(float); g = (g / nd.gaussian_filter(g, 45)).clip(.86, 1.1); g = np.concatenate([g, g[::-1]]); g = np.concatenate([g, g[:, ::-1]], axis=1)
grain = np.tile(g, (H // g.shape[0] + 1, W // g.shape[1] + 1))[:H, :W]
CLOTH = [(214, 193, 154), (150, 62, 55), (196, 141, 66), (82, 117, 112), (190, 168, 132), (112, 92, 118), (166, 104, 70), (126, 134, 88)]
def sail(c, nu, nv, belly=(0, 0), curve=0.0, seed=0):
    """c: top left, top right, bottom right, bottom left. "belly" is how far the wind pushes the middle out, "curve" how far the foot is drawn up."""
    rnd = random.Random(seed)
    def at(u, v):
        x = (c[0][0] * (1 - u) + c[1][0] * u) * (1 - v) + (c[3][0] * (1 - u) + c[2][0] * u) * v
        y = (c[0][1] * (1 - u) + c[1][1] * u) * (1 - v) + (c[3][1] * (1 - u) + c[2][1] * u) * v
        b = math.sin(math.pi * v) ** .8
        return x + belly[0] * b, y + belly[1] * b * math.sin(math.pi * u) - curve * v * math.sin(math.pi * u)
    knot = {(i, j): ((i + (rnd.uniform(-.22, .22) if 0 < i < nu else 0)) / nu, (j + (rnd.uniform(-.2, .2) if 0 < j < nv else 0)) / nv) for i in range(nu + 1) for j in range(nv + 1)}
    lay = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(lay); seams = []; last = None; own = np.ones((H, W))
    def edge(a, b): return [px(*at(a[0] + (b[0] - a[0]) * t / 10, a[1] + (b[1] - a[1]) * t / 10)) for t in range(11)]
    for j in range(nv):
        for i in range(nu):
            q = [knot[i, j], knot[i + 1, j], knot[i + 1, j + 1], knot[i, j + 1]]
            col = rnd.choice([v for v in CLOTH if v != last] + [CLOTH[0]] * 3); last = col
            e = [edge(q[n], q[(n + 1) % 4]) for n in range(4)]; d.polygon(sum(e, []), fill=col + (255,)); seams += [e[1], e[2]]
            m = Image.new("L", (W, H)); ImageDraw.Draw(m).polygon(sum(e, []), fill=1); m = np.asarray(m) > 0
            weave = np.roll(grain, (rnd.randrange(600), rnd.randrange(600)), (0, 1)); own[m] = (weave[:, ::-1] if rnd.random() < .5 else weave)[m] * rnd.uniform(.93, 1.05)
    a = np.asarray(lay).astype(float); al = a[..., 3]
    ys, xs = np.nonzero(al > 0); yy, xx = np.mgrid[0:H, 0:W]
    v = (yy - ys.min()) / max(1, ys.max() - ys.min()); u = (xx - xs.min()) / max(1, xs.max() - xs.min())
    lit = 0.80 + .26 * np.sin(math.pi * np.clip(v * .9 + .1, 0, 1)) - .16 * u + .05 * np.sin(u * 26 + v * 5) * (1 - v)
    a[..., :3] *= (lit * own)[..., None]
    lay = Image.fromarray(a.clip(0, 255).astype(np.uint8)); d = ImageDraw.Draw(lay)
    for e in seams:
        d.line(e, fill=(70, 48, 44, 255), width=2)
        for n in range(0, 10):
            p = e[n]; r = e[n + 1]; ang = math.atan2(r[1] - p[1], r[0] - p[0]) + 1.4
            for f in (.25, .75):
                m = (p[0] + (r[0] - p[0]) * f, p[1] + (r[1] - p[1]) * f); d.line((m[0] - 5 * math.cos(ang), m[1] - 5 * math.sin(ang), m[0] + 5 * math.cos(ang), m[1] + 5 * math.sin(ang)), fill=(58, 38, 36, 255), width=2)
    lay.putalpha(Image.fromarray(al.astype(np.uint8)))
    rim = [(0, 0), (1, 0), (1, 1), (0, 1), (0, 0)]; line = sum((edge(rim[n], rim[n + 1]) for n in range(4)), []); d.line(line, fill=(36, 24, 26, 255), width=6, joint="curve")
    page.alpha_composite(lay)

def spar(a, b, wide):
    """A mast or a yard, out of the same planks as everything else."""
    long = math.dist(a, b); im = planks.crop((20, 60, 20 + min(1100, round(long * K)), 60 + round(wide * K))).resize((round(long * K), round(wide * K)), Image.LANCZOS)
    v = np.asarray(im).astype(float); y = np.linspace(-1, 1, v.shape[0])[:, None, None]; v[..., :3] *= 1.08 - .5 * y ** 2 - .18 * y; v[:4, :, :3] = v[-4:, :, :3] = (30, 20, 22); v[:, :4, :3] = v[:, -4:, :3] = (30, 20, 22)
    im = Image.fromarray(v.clip(0, 255).astype(np.uint8)).rotate(-math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])), Image.BICUBIC, expand=True)
    m = px((a[0] + b[0]) / 2, (a[1] + b[1]) / 2); lay = Image.new("RGBA", (W, H)); lay.paste(im, (round(m[0] - im.width / 2), round(m[1] - im.height / 2))); page.alpha_composite(lay)

def lights(line, n):
    rope(line, 1.5)
    for i in range(n):
        x, y = along(line, (i + .45) / (n + .35)); put(lantern, x, y + 21, scale=.4)
def flags(line, n):
    rope(line, 1.3); lay = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(lay)
    for i in range(n):
        x, y = along(line, (i + .5) / n); lean = random.uniform(-9, -3); s = [px(x - 6, y), px(x + 6, y), px(x + lean, y + random.uniform(14, 18))]
        d.polygon(s, fill=random.choice(CLOTH[1:4] + CLOTH[5:]) + (255,)); d.line(s + [s[0]], fill=(36, 24, 26, 255), width=3, joint="curve")
    v = np.asarray(lay).astype(float); v[..., :3] *= grain[..., None]; page.alpha_composite(Image.fromarray(v.clip(0, 255).astype(np.uint8)))

# --- The town, from the back to the front ---
HA = lambda v: 60 + (1640 - v) * .56                                    # along the old hull, which is turned round
# What holds it up.
for line in ([(624, -640), (624, -425)], [(697, -620), (702, -420)], [(802, -620), (827, -420)], [(864, -645), (982, -330)], [(1070, -600), (1012, -330)], [(1132, -560), (1142, -296)], [(1242, -540), (1290, -326)], [(1322, -560), (1338, -440)]): rope(line, 1.9)
put(tone(part("parts/balloon_large_c.png"), (.94, .90, .84)), 1182, -505, wide=350, turn=-3)
put(part("parts/balloon_large_a.png"), 744, -556, wide=400, turn=2)
# The one who tied up and never left.
rope(hang((1297, -30), (1367, 35), 24), 2.2); put(boat, 1432, 95, scale=.235 * 1.1)
# The big sails.
spar((222, 4), (222, -640), 10)
sail([(98, -610), (352, -628), (372, -462), (78, -446)], 5, 3, (-16, 0), 16, 3)
sail([(86, -432), (392, -448), (424, -300), (60, -268)], 6, 3, (-20, 0), 22, 8)
spar((88, -608), (362, -628), 7); spar((72, -430), (404, -450), 7.5)
for line in ([(222, -640), (70, 6)], [(222, -640), (612, -370)], [(222, -640), (90, -608)], [(222, -640), (360, -627)]): rope(line, 1.6)
spar((1338, 4), (1338, -470), 9)
sail([(1342, -452), (1346, -450), (1484, -152), (1344, -128)], 3, 5, (10, 0), 10, 21)
spar((1332, -122), (1498, -154), 6); rope([(1338, -468), (1494, -156)], 1.6)
# Hulls, side by side.
put(tone(galleon, (1.0, .96, .92)), 1090, 98, scale=.315, flip=True)
put(tone(hull, (1.18, 1.12, 1.08)), 60 + 1417 * .56 / 2, 133, scale=.56, flip=True)
# Homes and stalls.
put(tone(hut, (1.2, 1.12, 1.05)), (HA(727) + HA(231)) / 2, 0, scale=.56, flip=True)
_x = [round((v - X0) * K) for v in (571, 632)]; _v = np.asarray(page).astype(float); _r = slice(round((-126 - Y0) * K), round((0 - Y0) * K))
_v[_r, _x[0]:_x[1], :3] *= np.linspace(.55, .72, _x[1] - _x[0])[None, :, None]; page = Image.fromarray(_v.clip(0, 255).astype(np.uint8))   # the hut's side, under the house's side
spar((633, 0), (633, -124), 9)
put(house, 724, -125, scale=1.08, turn=1.2, shadow=120)
put(tone(cut(OLD, box(655, 505, 697, 584), key=False), (.9, .84, .8)), HA(676), -124, scale=.56, flip=True)
spar((578, -121), (866, -128), 9)
put(tone(tower, (1.0, .97, .93)), 990, 0, scale=1.1, turn=-1.0)
put(door, 990, 0, scale=.95, shadow=90)
put(side_of(82, 135, cut("house", [Q(308, 733), Q(393, 733), Q(393, 853), Q(308, 853)], key=False)), 1292, 0, wide=82)
put(pump, 1171, 0, scale=.795); put(tone(glass, (1.02, 1.0, .95)), 1212, -134, scale=.9); put(part("props/plate.png"), 1171, -106, wide=80, turn=1.5)
put(cafe, 452, 0, scale=.94, turn=.5, shadow=90)
spar((205, 2), (205, -92), 5); spar((319, 2), (319, -92), 5)
for n, x, y, w in (("props/plans_crate.png", 225, 0, 34), ("props/propeller.png", 305, -2, 46), ("props/sonar.png", 231, -34, 21), ("parts/telescope.png", 263, -34, 34), ("props/wheel.png", 297, -34, 34), ("parts/burner_b.png", 278, -34, 11)): put(part(n), x, y, wide=w)
spar((209, -18), (315, -18), 32); put(part("things/kite.png"), 245, -44, wide=17, turn=20)
put(awning, 262, -78, scale=.44); put(part("props/plate.png"), 262, -100, wide=74, turn=-2)
# The street.
beam = cut(OLD, box(232, 806, 1440, 841), key=False)
put(tone(beam, (1.2, 1.12, 1.05)), 60 + (1640 - 836) * .56, 19, scale=.56, flip=True)
put(tone(beam, (1.02, 1.05, 1.12)), 1092, 15, wide=530)
# Lashings where the two hulls meet.
for x in (848, 856, 864): rope([(x, -2), (x + random.uniform(-3, 3), 19)], 3.0)
for x, y in ((844, 44), (867, 70)): rope(hang((822, y), (894, y + 4), 10), 3.0)
# Things left about.
put(lamp, 92, 0, scale=.47); put(lamp, 1072, 0, scale=.47)
put(part("parts/crates.png"), 904, 0, wide=44); put(part("parts/coil.png"), 150, 4, wide=26); put(part("props/line_coil.png"), 72, 0, wide=26)
# Strings of things.
wire = hang((834, -440), (1338, -462), 22); rope(wire, 2.0); c = along(wire, .70)
rope([c, (c[0] - 20, c[1] + 30)], 1.6); rope([c, (c[0] + 20, c[1] + 30)], 1.6); put(cabin, c[0], c[1] + 96, scale=.92, turn=2)
lights(hang((222, -262), (94, -64), 24), 3); lights(hang((847, -282), (938, -238), 8), 1)
flags(hang((566, -262), (222, -300), 18), 14); flags(hang((1300, -150), (1076, -205), 14), 9)
put(part("things/kite.png"), 40, -640, wide=34, turn=18); put(part("things/kite.png"), 1462, -560, wide=30, turn=-14)
rope(hang((44, -642), (90, -606), 6), .8); rope(hang((1458, -562), (1338, -466), 18), .8)

if LETTERS:
    for x, y, says, s in ((262, -119, "The odd stall", 10), (1171, -127, "Heat pump", 12)): ImageDraw.Draw(page).text(px(x, y), says, font=ImageFont.truetype(PICS + "/../fonts/airship.ttf", round(s * K)), fill=(240, 214, 160, 255), anchor="mm")
    f = lambda s: ImageFont.truetype(PICS + "/../fonts/airship.ttf", round(s * K)); d = ImageDraw.Draw(page)
    d.text(px(452, -129), "Today's trade", font=f(20), fill=(84, 52, 36, 255), anchor="mm")
v = np.asarray(page).copy(); v[v[..., 3] < 6] = 0; page = Image.fromarray(v)
page.save(OUT); print(page.size, page.getbbox())
