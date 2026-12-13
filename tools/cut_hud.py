"""Cuts the HUD's painted pieces out of their sheets. Usage: cut_hud.py folder_with_hud_abc out_folder"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

src, out = sys.argv[1], sys.argv[2]


def pieces(name):
    """Each separate thing on a magenta sheet, top to bottom and then left to right, with the magenta taken out."""
    rgb = np.asarray(Image.open(f"{src}/hud_{name}.png").convert("RGB")).astype(int)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    pink = np.minimum(r, b) - g
    alpha = np.clip((150 - pink) / 100.0, 0, 1)
    # Along the edges, take the pink back out of the colour.
    edge = (pink > 20) & (np.abs(r - b) < 60)
    rgb[..., 0] = np.where(edge, np.minimum(r, g + 18), r)
    rgb[..., 2] = np.where(edge, np.minimum(b, g + 10), b)
    labels, _ = ndimage.label(alpha > 0.5)
    found = [s for s in ndimage.find_objects(labels) if (s[0].stop - s[0].start) * (s[1].stop - s[1].start) > 20000]
    found.sort(key=lambda s: (round((s[0].start + s[0].stop) / 2 / 450), s[1].start))
    rgba = np.dstack([rgb, alpha * 255]).astype(np.uint8)
    return [Image.fromarray(rgba[s]) for s in found]


def glass(im, colour, alpha, near=26):
    """Makes everything of one flat colour see-through."""
    a = np.asarray(im).copy()
    far = np.abs(a[..., :3].astype(int) - np.array(colour)).sum(axis=2)
    a[..., 3] = np.where(far < near, alpha, a[..., 3])
    return Image.fromarray(a)


def save(im, name, tall):
    im.resize((round(im.width * tall / im.height), tall), Image.LANCZOS).save(f"{out}/{name}.png")
    print(name, im.size, "->", Image.open(f"{out}/{name}.png").size)


a, b, c = pieces("a"), pieces("b"), pieces("c")
print(len(a), len(b), len(c))
navy = tuple(int(v) for v in np.asarray(a[0])[a[0].height // 2, a[0].width // 2][:3])
save(glass(a[0], navy, 226), "frame", 240)
# Small plates use a frame that's already small: scaling it while drawing would undo where the counters draw from.
Image.open(f"{out}/frame.png").resize((143, 68), Image.LANCZOS).save(f"{out}/frame_small.png")
save(a[1], "gauge", 64)
save(glass(a[2], navy, 240), "nameplate", 84)
save(a[3], "diamond", 72)
for im, name, tall in zip(b, ["ring", "compass", "cog", "flame_medal"], [260, 330, 240, 170]):
    save(im, name, tall)
head, tube = sorted(c, key=lambda im: im.width / im.height, reverse=True)
save(head, "depth_head", 300)
save(glass(tube, (255, 255, 255), 0, 90), "depth_tube", 900)
