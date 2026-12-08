"""Build walk frames (Art G): Gemini frames snapped in the same coordinates as player-v1,
stood on the same ground line, mapped to the original palette, with the original head pasted
so the face never drifts."""
import sys; sys.path.insert(0,'scripts')
from sheet import *

orig = load('player-clean.png', 'RGBA')
H, W = orig.shape[:2]
OY, OX = 8, 16          # where player-clean sits in the full snapped image
GROUND = OY + H - 1     # lowest row of the boots
pal = np.unique(orig[orig[..., 3] > 0][:, :3], axis=0)
WT = np.array([0.9, 1.2, 0.7])

def palmap(img):
    out = img.copy(); m = img[..., 3] > 0
    px = img[m][:, :3].astype(float)
    d = (((px[:, None, :] - pal[None]) * WT) ** 2).sum(-1)
    out[m, :3] = pal[d.argmin(1)]
    return out

def ground(img):
    ys = np.nonzero(img[..., 3].any(1))[0]
    return np.roll(img, GROUND - ys.max(), axis=0), GROUND - ys.max()

def paste_head(img, dy, rows=31, x_from=14):
    """Put the original's top `rows` rows (head, hair, collar top) back, shifted by dy, from column x_from on."""
    o = orig[:rows, x_from:]
    y0 = OY + dy; x0 = OX + x_from
    reg = img[y0:y0 + rows, x0:x0 + o.shape[1]]
    reg[:] = np.where(o[..., 3:] > 0, o, 0)
    return img

def frame(path, rows=31, bob=0):
    f = load(path, 'RGBA')
    f, dy = ground(f)
    f = palmap(f)
    if rows: f = paste_head(f, dy, rows)
    if bob: f = np.roll(f, bob, axis=0)  # not used for feet
    return f, dy
