"""Cuts the breathing mask and the heart out of art/hud/vital-icons.png (Gemini, 2026-12-15) into pictures/hud."""
import numpy as np
from PIL import Image
from scipy import ndimage

src = Image.open("art/hud/vital-icons.png").convert("RGBA")
a = np.array(src).astype(np.int16)
# Near-white counts as background, but only where it joins the edge, so the lens highlights stay.
light = (a[..., :3].min(axis=2) > 232)
lab, _ = ndimage.label(light)
edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
bg = np.isin(lab, list(edge))
alpha = np.where(bg, 0, 255).astype(np.uint8)
# Soften the cut edge a little.
alpha = ndimage.uniform_filter(alpha.astype(np.float32), 3).astype(np.uint8)
a = np.array(src); a[..., 3] = alpha
w = a.shape[1]
for name, part in (("mask", a[:, : w // 2]), ("heart", a[:, w // 2 :])):
    solid = part[..., 3] > 128
    lab2, n = ndimage.label(solid)
    big = 1 + int(np.argmax(ndimage.sum(solid, lab2, range(1, n + 1))))
    ys, xs = np.where(lab2 == big)
    crop = Image.fromarray(part[ys.min() : ys.max() + 1, xs.min() : xs.max() + 1])
    crop.thumbnail((128, 128), Image.LANCZOS)
    crop.save(f"prototypes/playable-ship/pictures/hud/{name}.png")
    print(name, crop.size)
