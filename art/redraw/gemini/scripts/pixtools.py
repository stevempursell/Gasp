"""Small helpers for cleaning Gemini pixel-art images (Art G, 2026-12-08).

find_grid   - measure the hidden block size and offset of an upscaled pixel image
snap        - read one colour per block (median of the block's centre) -> true-size image
key_magenta - make the flat magenta background transparent
"""
import numpy as np
from PIL import Image


def load(path, mode="RGB"):
    return np.asarray(Image.open(path).convert(mode)).astype(np.int32)


def save(arr, path):
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(path)


def find_grid(rgb, lo=4.0, hi=16.0, step=0.02):
    """Return (period_x, offset_x, period_y, offset_y): block size and the first block start."""
    out = []
    for axis in (1, 0):
        d = np.abs(np.diff(rgb[..., :3], axis=axis)).sum(axis=2).sum(axis=1 - axis).astype(float)
        idx = np.arange(len(d)) + 1.0  # boundary sits before pixel i+1
        best = None
        for p in np.arange(lo, hi, step):
            z = (d * np.exp(2j * np.pi * idx / p)).sum()
            s = abs(z) / d.sum()
            if best is None or s > best[0]:
                best = (s, p, (np.angle(z) / (2 * np.pi) * p) % p)
        out += [best[1], best[2]]
    return tuple(out)


def snap(rgb, px, ox, py, oy, core=0.6):
    """Sample each block's centre (median) -> small image. Covers whole blocks that fit."""
    h, w = rgb.shape[:2]
    x0 = ox - px * np.ceil(ox / px)
    y0 = oy - py * np.ceil(oy / py)
    nx = int((w - x0) // px)
    ny = int((h - y0) // py)
    out = np.zeros((ny, nx, rgb.shape[2]), np.int32)
    m = (1 - core) / 2
    for j in range(ny):
        for i in range(nx):
            a = int(round(y0 + py * (j + m))); b = int(round(y0 + py * (j + 1 - m)))
            c = int(round(x0 + px * (i + m))); d = int(round(x0 + px * (i + 1 - m)))
            a, c = max(a, 0), max(c, 0)
            blk = rgb[a:b, c:d].reshape(-1, rgb.shape[2])
            out[j, i] = np.median(blk, axis=0) if len(blk) else 0
    return out


def magenta_mask(rgb, tol=90):
    """True where a pixel is background magenta (high R and B, low G)."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return (r > 170) & (b > 170) & (g < 110) & (np.abs(r - b) < tol)


def to_rgba(rgb, bg):
    a = np.where(bg, 0, 255)[..., None]
    out = np.concatenate([rgb[..., :3], a], axis=2)
    out[bg] = 0
    return out


def crop_alpha(rgba, pad=0):
    ys, xs = np.nonzero(rgba[..., 3])
    return rgba[max(ys.min() - pad, 0):ys.max() + 1 + pad, max(xs.min() - pad, 0):xs.max() + 1 + pad]


def upscale(rgba, k):
    return np.repeat(np.repeat(rgba, k, axis=0), k, axis=1)


def snap_fast(rgb, px, ox, py, oy, core=0.6, n=4):
    """Vectorised snap: median of an n x n set of sample points inside each block's centre."""
    h, w = rgb.shape[:2]
    x0 = ox - px * np.ceil(ox / px); y0 = oy - py * np.ceil(oy / py)
    nx = int((w - x0) // px); ny = int((h - y0) // py)
    m = (1 - core) / 2
    fr = m + core * (np.arange(n) + 0.5) / n
    ys = (y0 + py * (np.arange(ny)[:, None] + fr[None])).astype(int).clip(0, h - 1)  # ny,n
    xs = (x0 + px * (np.arange(nx)[:, None] + fr[None])).astype(int).clip(0, w - 1)  # nx,n
    samp = rgb[ys[:, None, :, None], xs[None, :, None, :]]  # ny,nx,n,n,c
    return np.median(samp.reshape(ny, nx, n * n, -1), axis=2).astype(np.int32)
