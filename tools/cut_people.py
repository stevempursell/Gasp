"""Cuts the painted people in art/people into what the game uses, in pictures/people: a portrait for the logbook card,
a round face for the cog in the talking box, and the sketch of the thing each of them is never without.
Run from the repo: uv run --no-project --with pillow --with numpy --with scipy python tools/cut_people.py"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
from scipy import ndimage as nd

IN, OUT, GAME = "art/people/", "prototypes/playable-ship/pictures/people/", "prototypes/playable-ship/pictures/"
os.makedirs(OUT, exist_ok=True)


def cut(im, whole=False):
    """Takes the flat magenta away, with its tint on the edges. Keeps only the biggest piece unless it's whole."""
    f = np.asarray(im.convert("RGB")).astype(float)
    m = np.clip((np.minimum(f[..., 0], f[..., 2]) - f[..., 1]) / 255, 0, 1)
    m = np.where(m < 0.3, 0, np.clip((m - 0.15) / 0.7, 0, 1))
    al = 1 - m
    rgb = np.where(al[..., None] > 0.05, (f - np.array([255, 0, 255]) * m[..., None]) / np.maximum(al[..., None], 0.05), 0).clip(0, 255)
    ex = np.clip(np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1] - 12, 0, 90) * (nd.minimum_filter(al, 9) < 0.5)
    rgb[..., 0] -= ex
    rgb[..., 2] -= ex
    if not whole:
        lab, n = nd.label(al > 0.3)
        big = 1 + np.argmax(nd.sum(al > 0.3, lab, range(1, n + 1)))
        al = al * nd.binary_dilation(lab == big, iterations=2)
    return Image.fromarray(np.dstack([rgb, al * 255]).astype(np.uint8))


def small(im, high):
    """Shrinks without dark edges: the colour's weighted by how solid each pixel is."""
    a = np.asarray(im).astype(np.float32)
    pre = a.copy()
    pre[..., :3] *= a[..., 3:] / 255
    size = (max(1, round(im.width * high / im.height)), high)
    ch = [np.asarray(Image.fromarray(pre[..., i]).resize(size, Image.LANCZOS)) for i in range(4)]
    al = np.clip(ch[3], 0, 255)
    rgb = [np.clip(c / np.maximum(al / 255, 1e-3), 0, 255) for c in ch[:3]]
    return Image.fromarray(np.dstack(rgb + [al]).astype(np.uint8))


def face(im, c, r):
    """A round picture of the face on dark slate, big enough to look right at four times the size it's drawn."""
    box = im.crop((int(c[0] - r), int(c[1] - r), int(c[0] + r), int(c[1] + r))).resize((512, 512), Image.LANCZOS)
    o = Image.new("RGBA", (512, 512), (52, 62, 84, 255))
    o.alpha_composite(box)
    mask = Image.new("L", (512, 512), 0)
    ImageDraw.Draw(mask).ellipse((4, 4, 508, 508), fill=255)
    o.putalpha(mask)
    return o.resize((192, 192), Image.LANCZOS)


# The middle of each face and how much round it to show, in the painting's own pixels.
K = 1856 / 410
FACES = {"josie": (228, 135, 112), "greta": (222, 112, 108), "elias": (218, 118, 108), "marlow": (225, 112, 102), "pell": (218, 148, 106),
         "odile": (222, 125, 124), "sen": (232, 112, 108), "bess": (225, 112, 110), "tam": (230, 165, 122),
         "fig": (224, 130, 106), "vender": (230, 124, 106), "nora": (236, 146, 116)}
for who, (x, y, r) in FACES.items():
    im = Image.open(IN + who + ".png").convert("RGB")
    if who == "josie":
        # The rolled charts she had behind her came out pink at the bottom, so they're cut away along her hood.
        ImageDraw.Draw(im).polygon([(0, 440), (405, 430), (430, 500), (500, 690), (575, 780), (588, 975), (560, 1000), (520, 1015), (498, 1045), (488, 1060),
            (485, 1100), (474, 1110), (474, 1138), (440, 1145), (400, 1160), (370, 1175), (350, 1200), (320, 1230), (305, 1250), (290, 1280), (0, 1280)], fill=(255, 0, 255))
    im = cut(im)
    face(im, (x * K, y * K), r * K).save(OUT + who + "_face.png")
    small(im.crop(im.getbbox()), 860).save(OUT + who + ".png")

bot = Image.open(GAME + "mate/calm.png").convert("RGBA")
bot.save(OUT + "robot.png")
side = int(max(bot.size) * 1.25)
pad = Image.new("RGBA", (side, side))
pad.alpha_composite(bot, ((side - bot.width) // 2, (side - bot.height) // 2))
face(pad, (side / 2, side / 2), side / 2).save(OUT + "robot_face.png")

# The sketches: each is its own piece on the sheet, found from left to right.
for sheet, names in (("things", ["josie", "greta", "elias"]), ("things2", ["marlow", "pell", "odile", "sen", "bess", "tam"])):
    im = cut(Image.open(IN + sheet + ".png"), True)
    solid = np.asarray(im)[..., 3] > 60
    lab, n = nd.label(nd.binary_dilation(solid, iterations=14))
    size = nd.sum(solid, lab, range(1, n + 1))
    best = sorted(np.argsort(size)[::-1][:len(names)] + 1, key=lambda i: np.where(lab == i)[1].mean())
    for who, i in zip(names, best):
        a = np.asarray(im).copy()
        a[lab != i] = 0
        one = Image.fromarray(a)
        one = one.crop(one.getbbox())
        small(one, min(300, int(380 * one.height / one.width))).save(OUT + who + "_thing.png")

# The scrap of paper they're drawn on.
w, h = 380, 328
rng = np.random.default_rng(3)
a = np.ones((h, w, 3)) * np.array([226, 208, 172.0])
a += nd.gaussian_filter(rng.normal(size=(h, w)), 26)[..., None] * 260 + nd.gaussian_filter(rng.normal(size=(h, w)), 1.2)[..., None] * 12
yy, xx = np.mgrid[0:h, 0:w]
wob = nd.gaussian_filter(rng.normal(size=(h, w)), 7) * 90
edge = np.minimum.reduce([xx, w - 1 - xx, yy, h - 1 - yy]) + wob - 6
a -= np.clip(26 - edge, 0, 26)[..., None] * np.array([1.8, 2.2, 2.6])
al = np.clip(edge * 1.2, 0, 1) * 255
Image.fromarray(np.dstack([a.clip(0, 255), al]).astype(np.uint8)).resize((w, h)).save(OUT + "scrap.png")

# What's behind them: the city, out of focus and dark.
city = Image.open(GAME + "city/city.png").convert("RGBA")
bx, by, bw = 1300, 500, 2000
sky = Image.new("RGBA", (960, 600), (38, 44, 66, 255))
sky.alpha_composite(city.crop((bx, by, bx + bw, by + bw * 600 // 960)).resize((960, 600), Image.LANCZOS))
ImageEnhance.Brightness(sky.convert("RGB").filter(ImageFilter.GaussianBlur(7))).enhance(0.45).resize((640, 400), Image.LANCZOS).save(OUT + "behind.png")
