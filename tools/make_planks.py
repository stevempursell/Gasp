"""Turns the Gemini hull plank paintings in art/classes/planks_<c>.png into repeating pictures for the game.

The hull mesh in ship_view.gd repeats pictures/parts/planks*.png in both directions, so each one is cut at plank seams
top and bottom (rows then follow on), cross-faded at its left and right ends, and sized to the class D picture.
Run from the repository root: uv run --no-project --with pillow --with numpy python tools/make_planks.py
"""
import numpy as np
from PIL import Image

W, H = 1169, 512
FADE = 0.14

for cls in "cba":
    im = np.asarray(Image.open(f"art/classes/planks_{cls}.png").convert("RGB")).astype(np.float32)
    h, w, _ = im.shape
    # The dark seams between planks: rows much darker than their neighbours, measured over the middle half.
    lum = im[:, w // 4: 3 * w // 4].mean(axis=(1, 2))
    smooth = np.convolve(lum, np.ones(41) / 41, mode="same")
    dark = np.where(lum < smooth - 12)[0]
    groups = np.split(dark, np.where(np.diff(dark) > 3)[0] + 1)
    seams = [int(g.mean()) for g in groups if len(g)]
    seams = [s for s in seams if 30 < s < h - 30]
    top, bottom = seams[0], seams[-1]
    im = im[top:bottom]
    # Cross-fade the right end onto the left so the picture runs on without a join.
    fw = int(im.shape[1] * FADE)
    a = np.linspace(0.0, 1.0, fw)[None, :, None]
    head = im[:, :fw] * a + im[:, -fw:] * (1.0 - a)
    im = np.concatenate([head, im[:, fw:-fw]], axis=1)
    out = Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)).resize((W, H), Image.LANCZOS)
    out.save(f"prototypes/playable-ship/pictures/parts/planks_{cls}.png")
    print(cls, "seams", len(seams), "cut", top, bottom, "->", out.size)
