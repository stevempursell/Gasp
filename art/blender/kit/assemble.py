# Finishes the kit's renders and assembles ships from them.
#   python3 assemble.py <out_dir> <game pictures dir>
# Finish: each piece is painted from four Blender passes (flat colour, light on clay, object ids, and what gives light), see finish().
# Then every pixel is snapped to a palette taken from the game's approved art (the Second Wind and the class D
# rooms), so the kit sits in her colours.
# Assemble: the frame's picture, then each cell's room on top at its place on the grid. Nothing is aligned by eye.
import sys, glob
import numpy as np
from PIL import Image, ImageFilter

OUT, PICS = sys.argv[1], sys.argv[2]
DARK = (35, 26, 38)
ORIGIN_PX = (360, 1080)
CELLS = [(0, 0), (1, 0), (2, 0), (3, 0), (1, 1), (2, 1)]


def palette():
    ref = [Image.open(p).convert("RGB") for p in sorted(glob.glob(PICS + "/rooms/*_d.png"))]
    ship = np.array(Image.open(PICS + "/second_wind.png").convert("RGBA")).reshape(-1, 4)
    a = ship[ship[:, 3] > 200][:, :3]
    a = a[~((a[:, 0] > 200) & (a[:, 1] < 80) & (a[:, 2] > 200))]          # not her magenta background
    px = np.concatenate([np.array(r).reshape(-1, 3) for r in ref] + [a])
    # Every colour that's really used counts, not only the commonest ones: otherwise the rooms' reds crowd out her browns
    # and golds, and wood snaps to red and brass to orange.
    bins, count = np.unique(px // 6, axis=0, return_counts=True)
    keep = count > 40
    c = bins.astype(int)
    keep &= c[:, 1] <= np.maximum(c[:, 0], c[:, 2]) + 1       # no bright greens: her green planks are faded ones
    px = np.repeat(bins[keep] * 6 + 3, np.ceil(count[keep] ** 0.35).astype(int), axis=0).astype("uint8")
    strip = Image.fromarray(px[: (len(px) // 64) * 64].reshape(-1, 64, 3))
    return strip.quantize(224, method=Image.Quantize.MEDIANCUT, kmeans=3)


PAL = palette()


def cloud(shape, cell, seed):
    """Soft noise from 0 to 1, for wobbling an edge or breaking a line the way a hand does."""
    rng = np.random.default_rng(seed)
    h, w = shape
    small = Image.fromarray((rng.random((h // cell + 2, w // cell + 2)) * 255).astype("uint8"))
    return np.array(small.resize((w, h), Image.BICUBIC), float) / 255.0


def grow(mask):
    m = mask.copy()
    m[1:] |= mask[:-1]; m[:-1] |= mask[1:]; m[:, 1:] |= mask[:, :-1]; m[:, :-1] |= mask[:, 1:]
    return m


SHADE = np.array([0.48, 0.44, 0.54])       # shadow: darker and cooler, toward plum, never toward black
HALF = np.array([0.78, 0.77, 0.80])
LIGHT = np.array([1.10, 1.04, 0.92])       # light: a little warmer
LINE = np.array([52.0, 30.0, 26.0])        # the line colour: dark warm brown


def finish(tag, seed=0):
    """Paints one piece from its passes: flat colour, light on clay, object ids, and what gives light.
    Light is cut into three painted shapes with wandering edges. Lines are warm brown, heavy on the silhouette,
    light and broken inside, and they give out in shadow and between things of the same colour."""
    alb = Image.open("%s/%s_alb.png" % (OUT, tag)).convert("RGBA")
    lit = Image.open("%s/%s_lit.png" % (OUT, tag)).convert("RGB")
    ido = np.array(Image.open("%s/%s_id.png" % (OUT, tag)).convert("RGBA")).astype(int)
    solid = ido[..., 3] > 128
    shape = solid.shape
    # Group the small detail: a painter puts down a patch of colour, not every grain.
    col = np.array(alb.convert("RGB").filter(ImageFilter.MedianFilter(3)), float)
    # The light, simplified into broad shapes and then cut into shadow, half-tone and light.
    lum = np.array(lit.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(1.2)), float)
    warm = lum / np.maximum(1.0, lum.mean(2, keepdims=True))            # the lamps' colour, kept
    v = lum.mean(2) + (cloud(shape, 18, seed + 1) - 0.5) * 6 + (cloud(shape, 5, seed + 2) - 0.5) * 2
    s1 = np.clip((v - 152) / 4.0, 0, 1)[..., None]                      # shadow to half-tone
    s2 = np.clip((v - 178) / 4.0, 0, 1)[..., None]                      # half-tone to light
    s3 = np.clip((v - 228) / 10.0, 0, 1)[..., None]                     # close to a lamp
    tone = SHADE + (HALF - SHADE) * s1 + (LIGHT - HALF) * s2 + np.array([0.22, 0.12, -0.02]) * s3
    out = col * tone * (0.75 + 0.25 * warm)
    # Fires and lamps: pale in the middle, orange at the rim, with a warm glow laid over what's round them.
    glo = Image.open("%s/%s_glo.png" % (OUT, tag)).convert("RGB")
    g = np.array(glo, float); on = g.max(2) > 60
    if on.any():
        core = np.array(Image.fromarray((on * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(2.5)), float)[..., None] / 255.0
        heart = np.clip(core * 2.6 - 1.45, 0, 1) * (0.55 + 0.45 * cloud(shape, 6, seed + 6))[..., None]
        fire = np.array([236.0, 110.0, 38.0]) * (1 - heart) + np.array([255.0, 214.0, 112.0]) * heart
        halo = sum(np.array(Image.fromarray((on * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(r)), float) * k for r, k in ((5, 1.1), (14, 1.5), (30, 2.0)))[..., None] / 255.0
        halo = np.clip(halo, 0, 0.5)
        out = out * (1 + 0.9 * halo) + np.array([92.0, 48.0, 12.0]) * halo
        out = np.where(on[..., None], fire, out)
    # A little unevenness in the paint itself.
    out *= (0.98 + 0.04 * cloud(shape, 40, seed + 3))[..., None]
    # Lines. Where two objects meet, and round the outside.
    e = np.zeros(shape, bool)
    e[:, :-1] |= np.abs(ido[:, 1:] - ido[:, :-1]).sum(2) > 24
    e[:-1] |= np.abs(ido[1:] - ido[:-1]).sum(2) > 24
    e &= solid
    rim = solid & ~(np.roll(solid, 1, 0) & np.roll(solid, -1, 0) & np.roll(solid, 1, 1) & np.roll(solid, -1, 1))
    blur = np.array(Image.fromarray(col.astype("uint8")).filter(ImageFilter.GaussianBlur(2.0)), float)
    same = np.abs(col - blur).sum(2) < 30                                # both sides much the same colour
    weight = np.where(same, 0.6, 0.88)
    weight = weight * (0.45 + 0.55 * s1[..., 0])                         # lines sink into shadow
    brk = cloud(shape, 9, seed + 4)
    weight = np.where(brk < 0.3, weight * 0.15, weight)                  # and break off here and there
    heavy = grow(rim) & solid & (cloud(shape, 22, seed + 5) > 0.42)      # the silhouette swells and thins
    strength = np.where(e, weight, 0.0)
    strength = np.maximum(strength, np.where(rim, 0.9, 0.0))
    strength = np.maximum(strength, np.where(heavy, 0.7, 0.0))
    line = LINE * 0.75 + out * 0.25 * 0.5                                # the line takes some of what it crosses
    out = out * (1 - strength[..., None]) + line * strength[..., None]
    im = Image.fromarray(np.clip(out, 0, 255).astype("uint8"), "RGB")
    q = im.quantize(palette=PAL, dither=Image.Dither.NONE).convert("RGBA")
    q.putalpha(Image.fromarray((solid * 255).astype("uint8")))
    return q


def ship(rooms, ladders=((1, 0), (1, 1))):
    """rooms: {(column, row): kind}. Ladders go over the rooms in those cells."""
    s = finish("frame_a", 100)
    for (c, r), kind in rooms.items():
        s.alpha_composite(finish("room_" + kind, c * 10 + r), (ORIGIN_PX[0] + c * 220, ORIGIN_PX[1] + r * 200))
    lad = finish("piece_ladder")
    for c, r in ladders:
        s.alpha_composite(lad, (ORIGIN_PX[0] + c * 220, ORIGIN_PX[1] + r * 200))
    return s


def on_sky(im):
    sky = None
    for p in sorted(glob.glob(PICS + "/sky/*.png")):
        try:
            layer = Image.open(p).convert("RGBA")
        except Exception:
            continue
        layer = layer.resize(im.size, Image.NEAREST) if sky is None else layer
        if sky is None:
            sky = layer
    if sky is None:
        sky = Image.new("RGBA", im.size, (214, 150, 110, 255))
    sky = sky.copy(); sky.alpha_composite(im)
    return sky.convert("RGB")


A = dict(zip(CELLS, ["tank", "boiler", "cargo", "forge", "cargo", "empty"]))
B = dict(zip(CELLS, ["forge", "cargo", "tank", "empty", "boiler", "tank"]))
on_sky(ship(A)).save(OUT + "/kit_ship_a.png")
on_sky(ship(B)).save(OUT + "/kit_ship_b.png")
ship({}, ladders=()).save(OUT + "/kit_frame_only.png")
rooms = Image.new("RGBA", (220 * 5, 200), (0, 0, 0, 0))
for i, k in enumerate(["boiler", "cargo", "tank", "forge", "empty"]):
    rooms.alpha_composite(finish("room_" + k), (i * 220, 0))
rooms.convert("RGB").resize((2200, 400), Image.NEAREST).save(OUT + "/kit_rooms.png")
print("assembled")
