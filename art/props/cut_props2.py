"""Cut the second prop sheet (props-v3.png) into see-through pieces by hand boxes, and save them game-size."""
import sys, numpy as np
from PIL import Image
from scipy import ndimage
im = np.asarray(Image.open("props-v3.png").convert("RGB")).astype(np.float32)
out = sys.argv[1]
r, g, b = im[..., 0], im[..., 1], im[..., 2]
alpha = 1.0 - np.clip((np.minimum(r, b) - g - 8.0) / 45.0, 0.0, 1.0)
rgba = np.dstack([im, alpha * 255.0]).astype(np.uint8)
edge = alpha < 1.0
rgba[..., 0][edge] = np.minimum(rgba[..., 0][edge], rgba[..., 1][edge] + 40)
rgba[..., 2][edge] = np.minimum(rgba[..., 2][edge], rgba[..., 1][edge] + 20)
# Box on the sheet, then the size in the game at 4 texels to a world unit.
BOXES = {"sonar": (110, 70, 670, 1380), "engine": (760, 185, 1490, 1095), "bench": (1585, 185, 2630, 780),
         "scoop": (1510, 835, 2075, 1445), "propeller": (2130, 850, 2660, 1395)}
HIGH = {"sonar": 288, "engine": 216, "bench": 208, "scoop": 200, "propeller": 200}
for name, (x0, y0, x1, y1) in BOXES.items():
    piece = rgba[y0:y1, x0:x1].copy()
    pr, pg, pb = [piece[..., c].astype(np.float32) for c in range(3)]
    cloud = (pb > pr * 0.95) & (pb > 90)
    piece[..., 3][cloud] = 0
    solid = ndimage.binary_opening(piece[..., 3] > 128, iterations=2)
    lab, n = ndimage.label(solid)
    sizes = ndimage.sum(solid, lab, range(1, n + 1))
    # Keep the prop and anything of real size beside it (the hanging tools), not specks of cloud.
    keep = np.isin(lab, [i + 1 for i, s in enumerate(sizes) if s > sizes.max() * 0.01])
    keep = ndimage.binary_dilation(keep, iterations=3)
    piece[..., 3][~keep] = 0
    ys, xs = np.nonzero(piece[..., 3] > 128)
    piece = piece[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    Image.fromarray(piece).save(f"cut2/{name}.png")
    h = HIGH[name]
    w = round(piece.shape[1] * h / piece.shape[0])
    Image.fromarray(piece).resize((w, h), Image.LANCZOS).save(f"{out}/{name}.png")
    print(name, piece.shape[1], piece.shape[0], "->", w, h)
