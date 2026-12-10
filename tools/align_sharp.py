"""Finds the stretch and shift that best lines a repaint up with the old cutout, and writes the fitted picture.
Usage: align_sharp.py old_cutout.png repaint_2k.png out.png"""
import sys, itertools
import numpy as np
from PIL import Image

old = Image.open(sys.argv[1]).convert("RGBA")
raw = Image.open(sys.argv[2]).convert("RGB")
K = float(sys.argv[4]) if len(sys.argv) > 4 else 1.4
W, H = round(old.size[0] * K), round(old.size[1] * K)
S = 4  # search at quarter size
ow, oh = W // S, H // S
flat = Image.new("RGBA", old.size, (255, 0, 255, 255)); flat.alpha_composite(old)
A = np.asarray(flat.convert("L").resize((ow, oh), Image.BILINEAR)).astype(np.float32)
A -= A.mean()

def place(img, sx, sy, tx, ty, size, resample):
    # Output pixel (x, y) takes input pixel ((x - tx) / sx, (y - ty) / sy), with the input first fitted to the frame.
    w, h = size
    return img.resize(size, resample).transform(size, Image.AFFINE, (1 / sx, 0, -tx / sx, 0, 1 / sy, -ty / sy), resample, fillcolor=(255, 0, 255))

best = (-1e18, None)
small = raw.resize((ow, oh), Image.BILINEAR)
for sx, sy in itertools.product(np.arange(0.95, 1.051, 0.005), np.arange(0.97, 1.031, 0.005)):
    for tx, ty in itertools.product(range(-10, 11, 2), range(-8, 9, 2)):
        B = np.asarray(place(small, sx, sy, tx, ty, (ow, oh), Image.BILINEAR).convert("L")).astype(np.float32)
        B -= B.mean()
        score = float((A * B).sum() / (np.linalg.norm(A) * np.linalg.norm(B)))
        if score > best[0]:
            best = (score, (sx, sy, tx, ty))
score, (sx, sy, tx, ty) = best
print("best match %.4f  stretch %.3f x %.3f  shift %d, %d (quarter-size pixels)" % (score, sx, sy, tx, ty))
new = Image.new("RGB", (W, H), (255, 0, 255))
new.paste(raw.resize((round(W * sx), round(H * sy)), Image.LANCZOS), (tx * S, ty * S))
a = np.asarray(new).astype(int)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
mag = (r > 150) & (b > 150) & (g < 110) & (abs(r - b) < 90)
spill = (~mag) & (r - g > 60) & (b - g > 60)
out = np.dstack([r, g, b, np.where(mag, 0, 255)]).astype(np.uint8)
out[spill] = np.dstack([g + (r - g) // 4, g, g + (b - g) // 4, np.full_like(g, 130)])[spill].astype(np.uint8)
res = Image.fromarray(out, "RGBA"); res.save(sys.argv[3])
bg = Image.new("RGBA", (W, H), (40, 40, 60, 255))
x = bg.copy(); x.alpha_composite(old.resize((W, H), Image.LANCZOS)); y = bg.copy(); y.alpha_composite(res)
Image.blend(x, y, 0.5).convert("RGB").save(sys.argv[3].replace(".png", "-overlay.jpg"), quality=85)
