"""Cuts the Gemini deck rail and rope fence paintings in art/classes/ into the game's pictures.

far_rail_<c>.png and fence_<c>.png (classes B and A) are cut off their magenta ground, trimmed to the strip and sized
to the class D pictures, so they lie where those do. Class C is made here from class B, recoloured to plain light oak
with wooden caps, after three paintings of it came back at the wrong size.
Run from the repository root: uv run --no-project --with pillow --with numpy python tools/cut_rails.py
"""
import colorsys

import numpy as np
from PIL import Image

PARTS = "prototypes/playable-ship/pictures/parts/"
SIZES = {"far_rail": (820, 78), "fence": (684, 66)}


def cut(path):
    im = np.asarray(Image.open(path).convert("RGB")).astype(np.int32)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    ground = (r > 200) & (b > 200) & (g < 90) & (abs(r - b) < 70)
    # Soft edge: pixels part-way to magenta keep part of their weight.
    pink = np.clip((np.minimum(r, b) - g - 60) / 100.0, 0.0, 1.0)
    alpha = np.where(ground, 0.0, 1.0 - pink * 0.85)
    ys, xs = np.where(alpha > 0.5)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    rgba = np.dstack([im, (alpha * 255).astype(np.int32)])[y0:y1, x0:x1].astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def oak(img):
    """Class B walnut and brass, made into plain light oak."""
    a = np.asarray(img).astype(np.float32) / 255.0
    out = a.copy()
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            if a[y, x, 3] == 0:
                continue
            h, l, s = colorsys.rgb_to_hls(*a[y, x, :3])
            if l < 0.08:
                continue  # outlines stay dark
            l = min(0.7, 0.14 + l * 1.2)
            out[y, x, :3] = colorsys.hls_to_rgb(0.075, l, min(s, 0.45) * 0.9 + 0.08)
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


for kind, size in SIZES.items():
    pieces = {}
    for cls in "ba":
        pieces[cls] = cut(f"art/classes/{kind}_{cls}.png").resize(size, Image.LANCZOS)
    pieces["c"] = oak(pieces["b"])
    for cls, img in pieces.items():
        img.save(f"{PARTS}{kind}_{cls}.png")
        print(kind, cls, img.size)
